% [Alien pure view (erlang) | 261 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_rt_act_emit_mmap_chk_onto/1, xa_rt_act_emit_mslab_cap_onto/1, xa_rt_act_emit_mslab_mmap_try_onto/1, xa_rt_act_emit_mslab_ret_oom_onto/1, xa_rt_act_emit_sb_nospawn_onto/2, xa_rt_act_emit_set_priv_gs_onto/2, xa_rt_act_emit_tcl_msg_alloc_onto/1, xa_rt_act_emit_mon_prealloc_lock_onto/1, xa_rt_act_emit_mon_unlk_free_onto/1, xa_rt_act_emit_nco_new_alloc_onto/1, xa_rt_act_emit_pei_save_stk_onto/1, xa_rt_act_emit_spw_mprot_onto/1, xa_rt_act_emit_child_floor_onto/1, xa_rt_act_emit_pw_floor_onto/1, xa_rt_act_emit_pei_errs_onto/1, xa_rt_act_emit_mres_precap_onto/1, xa_rt_act_emit_mres_grow_cap_onto/1, xa_rt_act_emit_sbin_cap_onto/1, xa_rt_act_emit_mdec_hdr_onto/1, xa_rt_act_emit_mdv_chk10_rem_onto/1, xa_rt_act_emit_mdb_sign_chk_onto/1, xa_rt_act_emit_mdb_nlimbs_chk_onto/1, xa_rt_act_emit_mdb_toplimb_chk_onto/1, xa_rt_act_emit_mdb_norm_onto/1, xa_rt_act_emit_mdec_pro_inc_onto/3, xa_rt_act_emit_mdec_epi_dec_onto/2, xa_rt_act_emit_mdvec_cnt_chk_onto/1, xa_rt_act_emit_mdmap_cnt_chk_onto/1, xa_rt_act_emit_aec_unlink_onto/1, xa_rt_act_emit_aec_mon_free_lookup_onto/1, xa_rt_act_emit_aec_push_safe_onto/1, xa_rt_act_emit_aec_drain_lock_onto/1, xa_rt_act_emit_send_safe_onto/2, xa_rt_act_emit_accept4_onto/1, xa_rt_act_emit_tal_cap_onto/1, xa_rt_act_emit_tal_err_onto/1, xa_rt_act_emit_tal_clfd_dec_onto/1, xa_rt_act_remote_pend_max/0, xa_rt_act_remote_conn_max/0, xa_rt_act_remote_conn_reserve/0, xa_rt_act_remote_block_ms/0, xa_rt_act_remote_exempt_pool/0, xa_rt_act_emit_tcl_len_cap_onto/1, xa_rt_act_emit_tcl_mark_rem_onto/1, xa_rt_act_emit_tcl_exit_dec_onto/1, xa_rt_act_emit_nco_upd_lock_onto/1, xa_rt_act_emit_nco_upd_unlk_onto/1, xa_rt_act_emit_pmap_jcap_onto/1, xa_rt_act_emit_load_pool_onto/2, xa_rt_act_emit_futex_onto/2, xa_rt_act_steal_gs_list/0, xa_rt_act_emit_gs432_mask_onto/3, xa_rt_act_emit_pool_trylock_onto/5, xa_rt_act_emit_pool_unlock_r8_onto/3, xa_rt_act_emit_arena_xfer_onto/3, xa_rt_act_catch_gs_list/0, xa_rt_act_save_gs_list/6, xa_rt_act_rst_gs_list/6, xa_rt_act_set_gs_list/4, xa_rt_act_set_gs_loop/3, xa_rt_act_emit_pei_ncpu_clamp_onto/1, xa_rt_act_emit_pei_ncpu_onto/1, xa_rt_act_emit_catch_install_onto/3, xa_rt_act_emit_chunk_bounds_onto/2, xa_rt_act_emit_sec_rt_onto/1, xa_rt_act_emit_mon_pool_onto/1, xa_rt_act_emit_locks_pids_onto/1, xa_rt_act_emit_msg_slab_onto/1, xa_rt_act_emit_mres_fixed_chk_onto/1, xa_rt_act_emit_menc_depth_onto/1, xa_rt_act_emit_msg_enc_helpers_onto/1, xa_rt_act_emit_msg_encode_onto/1, xa_rt_act_emit_mev_tag5_ext_onto/1, xa_rt_act_emit_mev_pvec_onto/4, xa_rt_act_emit_mev_raws_onto/3, xa_rt_act_emit_mev_extra_onto/1, xa_rt_act_emit_msg_enc_agg_onto/1, xa_rt_act_emit_mdv_chkrest_ext_onto/1, xa_rt_act_emit_mdec_pvec_onto/6, xa_rt_act_emit_mdec_raws_onto/4, xa_rt_act_emit_mdec_extra_onto/1, xa_rt_act_emit_mdec_depth_onto/1, xa_rt_act_emit_msg_decode_onto/1, xa_rt_act_emit_msg_dec_agg_onto/1, xa_rt_act_emit_mailbox_onto/1, xa_rt_act_emit_spawn_freeze_onto/1, xa_rt_act_emit_capture_open_onto/1, xa_rt_act_emit_capture_scan_onto/1, xa_rt_act_emit_capture_value_onto/1, xa_rt_act_emit_capture_close_onto/1, xa_rt_act_emit_copy_capture_onto/1, xa_rt_act_emit_xfer_pack_open_onto/1, xa_rt_act_emit_xfer_pack_scan_onto/1, xa_rt_act_emit_xfer_fields_onto/1, xa_rt_act_emit_xfer_val_onto/1, xa_rt_act_emit_xfer_copy_onto/1, xa_rt_act_emit_xfer_reserve_onto/1, xa_rt_act_emit_xfer_htgrow_onto/1, xa_rt_act_emit_xfer_pack_close_onto/1, xa_rt_act_emit_xfer_unpack_onto/1, xa_rt_act_emit_xfer_onto/1, xa_rt_act_emit_adopt_capture_onto/1, xa_rt_act_emit_spawn_fail_onto/1, xa_rt_act_emit_spawn_onto/1, xa_rt_act_emit_actor_catch_onto/1, xa_rt_act_emit_child_exit_onto/1, xa_rt_act_emit_send_recv_onto/1, xa_rt_act_emit_stash_hit_onto/2, xa_rt_act_emit_recv_clock_onto/3, xa_rt_act_emit_recv_timeout_mon_onto/1, xa_rt_act_emit_recv_match_onto/1, xa_rt_act_emit_recv_deadline_onto/1, xa_rt_act_emit_recv_mbox_raw_onto/1, xa_rt_act_emit_recv_monitor_part_onto/1, xa_rt_act_emit_tcp_write_onto/1, xa_rt_act_emit_tcp_lock_onto/1, xa_rt_act_emit_tcp_helpers_onto/1, xa_rt_act_emit_tal_rcvtimeo_onto/1, xa_rt_act_emit_tcl_val_call_onto/1, xa_rt_act_emit_tcl_badpkt_onto/1, xa_rt_act_emit_tv_prim_onto/1, xa_rt_act_emit_tv_pvec_onto/4, xa_rt_act_emit_tv_bytes_onto/1, xa_rt_act_emit_tv_agg_onto/1, xa_rt_act_emit_tv_rec_onto/1, xa_rt_act_emit_tv_seq_onto/1, xa_rt_act_emit_tv_raws_onto/1, xa_rt_act_emit_net_env_onto/1, xa_rt_act_emit_net_cookie_onto/1, xa_rt_act_emit_net_cookie_req_onto/1, xa_rt_act_emit_nl_bind_chk_onto/1, xa_rt_act_emit_nl_bind_onto/1, xa_rt_act_emit_tcl_handshake_onto/1, xa_rt_act_emit_hs_slots_onto/1, xa_rt_act_emit_hs_rel_onto/1, xa_rt_act_emit_nco_handshake_onto/1, xa_rt_act_emit_quads_onto/2, xa_rt_act_emit_u32s_onto/2, xa_rt_act_sha_k_list/0, xa_rt_act_sha_h0_list/0, xa_rt_act_emit_net_data_onto/1, xa_rt_act_emit_mac_onto/1, xa_rt_act_emit_server_hs_onto/1, xa_rt_act_emit_client_hs_onto/1, xa_rt_act_emit_shani_group_onto/2, xa_rt_act_emit_shani_groups_loop/2, xa_rt_act_emit_shani_64rounds_onto/1, xa_rt_act_emit_shani_block_onto/1, xa_rt_act_emit_net_crypto_onto/1, xa_rt_act_emit_node_listen_onto/1, xa_rt_act_emit_tcp_workers_onto/1, xa_rt_act_emit_node_connect_onto/1, xa_rt_act_emit_pool_init_onto/1, xa_rt_act_emit_msg_local_ext_onto/1, xa_rt_act_emit_msg_local_ext2_onto/1, xa_rt_act_emit_mdec_local_ext_onto/1, xa_rt_act_emit_mdec_clo_onto/1, xa_rt_act_emit_mdec_clo_loop_onto/1, xa_rt_act_emit_pool_heap_onto/1, xa_rt_act_emit_pool_mmap_failchk_onto/1, xa_rt_act_emit_pool_heap_mmaps_onto/1, xa_rt_act_emit_pool_steal_ctl_onto/1, xa_rt_act_emit_pool_save_install_onto/1, xa_rt_act_emit_pool_exit_reset_onto/1, xa_rt_act_emit_pool_codec_onto/1, xa_rt_act_emit_pool_codec2_onto/1, xa_rt_act_emit_pool_codec3_onto/1, xa_rt_act_emit_pool_coll_elem_onto/1, xa_rt_act_emit_pool_coll_elem2_onto/1, xa_rt_act_emit_pool_check_traps_onto/1, xa_rt_act_emit_pct_clrbit_onto/1, xa_rt_act_emit_pool_check_traps2_onto/1, xa_rt_act_emit_pool_prep_job_onto/1, xa_rt_act_emit_pool_prep_mmap_onto/1, xa_rt_act_emit_pool_prep_hdr_onto/1, xa_rt_act_emit_pet_kind3_onto/1, xa_rt_act_emit_pet_kind4_onto/1, xa_rt_act_emit_pet_kind4_loop_onto/1, xa_rt_act_emit_pool_exec_task_onto/1, xa_rt_act_emit_pef_pub_onto/2, xa_rt_act_emit_pool_exec_task_end_onto/1, xa_rt_act_emit_pool_exec_fut_onto/1, xa_rt_act_emit_pool_exec_fut2_onto/1, xa_rt_act_emit_pool_exec_fut_fin_onto/1, xa_rt_act_emit_pool_worker_onto/1, xa_rt_act_emit_pool_worker_loop_onto/1, xa_rt_act_emit_pool_worker_nest_onto/1, xa_rt_act_emit_pool_worker_unhelp_onto/1, xa_rt_act_emit_pool_worker_fut_onto/1, xa_rt_act_emit_pool_worker_fut2_onto/1, xa_rt_act_emit_pool_run_l0_onto/1, xa_rt_act_emit_pool_run_l0_steal_onto/1, xa_rt_act_emit_pmap_onto/1, xa_rt_act_emit_pmap_pool_onto/1, xa_rt_act_emit_pmap_tail2_onto/1, xa_rt_act_emit_pmap_tail_fin_onto/1, xa_rt_act_emit_pmap_seq_onto/1, xa_rt_act_emit_pmap_vec_onto/1, xa_rt_act_emit_pmap_vec_small_onto/1, xa_rt_act_emit_pmap_vec_small_dec_onto/1, xa_rt_act_emit_pmap_vec_chunked_onto/1, xa_rt_act_emit_pmap_vec_chunk_dec_onto/1, xa_rt_act_emit_pmap_vec_seq_onto/1, xa_rt_act_emit_pfold_onto/1, xa_rt_act_emit_pfold_prep_onto/1, xa_rt_act_emit_pfold_body_onto/1, xa_rt_act_emit_pfold_l2v_onto/1, xa_rt_act_emit_pfold_par_onto/1, xa_rt_act_emit_pfold_combine_onto/1, xa_rt_act_emit_pfold_combine2_onto/1, xa_rt_act_emit_pfold_seq_onto/1, xa_rt_act_emit_par_run_onto/1, xa_rt_act_emit_par_run_disp_onto/1, xa_rt_act_emit_par_run_l0_onto/1, xa_rt_act_emit_par_run_dec_onto/1, xa_rt_act_emit_par_run_l0_fin_onto/1, xa_rt_act_emit_par_run_nest_onto/1, xa_rt_act_emit_par_run_nest2_onto/1, xa_rt_act_emit_par_run_nest_wait_onto/1, xa_rt_act_emit_par_run_nest_fin_onto/1, xa_rt_act_emit_par_run_ndec_onto/1, xa_rt_act_emit_par_run_seq_onto/1, xa_rt_act_emit_futures_onto/1, xa_rt_act_emit_futures_async_onto/1, xa_rt_act_emit_futures_ring_onto/1, xa_rt_act_emit_futures_ring2_onto/1, xa_rt_act_emit_force_onto/1, xa_rt_act_emit_force_wait_onto/1, xa_rt_act_emit_force_cache_onto/1, xa_rt_act_emit_futurep_onto/1, xa_rt_act_emit_pool_avx2_onto/1, xa_rt_act_emit_pool_avx2_body_onto/1, xa_rt_act_emit_pool_avx2_run_onto/1, xa_rt_act_emit_pool_avx2_steal_onto/1, xa_rt_act_emit_pool_pmap_onto/1, xa_rt_act_emit_iso_cstr_onto/3, xa_rt_act_emit_iso_bpf_ins/5, xa_rt_act_emit_iso_bpf_onto/1, xa_rt_act_emit_iso_rodata_onto/1, xa_rt_act_emit_iso_helpers_onto/1, xa_rt_act_emit_iso_time_wait_onto/1, xa_rt_act_emit_iso_write_timed_onto/1, xa_rt_act_emit_iso_read_timed_onto/1, xa_rt_act_emit_iso_p_chkforms_onto/1, xa_rt_act_emit_iso_parent_val_onto/1, xa_rt_act_emit_iso_parent_lim_enc_onto/1, xa_rt_act_emit_iso_cr_fb_onto/1, xa_rt_act_emit_iso_parent_spawn_onto/1, xa_rt_act_emit_iso_parent_io_onto/1, xa_rt_act_emit_iso_parent_dec_onto/1, xa_rt_act_emit_iso_parent_reap_onto/1, xa_rt_act_emit_iso_parent_errs_onto/1, xa_rt_act_emit_iso_parent_errs2_onto/1, xa_rt_act_emit_iso_set_rlimit_onto/1, xa_rt_act_emit_iso_worker_lock_onto/1, xa_rt_act_emit_iso_worker_run_onto/1, xa_rt_act_emit_iso_worker_pcatch_onto/1, xa_rt_act_emit_iso_worker_parse_onto/1, xa_rt_act_emit_iso_worker_fin_onto/1, xa_rt_act_emit_iso_sandbox_onto/1, xa_rt_emit_actors_all_onto/1]).

%% Execute an mmap syscall and abort via rt_io_err if it returns <= 0.
xa_rt_act_emit_mmap_chk_onto(Acc) ->
    xa_asm(Acc, syscall(), cmp_ri(0, 0), jcc("le", "rt_io_err")).

%% Enforce the 64 MiB message payload cap for rt_msg_alloc and define the non-fatal rt_msg_alloc_try entry.
xa_rt_act_emit_mslab_cap_onto(Acc) ->
    xa_asm(Acc, cmp_ri(7, 67108864), jcc("a", "rt_act_err_oob"), call("rt_msg_alloc_try"), cmp_ri(0, 0), jcc("e", "rt_io_err"), ret(), label("rt_msg_alloc_try"), cmp_ri(7, 67108864), jcc("a", "rt_mslab_oom"), add_ri(7, 4119)).

%% Execute a message-slab mmap syscall and jump to rt_mslab_oom on failure instead of aborting.
xa_rt_act_emit_mslab_mmap_try_onto(Acc) ->
    xa_asm(Acc, syscall(), cmp_ri(0, 0), jcc("le", "rt_mslab_oom")).

%% Emit the normal return and rt_mslab_oom (returns 0) tail for rt_msg_alloc_try.
xa_rt_act_emit_mslab_ret_oom_onto(Acc) ->
    xa_asm(Acc, ret(), label("rt_mslab_oom"), mov_ri(0, 0), ret()).

%% Define a concurrency builtin entry label that rejects actor/network spawning inside a sandbox (TLS[320]==2).
xa_rt_act_emit_sb_nospawn_onto(Lbl, Acc) ->
    xa_asm(Acc, label(Lbl), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_act_err_clone")).

%% Reserve stack space and call arch_prctl(ARCH_SET_GS) so a helper TCP thread owns its private TLS block.
xa_rt_act_emit_set_priv_gs_onto(Subsz, Acc) ->
    xa_asm(Acc, sub_ri(4, Subsz), mov_rr(6, 15), mov_ri(7, 4097), mov_ri(0, 158), syscall()).

%% Allocate a TCP receive message buffer via rt_msg_alloc_try, rolling back pending-byte reservations on OOM.
xa_rt_act_emit_tcl_msg_alloc_onto(Acc) ->
    xa_asm(Acc, call("rt_msg_alloc_try"), cmp_ri(0, 0), jcc("e", "rt_tcl_afail")).

%% Pre-allocate a monitor list node outside the target actor's spinlock to prevent lock-order/alloc deadlocks.
xa_rt_act_emit_mon_prealloc_lock_onto(Acc) ->
    xa_asm(Acc, call("rt_mon_alloc"), mov_mr(5, -80, 0), mov_rm(8, 5, -64), lea_rm(7, 8, 48)).

%% Unlock a dead target actor's spinlock and return the unused pre-allocated monitor node to the freelist.
xa_rt_act_emit_mon_unlk_free_onto(Acc) ->
    xa_asm(Acc, call("rt_act_spin_unlock"), mov_rm(7, 5, -80), call("rt_mon_free")).

%% Allocate a new peer-table entry outside rt_peer_lock, then re-lock and re-probe the hash chain against races.
xa_rt_act_emit_nco_new_alloc_onto(Acc) ->
    xa_asm(Acc, label("rt_nco_new"), lea_rip(7, "rt_peer_lock"), call("rt_act_spin_unlock"), mov_ri(7, 32), call("rt_perm_alloc"), mov_mr(5, -112, 0), lea_rip(7, "rt_peer_lock"), call("rt_act_spin_lock"), mov_rm(10, 5, -48), mov_rr(1, 10), and_ri(1, 255), lea_rip(8, "xa_bss_base"), add_ri(8, 44032), mov_rx64(0, 8, 1), label("rt_nco_refind"), cmp_ri(0, 0), jcc("e", "rt_nco_link"), mov_rm(2, 0, 0), cmp_rr(2, 10), jcc("e", "rt_nco_upd"), mov_rm(0, 0, 24), jmp("rt_nco_refind"), label("rt_nco_link"), mov_rm(0, 5, -112)).

%% Install a 4 KiB PROT_NONE guard page at the bottom of a pool worker's 2 MiB stack and store its stack-limit word.
xa_rt_act_emit_pei_save_stk_onto(Acc) ->
    xa_asm(Acc, mov_mr(5, -56, 0), mov_rr(7, 0), mov_ri(6, 4096), mov_ri(2, 0), mov_ri(0, 10), syscall(), cmp_ri(0, 0), jcc("l", "rt_pei_err_unmap"), mov_rm(6, 5, -56), mov_rr(8, 6), add_ri(8, 131072), mov_rr(9, 6), add_ri(9, 2097136), mov_mr(9, 0, 8)).

%% Install a 4 KiB PROT_NONE guard page at the bottom of a spawned actor's 2 MiB stack, unmapping on mprotect failure.
xa_rt_act_emit_spw_mprot_onto(Acc) ->
    xa_asm(Acc, mov_mr(5, -88, 0), mov_rr(7, 0), mov_ri(6, 4096), mov_ri(2, 0), mov_ri(0, 10), syscall(), cmp_ri(0, 0), jcc("ge", "rt_spw_mp_ok"), mov_rm(7, 5, -88), mov_ri(6, 2097152), mov_ri(0, 11), syscall(), jmp("rt_spw_map_fail"), label("rt_spw_mp_ok"), mov_rm(0, 5, -88)).

%% Store the spawned actor's stack guard floor (stack_base + 128 KiB) into TLS[65504] and active stack limit TLS[504].
xa_rt_act_emit_child_floor_onto(Acc) ->
    xa_asm(Acc, mov_rm(8, 14, 64), add_ri(8, 131072), mov_gsr(65504, 8), mov_gsr(504, 8)).

%% Load a pool worker's stack guard floor passed on its initial stack into TLS[65504] and TLS[504].
xa_rt_act_emit_pw_floor_onto(Acc) ->
    Buf = xa_asm(Acc, mov_rm(8, 5, 16)),
    xa_asm(Buf, mov_gsr(65504, 8), mov_gsr(504, 8)).

%% Emit the fast-path return and error-cleanup labels (unmap stack, unlock pool) for rt_pool_ensure_init.
xa_rt_act_emit_pei_errs_onto(Acc) ->
    xa_asm(Acc, ret(), label("rt_pei_err_unmap"), mov_rm(7, 5, -56), mov_ri(6, 2097152), mov_ri(0, 11), syscall(), label("rt_pei_err_unlk"), mov_rm(8, 5, -40), lea_rm(7, 8, 0), call("rt_act_spin_unlock"), jmp("rt_act_err_clone")).

%% Cap encoded message growth at 64 MiB before adding the 24-byte message-node header size.
xa_rt_act_emit_mres_precap_onto(Acc) ->
    xa_asm(Acc, cmp_ri(0, 67108864), jcc("a", "rt_act_err_oob"), add_ri(0, 24)).

%% Double a message buffer's capacity during rt_menc_reserve while enforcing the 64 MiB hard ceiling.
xa_rt_act_emit_mres_grow_cap_onto(Acc) ->
    xa_asm(Acc, shl_ri(8, 1), cmp_ri(8, 67108864), jcc("a", "rt_act_err_oob")).

%% Validate the 64 MiB limit and add header+page rounding bytes before mmap'ing a zero-copy shared binary.
xa_rt_act_emit_sbin_cap_onto(Acc) ->
    xa_asm(Acc, cmp_ri(6, 67108864), jcc("a", "rt_act_err_oob"), add_ri(6, 4128)).

%% Unpack the remote-wire flag (bit 62) and 32-bit payload length from a message header into TLS[464]/r9 and reset nesting depth.
xa_rt_act_emit_mdec_hdr_onto(Acc) ->
    xa_asm(Acc, mov_rm(9, 7, 16), mov_rr(1, 9), shr_ri(1, 62), and_ri(1, 1), mov_gsr(464, 1), mov_ri(1, 4294967295), and_rr(9, 1), mov_ri(1, 0), mov_gsr(456, 1), mov_rgs(1, 464)).

%% Forbid local zero-copy shared-binary pointer tags (wire opcode 10) inside untrusted remote TCP messages.
xa_rt_act_emit_mdv_chk10_rem_onto(Acc) ->
    xa_asm(Acc, jcc("ne", "rt_mdv_chk3"), mov_rgs(1, 464), cmp_ri(1, 0), jcc("ne", "rt_act_err_msg")).

%% Validate that a decoded BigInt wire sign word is strictly +1 or -1.
xa_rt_act_emit_mdb_sign_chk_onto(Acc) ->
    xa_asm(Acc, mov_rm(0, 8, 0), cmp_ri(0, 1), jcc("e", "rt_mdb_sgn_ok"), cmp_ri(0, -1), jcc("ne", "rt_act_err_msg"), label("rt_mdb_sgn_ok")).

%% Validate that a decoded BigInt wire limb count is in 1..65536 before computing byte size.
xa_rt_act_emit_mdb_nlimbs_chk_onto(Acc) ->
    xa_asm(Acc, mov_rx32(2, 8, 1), cmp_ri(2, 0), jcc("e", "rt_act_err_msg"), cmp_ri(2, 65536), jcc("a", "rt_act_err_msg")).

%% Verify the decoded BigInt's most-significant limb is non-zero (canonical representation) and stays in bounds.
xa_rt_act_emit_mdb_toplimb_chk_onto(Acc) ->
    xa_asm(Acc, jcc("a", "rt_act_err_msg"), mov_rm(8, 5, -72), mov_rm(1, 5, -48), sub_ri(1, 1), mov_rx32(0, 8, 1), cmp_ri(0, 0), jcc("e", "rt_act_err_msg")).

%% Tag a freshly decoded BigInt (tag 6) and normalize it through rt_big_norm so small values demote to fixnums.
xa_rt_act_emit_mdb_norm_onto(Acc) ->
    xa_asm(Acc, add_ri(0, 6), mov_rr(7, 0), call("rt_big_norm")).

%% Increment and cap message-decoder recursion depth at 256 in TLS[456] before entering a GC-scannable frame.
xa_rt_act_emit_mdec_pro_inc_onto(Nsave, Extra, Acc) ->
    xa_asm(Acc, mov_rgs(11, 456), add_ri(11, 1), cmp_ri(11, 256), jcc("a", "rt_act_err_msg"), mov_gsr(456, 11), xa_rt_pro_with(Nsave, Extra)).

%% Decrement message-decoder recursion depth in TLS[456] on exit and emit the standard GC frame epilogue.
xa_rt_act_emit_mdec_epi_dec_onto(Lbl, Acc) ->
    xa_asm(Acc, mov_rgs(11, 456), cmp_ri(11, 0), jcc("le", Lbl), sub_ri(11, 1), mov_gsr(456, 11), label(Lbl), 'xa-rt-epi-onto').

%% Verify a decoded vector's element count cannot exceed remaining payload bytes (at least 1 byte per element).
xa_rt_act_emit_mdvec_cnt_chk_onto(Acc) ->
    xa_asm(Acc, mov_rx32(2, 8, 1), mov_rr(1, 9), sub_rr(1, 10), cmp_rr(2, 1), jcc("a", "rt_act_err_msg")).

%% Verify a decoded map's pair count cannot exceed half the remaining payload bytes (at least 2 bytes per entry).
xa_rt_act_emit_mdmap_cnt_chk_onto(Acc) ->
    xa_asm(Acc, mov_rx32(2, 8, 1), mov_rr(1, 9), sub_rr(1, 10), shr_ri(1, 1), cmp_rr(2, 1), jcc("a", "rt_act_err_msg")).

%% Unlink an exiting actor from the global PID hash table before acquiring its mailbox spinlock.
xa_rt_act_emit_aec_unlink_onto(Acc) ->
    xa_asm(Acc, mov_rr(7, 8), call("rt_actor_unlink"), mov_rm(8, 5, -56), lea_rm(7, 8, 48)).

%% Return a consumed monitor node to the pool and look up the watching actor's PID during exit notification.
xa_rt_act_emit_aec_mon_free_lookup_onto(Acc) ->
    xa_asm(Acc, push(7), mov_rr(7, 8), call("rt_mon_free"), pop(7), call("rt_actor_lookup")).

%% Deliver a (down pid reason) message atomically if the watcher is still alive, freeing the message if already dead.
xa_rt_act_emit_aec_push_safe_onto(Acc) ->
    xa_asm(Acc, push(6), call("rt_actor_send_if_alive"), pop(7), cmp_ri(0, 0), jcc("ne", "rt_aec_ps_ok"), call("rt_msg_free"), label("rt_aec_ps_ok")).

%% Atomically swap out an exiting actor's MPSC LIFO head under its spinlock so no concurrent sender can leak messages.
xa_rt_act_emit_aec_drain_lock_onto(Acc) ->
    xa_asm(Acc, lea_rm(7, 8, 48), call("rt_act_spin_lock"), mov_rm(8, 5, -56), mov_ri(1, 0), lock_xchg_mr(8, 16, 1), push(1), lea_rm(7, 8, 48), call("rt_act_spin_unlock"), pop(1)).

%% Enqueue a message via rt_actor_send_if_alive and jump to the drop-and-free label if the recipient died.
xa_rt_act_emit_send_safe_onto(Droplbl, Acc) ->
    xa_asm(Acc, call("rt_actor_send_if_alive"), cmp_ri(0, 0), jcc("e", Droplbl)).

%% Prepare Linux accept4(SOCK_CLOEXEC) flags and syscall number 288 for the TCP listener loop.
xa_rt_act_emit_accept4_onto(Acc) ->
    Buf = xa_asm(Acc, mov_ri(10, 524288)),
    xa_asm(Buf, mov_ri(0, 288)).

%% Register an accepted TCP fd in the 32-slot pre-auth handshake table (evicting idle handshakes if full).
xa_rt_act_emit_tal_cap_onto(Acc) ->
    xa_asm(Acc, mov_rr(3, 0), mov_rr(7, 0), call("rt_hs_reg"), cmp_ri(0, 0), jcc("e", "rt_tal_nsl")).

%% accept4 failure (rax < 0, not EINTR): only a dead listener (EBADF -9, EINVAL -22, ENOTSOCK -88) ends the accept thread.
%% Every other errno (EMFILE/ENFILE/ENOBUFS/ENOMEM/ECONNABORTED/EPROTO/EPERM/EAGAIN/...) is transient: nanosleep 50 ms
%% (timespec built on the thread stack, rsp restored) and retry, so fd exhaustion can never permanently kill the listener.
xa_rt_act_emit_tal_err_onto(Acc) ->
    xa_asm(Acc, label("rt_tal_err"), cmp_ri(0, -9), jcc("e", "rt_tal_exit"), cmp_ri(0, -22), jcc("e", "rt_tal_exit"), cmp_ri(0, -88), jcc("e", "rt_tal_exit"), sub_ri(4, 16), mov_ri(0, 0), mov_mr(4, 0, 0), mov_ri(0, 50000000), mov_mr(4, 8, 0), mov_rr(7, 4), mov_ri(6, 0), mov_ri(0, 35), syscall(), add_ri(4, 16), jmp("rt_tal_loop")).

%% Release a pre-auth handshake slot before closing a socket whose worker-thread setup failed.
xa_rt_act_emit_tal_clfd_dec_onto(Acc) ->
    xa_asm(Acc, label("rt_tal_clfd"), mov_rr(7, 3), call("rt_hs_rel"), label("rt_tal_nsl")).

%% Remote-mailbox backpressure, accounted per connection with a process-wide safety limit.
%% Each TCP-delivered message node is charged its node size (4 KiB for small messages) from the moment a connection reader
%% accepts the frame until rt_msg_free releases it (received, dropped, or its actor exited). A reader first reserves the size
%% in its CONNECTION's counter (rt_conn_pend[idx]); if that connection would hold more than xa-rt-act-remote-conn-max of
%% undelivered bytes it undoes the reservation and waits, so one actor that never calls recv stalls only the connections
%% feeding it, never the other peers. The reservation is then added to the process-wide counter rt_remote_pend, capped at
%% xa-rt-act-remote-pend-max, except that a connection holding at most xa-rt-act-remote-conn-reserve (256 KiB) after the
%% frame is admitted while the process-wide total stays within pend-max + xa-rt-act-remote-exempt-pool (32 MiB, shared), so
%% flooders that fill the outer cap cannot starve a quiet peer (head-of-line blocking) yet the total is a hard bound.
%% A connection with nothing outstanding always gets its next frame under the per-connection cap, so a single frame larger
%% than that cap (frames are <= 16 MiB, i.e. up to 16 MiB + 4 KiB of node) is accepted whole when the connection is empty.
%% Worst-case queued remote memory, live AND orphaned (bytes of closed connections still queued stay charged globally) =
%% pend-max + exempt pool = 256 MiB + 32 MiB = 288 MiB, hard; readers beyond it wait and are dropped after 30 s. Each
%% connection stays within max(conn-max, one frame) (16 MiB + 4 KiB).
%% While blocked the reader polls its socket with an exponential back-off (1 ms doubling to 50 ms; POLLERR/POLLHUP/POLLNVAL,
%% or a peer FIN with fewer unread bytes than the frame still needs, close the connection) and gives up after
%% xa-rt-act-remote-block-ms (30 s) without making progress: the connection is closed, so a peer whose target actors do not
%% consume for that long is disconnected and its reader thread, handshake budget and counter slot are released
%% (a reader blocked behind unread data could otherwise never notice a dead peer).
%% The message node header (+16) carries (1<<62 remote marker) | (1<<61 accounted) | (slot token << 32) | payload length,
%% token = generation << 8 | slot index, so the release path credits the right counter even after the connection thread
%% exited: counters live in a static table rt_conn_pend (word = pending bytes in bits 0..39 | generation in bits 48..60 |
%% in-use flag bit 62). A connection claims any slot whose flag is clear after its handshake (bumping the generation and
%% zeroing the count) and clears the flag when its thread exits, so a slot is reusable as soon as its connection is gone
%% even if undelivered messages remain: those carry the old generation, so their release is ignored by the slot (they stay
%% charged to the global counter until freed, which keeps total memory bounded). Slot 0 (gen 0) is only a fallback.
xa_rt_act_remote_pend_max() ->
    268435456.

%% Per-connection undelivered remote-mailbox byte cap (16 MiB) preventing one stalled actor from blocking other peers.
xa_rt_act_remote_conn_max() ->
    16777216.

%% Per-connection reserve threshold (256 KiB) allowed into the shared exempt pool so flooders cannot starve quiet peers.
xa_rt_act_remote_conn_reserve() ->
    262144.

%% Maximum milliseconds (30 s) a TCP connection reader waits on backpressure before disconnecting a stalled peer.
xa_rt_act_remote_block_ms() ->
    30000.

%% Shared global headroom (32 MiB) above remote-pend-max reserved for low-usage connections.
xa_rt_act_remote_exempt_pool() ->
    33554432.

%% Enforce the 16 MiB TCP frame limit, reserve per-connection and global backpressure quotas, and poll/backoff on stall.
xa_rt_act_emit_tcl_len_cap_onto(Acc) ->
    Mx = xa_rt_act_remote_pend_max(),
    Xmx = (xa_rt_act_remote_pend_max() + xa_rt_act_remote_exempt_pool()),
    Cmx = xa_rt_act_remote_conn_max(),
    Rsv = xa_rt_act_remote_conn_reserve(),
    Blk = xa_rt_act_remote_block_ms(),
    xa_asm(Acc, mov_rx32(3, 4, 1), cmp_ri(3, 16777216), jcc("a", "rt_tcl_exit"), label("rt_tcl_resv"), mov_rr(9, 3), add_ri(9, 4119), and_ri(9, -4096), mov_rm(10, 4, 32), and_ri(10, 255), shl_ri(10, 3), lea_rip(8, "rt_conn_pend"), add_rr(8, 10), mov_rr(1, 9), lock_xadd_mr(8, 0, 1), mov_ri(10, 1099511627775), and_rr(1, 10), mov_rr(11, 1), add_rr(1, 9), cmp_ri(1, Cmx), jcc("le", "rt_tcl_resv_c"), cmp_ri(11, 0), jcc("e", "rt_tcl_resv_c"), mov_ri(1, 0), sub_rr(1, 9), lock_xadd_mr(8, 0, 1), jmp("rt_tcl_wait"), label("rt_tcl_resv_c"), mov_rr(2, 1), lea_rip(10, "rt_remote_pend"), mov_rr(1, 9), lock_xadd_mr(10, 0, 1), add_rr(1, 9), cmp_ri(1, Mx), jcc("le", "rt_tcl_resv_ok"), cmp_ri(2, Rsv), jcc("g", "rt_tcl_resv_no"), cmp_ri(1, Xmx), jcc("le", "rt_tcl_resv_ok"), label("rt_tcl_resv_no"), mov_ri(1, 0), sub_rr(1, 9), lock_xadd_mr(10, 0, 1), mov_ri(1, 0), sub_rr(1, 9), lock_xadd_mr(8, 0, 1), label("rt_tcl_wait"), mov_rm(1, 4, 40), cmp_ri(1, Blk), jcc("ae", "rt_tcl_exit"), mov_rm(2, 4, 48), add_rr(1, 2), mov_mr(4, 40, 1), mov_rr(1, 2), add_rr(1, 1), cmp_ri(1, 50), jcc("be", "rt_tcl_wclamp"), mov_ri(1, 50), label("rt_tcl_wclamp"), mov_mr(4, 48, 1), sub_ri(4, 16), mov_ri(1, 8192), shl_ri(1, 32), or_rr(1, 14), mov_mr(4, 0, 1), mov_rr(7, 4), mov_ri(6, 1), mov_ri(0, 7), syscall(), mov_rm(1, 4, 0), shr_ri(1, 48), add_ri(4, 16), cmp_ri(0, 0), jcc("e", "rt_tcl_resv"), jcc("g", "rt_tcl_wrdy"), cmp_ri(0, -4), jcc("e", "rt_tcl_resv"), jmp("rt_tcl_exit"), label("rt_tcl_wrdy"), test_ri(1, 56), jcc("ne", "rt_tcl_exit"), test_ri(1, 8192), jcc("e", "rt_tcl_resv"), sub_ri(4, 16), mov_ri(0, 0), mov_mr(4, 0, 0), mov_rr(7, 14), mov_ri(6, 21531), mov_rr(2, 4), mov_ri(0, 16), syscall(), mov_ri(8, 0), mov_rx32(1, 4, 8), add_ri(4, 16), cmp_rr(1, 3), jcc("l", "rt_tcl_exit"), mov_rm(2, 4, 48), mov_rr(7, 4), mov_ri(6, 0), mov_ri(0, 7), syscall(), jmp("rt_tcl_resv"), label("rt_tcl_resv_ok"), mov_ri(1, 0), mov_mr(4, 40, 1), mov_ri(1, 1), mov_mr(4, 48, 1)).

%% Stamp a received TCP message header (+16) with remote (bit 62), accounted (bit 61), slot token, and payload length.
xa_rt_act_emit_tcl_mark_rem_onto(Acc) ->
    xa_asm(Acc, mov_ri(1, 1), shl_ri(1, 62), or_rr(1, 3), mov_rm(2, 4, 32), shl_ri(2, 32), or_rr(1, 2), mov_ri(2, 1), shl_ri(2, 61), or_rr(1, 2), mov_mr(0, 16, 1)).

%% Roll back pending-byte reservations on alloc failure, clear the connection slot's in-use bit, and decrement rt_tcp_conn_cnt.
xa_rt_act_emit_tcl_exit_dec_onto(Acc) ->
    xa_asm(Acc, label("rt_tcl_afail"), mov_rr(9, 3), add_ri(9, 4119), and_ri(9, -4096), mov_ri(1, 0), sub_rr(1, 9), lea_rip(8, "rt_remote_pend"), lock_xadd_mr(8, 0, 1), mov_ri(1, 0), sub_rr(1, 9), mov_rm(10, 4, 32), and_ri(10, 255), shl_ri(10, 3), lea_rip(8, "rt_conn_pend"), add_rr(8, 10), lock_xadd_mr(8, 0, 1), label("rt_tcl_exit"), mov_rm(10, 4, 32), and_ri(10, 255), cmp_ri(10, 0), jcc("e", "rt_tcl_nocl"), shl_ri(10, 3), lea_rip(8, "rt_conn_pend"), add_rr(8, 10), mov_ri(1, 0), mov_ri(9, 1), shl_ri(9, 62), sub_rr(1, 9), lock_xadd_mr(8, 0, 1), label("rt_tcl_nocl"), lea_rip(8, "rt_tcp_conn_cnt"), mov_ri(1, -1), lock_xadd_mr(8, 0, 1), label("rt_tcl_nodec")).

%% Registry entries are stable once published. Drop the registry lock before
%% taking the connection lock, which can be held while writing a frame.
xa_rt_act_emit_nco_upd_lock_onto(Acc) ->
    xa_asm(Acc, push(0), lea_rip(7, "rt_peer_lock"), call("rt_act_spin_unlock"), lea_rm(7, 0, 16), call("rt_act_spin_lock"), mov_rm(0, 4, 0), mov_rm(11, 0, 8)).

%% Release an existing peer entry's stream spinlock after hot-swapping its TCP socket fd.
xa_rt_act_emit_nco_upd_unlk_onto(Acc) ->
    xa_asm(Acc, label("rt_nco_upd_unlk"), pop(0), lea_rm(7, 0, 16), call("rt_act_spin_unlock"), jmp("rt_nco_ok")).

%% Enforce the 1,048,576-element parallel-job cap before computing 16-byte input/output array sizing.
xa_rt_act_emit_pmap_jcap_onto(Acc) ->
    xa_asm(Acc, cmp_ri(6, 1048576), jcc("a", "rt_act_err_oob"), shl_ri(6, 4)).

%% Load the base address of the global thread-pool state structure at xa_bss_base + 46592.
xa_rt_act_emit_load_pool_onto(Reg, Acc) ->
    xa_asm(Acc, lea_rip(Reg, "xa_bss_base"), add_ri(Reg, 46592)).

%% Invoke Linux futex(2) (syscall 202) with the given private wait/wake op and null/unused tail arguments.
xa_rt_act_emit_futex_onto(OpVal, Acc) ->
    xa_asm(Acc, mov_ri(6, OpVal), mov_ri(10, 0), mov_ri(8, 0), mov_ri(9, 0), mov_ri(0, 202), syscall()).

%% Return the 43 TLS offsets saved and restored when a caller thread temporarily steals work on a scratch heap.
xa_rt_act_steal_gs_list() ->
    [16, 24, 32, 40, 48, 56, 64, 72, 80, 88, 96, 120, 128, 136, 144, 152, 160, 168, 176, 184, 192, 200, 208, 224, 232, 240, 248, 256, 272, 320, 344, 352, 360, 376, 384, 392, 432, 504, 65480, 65488, 65496, 312, 65472].

%% Set or clear held-lock tracking bits in TLS[432] so actor unwinds can release any held runtime spinlocks.
xa_rt_act_emit_gs432_mask_onto(IsOr, Imm, Acc) ->
    Buf = xa_asm(Acc, mov_rgs(0, 432)),
    Buf_1 = case (IsOr == 0) of
        true -> xa_asm(Buf, and_ri(0, Imm));
        false -> xa_asm(Buf, or_ri(0, Imm))
    end,
    xa_asm(Buf_1, mov_gsr(432, 0)).

%% Non-blockingly try-acquire a thread-pool level lock via lock-xchg, recording ownership in TLS[432].
xa_rt_act_emit_pool_trylock_onto(Off, Tmp, Bit, BusyLbl, Acc) ->
    xa_asm(Acc, mov_ri(Tmp, 1), lock_xchg_mr(8, Off, Tmp), cmp_ri(Tmp, 0), jcc("ne", BusyLbl), xa_rt_act_emit_gs432_mask_onto(1, Bit)).

%% Release a thread-pool level lock off r8 and clear its ownership bit in TLS[432].
xa_rt_act_emit_pool_unlock_r8_onto(Off, Mask, Acc) ->
    xa_asm(Acc, mov_ri(0, 0), mov_mr(8, Off, 0), xa_rt_act_emit_gs432_mask_onto(0, Mask)).

%% Save or restore up to 64 active arena stack frames (TLS+63424) across a thread-pool work-steal heap swap.
xa_rt_act_emit_arena_xfer_onto(IsSave, Pfx, Acc) ->
    Lok = (Pfx ++ "_aok"),
    Ldone = (Pfx ++ "_adone"),
    Buf = xa_asm(Acc, mov_rgs(1, 65496)),
    Buf_1 = xa_asm(Buf, cmp_ri(1, 0)),
    Buf_2 = xa_asm(Buf_1, jcc("le", Ldone)),
    Buf_3 = xa_asm(Buf_2, cmp_ri(1, 64)),
    Buf_4 = xa_asm(Buf_3, jcc("be", Lok)),
    Buf_5 = xa_asm(Buf_4, mov_ri(1, 64)),
    Buf_6 = xa_asm(Buf_5, label(Lok)),
    Buf_7 = xa_asm(Buf_6, shl_ri(1, 2)),
    Buf_8 = case (IsSave == 0) of
        true -> xa_asm(Buf_7, mov_rm(6, 6, 72), mov_rgs(0, 0), lea_rm(7, 0, 63424));
        false -> xa_asm(Buf_7, push(7), push(6), mov_rm(7, 6, 72), mov_rgs(0, 0), lea_rm(6, 0, 63424))
    end,
    Buf_9 = xa_asm(Buf_8, rep_movsq()),
    Buf_10 = case (IsSave == 0) of
        true -> Buf_9;
        false -> xa_asm(Buf_9, pop(6), pop(7))
    end,
    xa_asm(Buf_10, label(Ldone)).

%% Return the 11 TLS offsets (error/catch/sandbox/stack-limit) saved and restored around inline future execution.
xa_rt_act_catch_gs_list() ->
    [200, 208, 224, 320, 344, 352, 360, 376, 384, 392, 504].

%% Unroll TLS-to-memory saves for a list of GS offsets at fixed stride from a base register.
xa_rt_act_save_gs_list(Lst, Base, Disp, Step, Tmp, Acc) ->
    case (Lst =:= nil orelse Lst =:= []) of
        true -> Acc;
        false -> xa_rt_act_save_gs_list(al_cdr(Lst), Base, (Disp + Step), Step, Tmp, xa_asm(Acc, mov_rgs(Tmp, al_car(Lst)), mov_mr(Base, Disp, Tmp)))
    end.

%% Unroll memory-to-TLS restores for a list of GS offsets at fixed stride from a base register.
xa_rt_act_rst_gs_list(Lst, Base, Disp, Step, Tmp, Acc) ->
    case (Lst =:= nil orelse Lst =:= []) of
        true -> Acc;
        false -> xa_rt_act_rst_gs_list(al_cdr(Lst), Base, (Disp + Step), Step, Tmp, xa_asm(Acc, mov_rm(Tmp, Base, Disp), mov_gsr(al_car(Lst), Tmp)))
    end.

%% Load a constant into a scratch register and write it to every GS offset in a list.
xa_rt_act_set_gs_list(Lst, Reg, Val, Acc) ->
    Buf = xa_asm(Acc, mov_ri(Reg, Val)),
    xa_rt_act_set_gs_loop(Lst, Reg, Buf).

%% Tail-recursively emit mov-gsr stores initializing each listed TLS slot from a register.
xa_rt_act_set_gs_loop(Lst, Reg, Acc) ->
    case (Lst =:= nil orelse Lst =:= []) of
        true -> Acc;
        false -> xa_rt_act_set_gs_loop(al_cdr(Lst), Reg, xa_asm(Acc, mov_gsr(al_car(Lst), Reg)))
    end.

%% Clamp detected CPU affinity count minus 1 into [1, 7] pool workers (default 3 on sched_getaffinity failure).
xa_rt_act_emit_pei_ncpu_clamp_onto(Acc) ->
    xa_asm(Acc, label("rt_pei_cntcpuset_done"), cmp_ri(0, 1), jcc("le", "rt_pei_nw_one"), sub_ri(0, 1), cmp_ri(0, 7), jcc("be", "rt_pei_nw_set"), mov_ri(0, 7), jmp("rt_pei_nw_set"), label("rt_pei_nw_one"), mov_ri(0, 1), jmp("rt_pei_nw_set"), label("rt_pei_nw_fallback"), mov_ri(0, 3), label("rt_pei_nw_set"), mov_mr(5, -64, 0), mov_rm(8, 5, -40), mov_mr(8, 16, 0)).

%% Query Linux sched_getaffinity(204) and popcnt the CPU mask to size the thread pool automatically.
xa_rt_act_emit_pei_ncpu_onto(Acc) ->
    xa_asm(Acc, lea_rm(8, 5, -192), mov_ri(9, 0), mov_ri(0, 0), label("rt_pei_zcpuset"), cmp_ri(9, 16), jcc("ae", "rt_pei_zcpuset_done"), mov_xr64(8, 9, 0), add_ri(9, 1), jmp("rt_pei_zcpuset"), label("rt_pei_zcpuset_done"), mov_ri(0, 204), mov_ri(7, 0), mov_ri(6, 128), lea_rm(2, 5, -192), syscall(), cmp_ri(0, 0), jcc("le", "rt_pei_nw_fallback"), lea_rm(8, 5, -192), mov_ri(9, 0), mov_ri(0, 0), label("rt_pei_cntcpuset"), cmp_ri(9, 16), jcc("ae", "rt_pei_cntcpuset_done"), mov_rx64(10, 8, 9), popcnt_rr(10, 10), add_rr(0, 10), add_ri(9, 1), jmp("rt_pei_cntcpuset"), fun xa_rt_act_emit_pei_ncpu_clamp_onto/1).

%% Task/future entry. gs:208 is reset to the caller's own innermost catch-return record (saved at rbp+sv208) instead of 0:
%% zeroing it made the task's first catch-return land on the table base and overwrite the caller's outermost record
%% (tasks run on a borrowed caller thread by pmap/pfold/future/force). When the thread already has records a barrier
%% record is pushed so (return-val ...) inside the task cannot unwind into the caller's frames; on a clean thread
%% (gs:208 == 0, pool workers, actors) no barrier is needed and return-val hits the "outside catch-return" error.
xa_rt_act_emit_catch_install_onto(CatchLbl, Sv208, Acc) ->
    xa_asm(Acc, mov_rm(0, 5, Sv208), mov_gsr(208, 0), mov_gsr(344, 5), mov_gsr(352, 4), lea_rip(0, CatchLbl), mov_gsr(360, 0), mov_gsr(376, 3), mov_gsr(384, 14), mov_gsr(392, 15), mov_rgs(0, 65504), mov_gsr(504, 0), mov_ri(0, 3), mov_gsr(320, 0), mov_rgs(0, 208), cmp_ri(0, 0), jcc("e", (CatchLbl ++ "_nb")), call("rt_catch_barrier_task"), label((CatchLbl ++ "_nb"))).

%% Partition N elements evenly into K packed (start<<32 | end) chunk descriptors for parallel map/fold.
xa_rt_act_emit_chunk_bounds_onto(Pfx, Acc) ->
    Lp = (Pfx ++ "_cbl"),
    Ld = (Pfx ++ "_cbd"),
    xa_asm(Acc, mov_ri(1, 0), mov_ri(11, 0), label(Lp), cmp_rr(11, 10), jcc("ae", Ld), mov_rr(0, 11), add_ri(0, 1), mov_ri(2, 0), mul_r(9), div_r(10), mov_rr(7, 1), shl_ri(7, 32), or_rr(7, 0), mov_xr64(8, 11, 7), mov_rr(1, 0), add_ri(11, 1), jmp(Lp), label(Ld)).

%% Emit rt_actor_send_if_alive (atomic alive-check+enqueue) and rt_actor_unlink (remove from 1024-bucket PID table).
xa_rt_act_emit_sec_rt_onto(Acc) ->
    xa_asm(Acc, label("rt_actor_send_if_alive"), push(5), mov_rr(5, 4), sub_ri(4, 16), mov_mr(5, -8, 7), mov_mr(5, -16, 6), lea_rm(7, 7, 48), call("rt_act_spin_lock"), mov_rm(8, 5, -8), mov_rm(1, 8, 40), cmp_ri(1, 0), jcc("e", "rt_asia_dead"), mov_rr(7, 8), mov_rm(6, 5, -16), call("rt_actor_push_msg"), mov_rm(8, 5, -8), lea_rm(7, 8, 48), call("rt_act_spin_unlock"), mov_ri(0, 1), mov_rr(4, 5), pop(5), ret(), label("rt_asia_dead"), lea_rm(7, 8, 48), call("rt_act_spin_unlock"), mov_ri(0, 0), mov_rr(4, 5), pop(5), ret(), label("rt_actor_unlink"), push(5), mov_rr(5, 4), sub_ri(4, 16), mov_mr(5, -8, 7), lea_rip(7, "rt_actor_lock"), call("rt_act_spin_lock"), mov_rm(10, 5, -8), mov_rm(1, 10, 0), and_ri(1, 1023), lea_rip(8, "xa_bss_base"), add_ri(8, 35840), mov_rx64(0, 8, 1), mov_ri(2, 0), label("rt_aul_loop"), cmp_ri(0, 0), jcc("e", "rt_aul_done"), cmp_rr(0, 10), jcc("e", "rt_aul_found"), mov_rr(2, 0), mov_rm(0, 0, 8), jmp("rt_aul_loop"), label("rt_aul_found"), mov_rm(11, 0, 8), cmp_ri(2, 0), jcc("ne", "rt_aul_prev"), mov_xr64(8, 1, 11), jmp("rt_aul_done"), label("rt_aul_prev"), mov_mr(2, 8, 11), label("rt_aul_done"), lea_rip(7, "rt_actor_lock"), call("rt_act_spin_unlock"), mov_rr(4, 5), pop(5), ret(), fun xa_rt_act_emit_mon_pool_onto/1).

%% Emit lock-protected freelist allocator rt_mon_alloc / rt_mon_free for 16-byte actor monitor records.
xa_rt_act_emit_mon_pool_onto(Acc) ->
    xa_asm(Acc, label("rt_mon_alloc"), lea_rip(7, "rt_mon_fl_lock"), call("rt_act_spin_lock"), mov_rrip(0, "rt_mon_freelist"), cmp_ri(0, 0), jcc("e", "rt_ma_new"), mov_rm(1, 0, 8), mov_ripr("rt_mon_freelist", 1), lea_rip(7, "rt_mon_fl_lock"), call("rt_act_spin_unlock"), ret(), label("rt_ma_new"), lea_rip(7, "rt_mon_fl_lock"), call("rt_act_spin_unlock"), mov_ri(7, 16), jmp("rt_perm_alloc"), label("rt_mon_free"), mov_rr(10, 7), lea_rip(7, "rt_mon_fl_lock"), call("rt_act_spin_lock"), mov_rrip(1, "rt_mon_freelist"), mov_mr(10, 8, 1), mov_ripr("rt_mon_freelist", 10), lea_rip(7, "rt_mon_fl_lock"), call("rt_act_spin_unlock"), ret()).

%% Emit actor error stubs, spinlocks, rt_cpend_claim connection-slot allocator, and PID builtins (make-pid, pid?, self).
xa_rt_act_emit_locks_pids_onto(Acc) ->
    xa_asm(Acc, label("rt_act_err_not_num"), lea_rip(7, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_act_err_oob"), lea_rip(7, "rt_msg_oob"), jmp("rt_fatal"), label("rt_act_err_pid_range"), lea_rip(7, "rt_msg_pid_range"), jmp("rt_fatal"), label("rt_act_err_not_pid"), lea_rip(7, "rt_msg_not_pid"), jmp("rt_fatal"), label("rt_act_err_not_fn"), lea_rip(7, "rt_msg_not_fn"), jmp("rt_fatal"), label("rt_act_err_not_str"), lea_rip(7, "rt_msg_not_str"), jmp("rt_fatal"), label("rt_err_not_future"), lea_rip(7, "rt_msg_not_fut"), jmp("rt_fatal"), label("rt_act_err_msg"), mov_rgs(0, 65512), cmp_ri(0, 0), jcc("ne", "rt_mdec_remote_reject"), lea_rip(7, "rt_msg_msg_err"), jmp("rt_fatal"), label("rt_act_err_clone"), lea_rip(7, "rt_msg_clone_err"), jmp("rt_fatal"), label("rt_act_err_net"), lea_rip(7, "rt_msg_net_err"), jmp("rt_fatal"), label("rt_act_ret_nil"), mov_ri(0, 7), ret(), label("rt_act_ret_t"), mov_rrip(0, "rt_val_t"), ret(), label("rt_act_spin_lock"), mov_ri(9, 1), lock_xchg_mr(7, 0, 9), cmp_ri(9, 0), jcc("e", "rt_asl_done"), pause(), jmp("rt_act_spin_lock"), label("rt_asl_done"), ret(), label("rt_act_spin_unlock"), mov_ri(9, 0), mov_mr(7, 0, 9), ret(), label("rt_cpend_claim"), lea_rip(8, "rt_conn_pend"), lea_rip(10, "rt_cpend_next"), mov_ri(1, 1), lock_xadd_mr(10, 0, 1), and_ri(1, 255), mov_rr(10, 1), cmp_ri(10, 0), jcc("ne", "rt_cpc_s0"), mov_ri(10, 1), label("rt_cpc_s0"), mov_ri(2, 0), label("rt_cpc_loop"), cmp_ri(2, 255), jcc("ae", "rt_cpc_shared"), mov_rr(7, 10), shl_ri(7, 3), add_rr(7, 8), mov_rm(0, 7, 0), mov_rr(11, 0), shr_ri(11, 62), test_ri(11, 1), jcc("ne", "rt_cpc_next"), mov_rr(1, 0), shr_ri(1, 48), add_ri(1, 1), and_ri(1, 8191), mov_rr(9, 1), shl_ri(9, 48), mov_ri(11, 1), shl_ri(11, 62), or_rr(9, 11), lock_cmpxchg_mr(7, 0, 9), jcc("e", "rt_cpc_got"), label("rt_cpc_next"), add_ri(10, 1), cmp_ri(10, 256), jcc("b", "rt_cpc_n2"), mov_ri(10, 1), label("rt_cpc_n2"), add_ri(2, 1), jmp("rt_cpc_loop"), label("rt_cpc_got"), shl_ri(1, 8), or_rr(1, 10), mov_rr(0, 1), ret(), label("rt_cpc_shared"), mov_ri(0, 0), ret(), label("rt_b_make_pid"), mov_ri(1, 16), call("rt_sb_chk_cap"), test_ri(7, 7), jcc("ne", "rt_act_err_pid_range"), test_ri(6, 7), jcc("ne", "rt_act_err_pid_range"), sar_ri(7, 3), sar_ri(6, 3), mov_ri(0, 4294967295), cmp_rr(7, 0), jcc("a", "rt_act_err_pid_range"), cmp_rr(6, 0), jcc("a", "rt_act_err_pid_range"), shl_ri(7, 32), mov_rr32(6, 6), or_rr(7, 6), xa_rt_pro_with(3, 16), mov_mr(5, -40, 7), mov_ri(7, 16), call("rt_alloc"), mov_ri(1, 4168), mov_mr(0, 0, 1), mov_rm(2, 5, -40), mov_mr(0, 8, 2), add_ri(0, 5), 'xa-rt-epi-onto', label("rt_b_pidp"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_act_ret_nil"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 72), jcc("e", "rt_act_ret_t"), jmp("rt_act_ret_nil"), label("rt_b_self"), mov_ri(1, 32), call("rt_sb_chk_cap"), xa_rt_pro_with(3, 16), mov_rgs(8, 8), mov_rr32(8, 8), mov_rrip(9, "rt_node_id"), shl_ri(9, 32), or_rr(8, 9), mov_mr(5, -40, 8), mov_ri(7, 16), call("rt_alloc"), mov_ri(1, 4168), mov_mr(0, 0, 1), mov_rm(2, 5, -40), mov_mr(0, 8, 2), add_ri(0, 5), 'xa-rt-epi-onto').

%% Emit rt_msg_alloc/rt_msg_free: 4 KiB 256-entry message slab cache, large mmap fallback, and generation-checked backpressure release.
xa_rt_act_emit_msg_slab_onto(Acc) ->
    xa_asm(Acc, label("rt_msg_alloc"), fun xa_rt_act_emit_mslab_cap_onto/1, and_ri(7, -4096), cmp_ri(7, 4096), jcc("ne", "rt_mslab_mmap"), lea_rip(8, "xa_bss_base"), add_ri(8, 46080), lea_rm(7, 8, 16), call("rt_act_spin_lock"), mov_rm(0, 8, 0), cmp_ri(0, 0), jcc("e", "rt_mslab_empty"), mov_rm(1, 0, 0), mov_mr(8, 0, 1), mov_rm(2, 8, 8), sub_ri(2, 1), mov_mr(8, 8, 2), lea_rm(7, 8, 16), call("rt_act_spin_unlock"), mov_ri(1, 0), mov_mr(0, 0, 1), mov_ri(2, 4096), mov_mr(0, 8, 2), mov_mr(0, 16, 1), ret(), label("rt_mslab_empty"), lea_rm(7, 8, 16), call("rt_act_spin_unlock"), mov_ri(7, 4096), label("rt_mslab_mmap"), mov_rr(6, 7), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_act_emit_mslab_mmap_try_onto/1, mov_ri(1, 0), mov_mr(0, 0, 1), mov_mr(0, 8, 6), mov_mr(0, 16, 1), fun xa_rt_act_emit_mslab_ret_oom_onto/1, label("rt_msg_free"), cmp_ri(7, 0), jcc("e", "rt_mfr_ret"), mov_rm(9, 7, 16), mov_rr(10, 9), shr_ri(10, 61), test_ri(10, 1), jcc("e", "rt_mfr_nopend"), shr_ri(9, 32), and_ri(9, 2097151), mov_rm(11, 7, 8), mov_ri(1, 0), sub_rr(1, 11), lea_rip(8, "rt_remote_pend"), lock_xadd_mr(8, 0, 1), push(0), mov_rr(10, 9), shr_ri(10, 8), and_ri(9, 255), shl_ri(9, 3), lea_rip(8, "rt_conn_pend"), add_rr(8, 9), label("rt_mfr_cas"), mov_rm(0, 8, 0), mov_rr(1, 0), shr_ri(1, 48), and_ri(1, 8191), cmp_rr(1, 10), jcc("ne", "rt_mfr_cdone"), mov_rr(1, 0), mov_ri(9, 1099511627775), and_rr(1, 9), cmp_rr(1, 11), jcc("b", "rt_mfr_cdone"), mov_rr(1, 0), sub_rr(1, 11), lock_cmpxchg_mr(8, 0, 1), jcc("ne", "rt_mfr_cas"), label("rt_mfr_cdone"), pop(0), label("rt_mfr_nopend"), mov_rm(6, 7, 8), cmp_ri(6, 4096), jcc("ne", "rt_mfr_unmap"), mov_rr(10, 7), lea_rip(8, "xa_bss_base"), add_ri(8, 46080), lea_rm(7, 8, 16), call("rt_act_spin_lock"), mov_rm(2, 8, 8), cmp_ri(2, 256), jcc("ae", "rt_mfr_full"), mov_rm(1, 8, 0), mov_mr(10, 0, 1), mov_mr(8, 0, 10), add_ri(2, 1), mov_mr(8, 8, 2), lea_rm(7, 8, 16), call("rt_act_spin_unlock"), ret(), label("rt_mfr_full"), lea_rm(7, 8, 16), call("rt_act_spin_unlock"), mov_rr(7, 10), mov_ri(6, 4096), label("rt_mfr_unmap"), jmp("rt_xf_blk_release"), label("rt_mfr_ret"), ret()).

%% Reject buffer reallocation when encoding into a fixed-size buffer (isolated sandbox pipe buffer, flag bit 2).
xa_rt_act_emit_mres_fixed_chk_onto(Acc) ->
    xa_asm(Acc, mov_rm(11, 7, 24), test_ri(11, 4), jcc("ne", "rt_act_err_msg")).

%% Bound stack growth during message encoding to 16 KiB when a wire-reject frame (TLS[65512]) is active.
xa_rt_act_emit_menc_depth_onto(Acc) ->
    xa_asm(Acc, mov_rgs(11, 65512), test_rr(11, 11), jcc("e", "rt_mev_depth_ok"), sub_rr(11, 4), cmp_ri(11, 16384), jcc("a", "rt_act_err_msg"), label("rt_mev_depth_ok")).

%% Emit message-encoder buffer primitives: rt_menc_reserve (doubling mmap growth), u8/u32/u64, and bulk rt_menc_bytes.
xa_rt_act_emit_msg_enc_helpers_onto(Acc) ->
    xa_asm(Acc, label("rt_menc_reserve"), mov_rm(0, 7, 8), add_rr(0, 6), mov_rm(1, 7, 16), cmp_rr(0, 1), jcc("be", "rt_mres_ok"), fun xa_rt_act_emit_mres_fixed_chk_onto/1, push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 7), mov_rm(2, 7, 0), mov_mr(5, -16, 2), mov_rm(8, 2, 8), fun xa_rt_act_emit_mres_precap_onto/1, label("rt_mres_grow"), fun xa_rt_act_emit_mres_grow_cap_onto/1, cmp_rr(8, 0), jcc("b", "rt_mres_grow"), mov_mr(5, -24, 8), mov_rr(6, 8), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_act_emit_mmap_chk_onto/1, mov_mr(5, -32, 0), mov_ri(1, 0), mov_mr(0, 0, 1), mov_rm(2, 5, -24), mov_mr(0, 8, 2), mov_mr(0, 16, 1), lea_rm(7, 0, 24), mov_rm(6, 5, -16), add_ri(6, 24), mov_rm(8, 5, -8), mov_rm(1, 8, 8), call("rt_memcpy_fast"), mov_rm(7, 5, -16), call("rt_msg_free"), mov_rm(7, 5, -8), mov_rm(0, 5, -32), mov_mr(7, 0, 0), mov_rm(2, 5, -24), sub_ri(2, 24), mov_mr(7, 16, 2), mov_rr(4, 5), pop(5), label("rt_mres_ok"), ret(), label("rt_menc_u8"), push(7), push(6), mov_ri(6, 1), call("rt_menc_reserve"), pop(6), pop(7), mov_rm(8, 7, 0), mov_rm(9, 7, 8), add_ri(8, 24), mov_xr8(8, 9, 6), add_ri(9, 1), mov_mr(7, 8, 9), ret(), label("rt_menc_u32"), push(7), push(6), mov_ri(6, 4), call("rt_menc_reserve"), pop(6), pop(7), mov_rm(8, 7, 0), mov_rm(10, 7, 8), add_ri(8, 24), add_rr(8, 10), mov_ri(9, 0), mov_xr32(8, 9, 6), add_ri(10, 4), mov_mr(7, 8, 10), ret(), label("rt_menc_u64"), push(7), push(6), mov_ri(6, 8), call("rt_menc_reserve"), pop(6), pop(7), mov_rm(8, 7, 0), mov_rm(10, 7, 8), add_ri(8, 24), add_rr(8, 10), mov_mr(8, 0, 6), add_ri(10, 8), mov_mr(7, 8, 10), ret(), label("rt_menc_bytes"), cmp_ri(2, 0), jcc("le", "rt_meb_done"), push(7), push(6), push(2), mov_rr(6, 2), call("rt_menc_reserve"), pop(1), pop(6), pop(8), mov_rm(7, 8, 0), mov_rm(9, 8, 8), add_ri(7, 24), add_rr(7, 9), add_rr(9, 1), mov_mr(8, 8, 9), call("rt_memcpy_fast"), label("rt_meb_done"), ret()).

%% Emit rt_msg_encode and rt_menc_val: top-level binary serializer handling nil, fixnum, pair, symbol, and BigInt.
xa_rt_act_emit_msg_encode_onto(Acc) ->
    xa_asm(Acc, label("rt_msg_encode"), push(5), mov_rr(5, 4), sub_ri(4, 48), mov_mr(5, -8, 7), mov_mr(5, -24, 6), mov_ri(7, 0), call("rt_msg_alloc"), mov_mr(5, -48, 0), mov_ri(1, 0), mov_mr(5, -40, 1), mov_rm(2, 0, 8), sub_ri(2, 24), mov_mr(5, -32, 2), lea_rm(7, 5, -48), mov_rm(6, 5, -8), call("rt_menc_val"), mov_rm(0, 5, -48), mov_rm(1, 5, -40), mov_mr(0, 16, 1), mov_rr(4, 5), pop(5), ret(), label("rt_menc_val"), call("rt_sb_stkchk"), fun xa_rt_act_emit_menc_depth_onto/1, cmp_ri(6, 7), jcc("ne", "rt_mev_chkfix"), mov_ri(6, 0), jmp("rt_menc_u8"), label("rt_mev_chkfix"), test_ri(6, 7), jcc("ne", "rt_mev_tag"), push(7), sar_ri(6, 3), push(6), mov_ri(6, 1), call("rt_menc_u8"), pop(6), pop(7), jmp("rt_menc_u64"), label("rt_mev_tag"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 1), jcc("e", "rt_mev_pair"), cmp_ri(0, 2), jcc("e", "rt_mev_str"), cmp_ri(0, 3), jcc("e", "rt_mev_sym"), cmp_ri(0, 6), jcc("e", "rt_mev_big"), cmp_ri(0, 5), jcc("e", "rt_mev_tag5"), cmp_ri(0, 4), jcc("e", "rt_mev_clo"), jmp("rt_act_err_msg"), label("rt_mev_pair"), push(7), push(6), mov_ri(6, 5), call("rt_menc_u8"), mov_rm(8, 4, 0), mov_rm(7, 4, 8), mov_rm(6, 8, 7), call("rt_menc_val"), pop(8), pop(7), mov_rm(6, 8, 15), jmp("rt_menc_val"), label("rt_mev_sym"), mov_rm(8, 6, 5), push(7), push(8), mov_ri(6, 4), call("rt_menc_u8"), mov_rm(8, 4, 0), mov_rm(7, 4, 8), mov_rm(6, 8, 6), call("rt_menc_u32"), pop(8), pop(7), mov_rm(2, 8, 6), lea_rm(6, 8, 14), jmp("rt_menc_bytes"), label("rt_mev_big"), push(7), push(6), mov_ri(6, 2), call("rt_menc_u8"), mov_rm(8, 4, 0), mov_rm(7, 4, 8), mov_rm(6, 8, 2), call("rt_menc_u64"), mov_rm(8, 4, 0), mov_rm(7, 4, 8), mov_rm(6, 8, 10), call("rt_menc_u32"), pop(8), pop(7), mov_rm(2, 8, 10), shl_ri(2, 2), lea_rm(6, 8, 18), jmp("rt_menc_bytes")).

%% Dispatch extended tag-5 heap subtypes (f64, typed vectors, raw structs, string slices, futures) during message encoding.
xa_rt_act_emit_mev_tag5_ext_onto(Acc) ->
    xa_asm(Acc, cmp_ri(0, 216), jcc("e", "rt_mev_f64"), cmp_ri(0, 136), jcc("e", "rt_mev_i64v"), cmp_ri(0, 88), jcc("e", "rt_mev_f32v"), cmp_ri(0, 184), jcc("e", "rt_mev_i32v"), cmp_ri(0, 248), jcc("e", "rt_mev_u8v"), cmp_ri(0, 120), jcc("e", "rt_mev_f64s"), cmp_ri(0, 152), jcc("e", "rt_mev_i64s"), cmp_ri(0, 56), jcc("e", "rt_mev_f64v"), cmp_ri(0, 200), jcc("e", "rt_mev_slice"), cmp_ri(0, 176), jcc("e", "rt_mev_future"), jmp("rt_act_err_msg")).

%% Generate a binary message encoder for a packed typed vector (f32/i32/u8/f64) writing opcode, count, and raw bytes.
xa_rt_act_emit_mev_pvec_onto(Lbl, Opc, Shift, Acc) ->
    Buf = xa_asm(Acc, label(Lbl)),
    Buf_1 = xa_asm(Buf, push(5)),
    Buf_2 = xa_asm(Buf_1, mov_rr(5, 4)),
    Buf_3 = xa_asm(Buf_2, sub_ri(4, 32)),
    Buf_4 = xa_asm(Buf_3, mov_mr(5, -8, 7)),
    Buf_5 = xa_asm(Buf_4, mov_mr(5, -16, 6)),
    Buf_6 = xa_asm(Buf_5, mov_rm(1, 6, 3)),
    Buf_7 = xa_asm(Buf_6, mov_mr(5, -24, 1)),
    Buf_8 = xa_asm(Buf_7, mov_ri(6, Opc)),
    Buf_9 = xa_asm(Buf_8, call("rt_menc_u8")),
    Buf_10 = xa_asm(Buf_9, mov_rm(7, 5, -8)),
    Buf_11 = xa_asm(Buf_10, mov_rm(6, 5, -24)),
    Buf_12 = xa_asm(Buf_11, call("rt_menc_u32")),
    Buf_13 = xa_asm(Buf_12, mov_rm(7, 5, -8)),
    Buf_14 = xa_asm(Buf_13, mov_rm(8, 5, -16)),
    Buf_15 = xa_asm(Buf_14, lea_rm(6, 8, 11)),
    Buf_16 = xa_asm(Buf_15, mov_rm(2, 5, -24)),
    xa_asm(case (Shift > 0) of
    true -> xa_asm(Buf_16, shl_ri(2, Shift));
    false -> Buf_16
end, call("rt_menc_bytes"), mov_rr(4, 5), pop(5), ret()).

%% Generate a binary message encoder for unboxed f64/i64 struct records (opcode, field count, descriptor, raw qwords).
xa_rt_act_emit_mev_raws_onto(Lbl, Opc, Acc) ->
    xa_asm(Acc, label(Lbl), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 7), mov_mr(5, -16, 6), mov_rm(1, 6, -5), shr_ri(1, 8), sub_ri(1, 16), shr_ri(1, 3), mov_mr(5, -24, 1), mov_ri(6, Opc), call("rt_menc_u8"), mov_rm(7, 5, -8), mov_rm(6, 5, -24), call("rt_menc_u32"), mov_rm(7, 5, -8), mov_rm(8, 5, -16), mov_rm(6, 8, 3), call("rt_menc_val"), mov_rm(7, 5, -8), mov_rm(8, 5, -16), lea_rm(6, 8, 11), mov_rm(2, 5, -24), shl_ri(2, 3), call("rt_menc_bytes"), mov_rr(4, 5), pop(5), ret()).

%% Emit message encoders for f64, i64/f64/f32/i32/u8 vectors, unboxed structs, and materialized string slices.
xa_rt_act_emit_mev_extra_onto(Acc) ->
    xa_asm(Acc, label("rt_mev_f64"), push(7), mov_rm(8, 6, 3), push(8), mov_ri(6, 11), call("rt_menc_u8"), pop(6), pop(7), jmp("rt_menc_u64"), label("rt_mev_i64v"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 7), mov_mr(5, -16, 6), mov_rm(1, 6, 3), mov_mr(5, -24, 1), mov_ri(6, 12), call("rt_menc_u8"), mov_rm(7, 5, -8), mov_rm(6, 5, -24), call("rt_menc_u32"), mov_rm(7, 5, -8), mov_rm(8, 5, -16), lea_rm(6, 8, 11), mov_rm(2, 5, -24), shl_ri(2, 3), call("rt_menc_bytes"), mov_rr(4, 5), pop(5), ret(), xa_rt_act_emit_mev_raws_onto("rt_mev_f64s", 13), xa_rt_act_emit_mev_pvec_onto("rt_mev_f32v", 16, 2), xa_rt_act_emit_mev_pvec_onto("rt_mev_i32v", 17, 2), xa_rt_act_emit_mev_pvec_onto("rt_mev_u8v", 18, 0), xa_rt_act_emit_mev_pvec_onto("rt_mev_f64v", 21, 3), xa_rt_act_emit_mev_raws_onto("rt_mev_i64s", 14), label("rt_mev_slice"), push(7), push(6), mov_ri(6, 15), call("rt_menc_u8"), mov_rm(8, 4, 0), mov_rm(7, 4, 8), mov_rm(6, 8, 19), call("rt_menc_u32"), pop(8), pop(7), mov_rm(2, 8, 19), mov_rm(9, 8, 11), mov_rm(6, 8, 3), lea_rm(6, 6, 14), add_rr(6, 9), jmp("rt_menc_bytes")).

%% Emit message encoders for strings (zero-copy refcounted mmap for >=4 KiB local binaries), PIDs, vectors, and HAMT maps.
xa_rt_act_emit_msg_enc_agg_onto(Acc) ->
    xa_asm(Acc, label("rt_mev_str"), mov_rm(0, 7, 24), test_ri(0, 1), jcc("ne", "rt_mev_str_copy"), mov_rm(1, 6, 6), cmp_ri(1, 4096), jcc("b", "rt_mev_str_copy"), mov_rm(2, 6, -2), test_ri(2, 128), jcc("e", "rt_mev_sbin_new"), mov_ri(1, 1), lock_xadd_mr(6, -10, 1), push(7), push(6), mov_ri(6, 10), call("rt_menc_u8"), pop(6), pop(7), jmp("rt_menc_u64"), label("rt_mev_sbin_new"), push(5), mov_rr(5, 4), sub_ri(4, 48), mov_mr(5, -8, 7), mov_mr(5, -16, 6), mov_mr(5, -24, 1), mov_rr(6, 1), fun xa_rt_act_emit_sbin_cap_onto/1, and_ri(6, -4096), mov_mr(5, -32, 6), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_act_emit_mmap_chk_onto/1, mov_mr(5, -40, 0), mov_rm(1, 5, -32), mov_mr(0, 0, 1), mov_ri(1, 1), mov_mr(0, 8, 1), mov_rm(1, 5, -24), mov_rr(2, 1), add_ri(2, 24), and_ri(2, -8), shl_ri(2, 8), or_ri(2, 144), mov_mr(0, 16, 2), mov_mr(0, 24, 1), lea_rm(7, 0, 32), mov_rm(6, 5, -16), add_ri(6, 14), call("rt_memcpy_fast"), mov_ri(2, 0), mov_mr8(7, 0, 2), mov_rm(7, 5, -8), mov_ri(6, 10), call("rt_menc_u8"), mov_rm(7, 5, -8), mov_rm(6, 5, -40), add_ri(6, 18), call("rt_menc_u64"), mov_rr(4, 5), pop(5), ret(), label("rt_mev_str_copy"), push(7), push(6), mov_ri(6, 3), call("rt_menc_u8"), mov_rm(8, 4, 0), mov_rm(7, 4, 8), mov_rm(6, 8, 6), call("rt_menc_u32"), pop(8), pop(7), mov_rm(2, 8, 6), lea_rm(6, 8, 14), jmp("rt_menc_bytes"), label("rt_mev_tag5"), mov_rm(0, 6, -5), and_ri(0, 248), cmp_ri(0, 72), jcc("e", "rt_mev_pid"), cmp_ri(0, 104), jcc("e", "rt_mev_vec"), cmp_ri(0, 168), jcc("e", "rt_mev_map"), fun xa_rt_act_emit_mev_tag5_ext_onto/1, label("rt_mev_pid"), push(7), mov_rm(8, 6, 3), push(8), mov_ri(6, 8), call("rt_menc_u8"), pop(6), pop(7), jmp("rt_menc_u64"), label("rt_mev_vec"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 7), mov_mr(5, -16, 6), mov_rm(1, 6, 3), mov_mr(5, -32, 1), mov_ri(0, 0), mov_mr(5, -24, 0), mov_ri(6, 6), call("rt_menc_u8"), mov_rm(7, 5, -8), mov_rm(6, 5, -32), call("rt_menc_u32"), label("rt_mev_vloop"), mov_rm(1, 5, -24), mov_rm(2, 5, -32), cmp_rr(1, 2), jcc("ae", "rt_mev_vdone"), mov_rm(8, 5, -16), lea_rm(8, 8, 11), mov_rx64(6, 8, 1), add_ri(1, 1), mov_mr(5, -24, 1), mov_rm(7, 5, -8), call("rt_menc_val"), jmp("rt_mev_vloop"), label("rt_mev_vdone"), mov_rr(4, 5), pop(5), ret(), label("rt_mev_map"), push(7), push(6), mov_ri(6, 7), call("rt_menc_u8"), mov_rm(8, 4, 0), mov_rm(7, 4, 8), mov_rm(6, 8, 3), call("rt_menc_u32"), pop(8), pop(7), mov_rm(6, 8, 11), jmp("rt_menc_hnode"), label("rt_menc_hnode"), cmp_ri(6, 7), jcc("e", "rt_mhn_ret"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 1), jcc("e", "rt_mhn_pair"), cmp_ri(0, 5), jcc("ne", "rt_mhn_ret"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 7), lea_rm(8, 6, -5), mov_mr(5, -16, 8), mov_rm(1, 8, 0), shr_ri(1, 8), mov_mr(5, -32, 1), mov_ri(0, 16), mov_mr(5, -24, 0), label("rt_mhn_loop"), mov_rm(0, 5, -24), mov_rm(1, 5, -32), cmp_rr(0, 1), jcc("ae", "rt_mhn_done"), mov_rm(8, 5, -16), add_rr(8, 0), mov_rm(6, 8, 0), add_ri(0, 8), mov_mr(5, -24, 0), mov_rm(7, 5, -8), call("rt_menc_hnode"), jmp("rt_mhn_loop"), label("rt_mhn_done"), mov_rr(4, 5), pop(5), ret(), label("rt_mhn_pair"), push(7), mov_rm(8, 6, 15), push(8), mov_rm(6, 6, 7), call("rt_menc_val"), pop(6), pop(7), jmp("rt_menc_val"), label("rt_mhn_ret"), ret(), fun xa_rt_act_emit_mev_extra_onto/1).

%% Dispatch extended binary wire opcodes 11..21 (f64, typed vectors, raw structs, slice, future, closure) during decoding.
xa_rt_act_emit_mdv_chkrest_ext_onto(Acc) ->
    xa_asm(Acc, cmp_ri(0, 11), jcc("e", "rt_mdec_f64"), cmp_ri(0, 12), jcc("e", "rt_mdec_i64v"), cmp_ri(0, 13), jcc("e", "rt_mdec_f64s"), cmp_ri(0, 14), jcc("e", "rt_mdec_i64s"), cmp_ri(0, 15), jcc("e", "rt_mdec_slice"), cmp_ri(0, 16), jcc("e", "rt_mdec_f32v"), cmp_ri(0, 17), jcc("e", "rt_mdec_i32v"), cmp_ri(0, 18), jcc("e", "rt_mdec_u8v"), cmp_ri(0, 19), jcc("e", "rt_mdec_future"), cmp_ri(0, 20), jcc("e", "rt_mdec_clo"), cmp_ri(0, 21), jcc("e", "rt_mdec_f64v"), jmp("rt_act_err_msg")).

%% Generate a bounds-checked binary decoder allocating and copying a packed typed vector (f32/i32/u8/f64).
xa_rt_act_emit_mdec_pvec_onto(Lbl, Donelbl, Subtag, Maxn, Shift, Acc) ->
    Buf = xa_asm(Acc, label(Lbl)),
    Buf_1 = xa_asm(Buf, lea_rm(10, 8, 4)),
    Buf_2 = xa_asm(Buf_1, cmp_rr(10, 9)),
    Buf_3 = xa_asm(Buf_2, jcc("a", "rt_act_err_msg")),
    Buf_4 = xa_asm(Buf_3, mov_ri(1, 0)),
    Buf_5 = xa_asm(Buf_4, mov_rx32(6, 8, 1)),
    Buf_6 = xa_asm(Buf_5, cmp_ri(6, Maxn)),
    Buf_7 = xa_asm(Buf_6, jcc("a", "rt_act_err_msg")),
    Buf_8 = xa_asm(Buf_7, mov_rr(11, 6)),
    xa_asm(case (Shift > 0) of
    true -> xa_asm(Buf_8, shl_ri(11, Shift));
    false -> Buf_8
end, lea_rm(2, 11, 23), and_ri(2, -8), cmp_ri(2, 536870912), jcc("a", "rt_act_err_msg"), mov_rr(1, 9), sub_rr(1, 10), cmp_rr(11, 1), jcc("a", "rt_act_err_msg"), mov_rr(1, 10), add_rr(1, 11), mov_mr(7, 0, 1), xa_rt_pro_with(3, 32), mov_mr(5, -40, 6), mov_mr(5, -48, 10), mov_mr(5, -56, 11), mov_mr(5, -64, 2), mov_rr(7, 2), call("rt_alloc"), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, Subtag), mov_mr(0, 0, 2), mov_rm(1, 5, -40), mov_mr(0, 8, 1), mov_mr(5, -40, 0), mov_rm(1, 5, -56), cmp_ri(1, 0), jcc("le", Donelbl), mov_rm(2, 5, -64), add_rr(2, 0), mov_ri(7, 0), mov_mr(2, -8, 7), lea_rm(7, 0, 16), mov_rm(6, 5, -48), call("rt_memcpy_fast"), label(Donelbl), mov_rm(0, 5, -40), add_ri(0, 5), 'xa-rt-epi-onto').

%% Generate a depth- and bounds-checked decoder for unboxed f64/i64 struct records with descriptor write barrier.
xa_rt_act_emit_mdec_raws_onto(Lbl, Pfx, Subtag, Acc) ->
    xa_asm(Acc, label(Lbl), lea_rm(10, 8, 4), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_ri(1, 0), mov_rx32(2, 8, 1), cmp_ri(2, 33554432), jcc("a", "rt_act_err_msg"), mov_rr(11, 2), shl_ri(11, 3), mov_rr(1, 9), sub_rr(1, 10), cmp_rr(11, 1), jcc("a", "rt_act_err_msg"), mov_mr(7, 0, 10), xa_rt_act_emit_mdec_pro_inc_onto(4, 40), mov_mr(5, -48, 7), mov_mr(5, -56, 2), call("rt_mdec_val"), mov_mr(5, -40, 0), mov_rm(7, 5, -48), mov_rm(8, 7, 0), mov_rm(9, 7, 8), cmp_rr(8, 9), jcc("a", "rt_act_err_msg"), mov_rm(2, 5, -56), shl_ri(2, 3), mov_rr(1, 9), sub_rr(1, 8), cmp_rr(2, 1), jcc("a", "rt_act_err_msg"), mov_rr(10, 8), add_rr(10, 2), mov_mr(7, 0, 10), mov_mr(5, -72, 8), mov_mr(5, -64, 2), lea_rm(7, 2, 16), mov_mr(5, -80, 7), call("rt_alloc"), mov_rm(2, 5, -80), shl_ri(2, 8), or_ri(2, Subtag), mov_mr(0, 0, 2), mov_ri(1, 7), mov_mr(0, 8, 1), mov_mr(5, -48, 0), mov_rm(1, 5, -64), cmp_ri(1, 0), jcc("le", (Pfx ++ "_wb")), lea_rm(7, 0, 16), mov_rm(6, 5, -72), call("rt_memcpy_fast"), label((Pfx ++ "_wb")), mov_rm(0, 5, -48), lea_rm(7, 0, 8), mov_rm(6, 5, -40), call("rt_rem_slot"), mov_rm(0, 5, -48), add_ri(0, 5), xa_rt_act_emit_mdec_epi_dec_onto((Pfx ++ "_d0"))).

%% Emit binary decoders for f64, typed vectors, unboxed structs, and string slices.
xa_rt_act_emit_mdec_extra_onto(Acc) ->
    xa_asm(Acc, label("rt_mdec_f64"), lea_rm(10, 8, 8), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_rm(11, 8, 0), mov_mr(7, 0, 10), xa_rt_pro_with(3, 16), mov_mr(5, -40, 11), mov_ri(7, 16), call("rt_alloc"), mov_ri(1, 4312), mov_mr(0, 0, 1), mov_rm(2, 5, -40), mov_mr(0, 8, 2), add_ri(0, 5), 'xa-rt-epi-onto', label("rt_mdec_i64v"), lea_rm(10, 8, 4), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_ri(1, 0), mov_rx32(6, 8, 1), cmp_ri(6, 33554432), jcc("a", "rt_act_err_msg"), mov_rr(11, 6), shl_ri(11, 3), mov_rr(1, 9), sub_rr(1, 10), cmp_rr(11, 1), jcc("a", "rt_act_err_msg"), mov_rr(1, 10), add_rr(1, 11), mov_mr(7, 0, 1), xa_rt_pro_with(3, 32), mov_mr(5, -40, 6), mov_mr(5, -48, 10), mov_mr(5, -56, 11), lea_rm(7, 11, 16), mov_mr(5, -64, 7), call("rt_alloc"), mov_rm(2, 5, -64), shl_ri(2, 8), or_ri(2, 136), mov_mr(0, 0, 2), mov_rm(1, 5, -40), mov_mr(0, 8, 1), mov_mr(5, -40, 0), mov_rm(1, 5, -56), cmp_ri(1, 0), jcc("le", "rt_mdi64v_done"), lea_rm(7, 0, 16), mov_rm(6, 5, -48), call("rt_memcpy_fast"), label("rt_mdi64v_done"), mov_rm(0, 5, -40), add_ri(0, 5), 'xa-rt-epi-onto', xa_rt_act_emit_mdec_raws_onto("rt_mdec_f64s", "rt_mdf64s", 120), xa_rt_act_emit_mdec_pvec_onto("rt_mdec_f32v", "rt_mdf32v_done", 88, 134217724, 2), xa_rt_act_emit_mdec_pvec_onto("rt_mdec_i32v", "rt_mdi32v_done", 184, 134217724, 2), xa_rt_act_emit_mdec_pvec_onto("rt_mdec_u8v", "rt_mdu8v_done", 248, 268435456, 0), xa_rt_act_emit_mdec_pvec_onto("rt_mdec_f64v", "rt_mdf64v_done", 56, 33554430, 3), xa_rt_act_emit_mdec_raws_onto("rt_mdec_i64s", "rt_mdi64s", 152), label("rt_mdec_slice"), lea_rm(10, 8, 4), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_ri(1, 0), mov_rx32(6, 8, 1), cmp_ri(6, 67108864), jcc("a", "rt_act_err_msg"), mov_rr(11, 10), add_rr(11, 6), cmp_rr(11, 9), jcc("a", "rt_act_err_msg"), mov_mr(7, 0, 11), xa_rt_pro_with(4, 24), mov_mr(5, -48, 6), mov_rr(7, 10), call("rt_str_from_buf"), mov_mr(5, -40, 0), mov_ri(7, 32), call("rt_alloc"), mov_ri(1, 8392), mov_mr(0, 0, 1), mov_ri(1, 0), mov_mr(0, 16, 1), mov_rm(2, 5, -48), mov_mr(0, 24, 2), mov_mr(5, -48, 0), lea_rm(7, 0, 8), mov_rm(6, 5, -40), call("rt_rem_slot"), mov_rm(0, 5, -48), add_ri(0, 5), 'xa-rt-epi-onto').

%% Enforce a 16 KiB stack-depth guard during untrusted wire decoding (when TLS[65512] is non-zero).
xa_rt_act_emit_mdec_depth_onto(Acc) ->
    xa_asm(Acc, mov_rgs(8, 65512), test_rr(8, 8), jcc("e", "rt_mdec_depth_ok"), sub_rr(8, 4), cmp_ri(8, 16384), jcc("a", "rt_act_err_msg"), label("rt_mdec_depth_ok")).

%% Emit rt_msg_decode and rt_mdec_val: decode binary messages with trailing-byte check and clean remote-reject unwinding.
xa_rt_act_emit_msg_decode_onto(Acc) ->
    xa_asm(Acc, label("rt_msg_decode"), xa_rt_pro_with(3, 16), lea_rm(8, 7, 24), fun xa_rt_act_emit_mdec_hdr_onto/1, cmp_ri(1, 0), jcc("e", "rt_mdec_cursor"), mov_gsr(65512, 5), label("rt_mdec_cursor"), add_rr(9, 8), mov_mr(5, -48, 8), mov_mr(5, -40, 9), lea_rm(7, 5, -48), call("rt_mdec_val"), mov_rgs(1, 65512), cmp_ri(1, 0), jcc("e", "rt_mdec_finish"), mov_rm(1, 5, -48), mov_rm(2, 5, -40), cmp_rr(1, 2), jcc("ne", "rt_mdec_remote_reject"), label("rt_mdec_finish"), mov_ri(2, 1), jmp("rt_mdec_clear"), label("rt_mdec_remote_reject"), mov_rgs(5, 65512), mov_ri(0, 7), mov_ri(2, 0), label("rt_mdec_clear"), mov_ri(1, 0), mov_gsr(456, 1), mov_gsr(464, 1), mov_gsr(65512, 1), 'xa-rt-epi-onto', label("rt_mdec_val"), fun xa_rt_act_emit_mdec_depth_onto/1, mov_rm(8, 7, 0), mov_rm(9, 7, 8), cmp_rr(8, 9), jcc("ae", "rt_act_err_msg"), movzx_rm8(0, 8, 0), add_ri(8, 1), mov_mr(7, 0, 8), cmp_ri(0, 0), jcc("e", "rt_act_ret_nil"), cmp_ri(0, 1), jcc("ne", "rt_mdv_chk10"), lea_rm(10, 8, 8), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_rm(0, 8, 0), mov_mr(7, 0, 10), shl_ri(0, 3), ret(), label("rt_mdv_chk10"), cmp_ri(0, 10), fun xa_rt_act_emit_mdv_chk10_rem_onto/1, lea_rm(10, 8, 8), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_rm(0, 8, 0), mov_mr(7, 0, 10), ret(), label("rt_mdv_chk3"), cmp_ri(0, 3), jcc("ne", "rt_mdv_chk4"), lea_rm(10, 8, 4), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_ri(1, 0), mov_rx32(6, 8, 1), mov_rr(11, 10), add_rr(11, 6), cmp_rr(11, 9), jcc("a", "rt_act_err_msg"), mov_mr(7, 0, 11), mov_rr(7, 10), jmp("rt_str_from_buf"), label("rt_mdv_chk4"), cmp_ri(0, 4), jcc("ne", "rt_mdv_chkrest"), lea_rm(10, 8, 4), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_ri(1, 0), mov_rx32(6, 8, 1), mov_rr(11, 10), add_rr(11, 6), cmp_rr(11, 9), jcc("a", "rt_act_err_msg"), mov_mr(7, 0, 11), mov_rr(7, 10), jmp("rt_intern_buf"), label("rt_mdv_chkrest"), cmp_ri(0, 5), jcc("e", "rt_mdec_pair"), cmp_ri(0, 6), jcc("e", "rt_mdec_vec"), cmp_ri(0, 7), jcc("e", "rt_mdec_map"), cmp_ri(0, 8), jcc("e", "rt_mdec_pid"), cmp_ri(0, 2), jcc("e", "rt_mdec_big"), fun xa_rt_act_emit_mdv_chkrest_ext_onto/1, fun xa_rt_act_emit_mdec_extra_onto/1).

%% Emit binary decoders for PIDs, canonical BigInts, iterative pair/list chains, GC-barriered vectors, and HAMT maps.
xa_rt_act_emit_msg_dec_agg_onto(Acc) ->
    xa_asm(Acc, label("rt_mdec_pid"), lea_rm(10, 8, 8), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_rm(11, 8, 0), mov_mr(7, 0, 10), xa_rt_pro_with(3, 16), mov_mr(5, -40, 11), mov_ri(7, 16), call("rt_alloc"), mov_ri(1, 4168), mov_mr(0, 0, 1), mov_rm(2, 5, -40), mov_mr(0, 8, 2), add_ri(0, 5), 'xa-rt-epi-onto', label("rt_mdec_big"), lea_rm(10, 8, 12), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), xa_rt_pro_with(3, 48), fun xa_rt_act_emit_mdb_sign_chk_onto/1, mov_mr(5, -40, 0), mov_ri(1, 2), fun xa_rt_act_emit_mdb_nlimbs_chk_onto/1, mov_mr(5, -48, 2), mov_rr(11, 2), shl_ri(11, 2), mov_mr(5, -56, 11), mov_mr(5, -72, 10), add_rr(10, 11), cmp_rr(10, 9), fun xa_rt_act_emit_mdb_toplimb_chk_onto/1, mov_mr(7, 0, 10), mov_rr(7, 11), add_ri(7, 31), and_ri(7, -8), mov_mr(5, -64, 7), call("rt_alloc"), mov_rm(2, 5, -64), mov_rr(8, 2), shl_ri(8, 8), or_ri(8, 48), mov_mr(0, 0, 8), mov_rm(8, 5, -40), mov_mr(0, 8, 8), mov_rm(8, 5, -48), mov_mr(0, 16, 8), cmp_ri(2, 24), jcc("be", "rt_mdb_cp"), mov_rr(9, 0), add_rr(9, 2), mov_ri(8, 0), mov_mr(9, -8, 8), label("rt_mdb_cp"), lea_rm(7, 0, 24), mov_rm(6, 5, -72), mov_rm(1, 5, -56), call("rt_memcpy_fast"), fun xa_rt_act_emit_mdb_norm_onto/1, 'xa-rt-epi-onto', label("rt_mdec_pair"), xa_rt_act_emit_mdec_pro_inc_onto(5, 16), mov_mr(5, -56, 7), label("rt_mdp_loop"), mov_rm(7, 5, -56), call("rt_mdec_val"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), mov_rm(7, 5, -56), mov_rm(8, 7, 0), mov_rm(9, 7, 8), cmp_rr(8, 9), jcc("ae", "rt_act_err_msg"), movzx_rm8(0, 8, 0), cmp_ri(0, 5), jcc("ne", "rt_mdp_tail"), add_ri(8, 1), mov_mr(7, 0, 8), jmp("rt_mdp_loop"), label("rt_mdp_tail"), call("rt_mdec_val"), mov_mr(5, -48, 0), label("rt_mdp_unw"), mov_rm(8, 5, -40), cmp_ri(8, 7), jcc("e", "rt_mdp_done"), mov_rm(7, 8, 7), mov_rm(9, 8, 15), mov_mr(5, -40, 9), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), jmp("rt_mdp_unw"), label("rt_mdp_done"), mov_rm(0, 5, -48), xa_rt_act_emit_mdec_epi_dec_onto("rt_mdp_d0"), label("rt_mdec_vec"), lea_rm(10, 8, 4), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_ri(1, 0), fun xa_rt_act_emit_mdvec_cnt_chk_onto/1, mov_mr(7, 0, 10), xa_rt_act_emit_mdec_pro_inc_onto(4, 32), mov_mr(5, -48, 7), mov_mr(5, -56, 2), mov_mr(5, -64, 2), label("rt_mdvec_rd"), mov_rm(1, 5, -64), cmp_ri(1, 0), jcc("le", "rt_mdvec_al"), sub_ri(1, 1), mov_mr(5, -64, 1), mov_rm(7, 5, -48), call("rt_mdec_val"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), mov_mr(5, -40, 0), jmp("rt_mdvec_rd"), label("rt_mdvec_al"), mov_rm(7, 5, -56), shl_ri(7, 3), add_ri(7, 16), mov_mr(5, -72, 7), call("rt_alloc"), mov_rm(2, 5, -72), shl_ri(2, 8), or_ri(2, 104), mov_mr(0, 0, 2), mov_rm(1, 5, -56), mov_mr(0, 8, 1), mov_rm(8, 5, -40), lea_rm(9, 0, 16), label("rt_mdvec_fl"), cmp_ri(1, 0), jcc("le", "rt_mdvec_wb"), sub_ri(1, 1), mov_rm(2, 8, 7), mov_xr64(9, 1, 2), mov_rm(8, 8, 15), jmp("rt_mdvec_fl"), label("rt_mdvec_wb"), mov_rgs(8, 16), cmp_rr(0, 8), jcc("b", "rt_mdvec_ten"), mov_rgs(8, 24), cmp_rr(0, 8), jcc("b", "rt_mdvec_ret"), label("rt_mdvec_ten"), push(0), mov_rm(1, 0, 8), lea_rm(8, 0, 16), shl_ri(1, 3), add_rr(1, 8), label("rt_mdvec_wbl"), cmp_rr(8, 1), jcc("ae", "rt_mdvec_wbp"), push(8), push(1), mov_rr(7, 8), mov_rm(6, 8, 0), call("rt_rem_slot"), pop(1), pop(8), add_ri(8, 8), jmp("rt_mdvec_wbl"), label("rt_mdvec_wbp"), pop(0), label("rt_mdvec_ret"), add_ri(0, 5), xa_rt_act_emit_mdec_epi_dec_onto("rt_mdv_d0"), label("rt_mdec_map"), lea_rm(10, 8, 4), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_ri(1, 0), fun xa_rt_act_emit_mdmap_cnt_chk_onto/1, mov_mr(7, 0, 10), xa_rt_act_emit_mdec_pro_inc_onto(5, 16), mov_mr(5, -56, 7), mov_mr(5, -64, 2), mov_rrip(0, "rt_val_empty_map"), mov_mr(5, -40, 0), label("rt_mdmap_loop"), mov_rm(1, 5, -64), cmp_ri(1, 0), jcc("le", "rt_mdmap_done"), sub_ri(1, 1), mov_mr(5, -64, 1), mov_rm(7, 5, -56), call("rt_mdec_val"), mov_mr(5, -48, 0), mov_rm(7, 5, -56), call("rt_mdec_val"), mov_rr(2, 0), mov_rm(7, 5, -40), mov_rm(6, 5, -48), call("rt_b_map_put"), mov_mr(5, -40, 0), jmp("rt_mdmap_loop"), label("rt_mdmap_done"), mov_rm(0, 5, -40), xa_rt_act_emit_mdec_epi_dec_onto("rt_mdm_d0")).

%% Emit actor mailbox primitives: lazy self-registration, PID table lookup, lock-free MPSC push+futex wake, and LIFO-to-FIFO drain.
xa_rt_act_emit_mailbox_onto(Acc) ->
    xa_asm(Acc, label("rt_actor_ensure_self"), mov_rgs(0, 264), cmp_ri(0, 0), jcc("ne", "rt_aes_ret"), push(5), mov_rr(5, 4), sub_ri(4, 16), mov_ri(7, 96), call("rt_perm_alloc"), mov_mr(5, -8, 0), mov_ri(1, 0), mov_ri(2, 0), label("rt_aes_zloop"), cmp_ri(1, 12), jcc("ae", "rt_aes_zdone"), mov_xr64(0, 1, 2), add_ri(1, 1), jmp("rt_aes_zloop"), label("rt_aes_zdone"), mov_rgs(1, 8), mov_rr32(1, 1), mov_mr(0, 0, 1), mov_ri(2, 1), mov_mr(0, 40, 2), lea_rip(7, "rt_actor_lock"), call("rt_act_spin_lock"), mov_rm(0, 5, -8), mov_rm(1, 0, 0), and_ri(1, 1023), lea_rip(8, "xa_bss_base"), add_ri(8, 35840), mov_rx64(2, 8, 1), mov_mr(0, 8, 2), mov_xr64(8, 1, 0), lea_rip(7, "rt_actor_lock"), call("rt_act_spin_unlock"), mov_rm(0, 5, -8), mov_gsr(264, 0), mov_rr(4, 5), pop(5), label("rt_aes_ret"), ret(), label("rt_actor_lookup"), mov_rr32(10, 7), lea_rip(7, "rt_actor_lock"), call("rt_act_spin_lock"), mov_rr(1, 10), and_ri(1, 1023), lea_rip(8, "xa_bss_base"), add_ri(8, 35840), mov_rx64(0, 8, 1), label("rt_alk_loop"), cmp_ri(0, 0), jcc("e", "rt_alk_done"), mov_rm(2, 0, 0), cmp_rr(2, 10), jcc("e", "rt_alk_done"), mov_rm(0, 0, 8), jmp("rt_alk_loop"), label("rt_alk_done"), lea_rip(7, "rt_actor_lock"), call("rt_act_spin_unlock"), ret(), label("rt_actor_push_msg"), label("rt_apm_retry"), mov_rm(0, 7, 16), mov_mr(6, 0, 0), lock_cmpxchg_mr(7, 16, 6), jcc("ne", "rt_apm_retry"), mov_ri(1, 1), lock_xadd_mr(7, 32, 1), lea_rm(7, 7, 32), mov_ri(6, 129), mov_ri(2, 1), mov_ri(10, 0), mov_ri(8, 0), mov_ri(9, 0), mov_ri(0, 202), syscall(), ret(), label("rt_actor_drain_lifo"), mov_ri(1, 0), lock_xchg_mr(7, 16, 1), cmp_ri(1, 0), jcc("e", "rt_adl_empty"), mov_ri(0, 0), label("rt_adl_rev"), mov_rm(2, 1, 0), mov_mr(1, 0, 0), mov_rr(0, 1), mov_rr(1, 2), cmp_ri(1, 0), jcc("ne", "rt_adl_rev"), mov_mr(7, 24, 0), ret(), label("rt_adl_empty"), mov_ri(0, 0), ret()).

%% Emit rt_act_check_no_cell (forbid mutable cells across actors) and rt_act_freeze_clo (copy closure graph to permanent heap).
xa_rt_act_emit_spawn_freeze_onto(Acc) ->
    xa_asm(Acc, label("rt_act_check_no_cell"), call("rt_sb_stkchk"), test_ri(7, 7), jcc("e", "rt_cnc_ok"), cmp_ri(7, 7), jcc("e", "rt_cnc_ok"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 1), jcc("e", "rt_cnc_pair"), cmp_ri(0, 5), jcc("e", "rt_cnc_tag5"), cmp_ri(0, 4), jcc("e", "rt_cnc_clo"), ret(), label("rt_cnc_pair"), push(7), mov_rm(7, 7, 7), call("rt_act_check_no_cell"), pop(7), mov_rm(7, 7, 15), jmp("rt_act_check_no_cell"), label("rt_cnc_tag5"), mov_rm(0, 7, -5), mov_rr(1, 0), and_ri(1, 248), cmp_ri(1, 40), jcc("e", "rt_act_err_msg"), cmp_ri(1, 168), jcc("ne", "rt_cnc_chkvh"), mov_rm(7, 7, 11), jmp("rt_act_check_no_cell"), label("rt_cnc_chkvh"), cmp_ri(1, 104), jcc("e", "rt_cnc_slots"), cmp_ri(1, 232), jcc("ne", "rt_cnc_ok"), label("rt_cnc_slots"), shr_ri(0, 8), lea_rm(8, 7, -5), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 8), mov_mr(5, -16, 0), mov_ri(2, 16), mov_mr(5, -24, 2), label("rt_cnc_sloop"), mov_rm(2, 5, -24), mov_rm(1, 5, -16), cmp_rr(2, 1), jcc("ae", "rt_cnc_sdone"), mov_rm(8, 5, -8), add_rr(8, 2), mov_rm(7, 8, 0), add_ri(2, 8), mov_mr(5, -24, 2), call("rt_act_check_no_cell"), jmp("rt_cnc_sloop"), label("rt_cnc_sdone"), mov_rr(4, 5), pop(5), ret(), label("rt_cnc_clo"), lea_rm(8, 7, -4), mov_rm(0, 8, 24), cmp_ri(0, 0), jcc("le", "rt_cnc_ok"), shl_ri(0, 3), add_ri(0, 40), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 8), mov_mr(5, -16, 0), mov_ri(2, 40), mov_mr(5, -24, 2), jmp("rt_cnc_sloop"), label("rt_cnc_ok"), ret(), label("rt_act_freeze_clo"), mov_rr(0, 7), lea_rm(6, 7, -4), mov_rgs(8, 16), cmp_rr(6, 8), jcc("b", "rt_fcl_chkold"), mov_rgs(8, 24), cmp_rr(6, 8), jcc("b", "rt_fcl_do"), label("rt_fcl_chkold"), mov_rgs(8, 40), cmp_rr(6, 8), jcc("b", "rt_fcl_ret"), mov_rgs(8, 48), cmp_rr(6, 8), jcc("ae", "rt_fcl_ret"), label("rt_fcl_do"), call("rt_sb_stkchk"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 6), mov_rm(1, 6, 24), mov_mr(5, -24, 1), mov_rr(7, 1), shl_ri(7, 3), add_ri(7, 40), push(7), call("rt_perm_alloc"), pop(2), mov_mr(5, -16, 0), shl_ri(2, 8), or_ri(2, 32), mov_mr(0, 0, 2), mov_rm(8, 5, -8), mov_rm(1, 8, 8), mov_mr(0, 8, 1), mov_rm(1, 8, 16), mov_mr(0, 16, 1), mov_rm(1, 5, -24), mov_mr(0, 24, 1), mov_ri(1, 7), mov_mr(0, 32, 1), mov_ri(1, 0), mov_mr(5, -32, 1), label("rt_fcl_eloop"), mov_rm(1, 5, -32), mov_rm(2, 5, -24), cmp_rr(1, 2), jcc("ae", "rt_fcl_edone"), mov_rm(8, 5, -8), lea_rm(8, 8, 40), mov_rx64(7, 8, 1), push(7), call("rt_act_check_no_cell"), pop(7), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 4), jcc("e", "rt_fcl_eclo"), call("rt_freeze_val"), jmp("rt_fcl_estore"), label("rt_fcl_eclo"), call("rt_act_freeze_clo"), label("rt_fcl_estore"), mov_rm(9, 5, -16), lea_rm(9, 9, 40), mov_rm(1, 5, -32), mov_xr64(9, 1, 0), add_ri(1, 1), mov_mr(5, -32, 1), jmp("rt_fcl_eloop"), label("rt_fcl_edone"), mov_rm(0, 5, -16), add_ri(0, 4), mov_rr(4, 5), pop(5), label("rt_fcl_ret"), ret()).

%% Transfer only private heap objects. The temporary map has one memo slot
%% per aligned source address. Copies are appended to a contiguous heap and
%% scanned iteratively, so shared edges resolve to one copy.
xa_rt_act_emit_capture_open_onto(Acc) ->
    xa_asm(Acc, label("rt_act_copy_capture"), mov_rr(0, 7), mov_ri(2, 0), lea_rm(1, 7, -4), mov_rgs(8, 16), cmp_rr(1, 8), jcc("b", "rt_acp_test_old"), cmp_rr(1, 12), jcc("b", "rt_acp_open"), label("rt_acp_test_old"), mov_rgs(8, 40), cmp_rr(1, 8), jcc("b", "rt_acp_static"), mov_rgs(8, 56), cmp_rr(1, 8), jcc("b", "rt_acp_open"), label("rt_acp_static"), ret(), label("rt_acp_open"), push(5), mov_rr(5, 4), sub_ri(4, 80), mov_mr(5, -8, 7), mov_rr(0, 12), mov_rgs(1, 16), sub_rr(0, 1), mov_mr(5, -24, 0), mov_rgs(1, 56), mov_rgs(2, 40), sub_rr(1, 2), add_rr(0, 1), add_ri(0, 4095), and_ri(0, -4096), mov_mr(5, -16, 0), mov_rr(6, 0), shl_ri(6, 1), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), mov_ri(0, 9), syscall(), cmp_ri(0, 0), jcc("l", "rt_acp_mmap_fail"), mov_mr(5, -32, 0), mov_mr(5, -40, 0), mov_mr(5, -64, 0), mov_rm(1, 5, -16), add_rr(1, 0), mov_mr(5, -48, 1), mov_rm(7, 5, -8), call("rt_acp_value"), mov_mr(5, -56, 0)).

%% Iteratively Cheney-scan copied heap objects in the spawn capture buffer, rewriting internal pointers and clearing closure caches.
xa_rt_act_emit_capture_scan_onto(Acc) ->
    xa_asm(Acc, label("rt_acp_scan"), mov_rm(8, 5, -64), mov_rm(9, 5, -40), cmp_rr(8, 9), jcc("ae", "rt_acp_done"), mov_rm(0, 8, 0), mov_rr(1, 0), shr_ri(1, 8), add_rr(1, 8), mov_mr(5, -64, 1), mov_mr(5, -80, 1), and_ri(0, 248), cmp_ri(0, 8), jcc("e", "rt_acp_scan8"), xa_rt_emit_slot8_branches_onto("rt_acp_scan1"), cmp_ri(0, 32), jcc("e", "rt_acp_scan_clo"), cmp_ri(0, 104), jcc("e", "rt_acp_scan_vec"), cmp_ri(0, 168), jcc("e", "rt_acp_scan16"), cmp_ri(0, 232), jcc("e", "rt_acp_scan16_all"), jmp("rt_acp_scan"), label("rt_acp_scan_clo"), mov_ri(0, 7), mov_mr(8, 32, 0), add_ri(8, 40), jmp("rt_acp_scan_start"), label("rt_acp_scan_vec"), mov_rm(1, 8, 8), shl_ri(1, 3), lea_rm(0, 8, 16), add_rr(1, 0), mov_mr(5, -80, 1), mov_rr(8, 0), jmp("rt_acp_scan_start"), label("rt_acp_scan8"), add_ri(8, 8), jmp("rt_acp_scan_start"), label("rt_acp_scan1"), add_ri(8, 8), jmp("rt_acp_scan_single"), label("rt_acp_scan16_all"), add_ri(8, 16), jmp("rt_acp_scan_start"), label("rt_acp_scan16"), add_ri(8, 16), label("rt_acp_scan_single"), lea_rm(0, 8, 8), mov_mr(5, -80, 0), label("rt_acp_scan_start"), mov_mr(5, -72, 8), label("rt_acp_slots"), mov_rm(8, 5, -72), mov_rm(9, 5, -80), cmp_rr(8, 9), jcc("ae", "rt_acp_scan"), mov_rm(7, 8, 0), call("rt_acp_value"), mov_rm(8, 5, -72), mov_mr(8, 0, 0), add_ri(8, 8), mov_mr(5, -72, 8), jmp("rt_acp_slots")).

%% Copy one private young/old heap object into the spawn capture buffer via memo table, rejecting cells and marking shared futures.
xa_rt_act_emit_capture_value_onto(Acc) ->
    xa_asm(Acc, label("rt_acp_value"), mov_rr(0, 7), mov_rr(1, 7), and_ri(1, 7), jcc("e", "rt_acp_value_return"), cmp_ri(1, 7), jcc("e", "rt_acp_value_return"), mov_rr(6, 7), and_ri(6, -8), mov_rgs(8, 16), cmp_rr(6, 8), jcc("b", "rt_acp_value_old"), cmp_rr(6, 12), jcc("b", "rt_acp_memo"), label("rt_acp_value_old"), mov_rgs(8, 40), cmp_rr(6, 8), jcc("b", "rt_acp_value_return"), mov_rgs(9, 56), cmp_rr(6, 9), jcc("ae", "rt_acp_value_return"), mov_rm(9, 5, -24), sub_rr(8, 9), label("rt_acp_memo"), mov_rm(9, 5, -48), add_rr(9, 6), sub_rr(9, 8), mov_rm(0, 9, 0), test_rr(0, 0), jcc("ne", "rt_acp_value_return"), mov_rm(2, 6, 0), mov_rr(8, 2), and_ri(8, 248), cmp_ri(8, 40), jcc("e", "rt_acp_cell"), cmp_ri(8, 176), jcc("ne", "rt_acp_nofut"), mov_rm(8, 6, 16), cmp_ri(8, 1), jcc("be", "rt_acp_nofut"), mov_ri(10, 1), mov_mr(8, 56, 10), label("rt_acp_nofut"), mov_rm(0, 5, -40), or_rr(1, 0), mov_mr(9, 0, 1), mov_rr(7, 0), mov_rr(1, 2), shr_ri(1, 11), rep_movsq(), mov_mr(5, -40, 7), mov_rm(0, 9, 0), label("rt_acp_value_return"), ret()).

%% Trim unused pages and the memo half of the capture mmap, returning copied root and old-space bounds (or unmapping on error).
xa_rt_act_emit_capture_close_onto(Acc) ->
    xa_asm(Acc, label("rt_acp_done"), mov_rm(7, 5, -40), add_ri(7, 4095), and_ri(7, -4096), mov_mr(5, -8, 7), mov_rm(6, 5, -48), mov_rm(1, 5, -16), add_rr(6, 1), sub_rr(6, 7), mov_ri(0, 11), syscall(), mov_rm(0, 5, -56), mov_rm(2, 5, -32), mov_rm(8, 5, -40), mov_rm(9, 5, -8), jmp("rt_acp_return"), label("rt_acp_cell"), mov_rm(7, 5, -32), mov_rm(6, 5, -16), shl_ri(6, 1), mov_ri(0, 11), syscall(), mov_ri(2, 1), jmp("rt_acp_fail"), label("rt_acp_mmap_fail"), mov_ri(2, 0), label("rt_acp_fail"), mov_ri(0, 0), label("rt_acp_return"), mov_rr(4, 5), pop(5), ret()).

%% Assemble the 4-part Cheney capture copier transferring an actor closure's private heap graph to the child.
xa_rt_act_emit_copy_capture_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_act_emit_capture_open_onto(_Th1),
    _Th3 = xa_rt_act_emit_capture_scan_onto(_Th2),
    _Th4 = xa_rt_act_emit_capture_value_onto(_Th3),
    xa_rt_act_emit_capture_close_onto(_Th4).

%% Emit rt_xfer_pack's entry (rdi = value): build the frame, the inline buffer and memo table, and copy the root.
xa_rt_act_emit_xfer_pack_open_onto(Acc) ->
    xa_asm(Acc, label("rt_xfer_pack"), push(5), mov_rr(5, 4), sub_ri(4, 5296), mov_ri(0, 0), mov_mr(5, -8, 0), mov_mr(5, -16, 7), lea_rm(1, 5, -4272), mov_mr(5, -24, 1), mov_ri(1, 4096), mov_mr(5, -32, 1), mov_mr(5, -40, 0), lea_rm(1, 5, -5296), mov_mr(5, -48, 1), mov_ri(1, 64), mov_mr(5, -56, 1), mov_mr(5, -64, 0), mov_mr(5, -72, 0), mov_mr(5, -80, 0), mov_mr(5, -88, 0), mov_mr(5, -96, 0), mov_rm(8, 5, -48), mov_ri(1, 0), label("rt_xf_hz"), cmp_ri(1, 64), jcc("ae", "rt_xf_hzd"), mov_rr(2, 1), shl_ri(2, 4), add_rr(2, 8), mov_mr(2, 0, 0), add_ri(1, 1), jmp("rt_xf_hz"), label("rt_xf_hzd"), mov_rm(7, 5, -16), call("rt_xf_val"), mov_mr(5, -16, 0), mov_rm(1, 5, -80), cmp_ri(1, 0), jcc("ne", "rt_xf_fail")).

%% Emit the iterative Cheney scan: walk copied objects in image order and translate each pointer field in place.
xa_rt_act_emit_xfer_pack_scan_onto(Acc) ->
    xa_asm(Acc, label("rt_xf_scan"), mov_rm(1, 5, -72), mov_rm(2, 5, -40), cmp_rr(1, 2), jcc("ae", "rt_xf_done"), mov_rm(8, 5, -24), add_ri(8, 48), add_rr(8, 1), mov_rm(0, 8, 0), mov_rr(9, 0), shr_ri(9, 8), add_rr(9, 1), mov_mr(5, -120, 9), and_ri(0, 248), call("rt_xf_fields"), mov_mr(5, -104, 1), mov_mr(5, -112, 2), label("rt_xf_s_loop"), mov_rm(1, 5, -104), mov_rm(2, 5, -112), cmp_rr(1, 2), jcc("ae", "rt_xf_s_next"), mov_rm(8, 5, -24), add_ri(8, 48), mov_rm(9, 5, -72), add_rr(8, 9), add_rr(8, 1), mov_rm(7, 8, 0), call("rt_xf_val"), mov_rm(1, 5, -80), cmp_ri(1, 0), jcc("ne", "rt_xf_fail"), mov_rm(8, 5, -24), add_ri(8, 48), mov_rm(9, 5, -72), add_rr(8, 9), mov_rm(1, 5, -104), add_rr(8, 1), mov_mr(8, 0, 0), add_ri(1, 8), mov_mr(5, -104, 1), jmp("rt_xf_s_loop"), label("rt_xf_s_next"), mov_rm(1, 5, -120), mov_mr(5, -72, 1), jmp("rt_xf_scan")).

%% Emit rt_xf_fields (r8 = object, rax = header subtag): rcx/rdx = [start, end) byte offsets of its GC pointer fields
%% (rt_gc's Cheney-scan layout) clamped to the object size, both 0 for pointer-free objects; clobbers rax only.
xa_rt_act_emit_xfer_fields_onto(Acc) ->
    xa_asm(Acc, label("rt_xf_fields"), mov_ri(1, 0), mov_ri(2, 0), cmp_ri(0, 8), jcc("e", "rt_xf_fd_pair"), cmp_ri(0, 32), jcc("e", "rt_xf_fd_clo"), cmp_ri(0, 104), jcc("e", "rt_xf_fd_vec"), cmp_ri(0, 168), jcc("e", "rt_xf_fd_s16"), cmp_ri(0, 232), jcc("e", "rt_xf_fd_hn"), xa_rt_emit_slot8_branches_onto("rt_xf_fd_s8"), ret(), label("rt_xf_fd_pair"), mov_ri(1, 8), mov_ri(2, 24), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_s8"), mov_ri(1, 8), mov_ri(2, 16), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_s16"), mov_ri(1, 16), mov_ri(2, 24), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_hn"), mov_ri(1, 16), mov_rm(2, 8, 0), shr_ri(2, 8), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_vec"), mov_ri(1, 16), mov_rm(2, 8, 8), shl_ri(2, 3), add_ri(2, 16), jmp("rt_xf_fd_clamp"), label("rt_xf_fd_clo"), mov_ri(1, 32), mov_rm(2, 8, 24), add_ri(2, 1), shl_ri(2, 3), add_ri(2, 32), label("rt_xf_fd_clamp"), mov_rm(0, 8, 0), shr_ri(0, 8), cmp_rr(2, 0), jcc("be", "rt_xf_fd_ret"), mov_rr(2, 0), label("rt_xf_fd_ret"), ret()).

%% Emit rt_xf_val (rdi = value): immediates, symbols and shared binaries pass through; any other heap object is
%% looked up in the memo table and copied into the image once, returning its relocatable reference (0 + status).
xa_rt_act_emit_xfer_val_onto(Acc) ->
    xa_asm(Acc, label("rt_xf_val"), mov_rr(0, 7), mov_rr(1, 7), and_ri(1, 7), jcc("e", "rt_xf_v_ret"), cmp_ri(1, 7), jcc("e", "rt_xf_v_ret"), cmp_ri(1, 3), jcc("e", "rt_xf_v_ret"), mov_rr(6, 7), and_ri(6, -8), mov_rm(2, 6, 0), and_ri(2, 248), cmp_ri(2, 40), jcc("e", "rt_xf_v_cell"), cmp_ri(2, 144), jcc("ne", "rt_xf_v_heap"), cmp_ri(1, 2), jcc("e", "rt_xf_v_ret"), label("rt_xf_v_heap"), mov_mr(5, -128, 7), label("rt_xf_v_probe0"), mov_rm(6, 5, -128), and_ri(6, -8), mov_rr(9, 6), shr_ri(9, 3), mov_ri(10, -7046029254386353131), imul_rr(9, 10), shr_ri(9, 32), mov_rm(10, 5, -56), sub_ri(10, 1), and_rr(9, 10), mov_rm(11, 5, -48), label("rt_xf_v_probe"), mov_rr(2, 9), shl_ri(2, 4), add_rr(2, 11), mov_rm(0, 2, 0), cmp_ri(0, 0), jcc("e", "rt_xf_v_miss"), cmp_rr(0, 6), jcc("e", "rt_xf_v_hit"), add_ri(9, 1), and_rr(9, 10), jmp("rt_xf_v_probe"), label("rt_xf_v_hit"), mov_rm(0, 2, 8), ret(), label("rt_xf_v_miss"), mov_rm(0, 5, -64), add_ri(0, 1), shl_ri(0, 1), mov_rm(1, 5, -56), cmp_rr(0, 1), jcc("be", "rt_xf_v_room"), call("rt_xf_htgrow"), mov_rm(1, 5, -80), cmp_ri(1, 0), jcc("ne", "rt_xf_v_err"), jmp("rt_xf_v_probe0"), label("rt_xf_v_cell"), mov_ri(1, 1), mov_mr(5, -80, 1), label("rt_xf_v_err"), mov_ri(0, 0), label("rt_xf_v_ret"), ret(), fun xa_rt_act_emit_xfer_copy_onto/1).

%% Emit the copy half of rt_xf_val: reserve image space, copy the object, record source -> reference in the memo
%% table, and mark a copied future's block shared so neither future object frees it after a force.
xa_rt_act_emit_xfer_copy_onto(Acc) ->
    xa_asm(Acc, label("rt_xf_v_room"), mov_mr(5, -136, 2), mov_rm(6, 5, -128), and_ri(6, -8), mov_rm(1, 6, 0), test_ri(1, 7), jcc("ne", "rt_xf_v_bad"), shr_ri(1, 8), test_ri(1, 7), jcc("ne", "rt_xf_v_bad"), cmp_ri(1, 16), jcc("b", "rt_xf_v_bad"), mov_mr(5, -144, 1), mov_rr(7, 1), call("rt_xf_reserve"), mov_rm(1, 5, -80), cmp_ri(1, 0), jcc("ne", "rt_xf_v_err"), mov_rm(7, 5, -24), add_ri(7, 48), mov_rm(0, 5, -40), add_rr(7, 0), mov_rm(6, 5, -128), and_ri(6, -8), mov_rm(1, 5, -144), shr_ri(1, 3), rep_movsq(), mov_rm(0, 5, -40), mov_rm(1, 5, -144), add_rr(1, 0), mov_mr(5, -40, 1), mov_rm(1, 5, -128), and_ri(1, 7), or_rr(0, 1), mov_ri(1, -9223372036854775808), or_rr(0, 1), mov_rm(2, 5, -136), mov_rm(6, 5, -128), and_ri(6, -8), mov_mr(2, 0, 6), mov_mr(2, 8, 0), mov_rm(1, 5, -64), add_ri(1, 1), mov_mr(5, -64, 1), mov_rm(1, 6, 0), and_ri(1, 248), cmp_ri(1, 176), jcc("ne", "rt_xf_c_ret"), mov_rm(1, 6, 16), cmp_ri(1, 1), jcc("be", "rt_xf_c_ret"), mov_ri(2, 1), mov_mr(1, 56, 2), label("rt_xf_c_ret"), ret(), label("rt_xf_v_bad"), mov_ri(1, 4), mov_mr(5, -80, 1), mov_ri(0, 0), ret()).

%% Emit rt_xf_reserve (rdi = bytes): grow the image buffer by mmap + copy + munmap (at least 64 KiB, x4 below 16 MiB
%% then x2, never past the largest image, page-rounded: few syscalls per image; a 64 KiB buffer comes from the block
%% cache), safe because image references are offsets; sets status 3 past 512 MiB of objects and status 2 when mmap
%% fails.
xa_rt_act_emit_xfer_reserve_onto(Acc) ->
    xa_asm(Acc, label("rt_xf_reserve"), mov_rm(0, 5, -40), add_rr(0, 7), mov_rr(2, 0), add_ri(0, 48), mov_rm(1, 5, -32), cmp_rr(0, 1), jcc("be", "rt_xf_rs_ok"), cmp_ri(2, 536870912), jcc("a", "rt_xf_rs_big"), cmp_ri(1, 16777216), jcc("ae", "rt_xf_rs_x2"), shl_ri(1, 1), label("rt_xf_rs_x2"), shl_ri(1, 1), cmp_ri(1, 65536), jcc("ae", "rt_xf_rs_fl"), mov_ri(1, 65536), label("rt_xf_rs_fl"), cmp_ri(1, 536875008), jcc("be", "rt_xf_rs_cl"), mov_ri(1, 536875008), label("rt_xf_rs_cl"), add_ri(0, 4095), and_ri(0, -4096), cmp_rr(1, 0), jcc("ae", "rt_xf_rs_cap"), mov_rr(1, 0), label("rt_xf_rs_cap"), mov_mr(5, -152, 1), cmp_ri(1, 65536), jcc("ne", "rt_xf_rs_mmap"), call("rt_xf_blk_get"), cmp_ri(0, 0), jcc("ne", "rt_xf_rs_got"), mov_rm(1, 5, -152), label("rt_xf_rs_mmap"), mov_rr(6, 1), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("le", "rt_xf_rs_oom"), label("rt_xf_rs_got"), mov_mr(5, -160, 0), mov_rr(7, 0), mov_rm(6, 5, -24), mov_rm(1, 5, -40), add_ri(1, 48), shr_ri(1, 3), rep_movsq(), mov_rm(0, 5, -88), cmp_ri(0, 0), jcc("e", "rt_xf_rs_set"), mov_rm(7, 5, -24), mov_rm(6, 5, -32), call("rt_xf_blk_release"), label("rt_xf_rs_set"), mov_rm(0, 5, -160), mov_mr(5, -24, 0), mov_rm(1, 5, -152), mov_mr(5, -32, 1), mov_ri(1, 1), mov_mr(5, -88, 1), label("rt_xf_rs_ok"), ret(), label("rt_xf_rs_big"), mov_ri(1, 3), mov_mr(5, -80, 1), ret(), label("rt_xf_rs_oom"), mov_ri(1, 2), mov_mr(5, -80, 1), ret()).

%% Emit rt_xf_htgrow: grow the memo table (the inline 64 slots -> 4096, then x4) into a fresh zeroed mmap and reinsert
%% every entry (status 2 on failure). The new slot count lives in [rbp-152] while rehashing.
xa_rt_act_emit_xfer_htgrow_onto(Acc) ->
    xa_asm(Acc, label("rt_xf_htgrow"), mov_rm(6, 5, -56), shl_ri(6, 2), cmp_ri(6, 4096), jcc("ae", "rt_xf_hg_ncap"), mov_ri(6, 4096), label("rt_xf_hg_ncap"), mov_mr(5, -152, 6), shl_ri(6, 4), cmp_ri(6, 65536), jcc("ne", "rt_xf_hg_mmap"), call("rt_xf_blk_get"), cmp_ri(0, 0), jcc("e", "rt_xf_hg_mm64"), mov_ri(1, 0), label("rt_xf_hg_zero"), mov_ri(2, 0), mov_xr64(0, 1, 2), add_ri(1, 1), cmp_ri(1, 8192), jcc("b", "rt_xf_hg_zero"), jmp("rt_xf_hg_got"), label("rt_xf_hg_mm64"), mov_ri(6, 65536), label("rt_xf_hg_mmap"), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("le", "rt_xf_rs_oom"), label("rt_xf_hg_got"), mov_mr(5, -160, 0), mov_ri(1, 0), mov_mr(5, -168, 1), label("rt_xf_hg_loop"), mov_rm(1, 5, -168), mov_rm(2, 5, -56), cmp_rr(1, 2), jcc("ae", "rt_xf_hg_done"), mov_rm(8, 5, -48), shl_ri(1, 4), add_rr(8, 1), mov_rm(6, 8, 0), cmp_ri(6, 0), jcc("e", "rt_xf_hg_next"), mov_rm(7, 8, 8), mov_rr(9, 6), shr_ri(9, 3), mov_ri(10, -7046029254386353131), imul_rr(9, 10), shr_ri(9, 32), mov_rm(10, 5, -152), sub_ri(10, 1), and_rr(9, 10), mov_rm(11, 5, -160), label("rt_xf_hg_probe"), mov_rr(2, 9), shl_ri(2, 4), add_rr(2, 11), mov_rm(0, 2, 0), cmp_ri(0, 0), jcc("e", "rt_xf_hg_put"), add_ri(9, 1), and_rr(9, 10), jmp("rt_xf_hg_probe"), label("rt_xf_hg_put"), mov_mr(2, 0, 6), mov_mr(2, 8, 7), label("rt_xf_hg_next"), mov_rm(1, 5, -168), add_ri(1, 1), mov_mr(5, -168, 1), jmp("rt_xf_hg_loop"), label("rt_xf_hg_done"), mov_rm(0, 5, -96), cmp_ri(0, 0), jcc("e", "rt_xf_hg_set"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), shl_ri(6, 4), call("rt_xf_blk_release"), label("rt_xf_hg_set"), mov_rm(0, 5, -160), mov_mr(5, -48, 0), mov_rm(0, 5, -152), mov_mr(5, -56, 0), mov_ri(0, 1), mov_mr(5, -96, 0), ret()).

%% Emit rt_xfer_pack's exit: write the image header, move an inline image into a 4 KiB slab message (a mapped one is
%% handed over as is, its unused tail unmapped only when that saves at least 64 KiB), free the memo table; rax =
%% message, rdx = 0 (failure: rax = 0, rdx = status).
xa_rt_act_emit_xfer_pack_close_onto(Acc) ->
    xa_asm(Acc, label("rt_xf_done"), mov_rm(8, 5, -24), mov_rm(0, 5, -16), mov_mr(8, 24, 0), mov_rm(0, 5, -40), mov_mr(8, 32, 0), mov_ri(0, 0), mov_mr(8, 40, 0), mov_rm(0, 5, -88), cmp_ri(0, 0), jcc("ne", "rt_xf_d_mm"), mov_rm(7, 5, -40), add_ri(7, 24), call("rt_msg_alloc_try"), cmp_ri(0, 0), jcc("e", "rt_xf_d_oom"), mov_mr(5, -120, 0), lea_rm(7, 0, 24), mov_rm(6, 5, -24), add_ri(6, 24), mov_rm(1, 5, -40), add_ri(1, 24), shr_ri(1, 3), rep_movsq(), mov_rm(0, 5, -120), mov_rm(1, 5, -40), add_ri(1, 24), mov_mr(0, 16, 1), jmp("rt_xf_d_ht"), label("rt_xf_d_mm"), mov_rm(7, 5, -40), add_ri(7, 4143), and_ri(7, -4096), mov_rm(6, 5, -32), mov_rr(0, 6), sub_rr(0, 7), cmp_ri(0, 65536), jcc("l", "rt_xf_d_hdr"), mov_mr(5, -32, 7), sub_rr(6, 7), mov_rm(0, 5, -24), add_rr(7, 0), mov_ri(0, 11), syscall(), label("rt_xf_d_hdr"), mov_rm(8, 5, -24), mov_ri(0, 0), mov_mr(8, 0, 0), mov_rm(1, 5, -32), mov_mr(8, 8, 1), mov_rm(1, 5, -40), add_ri(1, 24), mov_mr(8, 16, 1), mov_mr(5, -120, 8), label("rt_xf_d_ht"), mov_rm(0, 5, -96), cmp_ri(0, 0), jcc("e", "rt_xf_d_ret"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), shl_ri(6, 4), call("rt_xf_blk_release"), label("rt_xf_d_ret"), mov_rm(0, 5, -120), mov_ri(2, 0), mov_rr(4, 5), pop(5), ret(), label("rt_xf_d_oom"), mov_ri(1, 2), mov_mr(5, -80, 1), label("rt_xf_fail"), mov_rm(0, 5, -88), cmp_ri(0, 0), jcc("e", "rt_xf_f_ht"), mov_rm(7, 5, -24), mov_rm(6, 5, -32), call("rt_xf_blk_release"), label("rt_xf_f_ht"), mov_rm(0, 5, -96), cmp_ri(0, 0), jcc("e", "rt_xf_f_ret"), mov_rm(7, 5, -48), mov_rm(6, 5, -56), shl_ri(6, 4), call("rt_xf_blk_release"), label("rt_xf_f_ret"), mov_ri(0, 0), mov_rm(2, 5, -80), mov_rr(4, 5), pop(5), ret()).

%% Emit rt_xfer_unpack (rdi = image message, not freed): rebuild the value in the current heap with one rt_alloc
%% (the only GC point; the image is off-heap) plus a linear relocation pass. A null message (the producer ran out of
%% memory) raises the out-of-memory error.
xa_rt_act_emit_xfer_unpack_onto(Acc) ->
    xa_asm(Acc, label("rt_xfer_unpack"), cmp_ri(7, 0), jcc("e", "rt_gc_oom"), mov_rm(0, 7, 24), mov_rm(1, 7, 32), cmp_ri(1, 0), jcc("ne", "rt_xu_go"), ret(), label("rt_xu_go"), xa_rt_pro_with(3, 32), mov_mr(5, -40, 7), mov_rr(7, 1), call("rt_alloc"), mov_mr(5, -48, 0), mov_rr(7, 0), mov_rm(6, 5, -40), mov_rm(1, 6, 32), add_rr(1, 0), mov_mr(5, -56, 1), mov_rm(1, 6, 32), add_ri(6, 48), shr_ri(1, 3), rep_movsq(), mov_rm(8, 5, -48), label("rt_xu_obj"), mov_rm(11, 5, -56), cmp_rr(8, 11), jcc("ae", "rt_xu_root"), mov_rm(0, 8, 0), mov_rr(9, 0), shr_ri(9, 8), mov_mr(5, -64, 9), and_ri(0, 248), call("rt_xf_fields"), label("rt_xu_f"), cmp_rr(1, 2), jcc("ae", "rt_xu_next"), mov_rr(10, 8), add_rr(10, 1), mov_rm(0, 10, 0), call("rt_xu_reloc"), mov_mr(10, 0, 0), add_ri(1, 8), jmp("rt_xu_f"), label("rt_xu_next"), mov_rm(9, 5, -64), add_rr(8, 9), jmp("rt_xu_obj"), label("rt_xu_root"), mov_rm(7, 5, -40), mov_rm(0, 7, 24), call("rt_xu_reloc"), 'xa-rt-epi-onto', label("rt_xu_reloc"), mov_rr(11, 0), and_ri(11, 7), jcc("e", "rt_xu_r_ret"), cmp_ri(11, 7), jcc("e", "rt_xu_r_ret"), cmp_ri(0, 0), jcc("ge", "rt_xu_r_ret"), mov_ri(11, 9223372036854775807), and_rr(0, 11), mov_rm(11, 5, -48), add_rr(0, 11), label("rt_xu_r_ret"), ret(), label("rt_xfer_raise"), and_ri(4, -16), sub_ri(4, 8), cmp_ri(2, 2), jcc("e", "rt_gc_oom"), call("rt_xfer_status_cstr"), jmp("rt_fatal"), label("rt_xfer_status_cstr"), lea_rip(7, "rt_msg_xfer_bad"), cmp_ri(2, 3), jcc("ne", "rt_xsc_cell"), lea_rip(7, "rt_msg_xfer_big"), ret(), label("rt_xsc_cell"), cmp_ri(2, 1), jcc("ne", "rt_xsc_ret"), lea_rip(7, "rt_msg_xfer_cell"), label("rt_xsc_ret"), ret(), label("rt_xf_blk_get"), lea_rip(7, "rt_xf_blk_lock"), call("rt_act_spin_lock"), lea_rip(9, "rt_xf_blk_head"), mov_rm(0, 9, 0), cmp_ri(0, 0), jcc("e", "rt_xbg_out"), mov_rm(7, 0, 0), mov_mr(9, 0, 7), lea_rip(9, "rt_xf_blk_cnt"), mov_rm(7, 9, 0), sub_ri(7, 1), mov_mr(9, 0, 7), label("rt_xbg_out"), lea_rip(7, "rt_xf_blk_lock"), jmp("rt_act_spin_unlock"), label("rt_xf_blk_put"), mov_rr(10, 7), lea_rip(7, "rt_xf_blk_lock"), call("rt_act_spin_lock"), mov_ri(0, 0), lea_rip(9, "rt_xf_blk_cnt"), mov_rm(7, 9, 0), cmp_ri(7, 32), jcc("ae", "rt_xbp_out"), add_ri(7, 1), mov_mr(9, 0, 7), lea_rip(9, "rt_xf_blk_head"), mov_rm(7, 9, 0), mov_mr(10, 0, 7), mov_mr(9, 0, 10), mov_ri(0, 1), label("rt_xbp_out"), lea_rip(7, "rt_xf_blk_lock"), jmp("rt_act_spin_unlock"), label("rt_xfer_unwind_end"), push(8), mov_rgs(8, 69656), cmp_ri(8, 0), jcc("ne", "rt_xue_free"), pop(8), ret(), label("rt_xue_free"), push(0), push(1), push(2), push(6), push(7), push(9), push(10), push(11), mov_ri(0, 0), mov_gsr(69656, 0), mov_rr(7, 8), call("rt_msg_free"), pop(11), pop(10), pop(9), pop(7), pop(6), pop(2), pop(1), pop(0), pop(8), ret(), label("rt_xf_blk_release"), cmp_ri(6, 65536), jcc("ne", "rt_xbr_unmap"), push(7), call("rt_xf_blk_put"), pop(7), cmp_ri(0, 0), jcc("ne", "rt_xbr_ret"), mov_ri(6, 65536), label("rt_xbr_unmap"), mov_ri(0, 11), syscall(), label("rt_xbr_ret"), ret()).

%% Assemble the in-process task value transfer: rt_xfer_pack (graph -> off-heap image) and rt_xfer_unpack.
xa_rt_act_emit_xfer_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_act_emit_xfer_pack_open_onto(_Th1),
    _Th3 = xa_rt_act_emit_xfer_pack_scan_onto(_Th2),
    _Th4 = xa_rt_act_emit_xfer_pack_close_onto(_Th3),
    _Th5 = xa_rt_act_emit_xfer_fields_onto(_Th4),
    _Th6 = xa_rt_act_emit_xfer_val_onto(_Th5),
    _Th7 = xa_rt_act_emit_xfer_reserve_onto(_Th6),
    _Th8 = xa_rt_act_emit_xfer_htgrow_onto(_Th7),
    xa_rt_act_emit_xfer_unpack_onto(_Th8).

%% Adopt the capture mapping before decoding allocates. The child entry
%% keeps the closure in a stack root throughout argument decoding.
xa_rt_act_emit_adopt_capture_onto(Acc) ->
    xa_asm(Acc, label("rt_act_adopt_capture"), mov_rgs(8, 264), mov_rm(1, 8, 96), test_rr(1, 1), jcc("e", "rt_act_adopt_done"), mov_rgs(7, 40), mov_rgs(6, 48), sub_rr(6, 7), mov_ri(0, 11), syscall(), mov_rgs(8, 264), mov_rm(1, 8, 96), mov_gsr(40, 1), mov_gsr(64, 1), mov_rm(1, 8, 104), mov_gsr(56, 1), mov_rm(1, 8, 112), mov_gsr(48, 1), mov_gsr(72, 1), label("rt_act_adopt_done"), mov_rm(7, 8, 80), mov_ri(0, 0), mov_mr(8, 80, 0), ret()).

%% Clean up actor table entry, queued messages, 2 MiB stack, capture mapping, and encoded args if clone(2) or copy fails.
xa_rt_act_emit_spawn_fail_onto(Acc) ->
    xa_asm(Acc, label("rt_spw_clone_fail"), mov_rm(7, 5, -80), call("rt_actor_unlink"), mov_rm(8, 5, -80), lea_rm(7, 8, 48), call("rt_act_spin_lock"), mov_rm(8, 5, -80), mov_ri(0, 0), mov_mr(8, 40, 0), mov_rm(1, 8, 16), mov_mr(8, 16, 0), mov_mr(5, -120, 1), lea_rm(7, 8, 48), call("rt_act_spin_unlock"), label("rt_spw_fail_mail"), mov_rm(7, 5, -120), test_rr(7, 7), jcc("e", "rt_spw_fail_stack"), mov_rm(1, 7, 0), mov_mr(5, -120, 1), call("rt_msg_free"), jmp("rt_spw_fail_mail"), label("rt_spw_fail_stack"), mov_rm(7, 5, -88), mov_ri(6, 2097152), mov_ri(0, 11), syscall(), label("rt_spw_map_fail"), mov_rm(7, 5, -96), test_rr(7, 7), jcc("e", "rt_spw_fail_args"), mov_rm(6, 5, -112), sub_rr(6, 7), mov_ri(0, 11), syscall(), label("rt_spw_fail_args"), mov_rm(7, 5, -64), call("rt_msg_free"), jmp("rt_act_err_clone"), label("rt_spw_copy_fail"), mov_mr(5, -96, 2), mov_rm(7, 5, -64), call("rt_msg_free"), mov_rm(2, 5, -96), test_rr(2, 2), jcc("ne", "rt_act_err_msg"), jmp("rt_act_err_clone")).

%% Emit rt_b_spawn: copy closure captures, allocate actor struct + guarded 2 MiB stack, register PID, and clone(2) OS thread.
xa_rt_act_emit_spawn_onto(Acc) ->
    xa_asm(Acc, xa_rt_act_emit_sb_nospawn_onto("rt_b_spawn"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 4), jcc("ne", "rt_act_err_not_fn"), xa_rt_pro_with(5, 80), mov_mr(5, -40, 7), mov_mr(5, -48, 6), call("rt_enter_multicore"), call("rt_actor_ensure_self"), mov_rm(7, 5, -48), mov_ri(6, 0), call("rt_msg_encode"), mov_mr(5, -64, 0), mov_rm(7, 5, -40), call("rt_act_copy_capture"), test_rr(0, 0), jcc("e", "rt_spw_copy_fail"), mov_mr(5, -56, 0), mov_mr(5, -96, 2), mov_mr(5, -104, 8), mov_mr(5, -112, 9), mov_ri(0, 1), lea_rip(1, "rt_next_local_id"), lock_xadd_mr(1, 0, 0), mov_mr(5, -72, 0), mov_ri(7, 120), call("rt_perm_alloc"), mov_mr(5, -80, 0), mov_ri(1, 0), mov_ri(2, 0), label("rt_spw_zloop"), cmp_ri(1, 15), jcc("ae", "rt_spw_zdone"), mov_xr64(0, 1, 2), add_ri(1, 1), jmp("rt_spw_zloop"), label("rt_spw_zdone"), mov_rm(1, 5, -72), mov_mr(0, 0, 1), mov_ri(1, 1), mov_mr(0, 40, 1), mov_rm(1, 5, -56), mov_mr(0, 80, 1), mov_rm(1, 5, -64), mov_mr(0, 88, 1), mov_rm(1, 5, -96), mov_mr(0, 96, 1), mov_rm(1, 5, -104), mov_mr(0, 104, 1), mov_rm(1, 5, -112), mov_mr(0, 112, 1), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 2097152), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("l", "rt_spw_map_fail"), fun xa_rt_act_emit_spw_mprot_onto/1, mov_rm(8, 5, -80), mov_mr(8, 64, 0), mov_ri(1, 2097152), mov_mr(8, 72, 1), lea_rip(7, "rt_actor_lock"), call("rt_act_spin_lock"), mov_rm(0, 5, -80), mov_rm(1, 5, -72), and_ri(1, 1023), lea_rip(8, "xa_bss_base"), add_ri(8, 35840), mov_rx64(2, 8, 1), mov_mr(0, 8, 2), mov_xr64(8, 1, 0), lea_rip(7, "rt_actor_lock"), call("rt_act_spin_unlock"), mov_rm(6, 5, -88), add_ri(6, 2097136), mov_rm(8, 5, -80), mov_mr(6, 0, 8), mov_ri(0, 56), mov_ri(7, 69376), mov_ri(2, 0), mov_ri(10, 0), mov_ri(8, 0), syscall(), cmp_ri(0, 0), jcc("e", "rt_actor_child_entry"), jcc("l", "rt_spw_clone_fail"), mov_ri(7, 16), call("rt_alloc"), mov_ri(1, 4168), mov_mr(0, 0, 1), mov_rrip(2, "rt_node_id"), shl_ri(2, 32), mov_rm(1, 5, -72), mov_rr32(1, 1), or_rr(2, 1), mov_mr(0, 8, 2), add_ri(0, 5), 'xa-rt-epi-onto', fun xa_rt_act_emit_spawn_fail_onto/1).

%% Emit rt_actor_catch: unlock any tracked runtime spinlocks, reset actor heap, and notify monitors with (down pid error) on crash.
xa_rt_act_emit_actor_catch_onto(Acc) ->
    xa_asm(Acc, label("rt_actor_catch"), mov_ri(0, 0), mov_gsr(63392, 0), mov_rgs(8, 432), test_ri(8, 1), jcc("e", "rt_acx_c2"), lea_rip(9, "rt_perm_lock"), mov_ri(10, 0), mov_mr(9, 0, 10), label("rt_acx_c2"), test_ri(8, 2), jcc("e", "rt_acx_c4"), lea_rip(9, "rt_sym_lock"), mov_ri(10, 0), mov_mr(9, 0, 10), label("rt_acx_c4"), test_ri(8, 4), jcc("e", "rt_acx_c8"), lea_rip(9, "xa_bss_base"), add_ri(9, 46592), mov_ri(10, 0), mov_mr(9, 40, 10), label("rt_acx_c8"), test_ri(8, 8), jcc("e", "rt_acx_cd"), lea_rip(9, "xa_bss_base"), add_ri(9, 46592), mov_ri(10, 0), mov_mr(9, 2176, 10), label("rt_acx_cd"), mov_ri(9, 0), mov_gsr(432, 9), mov_rgs(8, 264), mov_rm(4, 8, 64), add_ri(4, 2097112), lea_rm(5, 4, 16), mov_ri(0, 1), mov_mr(5, -8, 0), mov_ri(3, 7), mov_ri(14, 7), mov_ri(15, 7), call("rt_pool_reset_scratch_heap"), mov_ri(0, 0), mov_gsr(208, 0), mov_gsr(96, 0), mov_ri(7, 1), jmp("rt_ace_cleanup")).

%% Emit rt_actor_child_entry (thread bootstrap, capture adoption, invoke, unmap+exit) and rt_actor_exit_cleanup (monitor DOWN + drain).
xa_rt_act_emit_child_exit_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_act_emit_adopt_capture_onto/1, label("rt_actor_child_entry"), mov_rm(14, 4, 0), mov_ri(5, 0), mov_ri(3, 7), mov_ri(15, 7), mov_rrip(7, "rt_semi_size"), mov_ri(0, 65536), cmp_rr(7, 0), jcc("be", "rt_ace_ssz"), mov_rr(7, 0), label("rt_ace_ssz"), mov_ri(6, 1), mov_rrip(2, "rt_node_id"), shl_ri(2, 32), mov_rm(0, 14, 0), mov_rr32(0, 0), or_rr(2, 0), call("rt_init_thread_tls"), mov_gsr(264, 14), fun xa_rt_act_emit_child_floor_onto/1, mov_ri(14, 7), push(5), mov_rr(5, 4), mov_ri(0, 1), push(0), call("rt_act_adopt_capture"), push(7), mov_rgs(8, 264), mov_rm(7, 8, 88), call("rt_msg_decode"), push(0), mov_rgs(8, 264), mov_rm(7, 8, 88), mov_ri(1, 0), mov_mr(8, 88, 1), call("rt_msg_free"), pop(6), mov_rm(7, 5, -16), lea_rip(0, "rt_actor_catch"), mov_gsr(63392, 0), call("rt_apply_list"), mov_ri(0, 0), mov_gsr(63392, 0), mov_ri(7, 0), label("rt_ace_cleanup"), call("rt_actor_exit_cleanup"), mov_rgs(7, 16), mov_rgs(6, 32), mov_ri(0, 11), syscall(), mov_rgs(7, 40), cmp_ri(7, 0), jcc("e", "rt_ace_frem"), mov_rgs(6, 48), sub_rr(6, 7), mov_ri(0, 11), syscall(), label("rt_ace_frem"), mov_rgs(7, 120), cmp_ri(7, 0), jcc("e", "rt_ace_ftls"), mov_rgs(6, 136), shl_ri(6, 3), mov_ri(0, 11), syscall(), label("rt_ace_ftls"), mov_rgs(8, 264), mov_rm(14, 8, 64), mov_rm(15, 8, 72), mov_rgs(7, 0), mov_ri(6, xa_rt_tls_size()), mov_ri(0, 11), syscall(), mov_rr(7, 14), mov_rr(6, 15), mov_ri(0, 11), syscall(), mov_ri(0, 60), mov_ri(7, 0), syscall(), fun xa_rt_act_emit_actor_catch_onto/1, label("rt_actor_exit_cleanup"), xa_rt_pro_with(5, 32), mov_mr(5, -80, 7), mov_rgs(8, 264), mov_mr(5, -56, 8), fun xa_rt_act_emit_aec_unlink_onto/1, call("rt_act_spin_lock"), mov_rm(8, 5, -56), mov_ri(0, 0), mov_mr(8, 40, 0), mov_rm(1, 8, 56), mov_mr(8, 56, 0), mov_mr(5, -64, 1), lea_rm(7, 8, 48), call("rt_act_spin_unlock"), mov_rm(1, 5, -64), cmp_ri(1, 0), jcc("e", "rt_aec_drain"), call("rt_b_self"), mov_mr(5, -40, 0), mov_rm(1, 5, -80), cmp_ri(1, 0), jcc("ne", "rt_aec_symerr"), lea_rip(7, "rt_sym_normal_cstr"), mov_ri(6, 6), jmp("rt_aec_symgo"), label("rt_aec_symerr"), lea_rip(7, "rt_sym_error_cstr"), mov_ri(6, 5), label("rt_aec_symgo"), call("rt_intern_buf"), mov_rr(7, 0), mov_ri(6, 7), call("rt_b_cons"), mov_rr(6, 0), mov_rm(7, 5, -40), call("rt_b_cons"), mov_mr(5, -48, 0), lea_rip(7, "rt_sym_down_cstr"), mov_ri(6, 4), call("rt_intern_buf"), mov_rr(7, 0), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), label("rt_aec_mloop"), mov_rm(8, 5, -64), cmp_ri(8, 0), jcc("e", "rt_aec_drain"), mov_rm(7, 8, 0), mov_rm(9, 8, 8), mov_mr(5, -64, 9), fun xa_rt_act_emit_aec_mon_free_lookup_onto/1, cmp_ri(0, 0), jcc("e", "rt_aec_mloop"), mov_rm(1, 0, 40), cmp_ri(1, 0), jcc("e", "rt_aec_mloop"), mov_mr(5, -72, 0), mov_rm(7, 5, -48), mov_ri(6, 0), call("rt_msg_encode"), mov_rm(7, 5, -72), mov_rr(6, 0), fun xa_rt_act_emit_aec_push_safe_onto/1, jmp("rt_aec_mloop"), label("rt_aec_drain"), mov_rm(8, 5, -56), mov_rm(9, 8, 24), mov_ri(0, 0), mov_mr(8, 24, 0), mov_mr(5, -64, 9), label("rt_aec_floop"), mov_rm(7, 5, -64), cmp_ri(7, 0), jcc("e", "rt_aec_dhead"), mov_rm(9, 7, 0), mov_mr(5, -64, 9), call("rt_msg_free"), jmp("rt_aec_floop"), label("rt_aec_dhead"), mov_rm(8, 5, -56), mov_ri(1, 0), fun xa_rt_act_emit_aec_drain_lock_onto/1, mov_mr(5, -64, 1), label("rt_aec_hloop"), mov_rm(7, 5, -64), cmp_ri(7, 0), jcc("e", "rt_aec_done"), mov_rm(9, 7, 0), mov_mr(5, -64, 9), call("rt_msg_free"), jmp("rt_aec_hloop"), label("rt_aec_done"), 'xa-rt-epi-onto').

%% Emit rt_b_send (local MPSC push or framed deadline-bounded TCP send) and rt_b_recv (stash hit, FIFO pop, or futex wait).
xa_rt_act_emit_send_recv_onto(Acc) ->
    xa_asm(Acc, label("rt_b_send"), mov_ri(1, 32), call("rt_sb_chk_cap"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_act_err_not_pid"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 72), jcc("ne", "rt_act_err_not_pid"), xa_rt_pro_with(5, 64), mov_mr(5, -40, 7), mov_mr(5, -48, 6), call("rt_enter_multicore"), call("rt_actor_ensure_self"), mov_rm(8, 5, -40), mov_rm(9, 8, 3), mov_mr(5, -56, 9), mov_rr(10, 9), shr_ri(10, 32), mov_rrip(11, "rt_node_id"), cmp_rr(10, 11), jcc("ne", "rt_snd_remote"), mov_rm(7, 5, -48), mov_ri(6, 0), call("rt_msg_encode"), mov_mr(5, -64, 0), mov_rm(7, 5, -56), mov_rr32(7, 7), call("rt_actor_lookup"), cmp_ri(0, 0), jcc("e", "rt_snd_drop"), mov_rm(1, 0, 40), cmp_ri(1, 0), jcc("e", "rt_snd_drop"), mov_rr(7, 0), mov_rm(6, 5, -64), xa_rt_act_emit_send_safe_onto("rt_snd_drop"), mov_rm(0, 5, -48), 'xa-rt-epi-onto', label("rt_snd_drop"), mov_rm(7, 5, -64), call("rt_msg_free"), mov_rm(0, 5, -48), 'xa-rt-epi-onto', label("rt_snd_remote"), mov_rr(7, 10), call("rt_peer_lookup"), cmp_ri(0, 0), jcc("e", "rt_act_err_net"), mov_mr(5, -72, 0), mov_rm(7, 5, -48), mov_ri(6, 1), call("rt_msg_encode"), mov_mr(5, -64, 0), mov_rm(1, 0, 16), lea_rm(8, 5, -88), mov_ri(9, 0), mov_xr32(8, 9, 1), mov_rm(2, 5, -56), mov_mr(5, -84, 2), call("rt_tcp_now_ns"), cmp_ri(0, 0), jcc("l", "rt_snd_rnowait"), add_ri(0, 999999999), mov_mr(5, -104, 0), mov_rr(6, 0), mov_rm(8, 5, -72), lea_rm(7, 8, 16), call("rt_tcp_lock_until"), cmp_ri(0, 0), jcc("l", "rt_snd_rnowait"), mov_rm(8, 5, -72), mov_rm(0, 8, 8), cmp_ri(0, 0), jcc("l", "rt_snd_rfail"), mov_mr(5, -96, 0), mov_rm(7, 5, -96), lea_rm(6, 5, -88), mov_ri(2, 12), mov_rm(10, 5, -104), call("rt_tcp_write_until"), cmp_ri(0, 0), jcc("l", "rt_snd_retire"), mov_rm(10, 5, -64), mov_rm(2, 10, 16), mov_rm(7, 5, -96), lea_rm(6, 10, 24), mov_rm(10, 5, -104), call("rt_tcp_write_until"), cmp_ri(0, 0), jcc("l", "rt_snd_retire"), mov_ri(0, 0), jmp("rt_snd_rfinish"), label("rt_snd_retire"), mov_rm(8, 5, -72), mov_ri(0, -1), mov_mr(8, 8, 0), mov_rm(7, 5, -96), mov_ri(0, 3), syscall(), label("rt_snd_rfail"), mov_ri(0, -1), label("rt_snd_rfinish"), mov_mr(5, -96, 0), mov_rm(8, 5, -72), lea_rm(7, 8, 16), call("rt_act_spin_unlock"), jmp("rt_snd_rfree"), label("rt_snd_rnowait"), mov_ri(0, -1), mov_mr(5, -96, 0), label("rt_snd_rfree"), mov_rm(7, 5, -64), call("rt_msg_free"), mov_rm(0, 5, -96), cmp_ri(0, 0), jcc("l", "rt_act_err_net"), mov_rm(0, 5, -48), 'xa-rt-epi-onto', label("rt_b_recv"), mov_ri(1, 32), call("rt_sb_chk_cap"), xa_rt_act_emit_stash_hit_onto("rt_rcv_nostash"), ret(), label("rt_rcv_nostash"), xa_rt_pro_with(4, 32), call("rt_actor_ensure_self"), mov_mr(5, -48, 0), label("rt_rcv_loop"), mov_rm(8, 5, -48), mov_rm(0, 8, 24), cmp_ri(0, 0), jcc("ne", "rt_rcv_pop"), mov_rm(9, 8, 32), mov_mr(5, -64, 9), mov_rr(7, 8), call("rt_actor_drain_lifo"), cmp_ri(0, 0), jcc("ne", "rt_rcv_pop"), mov_rm(8, 5, -48), lea_rm(7, 8, 32), mov_ri(6, 128), mov_rm(2, 5, -64), mov_ri(10, 0), mov_ri(8, 0), mov_ri(9, 0), mov_ri(0, 202), syscall(), jmp("rt_rcv_loop"), label("rt_rcv_pop"), mov_rm(8, 5, -48), mov_rm(1, 0, 0), mov_mr(8, 24, 1), mov_mr(5, -56, 0), mov_rr(7, 0), call("rt_msg_decode"), mov_mr(5, -72, 2), mov_mr(5, -40, 0), mov_rm(7, 5, -56), call("rt_msg_free"), mov_rm(2, 5, -72), cmp_ri(2, 0), jcc("e", "rt_rcv_loop"), mov_rm(0, 5, -40), 'xa-rt-epi-onto').

%% Pop and return the head of the actor's selective-receive stash list (TLS[65480]) if non-empty.
xa_rt_act_emit_stash_hit_onto(NostashLbl, Acc) ->
    xa_asm(Acc, mov_rgs(0, 65480), mov_rr(1, 0), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", NostashLbl), mov_rm(1, 0, 15), mov_gsr(65480, 1), mov_rm(0, 0, 7)).

%% Read CLOCK_MONOTONIC via clock_gettime(228) and convert timespec to absolute nanoseconds in rax.
xa_rt_act_emit_recv_clock_onto(TsOff, FailLbl, Acc) ->
    xa_asm(Acc, mov_ri(0, 228), mov_ri(7, 1), lea_rm(6, 5, TsOff), syscall(), test_rr(0, 0), jcc("s", FailLbl), mov_rm(0, 5, TsOff), mov_ri(1, 1000000000), imul_rr(0, 1), mov_rm(2, 5, (TsOff + 8)), add_rr(0, 2)).

%% Emit rt_b_recv_timeout: stash check or monotonic-deadline futex wait returning (ok . msg) or nil on timeout.
xa_rt_act_emit_recv_timeout_mon_onto(Acc) ->
    xa_asm(xa_asm(Acc, label("rt_b_recv_timeout"), mov_ri(1, 32)), call("rt_sb_chk_cap"), test_ri(7, 7), jcc("ne", "rt_act_err_not_num"), sar_ri(7, 3), xa_rt_pro_with(4, 72), mov_mr(5, -64, 7), xa_rt_act_emit_stash_hit_onto("rt_rtm_nostash"), mov_mr(5, -40, 0), jmp("rt_rtm_wrap_ok"), label("rt_rtm_nostash"), call("rt_actor_ensure_self"), mov_mr(5, -48, 0), mov_rm(2, 5, -64), cmp_ri(2, 0), jcc("le", "rt_rtm_loop"), mov_ri(0, 4611686018427), cmp_rr(2, 0), cmovcc("g", 2, 0), mov_mr(5, -64, 2), xa_rt_act_emit_recv_clock_onto(-96, "rt_rtm_to"), mov_rm(2, 5, -64), mov_ri(1, 1000000), imul_rr(2, 1), add_rr(0, 2), mov_mr(5, -72, 0), label("rt_rtm_loop"), mov_rm(8, 5, -48), mov_rm(0, 8, 24), cmp_ri(0, 0), jcc("ne", "rt_rtm_hit"), mov_rm(9, 8, 32), mov_mr(5, -80, 9), mov_rr(7, 8), call("rt_actor_drain_lifo"), cmp_ri(0, 0), jcc("ne", "rt_rtm_hit"), mov_rm(1, 5, -64), cmp_ri(1, 0), jcc("le", "rt_rtm_to"), xa_rt_act_emit_recv_clock_onto(-96, "rt_rtm_to"), mov_rm(8, 5, -72), sub_rr(8, 0), cmp_ri(8, 0), jcc("le", "rt_rtm_to"), mov_rr(0, 8), mov_ri(2, 0), mov_ri(1, 1000000000), div_r(1), mov_mr(5, -96, 0), mov_mr(5, -88, 2), mov_rm(8, 5, -48), lea_rm(7, 8, 32), mov_ri(6, 128), mov_rm(2, 5, -80), lea_rm(10, 5, -96), mov_ri(8, 0), mov_ri(9, 0), mov_ri(0, 202), syscall(), jmp("rt_rtm_loop"), label("rt_rtm_to"), mov_ri(0, 7), 'xa-rt-epi-onto', label("rt_rtm_hit"), mov_rm(8, 5, -48), mov_rm(1, 0, 0), mov_mr(8, 24, 1), mov_mr(5, -56, 0), mov_rr(7, 0), call("rt_msg_decode"), mov_mr(5, -104, 2), mov_mr(5, -40, 0), mov_rm(7, 5, -56), call("rt_msg_free"), mov_rm(2, 5, -104), cmp_ri(2, 0), jcc("e", "rt_rtm_rejected"), label("rt_rtm_wrap_ok"), lea_rip(7, "rt_sym_ok_cstr"), mov_ri(6, 2), call("rt_intern_buf"), mov_rr(7, 0), mov_rm(6, 5, -40), call("rt_b_cons"), 'xa-rt-epi-onto', label("rt_rtm_rejected"), mov_rm(1, 5, -64), cmp_ri(1, 0), jcc("le", "rt_rtm_to"), xa_rt_act_emit_recv_clock_onto(-96, "rt_rtm_to"), mov_rm(8, 5, -72), cmp_rr(0, 8), jcc("l", "rt_rtm_loop"), jmp("rt_rtm_to"), fun xa_rt_act_emit_recv_match_onto/1).

%% Emit selective-receive stash builtins rt_b_recv_stash_take and rt_b_recv_stash_put (marking arena escape if needed).
xa_rt_act_emit_recv_match_onto(Acc) ->
    xa_asm(Acc, label("rt_b_recv_stash_take"), mov_ri(1, 32), call("rt_sb_chk_cap"), mov_rgs(0, 65480), mov_ri(1, 7), mov_gsr(65480, 1), ret(), label("rt_b_recv_stash_put"), mov_ri(1, 32), call("rt_sb_chk_cap"), cmp_ri(7, 7), jcc("e", "rt_rsp_store"), mov_rr(8, 7), mov_ri(9, 0), label("rt_rsp_walk"), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_err_type"), add_ri(9, 1), cmp_ri(9, 33554432), jcc("a", "rt_err_type"), mov_rm(8, 8, 15), cmp_ri(8, 7), jcc("ne", "rt_rsp_walk"), mov_rgs(10, 65496), cmp_ri(10, 0), jcc("e", "rt_rsp_store"), lea_rm(2, 7, -1), mov_rgs(11, 63424), cmp_rr(2, 11), jcc("b", "rt_rsp_store"), cmp_rr(2, 12), jcc("ae", "rt_rsp_store"), sub_ri(10, 1), shl_ri(10, 5), mov_rgs(11, 0), lea_rm(11, 11, 63424), add_rr(11, 10), mov_rm(10, 11, 16), or_ri(10, 1), mov_mr(11, 16, 10), label("rt_rsp_store"), mov_gsr(65480, 7), mov_ri(0, 7), ret(), fun xa_rt_act_emit_recv_deadline_onto/1).

%% Emit rt_b_recv_deadline: convert timeout ms (nil->-1 infinite, <=0->0 poll, >0->clamped monotonic ns deadline).
xa_rt_act_emit_recv_deadline_onto(Acc) ->
    xa_asm(Acc, label("rt_b_recv_deadline"), mov_ri(1, 32), call("rt_sb_chk_cap"), cmp_ri(7, 7), jcc("ne", "rt_rdl_num"), mov_ri(0, -8), ret(), label("rt_rdl_num"), test_ri(7, 7), jcc("ne", "rt_act_err_not_num"), sar_ri(7, 3), cmp_ri(7, 0), jcc("g", "rt_rdl_pos"), mov_ri(0, 0), ret(), label("rt_rdl_pos"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_ri(8, 1000000000), cmp_rr(7, 8), cmovcc("g", 7, 8), mov_ri(9, 1000000), imul_rr(7, 9), mov_mr(5, -16, 7), xa_rt_act_emit_recv_clock_onto(-32, "rt_rdl_fail"), mov_rm(2, 5, -16), add_rr(0, 2), mov_ri(1, 1152921504606846975), cmp_rr(0, 1), cmovcc("a", 0, 1), shl_ri(0, 3), mov_rr(4, 5), pop(5), ret(), label("rt_rdl_fail"), mov_ri(0, 0), mov_rr(4, 5), pop(5), ret(), fun xa_rt_act_emit_recv_mbox_raw_onto/1).

%% Emit rt_b_recv_mbox_raw: read directly from the MPSC mailbox bypassing stash with poll, infinite, or ns-deadline futex wait.
xa_rt_act_emit_recv_mbox_raw_onto(Acc) ->
    xa_asm(Acc, label("rt_b_recv_mbox_raw"), mov_ri(1, 32), call("rt_sb_chk_cap"), test_ri(7, 7), jcc("ne", "rt_act_err_not_num"), sar_ri(7, 3), xa_rt_pro_with(4, 72), mov_mr(5, -64, 7), call("rt_actor_ensure_self"), mov_mr(5, -48, 0), label("rt_rmr_loop"), mov_rm(8, 5, -48), mov_rm(0, 8, 24), cmp_ri(0, 0), jcc("ne", "rt_rmr_hit"), mov_rm(9, 8, 32), mov_mr(5, -80, 9), mov_rr(7, 8), call("rt_actor_drain_lifo"), cmp_ri(0, 0), jcc("ne", "rt_rmr_hit"), mov_rm(1, 5, -64), cmp_ri(1, 0), jcc("e", "rt_rmr_to"), jcc("l", "rt_rmr_wait_inf"), xa_rt_act_emit_recv_clock_onto(-96, "rt_rmr_to"), mov_rm(8, 5, -64), sub_rr(8, 0), cmp_ri(8, 0), jcc("le", "rt_rmr_to"), mov_rr(0, 8), mov_ri(2, 0), mov_ri(1, 1000000000), div_r(1), mov_mr(5, -96, 0), mov_mr(5, -88, 2), lea_rm(10, 5, -96), jmp("rt_rmr_futex"), label("rt_rmr_wait_inf"), mov_ri(10, 0), label("rt_rmr_futex"), mov_rm(8, 5, -48), lea_rm(7, 8, 32), mov_ri(6, 128), mov_rm(2, 5, -80), mov_ri(8, 0), mov_ri(9, 0), mov_ri(0, 202), syscall(), jmp("rt_rmr_loop"), label("rt_rmr_to"), mov_ri(0, 7), 'xa-rt-epi-onto', label("rt_rmr_hit"), mov_rm(8, 5, -48), mov_rm(1, 0, 0), mov_mr(8, 24, 1), mov_mr(5, -56, 0), mov_rr(7, 0), call("rt_msg_decode"), mov_mr(5, -104, 2), mov_mr(5, -40, 0), mov_rm(7, 5, -56), call("rt_msg_free"), mov_rm(2, 5, -104), cmp_ri(2, 0), jcc("e", "rt_rmr_rejected"), jmp("rt_rtm_wrap_ok"), label("rt_rmr_rejected"), mov_rm(1, 5, -64), cmp_ri(1, 0), jcc("le", "rt_rmr_loop"), xa_rt_act_emit_recv_clock_onto(-96, "rt_rmr_to"), mov_rm(8, 5, -64), cmp_rr(0, 8), jcc("l", "rt_rmr_loop"), jmp("rt_rmr_to")).

%% Emit rt_b_monitor: register watcher on a live local actor, or immediately enqueue (down pid noproc) if absent/remote/dead.
xa_rt_act_emit_recv_monitor_part_onto(Acc) ->
    xa_asm(xa_asm(Acc, label("rt_b_monitor"), mov_ri(1, 32)), call("rt_sb_chk_cap"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_act_err_not_pid"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 72), jcc("ne", "rt_act_err_not_pid"), xa_rt_pro_with(5, 32), mov_mr(5, -40, 7), call("rt_enter_multicore"), call("rt_actor_ensure_self"), mov_mr(5, -56, 0), mov_rm(8, 5, -40), mov_rm(9, 8, 3), mov_mr(5, -72, 9), mov_rr(10, 9), shr_ri(10, 32), mov_rrip(11, "rt_node_id"), cmp_rr(10, 11), jcc("ne", "rt_mon_noproc"), mov_rr32(7, 9), call("rt_actor_lookup"), cmp_ri(0, 0), jcc("e", "rt_mon_noproc"), mov_mr(5, -64, 0), fun xa_rt_act_emit_mon_prealloc_lock_onto/1, call("rt_act_spin_lock"), mov_rm(8, 5, -64), mov_rm(1, 8, 40), cmp_ri(1, 0), jcc("e", "rt_mon_unlk_np"), mov_rm(0, 5, -80), mov_rm(9, 5, -56), mov_rm(1, 9, 0), mov_mr(0, 0, 1), mov_rm(8, 5, -64), mov_rm(2, 8, 56), mov_mr(0, 8, 2), mov_mr(8, 56, 0), lea_rm(7, 8, 48), call("rt_act_spin_unlock"), mov_rrip(0, "rt_val_t"), 'xa-rt-epi-onto', label("rt_mon_unlk_np"), lea_rm(7, 8, 48), fun xa_rt_act_emit_mon_unlk_free_onto/1, label("rt_mon_noproc"), lea_rip(7, "rt_sym_noproc_cstr"), mov_ri(6, 6), call("rt_intern_buf"), mov_rr(7, 0), mov_ri(6, 7), call("rt_b_cons"), mov_rr(6, 0), mov_rm(7, 5, -40), call("rt_b_cons"), mov_mr(5, -48, 0), lea_rip(7, "rt_sym_down_cstr"), mov_ri(6, 4), call("rt_intern_buf"), mov_rr(7, 0), mov_rm(6, 5, -48), call("rt_b_cons"), mov_mr(5, -48, 0), mov_rr(7, 0), mov_ri(6, 0), call("rt_msg_encode"), mov_rm(7, 5, -56), mov_rr(6, 0), call("rt_actor_push_msg"), mov_rrip(0, "rt_val_t"), 'xa-rt-epi-onto').

%% rdi=fd, rsi=bytes, rdx=count, r10=absolute monotonic deadline.
%% sendto uses MSG_DONTWAIT | MSG_NOSIGNAL. ppoll gets the remaining portion
%% of the one-second frame budget and sleeps without changing fd settings.
xa_rt_act_emit_tcp_write_onto(Acc) ->
    xa_asm(Acc, label("rt_tcp_now_ns"), sub_ri(4, 16), mov_ri(7, 1), mov_rr(6, 4), mov_ri(0, 228), syscall(), cmp_ri(0, 0), jcc("l", "rt_tcp_clock_return"), mov_rm(0, 4, 0), mov_ri(1, 1000000000), imul_rr(0, 1), mov_rm(2, 4, 8), add_rr(0, 2), label("rt_tcp_clock_return"), add_ri(4, 16), ret(), label("rt_tcp_write_until"), push(5), mov_rr(5, 4), sub_ri(4, 64), mov_mr(5, -8, 7), mov_mr(5, -16, 6), mov_mr(5, -24, 2), mov_mr(5, -32, 10), mov_ri(1, 0), mov_mr(5, -48, 1), label("rt_tcp_write_retry"), mov_rm(0, 5, -24), cmp_ri(0, 0), jcc("e", "rt_tcp_write_ok"), call("rt_tcp_now_ns"), cmp_ri(0, 0), jcc("l", "rt_tcp_write_fail"), mov_rm(1, 5, -32), sub_rr(1, 0), cmp_ri(1, 0), jcc("le", "rt_tcp_write_fail"), mov_mr(5, -40, 1), mov_rm(7, 5, -8), mov_rm(6, 5, -16), mov_rm(2, 5, -24), mov_ri(10, 16448), mov_ri(8, 0), mov_ri(9, 0), mov_ri(0, 44), syscall(), cmp_ri(0, -4), jcc("e", "rt_tcp_write_retry"), cmp_ri(0, -11), jcc("e", "rt_tcp_write_poll"), cmp_ri(0, 0), jcc("le", "rt_tcp_write_fail"), mov_rm(1, 5, -16), add_rr(1, 0), mov_mr(5, -16, 1), mov_rm(1, 5, -24), sub_rr(1, 0), mov_mr(5, -24, 1), jmp("rt_tcp_write_retry"), label("rt_tcp_write_poll"), call("rt_tcp_now_ns"), cmp_ri(0, 0), jcc("l", "rt_tcp_write_fail"), mov_rm(1, 5, -32), sub_rr(1, 0), cmp_ri(1, 0), jcc("le", "rt_tcp_write_fail"), cmp_ri(1, 999999999), jcc("le", "rt_tcp_wp_nsok"), mov_ri(1, 999999999), label("rt_tcp_wp_nsok"), mov_mr(5, -40, 1), lea_rm(7, 5, -56), mov_rm(0, 5, -8), mov_ri(2, 0), mov_xr32(7, 2, 0), mov_ri(0, 4), mov_ri(2, 1), mov_xr32(7, 2, 0), mov_ri(6, 1), lea_rm(2, 5, -48), mov_ri(10, 0), mov_ri(8, 0), mov_ri(0, 271), syscall(), cmp_ri(0, -4), jcc("e", "rt_tcp_write_retry"), cmp_ri(0, 0), jcc("g", "rt_tcp_write_retry"), label("rt_tcp_write_fail"), mov_ri(0, -1), jmp("rt_tcp_write_return"), label("rt_tcp_write_ok"), mov_ri(0, 0), label("rt_tcp_write_return"), mov_rr(4, 5), pop(5), ret()).

%% rdi=stream lock, rsi=absolute frame deadline. Sleep at most one
%% millisecond between acquisition attempts and recheck time after acquiring.
xa_rt_act_emit_tcp_lock_onto(Acc) ->
    xa_asm(Acc, label("rt_tcp_lock_until"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 7), mov_mr(5, -16, 6), mov_ri(0, 0), mov_mr(5, -32, 0), label("rt_tcp_lock_retry"), call("rt_tcp_now_ns"), cmp_ri(0, 0), jcc("l", "rt_tcp_lock_fail"), mov_rm(1, 5, -16), sub_rr(1, 0), cmp_ri(1, 0), jcc("le", "rt_tcp_lock_fail"), mov_rm(7, 5, -8), mov_ri(9, 1), lock_xchg_mr(7, 0, 9), test_rr(9, 9), jcc("e", "rt_tcp_lock_acquired"), cmp_ri(1, 1000000), jcc("be", "rt_tcp_lock_sleep"), mov_ri(1, 1000000), label("rt_tcp_lock_sleep"), mov_mr(5, -24, 1), lea_rm(7, 5, -32), mov_ri(6, 0), mov_ri(0, 35), syscall(), cmp_ri(0, -4), jcc("e", "rt_tcp_lock_retry"), test_rr(0, 0), jcc("e", "rt_tcp_lock_retry"), jmp("rt_tcp_lock_fail"), label("rt_tcp_lock_acquired"), call("rt_tcp_now_ns"), cmp_ri(0, 0), jcc("l", "rt_tcp_lock_expired"), mov_rm(1, 5, -16), cmp_rr(0, 1), jcc("ae", "rt_tcp_lock_expired"), mov_ri(0, 0), jmp("rt_tcp_lock_return"), label("rt_tcp_lock_expired"), mov_rm(7, 5, -8), call("rt_act_spin_unlock"), label("rt_tcp_lock_fail"), mov_ri(0, -1), label("rt_tcp_lock_return"), mov_rr(4, 5), pop(5), ret()).

%% Emit rt_peer_lookup (256-bucket node registry), rt_read_exact (EINTR-safe loop), and rt_parse_ipv4 (localhost or dotted-quad).
xa_rt_act_emit_tcp_helpers_onto(Acc) ->
    xa_asm(xa_rt_act_emit_tcp_write_onto(xa_rt_act_emit_tcp_lock_onto(Acc)), label("rt_peer_lookup"), mov_rr(10, 7), lea_rip(7, "rt_peer_lock"), call("rt_act_spin_lock"), mov_rr(1, 10), and_ri(1, 255), lea_rip(8, "xa_bss_base"), add_ri(8, 44032), mov_rx64(0, 8, 1), label("rt_plk_loop"), cmp_ri(0, 0), jcc("e", "rt_plk_done"), mov_rm(2, 0, 0), cmp_rr(2, 10), jcc("e", "rt_plk_done"), mov_rm(0, 0, 24), jmp("rt_plk_loop"), label("rt_plk_done"), lea_rip(7, "rt_peer_lock"), call("rt_act_spin_unlock"), ret(), label("rt_read_exact"), label("rt_rex_loop"), cmp_ri(2, 0), jcc("le", "rt_rex_ok"), mov_ri(0, 0), syscall(), cmp_ri(0, -4), jcc("e", "rt_rex_loop"), cmp_ri(0, 0), jcc("le", "rt_rex_err"), add_rr(6, 0), sub_rr(2, 0), jmp("rt_rex_loop"), label("rt_rex_ok"), mov_ri(0, 1), ret(), label("rt_rex_err"), mov_ri(0, 0), ret(), label("rt_parse_ipv4"), cmp_ri(6, 9), jcc("ne", "rt_pip_quad"), movzx_rm8(0, 7, 0), cmp_ri(0, 108), jcc("ne", "rt_pip_quad"), movzx_rm8(0, 7, 1), cmp_ri(0, 111), jcc("ne", "rt_pip_quad"), movzx_rm8(0, 7, 2), cmp_ri(0, 99), jcc("ne", "rt_pip_quad"), movzx_rm8(0, 7, 3), cmp_ri(0, 97), jcc("ne", "rt_pip_quad"), movzx_rm8(0, 7, 4), cmp_ri(0, 108), jcc("ne", "rt_pip_quad"), movzx_rm8(0, 7, 5), cmp_ri(0, 104), jcc("ne", "rt_pip_quad"), movzx_rm8(0, 7, 6), cmp_ri(0, 111), jcc("ne", "rt_pip_quad"), movzx_rm8(0, 7, 7), cmp_ri(0, 115), jcc("ne", "rt_pip_quad"), movzx_rm8(0, 7, 8), cmp_ri(0, 116), jcc("ne", "rt_pip_quad"), mov_ri(0, 16777343), ret(), label("rt_pip_quad"), mov_ri(8, 0), mov_ri(1, 0), mov_ri(9, 0), mov_ri(10, 0), label("rt_pip_oloop"), cmp_rr(9, 6), jcc("ae", "rt_pip_bad"), movzx_rx8(2, 7, 9), sub_ri(2, 48), cmp_ri(2, 0), jcc("l", "rt_pip_bad"), cmp_ri(2, 9), jcc("g", "rt_pip_bad"), mov_rr(0, 2), add_ri(9, 1), label("rt_pip_dloop"), cmp_rr(9, 6), jcc("ae", "rt_pip_odone"), movzx_rx8(2, 7, 9), sub_ri(2, 48), cmp_ri(2, 0), jcc("l", "rt_pip_odone"), cmp_ri(2, 9), jcc("g", "rt_pip_odone"), mov_ri(11, 10), imul_rr(0, 11), add_rr(0, 2), cmp_ri(0, 255), jcc("g", "rt_pip_bad"), add_ri(9, 1), jmp("rt_pip_dloop"), label("rt_pip_odone"), shl_rcl(0), or_rr(8, 0), add_ri(1, 8), add_ri(10, 1), cmp_ri(10, 4), jcc("ae", "rt_pip_fin"), cmp_rr(9, 6), jcc("ae", "rt_pip_bad"), movzx_rx8(2, 7, 9), cmp_ri(2, 46), jcc("ne", "rt_pip_bad"), add_ri(9, 1), jmp("rt_pip_oloop"), label("rt_pip_fin"), cmp_rr(9, 6), jcc("ne", "rt_pip_bad"), mov_rr(0, 8), ret(), label("rt_pip_bad"), mov_ri(0, -1), ret()).

%% Configure a 30-second SO_RCVTIMEO socket timeout on newly accepted TCP peer sockets.
xa_rt_act_emit_tal_rcvtimeo_onto(Acc) ->
    xa_asm(Acc, mov_ri(1, 30), mov_mr(4, 0, 1), mov_ri(1, 0), mov_mr(4, 8, 1), mov_rr(7, 3), mov_ri(6, 1), mov_ri(2, 20), mov_rr(10, 4), mov_ri(8, 16), mov_ri(0, 54), syscall()).

%% Pre-validate every incoming TCP message payload via rt_tcp_validate_val (max 1024 symbols, exact length) before mailbox delivery.
xa_rt_act_emit_tcl_val_call_onto(Acc) ->
    xa_asm(Acc, label("rt_tcl_deliver"), mov_rm(8, 4, 16), lea_rm(7, 8, 24), mov_rm(6, 8, 16), mov_ri(1, 4294967295), and_rr(6, 1), add_rr(6, 7), mov_rr(12, 6), sub_ri(4, 32), mov_ri(1, 1024), mov_mr(4, 0, 1), mov_ri(1, 262144), mov_mr(4, 8, 1), mov_ri(1, 65536), mov_mr(4, 16, 1), mov_rr(13, 4), mov_ri(2, 0), call("rt_tcp_validate_val"), add_ri(4, 32), cmp_ri(0, 0), jcc("e", "rt_tcl_bad_pkt"), cmp_rr(0, 12), jcc("ne", "rt_tcl_bad_pkt")).

%% Free a malformed TCP message buffer and tear down the offending peer connection.
xa_rt_act_emit_tcl_badpkt_onto(Acc) ->
    xa_asm(Acc, label("rt_tcl_bad_pkt"), mov_rm(7, 4, 16), call("rt_msg_free"), fun xa_rt_act_emit_tcl_exit_dec_onto/1).

%% Emit rt_tcp_validate_val: structural wire validator verifying bounds, tags, and symbol/depth budgets without allocating.
xa_rt_act_emit_tv_prim_onto(Acc) ->
    xa_asm(Acc, label("rt_tcp_validate_val"), cmp_rr(7, 6), jcc("ae", "rt_tv_err"), mov_rm(0, 13, 8), sub_ri(0, 1), cmp_ri(0, 0), jcc("l", "rt_tv_err"), mov_mr(13, 8, 0), movzx_rm8(0, 7, 0), add_ri(7, 1), cmp_ri(0, 0), jcc("e", "rt_tv_ret_r7"), cmp_ri(0, 1), jcc("e", "rt_tv_int"), cmp_ri(0, 8), jcc("e", "rt_tv_skip8"), cmp_ri(0, 11), jcc("e", "rt_tv_skip8"), cmp_ri(0, 3), jcc("e", "rt_tv_str"), cmp_ri(0, 4), jcc("e", "rt_tv_sym"), cmp_ri(0, 2), jcc("e", "rt_tv_big"), cmp_ri(0, 5), jcc("e", "rt_tv_pair"), cmp_ri(0, 6), jcc("e", "rt_tv_vec"), cmp_ri(0, 7), jcc("e", "rt_tv_map"), cmp_ri(0, 12), jcc("e", "rt_tv_i64v"), cmp_ri(0, 13), jcc("e", "rt_tv_raws"), cmp_ri(0, 14), jcc("e", "rt_tv_raws"), cmp_ri(0, 15), jcc("e", "rt_tv_slice"), cmp_ri(0, 16), jcc("e", "rt_tv_pvec32"), cmp_ri(0, 17), jcc("e", "rt_tv_pvec32"), cmp_ri(0, 18), jcc("e", "rt_tv_u8v"), cmp_ri(0, 21), jcc("e", "rt_tv_f64v"), label("rt_tv_err"), mov_ri(0, 0), ret(), label("rt_tv_ret_r7"), mov_rr(0, 7), ret(), label("rt_tv_skip8"), lea_rm(10, 7, 8), cmp_rr(10, 6), jcc("a", "rt_tv_err"), mov_rr(0, 10), ret(), fun xa_rt_act_emit_tv_bytes_onto/1).

%% Generate a wire-validator branch for packed typed vectors checking count bounds and remaining byte length.
xa_rt_act_emit_tv_pvec_onto(Lbl, Maxn, Shift, Acc) ->
    Buf = xa_asm(Acc, label(Lbl)),
    Buf_1 = xa_asm(Buf, lea_rm(10, 7, 4)),
    Buf_2 = xa_asm(Buf_1, cmp_rr(10, 6)),
    Buf_3 = xa_asm(Buf_2, jcc("a", "rt_tv_err")),
    Buf_4 = xa_asm(Buf_3, mov_ri(1, 0)),
    Buf_5 = xa_asm(Buf_4, mov_rx32(8, 7, 1)),
    Buf_6 = xa_asm(Buf_5, cmp_ri(8, Maxn)),
    Buf_7 = xa_asm(Buf_6, jcc("a", "rt_tv_err")),
    Buf_8 = case (Shift > 0) of
        true -> xa_asm(Buf_7, shl_ri(8, Shift));
        false -> Buf_7
    end,
    xa_asm(Buf_8, jmp("rt_tv_adv_r8")).

%% Emit wire-validator branches for 61-bit fixnums, strings, budgeted symbols (<=4 KiB), slices, and packed vectors.
xa_rt_act_emit_tv_bytes_onto(Acc) ->
    xa_asm(Acc, label("rt_tv_int"), lea_rm(10, 7, 8), cmp_rr(10, 6), jcc("a", "rt_tv_err"), mov_rm(1, 7, 0), mov_rr(8, 1), shl_ri(8, 3), sar_ri(8, 3), cmp_rr(8, 1), jcc("ne", "rt_tv_err"), mov_rr(0, 10), ret(), label("rt_tv_str"), lea_rm(10, 7, 4), cmp_rr(10, 6), jcc("a", "rt_tv_err"), mov_ri(1, 0), mov_rx32(8, 7, 1), label("rt_tv_adv_r8"), mov_rr(1, 6), sub_rr(1, 10), cmp_rr(8, 1), jcc("a", "rt_tv_err"), mov_rr(0, 10), add_rr(0, 8), ret(), label("rt_tv_sym"), mov_rm(0, 13, 0), cmp_ri(0, 0), jcc("le", "rt_tv_err"), sub_ri(0, 1), mov_mr(13, 0, 0), lea_rm(10, 7, 4), cmp_rr(10, 6), jcc("a", "rt_tv_err"), mov_ri(1, 0), mov_rx32(8, 7, 1), cmp_ri(8, 4096), jcc("a", "rt_tv_err"), jmp("rt_tv_adv_r8"), xa_rt_act_emit_tv_pvec_onto("rt_tv_slice", 67108864, 0), xa_rt_act_emit_tv_pvec_onto("rt_tv_i64v", 33554432, 3), xa_rt_act_emit_tv_pvec_onto("rt_tv_f64v", 33554430, 3), xa_rt_act_emit_tv_pvec_onto("rt_tv_pvec32", 134217724, 2), xa_rt_act_emit_tv_pvec_onto("rt_tv_u8v", 268435456, 0), fun xa_rt_act_emit_tv_agg_onto/1).

%% Emit the wire-validator branch for canonical BigInts (sign +/-1, 1..65536 limbs, non-zero top limb).
xa_rt_act_emit_tv_agg_onto(Acc) ->
    xa_asm(Acc, label("rt_tv_big"), lea_rm(10, 7, 12), cmp_rr(10, 6), jcc("a", "rt_tv_err"), mov_rm(0, 7, 0), cmp_ri(0, 1), jcc("e", "rt_tv_big_sok"), cmp_ri(0, -1), jcc("ne", "rt_tv_err"), label("rt_tv_big_sok"), mov_ri(1, 2), mov_rx32(8, 7, 1), cmp_ri(8, 0), jcc("e", "rt_tv_err"), cmp_ri(8, 65536), jcc("a", "rt_tv_err"), mov_rr(9, 8), shl_ri(9, 2), mov_rr(1, 6), sub_rr(1, 10), cmp_rr(9, 1), jcc("a", "rt_tv_err"), sub_ri(8, 1), mov_rx32(0, 10, 8), cmp_ri(0, 0), jcc("e", "rt_tv_err"), mov_rr(0, 10), add_rr(0, 9), ret(), fun xa_rt_act_emit_tv_rec_onto/1).

%% Emit the depth-bounded (<=256) iterative wire-validator branch for pair/list chains.
xa_rt_act_emit_tv_rec_onto(Acc) ->
    xa_asm(Acc, label("rt_tv_pair"), cmp_ri(2, 256), jcc("ae", "rt_tv_err"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 6), add_ri(2, 1), mov_mr(5, -16, 2), label("rt_tv_ploop"), call("rt_tcp_validate_val"), cmp_ri(0, 0), jcc("e", "rt_tv_pop_err"), mov_rr(7, 0), mov_rm(6, 5, -8), cmp_rr(7, 6), jcc("ae", "rt_tv_pop_err"), movzx_rm8(0, 7, 0), cmp_ri(0, 5), jcc("ne", "rt_tv_ptail"), mov_rm(0, 13, 8), sub_ri(0, 1), cmp_ri(0, 0), jcc("l", "rt_tv_pop_err"), mov_mr(13, 8, 0), add_ri(7, 1), mov_rm(2, 5, -16), jmp("rt_tv_ploop"), label("rt_tv_ptail"), mov_rm(2, 5, -16), call("rt_tcp_validate_val"), mov_rr(4, 5), pop(5), ret(), label("rt_tv_pop_err"), mov_ri(0, 0), mov_rr(4, 5), pop(5), ret(), fun xa_rt_act_emit_tv_seq_onto/1).

%% Emit depth-bounded wire-validator branches for vectors and HAMT map key-value sequences.
xa_rt_act_emit_tv_seq_onto(Acc) ->
    xa_asm(Acc, label("rt_tv_vec"), lea_rm(10, 7, 4), cmp_rr(10, 6), jcc("a", "rt_tv_err"), mov_ri(1, 0), mov_rx32(8, 7, 1), mov_rr(1, 6), sub_rr(1, 10), cmp_rr(8, 1), jcc("a", "rt_tv_err"), mov_rm(1, 13, 8), cmp_rr(8, 1), jcc("a", "rt_tv_err"), jmp("rt_tv_seq"), label("rt_tv_map"), lea_rm(10, 7, 4), cmp_rr(10, 6), jcc("a", "rt_tv_err"), mov_ri(1, 0), mov_rx32(8, 7, 1), mov_rr(1, 6), sub_rr(1, 10), shr_ri(1, 1), cmp_rr(8, 1), jcc("a", "rt_tv_err"), mov_rm(1, 13, 16), sub_rr(1, 8), cmp_ri(1, 0), jcc("l", "rt_tv_err"), mov_mr(13, 16, 1), shl_ri(8, 1), mov_rm(1, 13, 8), cmp_rr(8, 1), jcc("a", "rt_tv_err"), label("rt_tv_seq"), cmp_ri(2, 256), jcc("ae", "rt_tv_err"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 6), add_ri(2, 1), mov_mr(5, -16, 2), mov_mr(5, -24, 8), mov_rr(7, 10), label("rt_tv_sloop"), mov_rm(8, 5, -24), cmp_ri(8, 0), jcc("e", "rt_tv_sdone"), sub_ri(8, 1), mov_mr(5, -24, 8), mov_rm(6, 5, -8), mov_rm(2, 5, -16), call("rt_tcp_validate_val"), cmp_ri(0, 0), jcc("e", "rt_tv_pop_err"), mov_rr(7, 0), jmp("rt_tv_sloop"), label("rt_tv_sdone"), mov_rr(0, 7), mov_rr(4, 5), pop(5), ret(), fun xa_rt_act_emit_tv_raws_onto/1).

%% Emit the depth- and count-bounded wire-validator branch for unboxed f64/i64 struct records.
xa_rt_act_emit_tv_raws_onto(Acc) ->
    xa_asm(Acc, label("rt_tv_raws"), lea_rm(10, 7, 4), cmp_rr(10, 6), jcc("a", "rt_tv_err"), mov_ri(1, 0), mov_rx32(8, 7, 1), cmp_ri(8, 33554432), jcc("a", "rt_tv_err"), shl_ri(8, 3), mov_rr(1, 6), sub_rr(1, 10), cmp_rr(8, 1), jcc("a", "rt_tv_err"), cmp_ri(2, 256), jcc("ae", "rt_tv_err"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 6), mov_mr(5, -16, 8), mov_rr(7, 10), add_ri(2, 1), call("rt_tcp_validate_val"), cmp_ri(0, 0), jcc("e", "rt_tv_pop_err"), mov_rm(6, 5, -8), cmp_rr(0, 6), jcc("a", "rt_tv_pop_err"), mov_rr(1, 6), sub_rr(1, 0), mov_rm(8, 5, -16), cmp_rr(8, 1), jcc("a", "rt_tv_pop_err"), add_rr(0, 8), mov_rr(4, 5), pop(5), ret()).

%% ---- Authenticated, loopback-by-default TCP actor transport (security hardening) ----
%% rt_nsec_env_get: rdi = NUL-terminated "NAME=" key, rsi = key length
%%   -> rax = pointer to the value inside the process envp (0 if absent), rdx = value length.
%% Clobbers rcx, r8-r11. First match wins (getenv semantics). Used for ALIEN_NODE_COOKIE / ALIEN_NODE_BIND.
xa_rt_act_emit_net_env_onto(Acc) ->
    xa_sys_emit_group("nsec-env", Acc).

%% rt_nsec_cookie: -> rax = pointer to the ALIEN_NODE_COOKIE value, rdx = its length; rax = 0 if the
%%   variable is missing or its length is outside 16..256 bytes. Clobbers rcx, rdi, rsi, r8-r11.
%% rt_nsec_cookie_req: same, but raises a Lisp error (rt_fatal) when no valid cookie is configured.
%% rt_nsec_bind_addr: -> rax = IPv4 bind address (network order, as a little-endian dword) for node-listen:
%%   127.0.0.1 unless the ALIEN_NODE_BIND opt-in env var holds a valid dotted-quad (raises an error otherwise).
xa_rt_act_emit_net_cookie_onto(Acc) ->
    xa_sys_emit_group("nsec-cookie", Acc).

%% Inline call used at the top of node-listen / node-connect: raise a Lisp error unless ALIEN_NODE_COOKIE is valid.
xa_rt_act_emit_net_cookie_req_onto(Acc) ->
    xa_asm(Acc, call("rt_nsec_cookie_req")).

%% node-listen: resolve the bind address up front (127.0.0.1 unless the ALIEN_NODE_BIND opt-in is set; an invalid
%% value raises before any socket exists, so no fd can leak) and keep it in [rbp-104].
xa_rt_act_emit_nl_bind_chk_onto(Acc) ->
    Buf = xa_asm(Acc, call("rt_nsec_bind_addr")),
    xa_asm(Buf, mov_mr(5, -104, 0)).

%% node-listen: patch the resolved sin_addr into the sockaddr_in at [rbp-96] (bytes 4..7).
xa_rt_act_emit_nl_bind_onto(Acc) ->
    xa_asm(Acc, mov_rm(0, 5, -104), shl_ri(0, 32), mov_rm(2, 5, -96), or_rr(2, 0), mov_mr(5, -96, 2)).

%% Connection thread entry: run the mutual challenge-response handshake (rt_nsec_server_hs) BEFORE any frame is parsed
%% or any message memory is allocated; drop the connection (rt_tcl_nodec) unless it returns 1.  When the authenticated-connection
%% budget (rt_tcp_conn_cnt >= 128) is already exhausted the connection is rejected BEFORE the greeting is sent (the connector sees
%% a clean EOF -> "listener at capacity").  rt_nsec_server_hs itself releases the slot and reserves the budget atomically before
%% replying, so on success (rax=1) both are already done and rt_tcl_exit later returns the budget.
xa_rt_act_emit_tcl_handshake_onto(Acc) ->
    xa_asm(Acc, lea_rip(8, "rt_tcp_conn_cnt"), mov_rm(0, 8, 0), cmp_ri(0, 128), jcc("ae", "rt_tcl_hsrej"), mov_rr(7, 14), call("rt_nsec_server_hs"), mov_rr(3, 0), cmp_ri(0, 1), jcc("e", "rt_tcl_hsok"), label("rt_tcl_hsrej"), mov_rr(7, 14), call("rt_hs_rel"), jmp("rt_tcl_nodec"), label("rt_tcl_hsok"), call("rt_cpend_claim"), mov_mr(4, 32, 0), mov_ri(0, 0), mov_mr(4, 40, 0), mov_ri(0, 1), mov_mr(4, 48, 0)).

%% Pre-auth handshake slots (rt_hs_slots, 32 qwords).  Slot value v = fd+1 (so fd 0 is representable and 0 is the only free marker):
%%   0        free
%%   v        handshaking (owned by the connection thread of fd)
%%   v|2^40   eviction in progress: an evictor CAS'd v -> v|E and is about to call shutdown(fd)
%%   v|2^41   evicted: shutdown(fd) is done; the victim may now clear the slot and close fd
%% Every transition is a CAS (or an xchg that only the unique owner of that state may perform).
%% The accept thread registers every new connection (rt_hs_reg(rdi=fd) -> rax=1/0, CAS 0 -> v); when all 32 slots are busy it
%% evicts a handshaking peer round-robin (CAS v -> v|E, shutdown(fd), CAS v|E -> v|D, wait for the victim to clear the slot,
%% CAS 0 -> its own v, restarting the registration if another registrar won the freed slot), so idle unauthenticated
%% sockets can never starve a legitimate connector and never consume the authenticated-connection budget (rt_tcp_conn_cnt).
%% Eviction/fd-reuse race: the victim thread never closes fd until rt_hs_rel has cleared its slot, and rt_hs_rel on seeing
%% v|E spin-yields until the evictor has published v|D (i.e. until after shutdown(fd) returned); so the evictor's shutdown
%% always hits the victim's still-open socket and can never hit a recycled fd number.
%% rt_hs_rel(rdi=fd) -> rax=1 iff the slot was released un-evicted (CAS v -> 0), 0 if it was evicted (slot is cleared) or absent.
%% The server handshake releases the slot with this CAS BEFORE it sends the server MAC, so a peer that has seen success can
%% no longer be evicted, and an evicted peer never sees success.
xa_rt_act_emit_hs_slots_onto(Acc) ->
    xa_sys_emit_group("hs-slots", Acc).

%% Emit the Alien-S hs-rel group releasing or completing eviction on a pre-auth TCP handshake slot.
xa_rt_act_emit_hs_rel_onto(Acc) ->
    xa_sys_emit_group("hs-rel", Acc).

%% node-connect: right after connect() succeeds run the mutual handshake (rt_nsec_client_hs: verify the listener before
%% anything else is sent); on failure close the socket and raise a Lisp error, so no frame ever reaches an unauthenticated peer.
xa_rt_act_emit_nco_handshake_onto(Acc) ->
    xa_asm(Acc, mov_rm(7, 5, -72), call("rt_nsec_client_hs"), cmp_ri(0, 1), jcc("e", "rt_nsec_nco_ok"), mov_rr(9, 0), mov_rm(7, 5, -72), mov_ri(0, 3), syscall(), lea_rip(7, "rt_nsec_msg_auth"), lea_rip(8, "rt_nsec_msg_cap"), cmp_ri(9, 2), cmovcc("e", 7, 8), lea_rip(8, "rt_nsec_msg_to"), cmp_ri(9, 3), cmovcc("e", 7, 8), lea_rip(8, "rt_nsec_msg_sh"), cmp_ri(9, 4), cmovcc("e", 7, 8), lea_rip(8, "rt_nsec_msg_rst"), cmp_ri(9, 5), cmovcc("e", 7, 8), jmp("rt_fatal"), label("rt_nsec_nco_ok")).

%% Emit a list of 64-bit integer literals as consecutive .data quad words.
xa_rt_act_emit_quads_onto(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_rt_act_emit_quads_onto(al_cdr(Xs), xa_asm(Acc, quad_data(al_car(Xs))))
    end.

%% Pack an even-length list of 32-bit unsigned constants into little-endian 64-bit .data quad words.
xa_rt_act_emit_u32s_onto(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            W0 = al_car(Xs),
            W1 = al_nth(1, Xs),
            Q = ((W1 * 4294967296) + W0),
            xa_rt_act_emit_u32s_onto(al_cdr(al_cdr(Xs)), xa_asm(Acc, quad_data(Q)))
    end.

%% Return the 64 FIPS 180-4 SHA-256 round constants K[0..63].
xa_rt_act_sha_k_list() ->
    [1116352408, 1899447441, 3049323471, 3921009573, 961987163, 1508970993, 2453635748, 2870763221, 3624381080, 310598401, 607225278, 1426881987, 1925078388, 2162078206, 2614888103, 3248222580, 3835390401, 4022224774, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986, 2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993, 338241895, 666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037, 2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344, 430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779, 1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298].

%% Return the 8 FIPS 180-4 SHA-256 initial hash state words H0[0..7].
xa_rt_act_sha_h0_list() ->
    [1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225].

%% Data for the mutual challenge-response handshake and SHA-256: protocol magic/version, MAC direction labels,
%% error strings, the FIPS 180-4 round constants K[0..63] and initial hash H0[0..7] (32-bit values in qword slots).
xa_rt_act_emit_net_data_onto(Acc) ->
    xa_asm(Acc, xa_rt_data_q("rt_remote_pend", 0), xa_rt_data_q("rt_xf_blk_lock", 0), xa_rt_data_q("rt_xf_blk_head", 0), xa_rt_data_q("rt_xf_blk_cnt", 0), xa_rt_data_cstr("rt_msg_pid_range", "make-pid expects node and local ids in 0..4294967295\n"), xa_rt_data_cstr("rt_nsec_magic", "ALNODE02"), xa_rt_data_cstr("rt_nsec_lbl_c", "ALNODE-C"), xa_rt_data_cstr("rt_nsec_lbl_s", "ALNODE-S"), xa_rt_data_cstr("rt_nsec_ck_key", "ALIEN_NODE_COOKIE="), xa_rt_data_cstr("rt_nsec_bind_key", "ALIEN_NODE_BIND="), xa_rt_data_cstr("rt_nsec_msg_ck", "node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n"), xa_rt_data_cstr("rt_nsec_msg_bind", "ALIEN_NODE_BIND must be a dotted-quad IPv4 address (node-listen binds 127.0.0.1 by default)\n"), xa_rt_data_cstr("rt_nsec_msg_cap", "node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n"), xa_rt_data_cstr("rt_nsec_msg_to", "node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n"), xa_rt_data_cstr("rt_nsec_msg_sh", "node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n"), xa_rt_data_cstr("rt_nsec_msg_rst", "node-connect: network error while reading the listener's handshake greeting (connection reset)\n"), xa_rt_data_cstr("rt_nsec_msg_auth", "node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, not an Alien node, or handshake timeout)\n"), xa_rt_data_bclo("rt_clo_sha256", "rt_b_sha256", 1), xa_rt_data_bclo("rt_clo_hmac_sha256", "rt_b_hmac_sha256", 2), label("rt_nsec_sha_h0"), xa_rt_act_emit_quads_onto(xa_rt_act_sha_h0_list()), label("rt_nsec_sha_k"), xa_rt_act_emit_quads_onto(xa_rt_act_sha_k_list()), align8(), label("rt_nsec_shani_shuf"), xa_rt_act_emit_u32s_onto([66051, 67438087, 134810123, 202182159]), label("rt_nsec_sha_k32"), xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list())).

%% SHA-256 (FIPS 180-4) on 32-bit words kept zero-extended in 64-bit registers; no rotate op exists so ror = shr|shl+mask.
%% ctx = state[8 qwords] | block[64] | u64 total length | u64 buffered bytes (144 bytes, caller-provided).
%% rt_nsec_sha_init(rdi=ctx) / rt_nsec_sha_update(rdi=ctx, rsi=ptr, rdx=len) / rt_nsec_sha_final(rdi=ctx, rsi=out32)
%% / rt_nsec_sha_block(rdi=ctx, rsi=block64). Leaf-style: clobber only rax rcx rdx rsi rdi r8-r11, use the stack.
%% rt_nsec_sha_block: one SHA-256 compression (message schedule + 64 rounds), W[64] and working vars on the stack.
%% (xa-rt-act-emit-sha-block-onto continued, part 2)
%% (xa-rt-act-emit-sha-block-onto continued, part 3)
%% rt_nsec_sha_update: incremental absorb with 64-byte block buffering.
%% rt_nsec_sha_final: padding (0x80, zeros, 64-bit big-endian bit length) and big-endian digest output.
%% rt_nsec_hmac(rdi=key, rsi=keylen, rdx=msg, rcx=msglen, r8=out32): HMAC-SHA256 (RFC 2104); keys longer than the 64-byte block
%% are hashed first. rt_nsec_ct_eq(rdi=a, rsi=b, rdx=len) -> rax=1 iff equal, branch-free over all bytes (constant time).
%% (xa-rt-act-emit-hmac-onto continued, part 2)
%% rt_nsec_ct_eq: constant-time equality (XOR/OR accumulator over the full length).
%% rt_nsec_mac(rdi=&label8, rsi=&N1(32), rdx=&N2(32), rcx=out32) -> rax=1/0: out = HMAC-SHA256(ALIEN_NODE_COOKIE, label || N1 || N2).
xa_rt_act_emit_mac_onto(Acc) ->
    xa_sys_emit_group("nsec-mac", Acc).

%% rt_nsec_server_hs(rdi=fd) -> rax=1/0. Listener side of the mutual handshake (cookie never sent):
%%   S->C: "ALNODE02" | Ns(32, getrandom)        C->S: Nc(32, getrandom) | HMAC(cookie, "ALNODE-C" | Ns | Nc)
%%   S verifies in constant time, then S->C: HMAC(cookie, "ALNODE-S" | Nc | Ns).  SO_RCVTIMEO 5 s on handshake, restored to 30 s on success.
xa_rt_act_emit_server_hs_onto(Acc) ->
    xa_sys_emit_group("nsec-server-hs", Acc).

%% rt_nsec_client_hs(rdi=fd) -> rax=1/0. Connector side: verifies the listener's HMAC(cookie, "ALNODE-S" | Nc | Ns)
%% in constant time BEFORE returning success, so a fake listener learns nothing usable and cannot be mistaken for a peer.
xa_rt_act_emit_client_hs_onto(Acc) ->
    xa_sys_emit_group("nsec-client-hs", Acc).

%% Builtins (sha256 str) and (hmac-sha256 key msg): 32-byte raw digest as an immutable string (no capability required).
%% Inside xa-jit-sandbox (gs:320 == 2) they charge step fuel of 1 + len/64 (one unit per SHA-256 block) so hashing cannot hide CPU time.
%% (xa-rt-act-emit-sha-builtins-onto continued, part 2)
%% Emit one 4-round Intel SHA-NI group g (0..15) with interleaved message schedule expansion.
%% Expects rsi=block64, r8=&K32[0], xmm1=STATE0[A,B,E,F], xmm2=STATE1[C,D,G,H], xmm8=SHUF_MASK.
xa_rt_act_emit_shani_group_onto(G, Acc) ->
    M0 = (3 + (G band 3)),
    M1 = (3 + ((G + 1) band 3)),
    M3 = (3 + ((G + 3) band 3)),
    Koff = (G * 16),
    A1 = case (G < 4) of
        true -> xa_asm(Acc, movdqu_xm(M0, 6, Koff), pshufb_xx(M0, 8));
        false -> Acc
    end,
    A2 = xa_asm(A1, movdqu_xm(0, 8, Koff), paddd_xx(0, M0), sha256rnds2_xx(2, 1)),
    A3 = case ((G >= 3) andalso (G =< 14)) of
        true -> xa_asm(A2, movdqa_xx(7, M0), palignr_xxi(7, M3, 4), paddd_xx(M1, 7), sha256msg2_xx(M1, M0));
        false -> A2
    end,
    A4 = xa_asm(A3, pshufd_xxi(0, 0, 14), sha256rnds2_xx(1, 2)),
    case ((G >= 1) andalso (G =< 12)) of
        true -> xa_asm(A4, sha256msg1_xx(M3, M0));
        false -> A4
    end.

%% Tail-recursively emit all 16 4-round SHA-NI groups (rounds 0..63).
xa_rt_act_emit_shani_groups_loop(G, Acc) ->
    case (G >= 16) of
        true -> Acc;
        false -> xa_rt_act_emit_shani_groups_loop((G + 1), xa_rt_act_emit_shani_group_onto(G, Acc))
    end.

%% Emit the shared 64-round SHA-NI block compression core (saves initial STATE0/STATE1 in xmm9/xmm10 and adds back).
%% Preserves all GPRs and xmm8; clobbers xmm0, xmm3..7, xmm9..10 and updates xmm1/xmm2 in place.
xa_rt_act_emit_shani_64rounds_onto(Acc) ->
    _Th1 = xa_asm(Acc, movdqa_xx(9, 1), movdqa_xx(10, 2)),
    _Th2 = xa_rt_act_emit_shani_groups_loop(0, _Th1),
    _Th3 = xa_op2("paddd-xx", 1, 9, _Th2),
    xa_op2("paddd-xx", 2, 10, _Th3).

%% Emit legacy rt_nsec_sha_block(rdi=ctx, rsi=block64): CPUID-gated SHA-NI fast path with scalar fallback.
%% Frameless leaf: clobbers only rax, rcx, r8, and xmm0..xmm10; preserves all callee-saved registers.
xa_rt_act_emit_shani_block_onto(Acc) ->
    xa_asm(Acc, label("rt_nsec_sha_block"), mov_rrip(0, "rt_has_sha_ni"), cmp_ri(0, 0), jcc("e", "rt_nsec_sha_block_scalar"), movdqu_xm(4, 7, 0), movdqu_xm(5, 7, 16), movdqu_xm(6, 7, 32), movdqu_xm(7, 7, 48), pshufd_xxi(4, 4, 32), pshufd_xxi(6, 6, 32), movdqa_xx(1, 6), punpckhqdq_xx(1, 4), pshufd_xxi(5, 5, 32), pshufd_xxi(7, 7, 32), movdqa_xx(2, 7), punpckhqdq_xx(2, 5), lea_rip(8, "rt_nsec_shani_shuf"), movdqu_xm(8, 8, 0), lea_rip(8, "rt_nsec_sha_k32"), fun xa_rt_act_emit_shani_64rounds_onto/1, movq_rx(0, 1), mov_rr(1, 0), shr_ri(1, 32), mov_rr32(0, 0), mov_mr(7, 32, 1), mov_mr(7, 40, 0), pshufd_xxi(1, 1, 14), movq_rx(0, 1), mov_rr(1, 0), shr_ri(1, 32), mov_rr32(0, 0), mov_mr(7, 0, 1), mov_mr(7, 8, 0), movq_rx(0, 2), mov_rr(1, 0), shr_ri(1, 32), mov_rr32(0, 0), mov_mr(7, 48, 1), mov_mr(7, 56, 0), pshufd_xxi(2, 2, 14), movq_rx(0, 2), mov_rr(1, 0), shr_ri(1, 32), mov_rr32(0, 0), mov_mr(7, 16, 1), mov_mr(7, 24, 0), ret()).

%% Emit all Alien-S cryptographic and handshake groups (SHA-256, HMAC-SHA256, server/client handshakes, handshake slots, builtins).
xa_rt_act_emit_net_crypto_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_act_emit_shani_block_onto(_Th1),
    _Th3 = xa_sys_emit_group("sha-core", _Th2),
    _Th4 = xa_rt_act_emit_mac_onto(_Th3),
    _Th5 = xa_rt_act_emit_server_hs_onto(_Th4),
    _Th6 = xa_rt_act_emit_client_hs_onto(_Th5),
    _Th7 = xa_rt_act_emit_hs_slots_onto(_Th6),
    _Th8 = xa_rt_act_emit_hs_rel_onto(_Th7),
    xa_sys_emit_group("sha-builtins", _Th8).

%% Emit rt_b_node_listen: require cookie/bind address, open SO_REUSEADDR TCP listener, and clone the accept thread.
xa_rt_act_emit_node_listen_onto(Acc) ->
    xa_asm(Acc, xa_rt_act_emit_sb_nospawn_onto("rt_b_node_listen"), test_ri(7, 7), jcc("ne", "rt_act_err_not_num"), test_ri(6, 7), jcc("ne", "rt_act_err_not_num"), sar_ri(7, 3), cmp_ri(7, 0), jcc("l", "rt_act_err_oob"), sar_ri(6, 3), cmp_ri(6, 0), jcc("l", "rt_act_err_oob"), cmp_ri(6, 65535), jcc("g", "rt_act_err_oob"), xa_rt_pro_with(3, 80), mov_mr(5, -40, 7), mov_mr(5, -48, 6), fun xa_rt_act_emit_net_cookie_req_onto/1, fun xa_rt_act_emit_nl_bind_chk_onto/1, call("rt_enter_multicore"), call("rt_actor_ensure_self"), mov_rm(0, 5, -40), mov_ripr("rt_node_id", 0), mov_rm(1, 5, -48), mov_ripr("rt_listen_port", 1), shl_ri(0, 32), mov_rgs(2, 8), mov_rr32(2, 2), or_rr(0, 2), mov_gsr(8, 0), mov_ri(0, 41), mov_ri(7, 2), mov_ri(6, 524289), mov_ri(2, 0), syscall(), cmp_ri(0, 0), jcc("l", "rt_act_err_net"), mov_mr(5, -56, 0), mov_ri(1, 1), mov_mr(5, -72, 1), mov_rr(7, 0), mov_ri(6, 1), mov_ri(2, 2), lea_rm(10, 5, -72), mov_ri(8, 4), mov_ri(0, 54), syscall(), mov_ri(0, 0), mov_mr(5, -96, 0), mov_mr(5, -88, 0), mov_ri(0, 2), mov_mr8(5, -96, 0), mov_rm(1, 5, -48), mov_rr(2, 1), shr_ri(2, 8), mov_mr8(5, -94, 2), mov_mr8(5, -93, 1), fun xa_rt_act_emit_nl_bind_onto/1, mov_rm(7, 5, -56), lea_rm(6, 5, -96), mov_ri(2, 16), mov_ri(0, 49), syscall(), cmp_ri(0, 0), jcc("l", "rt_nli_fail"), mov_rm(7, 5, -56), mov_ri(6, 64), mov_ri(0, 50), syscall(), cmp_ri(0, 0), jcc("l", "rt_nli_fail"), mov_rm(0, 5, -56), mov_ripr("rt_listen_fd", 0), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, xa_rt_tls_size()), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("l", "rt_act_err_clone"), mov_mr(5, -64, 0), mov_rr(6, 0), add_ri(6, 65520), mov_rm(1, 5, -56), mov_mr(6, 0, 1), mov_mr(6, 8, 0), mov_ri(0, 56), mov_ri(7, 69376), mov_ri(2, 0), mov_ri(10, 0), mov_ri(8, 0), syscall(), cmp_ri(0, 0), jcc("e", "rt_tcp_accept_loop"), jcc("l", "rt_act_err_clone"), mov_rrip(0, "rt_val_t"), 'xa-rt-epi-onto', label("rt_nli_fail"), mov_rm(7, 5, -56), mov_ri(0, 3), syscall(), jmp("rt_act_err_net")).

%% Emit rt_tcp_accept_loop and rt_tcp_conn_loop: per-connection mutual handshake, backpressure, validation, and local delivery.
xa_rt_act_emit_tcp_workers_onto(Acc) ->
    xa_asm(Acc, label("rt_tcp_accept_loop"), mov_rm(14, 4, 0), mov_rm(15, 4, 8), xa_rt_act_emit_set_priv_gs_onto(16), label("rt_tal_loop"), mov_rr(7, 14), mov_ri(6, 0), mov_ri(2, 0), fun xa_rt_act_emit_accept4_onto/1, syscall(), cmp_ri(0, -4), jcc("e", "rt_tal_loop"), cmp_ri(0, 0), jcc("l", "rt_tal_err"), fun xa_rt_act_emit_tal_cap_onto/1, mov_ri(1, 1), mov_mr(4, 0, 1), mov_rr(7, 3), mov_ri(6, 6), mov_ri(2, 1), mov_rr(10, 4), mov_ri(8, 4), mov_ri(0, 54), syscall(), fun xa_rt_act_emit_tal_rcvtimeo_onto/1, mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, xa_rt_tls_size()), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("l", "rt_tal_clfd"), mov_rr(6, 0), add_ri(6, 65520), mov_mr(6, 0, 3), mov_mr(6, 8, 0), mov_mr(4, 8, 0), mov_ri(0, 56), mov_ri(7, 69376), mov_ri(2, 0), mov_ri(10, 0), mov_ri(8, 0), syscall(), cmp_ri(0, 0), jcc("e", "rt_tcp_conn_loop"), jcc("ge", "rt_tal_loop"), mov_rm(7, 4, 8), mov_ri(6, xa_rt_tls_size()), mov_ri(0, 11), syscall(), fun xa_rt_act_emit_tal_clfd_dec_onto/1, mov_rr(7, 3), mov_ri(0, 3), syscall(), jmp("rt_tal_loop"), fun xa_rt_act_emit_tal_err_onto/1, label("rt_tal_exit"), mov_rr(7, 15), mov_ri(6, xa_rt_tls_size()), mov_ri(0, 11), syscall(), mov_ri(0, 60), mov_ri(7, 0), syscall(), label("rt_tcp_conn_loop"), mov_rm(14, 4, 0), mov_rm(15, 4, 8), xa_rt_act_emit_set_priv_gs_onto(64), fun xa_rt_act_emit_tcl_handshake_onto/1, label("rt_tcl_loop"), mov_rr(7, 14), mov_rr(6, 4), mov_ri(2, 12), call("rt_read_exact"), cmp_ri(0, 0), jcc("e", "rt_tcl_exit"), mov_ri(1, 0), fun xa_rt_act_emit_tcl_len_cap_onto/1, mov_rm(2, 4, 4), mov_mr(4, 24, 2), mov_rr(7, 3), fun xa_rt_act_emit_tcl_msg_alloc_onto/1, mov_mr(4, 16, 0), fun xa_rt_act_emit_tcl_mark_rem_onto/1, cmp_ri(3, 0), jcc("le", "rt_tcl_deliver"), mov_rr(7, 14), lea_rm(6, 0, 24), mov_rr(2, 3), call("rt_read_exact"), cmp_ri(0, 0), jcc("ne", "rt_tcl_deliver"), mov_rm(7, 4, 16), call("rt_msg_free"), jmp("rt_tcl_exit"), fun xa_rt_act_emit_tcl_val_call_onto/1, mov_rm(8, 4, 24), mov_rr(9, 8), shr_ri(9, 32), mov_rrip(10, "rt_node_id"), cmp_rr(9, 10), jcc("ne", "rt_tcl_drop"), mov_rr32(7, 8), call("rt_actor_lookup"), cmp_ri(0, 0), jcc("e", "rt_tcl_drop"), mov_rm(1, 0, 40), cmp_ri(1, 0), jcc("e", "rt_tcl_drop"), mov_rr(7, 0), mov_rm(6, 4, 16), xa_rt_act_emit_send_safe_onto("rt_tcl_drop"), jmp("rt_tcl_loop"), label("rt_tcl_drop"), mov_rm(7, 4, 16), call("rt_msg_free"), jmp("rt_tcl_loop"), fun xa_rt_act_emit_tcl_badpkt_onto/1, mov_rr(7, 14), mov_ri(0, 3), syscall(), mov_rr(7, 15), mov_ri(6, xa_rt_tls_size()), mov_ri(0, 11), syscall(), mov_ri(0, 60), mov_ri(7, 0), syscall(), fun xa_rt_act_emit_tv_prim_onto/1).

%% Emit rt_b_node_connect: connect TCP_NODELAY socket, authenticate peer via client handshake, and publish/update peer table.
xa_rt_act_emit_node_connect_onto(Acc) ->
    xa_asm(Acc, xa_rt_act_emit_sb_nospawn_onto("rt_b_node_connect"), test_ri(7, 7), jcc("ne", "rt_act_err_not_num"), test_ri(2, 7), jcc("ne", "rt_act_err_not_num"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_act_err_not_str"), sar_ri(7, 3), cmp_ri(7, 0), jcc("l", "rt_act_err_oob"), sar_ri(2, 3), cmp_ri(2, 1), jcc("l", "rt_act_err_oob"), cmp_ri(2, 65535), jcc("g", "rt_act_err_oob"), xa_rt_pro_with(4, 80), mov_mr(5, -40, 6), mov_mr(5, -48, 7), mov_mr(5, -56, 2), fun xa_rt_act_emit_net_cookie_req_onto/1, call("rt_enter_multicore"), call("rt_actor_ensure_self"), mov_rm(8, 5, -40), lea_rm(7, 8, 14), mov_rm(6, 8, 6), call("rt_parse_ipv4"), cmp_ri(0, 0), jcc("l", "rt_act_err_net"), mov_mr(5, -64, 0), mov_ri(0, 41), mov_ri(7, 2), mov_ri(6, 524289), mov_ri(2, 0), syscall(), cmp_ri(0, 0), jcc("l", "rt_act_err_net"), mov_mr(5, -72, 0), mov_ri(1, 1), mov_mr(5, -80, 1), mov_rr(7, 0), mov_ri(6, 6), mov_ri(2, 1), lea_rm(10, 5, -80), mov_ri(8, 4), mov_ri(0, 54), syscall(), mov_ri(0, 0), mov_mr(5, -104, 0), mov_mr(5, -96, 0), mov_ri(0, 2), mov_mr8(5, -104, 0), mov_rm(1, 5, -56), mov_rr(2, 1), shr_ri(2, 8), mov_mr8(5, -102, 2), mov_mr8(5, -101, 1), mov_rm(1, 5, -64), lea_rm(8, 5, -100), mov_ri(9, 0), mov_xr32(8, 9, 1), label("rt_nco_conn"), mov_rm(7, 5, -72), lea_rm(6, 5, -104), mov_ri(2, 16), mov_ri(0, 42), syscall(), cmp_ri(0, -4), jcc("e", "rt_nco_conn"), cmp_ri(0, 0), jcc("l", "rt_nco_fail"), fun xa_rt_act_emit_nco_handshake_onto/1, lea_rip(7, "rt_peer_lock"), call("rt_act_spin_lock"), mov_rm(10, 5, -48), mov_rr(1, 10), and_ri(1, 255), lea_rip(8, "xa_bss_base"), add_ri(8, 44032), mov_rx64(0, 8, 1), label("rt_nco_find"), cmp_ri(0, 0), jcc("e", "rt_nco_new"), mov_rm(2, 0, 0), cmp_rr(2, 10), jcc("e", "rt_nco_upd"), mov_rm(0, 0, 24), jmp("rt_nco_find"), label("rt_nco_upd"), fun xa_rt_act_emit_nco_upd_lock_onto/1, mov_rm(2, 5, -72), mov_mr(0, 8, 2), cmp_ri(11, 0), jcc("l", "rt_nco_upd_unlk"), mov_rr(7, 11), mov_ri(0, 3), syscall(), fun xa_rt_act_emit_nco_upd_unlk_onto/1, fun xa_rt_act_emit_nco_new_alloc_onto/1, mov_rm(10, 5, -48), mov_mr(0, 0, 10), mov_rm(2, 5, -72), mov_mr(0, 8, 2), mov_ri(2, 0), mov_mr(0, 16, 2), mov_rr(1, 10), and_ri(1, 255), lea_rip(8, "xa_bss_base"), add_ri(8, 44032), mov_rx64(2, 8, 1), mov_mr(0, 24, 2), mov_xr64(8, 1, 0), lea_rip(7, "rt_peer_lock"), call("rt_act_spin_unlock"), label("rt_nco_ok"), mov_rrip(0, "rt_val_t"), 'xa-rt-epi-onto', label("rt_nco_fail"), mov_rm(7, 5, -72), mov_ri(0, 3), syscall(), jmp("rt_act_err_net")).

%% Emit rt_pool_ensure_init: lazily spawn 1..7 thread-pool workers with guarded 2 MiB stacks under double-checked pool lock.
xa_rt_act_emit_pool_init_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_ensure_init"), lea_rip(8, "xa_bss_base"), add_ri(8, 46592), mov_rm(0, 8, 8), cmp_ri(0, 0), jcc("ne", "rt_pei_fastret"), xa_rt_pro_with(3, 176), lea_rip(8, "xa_bss_base"), add_ri(8, 46592), mov_mr(5, -40, 8), lea_rm(7, 8, 0), call("rt_act_spin_lock"), mov_rm(8, 5, -40), mov_rm(0, 8, 8), cmp_ri(0, 0), jcc("ne", "rt_pei_unlock"), fun xa_rt_act_emit_pei_ncpu_onto/1, mov_ri(0, 0), mov_mr(5, -48, 0), label("rt_pei_sloop"), mov_rm(9, 5, -48), mov_rm(10, 5, -64), cmp_rr(9, 10), jcc("ae", "rt_pei_sdone"), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 2097152), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("l", "rt_pei_err_unlk"), fun xa_rt_act_emit_pei_save_stk_onto/1, add_ri(6, 2097136), mov_ri(0, 56), mov_ri(7, 69376), mov_ri(2, 0), mov_ri(10, 0), mov_ri(8, 0), syscall(), cmp_ri(0, 0), jcc("e", "rt_pool_worker_entry"), jcc("l", "rt_pei_err_unmap"), mov_rm(9, 5, -48), add_ri(9, 1), mov_mr(5, -48, 9), jmp("rt_pei_sloop"), label("rt_pei_sdone"), mov_rm(8, 5, -40), mov_ri(0, 1), mov_mr(8, 8, 0), label("rt_pei_unlock"), mov_rm(8, 5, -40), lea_rm(7, 8, 0), call("rt_act_spin_unlock"), 'xa-rt-epi-onto', label("rt_pei_fastret"), fun xa_rt_act_emit_pei_errs_onto/1).

%% Emit local-only closure wire encoder (opcode 20, requires local flag bit 1) serializing code ptr, arity, self, and env.
xa_rt_act_emit_msg_local_ext_onto(Acc) ->
    xa_asm(Acc, label("rt_mev_clo"), mov_rm(1, 7, 24), test_ri(1, 2), jcc("e", "rt_act_err_msg"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -8, 7), mov_mr(5, -16, 6), mov_rm(1, 6, 20), mov_mr(5, -24, 1), mov_ri(1, 0), mov_mr(5, -32, 1), mov_ri(6, 20), call("rt_menc_u8"), mov_rm(7, 5, -8), mov_rm(8, 5, -16), mov_rm(6, 8, 4), call("rt_menc_u64"), mov_rm(7, 5, -8), mov_rm(8, 5, -16), mov_rm(6, 8, 12), call("rt_menc_u64"), mov_rm(7, 5, -8), mov_rm(6, 5, -24), call("rt_menc_u32"), mov_rm(7, 5, -8), mov_rm(8, 5, -16), mov_rm(6, 8, 28), call("rt_menc_val"), fun xa_rt_act_emit_msg_local_ext2_onto/1).

%% Finish local closure env loop and emit local future encoder (opcode 19, marking block shared to prevent premature free).
xa_rt_act_emit_msg_local_ext2_onto(Acc) ->
    xa_asm(Acc, label("rt_mevcl_loop"), mov_rm(1, 5, -32), mov_rm(2, 5, -24), cmp_rr(1, 2), jcc("ae", "rt_mevcl_done"), mov_rm(8, 5, -16), lea_rm(8, 8, 36), mov_rx64(6, 8, 1), add_ri(1, 1), mov_mr(5, -32, 1), mov_rm(7, 5, -8), call("rt_menc_val"), jmp("rt_mevcl_loop"), label("rt_mevcl_done"), mov_rr(4, 5), pop(5), ret(), label("rt_mev_future"), mov_rm(1, 7, 24), test_ri(1, 2), jcc("e", "rt_act_err_msg"), mov_rm(1, 6, 11), cmp_ri(1, 1), jcc("be", "rt_mevf_noblk"), mov_ri(2, 1), mov_mr(1, 56, 2), label("rt_mevf_noblk"), push(5), mov_rr(5, 4), sub_ri(4, 16), mov_mr(5, -8, 7), mov_mr(5, -16, 6), mov_ri(6, 19), call("rt_menc_u8"), mov_rm(7, 5, -8), mov_rm(8, 5, -16), mov_rm(6, 8, 11), call("rt_menc_u64"), mov_rm(7, 5, -8), mov_rm(8, 5, -16), mov_rm(6, 8, 3), mov_rr(4, 5), pop(5), jmp("rt_menc_val")).

%% Emit local-only rt_mdec_future (opcode 19, rejected on remote wire) reconstructing a tag-5 future wrapper object.
xa_rt_act_emit_mdec_local_ext_onto(Acc) ->
    xa_asm(Acc, label("rt_mdec_future"), mov_rgs(0, 65512), cmp_ri(0, 0), jcc("ne", "rt_act_err_msg"), lea_rm(10, 8, 8), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), mov_rm(2, 8, 0), mov_mr(7, 0, 10), xa_rt_act_emit_mdec_pro_inc_onto(4, 24), mov_mr(5, -48, 7), mov_mr(5, -56, 2), call("rt_mdec_val"), mov_mr(5, -40, 0), mov_ri(7, 24), call("rt_alloc"), mov_mr(5, -64, 0), mov_ri(1, 6320), mov_mr(0, 0, 1), mov_rm(1, 5, -56), mov_mr(0, 16, 1), lea_rm(7, 0, 8), mov_rm(6, 5, -40), call("rt_rem_slot"), mov_rm(0, 5, -64), add_ri(0, 5), xa_rt_act_emit_mdec_epi_dec_onto("rt_mdf_d0"), fun xa_rt_act_emit_mdec_clo_onto/1).

%% Emit local-only rt_mdec_clo (opcode 20, rejected on remote wire) allocating a closure and restoring its self-slot.
xa_rt_act_emit_mdec_clo_onto(Acc) ->
    xa_asm(Acc, label("rt_mdec_clo"), mov_rgs(0, 65512), cmp_ri(0, 0), jcc("ne", "rt_act_err_msg"), lea_rm(10, 8, 20), cmp_rr(10, 9), jcc("a", "rt_act_err_msg"), lea_rm(1, 8, 16), mov_ri(0, 0), mov_rx32(2, 1, 0), cmp_ri(2, 65536), jcc("a", "rt_act_err_msg"), mov_mr(7, 0, 10), xa_rt_act_emit_mdec_pro_inc_onto(5, 48), mov_mr(5, -56, 7), mov_mr(5, -80, 2), mov_rm(0, 8, 0), mov_mr(5, -64, 0), mov_rm(0, 8, 8), mov_mr(5, -72, 0), mov_ri(0, 0), mov_mr(5, -88, 0), call("rt_mdec_val"), mov_mr(5, -48, 0), mov_rm(7, 5, -64), mov_rm(6, 5, -72), mov_rm(2, 5, -80), mov_rm(1, 5, -48), call("rt_alloc_clo"), mov_mr(5, -40, 0), lea_rm(7, 0, 28), mov_rm(6, 5, -48), call("rt_rem_slot"), mov_ri(0, 7), mov_mr(5, -48, 0), fun xa_rt_act_emit_mdec_clo_loop_onto/1).

%% Decode captured environment slots into a reconstructed closure using rt_rem_slot write barriers.
xa_rt_act_emit_mdec_clo_loop_onto(Acc) ->
    xa_asm(Acc, label("rt_mdcl_loop"), mov_rm(1, 5, -88), mov_rm(2, 5, -80), cmp_rr(1, 2), jcc("ae", "rt_mdcl_done"), mov_rm(7, 5, -56), call("rt_mdec_val"), mov_rr(6, 0), mov_rm(8, 5, -40), lea_rm(7, 8, 36), mov_rm(1, 5, -88), shl_ri(1, 3), add_rr(7, 1), call("rt_rem_slot"), mov_rm(1, 5, -88), add_ri(1, 1), mov_mr(5, -88, 1), jmp("rt_mdcl_loop"), label("rt_mdcl_done"), mov_rm(0, 5, -40), xa_rt_act_emit_mdec_epi_dec_onto("rt_mdcl_d0")).

%% Emit rt_pool_alloc_scratch_heap: allocate a 2128-byte scratch-heap descriptor sized up to 16 MiB per semispace.
xa_rt_act_emit_pool_heap_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_alloc_scratch_heap"), push(5), mov_rr(5, 4), push(3), sub_ri(4, 24), mov_ri(7, 2128), call("rt_perm_alloc"), mov_mr(5, -16, 0), mov_rrip(7, "rt_semi_size"), mov_ri(0, 16777216), cmp_rr(7, 0), jcc("be", "rt_pash_sz"), mov_rr(7, 0), label("rt_pash_sz"), mov_mr(5, -24, 7), mov_rm(8, 5, -16), mov_mr(8, 16, 7), mov_mr(8, 64, 7), fun xa_rt_act_emit_pool_heap_mmaps_onto/1).

%% Execute a thread-pool scratch-heap mmap syscall and abort via rt_act_err_clone on failure.
xa_rt_act_emit_pool_mmap_failchk_onto(Acc) ->
    xa_asm(Acc, syscall(), cmp_ri(0, 0), jcc("le", "rt_act_err_clone")).

%% Map young space, old space, and 16 KiB remembered set for a thread-pool work-stealing scratch heap.
xa_rt_act_emit_pool_heap_mmaps_onto(Acc) ->
    xa_asm(Acc, mov_ri(0, 9), mov_ri(7, 0), mov_rm(6, 5, -24), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_act_emit_pool_mmap_failchk_onto/1, mov_rm(8, 5, -16), mov_mr(8, 0, 0), mov_rm(1, 5, -24), add_rr(0, 1), mov_mr(8, 8, 0), mov_ri(0, 9), mov_ri(7, 0), mov_rm(6, 5, -24), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_act_emit_pool_mmap_failchk_onto/1, mov_rm(8, 5, -16), mov_mr(8, 24, 0), mov_mr(8, 40, 0), mov_rm(1, 5, -24), add_rr(0, 1), mov_mr(8, 32, 0), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 16384), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_act_emit_pool_mmap_failchk_onto/1, mov_rm(8, 5, -16), mov_mr(8, 48, 0), mov_ri(1, 2048), mov_mr(8, 56, 1), lea_rm(9, 8, 80), mov_mr(8, 72, 9), mov_rm(0, 5, -16), add_ri(4, 24), pop(3), pop(5), ret(), fun xa_rt_act_emit_pool_steal_ctl_onto/1).

%% Emit rt_pool_enter_steal and rt_pool_enter_nest_steal: lazily allocate scratch heaps for level-0/level-1 work stealing.
xa_rt_act_emit_pool_steal_ctl_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_enter_steal"), xa_rt_act_emit_load_pool_onto(8), mov_rm(6, 8, 56), cmp_ri(6, 0), jcc("ne", "rt_pes_have"), push(7), call("rt_pool_alloc_scratch_heap"), mov_rr(6, 0), xa_rt_act_emit_load_pool_onto(8), mov_mr(8, 56, 6), pop(7), label("rt_pes_have"), mov_ri(1, 0), jmp("rt_pool_save_install"), label("rt_pool_enter_nest_steal"), mov_rgs(6, 216), cmp_ri(6, 0), jcc("ne", "rt_pens_have"), push(7), call("rt_pool_alloc_scratch_heap"), mov_rr(6, 0), mov_gsr(216, 6), pop(7), label("rt_pens_have"), mov_ri(1, 1), fun xa_rt_act_emit_pool_save_install_onto/1).

%% Emit rt_pool_save_install: snapshot caller's heap/TLS/arena state and install an isolated scratch heap for pool tasks.
xa_rt_act_emit_pool_save_install_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_save_install"), mov_mr(7, 0, 12), mov_mr(7, 8, 13), xa_rt_act_save_gs_list(xa_rt_act_steal_gs_list(), 7, 16, 8, 8), mov_mr(7, 360, 6), xa_rt_act_emit_arena_xfer_onto(1, "rt_psi"), mov_rm(12, 6, 0), mov_gsr(16, 12), mov_rm(13, 6, 8), mov_gsr(24, 13), mov_rm(8, 6, 16), mov_gsr(32, 8), mov_rm(8, 6, 24), mov_gsr(40, 8), mov_gsr(64, 8), mov_rm(8, 6, 32), mov_gsr(48, 8), mov_gsr(72, 8), mov_rm(8, 6, 40), mov_gsr(56, 8), mov_rm(8, 6, 48), mov_gsr(120, 8), mov_rm(8, 6, 56), mov_gsr(136, 8), mov_rm(8, 6, 64), mov_gsr(80, 8), xa_rt_act_set_gs_list([88, 96, 128, 144, 152, 160, 168, 176, 184, 192, 200, 224, 312, 320, 432, 65488, 65496], 0, 0), xa_rt_act_set_gs_list([232, 240, 248, 256, 65480], 0, 7), mov_ri(0, 2), mov_gsr(272, 0), mov_gsr(65472, 1), ret(), fun xa_rt_act_emit_pool_exit_reset_onto/1).

%% Emit rt_pool_exit_steal (restore caller heap/TLS/arena) and rt_pool_reset_scratch_heap (rewind bump pointers between tasks).
xa_rt_act_emit_pool_exit_reset_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_exit_steal"), mov_rm(6, 7, 360), mov_rgs(8, 16), mov_mr(6, 0, 8), mov_rgs(8, 24), mov_mr(6, 8, 8), mov_rgs(8, 32), mov_mr(6, 16, 8), mov_rgs(8, 40), mov_mr(6, 24, 8), mov_mr(6, 40, 8), mov_rgs(8, 48), mov_mr(6, 32, 8), mov_rgs(8, 120), mov_mr(6, 48, 8), mov_rgs(8, 136), mov_mr(6, 56, 8), mov_rgs(8, 80), mov_mr(6, 64, 8), mov_rm(12, 7, 0), mov_rm(13, 7, 8), xa_rt_act_rst_gs_list(xa_rt_act_steal_gs_list(), 7, 16, 8, 8), xa_rt_act_emit_arena_xfer_onto(0, "rt_pxs"), ret(), label("rt_pool_reset_scratch_heap"), mov_rgs(12, 16), mov_rgs(13, 24), mov_rgs(0, 40), mov_gsr(56, 0), xa_rt_act_set_gs_list([128, 176, 184, 192, 200, 224, 320, 432, 65488, 65496], 0, 0), xa_rt_act_set_gs_list([232, 240, 248, 256, 65480], 0, 7), ret()).

%% Emit rt_pool_alloc_vec_nil: allocate a tag-5 vector of length N pre-initialized with nil (tag 7).
xa_rt_act_emit_pool_codec_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_alloc_vec_nil"), xa_rt_pro_with(3, 16), mov_mr(5, -40, 7), shl_ri(7, 3), add_ri(7, 16), mov_mr(5, -48, 7), call("rt_alloc"), mov_rm(2, 5, -48), shl_ri(2, 8), or_ri(2, 104), mov_mr(0, 0, 2), mov_rm(1, 5, -40), mov_mr(0, 8, 1), mov_ri(8, 0), mov_ri(2, 7), lea_rm(9, 0, 16), label("rt_pavn_loop"), cmp_rr(8, 1), jcc("ae", "rt_pavn_done"), mov_xr64(9, 8, 2), add_ri(8, 1), jmp("rt_pavn_loop"), label("rt_pavn_done"), add_ri(0, 5), 'xa-rt-epi-onto', fun xa_rt_act_emit_pool_codec2_onto/1).

%% Emit rt_pool_zero_qwords and rt_pool_enc_out (non-immediate task results become tagged rt_xfer_pack images; a
%% failed pack raises its clear error inside the task's catch frame).
xa_rt_act_emit_pool_codec2_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_zero_qwords"), mov_ri(8, 0), mov_ri(9, 0), label("rt_pzq_loop"), cmp_rr(8, 6), jcc("ae", "rt_pzq_done"), mov_xr64(7, 8, 9), add_ri(8, 1), jmp("rt_pzq_loop"), label("rt_pzq_done"), ret(), label("rt_pool_enc_out"), test_ri(7, 7), jcc("e", "rt_peo_raw"), cmp_ri(7, 7), jcc("e", "rt_peo_raw"), sub_ri(4, 8), call("rt_xfer_pack"), add_ri(4, 8), cmp_ri(0, 0), jcc("e", "rt_xfer_raise"), or_ri(0, 1), ret(), label("rt_peo_raw"), mov_rr(0, 7), ret(), fun xa_rt_act_emit_pool_codec3_onto/1).

%% Emit rt_pool_dec_out_keep (unpack an image, keeping it for shared futures) and rt_pool_dec_out (unpack and free it).
xa_rt_act_emit_pool_codec3_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_dec_out_keep"), test_ri(7, 7), jcc("e", "rt_pdok_raw"), cmp_ri(7, 7), jcc("e", "rt_pdok_raw"), and_ri(7, -8), jmp("rt_xfer_unpack"), label("rt_pdok_raw"), mov_rr(0, 7), ret(), label("rt_pool_dec_out"), test_ri(7, 7), jcc("e", "rt_pdo_raw"), cmp_ri(7, 7), jcc("e", "rt_pdo_raw"), xa_rt_pro_with(4, 8), and_ri(7, -8), mov_mr(5, -48, 7), call("rt_xfer_unpack"), mov_mr(5, -40, 0), mov_rm(7, 5, -48), call("rt_msg_free"), mov_rm(0, 5, -40), 'xa-rt-epi-onto', label("rt_pdo_raw"), mov_rr(0, 7), ret(), fun xa_rt_act_emit_pool_coll_elem_onto/1).

%% Emit rt_pool_coll_elem: polymorphic element reader for pfold dispatching across vec, i64/f64/f32/i32/u8 typed vectors.
xa_rt_act_emit_pool_coll_elem_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_coll_elem"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("e", "rt_pce_vec"), cmp_ri(0, 136), jcc("e", "rt_pce_i64v"), cmp_ri(0, 56), jcc("e", "rt_pce_f64v"), cmp_ri(0, 88), jcc("e", "rt_pce_f32v"), cmp_ri(0, 184), jcc("e", "rt_pce_i32v"), lea_rm(8, 7, 11), movzx_rx8(0, 8, 6), shl_ri(0, 3), ret(), fun xa_rt_act_emit_pool_coll_elem2_onto/1).

%% Emit element boxing/loading paths for vec, i64-vec, f64-vec, f32-vec, and i32-vec in rt_pool_coll_elem.
xa_rt_act_emit_pool_coll_elem2_onto(Acc) ->
    xa_asm(Acc, label("rt_pce_vec"), lea_rm(8, 7, 11), mov_rx64(0, 8, 6), ret(), label("rt_pce_i64v"), lea_rm(8, 7, 11), mov_rx64(7, 8, 6), jmp("rt_i64_to_val"), label("rt_pce_f64v"), lea_rm(8, 7, 11), mov_rx64(2, 8, 6), jmp("rt_f64vec_box_r2"), label("rt_pce_f32v"), lea_rm(8, 7, 11), shl_ri(6, 2), add_rr(8, 6), movss_xm(0, 8, 0), cvtss2sd_xx(0, 0), jmp("rt_f64_box"), label("rt_pce_i32v"), lea_rm(8, 7, 11), movsxd_rx32(0, 8, 6), shl_ri(0, 3), ret(), fun xa_rt_act_emit_pool_check_traps_onto/1).

%% Emit rt_pool_check_traps: scan parallel task outputs for lowest-index error sentinel (tag 3) to re-raise deterministically.
xa_rt_act_emit_pool_check_traps_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_check_traps"), mov_ri(9, 0), label("rt_pct_scan"), cmp_rr(9, 6), jcc("ae", "rt_pct_ok"), mov_rx64(10, 7, 9), and_ri(10, 7), cmp_ri(10, 3), jcc("e", "rt_pct_found"), add_ri(9, 1), jmp("rt_pct_scan"), label("rt_pct_ok"), mov_ri(0, 0), ret(), label("rt_pct_found"), xa_rt_pro_with(4, 72), mov_mr(5, -48, 7), mov_mr(5, -56, 6), mov_mr(5, -64, 2), mov_mr(5, -72, 1), mov_mr(5, -80, 8), mov_mr(5, -96, 9), mov_rx64(7, 7, 9), and_ri(7, -8), mov_mr(5, -104, 7), fun xa_rt_act_emit_pool_check_traps2_onto/1).

%% Clear the corresponding TLS[432] pool-lock bit when rt_pool_check_traps unlocks before re-raising a task error.
xa_rt_act_emit_pct_clrbit_onto(Acc) ->
    xa_asm(Acc, xa_rt_act_emit_load_pool_onto(9), lea_rm(10, 9, 40), cmp_rr(8, 10), jcc("ne", "rt_pct_u8"), xa_rt_act_emit_gs432_mask_onto(0, -5), jmp("rt_pct_unpack"), label("rt_pct_u8"), lea_rm(10, 9, 2176), cmp_rr(8, 10), jcc("ne", "rt_pct_unpack"), xa_rt_act_emit_gs432_mask_onto(0, -9)).

%% Free every other task result, unmap the job buffer and release the pool lock BEFORE unpacking the first trapped
%% task's packed error (kept in [rbp-104]; the unpack can raise: out of memory, or a null image whose producer ran
%% out of memory), then free that image and re-raise the error.
xa_rt_act_emit_pool_check_traps2_onto(Acc) ->
    xa_asm(Acc, mov_ri(0, 0), mov_mr(5, -88, 0), label("rt_pct_floop"), mov_rm(9, 5, -88), mov_rm(6, 5, -56), cmp_rr(9, 6), jcc("ae", "rt_pct_fdone"), mov_rm(8, 5, -48), mov_rx64(7, 8, 9), add_ri(9, 1), mov_mr(5, -88, 9), sub_ri(9, 1), mov_rm(10, 5, -96), cmp_rr(9, 10), jcc("e", "rt_pct_floop"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 1), jcc("e", "rt_pct_fdo"), cmp_ri(0, 3), jcc("ne", "rt_pct_floop"), label("rt_pct_fdo"), and_ri(7, -8), call("rt_msg_free"), jmp("rt_pct_floop"), label("rt_pct_fdone"), mov_rm(6, 5, -72), cmp_ri(6, 0), jcc("e", "rt_pct_unlk"), mov_rm(7, 5, -64), mov_ri(0, 11), syscall(), label("rt_pct_unlk"), mov_rm(8, 5, -80), cmp_ri(8, 0), jcc("e", "rt_pct_unpack"), mov_ri(0, 0), mov_mr(8, 0, 0), fun xa_rt_act_emit_pct_clrbit_onto/1, label("rt_pct_unpack"), mov_rm(7, 5, -104), mov_gsr(69656, 7), call("rt_xfer_unpack"), mov_mr(5, -40, 0), mov_ri(7, 0), mov_gsr(69656, 7), mov_rm(7, 5, -104), call("rt_msg_free"), mov_ri(7, 1), lea_rm(6, 5, -40), call("rt_b_error"), 'xa-rt-epi-onto', fun xa_rt_act_emit_pool_prep_job_onto/1).

%% Emit rt_pool_prep_job: use the inline BSS job buffer for <=126 tasks or fall back to mmap for larger parallel jobs.
xa_rt_act_emit_pool_prep_job_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_prep_job"), push(5), mov_rr(5, 4), push(3), sub_ri(4, 24), mov_mr(5, -16, 7), mov_mr(5, -24, 6), cmp_ri(6, 126), jcc("a", "rt_ppj_mmap"), xa_rt_act_emit_load_pool_onto(8), lea_rm(3, 8, 64), lea_rm(10, 8, 128), mov_mr(3, 32, 10), lea_rm(11, 8, 1136), mov_mr(3, 40, 11), mov_ri(0, 0), mov_mr(3, 48, 0), mov_rr(7, 11), call("rt_pool_zero_qwords"), jmp("rt_ppj_hdr"), fun xa_rt_act_emit_pool_prep_mmap_onto/1).

%% Mmap a dynamic job descriptor plus input/output slot arrays for parallel jobs exceeding 126 tasks (capped at 1M).
xa_rt_act_emit_pool_prep_mmap_onto(Acc) ->
    xa_asm(Acc, label("rt_ppj_mmap"), cmp_ri(6, 1048576), jcc("a", "rt_ppj_oob"), shl_ri(6, 4), add_ri(6, 4159), and_ri(6, -4096), mov_mr(5, -32, 6), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("l", "rt_ppj_nomem"), mov_rr(3, 0), lea_rm(10, 3, 64), mov_mr(3, 32, 10), mov_rm(9, 5, -24), shl_ri(9, 3), add_rr(9, 10), mov_mr(3, 40, 9), mov_rm(1, 5, -32), mov_mr(3, 48, 1), fun xa_rt_act_emit_pool_prep_hdr_onto/1).

%% Initialize job kind, count, atomic cursor, and error-cleanup exits for rt_pool_prep_job.
xa_rt_act_emit_pool_prep_hdr_onto(Acc) ->
    xa_asm(Acc, label("rt_ppj_hdr"), mov_rm(0, 5, -16), mov_mr(3, 0, 0), mov_rm(1, 5, -24), mov_mr(3, 8, 1), mov_ri(0, 0), mov_mr(3, 16, 0), mov_mr(3, 24, 0), mov_mr(3, 56, 0), mov_rr(0, 3), add_ri(4, 24), pop(3), pop(5), ret(), label("rt_ppj_oob"), xa_rt_act_emit_load_pool_onto(8), mov_ri(0, 0), mov_mr(8, 40, 0), xa_rt_act_emit_gs432_mask_onto(0, -5), jmp("rt_act_err_oob"), label("rt_ppj_nomem"), xa_rt_act_emit_load_pool_onto(8), mov_ri(0, 0), mov_mr(8, 40, 0), xa_rt_act_emit_gs432_mask_onto(0, -5), jmp("rt_act_err_clone")).

%% Emit pool task kind 3 (chunked pmap-vec): map closure over a [start, end) slice into a temporary chunk result vector.
xa_rt_act_emit_pet_kind3_onto(Acc) ->
    xa_asm(Acc, label("rt_pet_kind3"), mov_rm(8, 5, -72), mov_rm(9, 5, -80), mov_rm(10, 8, 32), mov_rx64(0, 10, 9), mov_rr(11, 0), shr_ri(11, 32), mov_mr(5, -88, 11), mov_rr32(0, 0), mov_mr(5, -96, 0), sub_rr(0, 11), mov_rr(7, 0), call("rt_pool_alloc_vec_nil"), mov_mr(5, -64, 0), mov_ri(0, 0), mov_mr(5, -104, 0), label("rt_pet3_loop"), mov_rm(1, 5, -104), mov_rm(2, 5, -88), add_rr(1, 2), mov_rm(9, 5, -96), cmp_rr(1, 9), jcc("ae", "rt_pet3_done"), mov_rm(8, 5, -72), mov_rm(10, 8, 24), lea_rm(10, 10, 11), mov_rx64(0, 10, 1), mov_mr(5, -56, 0), mov_rm(7, 8, 56), mov_ri(6, 1), lea_rm(2, 5, -56), call("rt_call_clo"), mov_rr(6, 0), mov_rm(8, 5, -64), lea_rm(7, 8, 11), mov_rm(1, 5, -104), shl_ri(1, 3), add_rr(7, 1), call("rt_rem_slot"), mov_rm(1, 5, -104), add_ri(1, 1), mov_mr(5, -104, 1), jmp("rt_pet3_loop"), label("rt_pet3_done"), mov_rm(0, 5, -64), jmp("rt_pet_ok")).

%% Emit pool task kind 4 (chunked pfold): initialize accumulator from identity and fold over [start, end) collection slice.
xa_rt_act_emit_pet_kind4_onto(Acc) ->
    xa_asm(Acc, label("rt_pet_kind4"), mov_rm(8, 5, -72), mov_rm(9, 5, -80), mov_rm(10, 8, 32), mov_rx64(0, 10, 9), mov_rr(11, 0), shr_ri(11, 32), mov_mr(5, -88, 11), mov_rr32(0, 0), mov_mr(5, -96, 0), mov_rm(10, 8, 24), mov_rm(0, 10, 16), mov_mr(5, -40, 0), mov_rm(1, 5, -88), mov_mr(5, -104, 1), fun xa_rt_act_emit_pet_kind4_loop_onto/1).

%% Emit the inner element-read, map-closure, and combine-closure loop for chunked pfold tasks.
xa_rt_act_emit_pet_kind4_loop_onto(Acc) ->
    xa_asm(Acc, label("rt_pet4_loop"), mov_rm(1, 5, -104), mov_rm(9, 5, -96), cmp_rr(1, 9), jcc("ae", "rt_pet4_done"), mov_rm(8, 5, -72), mov_rm(10, 8, 24), mov_rm(7, 10, 0), mov_rr(6, 1), call("rt_pool_coll_elem"), mov_mr(5, -56, 0), mov_rm(8, 5, -72), mov_rm(7, 8, 56), mov_ri(6, 1), lea_rm(2, 5, -56), call("rt_call_clo"), mov_mr(5, -48, 0), mov_rm(0, 5, -40), mov_mr(5, -56, 0), mov_rm(8, 5, -72), mov_rm(10, 8, 24), mov_rm(7, 10, 8), mov_ri(6, 2), lea_rm(2, 5, -56), call("rt_call_clo"), mov_mr(5, -40, 0), mov_rm(1, 5, -104), add_ri(1, 1), mov_mr(5, -104, 1), jmp("rt_pet4_loop"), label("rt_pet4_done"), mov_rm(0, 5, -40), jmp("rt_pet_ok")).

%% Emit rt_pool_exec_task: dispatch native AVX2 (kind 2) or Lisp tasks (kind 0/1/3/4) inside an isolated error-catching frame.
xa_rt_act_emit_pool_exec_task_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_exec_task"), mov_rm(0, 7, 0), and_ri(0, 255), cmp_ri(0, 2), jcc("ne", "rt_pet_lisp"), mov_rm(0, 7, 56), mov_rm(2, 7, 8), mov_rm(7, 7, 32), jmp_r(0), label("rt_pet_lisp"), xa_rt_pro_with(7, 56), mov_mr(5, -72, 7), mov_mr(5, -80, 6), mov_rgs(8, 208), mov_mr(5, -120, 8), xa_rt_act_emit_catch_install_onto("rt_pet_catch", -120), mov_rm(8, 5, -72), mov_rm(0, 8, 0), and_ri(0, 255), cmp_ri(0, 1), jcc("e", "rt_pet_kind1"), cmp_ri(0, 3), jcc("e", "rt_pet_kind3"), cmp_ri(0, 4), jcc("e", "rt_pet_kind4"), mov_rm(9, 5, -80), mov_rm(10, 8, 32), mov_rx64(0, 10, 9), mov_mr(5, -56, 0), mov_rm(7, 8, 56), mov_ri(6, 1), lea_rm(2, 5, -56), call("rt_call_clo"), jmp("rt_pet_ok"), label("rt_pet_kind1"), mov_rm(8, 5, -72), mov_rm(9, 5, -80), mov_rm(10, 8, 32), mov_rx64(7, 10, 9), mov_ri(6, 0), mov_rr(2, 4), call("rt_call_clo"), jmp("rt_pet_ok"), fun xa_rt_act_emit_pet_kind3_onto/1, fun xa_rt_act_emit_pet_kind4_onto/1, fun xa_rt_act_emit_pool_exec_task_end_onto/1).

%% Publish a future's encoded result/error and terminal state (2=ok, 3=err), futex-wake all waiters, and restore caller TLS.
xa_rt_act_emit_pef_pub_onto(StateVal, Acc) ->
    xa_asm(Acc, mov_rm(8, 5, -56), mov_mr(8, 40, 0), mov_ri(9, StateVal), lock_xchg_mr(8, 0, 9), lea_rm(7, 8, 0), mov_ri(2, 2147483647), xa_rt_act_emit_futex_onto(129), xa_rt_act_rst_gs_list(xa_rt_act_catch_gs_list(), 5, -64, -8, 8), mov_rm(0, 5, -40), 'xa-rt-epi-onto').

%% Pack the task result or caught error into an image (fallback error string if the error value cannot be packed, a
%% null image if even that fails), store the output slot, and reset the scratch heap.
xa_rt_act_emit_pool_exec_task_end_onto(Acc) ->
    xa_asm(Acc, label("rt_pet_ok"), mov_rr(7, 0), call("rt_pool_enc_out"), jmp("rt_pet_store_fin"), label("rt_pet_catch"), mov_ri(1, 0), mov_gsr(200, 1), mov_gsr(224, 1), mov_mr(5, -56, 0), xa_rt_act_emit_catch_install_onto("rt_pet_catch2", -120), mov_rm(7, 5, -56), call("rt_xfer_pack"), cmp_ri(0, 0), jcc("ne", "rt_pet_c_store"), cmp_ri(2, 2), jcc("e", "rt_pet_catch2"), mov_ri(0, 7), mov_mr(5, -56, 0), call("rt_xfer_status_cstr"), call("rt_str_from_cstr"), mov_rr(7, 0), call("rt_xfer_pack"), jmp("rt_pet_c_store"), label("rt_pet_catch2"), mov_ri(0, 0), label("rt_pet_c_store"), or_ri(0, 3), label("rt_pet_store_fin"), mov_rm(8, 5, -72), mov_rm(10, 8, 40), mov_rm(9, 5, -80), mov_xr64(10, 9, 0), mov_ri(1, 0), mov_gsr(320, 1), mov_gsr(200, 1), mov_gsr(224, 1), mov_rgs(0, 65504), mov_gsr(504, 0), mov_rm(1, 5, -120), mov_gsr(208, 1), call("rt_pool_reset_scratch_heap"), 'xa-rt-epi-onto').

%% Emit rt_pool_exec_future: save catch TLS, then unpack the future's packed thunk closure (rt_xfer_unpack of block+32,
%% freed once taken) or rebuild a capture-free one from the block's code pointer and arity, and call it.
xa_rt_act_emit_pool_exec_fut_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_exec_future"), xa_rt_pro_with(5, 112), mov_mr(5, -56, 7), xa_rt_act_save_gs_list(xa_rt_act_catch_gs_list(), 5, -64, -8, 8), xa_rt_act_emit_catch_install_onto("rt_pef_catch", -72), mov_rm(8, 5, -56), mov_rm(7, 8, 32), cmp_ri(7, 0), jcc("e", "rt_pef_noenv"), call("rt_xfer_unpack"), mov_mr(5, -48, 0), mov_rm(8, 5, -56), mov_ri(7, 0), lock_xchg_mr(8, 32, 7), cmp_ri(7, 0), jcc("e", "rt_pef_call"), call("rt_msg_free"), jmp("rt_pef_call"), label("rt_pef_noenv"), mov_rm(8, 5, -56), mov_rm(7, 8, 8), mov_rm(6, 8, 16), mov_rm(2, 8, 24), mov_ri(1, 7), call("rt_alloc_clo"), mov_mr(5, -48, 0), fun xa_rt_act_emit_pool_exec_fut2_onto/1).

%% Invoke the reconstructed 0-arg future thunk (its closure is in the scanned slot -48).
xa_rt_act_emit_pool_exec_fut2_onto(Acc) ->
    xa_asm(Acc, label("rt_pef_call"), mov_ri(0, 7), mov_mr(5, -40, 0), mov_rm(7, 5, -48), mov_ri(6, 0), mov_rr(2, 4), call("rt_call_clo"), fun xa_rt_act_emit_pool_exec_fut_fin_onto/1).

%% Pack and publish a future's result (state 2) or caught error (state 3, fallback text or null image when the error
%% value cannot be packed), freeing any unconsumed env image on error.
xa_rt_act_emit_pool_exec_fut_fin_onto(Acc) ->
    xa_asm(Acc, mov_mr(5, -40, 0), mov_ri(0, 7), mov_mr(5, -48, 0), mov_rm(7, 5, -40), call("rt_pool_enc_out"), xa_rt_act_emit_pef_pub_onto(2), label("rt_pef_catch"), mov_mr(5, -40, 0), mov_ri(0, 7), mov_mr(5, -48, 0), mov_rm(8, 5, -56), mov_ri(7, 0), lock_xchg_mr(8, 32, 7), cmp_ri(7, 0), jcc("e", "rt_pef_c_noenv"), call("rt_msg_free"), label("rt_pef_c_noenv"), mov_ri(1, 0), mov_gsr(200, 1), mov_gsr(224, 1), xa_rt_act_emit_catch_install_onto("rt_pef_catch2", -72), mov_rm(7, 5, -40), call("rt_xfer_pack"), cmp_ri(0, 0), jcc("ne", "rt_pef_c_pub"), cmp_ri(2, 2), jcc("e", "rt_pef_catch2"), mov_ri(0, 7), mov_mr(5, -40, 0), call("rt_xfer_status_cstr"), call("rt_str_from_cstr"), mov_mr(5, -40, 0), mov_rr(7, 0), call("rt_xfer_pack"), jmp("rt_pef_c_pub"), label("rt_pef_catch2"), mov_ri(0, 0), label("rt_pef_c_pub"), or_ri(0, 3), xa_rt_act_emit_pef_pub_onto(3)).

%% Emit rt_pool_worker_entry: initialize a dedicated pool worker thread's TLS, 16 MiB heap, stack floor, and enter work loop.
xa_rt_act_emit_pool_worker_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_worker_entry"), mov_ri(5, 0), mov_ri(3, 7), mov_ri(14, 7), mov_ri(15, 7), push_i(0), xa_rt_pro_with(3, 64), mov_rrip(7, "rt_semi_size"), mov_ri(0, 16777216), cmp_rr(7, 0), jcc("be", "rt_pw_ssz"), mov_rr(7, 0), label("rt_pw_ssz"), mov_ri(6, 2), mov_ri(0, 1), lea_rip(1, "rt_next_local_id"), lock_xadd_mr(1, 0, 0), mov_rrip(2, "rt_node_id"), shl_ri(2, 32), mov_rr32(0, 0), or_rr(2, 0), call("rt_init_thread_tls"), fun xa_rt_act_emit_pw_floor_onto/1, mov_ri(0, 0), mov_mr(5, -40, 0), xa_rt_act_emit_load_pool_onto(8), mov_mr(5, -48, 8), fun xa_rt_act_emit_pool_worker_loop_onto/1).

%% Emit level-0 job claiming loop for pool workers, bumping completion count and futex-waking the coordinator when last.
xa_rt_act_emit_pool_worker_loop_onto(Acc) ->
    xa_asm(Acc, label("rt_pw_loop"), mov_rm(8, 5, -48), mov_rm(0, 8, 32), mov_mr(5, -56, 0), mov_rm(10, 8, 2144), mov_rm(11, 5, -40), cmp_rr(10, 11), jcc("e", "rt_pw_chk_nest"), mov_mr(5, -40, 10), mov_rm(9, 8, 24), cmp_ri(9, 0), jcc("e", "rt_pw_l0_done"), mov_mr(5, -64, 9), label("rt_pw_l0_steal"), mov_rm(8, 5, -64), mov_ri(0, 1), lock_xadd_mr(8, 16, 0), mov_rm(9, 8, 8), cmp_rr(0, 9), jcc("ae", "rt_pw_l0_done"), mov_rr(7, 8), mov_rr(6, 0), call("rt_pool_exec_task"), jmp("rt_pw_l0_steal"), label("rt_pw_l0_done"), mov_rm(8, 5, -48), mov_ri(0, 1), lock_xadd_mr(8, 48, 0), add_ri(0, 1), mov_rm(9, 8, 16), cmp_rr(0, 9), jcc("b", "rt_pw_loop"), lea_rm(7, 8, 48), mov_ri(2, 2147483647), xa_rt_act_emit_futex_onto(129), jmp("rt_pw_loop"), fun xa_rt_act_emit_pool_worker_nest_onto/1).

%% Emit level-1 nested par-run helper loop so idle workers assist nested parallel jobs while tracking active helpers.
xa_rt_act_emit_pool_worker_nest_onto(Acc) ->
    xa_asm(Acc, label("rt_pw_chk_nest"), mov_rm(8, 5, -48), mov_rm(9, 8, 2184), cmp_ri(9, 0), jcc("e", "rt_pw_chk_fut"), mov_ri(0, 1), lock_xadd_mr(8, 2200, 0), mov_rm(9, 8, 2184), cmp_ri(9, 0), jcc("e", "rt_pw_nest_unhelp"), mov_mr(5, -64, 9), label("rt_pw_l1_steal"), mov_rm(8, 5, -64), mov_ri(0, 1), lock_xadd_mr(8, 16, 0), mov_rm(9, 8, 8), cmp_rr(0, 9), jcc("ae", "rt_pw_nest_unhelp"), mov_rr(7, 8), mov_rr(6, 0), call("rt_pool_exec_task"), mov_rm(8, 5, -48), mov_rm(9, 5, -64), mov_ri(0, 1), lock_xadd_mr(8, 2192, 0), add_ri(0, 1), mov_rm(10, 9, 8), cmp_rr(0, 10), jcc("b", "rt_pw_l1_steal"), lea_rm(7, 8, 2192), mov_ri(2, 2147483647), xa_rt_act_emit_futex_onto(129), jmp("rt_pw_l1_steal"), fun xa_rt_act_emit_pool_worker_unhelp_onto/1).

%% Decrement active level-1 helper count and futex-wake the nested coordinator once the last helper exits.
xa_rt_act_emit_pool_worker_unhelp_onto(Acc) ->
    xa_asm(Acc, label("rt_pw_nest_unhelp"), mov_rm(8, 5, -48), mov_ri(0, -1), lock_xadd_mr(8, 2200, 0), cmp_ri(0, 1), jcc("ne", "rt_pw_loop"), lea_rm(7, 8, 2200), mov_ri(2, 2147483647), xa_rt_act_emit_futex_onto(129), jmp("rt_pw_loop"), fun xa_rt_act_emit_pool_worker_fut_onto/1).

%% Check the 256-slot future ring buffer under spinlock when no level-0 or level-1 batch jobs are active.
xa_rt_act_emit_pool_worker_fut_onto(Acc) ->
    xa_asm(Acc, label("rt_pw_chk_fut"), mov_rm(8, 5, -48), mov_rm(9, 8, 2528), cmp_ri(9, 0), jcc("e", "rt_pw_sleep"), mov_rm(10, 8, 2536), mov_rm(11, 8, 2544), cmp_rr(10, 11), jcc("e", "rt_pw_sleep"), lea_rm(7, 8, 2552), call("rt_act_spin_lock"), mov_rm(8, 5, -48), mov_rm(9, 8, 2528), mov_rm(10, 8, 2536), mov_rm(11, 8, 2544), cmp_rr(10, 11), jcc("ne", "rt_pw_fut_pop"), lea_rm(7, 8, 2552), call("rt_act_spin_unlock"), jmp("rt_pw_sleep"), fun xa_rt_act_emit_pool_worker_fut2_onto/1).

%% Pop and CAS-claim (0->1) a queued future, execute it, reset scratch heap, drop ring ref, or futex-sleep when idle.
xa_rt_act_emit_pool_worker_fut2_onto(Acc) ->
    xa_asm(Acc, label("rt_pw_fut_pop"), mov_rr(1, 10), and_ri(1, 255), mov_rx64(2, 9, 1), add_ri(10, 1), mov_mr(8, 2536, 10), mov_mr(5, -64, 2), lea_rm(7, 8, 2552), call("rt_act_spin_unlock"), mov_rm(7, 5, -64), cmp_ri(7, 0), jcc("e", "rt_pw_loop"), mov_ri(0, 0), mov_ri(9, 1), lock_cmpxchg_mr(7, 0, 9), jcc("ne", "rt_pw_fut_lost"), call("rt_pool_exec_future"), call("rt_pool_reset_scratch_heap"), label("rt_pw_fut_lost"), mov_rm(7, 5, -64), call("rt_fut_unref"), jmp("rt_pw_loop"), label("rt_pw_sleep"), mov_rm(8, 5, -48), lea_rm(7, 8, 32), mov_rm(2, 5, -56), xa_rt_act_emit_futex_onto(128), jmp("rt_pw_loop"), fun xa_rt_act_emit_pool_run_l0_onto/1).

%% Emit rt_pool_run_l0: switch caller to scratch heap, publish level-0 job, bump generation, and futex-wake pool workers.
xa_rt_act_emit_pool_run_l0_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_run_l0"), xa_rt_pro_with(3, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), xa_rt_act_emit_load_pool_onto(8), mov_mr(5, -56, 8), mov_rr(7, 6), call("rt_pool_enter_steal"), mov_rm(8, 5, -56), mov_rm(9, 5, -40), mov_ri(0, 0), mov_mr(8, 48, 0), mov_mr(8, 24, 9), mov_ri(0, 1), lock_xadd_mr(8, 2144, 0), mov_ri(0, 1), lock_xadd_mr(8, 32, 0), lea_rm(7, 8, 32), mov_rm(2, 8, 16), xa_rt_act_emit_futex_onto(129), fun xa_rt_act_emit_pool_run_l0_steal_onto/1).

%% Have the caller thread steal level-0 tasks alongside workers, futex-wait for all workers to finish, and restore caller heap.
xa_rt_act_emit_pool_run_l0_steal_onto(Acc) ->
    xa_asm(Acc, label("rt_prl_steal"), mov_rm(8, 5, -40), mov_ri(0, 1), lock_xadd_mr(8, 16, 0), mov_rm(9, 8, 8), cmp_rr(0, 9), jcc("ae", "rt_prl_wait"), mov_rr(7, 8), mov_rr(6, 0), call("rt_pool_exec_task"), jmp("rt_prl_steal"), label("rt_prl_wait"), mov_rm(8, 5, -56), mov_rm(2, 8, 48), mov_rm(9, 8, 16), cmp_rr(2, 9), jcc("ae", "rt_prl_done"), lea_rm(7, 8, 48), xa_rt_act_emit_futex_onto(128), jmp("rt_prl_wait"), label("rt_prl_done"), mov_rm(8, 5, -56), mov_ri(0, 0), mov_mr(8, 24, 0), mov_rm(7, 5, -48), call("rt_pool_exit_steal"), 'xa-rt-epi-onto').

%% Emit rt_b_pmap: validate closure and proper list, fast-path 0/1 elements, or dispatch to thread pool / sequential fallback.
xa_rt_act_emit_pmap_onto(Acc) ->
    xa_asm(Acc, xa_rt_act_emit_sb_nospawn_onto("rt_b_pmap"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 4), jcc("ne", "rt_act_err_not_fn"), cmp_ri(6, 7), jcc("e", "rt_act_ret_nil"), mov_rr(8, 6), mov_ri(9, 0), label("rt_pmap_cnt"), cmp_ri(8, 7), jcc("e", "rt_pmap_cnt_done"), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_err_pair"), add_ri(9, 1), mov_rm(8, 8, 15), jmp("rt_pmap_cnt"), label("rt_pmap_cnt_done"), xa_rt_pro_with(7, 400), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -72, 9), cmp_ri(9, 1), jcc("ne", "rt_pmap_try_pool"), mov_rm(8, 5, -48), mov_rm(0, 8, 7), mov_mr(5, -64, 0), mov_rm(7, 5, -40), mov_ri(6, 1), lea_rm(2, 5, -64), call("rt_call_clo_task"), mov_rr(7, 0), mov_ri(6, 7), call("rt_b_cons"), 'xa-rt-epi-onto', fun xa_rt_act_emit_pmap_pool_onto/1).

%% Acquire level-0 pool lock, stage list elements into job inputs, and fall back to sequential execution if busy or inside pool.
xa_rt_act_emit_pmap_pool_onto(Acc) ->
    xa_asm(Acc, label("rt_pmap_try_pool"), mov_rgs(0, 272), cmp_ri(0, 2), jcc("e", "rt_pmap_seq"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xa_rt_act_emit_load_pool_onto(8), xa_rt_act_emit_pool_trylock_onto(40, 9, 4, "rt_pmap_seq"), mov_ri(7, 0), mov_rm(6, 5, -72), call("rt_pool_prep_job"), mov_mr(5, -80, 0), mov_rm(8, 5, -40), mov_mr(0, 56, 8), mov_rm(8, 5, -48), mov_rm(10, 0, 32), mov_ri(9, 0), label("rt_pmap_fill"), mov_rm(11, 5, -72), cmp_rr(9, 11), jcc("ae", "rt_pmap_fill_done"), mov_rm(1, 8, 7), mov_xr64(10, 9, 1), mov_rm(8, 8, 15), add_ri(9, 1), jmp("rt_pmap_fill"), fun xa_rt_act_emit_pmap_tail2_onto/1).

%% Run level-0 pmap job, re-raise lowest-index task trap if any, and decode outputs back into a proper result list.
xa_rt_act_emit_pmap_tail2_onto(Acc) ->
    xa_asm(Acc, label("rt_pmap_fill_done"), mov_rm(7, 5, -80), lea_rm(6, 5, -464), call("rt_pool_run_l0"), mov_rm(2, 5, -80), mov_rm(7, 2, 40), mov_rm(6, 5, -72), mov_rm(1, 2, 48), mov_mr(5, -88, 1), xa_rt_act_emit_load_pool_onto(8), lea_rm(8, 8, 40), call("rt_pool_check_traps"), mov_ri(0, 7), mov_mr(5, -56, 0), mov_rm(0, 5, -72), mov_mr(5, -96, 0), label("rt_pmap_dec_loop"), mov_rm(8, 5, -96), cmp_ri(8, 0), jcc("le", "rt_pmap_dec_done"), sub_ri(8, 1), mov_mr(5, -96, 8), mov_rm(10, 5, -80), mov_rm(10, 10, 40), mov_rx64(7, 10, 8), call("rt_pool_dec_out"), mov_rr(7, 0), mov_rm(6, 5, -56), call("rt_b_cons"), mov_mr(5, -56, 0), jmp("rt_pmap_dec_loop"), fun xa_rt_act_emit_pmap_tail_fin_onto/1).

%% Unmap dynamic pmap job buffer if used, release level-0 pool lock, and return the mapped list.
xa_rt_act_emit_pmap_tail_fin_onto(Acc) ->
    xa_asm(Acc, label("rt_pmap_dec_done"), mov_rm(6, 5, -88), cmp_ri(6, 0), jcc("e", "rt_pmap_unlk"), mov_rm(7, 5, -80), mov_ri(0, 11), syscall(), label("rt_pmap_unlk"), xa_rt_act_emit_load_pool_onto(8), mov_ri(0, 0), mov_mr(8, 40, 0), xa_rt_act_emit_gs432_mask_onto(0, -5), mov_rm(0, 5, -56), 'xa-rt-epi-onto', fun xa_rt_act_emit_pmap_seq_onto/1).

%% Emit sequential pmap fallback and rt_call_clo_task (pushes catch-return barrier when running task inline on caller).
xa_rt_act_emit_pmap_seq_onto(Acc) ->
    xa_asm(Acc, label("rt_pmap_seq"), mov_ri(0, 7), mov_mr(5, -56, 0), label("rt_pmap_seq_loop"), mov_rm(8, 5, -48), cmp_ri(8, 7), jcc("e", "rt_pmap_seq_rev"), call("rt_sandbox_tick"), mov_rm(0, 8, 7), mov_rm(9, 8, 15), mov_mr(5, -48, 9), mov_mr(5, -64, 0), mov_rm(7, 5, -40), mov_ri(6, 1), lea_rm(2, 5, -64), call("rt_call_clo_task"), mov_rr(7, 0), mov_rm(6, 5, -56), call("rt_b_cons"), mov_mr(5, -56, 0), jmp("rt_pmap_seq_loop"), label("rt_pmap_seq_rev"), mov_ri(0, 7), mov_mr(5, -64, 0), label("rt_pmap_seq_rloop"), mov_rm(8, 5, -56), cmp_ri(8, 7), jcc("e", "rt_pmap_seq_done"), mov_rm(7, 8, 7), mov_rm(9, 8, 15), mov_mr(5, -56, 9), mov_rm(6, 5, -64), call("rt_b_cons"), mov_mr(5, -64, 0), jmp("rt_pmap_seq_rloop"), label("rt_pmap_seq_done"), mov_rm(0, 5, -64), 'xa-rt-epi-onto', label("rt_call_clo_task"), mov_rgs(8, 208), cmp_ri(8, 0), jcc("e", "rt_call_clo"), push(5), push(8), call("rt_catch_barrier_task"), call("rt_call_clo"), pop(8), mov_gsr(208, 8), pop(5), ret()).

%% Emit rt_b_pmap_vec: validate closure and vector, routing >=4 elements outside sandbox/pool to small or chunked pool jobs.
xa_rt_act_emit_pmap_vec_onto(Acc) ->
    xa_asm(Acc, label("rt_b_pmap_vec"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 4), jcc("ne", "rt_act_err_not_fn"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_type"), mov_rm(0, 6, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("ne", "rt_err_type"), mov_rm(9, 6, 3), cmp_ri(9, 0), jcc("ne", "rt_pv_go"), mov_ri(7, 0), jmp("rt_pool_alloc_vec_nil"), label("rt_pv_go"), xa_rt_pro_with(7, 432), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -72, 9), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_pv_seq"), mov_rgs(0, 272), cmp_ri(0, 2), jcc("e", "rt_pv_seq"), cmp_ri(9, 4), jcc("l", "rt_pv_seq"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xa_rt_act_emit_load_pool_onto(8), xa_rt_act_emit_pool_trylock_onto(40, 9, 4, "rt_pv_seq"), mov_rm(9, 5, -72), cmp_ri(9, 126), jcc("a", "rt_pv_chunked"), fun xa_rt_act_emit_pmap_vec_small_onto/1).

%% Run per-element level-0 pool job for vectors of 4..126 elements and allocate the output vector.
xa_rt_act_emit_pmap_vec_small_onto(Acc) ->
    xa_asm(Acc, mov_ri(7, 0), mov_rm(6, 5, -72), call("rt_pool_prep_job"), mov_mr(5, -80, 0), mov_rm(8, 5, -40), mov_mr(0, 56, 8), mov_rm(8, 5, -48), lea_rm(8, 8, 11), mov_rm(10, 0, 32), mov_rm(11, 5, -72), mov_ri(9, 0), label("rt_pvs_fill"), cmp_rr(9, 11), jcc("ae", "rt_pvs_run"), mov_rx64(1, 8, 9), mov_xr64(10, 9, 1), add_ri(9, 1), jmp("rt_pvs_fill"), label("rt_pvs_run"), mov_rm(7, 5, -80), lea_rm(6, 5, -496), call("rt_pool_run_l0"), mov_rm(2, 5, -80), mov_rm(7, 2, 40), mov_rm(6, 5, -72), mov_ri(1, 0), xa_rt_act_emit_load_pool_onto(8), lea_rm(8, 8, 40), call("rt_pool_check_traps"), mov_rm(7, 5, -72), call("rt_pool_alloc_vec_nil"), mov_mr(5, -56, 0), mov_ri(0, 0), mov_mr(5, -112, 0), fun xa_rt_act_emit_pmap_vec_small_dec_onto/1).

%% Decode per-element pmap-vec outputs into the result vector via write barriers and release the level-0 lock.
xa_rt_act_emit_pmap_vec_small_dec_onto(Acc) ->
    xa_asm(Acc, label("rt_pvs_decl"), mov_rm(9, 5, -112), mov_rm(6, 5, -72), cmp_rr(9, 6), jcc("ae", "rt_pv_ret_unlk"), mov_rm(10, 5, -80), mov_rm(10, 10, 40), mov_rx64(7, 10, 9), call("rt_pool_dec_out"), mov_rr(6, 0), mov_rm(8, 5, -56), lea_rm(7, 8, 11), mov_rm(9, 5, -112), shl_ri(9, 3), add_rr(7, 9), call("rt_rem_slot"), mov_rm(9, 5, -112), add_ri(9, 1), mov_mr(5, -112, 9), jmp("rt_pvs_decl"), label("rt_pv_ret_unlk"), xa_rt_act_emit_load_pool_onto(8), mov_ri(0, 0), mov_mr(8, 40, 0), xa_rt_act_emit_gs432_mask_onto(0, -5), mov_rm(0, 5, -56), 'xa-rt-epi-onto', fun xa_rt_act_emit_pmap_vec_chunked_onto/1).

%% Split vectors >126 elements into 2*(workers+1) kind-3 chunks so per-element serialization overhead is amortized.
xa_rt_act_emit_pmap_vec_chunked_onto(Acc) ->
    xa_asm(Acc, label("rt_pv_chunked"), xa_rt_act_emit_load_pool_onto(8), mov_rm(6, 8, 16), add_ri(6, 1), shl_ri(6, 1), mov_mr(5, -88, 6), mov_ri(7, 3), call("rt_pool_prep_job"), mov_mr(5, -80, 0), mov_rm(8, 5, -40), mov_mr(0, 56, 8), mov_rm(8, 5, -48), mov_mr(0, 24, 8), mov_rm(8, 0, 32), mov_rm(9, 5, -72), mov_rm(10, 5, -88), xa_rt_act_emit_chunk_bounds_onto("rt_pv"), mov_rm(7, 5, -80), lea_rm(6, 5, -496), call("rt_pool_run_l0"), mov_rm(2, 5, -80), mov_rm(7, 2, 40), mov_rm(6, 5, -88), mov_ri(1, 0), xa_rt_act_emit_load_pool_onto(8), lea_rm(8, 8, 40), call("rt_pool_check_traps"), mov_rm(7, 5, -72), call("rt_pool_alloc_vec_nil"), mov_mr(5, -56, 0), mov_ri(0, 0), mov_mr(5, -96, 0), mov_mr(5, -112, 0), fun xa_rt_act_emit_pmap_vec_chunk_dec_onto/1).

%% Decode each kind-3 chunk result vector and copy its elements sequentially into the final output vector.
xa_rt_act_emit_pmap_vec_chunk_dec_onto(Acc) ->
    xa_asm(Acc, label("rt_pvc_cloop"), mov_rm(9, 5, -112), mov_rm(6, 5, -88), cmp_rr(9, 6), jcc("ae", "rt_pv_ret_unlk"), mov_rm(10, 5, -80), mov_rm(10, 10, 40), mov_rx64(7, 10, 9), call("rt_pool_dec_out"), mov_mr(5, -64, 0), mov_rm(1, 0, 3), mov_mr(5, -104, 1), mov_ri(0, 0), mov_mr(5, -120, 0), label("rt_pvc_iloop"), mov_rm(9, 5, -120), mov_rm(1, 5, -104), cmp_rr(9, 1), jcc("ae", "rt_pvc_idone"), mov_rm(8, 5, -64), lea_rm(8, 8, 11), mov_rx64(6, 8, 9), mov_rm(10, 5, -56), lea_rm(7, 10, 11), mov_rm(2, 5, -96), add_rr(2, 9), shl_ri(2, 3), add_rr(7, 2), call("rt_rem_slot"), mov_rm(9, 5, -120), add_ri(9, 1), mov_mr(5, -120, 9), jmp("rt_pvc_iloop"), fun xa_rt_act_emit_pmap_vec_seq_onto/1).

%% Advance chunk write offset and emit the sequential pmap-vec fallback loop.
xa_rt_act_emit_pmap_vec_seq_onto(Acc) ->
    xa_asm(Acc, label("rt_pvc_idone"), mov_rm(1, 5, -96), mov_rm(2, 5, -104), add_rr(1, 2), mov_mr(5, -96, 1), mov_rm(9, 5, -112), add_ri(9, 1), mov_mr(5, -112, 9), jmp("rt_pvc_cloop"), label("rt_pv_seq"), mov_rm(7, 5, -72), call("rt_pool_alloc_vec_nil"), mov_mr(5, -56, 0), mov_ri(0, 0), mov_mr(5, -112, 0), label("rt_pvs_seq_loop"), mov_rm(9, 5, -112), mov_rm(6, 5, -72), cmp_rr(9, 6), jcc("ae", "rt_pvs_seq_done"), call("rt_sandbox_tick"), mov_rm(8, 5, -48), lea_rm(8, 8, 11), mov_rx64(0, 8, 9), mov_mr(5, -64, 0), mov_rm(7, 5, -40), mov_ri(6, 1), lea_rm(2, 5, -64), call("rt_call_clo_task"), mov_rr(6, 0), mov_rm(8, 5, -56), lea_rm(7, 8, 11), mov_rm(9, 5, -112), shl_ri(9, 3), add_rr(7, 9), call("rt_rem_slot"), mov_rm(9, 5, -112), add_ri(9, 1), mov_mr(5, -112, 9), jmp("rt_pvs_seq_loop"), label("rt_pvs_seq_done"), mov_rm(0, 5, -56), 'xa-rt-epi-onto').

%% Emit rt_b_pfold: validate map/combine closures and dispatch empty or cons-list inputs.
xa_rt_act_emit_pfold_onto(Acc) ->
    xa_asm(Acc, label("rt_b_pfold"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 4), jcc("ne", "rt_act_err_not_fn"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 4), jcc("ne", "rt_act_err_not_fn"), cmp_ri(1, 7), jcc("ne", "rt_pf_chk_pair"), mov_rr(0, 2), ret(), label("rt_pf_chk_pair"), mov_rr(0, 1), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_pf_chk_str"), mov_rr(8, 1), mov_ri(9, 0), label("rt_pf_lcnt"), cmp_ri(8, 7), jcc("e", "rt_pf_lcnt_ok"), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_err_pair"), add_ri(9, 1), mov_rm(8, 8, 15), jmp("rt_pf_lcnt"), label("rt_pf_lcnt_ok"), mov_ri(10, 1), jmp("rt_pf_have_len"), fun xa_rt_act_emit_pfold_prep_onto/1).

%% Validate tag-5 collection inputs (vec, i64/f64/f32/i32/u8 vectors) for pfold and short-circuit empty collections.
xa_rt_act_emit_pfold_prep_onto(Acc) ->
    xa_asm(Acc, label("rt_pf_chk_str"), label("rt_pf_chk_t5"), cmp_ri(0, 5), jcc("ne", "rt_err_type"), mov_rm(0, 1, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("e", "rt_pf_t5_ok"), cmp_ri(0, 136), jcc("e", "rt_pf_t5_ok"), cmp_ri(0, 56), jcc("e", "rt_pf_t5_ok"), cmp_ri(0, 88), jcc("e", "rt_pf_t5_ok"), cmp_ri(0, 184), jcc("e", "rt_pf_t5_ok"), cmp_ri(0, 248), jcc("ne", "rt_err_type"), label("rt_pf_t5_ok"), mov_rm(9, 1, 3), mov_ri(10, 0), label("rt_pf_have_len"), cmp_ri(9, 0), jcc("ne", "rt_pf_go"), mov_rr(0, 2), ret(), fun xa_rt_act_emit_pfold_body_onto/1).

%% Choose chunk count K = clamp(len/32, 1, 4096) and dispatch pfold to pool (converting lists to vecs) or sequential chunks.
xa_rt_act_emit_pfold_body_onto(Acc) ->
    xa_asm(Acc, label("rt_pf_go"), xa_rt_pro_with(11, 432), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 2), mov_mr(5, -64, 1), mov_mr(5, -104, 9), mov_mr(5, -152, 10), mov_rr(0, 9), shr_ri(0, 5), cmp_ri(0, 1), jcc("ae", "rt_pf_k1"), mov_ri(0, 1), label("rt_pf_k1"), cmp_ri(0, 4096), jcc("be", "rt_pf_k2"), mov_ri(0, 4096), label("rt_pf_k2"), mov_mr(5, -112, 0), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_pf_seq"), mov_rgs(0, 272), cmp_ri(0, 2), jcc("e", "rt_pf_seq"), mov_rm(0, 5, -112), cmp_ri(0, 2), jcc("l", "rt_pf_seq"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xa_rt_act_emit_load_pool_onto(8), xa_rt_act_emit_pool_trylock_onto(40, 9, 4, "rt_pf_seq"), mov_rm(1, 5, -152), cmp_ri(1, 0), jcc("e", "rt_pf_mkjob"), mov_rm(7, 5, -104), call("rt_pool_alloc_vec_nil"), mov_mr(5, -72, 0), mov_ri(0, 0), mov_mr(5, -128, 0), fun xa_rt_act_emit_pfold_l2v_onto/1).

%% Materialize a cons list into an indexed vector so parallel pfold chunks can read disjoint ranges without locking.
xa_rt_act_emit_pfold_l2v_onto(Acc) ->
    xa_asm(Acc, label("rt_pf_l2v"), mov_rm(9, 5, -128), mov_rm(1, 5, -104), cmp_rr(9, 1), jcc("ae", "rt_pf_l2v_done"), mov_rm(8, 5, -64), mov_rm(6, 8, 7), mov_rm(10, 8, 15), mov_mr(5, -64, 10), mov_rm(7, 5, -72), lea_rm(7, 7, 11), shl_ri(9, 3), add_rr(7, 9), call("rt_rem_slot"), mov_rm(9, 5, -128), add_ri(9, 1), mov_mr(5, -128, 9), jmp("rt_pf_l2v"), label("rt_pf_l2v_done"), mov_rm(0, 5, -72), mov_mr(5, -64, 0), mov_ri(0, 7), mov_mr(5, -72, 0), mov_ri(0, 0), mov_mr(5, -152, 0), fun xa_rt_act_emit_pfold_par_onto/1).

%% Configure a kind-4 chunked pfold job (passing collection, combine, identity, and map closure) and execute on level-0 pool.
xa_rt_act_emit_pfold_par_onto(Acc) ->
    xa_asm(Acc, label("rt_pf_mkjob"), xa_rt_act_emit_load_pool_onto(8), mov_rm(6, 5, -112), mov_ri(7, 4), call("rt_pool_prep_job"), mov_mr(5, -120, 0), mov_rm(1, 5, -64), mov_mr(5, -144, 1), mov_rm(1, 5, -48), mov_mr(5, -136, 1), mov_rm(1, 5, -56), mov_mr(5, -128, 1), lea_rm(2, 5, -144), mov_mr(0, 24, 2), mov_rm(1, 5, -40), mov_mr(0, 56, 1), mov_rm(8, 0, 32), mov_rm(9, 5, -104), mov_rm(10, 5, -112), xa_rt_act_emit_chunk_bounds_onto("rt_pf"), mov_rm(7, 5, -120), lea_rm(6, 5, -528), call("rt_pool_run_l0"), fun xa_rt_act_emit_pfold_combine_onto/1).

%% Record the first trapped chunk index, decode the partial results of the chunks before it into a temporary vector,
%% free the unread results after it and keep its packed error (raised only when the combine reaches it, like the
%% sequential fold; rt_pf_unlk unpacks it once the job is released).
xa_rt_act_emit_pfold_combine_onto(Acc) ->
    xa_asm(Acc, mov_rm(2, 5, -120), mov_rm(7, 2, 40), mov_rm(6, 5, -112), mov_rm(1, 2, 48), mov_mr(5, -152, 1), mov_ri(9, 0), label("rt_pf_ftscan"), cmp_rr(9, 6), jcc("ae", "rt_pf_ftdone"), mov_rx64(10, 7, 9), and_ri(10, 7), cmp_ri(10, 3), jcc("e", "rt_pf_ftdone"), add_ri(9, 1), jmp("rt_pf_ftscan"), label("rt_pf_ftdone"), mov_mr(5, -136, 9), mov_rm(7, 5, -112), call("rt_pool_alloc_vec_nil"), mov_mr(5, -72, 0), mov_ri(0, 0), mov_mr(5, -128, 0), label("rt_pf_decl"), mov_rm(9, 5, -128), mov_rm(6, 5, -112), cmp_rr(9, 6), jcc("ae", "rt_pf_unlk"), mov_rm(10, 5, -120), mov_rm(10, 10, 40), mov_rx64(7, 10, 9), mov_rm(0, 5, -136), cmp_rr(9, 0), jcc("e", "rt_pf_dkeep"), jcc("a", "rt_pf_dskip"), call("rt_pool_dec_out"), mov_rr(6, 0), mov_rm(8, 5, -72), lea_rm(7, 8, 11), mov_rm(9, 5, -128), shl_ri(9, 3), add_rr(7, 9), call("rt_rem_slot"), jmp("rt_pf_dnext"), label("rt_pf_dkeep"), mov_mr(5, -144, 7), jmp("rt_pf_dnext"), label("rt_pf_dskip"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 1), jcc("e", "rt_pf_dfree"), cmp_ri(0, 3), jcc("ne", "rt_pf_dnext"), label("rt_pf_dfree"), and_ri(7, -8), call("rt_msg_free"), label("rt_pf_dnext"), mov_rm(9, 5, -128), add_ri(9, 1), mov_mr(5, -128, 9), jmp("rt_pf_decl"), fun xa_rt_act_emit_pfold_combine2_onto/1).

%% Release pool lock, left-combine chunk partials in deterministic order via combine closure, or re-raise first chunk trap.
xa_rt_act_emit_pfold_combine2_onto(Acc) ->
    xa_asm(Acc, label("rt_pf_unlk"), mov_rm(6, 5, -152), cmp_ri(6, 0), jcc("e", "rt_pf_nomun"), mov_rm(7, 5, -120), mov_ri(0, 11), syscall(), label("rt_pf_nomun"), xa_rt_act_emit_load_pool_onto(8), mov_ri(0, 0), mov_mr(8, 40, 0), xa_rt_act_emit_gs432_mask_onto(0, -5), mov_ri(0, 0), mov_mr(5, -152, 0), mov_rm(0, 5, -136), mov_rm(6, 5, -112), cmp_rr(0, 6), jcc("ae", "rt_pf_noerr"), mov_rm(7, 5, -144), mov_rr(0, 7), and_ri(0, -8), cmp_ri(0, 0), jcc("e", "rt_pf_noerr"), mov_rgs(1, 320), cmp_ri(1, 2), jcc("e", "rt_pf_uplain"), xa_rt_act_save_gs_list(xa_rt_act_catch_gs_list(), 5, -440, -8, 8), xa_rt_act_emit_catch_install_onto("rt_pf_ucatch", -448), mov_rm(7, 5, -144), mov_rr(0, 7), and_ri(0, -8), mov_gsr(69656, 0), call("rt_pool_dec_out"), mov_mr(5, -40, 0), mov_ri(0, 0), mov_gsr(69656, 0), jmp("rt_pf_urst"), label("rt_pf_ucatch"), mov_ri(0, 1), mov_mr(5, -152, 0), label("rt_pf_urst"), xa_rt_act_rst_gs_list(xa_rt_act_catch_gs_list(), 5, -440, -8, 8), jmp("rt_pf_noerr"), label("rt_pf_uplain"), mov_gsr(69656, 0), call("rt_pool_dec_out"), mov_mr(5, -40, 0), mov_ri(0, 0), mov_gsr(69656, 0), label("rt_pf_noerr"), mov_rm(8, 5, -72), lea_rm(8, 8, 11), mov_rm(0, 8, 0), mov_mr(5, -56, 0), mov_rm(0, 5, -136), cmp_ri(0, 0), jcc("ne", "rt_pf_cmb1"), mov_ri(9, 0), jmp("rt_pf_raise"), label("rt_pf_cmb1"), mov_ri(0, 1), mov_mr(5, -128, 0), label("rt_pf_cmbl"), mov_rm(9, 5, -128), mov_rm(6, 5, -112), cmp_rr(9, 6), jcc("ae", "rt_pf_ret"), mov_rm(0, 5, -136), cmp_rr(9, 0), jcc("e", "rt_pf_raise"), mov_rm(0, 5, -56), mov_mr(5, -96, 0), mov_rm(8, 5, -72), lea_rm(8, 8, 11), mov_rx64(1, 8, 9), mov_mr(5, -88, 1), mov_rm(7, 5, -48), mov_ri(6, 2), lea_rm(2, 5, -96), call("rt_call_clo_task"), mov_mr(5, -56, 0), mov_rm(9, 5, -128), add_ri(9, 1), mov_mr(5, -128, 9), jmp("rt_pf_cmbl"), label("rt_pf_ret"), mov_rm(0, 5, -56), 'xa-rt-epi-onto', label("rt_pf_raise"), mov_rm(0, 5, -152), cmp_ri(0, 0), jcc("ne", "rt_pf_raise_oom"), mov_rm(0, 5, -144), and_ri(0, -8), cmp_ri(0, 0), jcc("ne", "rt_pf_raise2"), label("rt_pf_raise_oom"), call("rt_gc_oom"), label("rt_pf_raise2"), mov_rm(0, 5, -40), mov_mr(5, -80, 0), mov_ri(7, 1), lea_rm(6, 5, -80), call("rt_b_error"), fun xa_rt_act_emit_pfold_seq_onto/1).

%% Emit sequential pfold matching the exact K-chunk associative reduction order of parallel pfold.
xa_rt_act_emit_pfold_seq_onto(Acc) ->
    xa_asm(Acc, label("rt_pf_seq"), mov_ri(0, 0), mov_mr(5, -120, 0), mov_mr(5, -128, 0), label("rt_pf_schunk"), mov_rm(0, 5, -120), add_ri(0, 1), mov_rm(9, 5, -104), mov_ri(2, 0), mul_r(9), mov_rm(10, 5, -112), div_r(10), mov_mr(5, -136, 0), mov_rm(0, 5, -56), mov_mr(5, -72, 0), label("rt_pf_sloop"), mov_rm(9, 5, -128), mov_rm(6, 5, -136), cmp_rr(9, 6), jcc("ae", "rt_pf_sdone"), call("rt_sandbox_tick"), mov_rm(9, 5, -128), mov_rm(1, 5, -152), cmp_ri(1, 0), jcc("e", "rt_pf_sarr"), mov_rm(8, 5, -64), mov_rm(0, 8, 7), mov_rm(10, 8, 15), mov_mr(5, -64, 10), jmp("rt_pf_selem"), label("rt_pf_sarr"), mov_rm(7, 5, -64), mov_rr(6, 9), call("rt_pool_coll_elem"), label("rt_pf_selem"), mov_mr(5, -96, 0), mov_rm(7, 5, -40), mov_ri(6, 1), lea_rm(2, 5, -96), call("rt_call_clo_task"), mov_mr(5, -88, 0), mov_rm(0, 5, -72), mov_mr(5, -96, 0), mov_rm(7, 5, -48), mov_ri(6, 2), lea_rm(2, 5, -96), call("rt_call_clo_task"), mov_mr(5, -72, 0), mov_rm(9, 5, -128), add_ri(9, 1), mov_mr(5, -128, 9), jmp("rt_pf_sloop"), label("rt_pf_sdone"), mov_rm(0, 5, -120), cmp_ri(0, 0), jcc("ne", "rt_pf_scomb"), mov_rm(0, 5, -72), mov_mr(5, -80, 0), jmp("rt_pf_snext"), label("rt_pf_scomb"), mov_rm(0, 5, -80), mov_mr(5, -96, 0), mov_rm(0, 5, -72), mov_mr(5, -88, 0), mov_rm(7, 5, -48), mov_ri(6, 2), lea_rm(2, 5, -96), call("rt_call_clo_task"), mov_mr(5, -80, 0), label("rt_pf_snext"), mov_rm(0, 5, -120), add_ri(0, 1), mov_mr(5, -120, 0), mov_rm(6, 5, -112), cmp_rr(0, 6), jcc("b", "rt_pf_schunk"), mov_rm(0, 5, -80), 'xa-rt-epi-onto').

%% Emit rt_b_par_run: validate vector of 0-arg thunks and short-circuit empty vectors.
xa_rt_act_emit_par_run_onto(Acc) ->
    xa_asm(Acc, label("rt_b_par_run"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_type"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("ne", "rt_err_type"), mov_rm(9, 7, 3), lea_rm(8, 7, 11), mov_ri(1, 0), label("rt_pr_vchk"), cmp_rr(1, 9), jcc("ae", "rt_pr_vok"), mov_rx64(0, 8, 1), and_ri(0, 7), cmp_ri(0, 4), jcc("ne", "rt_act_err_not_fn"), add_ri(1, 1), jmp("rt_pr_vchk"), label("rt_pr_vok"), cmp_ri(9, 0), jcc("ne", "rt_pr_go"), mov_ri(7, 0), jmp("rt_pool_alloc_vec_nil"), fun xa_rt_act_emit_par_run_disp_onto/1).

%% Dispatch par-run to sequential (sandbox/<=1 thunk), level-1 nested pool (from inside worker), or level-0 pool.
xa_rt_act_emit_par_run_disp_onto(Acc) ->
    xa_asm(Acc, label("rt_pr_go"), xa_rt_pro_with(5, 400), mov_mr(5, -40, 7), mov_ri(0, 7), mov_mr(5, -48, 0), mov_mr(5, -56, 9), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_pr_seq"), cmp_ri(9, 1), jcc("le", "rt_pr_seq"), mov_rgs(0, 272), cmp_ri(0, 2), jcc("e", "rt_pr_try_nest"), call("rt_enter_multicore"), call("rt_pool_ensure_init"), xa_rt_act_emit_load_pool_onto(8), xa_rt_act_emit_pool_trylock_onto(40, 9, 4, "rt_pr_seq"), mov_ri(7, 1), mov_rm(6, 5, -56), call("rt_pool_prep_job"), mov_mr(5, -64, 0), fun xa_rt_act_emit_par_run_l0_onto/1).

%% Populate level-0 kind-1 thunk job inputs, run on pool, and check for trapped errors.
xa_rt_act_emit_par_run_l0_onto(Acc) ->
    xa_asm(Acc, mov_rm(8, 5, -40), lea_rm(8, 8, 11), mov_rm(10, 0, 32), mov_rm(11, 5, -56), mov_ri(9, 0), label("rt_pr0_fill"), cmp_rr(9, 11), jcc("ae", "rt_pr0_run"), mov_rx64(1, 8, 9), mov_xr64(10, 9, 1), add_ri(9, 1), jmp("rt_pr0_fill"), label("rt_pr0_run"), mov_rm(7, 5, -64), lea_rm(6, 5, -448), call("rt_pool_run_l0"), mov_rm(2, 5, -64), mov_rm(7, 2, 40), mov_rm(6, 5, -56), mov_rm(1, 2, 48), mov_mr(5, -72, 1), xa_rt_act_emit_load_pool_onto(8), lea_rm(8, 8, 40), call("rt_pool_check_traps"), fun xa_rt_act_emit_par_run_dec_onto/1).

%% Decode level-0 par-run outputs into the result vector via rt_rem_slot write barriers.
xa_rt_act_emit_par_run_dec_onto(Acc) ->
    xa_asm(Acc, mov_rm(7, 5, -56), call("rt_pool_alloc_vec_nil"), mov_mr(5, -48, 0), mov_ri(0, 0), mov_mr(5, -80, 0), label("rt_pr0_decl"), mov_rm(9, 5, -80), mov_rm(6, 5, -56), cmp_rr(9, 6), jcc("ae", "rt_pr0_done"), mov_rm(10, 5, -64), mov_rm(10, 10, 40), mov_rx64(7, 10, 9), call("rt_pool_dec_out"), mov_rr(6, 0), mov_rm(8, 5, -48), lea_rm(7, 8, 11), mov_rm(9, 5, -80), shl_ri(9, 3), add_rr(7, 9), call("rt_rem_slot"), mov_rm(9, 5, -80), add_ri(9, 1), mov_mr(5, -80, 9), jmp("rt_pr0_decl"), fun xa_rt_act_emit_par_run_l0_fin_onto/1).

%% Unmap dynamic par-run job buffer if allocated, release level-0 lock, and return result vector.
xa_rt_act_emit_par_run_l0_fin_onto(Acc) ->
    xa_asm(Acc, label("rt_pr0_done"), mov_rm(6, 5, -72), cmp_ri(6, 0), jcc("e", "rt_pr0_unlk"), mov_rm(7, 5, -64), mov_ri(0, 11), syscall(), label("rt_pr0_unlk"), xa_rt_act_emit_load_pool_onto(8), mov_ri(0, 0), mov_mr(8, 40, 0), xa_rt_act_emit_gs432_mask_onto(0, -5), mov_rm(0, 5, -48), 'xa-rt-epi-onto', fun xa_rt_act_emit_par_run_nest_onto/1).

%% Set up a level-1 nested par-run job (<=16 thunks, non-nested depth) inside the pool's inline level-1 slot.
xa_rt_act_emit_par_run_nest_onto(Acc) ->
    xa_asm(Acc, label("rt_pr_try_nest"), mov_rgs(0, 65472), cmp_ri(0, 0), jcc("ne", "rt_pr_seq"), mov_rm(9, 5, -56), cmp_ri(9, 16), jcc("a", "rt_pr_seq"), xa_rt_act_emit_load_pool_onto(8), xa_rt_act_emit_pool_trylock_onto(2176, 1, 8, "rt_pr_seq"), mov_ri(0, 0), mov_mr(8, 2192, 0), lea_rm(3, 8, 2208), mov_mr(5, -64, 3), mov_ri(0, 1), mov_mr(3, 0, 0), mov_mr(3, 8, 9), mov_ri(0, 0), mov_mr(3, 16, 0), mov_mr(3, 24, 0), lea_rm(10, 8, 2272), mov_mr(3, 32, 10), lea_rm(11, 8, 2400), mov_mr(3, 40, 11), mov_mr(3, 48, 0), mov_mr(3, 56, 0), fun xa_rt_act_emit_par_run_nest2_onto/1).

%% Copy level-1 thunks, swap to nested scratch heap, publish level-1 job pointer, and wake idle workers.
xa_rt_act_emit_par_run_nest2_onto(Acc) ->
    xa_asm(Acc, mov_rr(7, 11), mov_rr(6, 9), call("rt_pool_zero_qwords"), mov_rm(8, 5, -40), lea_rm(8, 8, 11), mov_rm(3, 5, -64), mov_rm(10, 3, 32), mov_rm(11, 5, -56), mov_ri(9, 0), label("rt_prn_fill"), cmp_rr(9, 11), jcc("ae", "rt_prn_pub"), mov_rx64(1, 8, 9), mov_xr64(10, 9, 1), add_ri(9, 1), jmp("rt_prn_fill"), label("rt_prn_pub"), lea_rm(7, 5, -448), call("rt_pool_enter_nest_steal"), xa_rt_act_emit_load_pool_onto(8), mov_rm(3, 5, -64), mov_mr(8, 2184, 3), mov_ri(0, 1), lock_xadd_mr(8, 32, 0), lea_rm(7, 8, 32), mov_rm(2, 8, 16), xa_rt_act_emit_futex_onto(129), fun xa_rt_act_emit_par_run_nest_wait_onto/1).

%% Steal level-1 thunks locally and futex-wait until all N nested tasks complete.
xa_rt_act_emit_par_run_nest_wait_onto(Acc) ->
    xa_asm(Acc, label("rt_prn_steal"), mov_rm(8, 5, -64), mov_ri(0, 1), lock_xadd_mr(8, 16, 0), mov_rm(9, 8, 8), cmp_rr(0, 9), jcc("ae", "rt_prn_wdone"), mov_rr(7, 8), mov_rr(6, 0), call("rt_pool_exec_task"), xa_rt_act_emit_load_pool_onto(8), mov_ri(0, 1), lock_xadd_mr(8, 2192, 0), jmp("rt_prn_steal"), label("rt_prn_wdone"), xa_rt_act_emit_load_pool_onto(8), mov_rm(2, 8, 2192), mov_rm(9, 5, -56), cmp_rr(2, 9), jcc("ae", "rt_prn_clr"), lea_rm(7, 8, 2192), xa_rt_act_emit_futex_onto(128), jmp("rt_prn_wdone"), fun xa_rt_act_emit_par_run_nest_fin_onto/1).

%% Clear level-1 job pointer, drain active helpers, restore worker heap, and check level-1 task traps.
xa_rt_act_emit_par_run_nest_fin_onto(Acc) ->
    xa_asm(Acc, label("rt_prn_clr"), xa_rt_act_emit_load_pool_onto(8), mov_ri(0, 0), lock_xchg_mr(8, 2184, 0), label("rt_prn_whlp"), xa_rt_act_emit_load_pool_onto(8), mov_rm(2, 8, 2200), cmp_ri(2, 0), jcc("e", "rt_prn_exit"), lea_rm(7, 8, 2200), xa_rt_act_emit_futex_onto(128), jmp("rt_prn_whlp"), label("rt_prn_exit"), lea_rm(7, 5, -448), call("rt_pool_exit_steal"), mov_rm(2, 5, -64), mov_rm(7, 2, 40), mov_rm(6, 5, -56), mov_ri(1, 0), xa_rt_act_emit_load_pool_onto(8), lea_rm(8, 8, 2176), call("rt_pool_check_traps"), fun xa_rt_act_emit_par_run_ndec_onto/1).

%% Decode level-1 nested par-run task outputs into the result vector via write barriers.
xa_rt_act_emit_par_run_ndec_onto(Acc) ->
    xa_asm(Acc, mov_rm(7, 5, -56), call("rt_pool_alloc_vec_nil"), mov_mr(5, -48, 0), mov_ri(0, 0), mov_mr(5, -80, 0), label("rt_prn_decl"), mov_rm(9, 5, -80), mov_rm(6, 5, -56), cmp_rr(9, 6), jcc("ae", "rt_prn_done"), mov_rm(10, 5, -64), mov_rm(10, 10, 40), mov_rx64(7, 10, 9), call("rt_pool_dec_out"), mov_rr(6, 0), mov_rm(8, 5, -48), lea_rm(7, 8, 11), mov_rm(9, 5, -80), shl_ri(9, 3), add_rr(7, 9), call("rt_rem_slot"), mov_rm(9, 5, -80), add_ri(9, 1), mov_mr(5, -80, 9), jmp("rt_prn_decl"), fun xa_rt_act_emit_par_run_seq_onto/1).

%% Release level-1 lock and emit the sequential par-run fallback executing thunks via rt_call_clo_task.
xa_rt_act_emit_par_run_seq_onto(Acc) ->
    xa_asm(Acc, label("rt_prn_done"), xa_rt_act_emit_load_pool_onto(8), mov_ri(0, 0), mov_mr(8, 2176, 0), xa_rt_act_emit_gs432_mask_onto(0, -9), mov_rm(0, 5, -48), 'xa-rt-epi-onto', label("rt_pr_seq"), mov_rm(7, 5, -56), call("rt_pool_alloc_vec_nil"), mov_mr(5, -48, 0), mov_ri(0, 0), mov_mr(5, -80, 0), label("rt_prs_loop"), mov_rm(9, 5, -80), mov_rm(6, 5, -56), cmp_rr(9, 6), jcc("ae", "rt_prs_done"), call("rt_sandbox_tick"), mov_rm(8, 5, -40), lea_rm(8, 8, 11), mov_rx64(7, 8, 9), mov_ri(6, 0), mov_rr(2, 4), call("rt_call_clo_task"), mov_rr(6, 0), mov_rm(8, 5, -48), lea_rm(7, 8, 11), mov_rm(9, 5, -80), shl_ri(9, 3), add_rr(7, 9), call("rt_rem_slot"), mov_rm(9, 5, -80), add_ri(9, 1), mov_mr(5, -80, 9), jmp("rt_prs_loop"), label("rt_prs_done"), mov_rm(0, 5, -48), 'xa-rt-epi-onto').

%% Emit rt_b_future: validate thunk and create a deferred (state=1) future inside sandboxes or enqueue asynchronously otherwise.
xa_rt_act_emit_futures_onto(Acc) ->
    xa_asm(Acc, label("rt_b_future"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 4), jcc("ne", "rt_act_err_not_fn"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_fut_async"), xa_rt_pro_with(4, 8), mov_mr(5, -40, 7), mov_ri(7, 24), call("rt_alloc"), mov_mr(5, -48, 0), mov_ri(1, 6320), mov_mr(0, 0, 1), mov_ri(1, 1), mov_mr(0, 16, 1), lea_rm(7, 0, 8), mov_rm(6, 5, -40), call("rt_rem_slot"), mov_rm(0, 5, -48), add_ri(0, 5), 'xa-rt-epi-onto', fun xa_rt_act_emit_futures_async_onto/1).

%% Pack a capturing thunk closure into an rt_xfer image and initialize a refcounted (refcnt=2) 4 KiB future control block.
xa_rt_act_emit_futures_async_onto(Acc) ->
    xa_asm(Acc, label("rt_fut_async"), xa_rt_pro_with(4, 40), mov_mr(5, -40, 7), call("rt_enter_multicore"), call("rt_pool_ensure_init"), mov_rm(8, 5, -40), mov_rm(9, 8, 20), cmp_ri(9, 0), jcc("g", "rt_fa_enc"), mov_rm(9, 8, 28), cmp_ri(9, 7), jcc("e", "rt_fa_noenv"), label("rt_fa_enc"), mov_rr(7, 8), call("rt_xfer_pack"), cmp_ri(0, 0), jcc("e", "rt_xfer_raise"), mov_mr(5, -56, 0), jmp("rt_fa_blk"), label("rt_fa_noenv"), mov_ri(0, 0), mov_mr(5, -56, 0), label("rt_fa_blk"), mov_ri(7, 0), call("rt_msg_alloc"), mov_mr(5, -48, 0), mov_ri(1, 0), mov_mr(0, 0, 1), mov_mr(0, 40, 1), mov_rm(8, 5, -40), mov_rm(1, 8, 4), mov_mr(0, 8, 1), mov_rm(1, 8, 12), mov_mr(0, 16, 1), mov_rm(1, 8, 20), mov_mr(0, 24, 1), mov_rm(1, 5, -56), mov_mr(0, 32, 1), mov_ri(1, 2), mov_mr(0, 48, 1), mov_ri(1, 0), mov_mr(0, 56, 1), fun xa_rt_act_emit_futures_ring_onto/1).

%% Enqueue a future control block into the 256-slot thread-pool future ring and futex-wake one idle worker.
xa_rt_act_emit_futures_ring_onto(Acc) ->
    xa_asm(Acc, xa_rt_act_emit_load_pool_onto(8), lea_rm(7, 8, 2552), call("rt_act_spin_lock"), xa_rt_act_emit_load_pool_onto(8), mov_rm(9, 8, 2528), cmp_ri(9, 0), jcc("ne", "rt_far_have"), mov_ri(7, 2048), call("rt_perm_alloc"), xa_rt_act_emit_load_pool_onto(8), mov_mr(8, 2528, 0), mov_rr(9, 0), label("rt_far_have"), mov_rm(10, 8, 2536), mov_rm(11, 8, 2544), mov_rr(1, 11), sub_rr(1, 10), cmp_ri(1, 256), jcc("ae", "rt_far_full"), mov_rr(2, 11), and_ri(2, 255), mov_rm(0, 5, -48), mov_xr64(9, 2, 0), add_ri(11, 1), mov_mr(8, 2544, 11), lea_rm(7, 8, 2552), call("rt_act_spin_unlock"), xa_rt_act_emit_load_pool_onto(8), mov_ri(0, 1), lock_xadd_mr(8, 32, 0), lea_rm(7, 8, 32), mov_ri(2, 1), xa_rt_act_emit_futex_onto(129), jmp("rt_fa_alloc_obj"), fun xa_rt_act_emit_futures_ring2_onto/1).

%% Fall back to a lazy (state=1) future when the ring is full (restoring slab headers before freeing), then allocate the tag-5 future.
xa_rt_act_emit_futures_ring2_onto(Acc) ->
    xa_asm(Acc, label("rt_far_full"), lea_rm(7, 8, 2552), call("rt_act_spin_unlock"), mov_rm(7, 5, -48), mov_ri(1, 4096), mov_mr(7, 8, 1), mov_ri(1, 0), mov_mr(7, 16, 1), call("rt_msg_free"), mov_rm(7, 5, -56), call("rt_msg_free"), mov_ri(0, 1), mov_mr(5, -48, 0), label("rt_fa_alloc_obj"), mov_ri(7, 24), call("rt_alloc"), mov_ri(1, 6320), mov_mr(0, 0, 1), mov_rm(1, 5, -48), mov_mr(0, 16, 1), cmp_ri(1, 1), jcc("e", "rt_fa_lazy_slot"), mov_ri(1, 7), mov_mr(0, 8, 1), add_ri(0, 5), 'xa-rt-epi-onto', label("rt_fa_lazy_slot"), mov_mr(5, -56, 0), lea_rm(7, 0, 8), mov_rm(6, 5, -40), call("rt_rem_slot"), mov_rm(0, 5, -56), add_ri(0, 5), 'xa-rt-epi-onto', fun xa_rt_act_emit_force_onto/1).

%% Emit rt_b_force: return cached value (state 0), run lazy thunk (state 1), or CAS-steal pending async future (state 0->1).
xa_rt_act_emit_force_onto(Acc) ->
    xa_asm(Acc, label("rt_b_force"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_err_not_future"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 176), jcc("ne", "rt_err_not_future"), mov_rm(8, 7, 11), cmp_ri(8, 0), jcc("ne", "rt_bfo_chk1"), mov_rm(0, 7, 3), ret(), label("rt_bfo_chk1"), cmp_ri(8, 1), jcc("ne", "rt_bfo_blk"), mov_rm(7, 7, 3), mov_ri(6, 0), mov_rr(2, 4), jmp("rt_call_clo_task"), label("rt_bfo_blk"), xa_rt_pro_with(5, 16), mov_mr(5, -48, 7), mov_mr(5, -56, 8), mov_rm(0, 8, 0), cmp_ri(0, 0), jcc("ne", "rt_bfo_wait"), mov_rgs(1, 320), cmp_ri(1, 2), jcc("e", "rt_bfo_sb_pend_err"), mov_ri(9, 1), lock_cmpxchg_mr(8, 0, 9), jcc("ne", "rt_bfo_wait"), mov_rr(7, 8), call("rt_pool_exec_future"), jmp("rt_bfo_wait"), fun xa_rt_act_emit_force_wait_onto/1).

%% Futex-wait on a running async future (rejecting pending external futures inside sandbox) and unpack value (2) or re-raise error (3).
xa_rt_act_emit_force_wait_onto(Acc) ->
    xa_asm(Acc, label("rt_bfo_wait"), mov_rm(8, 5, -56), mov_rm(2, 8, 0), cmp_ri(2, 2), jcc("e", "rt_bfo_done2"), cmp_ri(2, 3), jcc("e", "rt_bfo_done3"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_bfo_sb_pend_err"), lea_rm(7, 8, 0), xa_rt_act_emit_futex_onto(128), jmp("rt_bfo_wait"), label("rt_bfo_sb_pend_err"), lea_rip(7, "rt_msg_sb_ext_fut"), jmp("rt_fatal"), label("rt_bfo_done2"), mov_rm(7, 8, 40), call("rt_pool_dec_out_keep"), mov_mr(5, -40, 0), jmp("rt_bfo_cache"), label("rt_bfo_done3"), mov_rm(7, 8, 40), and_ri(7, -8), call("rt_xfer_unpack"), mov_mr(5, -40, 0), mov_ri(7, 1), lea_rm(6, 5, -40), call("rt_b_error"), 'xa-rt-epi-onto', fun xa_rt_act_emit_force_cache_onto/1).

%% Successful force of an unshared block (never sent to another thread; an arena is not active): cache the value in the
%% future object (state 0), free the result message and drop the owner's reference. The pool ring holds the other
%% reference until a worker pops the block, so a block is returned to the slab only when both are gone.
xa_rt_act_emit_force_cache_onto(Acc) ->
    xa_asm(Acc, label("rt_bfo_cache"), mov_rm(8, 5, -56), mov_rm(1, 8, 56), cmp_ri(1, 0), jcc("ne", "rt_bfo_ret"), mov_rgs(0, 65496), cmp_ri(0, 0), jcc("ne", "rt_bfo_ret"), mov_rm(7, 5, -48), and_ri(7, -8), mov_rgs(1, 16), cmp_rr(7, 1), jcc("b", "rt_bfo_cold"), cmp_rr(7, 12), jcc("b", "rt_bfo_cown"), label("rt_bfo_cold"), mov_rgs(1, 40), cmp_rr(7, 1), jcc("b", "rt_bfo_ret"), mov_rgs(1, 56), cmp_rr(7, 1), jcc("ae", "rt_bfo_ret"), label("rt_bfo_cown"), mov_rm(7, 5, -48), mov_rm(1, 7, 11), cmp_rr(1, 8), jcc("ne", "rt_bfo_ret"), mov_rr(7, 8), call("rt_fut_free_res"), mov_rm(7, 5, -48), lea_rm(7, 7, 3), mov_rm(6, 5, -40), call("rt_rem_slot"), mov_rm(7, 5, -48), mov_ri(1, 0), mov_mr(7, 11, 1), mov_rm(7, 5, -56), call("rt_fut_unref"), label("rt_bfo_ret"), mov_rm(0, 5, -40), 'xa-rt-epi-onto', label("rt_fut_free_res"), mov_rm(0, 7, 40), test_ri(0, 7), jcc("e", "rt_ffr_none"), cmp_ri(0, 7), jcc("e", "rt_ffr_none"), mov_ri(1, 0), mov_mr(7, 40, 1), mov_rr(7, 0), and_ri(7, -8), jmp("rt_msg_free"), label("rt_ffr_none"), ret(), label("rt_fut_unref"), mov_ri(0, -1), lock_xadd_mr(7, 48, 0), cmp_ri(0, 1), jcc("ne", "rt_fur_ret"), push(7), call("rt_fut_free_res"), pop(7), mov_ri(1, 4096), mov_mr(7, 8, 1), mov_ri(1, 0), mov_mr(7, 16, 1), jmp("rt_msg_free"), label("rt_fur_ret"), ret(), fun xa_rt_act_emit_futurep_onto/1).

%% Emit rt_b_futurep: return t iff argument is a tag-5 heap object with future subtag 176.
xa_rt_act_emit_futurep_onto(Acc) ->
    xa_asm(Acc, label("rt_b_futurep"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_act_ret_nil"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 176), jcc("e", "rt_act_ret_t"), jmp("rt_act_ret_nil")).

%% Emit rt_pool_run_avx2: fast guard rejecting sandbox/nested-pool/<=1-chunk native AVX2 parallel dispatch.
xa_rt_act_emit_pool_avx2_onto(Acc) ->
    xa_asm(Acc, label("rt_pool_run_avx2"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_pra_no"), mov_rgs(0, 272), cmp_ri(0, 2), jcc("e", "rt_pra_no"), cmp_ri(6, 1), jcc("g", "rt_pra_go"), label("rt_pra_no"), mov_ri(0, 0), ret(), fun xa_rt_act_emit_pool_avx2_body_onto/1).

%% Ensure multicore/pool initialization and try-acquire level-0 lock for native kind-2 AVX2 chunk execution.
xa_rt_act_emit_pool_avx2_body_onto(Acc) ->
    xa_asm(Acc, label("rt_pra_go"), xa_rt_pro_with(3, 48), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -56, 2), mov_rrip(0, "rt_multicore_active"), cmp_ri(0, 0), jcc("ne", "rt_pra_init"), mov_rgs(0, 104), mov_rgs(1, 112), or_rr(0, 1), cmp_ri(0, 0), jcc("ne", "rt_pra_init"), call("rt_enter_multicore"), label("rt_pra_init"), call("rt_pool_ensure_init"), xa_rt_act_emit_load_pool_onto(8), mov_mr(5, -64, 8), mov_rm(9, 8, 16), cmp_ri(9, 0), jcc("e", "rt_pra_ret0"), xa_rt_act_emit_pool_trylock_onto(40, 9, 4, "rt_pra_ret0"), jmp("rt_pra_pub"), label("rt_pra_ret0"), mov_ri(0, 0), 'xa-rt-epi-onto', fun xa_rt_act_emit_pool_avx2_run_onto/1).

%% Publish a kind-2 native kernel job (function pointer + arg struct + chunk count) and futex-wake pool workers.
xa_rt_act_emit_pool_avx2_run_onto(Acc) ->
    xa_asm(Acc, label("rt_pra_pub"), mov_rm(8, 5, -64), lea_rm(3, 8, 64), mov_mr(5, -72, 3), mov_ri(0, 2), mov_mr(3, 0, 0), mov_rm(1, 5, -48), mov_mr(3, 8, 1), mov_ri(0, 0), mov_mr(3, 16, 0), mov_mr(3, 24, 0), mov_rm(1, 5, -56), mov_mr(3, 32, 1), mov_mr(3, 40, 0), mov_mr(3, 48, 0), mov_rm(1, 5, -40), mov_mr(3, 56, 1), mov_mr(8, 48, 0), mov_mr(8, 24, 3), mov_ri(0, 1), lock_xadd_mr(8, 2144, 0), mov_ri(0, 1), lock_xadd_mr(8, 32, 0), lea_rm(7, 8, 32), mov_rm(2, 8, 16), xa_rt_act_emit_futex_onto(129), fun xa_rt_act_emit_pool_avx2_steal_onto/1).

%% Run native AVX2 chunks directly on the caller (no heap swap needed), wait for workers, and release level-0 lock.
xa_rt_act_emit_pool_avx2_steal_onto(Acc) ->
    xa_asm(Acc, label("rt_pra_steal"), mov_rm(8, 5, -72), mov_ri(0, 1), lock_xadd_mr(8, 16, 0), mov_rm(2, 5, -48), cmp_rr(0, 2), jcc("ae", "rt_pra_wait"), mov_rm(7, 5, -56), mov_rr(6, 0), mov_rm(10, 5, -40), call_r(10), jmp("rt_pra_steal"), label("rt_pra_wait"), mov_rm(8, 5, -64), mov_rm(2, 8, 48), mov_rm(9, 8, 16), cmp_rr(2, 9), jcc("ae", "rt_pra_done"), lea_rm(7, 8, 48), xa_rt_act_emit_futex_onto(128), jmp("rt_pra_wait"), label("rt_pra_done"), mov_rm(8, 5, -64), mov_ri(0, 0), mov_mr(8, 24, 0), mov_mr(8, 40, 0), xa_rt_act_emit_gs432_mask_onto(0, -5), mov_ri(0, 1), 'xa-rt-epi-onto').

%% Assemble the complete thread-pool subsystem: scratch heaps, codecs, task/future runners, pmap, pmap-vec, pfold, par-run, futures, and AVX2 pool.
xa_rt_act_emit_pool_pmap_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_act_emit_pool_heap_onto(_Th1),
    _Th3 = xa_rt_act_emit_pool_codec_onto(_Th2),
    _Th4 = xa_rt_act_emit_pool_exec_task_onto(_Th3),
    _Th5 = xa_rt_act_emit_pool_exec_fut_onto(_Th4),
    _Th6 = xa_rt_act_emit_pool_init_onto(_Th5),
    _Th7 = xa_rt_act_emit_pool_worker_onto(_Th6),
    _Th8 = xa_rt_act_emit_pmap_onto(_Th7),
    _Th9 = xa_rt_act_emit_pmap_vec_onto(_Th8),
    _Th10 = xa_rt_act_emit_pfold_onto(_Th9),
    _Th11 = xa_rt_act_emit_par_run_onto(_Th10),
    _Th12 = xa_rt_act_emit_futures_onto(_Th11),
    xa_rt_act_emit_pool_avx2_onto(_Th12).

%% Emit a NUL-terminated 8-byte-aligned ASCII string literal in .data for isolated-sandbox paths and diagnostics.
xa_rt_act_emit_iso_cstr_onto(Lbl, Text, Acc) ->
    xa_asm(Acc, label(Lbl), ascii(Text), zero_bytes(1), align8()).

%% Pack one 8-byte classic BPF sock_filter instruction (code, jt, jf, k) as a little-endian .data quad.
xa_rt_act_emit_iso_bpf_ins(Code, Jt, Jf, K, Acc) ->
    Lo = (Code + ((Jt * 65536) + (Jf * 16777216))),
    Q = (Lo + (K * 4294967296)),
    xa_asm(Acc, quad_data(Q)).

%% Emit the 35-instruction seccomp-BPF filter restricting isolated sandbox workers to read(0), write(1), anon mmap/mprotect(no W+X)/munmap, and exit.
xa_rt_act_emit_iso_bpf_onto(Acc) ->
    xa_asm(Acc, align8(), label("rt_iso_seccomp_bpf"), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 4), xa_rt_act_emit_iso_bpf_ins(21, 0, 32, 3221225534), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 0), xa_rt_act_emit_iso_bpf_ins(21, 6, 0, 0), xa_rt_act_emit_iso_bpf_ins(21, 9, 0, 1), xa_rt_act_emit_iso_bpf_ins(21, 12, 0, 9), xa_rt_act_emit_iso_bpf_ins(21, 21, 0, 10), xa_rt_act_emit_iso_bpf_ins(21, 25, 0, 11), xa_rt_act_emit_iso_bpf_ins(21, 24, 0, 60), xa_rt_act_emit_iso_bpf_ins(21, 23, 24, 231), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 20), xa_rt_act_emit_iso_bpf_ins(21, 0, 22, 0), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 16), xa_rt_act_emit_iso_bpf_ins(21, 19, 20, 0), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 20), xa_rt_act_emit_iso_bpf_ins(21, 0, 18, 0), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 16), xa_rt_act_emit_iso_bpf_ins(21, 15, 16, 1), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 36), xa_rt_act_emit_iso_bpf_ins(21, 0, 14, 0), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 32), xa_rt_act_emit_iso_bpf_ins(69, 12, 0, 4), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 40), xa_rt_act_emit_iso_bpf_ins(69, 0, 10, 32), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 52), xa_rt_act_emit_iso_bpf_ins(21, 0, 8, 4294967295), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 48), xa_rt_act_emit_iso_bpf_ins(21, 5, 6, 4294967295), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 36), xa_rt_act_emit_iso_bpf_ins(21, 0, 4, 0), xa_rt_act_emit_iso_bpf_ins(32, 0, 0, 32), xa_rt_act_emit_iso_bpf_ins(69, 0, 1, 2), xa_rt_act_emit_iso_bpf_ins(69, 1, 0, 4), xa_rt_act_emit_iso_bpf_ins(6, 0, 0, 2147418112), xa_rt_act_emit_iso_bpf_ins(6, 0, 0, 2147483648)).

%% Emit .data closure, seccomp-BPF program, exec paths, and error message strings for xa-jit-sandbox-isolated.
xa_rt_act_emit_iso_rodata_onto(Acc) ->
    xa_asm(Acc, align8(), label("rt_clo_xa_jit_sandbox_isolated"), quad_data(10272), quad_label("rt_b_xa_jit_sandbox_isolated"), quad_data(-1), quad_data(0), quad_data(7), fun xa_rt_act_emit_iso_bpf_onto/1, xa_rt_act_emit_iso_cstr_onto("rt_iso_cstr_self_exe", "/proc/self/exe"), xa_rt_act_emit_iso_cstr_onto("rt_iso_cstr_worker_flag", "--sandbox-worker"), xa_rt_act_emit_iso_cstr_onto("rt_iso_cstr_no_tc_flag", "--no-typecheck"), xa_rt_act_emit_iso_cstr_onto("rt_iso_cstr_dashdash", "--"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_call", "--call"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_args", "--args"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_arg", "--arg"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_intarg", "--int-arg"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_filearg", "--file-arg"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_filearg2", "--file-arg2"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_alnfilearg", "--aln-file-arg"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_alnmanifest", "--aln-manifest"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_out", "--out"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_outelf", "--out-elf"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_outelfhex", "--out-elf-hex"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_jitaln", "--jit-aln"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_gcsize", "--gc-size"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_gcthresh", "--gc-thresh"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_gcs", "-s"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_bench", "--bench"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_replinit", "--repl-init"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_replstep", "--repl-step"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_replreply", "--repl-reply"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_turnsep", "--turn-sep"), xa_rt_act_emit_iso_cstr_onto("rt_iso_vf_scriptfile", "--script-file"), align8(), label("rt_iso_val_flags"), quad_label("rt_iso_vf_call"), quad_label("rt_iso_vf_args"), quad_label("rt_iso_vf_arg"), quad_label("rt_iso_vf_intarg"), quad_label("rt_iso_vf_filearg"), quad_label("rt_iso_vf_filearg2"), quad_label("rt_iso_vf_alnfilearg"), quad_label("rt_iso_vf_alnmanifest"), quad_label("rt_iso_vf_out"), quad_label("rt_iso_vf_outelf"), quad_label("rt_iso_vf_outelfhex"), quad_label("rt_iso_vf_jitaln"), quad_label("rt_iso_vf_gcsize"), quad_label("rt_iso_vf_gcthresh"), quad_label("rt_iso_vf_gcs"), quad_label("rt_iso_vf_bench"), quad_label("rt_iso_vf_replinit"), quad_label("rt_iso_vf_replstep"), quad_label("rt_iso_vf_replreply"), quad_label("rt_iso_vf_turnsep"), quad_label("rt_iso_vf_scriptfile"), quad_data(0), xa_rt_act_emit_iso_cstr_onto("rt_iso_cstr_none", "none"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_arity", "xa-jit-sandbox-isolated expects 6 or 7 arguments"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_fn", "Isolated sandbox invalid fn-name"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_args", "Isolated sandbox invalid args"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_caps", "Isolated sandbox requires caps=none"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_limits", "Isolated sandbox invalid limits"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_enc", "Isolated sandbox request encode failed"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_pipe", "Isolated sandbox pipe failed"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_fork", "Isolated sandbox fork failed"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_timeout", "Isolated sandbox timeout"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_seccomp", "Isolated sandbox seccomp violation"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_xcpu", "Isolated sandbox CPU limit exceeded"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_segv", "Isolated sandbox memory/stack fault"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_term", "Isolated sandbox terminated"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_inv_rep", "Isolated sandbox invalid reply"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_mal_rep", "Isolated sandbox malformed reply"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_rep_big", "Isolated sandbox reply too large"), xa_rt_act_emit_iso_cstr_onto("rt_iso_msg_forms", "Isolated sandbox invalid forms"), align8()).

%% Emit rt_iso_mk_err (build #(err msg) vector) and rt_iso_encode_into (fixed-buffer wire encoder for pipe IPC).
xa_rt_act_emit_iso_helpers_onto(Acc) ->
    xa_asm(Acc, label("rt_iso_mk_err"), xa_rt_pro_with(5, 16), mov_mr(5, -56, 7), call("rt_cstr_len"), mov_rm(7, 5, -56), mov_rr(6, 0), call("rt_str_from_buf"), mov_mr(5, -48, 0), lea_rip(7, "rt_sym_err_cstr"), mov_ri(6, 3), call("rt_intern_buf"), mov_mr(5, -40, 0), mov_ri(7, 32), call("rt_alloc"), mov_ri(2, 8296), mov_mr(0, 0, 2), mov_ri(1, 2), mov_mr(0, 8, 1), mov_rm(8, 5, -40), mov_mr(0, 16, 8), mov_rm(9, 5, -48), mov_mr(0, 24, 9), mov_rr(7, 0), call("rt_vec_rem_chk"), 'xa-rt-epi-onto', label("rt_iso_encode_into"), xa_rt_pro_with(3, 48), mov_mr(5, -72, 6), mov_ri(8, 0), mov_mr(5, -64, 8), mov_mr(5, -56, 2), mov_ri(8, 5), mov_mr(5, -48, 8), mov_gsr(65512, 5), mov_rr(6, 7), lea_rm(7, 5, -72), call("rt_menc_val"), mov_ri(1, 0), mov_gsr(456, 1), mov_gsr(464, 1), mov_gsr(65512, 1), mov_rm(0, 5, -64), mov_ri(2, 1), 'xa-rt-epi-onto').

%% Emit rt_iso_now_ms (CLOCK_MONOTONIC ms) and rt_iso_wait_reap (EINTR-safe wait4 child reaper).
xa_rt_act_emit_iso_time_wait_onto(Acc) ->
    xa_asm(Acc, label("rt_iso_now_ms"), push(5), mov_rr(5, 4), sub_ri(4, 16), mov_ri(7, 1), lea_rm(6, 5, -16), mov_ri(0, 228), syscall(), cmp_ri(0, 0), jcc("ge", "rt_iso_nms_ok"), mov_ri(0, 0), jmp("rt_iso_nms_done"), label("rt_iso_nms_ok"), mov_rm(8, 5, -16), mov_ri(1, 1000), imul_rr(8, 1), mov_rm(0, 5, -8), mov_ri(2, 0), mov_ri(1, 1000000), div_r(1), add_rr(0, 8), label("rt_iso_nms_done"), mov_rr(4, 5), pop(5), ret(), label("rt_iso_wait_reap"), push(5), mov_rr(5, 4), sub_ri(4, 16), mov_mr(5, -8, 7), label("rt_iso_wr_loop"), mov_ri(0, 0), mov_mr(5, -16, 0), mov_rm(7, 5, -8), lea_rm(6, 5, -16), mov_ri(2, 0), mov_ri(10, 0), mov_ri(0, 61), syscall(), cmp_ri(0, -4), jcc("e", "rt_iso_wr_loop"), lea_rm(8, 5, -16), mov_ri(9, 0), mov_rx32(0, 8, 9), mov_rr(4, 5), pop(5), ret()).

%% Emit rt_iso_write_timed: poll(POLLOUT)+write loop with monotonic ms deadline (-2 on timeout, -1 on error).
xa_rt_act_emit_iso_write_timed_onto(Acc) ->
    xa_asm(Acc, label("rt_iso_write_timed"), push(5), mov_rr(5, 4), sub_ri(4, 48), mov_mr(5, -8, 7), mov_mr(5, -16, 6), mov_mr(5, -24, 2), mov_mr(5, -32, 1), label("rt_iso_wt_loop"), mov_rm(0, 5, -24), cmp_ri(0, 0), jcc("le", "rt_iso_wt_ok"), call("rt_iso_now_ms"), mov_rm(2, 5, -32), sub_rr(2, 0), cmp_ri(2, 0), jcc("le", "rt_iso_wt_to"), mov_ri(0, 0), mov_mr(5, -40, 0), mov_rm(10, 5, -8), lea_rm(8, 5, -40), mov_ri(9, 0), mov_xr32(8, 9, 10), mov_ri(0, 4), mov_mr8(5, -36, 0), lea_rm(7, 5, -40), mov_ri(6, 1), mov_ri(0, 7), syscall(), cmp_ri(0, -4), jcc("e", "rt_iso_wt_loop"), cmp_ri(0, 0), jcc("e", "rt_iso_wt_to"), jcc("l", "rt_iso_wt_err"), movzx_rm8(0, 5, -34), test_ri(0, 56), jcc("ne", "rt_iso_wt_err"), test_ri(0, 4), jcc("e", "rt_iso_wt_loop"), mov_rm(2, 5, -24), cmp_ri(2, 4096), jcc("be", "rt_iso_wt_szok"), mov_ri(2, 4096), label("rt_iso_wt_szok"), mov_rm(7, 5, -8), mov_rm(6, 5, -16), mov_ri(0, 1), syscall(), cmp_ri(0, -4), jcc("e", "rt_iso_wt_loop"), cmp_ri(0, -11), jcc("e", "rt_iso_wt_loop"), cmp_ri(0, 0), jcc("le", "rt_iso_wt_err"), mov_rm(8, 5, -16), add_rr(8, 0), mov_mr(5, -16, 8), mov_rm(9, 5, -24), sub_rr(9, 0), mov_mr(5, -24, 9), jmp("rt_iso_wt_loop"), label("rt_iso_wt_ok"), mov_ri(0, 0), mov_rr(4, 5), pop(5), ret(), label("rt_iso_wt_err"), mov_ri(0, -1), mov_rr(4, 5), pop(5), ret(), label("rt_iso_wt_to"), mov_ri(0, -2), mov_rr(4, 5), pop(5), ret()).

%% Emit rt_iso_read_timed: poll(POLLIN)+read loop with monotonic ms deadline (-2 on timeout, -1 on EOF/error).
xa_rt_act_emit_iso_read_timed_onto(Acc) ->
    xa_asm(Acc, label("rt_iso_read_timed"), push(5), mov_rr(5, 4), sub_ri(4, 48), mov_mr(5, -8, 7), mov_mr(5, -16, 6), mov_mr(5, -24, 2), mov_mr(5, -32, 1), label("rt_iso_rdt_loop"), mov_rm(0, 5, -24), cmp_ri(0, 0), jcc("le", "rt_iso_rdt_ok"), call("rt_iso_now_ms"), mov_rm(2, 5, -32), sub_rr(2, 0), cmp_ri(2, 0), jcc("le", "rt_iso_rdt_to"), mov_ri(0, 0), mov_mr(5, -40, 0), mov_rm(10, 5, -8), lea_rm(8, 5, -40), mov_ri(9, 0), mov_xr32(8, 9, 10), mov_ri(0, 1), mov_mr8(5, -36, 0), lea_rm(7, 5, -40), mov_ri(6, 1), mov_ri(0, 7), syscall(), cmp_ri(0, -4), jcc("e", "rt_iso_rdt_loop"), cmp_ri(0, 0), jcc("e", "rt_iso_rdt_to"), jcc("l", "rt_iso_rdt_err"), movzx_rm8(0, 5, -34), test_ri(0, 1), jcc("e", "rt_iso_rdt_err"), mov_rm(7, 5, -8), mov_rm(6, 5, -16), mov_rm(2, 5, -24), mov_ri(0, 0), syscall(), cmp_ri(0, -4), jcc("e", "rt_iso_rdt_loop"), cmp_ri(0, -11), jcc("e", "rt_iso_rdt_loop"), cmp_ri(0, 0), jcc("le", "rt_iso_rdt_err"), mov_rm(8, 5, -16), add_rr(8, 0), mov_mr(5, -16, 8), mov_rm(9, 5, -24), sub_rr(9, 0), mov_mr(5, -24, 9), jmp("rt_iso_rdt_loop"), label("rt_iso_rdt_ok"), mov_ri(0, 0), mov_rr(4, 5), pop(5), ret(), label("rt_iso_rdt_err"), mov_ri(0, -1), mov_rr(4, 5), pop(5), ret(), label("rt_iso_rdt_to"), mov_ri(0, -2), mov_rr(4, 5), pop(5), ret()).

%% Validate the isolated sandbox's forms argument is nil, a pair/list, or a <=1 MiB source string.
xa_rt_act_emit_iso_p_chkforms_onto(Acc) ->
    xa_asm(Acc, mov_rm(8, 5, -40), cmp_ri(8, 7), jcc("e", "rt_iso_p_formsok"), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 1), jcc("e", "rt_iso_p_formsok"), cmp_ri(0, 2), jcc("ne", "rt_iso_p_eforms"), mov_rm(9, 8, 6), cmp_ri(9, 1048576), jcc("a", "rt_iso_p_eforms"), label("rt_iso_p_formsok")).

%% Emit rt_b_xa_jit_sandbox_isolated entry: reject nested sandbox calls and validate arity, forms, NUL-free fn-name, args, and caps=none.
xa_rt_act_emit_iso_parent_val_onto(Acc) ->
    xa_asm(Acc, label("rt_b_xa_jit_sandbox_isolated"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_sb_cap_err"), cmp_ri(0, 1), jcc("e", "rt_sb_cap_err"), xa_rt_pro_with(11, 144), mov_mr(5, -232, 7), mov_mr(5, -240, 6), cmp_ri(7, 6), jcc("e", "rt_iso_p_aok"), cmp_ri(7, 7), jcc("ne", "rt_iso_p_earity"), label("rt_iso_p_aok"), mov_rm(0, 6, 0), mov_mr(5, -40, 0), mov_rm(8, 6, 8), mov_mr(5, -48, 8), mov_rm(0, 6, 16), mov_mr(5, -56, 0), mov_rm(0, 6, 32), mov_mr(5, -64, 0), mov_rm(0, 6, 40), mov_mr(5, -72, 0), fun xa_rt_act_emit_iso_p_chkforms_onto/1, mov_rm(8, 5, -48), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_iso_p_efn"), mov_rm(9, 8, 6), cmp_ri(9, 1), jcc("l", "rt_iso_p_efn"), cmp_ri(9, 255), jcc("g", "rt_iso_p_efn"), lea_rm(10, 8, 14), mov_ri(1, 0), label("rt_iso_p_fnnul"), cmp_rr(1, 9), jcc("ae", "rt_iso_p_fnok"), movzx_rx8(0, 10, 1), cmp_ri(0, 0), jcc("e", "rt_iso_p_efn"), add_ri(1, 1), jmp("rt_iso_p_fnnul"), label("rt_iso_p_fnok"), mov_rm(8, 5, -56), cmp_ri(8, 7), jcc("e", "rt_iso_p_argsok"), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 1), jcc("ne", "rt_iso_p_eargs"), label("rt_iso_p_argsok"), mov_rm(6, 5, -240), mov_rm(8, 6, 24), cmp_ri(8, 7), jcc("e", "rt_iso_p_capsok"), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_iso_p_ecaps"), mov_rm(9, 8, 6), cmp_ri(9, 4), jcc("ne", "rt_iso_p_ecaps"), lea_rm(10, 8, 14), mov_ri(9, 0), mov_rx32(0, 10, 9), cmp_ri(0, 1701736302), jcc("ne", "rt_iso_p_ecaps"), label("rt_iso_p_capsok")).

%% Validate memory/fuel/timeout limits, pack the 5-element request vector, and wire-encode it into a 4 MiB mmap IPC buffer.
xa_rt_act_emit_iso_parent_lim_enc_onto(Acc) ->
    xa_asm(Acc, mov_rm(8, 5, -64), test_ri(8, 7), jcc("ne", "rt_iso_p_elim"), sar_ri(8, 3), cmp_ri(8, 1), jcc("l", "rt_iso_p_elim"), cmp_ri(8, 67108864), jcc("g", "rt_iso_p_elim"), mov_rm(8, 5, -72), test_ri(8, 7), jcc("ne", "rt_iso_p_elim"), sar_ri(8, 3), cmp_ri(8, 1), jcc("l", "rt_iso_p_elim"), cmp_ri(8, 1000000000), jcc("g", "rt_iso_p_elim"), mov_rm(0, 5, -232), cmp_ri(0, 7), jcc("e", "rt_iso_p_chkto"), mov_ri(8, 5000), mov_mr(5, -104, 8), jmp("rt_iso_p_took"), label("rt_iso_p_chkto"), mov_rm(6, 5, -240), mov_rm(8, 6, 48), test_ri(8, 7), jcc("ne", "rt_iso_p_elim"), sar_ri(8, 3), cmp_ri(8, 1), jcc("l", "rt_iso_p_elim"), cmp_ri(8, 60000), jcc("g", "rt_iso_p_elim"), mov_mr(5, -104, 8), label("rt_iso_p_took"), mov_ri(7, 56), call("rt_alloc"), mov_ri(2, 14440), mov_mr(0, 0, 2), mov_ri(1, 5), mov_mr(0, 8, 1), mov_rm(8, 5, -40), mov_mr(0, 16, 8), mov_rm(8, 5, -48), mov_mr(0, 24, 8), mov_rm(8, 5, -56), mov_mr(0, 32, 8), mov_rm(8, 5, -64), mov_mr(0, 40, 8), mov_rm(8, 5, -72), mov_mr(0, 48, 8), mov_rr(7, 0), call("rt_vec_rem_chk"), mov_mr(5, -80, 0), mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 4198400), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("le", "rt_iso_p_eenc0"), mov_mr(5, -112, 0), mov_rm(7, 5, -80), mov_rr(6, 0), mov_ri(2, 4194304), call("rt_iso_encode_into"), cmp_ri(2, 0), jcc("e", "rt_iso_p_eenc"), cmp_ri(0, 0), jcc("le", "rt_iso_p_eenc"), cmp_ri(0, 4194304), jcc("a", "rt_iso_p_eenc"), mov_mr(5, -120, 0)).

%% Fallback loop closing fds 3..1024 in the forked worker if close_range(436) is unavailable on older kernels.
xa_rt_act_emit_iso_cr_fb_onto(Acc) ->
    xa_asm(Acc, cmp_ri(0, 0), jcc("ge", "rt_iso_p_crok"), mov_ri(14, 3), label("rt_iso_p_crloop"), cmp_ri(14, 1024), jcc("g", "rt_iso_p_crok"), mov_rr(7, 14), mov_ri(0, 3), syscall(), add_ri(14, 1), jmp("rt_iso_p_crloop"), label("rt_iso_p_crok")).

%% Create CLOEXEC request/reply pipes, fork, remap stdin/stdout, close all other fds, and execve(/proc/self/exe, --sandbox-worker) with empty envp.
xa_rt_act_emit_iso_parent_spawn_onto(Acc) ->
    xa_asm(Acc, lea_rm(7, 5, -128), mov_ri(6, 524288), mov_ri(0, 293), syscall(), cmp_ri(0, 0), jcc("l", "rt_iso_p_epipe0"), lea_rm(7, 5, -136), mov_ri(6, 524288), mov_ri(0, 293), syscall(), cmp_ri(0, 0), jcc("l", "rt_iso_p_epipe1"), mov_ri(0, 57), syscall(), cmp_ri(0, 0), jcc("l", "rt_iso_p_efork"), jcc("g", "rt_iso_p_parent"), lea_rm(8, 5, -128), mov_ri(9, 0), mov_rx32(14, 8, 9), lea_rm(8, 5, -136), mov_ri(9, 1), mov_rx32(15, 8, 9), cmp_ri(14, 2), jcc("ge", "rt_iso_p_c0ok"), mov_rr(7, 14), mov_ri(6, 0), mov_ri(2, 3), mov_ri(0, 72), syscall(), cmp_ri(0, 0), jcc("l", "rt_iso_p_cfail"), mov_rr(14, 0), label("rt_iso_p_c0ok"), cmp_ri(15, 2), jcc("ge", "rt_iso_p_c1ok"), mov_rr(7, 15), mov_ri(6, 0), mov_ri(2, 3), mov_ri(0, 72), syscall(), cmp_ri(0, 0), jcc("l", "rt_iso_p_cfail"), mov_rr(15, 0), label("rt_iso_p_c1ok"), label("rt_iso_p_cd0"), mov_rr(7, 14), mov_ri(6, 0), mov_ri(0, 33), syscall(), cmp_ri(0, -4), jcc("e", "rt_iso_p_cd0"), cmp_ri(0, 0), jcc("l", "rt_iso_p_cfail"), label("rt_iso_p_cd1"), mov_rr(7, 15), mov_ri(6, 1), mov_ri(0, 33), syscall(), cmp_ri(0, -4), jcc("e", "rt_iso_p_cd1"), cmp_ri(0, 0), jcc("l", "rt_iso_p_cfail"), mov_ri(7, 2), mov_ri(0, 3), syscall(), mov_rr(7, 14), mov_ri(0, 3), syscall(), mov_rr(7, 15), mov_ri(0, 3), syscall(), mov_ri(7, 3), mov_ri(6, 4294967295), mov_ri(2, 0), mov_ri(0, 436), syscall(), fun xa_rt_act_emit_iso_cr_fb_onto/1, mov_ri(14, 1), mov_ri(15, 0), mov_rrip(8, "rt_cli_argc"), mov_rrip(9, "rt_cli_argv"), cmp_ri(9, 0), jcc("e", "rt_iso_p_ntc_done"), label("rt_iso_p_ntc_lp"), cmp_rr(14, 8), jcc("ge", "rt_iso_p_ntc_done"), mov_rx64(7, 9, 14), cmp_ri(7, 0), jcc("e", "rt_iso_p_ntc_done"), lea_rip(6, "rt_iso_cstr_dashdash"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("ne", "rt_iso_p_ntc_done"), mov_rx64(7, 9, 14), lea_rip(6, "rt_iso_cstr_no_tc_flag"), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_iso_p_ntc_chkval"), mov_ri(15, 1), jmp("rt_iso_p_ntc_done"), label("rt_iso_p_ntc_chkval"), lea_rip(10, "rt_iso_val_flags"), mov_ri(11, 0), label("rt_iso_p_ntc_vlp"), mov_rx64(6, 10, 11), cmp_ri(6, 0), jcc("e", "rt_iso_p_ntc_nx"), mov_rx64(7, 9, 14), call("rt_cstr_eq"), cmp_ri(0, 0), jcc("e", "rt_iso_p_ntc_vnx"), add_ri(14, 2), jmp("rt_iso_p_ntc_lp"), label("rt_iso_p_ntc_vnx"), add_ri(11, 1), jmp("rt_iso_p_ntc_vlp"), label("rt_iso_p_ntc_nx"), add_ri(14, 1), jmp("rt_iso_p_ntc_lp"), label("rt_iso_p_ntc_done"), lea_rip(7, "rt_iso_cstr_self_exe"), mov_mr(5, -216, 7), lea_rip(0, "rt_iso_cstr_worker_flag"), mov_mr(5, -208, 0), mov_ri(0, 0), mov_mr(5, -200, 0), mov_mr(5, -192, 0), cmp_ri(15, 0), jcc("e", "rt_iso_p_exec"), lea_rip(0, "rt_iso_cstr_no_tc_flag"), mov_mr(5, -200, 0), label("rt_iso_p_exec"), mov_ri(0, 0), mov_mr(5, -224, 0), lea_rm(6, 5, -216), lea_rm(2, 5, -224), mov_ri(0, 59), syscall(), label("rt_iso_p_cfail"), mov_ri(7, 127), mov_ri(0, 231), syscall()).

%% Send length-prefixed request over pipe, read length-prefixed reply within timeout ms, then SIGKILL and reap the worker.
xa_rt_act_emit_iso_parent_io_onto(Acc) ->
    xa_asm(Acc, label("rt_iso_p_parent"), mov_mr(5, -144, 0), lea_rm(8, 5, -128), mov_ri(9, 0), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), lea_rm(8, 5, -128), mov_ri(9, 1), mov_rx32(0, 8, 9), mov_mr(5, -168, 0), lea_rm(8, 5, -136), mov_ri(9, 0), mov_rx32(0, 8, 9), mov_mr(5, -176, 0), lea_rm(8, 5, -136), mov_ri(9, 1), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), call("rt_iso_now_ms"), mov_rm(8, 5, -104), add_rr(0, 8), mov_mr(5, -152, 0), mov_rm(8, 5, -112), lea_rm(8, 8, 20), mov_ri(9, 0), mov_rm(2, 5, -120), mov_xr32(8, 9, 2), mov_rm(7, 5, -168), mov_rr(6, 8), add_ri(2, 4), mov_rm(1, 5, -152), call("rt_iso_write_timed"), mov_mr(5, -184, 0), mov_rm(7, 5, -168), mov_ri(0, 3), syscall(), mov_rm(0, 5, -184), cmp_ri(0, -2), jcc("e", "rt_iso_p_to_cl"), cmp_ri(0, 0), jcc("l", "rt_iso_p_eof_cl"), mov_rm(7, 5, -176), mov_rm(6, 5, -112), add_ri(6, 20), mov_ri(2, 4), mov_rm(1, 5, -152), call("rt_iso_read_timed"), cmp_ri(0, -2), jcc("e", "rt_iso_p_to_cl"), cmp_ri(0, 0), jcc("l", "rt_iso_p_eof_cl"), mov_rm(8, 5, -112), lea_rm(8, 8, 20), mov_ri(9, 0), mov_rx32(2, 8, 9), cmp_ri(2, 1), jcc("l", "rt_iso_p_badrep_cl"), mov_rm(9, 5, -64), sar_ri(9, 3), cmp_ri(9, 4096), jcc("ge", "rt_iso_p_rc_lo"), mov_ri(9, 4096), label("rt_iso_p_rc_lo"), cmp_ri(9, 4194304), jcc("be", "rt_iso_p_rc_ok"), mov_ri(9, 4194304), label("rt_iso_p_rc_ok"), cmp_rr(2, 9), jcc("a", "rt_iso_p_badrep_cl"), mov_mr(5, -120, 2), mov_rm(7, 5, -176), mov_rm(6, 5, -112), add_ri(6, 24), mov_rm(1, 5, -152), call("rt_iso_read_timed"), cmp_ri(0, -2), jcc("e", "rt_iso_p_to_cl"), cmp_ri(0, 0), jcc("l", "rt_iso_p_eof_cl"), mov_rm(7, 5, -176), mov_ri(0, 3), syscall(), mov_rm(7, 5, -144), mov_ri(6, 9), mov_ri(0, 62), syscall(), mov_rm(7, 5, -144), call("rt_iso_wait_reap")).

%% Structurally validate and decode the worker's reply, verify it is #(ok val) or #(err msg), unmap IPC buffer, and return it.
xa_rt_act_emit_iso_parent_dec_onto(Acc) ->
    xa_asm(Acc, mov_mr(5, -184, 13), mov_rm(7, 5, -112), add_ri(7, 24), mov_rm(6, 5, -120), add_rr(6, 7), sub_ri(4, 32), mov_ri(1, 1024), mov_mr(4, 0, 1), mov_rm(1, 5, -64), sar_ri(1, 6), cmp_ri(1, 512), jcc("ge", "rt_iso_p_nb_lo"), mov_ri(1, 512), label("rt_iso_p_nb_lo"), cmp_ri(1, 262144), jcc("be", "rt_iso_p_nb_ok"), mov_ri(1, 262144), label("rt_iso_p_nb_ok"), mov_mr(4, 8, 1), mov_rm(1, 5, -64), sar_ri(1, 11), cmp_ri(1, 64), jcc("ge", "rt_iso_p_mb_lo"), mov_ri(1, 64), label("rt_iso_p_mb_lo"), cmp_ri(1, 65536), jcc("be", "rt_iso_p_mb_ok"), mov_ri(1, 65536), label("rt_iso_p_mb_ok"), mov_mr(4, 16, 1), mov_rr(13, 4), mov_ri(2, 0), call("rt_tcp_validate_val"), add_ri(4, 32), mov_rm(13, 5, -184), mov_rm(8, 5, -112), add_ri(8, 24), mov_rm(9, 5, -120), add_rr(8, 9), cmp_rr(0, 8), jcc("ne", "rt_iso_p_einvrep_u"), mov_rm(8, 5, -112), mov_ri(1, 1), shl_ri(1, 62), mov_rm(9, 5, -120), or_rr(9, 1), mov_mr(8, 16, 9), mov_rr(7, 8), call("rt_msg_decode"), mov_mr(5, -88, 0), mov_mr(5, -184, 2), mov_rm(7, 5, -112), mov_ri(6, 4198400), mov_ri(0, 11), syscall(), mov_rm(2, 5, -184), cmp_ri(2, 0), jcc("e", "rt_iso_p_einvrep"), mov_rm(8, 5, -88), mov_rr(0, 8), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_iso_p_emalrep"), mov_rm(0, 8, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("ne", "rt_iso_p_emalrep"), mov_rm(0, 8, 3), cmp_ri(0, 2), jcc("ne", "rt_iso_p_emalrep"), lea_rip(7, "rt_sym_ok_cstr"), mov_ri(6, 2), call("rt_intern_buf"), mov_rm(8, 5, -88), mov_rm(9, 8, 11), cmp_rr(9, 0), jcc("e", "rt_iso_p_retok"), lea_rip(7, "rt_sym_err_cstr"), mov_ri(6, 3), call("rt_intern_buf"), mov_rm(8, 5, -88), mov_rm(9, 8, 11), cmp_rr(9, 0), jcc("ne", "rt_iso_p_emalrep"), label("rt_iso_p_retok"), mov_rm(0, 5, -88), 'xa-rt-epi-onto').

%% Poll wait4(WNOHANG) up to 50 ms on premature pipe EOF, SIGKILL if stuck, and classify SIGSYS/SIGXCPU/SIGSEGV signals.
xa_rt_act_emit_iso_parent_reap_onto(Acc) ->
    xa_asm(Acc, label("rt_iso_p_eof_cl"), mov_rm(7, 5, -176), mov_ri(0, 3), syscall(), mov_ri(0, 10), mov_mr(5, -184, 0), label("rt_iso_p_wnloop"), mov_ri(0, 0), mov_mr(5, -160, 0), mov_rm(7, 5, -144), lea_rm(6, 5, -160), mov_ri(2, 1), mov_ri(10, 0), mov_ri(0, 61), syscall(), cmp_ri(0, -4), jcc("e", "rt_iso_p_wnloop"), cmp_ri(0, 0), jcc("g", "rt_iso_p_wngot"), jcc("l", "rt_iso_p_eterm_u"), mov_rm(0, 5, -184), sub_ri(0, 1), cmp_ri(0, 0), jcc("le", "rt_iso_p_wnkill"), mov_mr(5, -184, 0), mov_ri(7, 0), mov_ri(6, 0), mov_ri(2, 5), mov_ri(0, 7), syscall(), jmp("rt_iso_p_wnloop"), label("rt_iso_p_wnkill"), mov_rm(7, 5, -144), mov_ri(6, 9), mov_ri(0, 62), syscall(), mov_rm(7, 5, -144), call("rt_iso_wait_reap"), jmp("rt_iso_p_wncls"), label("rt_iso_p_wngot"), lea_rm(8, 5, -160), mov_ri(9, 0), mov_rx32(0, 8, 9), label("rt_iso_p_wncls"), and_ri(0, 127), cmp_ri(0, 31), jcc("e", "rt_iso_p_esec_u"), cmp_ri(0, 24), jcc("e", "rt_iso_p_excpu_u"), cmp_ri(0, 11), jcc("e", "rt_iso_p_esegv_u"), jmp("rt_iso_p_eterm_u")).

%% Emit timeout, invalid-reply, fork-failure, and pipe-failure cleanup paths closing fds and reaping children.
xa_rt_act_emit_iso_parent_errs_onto(Acc) ->
    xa_asm(Acc, label("rt_iso_p_to_cl"), mov_rm(7, 5, -176), mov_ri(0, 3), syscall(), mov_rm(7, 5, -144), mov_ri(6, 9), mov_ri(0, 62), syscall(), mov_rm(7, 5, -144), call("rt_iso_wait_reap"), lea_rip(7, "rt_iso_msg_timeout"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_badrep_cl"), mov_rm(7, 5, -176), mov_ri(0, 3), syscall(), mov_rm(7, 5, -144), mov_ri(6, 9), mov_ri(0, 62), syscall(), mov_rm(7, 5, -144), call("rt_iso_wait_reap"), label("rt_iso_p_einvrep_u"), lea_rip(7, "rt_iso_msg_inv_rep"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_efork"), lea_rm(8, 5, -136), mov_ri(9, 0), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), lea_rm(8, 5, -136), mov_ri(9, 1), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), lea_rm(8, 5, -128), mov_ri(9, 0), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), lea_rm(8, 5, -128), mov_ri(9, 1), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), lea_rip(7, "rt_iso_msg_fork"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_epipe1"), lea_rm(8, 5, -128), mov_ri(9, 0), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), lea_rm(8, 5, -128), mov_ri(9, 1), mov_rx32(7, 8, 9), mov_ri(0, 3), syscall(), label("rt_iso_p_epipe0"), lea_rip(7, "rt_iso_msg_pipe"), jmp("rt_iso_p_unmap_err"), fun xa_rt_act_emit_iso_parent_errs2_onto/1).

%% Map signal and validation failures to #(err msg) vectors, unmapping the 4 MiB IPC buffer when allocated.
xa_rt_act_emit_iso_parent_errs2_onto(Acc) ->
    xa_asm(Acc, label("rt_iso_p_esec_u"), lea_rip(7, "rt_iso_msg_seccomp"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_excpu_u"), lea_rip(7, "rt_iso_msg_xcpu"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_esegv_u"), lea_rip(7, "rt_iso_msg_segv"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_eterm_u"), lea_rip(7, "rt_iso_msg_term"), jmp("rt_iso_p_unmap_err"), label("rt_iso_p_eenc"), lea_rip(7, "rt_iso_msg_enc"), label("rt_iso_p_unmap_err"), mov_mr(5, -184, 7), mov_rm(7, 5, -112), mov_ri(6, 4198400), mov_ri(0, 11), syscall(), mov_rm(7, 5, -184), jmp("rt_iso_p_reterr"), label("rt_iso_p_earity"), lea_rip(7, "rt_iso_msg_arity"), jmp("rt_iso_p_reterr"), label("rt_iso_p_efn"), lea_rip(7, "rt_iso_msg_fn"), jmp("rt_iso_p_reterr"), label("rt_iso_p_eforms"), lea_rip(7, "rt_iso_msg_forms"), jmp("rt_iso_p_reterr"), label("rt_iso_p_eargs"), lea_rip(7, "rt_iso_msg_args"), jmp("rt_iso_p_reterr"), label("rt_iso_p_ecaps"), lea_rip(7, "rt_iso_msg_caps"), jmp("rt_iso_p_reterr"), label("rt_iso_p_elim"), lea_rip(7, "rt_iso_msg_limits"), jmp("rt_iso_p_reterr"), label("rt_iso_p_eenc0"), lea_rip(7, "rt_iso_msg_enc"), jmp("rt_iso_p_reterr"), label("rt_iso_p_einvrep"), lea_rip(7, "rt_iso_msg_inv_rep"), jmp("rt_iso_p_reterr"), label("rt_iso_p_emalrep"), lea_rip(7, "rt_iso_msg_mal_rep"), label("rt_iso_p_reterr"), call("rt_iso_mk_err"), 'xa-rt-epi-onto').

%% Emit rt_iso_set_rlimit: query current hard rlimit via prlimit64(302), clamp requested cap, and enforce soft=hard limit.
xa_rt_act_emit_iso_set_rlimit_onto(Acc) ->
    xa_asm(Acc, label("rt_iso_set_rlimit"), push(5), mov_rr(5, 4), sub_ri(4, 32), mov_mr(5, -24, 7), mov_mr(5, -32, 6), mov_rr(6, 7), mov_ri(7, 0), mov_ri(2, 0), lea_rm(10, 5, -16), mov_ri(0, 302), syscall(), mov_rm(8, 5, -32), cmp_ri(0, 0), jcc("ne", "rt_iso_rl_set"), mov_rm(9, 5, -8), cmp_rr(9, 8), jcc("ae", "rt_iso_rl_set"), mov_rr(8, 9), label("rt_iso_rl_set"), mov_mr(5, -16, 8), mov_mr(5, -8, 8), mov_ri(7, 0), mov_rm(6, 5, -24), lea_rm(2, 5, -16), mov_ri(10, 0), mov_ri(0, 302), syscall(), cmp_ri(0, 0), jcc("l", "rt_sw_fail_125"), mov_rr(4, 5), pop(5), ret()).

%% Emit rt_sandbox_worker_main lockdown: enforce RLIMIT_CORE/FSIZE/MEMLOCK/NOFILE/CPU/AS, PDEATHSIG, PR_SET_DUMPABLE=0, NO_NEW_PRIVS, and seccomp-BPF.
xa_rt_act_emit_iso_worker_lock_onto(Acc) ->
    xa_asm(xa_rt_act_emit_iso_set_rlimit_onto(Acc), label("rt_iso_prctl_chk"), mov_ri(2, 0), mov_ri(10, 0), mov_ri(8, 0), mov_ri(0, 157), syscall(), cmp_ri(0, 0), jcc("l", "rt_sw_fail_124"), ret(), label("rt_sandbox_worker_main"), and_ri(4, -16), push_i(0), xa_rt_pro_with(11, 112), mov_ri(7, 4), mov_ri(6, 0), call("rt_iso_set_rlimit"), mov_ri(7, 1), mov_ri(6, 0), call("rt_iso_set_rlimit"), mov_ri(7, 6), mov_ri(6, 0), call("rt_iso_set_rlimit"), mov_ri(7, 7), mov_ri(6, 4), call("rt_iso_set_rlimit"), mov_ri(7, 0), mov_ri(6, 60), call("rt_iso_set_rlimit"), mov_ri(7, 9), mov_ri(6, 536870912), call("rt_iso_set_rlimit"), mov_ri(7, 1), mov_ri(6, 9), call("rt_iso_prctl_chk"), mov_ri(7, 4), mov_ri(6, 0), call("rt_iso_prctl_chk"), mov_ri(7, 38), mov_ri(6, 1), call("rt_iso_prctl_chk"), mov_ri(0, 35), mov_mr(5, -128, 0), lea_rip(0, "rt_iso_seccomp_bpf"), mov_mr(5, -120, 0), mov_ri(7, 1), mov_ri(6, 0), lea_rm(2, 5, -128), mov_ri(0, 317), syscall(), cmp_ri(0, 0), jcc("ne", "rt_sw_fail_123")).

%% Read, structurally validate, and decode the 5-element length-prefixed sandbox request vector from stdin (fd 0).
xa_rt_act_emit_iso_worker_run_onto(Acc) ->
    xa_asm(Acc, mov_ri(0, 9), mov_ri(7, 0), mov_ri(6, 4198400), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("le", "rt_sw_fail_1"), mov_mr(5, -104, 0), mov_ri(7, 0), lea_rm(6, 0, 20), mov_ri(2, 4), call("rt_read_exact"), cmp_ri(0, 0), jcc("e", "rt_sw_fail_1"), mov_rm(8, 5, -104), lea_rm(8, 8, 20), mov_ri(9, 0), mov_rx32(2, 8, 9), cmp_ri(2, 1), jcc("l", "rt_sw_fail_1"), cmp_ri(2, 4194304), jcc("a", "rt_sw_fail_1"), mov_mr(5, -112, 2), mov_ri(7, 0), mov_rm(6, 5, -104), add_ri(6, 24), call("rt_read_exact"), cmp_ri(0, 0), jcc("e", "rt_sw_fail_1"), mov_mr(5, -136, 13), mov_rm(7, 5, -104), add_ri(7, 24), mov_rm(6, 5, -112), add_rr(6, 7), sub_ri(4, 32), mov_ri(1, 65536), mov_mr(4, 0, 1), mov_ri(1, 262144), mov_mr(4, 8, 1), mov_ri(1, 65536), mov_mr(4, 16, 1), mov_rr(13, 4), mov_ri(2, 0), call("rt_tcp_validate_val"), add_ri(4, 32), mov_rm(13, 5, -136), mov_rm(8, 5, -104), add_ri(8, 24), mov_rm(9, 5, -112), add_rr(8, 9), cmp_rr(0, 8), jcc("ne", "rt_sw_fail_1"), mov_rm(8, 5, -104), mov_ri(1, 1), shl_ri(1, 62), mov_rm(9, 5, -112), or_rr(9, 1), mov_mr(8, 16, 9), mov_rr(7, 8), call("rt_msg_decode"), cmp_ri(2, 0), jcc("e", "rt_sw_fail_1"), mov_mr(5, -40, 0), mov_rr(8, 0), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_sw_fail_1"), mov_rm(0, 8, -5), and_ri(0, 248), cmp_ri(0, 104), jcc("ne", "rt_sw_fail_1"), mov_rm(0, 8, 3), cmp_ri(0, 5), jcc("ne", "rt_sw_fail_1")).

%% Catch parse errors during isolated source-string parsing and wrap them as #(err msg) for the pipe reply.
xa_rt_act_emit_iso_worker_pcatch_onto(Acc) ->
    xa_asm(Acc, label("rt_sw_parse_catch"), mov_mr(5, -48, 0), lea_rip(7, "rt_sym_err_cstr"), mov_ri(6, 3), call("rt_intern_buf"), mov_mr(5, -40, 0), mov_ri(7, 32), call("rt_alloc"), mov_ri(2, 8296), mov_mr(0, 0, 2), mov_ri(1, 2), mov_mr(0, 8, 1), mov_rm(8, 5, -40), mov_mr(0, 16, 8), mov_rm(9, 5, -48), mov_mr(0, 24, 9), mov_rr(7, 0), call("rt_vec_rem_chk"), jmp("rt_sw_enc_reply")).

%% Parse a source-string forms input inside sandbox fuel/memory/stack limits via rt_parse_lisp before invoking the JIT sandbox.
xa_rt_act_emit_iso_worker_parse_onto(Acc) ->
    xa_asm(Acc, mov_rm(7, 5, -96), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_sw_forms_ready"), mov_rm(0, 7, 6), cmp_ri(0, 1048576), jcc("a", "rt_sw_fail_1"), mov_rm(8, 5, -64), test_ri(8, 7), jcc("ne", "rt_sw_fail_1"), sar_ri(8, 3), cmp_ri(8, 1), jcc("l", "rt_sw_fail_1"), cmp_ri(8, 67108864), jcc("g", "rt_sw_fail_1"), mov_rm(9, 5, -56), test_ri(9, 7), jcc("ne", "rt_sw_fail_1"), sar_ri(9, 3), cmp_ri(9, 1), jcc("l", "rt_sw_fail_1"), cmp_ri(9, 1000000000), jcc("g", "rt_sw_fail_1"), mov_gsr(344, 5), mov_gsr(352, 4), lea_rip(0, "rt_sw_parse_catch"), mov_gsr(360, 0), mov_gsr(376, 3), mov_gsr(384, 14), mov_gsr(392, 15), mov_ri(0, 0), mov_gsr(424, 0), mov_gsr(496, 0), mov_gsr(65528, 0), mov_gsr(416, 12), mov_gsr(328, 9), mov_gsr(336, 8), mov_gsr(368, 13), mov_gsr(408, 12), mov_rr(1, 13), sub_rr(1, 12), cmp_rr(1, 8), jcc("be", "rt_sw_pcap_ok"), mov_rr(13, 12), add_rr(13, 8), label("rt_sw_pcap_ok"), xa_rt_emit_clamp_floor_onto("rt_swpf"), mov_ri(0, 2), mov_gsr(320, 0), mov_rm(7, 5, -96), call("rt_parse_lisp"), mov_mr(5, -96, 0), mov_ri(0, 0), mov_gsr(320, 0), mov_gsr(496, 0), mov_rrip(0, "rt_main_stk_limit"), mov_gsr(504, 0), mov_gsr(65504, 0), mov_ri(0, 0), mov_gsr(424, 0), mov_rgs(13, 368), jmp("rt_sw_forms_ready"), fun xa_rt_act_emit_iso_worker_pcatch_onto/1, label("rt_sw_forms_ready")).

%% Invoke rt_b_xa_jit_sandbox with caps=none, wire-encode the reply (capping at 4 MiB), write to stdout (fd 1), and exit_group.
xa_rt_act_emit_iso_worker_fin_onto(Acc) ->
    xa_asm(Acc, lea_rip(7, "rt_iso_cstr_none"), mov_ri(6, 4), call("rt_str_from_buf"), mov_mr(5, -72, 0), mov_rm(8, 5, -40), mov_rm(0, 8, 11), mov_mr(5, -96, 0), mov_rm(0, 8, 19), mov_mr(5, -88, 0), mov_rm(0, 8, 27), mov_mr(5, -80, 0), mov_rm(0, 8, 35), mov_mr(5, -64, 0), mov_rm(0, 8, 43), mov_mr(5, -56, 0), mov_ri(0, 7), mov_mr(5, -40, 0), fun xa_rt_act_emit_iso_worker_parse_onto/1, mov_ri(7, 6), lea_rm(6, 5, -96), call("rt_b_xa_jit_sandbox"), label("rt_sw_enc_reply"), mov_mr(5, -40, 0), mov_rm(2, 5, -64), sar_ri(2, 3), cmp_ri(2, 4096), jcc("ge", "rt_sw_rc_lo"), mov_ri(2, 4096), label("rt_sw_rc_lo"), cmp_ri(2, 4194304), jcc("be", "rt_sw_rc_ok"), mov_ri(2, 4194304), label("rt_sw_rc_ok"), mov_mr(5, -112, 2), mov_rr(7, 0), mov_rm(6, 5, -104), call("rt_iso_encode_into"), cmp_ri(2, 0), jcc("e", "rt_sw_rep_big"), cmp_ri(0, 0), jcc("le", "rt_sw_rep_big"), mov_rm(8, 5, -112), cmp_rr(0, 8), jcc("be", "rt_sw_send"), label("rt_sw_rep_big"), lea_rip(7, "rt_iso_msg_rep_big"), call("rt_iso_mk_err"), mov_mr(5, -40, 0), mov_rr(7, 0), mov_rm(6, 5, -104), mov_ri(2, 4096), call("rt_iso_encode_into"), cmp_ri(2, 0), jcc("e", "rt_sw_fail_1"), label("rt_sw_send"), mov_mr(5, -112, 0), mov_rm(8, 5, -104), lea_rm(8, 8, 20), mov_ri(9, 0), mov_xr32(8, 9, 0), mov_ri(7, 1), mov_rr(6, 8), mov_rm(2, 5, -112), add_ri(2, 4), call("rt_write_all"), mov_ri(7, 0), mov_ri(0, 231), syscall(), label("rt_sw_fail_125"), mov_ri(7, 125), jmp("rt_sw_do_exit"), label("rt_sw_fail_124"), mov_ri(7, 124), jmp("rt_sw_do_exit"), label("rt_sw_fail_123"), mov_ri(7, 123), jmp("rt_sw_do_exit"), label("rt_sw_fail_1"), mov_ri(7, 1), label("rt_sw_do_exit"), mov_ri(0, 231), syscall()).

%% Assemble the OS-process + seccomp-BPF isolated sandbox parent and worker routines.
xa_rt_act_emit_iso_sandbox_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_act_emit_iso_helpers_onto(_Th1),
    _Th3 = xa_rt_act_emit_iso_time_wait_onto(_Th2),
    _Th4 = xa_rt_act_emit_iso_write_timed_onto(_Th3),
    _Th5 = xa_rt_act_emit_iso_read_timed_onto(_Th4),
    _Th6 = xa_rt_act_emit_iso_parent_val_onto(_Th5),
    _Th7 = xa_rt_act_emit_iso_parent_lim_enc_onto(_Th6),
    _Th8 = xa_rt_act_emit_iso_parent_spawn_onto(_Th7),
    _Th9 = xa_rt_act_emit_iso_parent_io_onto(_Th8),
    _Th10 = xa_rt_act_emit_iso_parent_dec_onto(_Th9),
    _Th11 = xa_rt_act_emit_iso_parent_reap_onto(_Th10),
    _Th12 = xa_rt_act_emit_iso_parent_errs_onto(_Th11),
    _Th13 = xa_rt_act_emit_iso_worker_lock_onto(_Th12),
    _Th14 = xa_rt_act_emit_iso_worker_run_onto(_Th13),
    xa_rt_act_emit_iso_worker_fin_onto(_Th14).

%% Top-level emitter assembling the entire multicore actors, binary codec, TCP transport, thread-pool, futures, and isolated sandbox runtime.
xa_rt_emit_actors_all_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_act_emit_locks_pids_onto(_Th1),
    _Th3 = xa_rt_act_emit_sec_rt_onto(_Th2),
    _Th4 = xa_rt_act_emit_msg_slab_onto(_Th3),
    _Th5 = xa_rt_act_emit_msg_enc_helpers_onto(_Th4),
    _Th6 = xa_rt_act_emit_msg_encode_onto(_Th5),
    _Th7 = xa_rt_act_emit_msg_enc_agg_onto(_Th6),
    _Th8 = xa_rt_act_emit_msg_local_ext_onto(_Th7),
    _Th9 = xa_rt_act_emit_msg_decode_onto(_Th8),
    _Th10 = xa_rt_act_emit_msg_dec_agg_onto(_Th9),
    _Th11 = xa_rt_act_emit_mdec_local_ext_onto(_Th10),
    _Th12 = xa_rt_act_emit_mailbox_onto(_Th11),
    _Th13 = xa_rt_act_emit_spawn_freeze_onto(_Th12),
    _Th14 = xa_rt_act_emit_copy_capture_onto(_Th13),
    _Th15 = xa_rt_act_emit_xfer_onto(_Th14),
    _Th16 = xa_rt_act_emit_spawn_onto(_Th15),
    _Th17 = xa_rt_act_emit_child_exit_onto(_Th16),
    _Th18 = xa_rt_act_emit_send_recv_onto(_Th17),
    _Th19 = xa_rt_act_emit_recv_timeout_mon_onto(_Th18),
    _Th20 = xa_rt_act_emit_recv_monitor_part_onto(_Th19),
    _Th21 = xa_rt_act_emit_tcp_helpers_onto(_Th20),
    _Th22 = xa_rt_act_emit_net_env_onto(_Th21),
    _Th23 = xa_rt_act_emit_net_cookie_onto(_Th22),
    _Th24 = xa_rt_act_emit_net_crypto_onto(_Th23),
    _Th25 = xa_rt_act_emit_node_listen_onto(_Th24),
    _Th26 = xa_rt_act_emit_tcp_workers_onto(_Th25),
    _Th27 = xa_rt_act_emit_node_connect_onto(_Th26),
    _Th28 = xa_rt_act_emit_pool_pmap_onto(_Th27),
    xa_rt_act_emit_iso_sandbox_onto(_Th28).

%% Alien semantics helpers

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

