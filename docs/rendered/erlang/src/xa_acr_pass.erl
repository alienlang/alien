% [Alien pure view (erlang) | 154 fns, 0 structs | 19 effectful]
-module(alien_mod).
-export([xa_acr_pg_min_fns/0, xa_acr_pg_ntasks/0, xa_acr_pg_weigh_fns/3, xa_acr_pg_group_loop/5, xa_acr_pg_cap/2, xa_acr_pg_fn_groups/2, xa_acr_pg_p/1, xa_acr_verify_mod_par/2, xa_acr_audit_and_rewrite_mod/4, xa_acr_front/4, xa_acr_inline_dec_bytes_gs/0, xa_acr_inline_dec_bytes_r15/0, xa_acr_inline_poll_x64/3, xa_acr_inline_poll_a64/2, xa_acr_extract_jtbls/4, xa_acr_cfg_all_paths/8, xa_acr_verify_post_ra_cfg_norm/4, xa_acr_verify_post_ra_cfg_opts/3, xa_acr_verify_post_ra_cfg/2, xa_acr_selftest_pass/0]).

%% Compare internal label prefixes without allocating slices for every audit or branch.
% local
xa_acr_p_starts_with_p(S, Pfx) ->
    case is_list(S) of true -> string_eq_at(S, 0, Pfx); false -> nil end.

%% Index of the last "/" in nm at or before byte i, or -1 when nm has no module qualifier there.
% local
xa_acr_p_last_slash(Nm, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(Nm, I) =:= 47) of
            true -> I;
            false -> xa_acr_p_last_slash(Nm, al_wrap((I - 1)))
        end
    end.

%% Base name of a possibly module-qualified AIR function name: the part after its last "/"
%% (`acr_net/__acr_rt_tcp_listen` -> `__acr_rt_tcp_listen`).
% local
xa_acr_p_base_name(Nm) ->
    I = xa_acr_p_last_slash(Nm, al_wrap((al_len(Nm) - 1))),
    case (I < 0) of
        true -> Nm;
        false -> al_sub(Nm, al_wrap((I + 1)), al_len(Nm))
    end.

%% Map a hook stub name to its (rt_acr_* routine, capability, exact arity) triple, or nil. Only a base name
%% that is exactly `__acr_rt_<hook>` (optionally module-qualified) is a hook: `my__acr_rt_tcp_close` and the
%% retired raw-i64 `__acr_rt_epoll_wait_fd` stay ordinary functions. The capability is the one the trusted stubs
%% declare (lib/acr_supervisor.aln: !actors, lib/acr_net.aln: !io, or the list ("io" "fs-ro") for the file
%% transfer hook, which opens paths) and the arity is the rt_acr_* routine's. Every routine here takes and
%% returns tagged vals only.
% local
xa_acr_p_hook_info(Nm) ->
    case (not is_list(Nm)) of
        true -> nil;
        false ->
            B = xa_acr_p_base_name(Nm),
            case (B =:= "__acr_rt_link") of
                true -> ["rt_acr_link", "actors", 1];
                false -> case (B =:= "__acr_rt_unlink") of
                    true -> ["rt_acr_unlink", "actors", 1];
                    false -> case (B =:= "__acr_rt_pid_alive") of
                        true -> ["rt_acr_pid_alive", "actors", 1];
                        false -> case (B =:= "__acr_rt_trap_exit") of
                            true -> ["rt_acr_trap_exit", "actors", 1];
                            false -> case (B =:= "__acr_rt_exit_signal") of
                                true -> ["rt_acr_exit_signal", "actors", 2];
                                false -> case (B =:= "__acr_rt_demonitor") of
                                    true -> ["rt_acr_demonitor", "actors", 1];
                                    false -> case (B =:= "__acr_rt_make_ref") of
                                        true -> ["rt_acr_make_ref", "actors", 0];
                                        false -> case (B =:= "__acr_rt_monotonic_ns") of
                                            true -> ["rt_acr_monotonic_ns", "io", 1];
                                            false -> case (B =:= "__acr_rt_tcp_listen") of
                                                true -> ["rt_acr_tcp_listen", "io", 1];
                                                false -> case (B =:= "__acr_rt_tcp_listen_reuseport") of
                                                    true -> ["rt_acr_tcp_listen_reuseport", "io", 1];
                                                    false -> case (B =:= "__acr_rt_tcp_accept") of
                                                        true -> ["rt_acr_tcp_accept", "io", 2];
                                                        false -> case (B =:= "__acr_rt_tcp_connect") of
                                                            true -> ["rt_acr_tcp_connect", "io", 3];
                                                            false -> case (B =:= "__acr_rt_tcp_read") of
                                                                true -> ["rt_acr_tcp_read", "io", 3];
                                                                false -> case (B =:= "__acr_rt_tcp_write") of
                                                                    true -> ["rt_acr_tcp_write", "io", 3];
                                                                    false -> case (B =:= "__acr_rt_tcp_sendfile") of
                                                                        true -> ["rt_acr_tcp_sendfile", ["io", "fs-ro"], 3];
                                                                        false -> case (B =:= "__acr_rt_tcp_close") of
                                                                            true -> ["rt_acr_tcp_close", "io", 1];
                                                                            false -> case (B =:= "__acr_rt_tcp_owner_cas") of
                                                                                true -> ["rt_acr_tcp_owner_cas", "io", 4];
                                                                                false -> case (B =:= "__acr_rt_tcp6_listen") of
                                                                                    true -> ["rt_acr_tcp6_listen", "io", 1];
                                                                                    false -> case (B =:= "__acr_rt_tcp6_listen_reuseport") of
                                                                                        true -> ["rt_acr_tcp6_listen_reuseport", "io", 1];
                                                                                        false -> case (B =:= "__acr_rt_tcp6_connect") of
                                                                                            true -> ["rt_acr_tcp6_connect", "io", 3];
                                                                                            false -> case (B =:= "__acr_rt_udp_bind") of
                                                                                                true -> ["rt_acr_udp_bind", "io", 2];
                                                                                                false -> case (B =:= "__acr_rt_udp_send_to") of
                                                                                                    true -> ["rt_acr_udp_send_to", "io", 5];
                                                                                                    false -> case (B =:= "__acr_rt_udp_recv_from") of
                                                                                                        true -> ["rt_acr_udp_recv_from", "io", 3];
                                                                                                        false -> case (B =:= "__acr_rt_udp_recv_batch") of
                                                                                                            true -> ["rt_acr_udp_recv_batch", "io", 4];
                                                                                                            false -> case (B =:= "__acr_rt_udp_send_batch") of
                                                                                                                true -> ["rt_acr_udp_send_batch", "io", 5];
                                                                                                                false -> case (B =:= "__acr_rt_udp_set_gro") of
                                                                                                                    true -> ["rt_acr_udp_set_gro", "io", 2];
                                                                                                                    false -> case (B =:= "__acr_rt_udp_send_gso") of
                                                                                                                        true -> ["rt_acr_udp_send_gso", "io", 6];
                                                                                                                        false -> case (B =:= "__acr_rt_udp_recv_gro") of
                                                                                                                            true -> ["rt_acr_udp_recv_gro", "io", 3];
                                                                                                                            false -> case (B =:= "__acr_rt_udp_close") of
                                                                                                                                true -> ["rt_acr_udp_close", "io", 1];
                                                                                                                                false -> case (B =:= "__acr_rt_recv_i64_vec") of
                                                                                                                                    true -> ["rt_acr_recv_i64_vec", "actors", 1];
                                                                                                                                    false -> case (B =:= "__acr_rt_recv_f64_vec") of
                                                                                                                                        true -> ["rt_acr_recv_f64_vec", "actors", 1];
                                                                                                                                        false -> nil
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Map a direct call/tailcall target to the hook triple of a stub that xa-acr-p-fn-name-set approved, or nil
%% for an ordinary function (user-fns maps ordinary functions to t and approved stubs to their triple).
% local
xa_acr_p_rewrite_link_hook(Nm, UserFns) ->
    case is_list(Nm) of
        true ->
            V = xa_sb_get_val(Nm, UserFns),
            case (is_list(V) andalso V =/= []) of
                true -> V;
                false -> nil
            end;
        false -> nil
    end.

%% Return t iff AIR type ty (a string or symbol) is the tagged `val` representation.
% local
xa_acr_p_val_type_p(Ty) ->
    ((not (Ty =:= nil orelse Ty =:= [])) andalso (al_str(Ty) =:= "val")).

%% Return t iff every parameter entry in params is AIR type `val` (no raw i64/f64/ptr representation).
% local
xa_acr_p_all_val_params_p(Params) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> true;
        false -> case (not (is_list(Params) andalso Params =/= [])) of
            true -> nil;
            false -> case al_truthy(xa_acr_p_val_type_p(xa_air_v_param_type(al_car(Params)))) of
                true -> xa_acr_p_all_val_params_p(al_cdr(Params));
                false -> nil
            end
        end
    end.

%% Return t iff every call-site operand in ops is a `val` SSA value or a nil/t/symbol/string immediate; raw
%% i64/f64 immediates and imm-data words fail, since a hook's rt_acr_* routine reads tagged words only.
% local
xa_acr_p_all_val_ops_p(Ops, Valtbl) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> true;
        false -> case (not (is_list(Ops) andalso Ops =/= [])) of
            true -> nil;
            false -> case ((not (xa_air_v_op_tag(al_car(Ops)) =:= 'imm-data')) andalso
                al_truthy(xa_acr_p_val_type_p(xa_air_v_op_type(al_car(Ops), Valtbl)))) of
                true -> xa_acr_p_all_val_ops_p(al_cdr(Ops), Valtbl);
                false -> nil
            end
        end
    end.

%% Return t iff an instruction's destination list is empty or one `val`, the only shapes a val-returning
%% rt_acr_* routine can fill.
% local
xa_acr_p_val_dsts_p(Dsts) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(Dsts) andalso Dsts =/= []) of
                true ->
                    case al_null(al_cdr(Dsts)) of
                        true ->
                            xa_acr_p_val_type_p(xa_air_v_dst_type(al_car(Dsts)));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Return t iff a function return list rets is exactly one `val`.
% local
xa_acr_p_val_rets_p(Rets) ->
    case (is_list(Rets) andalso Rets =/= []) of
        true ->
            case al_null(al_cdr(Rets)) of true -> xa_acr_p_val_type_p(al_car(Rets)); false -> nil end;
        false -> nil
    end.

%% Runtime capabilities required by hook triple hk under a module `--caps` allowlist: TCP/TCP6/UDP hooks
%% perform socket I/O and require `net` in addition to the stub's declared `!io` / `!fs-ro` capabilities.
% local
xa_acr_p_hook_mod_caps(Hk) ->
    Rt = al_nth(0, Hk),
    Sc = al_nth(1, Hk),
    case (Rt =:= "rt_acr_tcp_sendfile") of
        true -> ["io", "net", "fs-ro"];
        false -> case (al_truthy(xa_acr_p_starts_with_p(Rt, "rt_acr_tcp")) orelse
            al_truthy(xa_acr_p_starts_with_p(Rt, "rt_acr_udp"))) of
            true -> ["io", "net"];
            false -> case (is_list(Sc) andalso Sc =/= []) of
                true -> Sc;
                false -> [Sc]
            end
        end
    end.

%% First capability in cs not permitted by `--caps` allowlist allowed, or nil when every capability holds.
% local
xa_acr_p_first_missing_cap(Cs, Allowed) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> nil;
        false -> case al_null(xa_cap_allowed_p(al_car(Cs), Allowed)) of
            true -> al_car(Cs);
            false -> xa_acr_p_first_missing_cap(al_cdr(Cs), Allowed)
        end
    end.

%% Fail closed unless a direct call/tailcall of hook hk passes the module `--caps` allowlist, passes exactly
%% hk's arity of `val` operands and (for a call) binds at most one `val` (for a tailcall dsts-ok-p says the
%% caller returns one `val`), so the rt_acr_* routine never bypasses `--caps`, reads an unset argument register,
%% or returns into the wrong register class.
% local
xa_acr_p_check_hook_site(Hk, Tgt, Ops, DstsOkP, Valtbl, FnName, Opstr) ->
    case al_pairp(al_cdr(al_cdr(al_cdr(Hk)))) of
        true -> error(("Capability error in " ++ FnName ++ ": " ++ Tgt ++ " requires capability " ++ al_nth(3, Hk)));
        false -> case (not (xa_list_len(Ops) =:= al_nth(2, Hk))) of
            true -> error(("acr-pass: hook stub " ++ Tgt ++ " called with " ++ al_str(xa_list_len(Ops)) ++ " argument(s) in " ++ FnName ++ " (" ++ Opstr ++ "), expected " ++ al_str(al_nth(2, Hk))));
            false -> case (not al_truthy(xa_acr_p_all_val_ops_p(Ops, Valtbl))) of
                true -> error(("acr-pass: hook stub " ++ Tgt ++ " called with a non-val argument in " ++ FnName ++ " (" ++ Opstr ++ ")"));
                false -> case (not al_truthy(DstsOkP)) of
                    true -> error(("acr-pass: hook stub " ++ Tgt ++ " result is not a single val in " ++ FnName ++ " (" ++ Opstr ++ ")"));
                    false -> true
                end
            end
        end
    end.

%% Fold the capability bits of hook capability names cs onto acc (tail-recursive).
% local
xa_acr_p_hook_cap_mask_acc(Cs, Acc) ->
    case (is_list(Cs) andalso Cs =/= []) of
        true -> xa_acr_p_hook_cap_mask_acc(al_cdr(Cs), (Acc bor xa_air_cap_bit(al_car(Cs))));
        false -> Acc
    end.

%% Capability bitmask of a hook capability field: one capability name, or a list of names that must all hold.
% local
xa_acr_p_hook_cap_mask(C) ->
    case (C =:= nil orelse C =:= []) of
        true -> 0;
        false -> case (is_list(C) andalso C =/= []) of
            true -> xa_acr_p_hook_cap_mask_acc(C, 0);
            false -> xa_air_cap_bit(C)
        end
    end.

%% Append " !<name>" for every remaining hook capability name in cs onto acc (tail-recursive).
% local
xa_acr_p_hook_cap_str_acc(Cs, Acc) ->
    case (is_list(Cs) andalso Cs =/= []) of
        true -> xa_acr_p_hook_cap_str_acc(al_cdr(Cs), xa_cat3(Acc, " !", al_car(Cs)));
        false -> Acc
    end.

%% Display form ("io" or "io !fs-ro") of a hook capability field for diagnostics.
% local
xa_acr_p_hook_cap_str(C) ->
    case (C =:= nil orelse C =:= []) of
        true -> "";
        false -> case (is_list(C) andalso C =/= []) of
            true -> xa_acr_p_hook_cap_str_acc(al_cdr(C), al_car(C));
            false -> C
        end
    end.

%% Prefix the hook capability attribute ((cap <c>), or (caps <mask>) for a multi-capability hook) to a
%% rewritten call.rt/tailcall.rt attribute list, so the final AIR verification still requires the caller to
%% hold every capability the replaced stub call needed.
% local
xa_acr_p_hook_attrs(Attrs, Hk) ->
    case al_pairp(al_nth(1, Hk)) of
        true -> al_cons(["caps", xa_acr_p_hook_cap_mask(al_nth(1, Hk))], Attrs);
        false -> al_cons(["cap", al_nth(1, Hk)], Attrs)
    end.

%% Strip the internal __xa_b_ builtin-alias prefix when present.
% local
xa_acr_p_strip_b_pfx(Nm) ->
    case (is_list(Nm) andalso (al_len(Nm) >= 7) andalso (al_sub(Nm, 0, 7) =:= "__xa_b_")) of
        true -> al_sub(Nm, 7, al_len(Nm));
        false -> Nm
    end.

%% Return t iff rt-name is a stock runtime routine forbidden under the ACR green-actor runtime.
% local
xa_acr_p_forbidden_rt_p(Nm) ->
    ((Nm =:= "rt_b_xa_jit_call") orelse
        (Nm =:= "rt_b_xa_jit_sandbox") orelse
        (Nm =:= "rt_b_xa_jit_sandbox_stats") orelse
        (Nm =:= "rt_b_xa_jit_sandbox_isolated") orelse
        (Nm =:= "rt_b_mmap_file")).

%% Return t iff lbl is a stock builtin-closure label forbidden under the ACR runtime.
% local
xa_acr_p_forbidden_clo_p(Lbl) ->
    ((Lbl =:= "rt_clo_xa_jit_call") orelse
        (Lbl =:= "rt_clo_xa_jit_sandbox") orelse
        (Lbl =:= "rt_clo_xa_jit_sandbox_stats") orelse
        (Lbl =:= "rt_clo_xa_jit_sandbox_isolated") orelse
        (Lbl =:= "rt_clo_mmap_file")).

%% Return t iff bare builtin name nm (after stripping __xa_b_) is forbidden under ACR.
% local
xa_acr_p_forbidden_bare_p(Nm) ->
    ((Nm =:= "xa-jit-call") orelse
        (Nm =:= "xa-jit-sandbox") orelse
        (Nm =:= "xa-jit-sandbox-stats") orelse
        (Nm =:= "xa-jit-sandbox-isolated") orelse
        (Nm =:= "mmap-file")).

%% Return t iff symbol/label nm is a forbidden rt_b_* or rt_clo_* runtime label.
% local
xa_acr_p_forbidden_sym_p(Nm) ->
    case al_truthy(xa_acr_p_starts_with_p(Nm, "rt_")) of
        true ->
            case xa_acr_p_forbidden_rt_p(Nm) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_acr_p_forbidden_clo_p(Nm)
            end;
        false -> nil
    end.

%% Map a stock actor, dirty-I/O or clock (vDSO) call.rt/tailcall.rt target to its rt_acr_* replacement, or nil.
% local
xa_acr_p_rewrite_actor_rt(Nm) ->
    case (Nm =:= "rt_b_self") of
        true -> "rt_acr_self";
        false -> case (Nm =:= "rt_b_spawn") of
            true -> "rt_acr_spawn";
            false -> case (Nm =:= "rt_b_send") of
                true -> "rt_acr_send";
                false -> case (Nm =:= "rt_b_recv") of
                    true -> "rt_acr_recv";
                    false -> case (Nm =:= "rt_b_recv_timeout") of
                        true -> "rt_acr_recv_timeout";
                        false -> case (Nm =:= "rt_b_recv_deadline") of
                            true -> "rt_acr_recv_deadline";
                            false -> case (Nm =:= "rt_b_recv_mbox_raw") of
                                true -> "rt_acr_recv_mbox_raw";
                                false -> case (Nm =:= "rt_b_monitor") of
                                    true -> "rt_acr_monitor";
                                    false -> case (Nm =:= "rt_b_read_file") of
                                        true -> "rt_acr_io_read_file";
                                        false -> case (Nm =:= "rt_b_write_file") of
                                            true -> "rt_acr_io_write_file";
                                            false -> case (Nm =:= "rt_b_append_file") of
                                                true -> "rt_acr_io_append_file";
                                                false -> case (Nm =:= "rt_b_bytes_write_file") of
                                                    true -> "rt_acr_io_bytes_write_file";
                                                    false -> case (Nm =:= "rt_b_fd_flock") of
                                                        true -> "rt_acr_io_fd_flock";
                                                        false -> case (Nm =:= "rt_b_fd_fdatasync") of
                                                            true -> "rt_acr_io_fd_fdatasync";
                                                            false -> case (Nm =:= "rt_b_fd_fsync_dir") of
                                                                true -> "rt_acr_io_fd_fsync_dir";
                                                                false -> case (Nm =:= "rt_b_sys_stat") of
                                                                    true -> "rt_acr_io_sys_stat";
                                                                    false -> case (Nm =:= "rt_b_sys_mkdir") of
                                                                        true -> "rt_acr_io_sys_mkdir";
                                                                        false -> case (Nm =:= "rt_b_sys_rename") of
                                                                            true -> "rt_acr_io_sys_rename";
                                                                            false -> case (Nm =:= "rt_b_sys_unlink") of
                                                                                true -> "rt_acr_io_sys_unlink";
                                                                                false -> case (Nm =:= "rt_b_read_line") of
                                                                                    true -> "rt_acr_io_read_line";
                                                                                    false -> case (Nm =:= "rt_b_sys_exec") of
                                                                                        true -> "rt_acr_io_sys_exec";
                                                                                        false -> case (Nm =:= "rt_b_proc_spawn") of
                                                                                            true -> "rt_acr_io_proc_spawn";
                                                                                            false -> case (Nm =:= "rt_b_proc_write") of
                                                                                                true -> "rt_acr_io_proc_write";
                                                                                                false -> case (Nm =:= "rt_b_proc_read_line") of
                                                                                                    true -> "rt_acr_io_proc_read_line";
                                                                                                    false -> case (Nm =:= "rt_b_proc_wait") of
                                                                                                        true -> "rt_acr_io_proc_wait";
                                                                                                        false -> case (Nm =:= "rt_b_sys_lstat") of
                                                                                                            true -> "rt_acr_io_sys_lstat";
                                                                                                            false -> case (Nm =:= "rt_b_sys_readlink") of
                                                                                                                true -> "rt_acr_io_sys_readlink";
                                                                                                                false -> case (Nm =:= "rt_b_sys_getcwd") of
                                                                                                                    true -> "rt_acr_io_sys_getcwd";
                                                                                                                    false -> case (Nm =:= "rt_b_sys_readdir") of
                                                                                                                        true -> "rt_acr_io_sys_readdir";
                                                                                                                        false -> case (Nm =:= "rt_b_unix_listen") of
                                                                                                                            true -> "rt_acr_unix_listen";
                                                                                                                            false -> case (Nm =:= "rt_b_unix_connect") of
                                                                                                                                true -> "rt_acr_unix_connect";
                                                                                                                                false -> case (Nm =:= "rt_b_unix_accept") of
                                                                                                                                    true -> "rt_acr_unix_accept";
                                                                                                                                    false -> case (Nm =:= "rt_b_unix_read_line") of
                                                                                                                                        true -> "rt_acr_unix_read_line";
                                                                                                                                        false -> case (Nm =:= "rt_b_unix_read_line_bounded") of
                                                                                                                                            true -> "rt_acr_unix_read_line_bounded";
                                                                                                                                            false -> case (Nm =:= "rt_b_unix_write") of
                                                                                                                                                true -> "rt_acr_unix_write";
                                                                                                                                                false -> case (Nm =:= "rt_b_unix_write_bounded") of
                                                                                                                                                    true -> "rt_acr_unix_write_bounded";
                                                                                                                                                    false -> case (Nm =:= "rt_b_unix_close") of
                                                                                                                                                        true -> "rt_acr_unix_close";
                                                                                                                                                        false -> case (Nm =:= "rt_b_future") of
                                                                                                                                                            true -> "rt_acr_future";
                                                                                                                                                            false -> case (Nm =:= "rt_b_force") of
                                                                                                                                                                true -> "rt_acr_force";
                                                                                                                                                                false -> case (Nm =:= "rt_b_pmap") of
                                                                                                                                                                    true -> "rt_acr_pmap";
                                                                                                                                                                    false -> case (Nm =:= "rt_b_pmap_vec") of
                                                                                                                                                                        true -> "rt_acr_pmap_vec";
                                                                                                                                                                        false -> case (Nm =:= "rt_b_pfold") of
                                                                                                                                                                            true -> "rt_acr_pfold";
                                                                                                                                                                            false -> case (Nm =:= "rt_b_par_run") of
                                                                                                                                                                                true -> "rt_acr_par_run";
                                                                                                                                                                                false -> case (Nm =:= "rt_b_node_listen") of
                                                                                                                                                                                    true -> "rt_acr_node_listen";
                                                                                                                                                                                    false -> case (Nm =:= "rt_b_node_connect") of
                                                                                                                                                                                        true -> "rt_acr_node_connect";
                                                                                                                                                                                        false -> case (Nm =:= "rt_b_shm_ring_call") of
                                                                                                                                                                                            true -> "rt_acr_io_shm_ring_call";
                                                                                                                                                                                            false -> case (Nm =:= "rt_b_sys_time_ns") of
                                                                                                                                                                                                true -> "rt_acr_sys_time_ns";
                                                                                                                                                                                                false -> nil
                                                                                                                                                                                            end
                                                                                                                                                                                        end
                                                                                                                                                                                    end
                                                                                                                                                                                end
                                                                                                                                                                            end
                                                                                                                                                                        end
                                                                                                                                                                    end
                                                                                                                                                                end
                                                                                                                                                            end
                                                                                                                                                        end
                                                                                                                                                    end
                                                                                                                                                end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Map a stock actor or dirty-I/O h.clo.new target (bare, __xa_b_*, rt_b_*, or rt_clo_*) to __acr_b_*, or nil.
% local
xa_acr_p_rewrite_actor_clo(Nm) ->
    S = xa_acr_p_strip_b_pfx(Nm),
    case ((S =:= "self") orelse (S =:= "rt_b_self") orelse (S =:= "rt_clo_self")) of
        true -> "__acr_b_self";
        false -> case ((S =:= "spawn") orelse (S =:= "rt_b_spawn") orelse (S =:= "rt_clo_spawn")) of
            true -> "__acr_b_spawn";
            false -> case ((S =:= "send") orelse (S =:= "rt_b_send") orelse (S =:= "rt_clo_send")) of
                true -> "__acr_b_send";
                false -> case ((S =:= "recv") orelse (S =:= "rt_b_recv") orelse (S =:= "rt_clo_recv")) of
                    true -> "__acr_b_recv";
                    false -> case ((S =:= "recv-timeout") orelse
                        (S =:= "recv_timeout") orelse
                        (S =:= "rt_b_recv_timeout") orelse
                        (S =:= "rt_clo_recv_timeout")) of
                        true -> "__acr_b_recv_timeout";
                        false -> case ((S =:= "__xa_recv_mbox_raw") orelse
                            (S =:= "recv-mbox-raw") orelse
                            (S =:= "recv_mbox_raw") orelse
                            (S =:= "rt_b_recv_mbox_raw") orelse
                            (S =:= "rt_clo_recv_mbox_raw")) of
                            true -> "__acr_b_recv_mbox_raw";
                            false -> case ((S =:= "monitor") orelse (S =:= "rt_b_monitor") orelse (S =:= "rt_clo_monitor")) of
                                true -> "__acr_b_monitor";
                                false -> case ((S =:= "read-file") orelse
                                    (S =:= "read_file") orelse
                                    (S =:= "rt_b_read_file") orelse
                                    (S =:= "rt_clo_read_file")) of
                                    true -> "__acr_b_read_file";
                                    false -> case ((S =:= "write-file") orelse
                                        (S =:= "write_file") orelse
                                        (S =:= "rt_b_write_file") orelse
                                        (S =:= "rt_clo_write_file")) of
                                        true -> "__acr_b_write_file";
                                        false -> case ((S =:= "append-file") orelse
                                            (S =:= "append_file") orelse
                                            (S =:= "rt_b_append_file") orelse
                                            (S =:= "rt_clo_append_file")) of
                                            true -> "__acr_b_append_file";
                                            false -> case ((S =:= "bytes-write-file") orelse
                                                (S =:= "bytes_write_file") orelse
                                                (S =:= "rt_b_bytes_write_file") orelse
                                                (S =:= "rt_clo_bytes_write_file")) of
                                                true -> "__acr_b_bytes_write_file";
                                                false -> case ((S =:= "fd-flock") orelse
                                                    (S =:= "fd_flock") orelse
                                                    (S =:= "rt_b_fd_flock") orelse
                                                    (S =:= "rt_clo_fd_flock")) of
                                                    true -> "__acr_b_fd_flock";
                                                    false -> case ((S =:= "fd-fdatasync") orelse
                                                        (S =:= "fd_fdatasync") orelse
                                                        (S =:= "rt_b_fd_fdatasync") orelse
                                                        (S =:= "rt_clo_fd_fdatasync")) of
                                                        true -> "__acr_b_fd_fdatasync";
                                                        false -> case ((S =:= "fd-fsync-dir") orelse
                                                            (S =:= "fd_fsync_dir") orelse
                                                            (S =:= "rt_b_fd_fsync_dir") orelse
                                                            (S =:= "rt_clo_fd_fsync_dir")) of
                                                            true -> "__acr_b_fd_fsync_dir";
                                                            false -> case ((S =:= "sys-stat") orelse
                                                                (S =:= "sys_stat") orelse
                                                                (S =:= "rt_b_sys_stat") orelse
                                                                (S =:= "rt_clo_sys_stat")) of
                                                                true -> "__acr_b_sys_stat";
                                                                false -> case ((S =:= "sys-mkdir") orelse
                                                                    (S =:= "sys_mkdir") orelse
                                                                    (S =:= "rt_b_sys_mkdir") orelse
                                                                    (S =:= "rt_clo_sys_mkdir")) of
                                                                    true -> "__acr_b_sys_mkdir";
                                                                    false -> case ((S =:= "sys-rename") orelse
                                                                        (S =:= "sys_rename") orelse
                                                                        (S =:= "rt_b_sys_rename") orelse
                                                                        (S =:= "rt_clo_sys_rename")) of
                                                                        true -> "__acr_b_sys_rename";
                                                                        false -> case ((S =:= "sys-unlink") orelse
                                                                            (S =:= "sys_unlink") orelse
                                                                            (S =:= "rt_b_sys_unlink") orelse
                                                                            (S =:= "rt_clo_sys_unlink")) of
                                                                            true -> "__acr_b_sys_unlink";
                                                                            false -> case ((S =:= "read-line") orelse
                                                                                (S =:= "read_line") orelse
                                                                                (S =:= "rt_b_read_line") orelse
                                                                                (S =:= "rt_clo_read_line")) of
                                                                                true -> "__acr_b_read_line";
                                                                                false -> case ((S =:= "sys-exec") orelse
                                                                                    (S =:= "sys_exec") orelse
                                                                                    (S =:= "rt_b_sys_exec") orelse
                                                                                    (S =:= "rt_clo_sys_exec")) of
                                                                                    true -> "__acr_b_sys_exec";
                                                                                    false -> case ((S =:= "proc-spawn") orelse
                                                                                        (S =:= "proc_spawn") orelse
                                                                                        (S =:= "rt_b_proc_spawn") orelse
                                                                                        (S =:= "rt_clo_proc_spawn")) of
                                                                                        true -> "__acr_b_proc_spawn";
                                                                                        false -> case ((S =:= "proc-write") orelse
                                                                                            (S =:= "proc_write") orelse
                                                                                            (S =:= "rt_b_proc_write") orelse
                                                                                            (S =:= "rt_clo_proc_write")) of
                                                                                            true -> "__acr_b_proc_write";
                                                                                            false -> case ((S =:= "proc-read-line") orelse
                                                                                                (S =:= "proc_read_line") orelse
                                                                                                (S =:= "rt_b_proc_read_line") orelse
                                                                                                (S =:= "rt_clo_proc_read_line")) of
                                                                                                true -> "__acr_b_proc_read_line";
                                                                                                false -> case ((S =:= "proc-wait") orelse
                                                                                                    (S =:= "proc_wait") orelse
                                                                                                    (S =:= "rt_b_proc_wait") orelse
                                                                                                    (S =:= "rt_clo_proc_wait")) of
                                                                                                    true -> "__acr_b_proc_wait";
                                                                                                    false -> case ((S =:= "sys-lstat") orelse
                                                                                                        (S =:= "sys_lstat") orelse
                                                                                                        (S =:= "rt_b_sys_lstat") orelse
                                                                                                        (S =:= "rt_clo_sys_lstat")) of
                                                                                                        true -> "__acr_b_sys_lstat";
                                                                                                        false -> case ((S =:= "sys-readlink") orelse
                                                                                                            (S =:= "sys_readlink") orelse
                                                                                                            (S =:= "rt_b_sys_readlink") orelse
                                                                                                            (S =:= "rt_clo_sys_readlink")) of
                                                                                                            true -> "__acr_b_sys_readlink";
                                                                                                            false -> case ((S =:= "sys-getcwd") orelse
                                                                                                                (S =:= "sys_getcwd") orelse
                                                                                                                (S =:= "rt_b_sys_getcwd") orelse
                                                                                                                (S =:= "rt_clo_sys_getcwd")) of
                                                                                                                true -> "__acr_b_sys_getcwd";
                                                                                                                false -> case ((S =:= "sys-readdir") orelse
                                                                                                                    (S =:= "sys_readdir") orelse
                                                                                                                    (S =:= "rt_b_sys_readdir") orelse
                                                                                                                    (S =:= "rt_clo_sys_readdir")) of
                                                                                                                    true -> "__acr_b_sys_readdir";
                                                                                                                    false -> case ((S =:= "unix-listen") orelse
                                                                                                                        (S =:= "unix_listen") orelse
                                                                                                                        (S =:= "rt_b_unix_listen") orelse
                                                                                                                        (S =:= "rt_clo_unix_listen")) of
                                                                                                                        true -> "__acr_b_unix_listen";
                                                                                                                        false -> case ((S =:= "unix-connect") orelse
                                                                                                                            (S =:= "unix_connect") orelse
                                                                                                                            (S =:= "rt_b_unix_connect") orelse
                                                                                                                            (S =:= "rt_clo_unix_connect")) of
                                                                                                                            true -> "__acr_b_unix_connect";
                                                                                                                            false -> case ((S =:= "unix-accept") orelse
                                                                                                                                (S =:= "unix_accept") orelse
                                                                                                                                (S =:= "rt_b_unix_accept") orelse
                                                                                                                                (S =:= "rt_clo_unix_accept")) of
                                                                                                                                true -> "__acr_b_unix_accept";
                                                                                                                                false -> case ((S =:= "unix-read-line") orelse
                                                                                                                                    (S =:= "unix_read_line") orelse
                                                                                                                                    (S =:= "rt_b_unix_read_line") orelse
                                                                                                                                    (S =:= "rt_clo_unix_read_line")) of
                                                                                                                                    true -> "__acr_b_unix_read_line";
                                                                                                                                    false -> case ((S =:= "unix-read-line-bounded") orelse
                                                                                                                                        (S =:= "unix_read_line_bounded") orelse
                                                                                                                                        (S =:= "rt_b_unix_read_line_bounded") orelse
                                                                                                                                        (S =:= "rt_clo_unix_read_line_bounded")) of
                                                                                                                                        true -> "__acr_b_unix_read_line_bounded";
                                                                                                                                        false -> case ((S =:= "unix-write") orelse
                                                                                                                                            (S =:= "unix_write") orelse
                                                                                                                                            (S =:= "rt_b_unix_write") orelse
                                                                                                                                            (S =:= "rt_clo_unix_write")) of
                                                                                                                                            true -> "__acr_b_unix_write";
                                                                                                                                            false -> case ((S =:= "unix-write-bounded") orelse
                                                                                                                                                (S =:= "unix_write_bounded") orelse
                                                                                                                                                (S =:= "rt_b_unix_write_bounded") orelse
                                                                                                                                                (S =:= "rt_clo_unix_write_bounded")) of
                                                                                                                                                true -> "__acr_b_unix_write_bounded";
                                                                                                                                                false -> case ((S =:= "unix-close") orelse
                                                                                                                                                    (S =:= "unix_close") orelse
                                                                                                                                                    (S =:= "rt_b_unix_close") orelse
                                                                                                                                                    (S =:= "rt_clo_unix_close")) of
                                                                                                                                                    true -> "__acr_b_unix_close";
                                                                                                                                                    false -> case ((S =:= "future") orelse
                                                                                                                                                        (S =:= "__xa_future") orelse
                                                                                                                                                        (S =:= "rt_b_future") orelse
                                                                                                                                                        (S =:= "rt_clo_future")) of
                                                                                                                                                        true -> "__acr_b_future";
                                                                                                                                                        false -> case ((S =:= "force") orelse (S =:= "rt_b_force") orelse (S =:= "rt_clo_force")) of
                                                                                                                                                            true -> "__acr_b_force";
                                                                                                                                                            false -> case ((S =:= "pmap") orelse (S =:= "rt_b_pmap") orelse (S =:= "rt_clo_pmap")) of
                                                                                                                                                                true -> "__acr_b_pmap";
                                                                                                                                                                false -> case ((S =:= "pmap-vec") orelse
                                                                                                                                                                    (S =:= "pmap_vec") orelse
                                                                                                                                                                    (S =:= "rt_b_pmap_vec") orelse
                                                                                                                                                                    (S =:= "rt_clo_pmap_vec")) of
                                                                                                                                                                    true -> "__acr_b_pmap_vec";
                                                                                                                                                                    false -> case ((S =:= "pfold") orelse (S =:= "rt_b_pfold") orelse (S =:= "rt_clo_pfold")) of
                                                                                                                                                                        true -> "__acr_b_pfold";
                                                                                                                                                                        false -> case ((S =:= "par-run") orelse
                                                                                                                                                                            (S =:= "par_run") orelse
                                                                                                                                                                            (S =:= "__xa_par_run") orelse
                                                                                                                                                                            (S =:= "rt_b_par_run") orelse
                                                                                                                                                                            (S =:= "rt_clo_par_run")) of
                                                                                                                                                                            true -> "__acr_b_par_run";
                                                                                                                                                                            false -> case ((S =:= "node-listen") orelse
                                                                                                                                                                                (S =:= "node_listen") orelse
                                                                                                                                                                                (S =:= "rt_b_node_listen") orelse
                                                                                                                                                                                (S =:= "rt_clo_node_listen")) of
                                                                                                                                                                                true -> "__acr_b_node_listen";
                                                                                                                                                                                false -> case ((S =:= "node-connect") orelse
                                                                                                                                                                                    (S =:= "node_connect") orelse
                                                                                                                                                                                    (S =:= "rt_b_node_connect") orelse
                                                                                                                                                                                    (S =:= "rt_clo_node_connect")) of
                                                                                                                                                                                    true -> "__acr_b_node_connect";
                                                                                                                                                                                    false -> case ((S =:= "shm-ring-call") orelse
                                                                                                                                                                                        (S =:= "shm_ring_call") orelse
                                                                                                                                                                                        (S =:= "rt_b_shm_ring_call") orelse
                                                                                                                                                                                        (S =:= "rt_clo_shm_ring_call")) of
                                                                                                                                                                                        true -> "__acr_b_shm_ring_call";
                                                                                                                                                                                        false -> nil
                                                                                                                                                                                    end
                                                                                                                                                                                end
                                                                                                                                                                            end
                                                                                                                                                                        end
                                                                                                                                                                    end
                                                                                                                                                                end
                                                                                                                                                            end
                                                                                                                                                        end
                                                                                                                                                    end
                                                                                                                                                end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Return t iff lbl is a stock actor or dirty-I/O rt_clo_* label replaced by rt_acr_clo_*.
% local
xa_acr_p_actor_stock_clo_p(Lbl) ->
    ((Lbl =:= "rt_clo_self") orelse
        (Lbl =:= "rt_clo_spawn") orelse
        (Lbl =:= "rt_clo_send") orelse
        (Lbl =:= "rt_clo_recv") orelse
        (Lbl =:= "rt_clo_recv_timeout") orelse
        (Lbl =:= "rt_clo_recv_mbox_raw") orelse
        (Lbl =:= "rt_clo_monitor") orelse
        (Lbl =:= "rt_clo_read_file") orelse
        (Lbl =:= "rt_clo_write_file") orelse
        (Lbl =:= "rt_clo_append_file") orelse
        (Lbl =:= "rt_clo_bytes_write_file") orelse
        (Lbl =:= "rt_clo_sys_stat") orelse
        (Lbl =:= "rt_clo_sys_mkdir") orelse
        (Lbl =:= "rt_clo_sys_rename") orelse
        (Lbl =:= "rt_clo_sys_unlink") orelse
        (Lbl =:= "rt_clo_read_line") orelse
        (Lbl =:= "rt_clo_sys_exec") orelse
        (Lbl =:= "rt_clo_proc_spawn") orelse
        (Lbl =:= "rt_clo_proc_write") orelse
        (Lbl =:= "rt_clo_proc_read_line") orelse
        (Lbl =:= "rt_clo_proc_wait") orelse
        (Lbl =:= "rt_clo_sys_lstat") orelse
        (Lbl =:= "rt_clo_sys_readlink") orelse
        (Lbl =:= "rt_clo_sys_getcwd") orelse
        (Lbl =:= "rt_clo_sys_readdir") orelse
        (Lbl =:= "rt_clo_unix_listen") orelse
        (Lbl =:= "rt_clo_unix_connect") orelse
        (Lbl =:= "rt_clo_unix_accept") orelse
        (Lbl =:= "rt_clo_unix_read_line") orelse
        (Lbl =:= "rt_clo_unix_read_line_bounded") orelse
        (Lbl =:= "rt_clo_unix_write") orelse
        (Lbl =:= "rt_clo_unix_write_bounded") orelse
        (Lbl =:= "rt_clo_unix_close") orelse
        (Lbl =:= "rt_clo_future") orelse
        (Lbl =:= "rt_clo_force") orelse
        (Lbl =:= "rt_clo_pmap") orelse
        (Lbl =:= "rt_clo_pmap_vec") orelse
        (Lbl =:= "rt_clo_pfold") orelse
        (Lbl =:= "rt_clo_par_run") orelse
        (Lbl =:= "rt_clo_node_listen") orelse
        (Lbl =:= "rt_clo_node_connect") orelse
        (Lbl =:= "rt_clo_shm_ring_call")).

%% Test whether an h.clo.new target name resolves to a forbidden builtin (respecting user shadowing).
% local
xa_acr_p_forbidden_hclo_p(Nm, UserFns) ->
    case (not is_list(Nm)) of
        true -> nil;
        false ->
            PrefixedP = xa_acr_p_starts_with_p(Nm, "__xa_b_"),
            ShadowedP = case (not al_truthy(PrefixedP)) of true -> xa_sb_has_p(Nm, UserFns); false -> nil end,
            case al_truthy(xa_acr_p_forbidden_sym_p(Nm)) of
                true -> true;
                false -> case al_truthy(ShadowedP) of
                    true -> nil;
                    false -> Subnm = xa_acr_p_strip_b_pfx(Nm),
                    Bi = xa_builtin_info(Subnm),
                    case xa_acr_p_forbidden_bare_p(Subnm) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (not (Bi =:= nil orelse Bi =:= [])) of
                                true ->
                                    case xa_acr_p_forbidden_rt_p(al_nth(1, Bi)) of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            xa_acr_p_forbidden_clo_p(al_nth(2, Bi))
                                    end;
                                false -> nil
                            end
                    end
                end
            end
    end.

%% Push all elements of vector v onto an explicit iterative scan stack.
% local
xa_acr_p_push_vec(V, I, N, Stk) ->
    case (I >= N) of
        true -> Stk;
        false -> xa_acr_p_push_vec(V, al_wrap((I + 1)), N, al_cons(al_at(V, I), Stk))
    end.

%% Iteratively audit arbitrary S-expression data/quotes for forbidden rt_b_* or rt_clo_* symbols.
% local
xa_acr_p_audit_sexp_stk(Stk, Where) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            X = al_car(Stk),
            Rest = al_cdr(Stk),
            case is_list(X) of
                true -> case al_truthy(xa_acr_p_forbidden_sym_p(X)) of
                    true -> error(xa_cat4("acr-pass: unsupported runtime reference in ", Where, ": ", X));
                    false -> xa_acr_p_audit_sexp_stk(Rest, Where)
                end;
                false -> case is_atom(X) of
                    true -> S = al_str(X),
                    case al_truthy(xa_acr_p_forbidden_sym_p(S)) of
                        true -> error(xa_cat4("acr-pass: unsupported runtime reference in ", Where, ": ", S));
                        false -> xa_acr_p_audit_sexp_stk(Rest, Where)
                    end;
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> xa_acr_p_audit_sexp_stk([al_car(X) | al_cons(al_cdr(X), Rest)], Where);
                        false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                            true -> xa_acr_p_audit_sexp_stk(xa_acr_p_push_vec(X, 0, al_len(X), Rest), Where);
                            false -> xa_acr_p_audit_sexp_stk(Rest, Where)
                        end
                    end
                end
            end
    end.

%% Audit bclo-refs0 for forbidden closures and drop the 7 stock actor rt_clo_* entries.
% local
xa_acr_p_filter_bclo_refs(Refs, Acc) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            R = al_car(Refs),
            case al_truthy(xa_acr_p_forbidden_sym_p(R)) of
                true -> error(("acr-pass: unsupported builtin closure reference: " ++ R));
                false -> case al_truthy(xa_acr_p_actor_stock_clo_p(R)) of
                    true -> xa_acr_p_filter_bclo_refs(al_cdr(Refs), Acc);
                    false -> xa_acr_p_filter_bclo_refs(al_cdr(Refs), al_cons(R, Acc))
                end
            end
    end.

%% Return t iff AIR function fn declares capability cap, or every capability of a cap list (its caps mask,
%% which lowering takes from the source effect tags of every non-entry function, holds those bits).
% local
xa_acr_p_fn_declares_cap_p(Fn, Cap) ->
    C = xa_air_fn_caps(Fn),
    B = xa_acr_p_hook_cap_mask(Cap),
    case is_number(C) of
        true ->
            case (B > 0) of true -> xa_air_cap_allowed_p(B, C); false -> nil end;
        false -> nil
    end.

%% Return t iff a function attribute list attrs carries var-results (the function returns a variable number of values).
% local
xa_acr_p_var_results_p(Attrs) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> nil;
        false -> case (not (is_list(Attrs) andalso Attrs =/= [])) of
            true -> nil;
            false -> case (al_str(al_car(Attrs)) =:= "var-results") of
                true -> true;
                false -> xa_acr_p_var_results_p(al_cdr(Attrs))
            end
        end
    end.

%% Fail closed unless hook stub fn (hook triple hk) declares hk's capability, takes exactly hk's arity of
%% `val` parameters and returns one `val`. The stock effect checker then has required that capability of
%% every direct caller, and a wrong-arity or unboxed f64 stub can no longer hand the rt_acr_* routine an
%% unset or wrong-class argument register (or read its result from the wrong register class).
% local
xa_acr_p_check_hook_stub(Fn, Hk) ->
    Nm = xa_air_fn_name(Fn),
    Params = xa_air_fn_params(Fn),
    case (not al_truthy(xa_acr_p_fn_declares_cap_p(Fn, al_nth(1, Hk)))) of
        true -> error(xa_cat4("acr-pass: hook stub ", Nm, " must declare !", xa_acr_p_hook_cap_str(al_nth(1, Hk))));
        false -> case (not (xa_list_len(Params) =:= al_nth(2, Hk))) of
            true -> error(("acr-pass: hook stub " ++ Nm ++ " takes " ++ al_str(xa_list_len(Params)) ++ " parameter(s), expected " ++ al_str(al_nth(2, Hk))));
            false -> case (not al_truthy(xa_acr_p_all_val_params_p(Params))) of
                true -> error(xa_cat3(
    "acr-pass: hook stub ",
    Nm,
    " must take only val parameters (no raw i64/f64 representation)"
));
                false -> case ((not al_truthy(xa_acr_p_val_rets_p(xa_air_fn_rets(Fn)))) orelse
                    al_truthy(xa_acr_p_var_results_p(xa_air_fn_attrs(Fn)))) of
                    true -> error(xa_cat3("acr-pass: hook stub ", Nm, " must return a single val (no raw i64/f64 representation)"));
                    false -> true
                end
            end
        end
    end.

%% Build a membership map of all user-defined AIR-L function names in lmod. A function whose base name is a
%% supervision/TCP/UDP hook stub maps to its (rt_acr_* routine, capability, arity[, denied-cap]) tuple once
%% xa-acr-p-check-hook-stub approves it (a malformed stub fails closed); every other function maps to t.
% local
xa_acr_p_fn_name_set(Fns, ModCaps, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Fns),
            Nm = xa_air_fn_name(Fn),
            Hk = xa_acr_p_hook_info(Nm),
            case (Hk =:= nil orelse Hk =:= []) of
                true -> xa_acr_p_fn_name_set(al_cdr(Fns), ModCaps, xa_sb_put(Nm, true, Acc));
                false ->
                    _Ok = xa_acr_p_check_hook_stub(Fn, Hk),
                    Miss = case (ModCaps =:= nil orelse ModCaps =:= []) of
                        true -> nil;
                        false -> xa_acr_p_first_missing_cap(xa_acr_p_hook_mod_caps(Hk), al_cdr(ModCaps))
                    end,
                    Entry = case (Miss =:= nil orelse Miss =:= []) of
                        true -> Hk;
                        false -> [al_nth(0, Hk), al_nth(1, Hk), al_nth(2, Hk), Miss]
                    end,
                    xa_acr_p_fn_name_set(al_cdr(Fns), ModCaps, xa_sb_put(Nm, Entry, Acc))
            end
    end.

%% Audit every operand in an instruction or terminator for forbidden rt_b_* / rt_clo_* imm-sym refs.
% local
xa_acr_p_audit_ops_stk(Stk, FnName, Opstr) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            A = al_car(Stk),
            Rest = al_cdr(Stk),
            Tag = xa_air_v_op_tag(A),
            case (Tag =:= 'imm-sym') of
                true -> S = al_str(xa_air_v_op_arg1(A)),
                case al_truthy(xa_acr_p_forbidden_sym_p(S)) of
                    true -> error(xa_cat3("acr-pass: unsupported runtime symbol in ", FnName, xa_cat4(" (", Opstr, "): ", S)));
                    false -> xa_acr_p_audit_ops_stk(Rest, FnName, Opstr)
                end;
                false -> case (Tag =:= 'blk-ref') of
                    true -> xa_acr_p_audit_ops_stk(xa_append_fast(xa_air_v_op_arg2(A), Rest), FnName, Opstr);
                    false -> case (Tag =:= 'sw-arm') of
                        true -> Bref = xa_air_v_op_arg2(A),
                        xa_acr_p_audit_ops_stk(
                            case (is_list(Bref) andalso Bref =/= []) of
                                true -> al_cons(Bref, Rest);
                                false -> Rest
                            end,
                            FnName,
                            Opstr
                        );
                        false -> xa_acr_p_audit_ops_stk(Rest, FnName, Opstr)
                    end
                end
            end
    end.

%% True when a call.rt attribute list carries the lowering's (send-move "i64-vec"|"f64-vec") mark, i.e. its
%% message is a uniquely owned (`!i64-vec` / `!f64-vec`) packed vector the sender can no longer reach.
% local
xa_acr_p_send_move_attr_p(Attrs) ->
    case (not (is_list(Attrs) andalso Attrs =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Attrs)) andalso
            (al_str(al_car(al_car(Attrs))) =:= "send-move") andalso
            al_pairp(al_cdr(al_car(Attrs))) andalso
            ((al_nth(1, al_car(Attrs)) =:= "i64-vec") orelse (al_nth(1, al_car(Attrs)) =:= "f64-vec"))) of
            true -> true;
            false -> xa_acr_p_send_move_attr_p(al_cdr(Attrs))
        end
    end.

%% Audit and rewrite one AIR-L instruction of a function whose SSA value table is valtbl; returns
%% (cons new-inst delta-rewrites).
% local
xa_acr_p_rw_inst(Ins, FnName, UserFns, Valtbl) ->
    Op = xa_air_inst_op(Ins),
    Opstr = al_str(Op),
    Args = xa_air_inst_args(Ins),
    case (Opstr =:= "call.rt") of
        true -> Tgt = xa_air_v_callee_name(Args),
        case al_truthy(xa_acr_p_forbidden_sym_p(Tgt)) of
            true -> error(xa_cat4("acr-pass: unsupported runtime call in ", FnName, ": ", Tgt));
            false ->
                Rw = case ((Tgt =:= "rt_b_send") andalso al_truthy(xa_acr_p_send_move_attr_p(xa_air_inst_attrs(Ins)))) of
                    true -> "rt_acr_send_move";
                    false -> xa_acr_p_rewrite_actor_rt(Tgt)
                end,
                xa_acr_p_audit_ops_stk(
                    case (is_list(Args) andalso Args =/= []) of
                        true -> al_cdr(Args);
                        false -> nil
                    end,
                    FnName,
                    Opstr
                ),
                case (Rw =:= nil orelse Rw =:= []) of
                    true -> al_cons(Ins, 0);
                    false ->
                        al_cons(xa_air_mk_inst(
    xa_air_inst_dsts(Ins),
    Op,
    al_cons(['imm-sym', Rw], al_cdr(Args)),
    xa_air_inst_facts(Ins),
    xa_air_inst_src(Ins),
    xa_air_inst_attrs(Ins)
), 1)
                end
        end;
        false -> case ((Opstr =:= "call") orelse (Opstr =:= "call.u")) of
            true -> Tgt_1 = xa_air_v_callee_name(Args),
            xa_acr_p_audit_ops_stk(
                case (is_list(Args) andalso Args =/= []) of
                    true -> al_cdr(Args);
                    false -> nil
                end,
                FnName,
                Opstr
            ),
            Hk = xa_acr_p_rewrite_link_hook(Tgt_1, UserFns),
            case (Hk =:= nil orelse Hk =:= []) of
                true -> al_cons(Ins, 0);
                false ->
                    _Ok = xa_acr_p_check_hook_site(
                        Hk,
                        Tgt_1,
                        case (is_list(Args) andalso Args =/= []) of
                            true -> al_cdr(Args);
                            false -> nil
                        end,
                        xa_acr_p_val_dsts_p(xa_air_inst_dsts(Ins)),
                        Valtbl,
                        FnName,
                        Opstr
                    ),
                    al_cons(xa_air_mk_inst(
    xa_air_inst_dsts(Ins),
    "call.rt",
    al_cons(['imm-sym', al_nth(0, Hk)], al_cdr(Args)),
    xa_air_inst_facts(Ins),
    xa_air_inst_src(Ins),
    xa_acr_p_hook_attrs(xa_air_inst_attrs(Ins), Hk)
), 1)
            end;
            false -> case (Opstr =:= "h.clo.new") of
                true -> Tgt_2 = xa_air_v_callee_name(Args),
                case al_truthy(xa_acr_p_forbidden_hclo_p(Tgt_2, UserFns)) of
                    true -> error(xa_cat4("acr-pass: unsupported closure target in ", FnName, ": ", Tgt_2));
                    false -> case (not al_null(xa_acr_p_rewrite_link_hook(Tgt_2, UserFns))) of
                        true -> error(xa_cat4("acr-pass: hook stub used as a first-class value in ", FnName, ": ", Tgt_2));
                        false -> PrefixedP = xa_acr_p_starts_with_p(Tgt_2, "__xa_b_"),
                        ShadowedP = case (not al_truthy(PrefixedP)) of true -> xa_sb_has_p(Tgt_2, UserFns); false -> nil end,
                        Rw_1 = case al_truthy(ShadowedP) of
                            true -> nil;
                            false -> xa_acr_p_rewrite_actor_clo(Tgt_2)
                        end,
                        xa_acr_p_audit_ops_stk(
                            case (is_list(Args) andalso Args =/= []) of
                                true -> al_cdr(Args);
                                false -> nil
                            end,
                            FnName,
                            Opstr
                        ),
                        case (Rw_1 =:= nil orelse Rw_1 =:= []) of
                            true -> al_cons(Ins, 0);
                            false ->
                                al_cons(xa_air_mk_inst(
    xa_air_inst_dsts(Ins),
    Op,
    al_cons(['imm-sym', Rw_1], al_cdr(Args)),
    xa_air_inst_facts(Ins),
    xa_air_inst_src(Ins),
    xa_air_inst_attrs(Ins)
), 1)
                        end
                    end
                end;
                false -> case ((Opstr =:= "l.sym.addr") orelse (Opstr =:= "l.sym-addr")) of
                    true -> Tgt_3 = case (is_list(Args) andalso Args =/= []) of
                        true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                        false -> ""
                    end,
                    case al_truthy(xa_acr_p_forbidden_sym_p(Tgt_3)) of
                        true -> error(xa_cat4("acr-pass: unsupported l.sym.addr target in ", FnName, ": ", Tgt_3));
                        false -> case (not al_null(xa_acr_p_rewrite_link_hook(Tgt_3, UserFns))) of
                            true -> error(xa_cat4("acr-pass: hook stub used as a first-class value in ", FnName, ": ", Tgt_3));
                            false -> xa_acr_p_audit_ops_stk(Args, FnName, Opstr),
                            al_cons(Ins, 0)
                        end
                    end;
                    false -> xa_acr_p_audit_ops_stk(Args, FnName, Opstr),
                    al_cons(Ins, 0)
                end
            end
        end
    end.

%% Audit and rewrite one AIR-L terminator of a function with SSA value table valtbl and return list rets;
%% returns (cons new-term delta-rewrites).
% local
xa_acr_p_rw_term(Term, FnName, UserFns, Valtbl, Rets) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> al_cons(nil, 0);
        false ->
            Op = xa_air_term_op(Term),
            Opstr = al_str(Op),
            Args = xa_air_term_args(Term),
            case (Opstr =:= "tailcall.rt") of
                true -> Tgt = xa_air_v_callee_name(Args),
                case al_truthy(xa_acr_p_forbidden_sym_p(Tgt)) of
                    true -> error(xa_cat4("acr-pass: unsupported runtime tailcall in ", FnName, ": ", Tgt));
                    false ->
                        Rw = xa_acr_p_rewrite_actor_rt(Tgt),
                        xa_acr_p_audit_ops_stk(
                            case (is_list(Args) andalso Args =/= []) of
                                true -> al_cdr(Args);
                                false -> nil
                            end,
                            FnName,
                            Opstr
                        ),
                        case (Rw =:= nil orelse Rw =:= []) of
                            true -> al_cons(Term, 0);
                            false ->
                                al_cons(xa_air_mk_term(
    Op,
    al_cons(['imm-sym', Rw], al_cdr(Args)),
    xa_air_term_src(Term),
    xa_air_term_attrs(Term)
), 1)
                        end
                end;
                false -> case ((Opstr =:= "tailcall") orelse (Opstr =:= "tailcall.u")) of
                    true -> Tgt_1 = xa_air_v_callee_name(Args),
                    xa_acr_p_audit_ops_stk(
                        case (is_list(Args) andalso Args =/= []) of
                            true -> al_cdr(Args);
                            false -> nil
                        end,
                        FnName,
                        Opstr
                    ),
                    Hk = xa_acr_p_rewrite_link_hook(Tgt_1, UserFns),
                    case (Hk =:= nil orelse Hk =:= []) of
                        true -> al_cons(Term, 0);
                        false ->
                            _Ok = xa_acr_p_check_hook_site(
                                Hk,
                                Tgt_1,
                                case (is_list(Args) andalso Args =/= []) of
                                    true -> al_cdr(Args);
                                    false -> nil
                                end,
                                xa_acr_p_val_rets_p(Rets),
                                Valtbl,
                                FnName,
                                Opstr
                            ),
                            al_cons(xa_air_mk_term(
    "tailcall.rt",
    al_cons(['imm-sym', al_nth(0, Hk)], al_cdr(Args)),
    xa_air_term_src(Term),
    xa_acr_p_hook_attrs(xa_air_term_attrs(Term), Hk)
), 1)
                    end;
                    false -> xa_acr_p_audit_ops_stk(Args, FnName, Opstr),
                    al_cons(Term, 0)
                end
            end
    end.

%% Rewrite all instructions in a block; returns (cons new-insts-list rewrite-count).
% local
xa_acr_p_rw_insts_loop(Insts, I, N, FnName, UserFns, Valtbl, Acc, NRw) ->
    case (I >= N) of
        true -> al_cons(lists:reverse(Acc), NRw);
        false ->
            R = xa_acr_p_rw_inst(xa_air_v_inst_at(Insts, I), FnName, UserFns, Valtbl),
            xa_acr_p_rw_insts_loop(
                Insts,
                al_wrap((I + 1)),
                N,
                FnName,
                UserFns,
                Valtbl,
                al_cons(al_car(R), Acc),
                al_wrap((NRw + al_cdr(R)))
            )
    end.

%% Construct a fresh block-name to block-index map for an AIR-L function.
% local
xa_acr_p_build_blkidx(Blocks, I, Nb, Acc) ->
    case (I >= Nb) of
        true -> Acc;
        false ->
            xa_acr_p_build_blkidx(
                Blocks,
                al_wrap((I + 1)),
                Nb,
                xa_sb_put(xa_air_blk_name(xa_air_v_blk_at(Blocks, I)), I, Acc)
            )
    end.

%% Extract deduplicated target block IDs from blk-ref and sw-arm operands.
% local
xa_acr_p_collect_succ_args(Args, Blkidx, Seen, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(Seen, Acc);
        false ->
            A = al_car(Args),
            Tag = xa_air_v_op_tag(A),
            Bname = case (Tag =:= 'blk-ref') of
                true -> xa_air_v_op_arg1(A);
                false -> case (Tag =:= 'sw-arm') of
                    true -> Bref = xa_air_v_op_arg2(A),
                    case (xa_air_v_op_tag(Bref) =:= 'blk-ref') of
                        true -> xa_air_v_op_arg1(Bref);
                        false -> nil
                    end;
                    false -> nil
                end
            end,
            Bhit = case (Bname =:= nil orelse Bname =:= []) of
                true -> nil;
                false -> xa_sb_get(Bname, Blkidx)
            end,
            case ((Bhit =:= nil orelse Bhit =:= []) orelse al_truthy(xa_sb_has_p(al_cdr(Bhit), Seen))) of
                true -> xa_acr_p_collect_succ_args(al_cdr(Args), Blkidx, Seen, Acc);
                false ->
                    Bid = al_cdr(Bhit),
                    xa_acr_p_collect_succ_args(al_cdr(Args), Blkidx, xa_sb_put(Bid, true, Seen), al_cons(Bid, Acc))
            end
    end.

%% Scan block instructions for h.catch.enter and h.case outgoing block edges.
% local
xa_acr_p_collect_succ_insts(Insts, I, N, Blkidx, Seen, Acc) ->
    case (I >= N) of
        true -> al_cons(Seen, Acc);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Opstr = al_str(xa_air_inst_op(Ins)),
            case ((Opstr =:= "h.catch.enter") orelse (Opstr =:= "h.case")) of
                true ->
                    R = xa_acr_p_collect_succ_args(xa_air_inst_args(Ins), Blkidx, Seen, Acc),
                    xa_acr_p_collect_succ_insts(Insts, al_wrap((I + 1)), N, Blkidx, al_car(R), al_cdr(R));
                false -> xa_acr_p_collect_succ_insts(Insts, al_wrap((I + 1)), N, Blkidx, Seen, Acc)
            end
    end.

%% Collect deduplicated successor block IDs for one AIR-L basic block.
% local
xa_acr_p_blk_succs(Blk, Blkidx) ->
    Term = xa_air_blk_term(Blk),
    R0 = case (Term =:= nil orelse Term =:= []) of
        true -> [#{}];
        false -> xa_acr_p_collect_succ_args(xa_air_term_args(Term), Blkidx, #{}, nil)
    end,
    Insts = xa_air_blk_insts(Blk),
    R1 = xa_acr_p_collect_succ_insts(Insts, 0, xa_air_v_ninsts(Insts), Blkidx, al_car(R0), al_cdr(R0)),
    lists:reverse(al_cdr(R1)).

%% Build a map bid -> successor-bid-list for every block in an AIR-L function.
% local
xa_acr_p_build_succs_map(Blocks, I, Nb, Blkidx, Acc) ->
    case (I >= Nb) of
        true -> Acc;
        false ->
            xa_acr_p_build_succs_map(
                Blocks,
                al_wrap((I + 1)),
                Nb,
                Blkidx,
                xa_sb_put(I, xa_acr_p_blk_succs(xa_air_v_blk_at(Blocks, I), Blkidx), Acc)
            )
    end.

%% Explicit-stack 3-color DFS recording every back-edge target in headers, returning (cons state headers).
% local
xa_acr_p_find_headers_dfs(Stk, State, Headers, SuccsM) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(State, Headers);
        false ->
            Top = al_car(Stk),
            U = al_car(Top),
            Rem = al_cdr(Top),
            case (Rem =:= nil orelse Rem =:= []) of
                true -> xa_acr_p_find_headers_dfs(al_cdr(Stk), xa_sb_put(U, 2, State), Headers, SuccsM);
                false ->
                    V = al_car(Rem),
                    Stk1 = al_cons(al_cons(U, al_cdr(Rem)), al_cdr(Stk)),
                    Vhit = xa_sb_get(V, State),
                    case (Vhit =:= nil orelse Vhit =:= []) of
                        true -> Vs = xa_sb_get_val(V, SuccsM),
                        xa_acr_p_find_headers_dfs(al_cons(al_cons(V, Vs), Stk1), xa_sb_put(V, 1, State), Headers, SuccsM);
                        false -> case (al_cdr(Vhit) =:= 1) of
                            true -> xa_acr_p_find_headers_dfs(Stk1, State, xa_sb_put(V, true, Headers), SuccsM);
                            false -> xa_acr_p_find_headers_dfs(Stk1, State, Headers, SuccsM)
                        end
                    end
            end
    end.

%% Run header discovery across every block 0..nb-1 so catch-handler/unlinked regions are also covered.
% local
xa_acr_p_find_all_headers(B, Nb, State, Headers, SuccsM) ->
    case (B >= Nb) of
        true -> Headers;
        false -> case al_truthy(xa_sb_has_p(B, State)) of
            true -> xa_acr_p_find_all_headers(al_wrap((B + 1)), Nb, State, Headers, SuccsM);
            false -> Sb = xa_sb_get_val(B, SuccsM),
            R = xa_acr_p_find_headers_dfs([al_cons(B, Sb)], xa_sb_put(B, 1, State), Headers, SuccsM),
            xa_acr_p_find_all_headers(al_wrap((B + 1)), Nb, al_car(R), al_cdr(R), SuccsM)
        end
    end.

%% Fail closed if a cycle-header block carries any raw ptr-typed block parameter.
% local
xa_acr_p_check_no_ptr_params(Params, FnName, BlkName) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> true;
        false ->
            Pty = al_str(xa_air_v_param_type(al_car(Params))),
            case (Pty =:= "ptr") of
                true -> error(xa_cat4("acr-pass: cycle header has raw ptr block parameter in ", FnName, " block ", BlkName));
                false -> xa_acr_p_check_no_ptr_params(al_cdr(Params), FnName, BlkName)
            end
    end.

%% Construct the canonical AIR-L rt_acr_poll call instruction (0 dsts, GC safepoint).
% local
xa_acr_p_mk_poll_inst() ->
    xa_air_mk_inst(nil, "call.rt", [['imm-sym', "rt_acr_poll"]], nil, nil, nil).

%% Insert poll-inst immediately after any leading l.clo.self instructions in entry block 0.
% local
xa_acr_p_insert_after_clo_self(Insts, PollInst, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> lists:reverse(al_cons(PollInst, Acc));
        false ->
            Ins = al_car(Insts),
            Opstr = al_str(xa_air_inst_op(Ins)),
            case (Opstr =:= "l.clo.self") of
                true -> xa_acr_p_insert_after_clo_self(al_cdr(Insts), PollInst, al_cons(Ins, Acc));
                false -> xa_rev_prepend(Acc, al_cons(PollInst, Insts))
            end
    end.

%% Audit, rewrite, and optionally insert preemption polls across all blocks of one AIR-L function (SSA value
%% table valtbl and return list rets feed the hook call-site checks).
% local
xa_acr_p_proc_blks(Blocks, I, Nb, FnName, UserFns, Valtbl, Rets, PreemptP, Headers, PollInst, Acc, NRw, NPolls) ->
    case (I >= Nb) of
        true -> [xa_air_list_to_vec(lists:reverse(Acc)), NRw, NPolls];
        false ->
            Blk = xa_air_v_blk_at(Blocks, I),
            Bname = xa_air_blk_name(Blk),
            Bparams = xa_air_blk_params(Blk),
            Insts = xa_air_blk_insts(Blk),
            IsHdr = case al_truthy(PreemptP) of true -> xa_sb_has_p(I, Headers); false -> nil end,
            _ = case al_truthy(IsHdr) of
                true -> xa_acr_p_check_no_ptr_params(Bparams, FnName, Bname);
                false -> true
            end,
            Ir = xa_acr_p_rw_insts_loop(Insts, 0, xa_air_v_ninsts(Insts), FnName, UserFns, Valtbl, nil, 0),
            Insts1 = al_car(Ir),
            RwI = al_cdr(Ir),
            Tr = xa_acr_p_rw_term(xa_air_blk_term(Blk), FnName, UserFns, Valtbl, Rets),
            Term1 = al_car(Tr),
            RwT = al_cdr(Tr),
            NeedPoll = case al_truthy(PreemptP) of
                true ->
                    case (I =:= 0) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> IsHdr end;
                false -> nil
            end,
            Insts2 = case (not al_truthy(NeedPoll)) of
                true -> Insts1;
                false -> case (I =:= 0) of
                    true -> xa_acr_p_insert_after_clo_self(Insts1, PollInst, nil);
                    false -> al_cons(PollInst, Insts1)
                end
            end,
            Nblk = xa_air_mk_blk(I, Bname, Bparams, xa_air_list_to_vec(Insts2), Term1, xa_air_blk_attrs(Blk)),
            xa_acr_p_proc_blks(
                Blocks,
                al_wrap((I + 1)),
                Nb,
                FnName,
                UserFns,
                Valtbl,
                Rets,
                PreemptP,
                Headers,
                PollInst,
                al_cons(Nblk, Acc),
                al_wrap((NRw + al_wrap((RwI + RwT)))),
                al_wrap((NPolls + case al_truthy(NeedPoll) of
                    true -> 1;
                    false -> 0
                end))
            )
    end.

%% Process one AIR-L function: audit, rewrite actor ops, insert entry/loop polls, and rebuild via xa-air-opt-rebuild-fn.
%% Preemption first revokes the writable-versioned fast loops (xa-air-opt-loop-unforce-fn) and the loop-carried
%% writable flags (xa-air-pwf-uncarry-fn): a cycle-header poll is a GC safepoint, so no in-place store may rely on an
%% ownership proof made before it.
% local
xa_acr_p_proc_fn(Fn0, UserFns, PreemptP, PollInst) ->
    Fn = case al_truthy(PreemptP) of
        true -> xa_air_pwf_uncarry_fn(xa_air_opt_loop_unforce_fn(Fn0));
        false -> Fn0
    end,
    Fname = xa_air_fn_name(Fn),
    Blocks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blocks),
    case (Nb =< 0) of
        true -> [Fn, 0, 0];
        false ->
            Headers = case al_truthy(PreemptP) of
                true ->
                    Blkidx = xa_acr_p_build_blkidx(Blocks, 0, Nb, #{}),
                    SuccsM = xa_acr_p_build_succs_map(Blocks, 0, Nb, Blkidx, #{}),
                    xa_acr_p_find_all_headers(0, Nb, #{}, #{}, SuccsM);
                false -> #{}
            end,
            Br = xa_acr_p_proc_blks(
                Blocks,
                0,
                Nb,
                Fname,
                UserFns,
                xa_air_fn_valtbl(Fn),
                xa_air_fn_rets(Fn),
                PreemptP,
                Headers,
                PollInst,
                nil,
                0,
                0
            ),
            Nfn = xa_air_opt_rebuild_fn(Fn, al_nth(0, Br)),
            [Nfn, al_nth(1, Br), al_nth(2, Br)]
    end.

%% Process every function in lmod, accumulating rebuilt functions and rewrite/poll counts.
% local
xa_acr_p_proc_fns(Fns, UserFns, PreemptP, PollInst, Acc, NFns, NRw, NPolls) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> [lists:reverse(Acc), NFns, NRw, NPolls];
        false ->
            R = xa_acr_p_proc_fn(al_car(Fns), UserFns, PreemptP, PollInst),
            xa_acr_p_proc_fns(
                al_cdr(Fns),
                UserFns,
                PreemptP,
                PollInst,
                al_cons(al_nth(0, R), Acc),
                al_wrap((NFns + 1)),
                al_wrap((NRw + al_nth(1, R))),
                al_wrap((NPolls + al_nth(2, R)))
            )
    end.

%% Minimum function count before an ACR phase pays for the worker pool; smaller modules stay sequential.
xa_acr_pg_min_fns() ->
    48.

%% Target number of weight-balanced groups per phase: enough to balance the 8 pool threads while staying
%% below pmap-vec's 126-task direct dispatch limit (a group-split pass yields at most 2x + 1 groups).
xa_acr_pg_ntasks() ->
    48.

%% Pair every AIR function with its size weight (2 + instruction count per block) in order: (witems . total).
xa_acr_pg_weigh_fns(Fns, Acc, Tot) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(lists:reverse(Acc), Tot);
        false ->
            W = xa_air_hfn_weight(al_car(Fns)),
            xa_acr_pg_weigh_fns(al_cdr(Fns), al_cons(al_cons(W, al_car(Fns)), Acc), al_wrap((Tot + W)))
    end.

%% Split weighted items into contiguous groups in order: a group closes once it reaches cap, and an item that would
%% push a non-empty group past cap opens a new group, so heavy items run alone. Returns the groups in order.
xa_acr_pg_group_loop(Witems, Cap, Cur, CurW, Acc) ->
    case (Witems =:= nil orelse Witems =:= []) of
        true ->
            lists:reverse(case (Cur =:= nil orelse Cur =:= []) of
    true -> Acc;
    false -> al_cons(lists:reverse(Cur), Acc)
end);
        false ->
            W = al_car(al_car(Witems)),
            It = al_cdr(al_car(Witems)),
            Nw = al_wrap((CurW + W)),
            case ((not (Cur =:= nil orelse Cur =:= [])) andalso (Nw > Cap)) of
                true -> case (W >= Cap) of
                    true -> xa_acr_pg_group_loop(al_cdr(Witems), Cap, nil, 0, [[It] | al_cons(lists:reverse(Cur), Acc)]);
                    false -> xa_acr_pg_group_loop(al_cdr(Witems), Cap, [It], W, al_cons(lists:reverse(Cur), Acc))
                end;
                false -> case (Nw >= Cap) of
                    true -> xa_acr_pg_group_loop(al_cdr(Witems), Cap, nil, 0, al_cons(lists:reverse(al_cons(It, Cur)), Acc));
                    false -> xa_acr_pg_group_loop(al_cdr(Witems), Cap, al_cons(It, Cur), Nw, Acc)
                end
            end
    end.

%% Group cap for a total weight: total / ntasks, at least 1.
xa_acr_pg_cap(Tot, Ntasks) ->
    C = al_wrap(al_div(Tot, Ntasks)),
    case (C < 1) of
        true -> 1;
        false -> C
    end.

%% Partition AIR functions into contiguous weight-balanced groups for ordered pmap-vec dispatch.
xa_acr_pg_fn_groups(Fns, Ntasks) ->
    Wr = xa_acr_pg_weigh_fns(Fns, nil, 0),
    xa_acr_pg_group_loop(al_car(Wr), xa_acr_pg_cap(al_cdr(Wr), Ntasks), nil, 0, nil).

%% True when a function list is large enough for a parallel ACR phase.
xa_acr_pg_p(Fns) ->
    (xa_list_len(Fns) >= xa_acr_pg_min_fns()).

%% pmap-vec worker: audit, rewrite and poll one contiguous group of functions; returns (fns n-fns n-rw n-polls).
% local
xa_acr_p_proc_chunk(Task) ->
    xa_acr_p_proc_fns(al_nth(0, Task), al_nth(1, Task), al_nth(2, Task), al_nth(3, Task), nil, 0, 0, 0).

%% Build the proc-chunk task vector (group user-fns preempt-p poll-inst), one task per group in order.
% local
xa_acr_p_mk_proc_tasks(Groups, UserFns, PreemptP, PollInst, Acc) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_acr_p_mk_proc_tasks(
                al_cdr(Groups),
                UserFns,
                PreemptP,
                PollInst,
                al_cons([al_car(Groups), UserFns, PreemptP, PollInst], Acc)
            )
    end.

%% Concatenate proc-chunk results in group order and sum their function, rewrite and poll counts.
% local
xa_acr_p_merge_proc(ResVec, I, N, AccRev, NFns, NRw, NPolls) ->
    case (I >= N) of
        true -> [lists:reverse(AccRev), NFns, NRw, NPolls];
        false ->
            R = al_at(ResVec, I),
            xa_acr_p_merge_proc(
                ResVec,
                al_wrap((I + 1)),
                N,
                xa_rev_prepend(al_nth(0, R), AccRev),
                al_wrap((NFns + al_nth(1, R))),
                al_wrap((NRw + al_nth(2, R))),
                al_wrap((NPolls + al_nth(3, R)))
            )
    end.

%% xa-acr-p-proc-fns over contiguous weight-balanced groups in parallel: the same functions, counts and first error.
% local
xa_acr_p_proc_fns_par(Fns, UserFns, PreemptP, PollInst) ->
    case (not al_truthy(xa_acr_pg_p(Fns))) of
        true -> xa_acr_p_proc_fns(Fns, UserFns, PreemptP, PollInst, nil, 0, 0, 0);
        false ->
            Tasks = xa_acr_p_mk_proc_tasks(
                xa_acr_pg_fn_groups(Fns, xa_acr_pg_ntasks()),
                UserFns,
                PreemptP,
                PollInst,
                nil
            ),
            ResVec = pmap_vec(fun xa_acr_p_proc_chunk/1, Tasks),
            xa_acr_p_merge_proc(ResVec, 0, al_len(ResVec), nil, 0, 0, 0)
    end.

%% pmap-vec worker: verify one contiguous group of AIR functions against the shared module context, returning
%% the reversed diagnostic accumulator xa-air-v-verify-funcs-loop builds.
% local
xa_acr_verify_chunk(Task) ->
    xa_air_v_verify_funcs_loop(
        al_nth(0, Task),
        al_nth(1, Task),
        al_nth(2, Task),
        al_nth(3, Task),
        al_nth(4, Task),
        nil
    ).

%% Build the verify-chunk task vector (group mod-attrs fn-map data-map allow-priv-p) in group order.
% local
xa_acr_mk_verify_tasks(Groups, ModAttrs, FnMap, DataMap, AllowPrivP, Acc) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_acr_mk_verify_tasks(
                al_cdr(Groups),
                ModAttrs,
                FnMap,
                DataMap,
                AllowPrivP,
                al_cons([al_car(Groups), ModAttrs, FnMap, DataMap, AllowPrivP], Acc)
            )
    end.

%% Stack the reversed per-group accumulators onto acc in group order, as the sequential loop would.
% local
xa_acr_verify_merge(ResVec, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xa_acr_verify_merge(ResVec, al_wrap((I + 1)), N, xa_append_fast(al_at(ResVec, I), Acc))
    end.

%% Parallel twin of xa-air-verify-mod-opts: the same module-level data, name and entry-alias checks, then every
%% function verified in contiguous parallel groups, returning the identical (ok-p errors) result in order.
xa_acr_verify_mod_par(Mod, AllowPrivP) ->
    Funcs = xa_air_mod_funcs(Mod),
    case (not al_truthy(xa_acr_pg_p(Funcs))) of
        true -> xa_air_verify_mod_opts(Mod, AllowPrivP);
        false ->
            ModAttrs = xa_air_mod_attrs(Mod),
            Ep = case ((AllowPrivP =:= nil orelse AllowPrivP =:= []) andalso
                al_truthy(xa_air_v_has_attr_p(ModAttrs, "privileged"))) of
                true -> [("[AIR verify] " ++ (al_str(xa_air_mod_name(Mod)) ++ ": Module declares privileged attr without allow-privileged-p"))];
                false -> nil
            end,
            ModPrivP = case al_truthy(AllowPrivP) of
                true ->
                    xa_air_v_has_attr_p(ModAttrs, "privileged");
                false -> nil
            end,
            DmRes = xa_air_v_build_data_map_opts(xa_air_mod_data(Mod), #{}, ModPrivP, Ep),
            DataMap = al_car(DmRes),
            FmRes = xa_air_v_build_fn_map(Funcs, #{}, al_cdr(DmRes)),
            FnMap = al_car(FmRes),
            E1b = xa_air_v_check_all_entry_aliases(Funcs, FnMap, #{}, al_cdr(FmRes)),
            Tasks = xa_acr_mk_verify_tasks(
                xa_acr_pg_fn_groups(Funcs, xa_acr_pg_ntasks()),
                ModAttrs,
                FnMap,
                DataMap,
                AllowPrivP,
                nil
            ),
            ResVec = pmap_vec(fun xa_acr_verify_chunk/1, Tasks),
            Errs = lists:reverse(xa_acr_verify_merge(ResVec, 0, al_len(ResVec), E1b)),
            [(Errs =:= nil orelse Errs =:= []), Errs]
    end.

%% Audit lmod/cmod0b/bclo-refs0 for unsupported features, rewrite actor ops/closures, optionally
%% insert entry and loop-header rt_acr_poll calls, fix effects, and verify via stock AIR verifier.
%% Large modules audit/rewrite and verify in ordered parallel groups (same result and first error).
xa_acr_audit_and_rewrite_mod(Lmod, Cmod0b, BcloRefs0, PreemptP) ->
    _D0 = xa_acr_p_audit_sexp_stk([xa_air_mod_data(Lmod)], "lmod-data"),
    _D1 = case (Cmod0b =:= nil orelse Cmod0b =:= []) of
        true -> true;
        false -> xa_acr_p_audit_sexp_stk([xa_cmod_xcmdata(Cmod0b)], "cmod-data")
    end,
    _D2 = case (Cmod0b =:= nil orelse Cmod0b =:= []) of
        true -> true;
        false -> xa_acr_p_audit_sexp_stk([xa_cmod_xcmquos(Cmod0b)], "cmod-quotes")
    end,
    BcloNew = xa_acr_p_filter_bclo_refs(BcloRefs0, nil),
    Fns0 = xa_air_mod_funcs(Lmod),
    ModCaps = case (Cmod0b =:= nil orelse Cmod0b =:= []) of
        true -> nil;
        false -> xa_cmod_caps(Cmod0b)
    end,
    UserFns = xa_acr_p_fn_name_set(Fns0, ModCaps, #{}),
    PollInst = xa_acr_p_mk_poll_inst(),
    Pr = xa_acr_p_proc_fns_par(Fns0, UserFns, PreemptP, PollInst),
    Fns1 = xa_air_l_fix_effects_opts(al_nth(0, Pr), nil),
    LmodNew = xa_air_mk_mod(xa_air_mod_name(Lmod), xa_air_mod_data(Lmod), Fns1, xa_air_mod_attrs(Lmod)),
    Ver = xa_acr_verify_mod_par(LmodNew, nil),
    case al_null(al_nth(0, Ver)) of
        true -> error(("acr-pass: AIR verification failed: " ++ xa_be_x64_join_errs(al_nth(1, Ver))));
        false -> [LmodNew, BcloNew, [al_nth(1, Pr), al_nth(2, Pr), al_nth(3, Pr)]]
    end.

%% Lower the 8 stage-1 def chunks in order on this thread, as xa-air-m4b-par-vhl-chunk lowers each chunk, raising
%% a chunk's lowering error; returns a list of (hfuncs chunk-data data-kinds) in chunk order.
% local
xa_acr_fr_lower_chunks(Tasks, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Task = al_at(Tasks, I),
            St0 = xa_air_l_mk_st(al_nth(2, Task), #{}, nil, al_nth(0, Task)),
            St0a = xa_air_l_st_set_opts(St0, al_nth(4, Task), nil, nil, al_nth(3, Task)),
            Lr = xa_air_l_lower_defs_loop(al_nth(1, Task), St0a, nil),
            case al_truthy(xa_air_err_p(Lr)) of
                true -> error(al_cdr(Lr));
                false ->
                    ChunkData = al_cdr(al_cdr(Lr)),
                    xa_acr_fr_lower_chunks(
                        Tasks,
                        al_wrap((I + 1)),
                        N,
                        al_cons([al_car(al_cdr(Lr)), ChunkData, xa_air_h2l_build_data_kinds(ChunkData, #{})], Acc)
                    )
            end
    end.

%% Concatenate every chunk's lowered functions in chunk order.
% local
xa_acr_fr_all_hfns(Chunks, AccRev) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> lists:reverse(AccRev);
        false -> xa_acr_fr_all_hfns(al_cdr(Chunks), xa_rev_prepend(al_nth(0, al_car(Chunks)), AccRev))
    end.

%% Concatenate every chunk's AIR data in chunk order (the stage-1 module data).
% local
xa_acr_fr_all_data(Chunks, AccRev) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> lists:reverse(AccRev);
        false -> xa_acr_fr_all_data(al_cdr(Chunks), xa_rev_prepend(al_nth(1, al_car(Chunks)), AccRev))
    end.

%% Total size weight of one function group.
% local
xa_acr_fr_group_weight(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false -> xa_acr_fr_group_weight(al_cdr(Fns), al_wrap((Acc + xa_air_hfn_weight(al_car(Fns)))))
    end.

%% Push (weight . (canonical-index . task)) for every group of one chunk; returns (next-index . acc).
% local
xa_acr_fr_push_groups(Groups, Dk, Ctx, Idx, Acc) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> al_cons(Idx, Acc);
        false ->
            xa_acr_fr_push_groups(
                al_cdr(Groups),
                Dk,
                Ctx,
                al_wrap((Idx + 1)),
                al_cons([xa_acr_fr_group_weight(al_car(Groups), 0) | [Idx | [al_car(Groups) | al_cons(Dk, Ctx)]]], Acc)
            )
    end.

%% Build the weighted fused-pass tasks of all chunks in canonical (chunk, group) order.
% local
xa_acr_fr_mk_tasks(Chunks, Cap, Ctx, Idx, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            C = al_car(Chunks),
            Groups = xa_acr_pg_group_loop(al_car(xa_acr_pg_weigh_fns(al_nth(0, C), nil, 0)), Cap, nil, 0, nil),
            R = xa_acr_fr_push_groups(Groups, al_nth(2, C), Ctx, Idx, Acc),
            xa_acr_fr_mk_tasks(al_cdr(Chunks), Cap, Ctx, al_car(R), al_cdr(R))
    end.

%% Name set of the fused pass, built before the functions are optimized: every function name maps to t, or to its
%% hook triple when its base name is a hook stub. It equals the xa-acr-p-fn-name-set map of the canonical path
%% whenever every stub passes xa-acr-p-check-hook-stub, which xa-acr-fr-check-stubs applies in the pool.
% local
xa_acr_fr_name_set(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false ->
            Nm = xa_air_fn_name(al_car(Fns)),
            Hk = xa_acr_p_hook_info(Nm),
            xa_acr_fr_name_set(
                al_cdr(Fns),
                xa_sb_put(
                    Nm,
                    case (Hk =:= nil orelse Hk =:= []) of
                        true -> true;
                        false -> Hk
                    end,
                    Acc
                )
            )
    end.

%% Apply xa-acr-p-check-hook-stub to every optimized, not yet rewritten function of a group that user-fns maps to a
%% hook triple (the same function form xa-acr-p-fn-name-set checks on the canonical path); raises on a bad stub.
% local
xa_acr_fr_check_stubs(Fns, UserFns) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> true;
        false -> case al_pairp(xa_sb_get_val(xa_air_fn_name(al_car(Fns)), UserFns)) of
            true -> _Ok = xa_acr_p_check_hook_stub(al_car(Fns), xa_sb_get_val(xa_air_fn_name(al_car(Fns)), UserFns)),
            xa_acr_fr_check_stubs(al_cdr(Fns), UserFns);
            false -> xa_acr_fr_check_stubs(al_cdr(Fns), UserFns)
        end
    end.

%% pmap-vec worker of the fused pass over one group (fns data-kinds user-fns preempt-p poll-inst bclo-tbl): stock
%% AIR-H opt -> H2L -> AIR-L opt, the stage-1 JIT/builtin-closure scans of the optimized functions, the hook-stub
%% checks, then the ACR audit/rewrite/poll. Returns (rewritten-fns n-fns n-rw n-polls jit-p bclo-refs-in-first-use-order).
% local
xa_acr_fr_chunk(Task) ->
    Lfns = xa_air_par_vhl_list(al_nth(0, Task), al_nth(1, Task), nil, nil),
    JitP = case xa_air_rt_any_jit_fn_p(Lfns) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_rt_any_jit_ref_p(xa_air_rt_shake_scan_mod_fns(Lfns, nil))
    end,
    Br = xa_air_rt_collect_fns_bclos(Lfns, al_nth(5, Task), #{}, nil),
    _Stubs = xa_acr_fr_check_stubs(Lfns, al_nth(2, Task)),
    Pr = xa_acr_p_proc_fns(Lfns, al_nth(2, Task), al_nth(3, Task), al_nth(4, Task), nil, 0, 0, 0),
    [al_nth(0, Pr), al_nth(1, Pr), al_nth(2, Pr), al_nth(3, Pr), JitP, lists:reverse(al_cdr(Br))].

%% Strip weights and canonical indices from LPT-sorted tasks: (task-vec . canonical-index-list).
% local
xa_acr_fr_unzip(Sorted, TasksRev, IdxsRev) ->
    case (Sorted =:= nil orelse Sorted =:= []) of
        true -> al_cons(xa_air_list_to_vec(lists:reverse(TasksRev)), lists:reverse(IdxsRev));
        false ->
            It = al_cdr(al_car(Sorted)),
            xa_acr_fr_unzip(al_cdr(Sorted), al_cons(al_cdr(It), TasksRev), al_cons(al_car(It), IdxsRev))
    end.

%% Index pool results by canonical task index.
% local
xa_acr_fr_index_res(ResVec, P, Idxs, M) ->
    case (Idxs =:= nil orelse Idxs =:= []) of
        true -> M;
        false ->
            xa_acr_fr_index_res(
                ResVec,
                al_wrap((P + 1)),
                al_cdr(Idxs),
                xa_sb_put(al_car(Idxs), al_at(ResVec, P), M)
            )
    end.

%% Add the builtin-closure labels of one group (in first-use order) to the running first-use set.
% local
xa_acr_fr_merge_refs(Refs, Seen, Acc) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> al_cons(Seen, Acc);
        false -> case al_truthy(xa_sb_has_p(al_car(Refs), Seen)) of
            true -> xa_acr_fr_merge_refs(al_cdr(Refs), Seen, Acc);
            false -> xa_acr_fr_merge_refs(al_cdr(Refs), xa_sb_put(al_car(Refs), true, Seen), al_cons(al_car(Refs), Acc))
        end
    end.

%% Fold group results in canonical order: (rewritten-fns n-fns n-rw n-polls jit-p bclo-seen bclo-acc-rev).
% local
xa_acr_fr_fold(Rm, I, N, AccRev, NFns, NRw, NPolls, JitP, Seen, Bacc) ->
    case (I >= N) of
        true -> [lists:reverse(AccRev), NFns, NRw, NPolls, JitP, Seen, Bacc];
        false ->
            R = xa_sb_get_val(I, Rm),
            Mr = xa_acr_fr_merge_refs(al_nth(5, R), Seen, Bacc),
            xa_acr_fr_fold(
                Rm,
                al_wrap((I + 1)),
                N,
                xa_rev_prepend(al_nth(0, R), AccRev),
                al_wrap((NFns + al_nth(1, R))),
                al_wrap((NRw + al_nth(2, R))),
                al_wrap((NPolls + al_nth(3, R))),
                case JitP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(4, R) end,
                al_car(Mr),
                al_cdr(Mr)
            )
    end.

%% Fused parallel front half for a parallel-size stage 1 (see the section comment); raises on any error, which
%% xa-acr-front answers by replaying the canonical front half.
% local
xa_acr_fr_fast(Cmod0, TopFn, FnLblMap0, PreemptP, JitMsg) ->
    Sr = xa_air_l_scan_cmod(Cmod0, TopFn, nil),
    case al_truthy(xa_air_err_p(Sr)) of
        true -> error(al_cdr(Sr));
        false ->
            Defs = al_nth(1, al_cdr(Sr)),
            NDefs = xa_list_len(Defs),
            Tasks = xa_air_split_chunks_loop(
                Defs,
                0,
                8,
                al_div(NDefs, 8),
                al_mod(NDefs, 8),
                0,
                1000000,
                al_nth(0, al_cdr(Sr)),
                TopFn,
                xa_air_l_cmod_pure_clo_p(Cmod0, true),
                nil,
                nil,
                nil
            ),
            Chunks = xa_acr_fr_lower_chunks(Tasks, 0, al_len(Tasks), nil),
            Hfns = xa_acr_fr_all_hfns(Chunks, nil),
            ModData = xa_acr_fr_all_data(Chunks, nil),
            BcloTbl = xa_air_rt_bclo_table(),
            Ctx = [xa_acr_fr_name_set(Hfns, #{}), PreemptP, xa_acr_p_mk_poll_inst(), BcloTbl],
            Cap = xa_acr_pg_cap(al_cdr(xa_acr_pg_weigh_fns(Hfns, nil, 0)), xa_acr_pg_ntasks()),
            Wtasks = xa_acr_fr_mk_tasks(Chunks, Cap, Ctx, 0, nil),
            Uz = xa_acr_fr_unzip(xa_air_wsort_desc(Wtasks), nil, nil),
            ResVec = pmap_vec(fun xa_acr_fr_chunk/1, al_car(Uz)),
            Fr = xa_acr_fr_fold(
                xa_acr_fr_index_res(ResVec, 0, al_cdr(Uz), #{}),
                0,
                al_len(ResVec),
                nil,
                0,
                0,
                0,
                nil,
                #{},
                nil
            ),
            Lfns = al_nth(0, Fr),
            FnLblMap = xa_air_reg_lifted_lams_loop(Lfns, FnLblMap0, 0),
            Cmod0b = xa_air_emit_lam_clos(Lfns, FnLblMap, TopFn, Cmod0),
            DataMap = xa_air_build_data_map_loop(ModData, #{}),
            B1 = xa_air_rt_scan_sexp_bclos(ModData, BcloTbl, al_nth(5, Fr), al_nth(6, Fr)),
            case (al_truthy(al_nth(4, Fr)) orelse al_truthy(xa_air_rt_any_jit_ref_p(al_cdr(B1)))) of
                true -> error(JitMsg);
                false ->
                    B2 = xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(Cmod0b), BcloTbl, al_car(B1), al_cdr(B1)),
                    B3 = xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(Cmod0b), BcloTbl, al_car(B2), al_cdr(B2)),
                    _D0 = xa_acr_p_audit_sexp_stk([ModData], "lmod-data"),
                    _D1 = xa_acr_p_audit_sexp_stk([xa_cmod_xcmdata(Cmod0b)], "cmod-data"),
                    _D2 = xa_acr_p_audit_sexp_stk([xa_cmod_xcmquos(Cmod0b)], "cmod-quotes"),
                    BcloNew = xa_acr_p_filter_bclo_refs(lists:reverse(al_cdr(B3)), nil),
                    Lmod1 = xa_air_mk_mod("module", ModData, xa_air_l_fix_effects_opts(Lfns, nil), ["target-independent"]),
                    Ver = xa_acr_verify_mod_par(Lmod1, nil),
                    case al_null(al_nth(0, Ver)) of
                        true -> error(("acr-pass: AIR verification failed: " ++ xa_be_x64_join_errs(al_nth(1, Ver))));
                        false -> [TopFn, FnLblMap, Cmod0b, DataMap, Lmod1, BcloNew, [al_nth(1, Fr), al_nth(2, Fr), al_nth(3, Fr)]]
                    end
            end
    end.

%% Canonical front half from a prepared module: the stock stage-1 body after frontend preparation (parallel
%% 8-chunk or sequential lowering exactly as xa-air-m4b-stage1-user), the JIT-host rejection with jit-msg, and
%% xa-acr-audit-and-rewrite-mod. Returns (top-fn fn-lbl-map cmod0b data-map lmod1 bclo-refs1 stats).
% local
xa_acr_fr_seq(Cmod0, TopFn, FnLblMap0, ParP, PreemptP, JitMsg) ->
    ResPr = case al_truthy(ParP) of
        true ->
            Sr = xa_air_l_scan_cmod(Cmod0, TopFn, nil),
            case al_truthy(xa_air_err_p(Sr)) of
                true -> error(al_cdr(Sr));
                false ->
                    FnSigs = al_nth(0, al_cdr(Sr)),
                    Defs = al_nth(1, al_cdr(Sr)),
                    PureClo = xa_air_l_cmod_pure_clo_p(Cmod0, true),
                    NDefs = xa_list_len(Defs),
                    Nworkers = 8,
                    Qd = al_div(NDefs, Nworkers),
                    Rd = al_mod(NDefs, Nworkers),
                    Tasks = xa_air_split_chunks_loop(
                        Defs,
                        0,
                        Nworkers,
                        Qd,
                        Rd,
                        0,
                        1000000,
                        FnSigs,
                        TopFn,
                        PureClo,
                        nil,
                        nil,
                        nil
                    ),
                    ResVec = pmap_vec('xa-air-m4b-par-vhl-chunk', Tasks),
                    Mpr = xa_air_merge_lower_chunks(ResVec, 0, nil, nil),
                    Lfuncs = al_car(Mpr),
                    ModData = al_cdr(Mpr),
                    FnLblMap = xa_air_reg_lifted_lams_loop(Lfuncs, FnLblMap0, 0),
                    Cmod0b = xa_air_emit_lam_clos(Lfuncs, FnLblMap, TopFn, Cmod0),
                    DataMap = xa_air_build_data_map_loop(ModData, #{}),
                    Lmod = xa_air_mk_mod("module", ModData, Lfuncs, ["target-independent"]),
                    [FnLblMap, Cmod0b, DataMap, Lmod]
            end;
        false ->
            Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["module", true, nil]),
            Hmod = case al_truthy(xa_air_err_p(Lr)) of
                true -> error(al_cdr(Lr));
                false -> al_cdr(Lr)
            end,
            ModData_1 = xa_air_mod_data(Hmod),
            DataMap_1 = xa_air_build_data_map_loop(ModData_1, #{}),
            Lmod_1 = xa_air_opt_compile_hmod(nil, Hmod),
            Lfuncs_1 = xa_air_mod_funcs(Lmod_1),
            FnLblMap_1 = xa_air_reg_lifted_lams_loop(Lfuncs_1, FnLblMap0, 0),
            Cmod0b_1 = xa_air_emit_lam_clos(Lfuncs_1, FnLblMap_1, TopFn, Cmod0),
            [FnLblMap_1, Cmod0b_1, DataMap_1, Lmod_1]
    end,
    FnLblMap_2 = al_nth(0, ResPr),
    Cmod0b_2 = al_nth(1, ResPr),
    Lmod_2 = al_nth(3, ResPr),
    case al_truthy(xa_air_rt_mod_uses_jit_p(Lmod_2)) of
        true -> error(JitMsg);
        false ->
            PassRes = xa_acr_audit_and_rewrite_mod(
                Lmod_2,
                Cmod0b_2,
                xa_air_rt_collect_bclo_refs(Lmod_2, Cmod0b_2),
                PreemptP
            ),
            [
                TopFn,
                FnLblMap_2,
                Cmod0b_2,
                al_nth(2, ResPr),
                al_nth(0, PassRes),
                al_nth(1, PassRes),
                al_nth(2, PassRes)
            ]
    end.

%% ACR front half shared by the x86-64 and AArch64 pipelines: prepare the user module once (as stock stage 1 does),
%% then take the fused parallel fast path for parallel-size programs, replaying the canonical front half on any
%% fast-path error; returns (top-fn fn-lbl-map cmod0b data-map lmod1 bclo-refs1 stats).
% !caps: (!jit !io !try)
xa_acr_front(Forms, O2P, PreemptP, JitMsg) ->
    Cmod00 = xa_air_prep_cmod_opts(Forms, "all", true, nil, true, O2P, nil, nil, true),
    Cmod0 = case al_truthy(PreemptP) of
        true -> xa_cmod_with_acr_preempt(Cmod00);
        false -> Cmod00
    end,
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    NF0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(Cmod0)) + xa_list_len(xa_cmod_xcmtops(Cmod0)))),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Sb = xa_cmod_sandbox_p(Cmod0),
    ParP = ((Sb =:= nil orelse Sb =:= []) andalso al_null(xa_cmod_caps(Cmod0)) andalso (NF0 >= 160)),
    case (not al_truthy(ParP)) of
        true -> xa_acr_fr_seq(Cmod0, TopFn, FnLblMap0, nil, PreemptP, JitMsg);
        false ->
            R = al_try(fun() -> xa_acr_fr_fast(Cmod0, TopFn, FnLblMap0, PreemptP, JitMsg) end),
            case (al_at(R, 0) =:= ok) of
                true -> al_at(R, 1);
                false -> xa_acr_fr_seq(Cmod0, TopFn, FnLblMap0, true, PreemptP, JitMsg)
            end
    end.

%% Return t iff external jump target lbl is a known noreturn error trap or unwind/guard exit.
% local
xa_acr_cfg_known_trap_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case xa_acr_p_starts_with_p(Lbl, "rt_err_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_acr_p_starts_with_p(Lbl, "rt_prim_oob") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xa_acr_p_starts_with_p(Lbl, "rt_tail_guard") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    ((Lbl =:= "rt_div_zero") orelse
                                        (Lbl =:= "rt_fatal_str") orelse
                                        (Lbl =:= "rt_gc_oom") orelse
                                        (Lbl =:= "rt_sb_stack_err") orelse
                                        (Lbl =:= "rt_sb_cap_err") orelse
                                        (Lbl =:= "rt_sandbox_fuel_err") orelse
                                        (Lbl =:= "rt_b_error") orelse
                                        (Lbl =:= "rt_unwind_return"))
                            end
                    end
            end;
        false -> nil
    end.

%% Update jump-table register tracking state across one non-terminating instruction using a strict
%% whitelist matching xa-be-x64-emit-switch-jtbl so no clobber can spoof a jump-table dispatch.
% local
xa_acr_cfg_step_jtbl(Op, Ins, Jst) ->
    case (Op =:= 15) of
        true -> R = al_nth(1, Ins),
        Lbl = al_nth(2, Ins),
        case (is_list(Lbl) andalso al_truthy(xa_acr_p_starts_with_p(Lbl, "xjtbl_"))) of
            true -> [lea, R, Lbl];
            false -> nil
        end;
        false -> case (Op =:= 44) of
            true -> Dst = al_nth(1, Ins),
            Base = al_nth(2, Ins),
            case ((is_list(Jst) andalso Jst =/= []) andalso
                (al_car(Jst) =:= lea) andalso
                (al_nth(1, Jst) =:= Dst) andalso
                (al_nth(1, Jst) =:= Base)) of
                true -> [loaded, Dst, al_nth(2, Jst)];
                false -> nil
            end;
            false -> case ((Op =:= 1) orelse
                ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5)) orelse
                (Op =:= 4) orelse
                (((Op =:= 163) orelse (Op =:= 27)) andalso (al_nth(1, Ins) =:= al_nth(2, Ins)))) of
                true -> case ((is_list(Jst) andalso Jst =/= []) andalso
                    (al_car(Jst) =:= loaded) andalso
                    (not (al_nth(1, Jst) =:= al_nth(1, Ins)))) of
                    true -> Jst;
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Exact 10-byte x86-64 GS-mode reduction decrement: sub qword ptr gs:[122880], 1.
xa_acr_inline_dec_bytes_gs() ->
    bytes_concat([bytes_u32(746801253), bytes_byte(37), bytes_u32(122880), bytes_byte(1)]).

%% Exact 8-byte x86-64 tc-r15 reduction decrement: sub qword ptr [r15 + 122880], 1.
xa_acr_inline_dec_bytes_r15() ->
    bytes_concat([bytes_byte(73), bytes_byte(131), bytes_byte(175), bytes_u32(122880), bytes_byte(1)]).

%% Extract the function's entry label string for globally unique inline-poll local labels, falling back to fname.
% local
xa_acr_fn_poll_tag(Ir, Fname) ->
    case ((is_list(Ir) andalso Ir =/= []) andalso
        al_pairp(al_car(Ir)) andalso
        ((al_car(al_car(Ir)) =:= 0) orelse (al_car(al_car(Ir)) =:= lbl)) andalso
        al_pairp(al_cdr(al_car(Ir))) andalso
        is_list(al_nth(1, al_car(Ir)))) of
        true -> al_nth(1, al_car(Ir));
        false -> Fname
    end.

%% Rewrite every (9 "rt_acr_poll") in normalized x86-64 IR into an inline 2-instruction decrement+jcc
%% fast path with a cold (call "rt_acr_poll_slow") stub appended at the function tail.
% local
xa_acr_inline_poll_x64_loop(Xs, Tag, DecB, Idx, Acc, Stubs, Orig) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case (Stubs =:= nil orelse Stubs =:= []) of
                true -> Orig;
                false -> xa_append_fast(lists:reverse(Acc), lists:reverse(Stubs))
            end;
        false ->
            Ins = al_car(Xs),
            case ((is_list(Ins) andalso Ins =/= []) andalso
                (al_car(Ins) =:= 9) andalso
                al_pairp(al_cdr(Ins)) andalso
                (al_nth(1, Ins) =:= "rt_acr_poll")) of
                true ->
                    Sfx = (Tag ++ ("_" ++ al_str(Idx))),
                    ColdLbl = (".Lacr_p_" ++ Sfx),
                    ResLbl = (".Lacr_pr_" ++ Sfx),
                    Acc1 = [[0, ResLbl] | [[5, "le", ColdLbl] | al_cons([48, DecB], Acc)]],
                    St1 = [[7, ResLbl] | [[9, "rt_acr_poll_slow"] | al_cons([0, ColdLbl], Stubs)]],
                    xa_acr_inline_poll_x64_loop(al_cdr(Xs), Tag, DecB, al_wrap((Idx + 1)), Acc1, St1, Orig);
                false -> xa_acr_inline_poll_x64_loop(al_cdr(Xs), Tag, DecB, Idx, al_cons(Ins, Acc), Stubs, Orig)
            end
    end.

%% Inline preemption fast paths in compiled x86-64 user function IR (GS mode when r15-p is nil, tc-r15 when truthy).
xa_acr_inline_poll_x64(Ir, Fname, R15P) ->
    xa_acr_inline_poll_x64_loop(
        Ir,
        xa_acr_fn_poll_tag(Ir, Fname),
        case al_truthy(R15P) of
            true -> xa_acr_inline_dec_bytes_r15();
            false -> xa_acr_inline_dec_bytes_gs()
        end,
        0,
        nil,
        nil,
        Ir
    ).

%% Rewrite every (bl "rt_acr_poll") in AArch64 user IR into an inline TC+122880 decrement+bcond fast path
%% using IP0/IP1 scratch regs (x16/x17) with a cold (bl "rt_acr_poll_slow") stub appended at the function tail.
% local
xa_acr_inline_poll_a64_loop(Xs, Tag, Idx, Acc, Stubs, Orig) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case (Stubs =:= nil orelse Stubs =:= []) of
                true -> Orig;
                false -> xa_append_fast(lists:reverse(Acc), lists:reverse(Stubs))
            end;
        false ->
            Ins = al_car(Xs),
            case ((is_list(Ins) andalso Ins =/= []) andalso
                (al_car(Ins) =:= bl) andalso
                al_pairp(al_cdr(Ins)) andalso
                (al_nth(1, Ins) =:= "rt_acr_poll")) of
                true ->
                    Sfx = (Tag ++ ("_" ++ al_str(Idx))),
                    ColdLbl = (".Lacr_p_" ++ Sfx),
                    ResLbl = (".Lacr_pr_" ++ Sfx),
                    Acc1 = [[lbl, ResLbl] | [[bcond, "le", ColdLbl] | [['str-x', 17, 16, 0] | [['subs-i', 17, 17, 1] | [['ldr-x', 17, 16, 0] | al_cons(['add-i12', 16, 28, 30], Acc)]]]]],
                    St1 = [[b, ResLbl] | [[bl, "rt_acr_poll_slow"] | al_cons([lbl, ColdLbl], Stubs)]],
                    xa_acr_inline_poll_a64_loop(al_cdr(Xs), Tag, al_wrap((Idx + 1)), Acc1, St1, Orig);
                false -> xa_acr_inline_poll_a64_loop(al_cdr(Xs), Tag, Idx, al_cons(Ins, Acc), Stubs, Orig)
            end
    end.

%% Inline preemption fast paths in compiled AArch64 user function IR.
xa_acr_inline_poll_a64(Ir, Fname) ->
    xa_acr_inline_poll_a64_loop(Ir, xa_acr_fn_poll_tag(Ir, Fname), 0, nil, nil, Ir).

%% True iff normalized x86-64 instruction ins is the exact active-mode reduction decrement byte sequence.
% local
xa_acr_cfg_inline_dec_p(Ins, DecB) ->
    ((is_list(Ins) andalso Ins =/= []) andalso
        (al_car(Ins) =:= 48) andalso
        al_pairp(al_cdr(Ins)) andalso
        is_list(al_nth(1, Ins)) andalso
        (al_nth(1, Ins) =:= DecB)).

%% Pre-scan normalized x86-64 IR for exact cold poll stubs: (0 .L...) (9 "rt_acr_poll_slow") (7|8 resume-lbl).
%% Duplicate or malformed label definitions are marked 'bad so no spoofed stub can ever validate a poll site.
% local
xa_acr_cfg_scan_cold_stubs(Xs, AddrRefs, Cm) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Cm;
        false ->
            Ins = al_car(Xs),
            Rest = al_cdr(Xs),
            case ((is_list(Ins) andalso Ins =/= []) andalso (al_car(Ins) =:= 0) andalso al_pairp(al_cdr(Ins))) of
                true ->
                    Lbl = al_nth(1, Ins),
                    case al_truthy(xa_sb_has_p(Lbl, Cm)) of
                        true -> xa_acr_cfg_scan_cold_stubs(Rest, AddrRefs, xa_sb_put(Lbl, bad, Cm));
                        false -> case (is_list(Lbl) andalso
                            al_truthy(xa_acr_p_starts_with_p(Lbl, ".L")) andalso
                            (not al_truthy(xa_sb_has_p(Lbl, AddrRefs))) andalso
                            (is_list(Rest) andalso Rest =/= []) andalso
                            al_pairp(al_cdr(Rest)) andalso
                            (al_car(Rest) =:= [9, "rt_acr_poll_slow"]) andalso
                            al_pairp(al_car(al_cdr(Rest))) andalso
                            ((al_car(al_car(al_cdr(Rest))) =:= 7) orelse (al_car(al_car(al_cdr(Rest))) =:= 8)) andalso
                            al_pairp(al_cdr(al_car(al_cdr(Rest)))) andalso
                            al_truthy(xa_acr_cfg_local_lbl_p(al_nth(1, al_car(al_cdr(Rest)))))) of
                            true -> xa_acr_cfg_scan_cold_stubs(
                                Rest,
                                AddrRefs,
                                xa_sb_put(Lbl, al_cons(ok, al_nth(1, al_car(al_cdr(Rest)))), Cm)
                            );
                            false -> xa_acr_cfg_scan_cold_stubs(Rest, AddrRefs, xa_sb_put(Lbl, bad, Cm))
                        end
                    end;
                false -> xa_acr_cfg_scan_cold_stubs(Rest, AddrRefs, Cm)
            end
    end.

%% Match a verified x86-64 inline poll fast path: exact dec + (5|6 "le" cold) + (0 resume) with matching cold stub.
%% Returns resume-lbl on exact match, or nil.
% local
xa_acr_cfg_match_inline_poll(Ins, Rest, ColdMap, DecB) ->
    case (al_truthy(xa_acr_cfg_inline_dec_p(Ins, DecB)) andalso
        (is_list(Rest) andalso Rest =/= []) andalso
        al_pairp(al_cdr(Rest))) of
        true ->
            Jins = al_car(Rest),
            Lins = al_car(al_cdr(Rest)),
            case ((is_list(Jins) andalso Jins =/= []) andalso
                ((al_car(Jins) =:= 5) orelse (al_car(Jins) =:= 6)) andalso
                al_pairp(al_cdr(Jins)) andalso
                (al_nth(1, Jins) =:= "le") andalso
                al_pairp(al_cdr(al_cdr(Jins))) andalso
                (is_list(Lins) andalso Lins =/= []) andalso
                (al_car(Lins) =:= 0) andalso
                al_pairp(al_cdr(Lins))) of
                true ->
                    ColdLbl = al_nth(2, Jins),
                    ResLbl = al_nth(1, Lins),
                    St = xa_sb_get_val(ColdLbl, ColdMap),
                    case ((is_list(St) andalso St =/= []) andalso (al_car(St) =:= ok) andalso (al_cdr(St) =:= ResLbl)) of
                        true -> ResLbl;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Construct a raw machine basic block record before local-label resolution:
%% (list bid icnt poll-p term-kind term-arg fall-p lbls-rev).
% local
xa_acr_cfg_mk_raw(Bid, Icnt, PollP, Tkind, Targ, FallP, LblsRev) ->
    [Bid, Icnt, PollP, Tkind, Targ, FallP, LblsRev].

%% Partition normalized x86-64 IR into machine basic blocks, splitting immediately after every
%% (call "rt_acr_poll") or verified inline decrement+jcc+cold-stub poll so every poll-free path is exact.
% local
xa_acr_cfg_split(Xs, Bid, Icnt, Jst, LblsRev, LblMap, RawAcc, ColdMap, DecB) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case ((Icnt > 0) orelse (not (LblsRev =:= nil orelse LblsRev =:= []))) of
                true -> al_cons(lists:reverse(al_cons(xa_acr_cfg_mk_raw(Bid, Icnt, nil, none, nil, nil, LblsRev), RawAcc)), LblMap);
                false -> al_cons(lists:reverse(RawAcc), LblMap)
            end;
        false ->
            Ins = al_car(Xs),
            Rest = al_cdr(Xs),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> -1
            end,
            InRes = case (Op =:= 48) of
                true -> xa_acr_cfg_match_inline_poll(Ins, Rest, ColdMap, DecB);
                false -> nil
            end,
            case (not (InRes =:= nil orelse InRes =:= [])) of
                true -> Blk = xa_acr_cfg_mk_raw(Bid, al_wrap((Icnt + 2)), true, poll, nil, nil, LblsRev),
                Nbid = al_wrap((Bid + 1)),
                xa_acr_cfg_split(
                    al_cdr(al_cdr(Rest)),
                    Nbid,
                    0,
                    nil,
                    [InRes],
                    xa_sb_put(InRes, Nbid, LblMap),
                    al_cons(Blk, RawAcc),
                    ColdMap,
                    DecB
                );
                false -> case (Op =:= 0) of
                    true -> Lbl = al_nth(1, Ins),
                    case (Icnt > 0) of
                        true ->
                            Blk_1 = xa_acr_cfg_mk_raw(Bid, Icnt, nil, fall, nil, true, LblsRev),
                            Nbid_1 = al_wrap((Bid + 1)),
                            xa_acr_cfg_split(
                                Rest,
                                Nbid_1,
                                0,
                                nil,
                                [Lbl],
                                xa_sb_put(Lbl, Nbid_1, LblMap),
                                al_cons(Blk_1, RawAcc),
                                ColdMap,
                                DecB
                            );
                        false ->
                            xa_acr_cfg_split(
                                Rest,
                                Bid,
                                0,
                                nil,
                                al_cons(Lbl, LblsRev),
                                xa_sb_put(Lbl, Bid, LblMap),
                                RawAcc,
                                ColdMap,
                                DecB
                            )
                    end;
                    false -> case ((Op =:= 50) orelse (Op =:= 51) orelse (Op =:= 191)) of
                        true -> xa_acr_cfg_split(Rest, Bid, Icnt, Jst, LblsRev, LblMap, RawAcc, ColdMap, DecB);
                        false -> case (Op =:= 9) of
                            true -> Tgt = al_nth(1, Ins),
                            Nic = al_wrap((Icnt + 1)),
                            case (Tgt =:= "rt_acr_poll") of
                                true -> Blk_2 = xa_acr_cfg_mk_raw(Bid, Nic, true, poll, nil, nil, LblsRev),
                                xa_acr_cfg_split(
                                    Rest,
                                    al_wrap((Bid + 1)),
                                    0,
                                    nil,
                                    nil,
                                    LblMap,
                                    al_cons(Blk_2, RawAcc),
                                    ColdMap,
                                    DecB
                                );
                                false -> case al_truthy(xa_acr_cfg_known_trap_p(Tgt)) of
                                    true -> HasUd2 = ((is_list(Rest) andalso Rest =/= []) andalso
                                        al_pairp(al_car(Rest)) andalso
                                        (al_car(al_car(Rest)) =:= 75)),
                                    Rest1 = case al_truthy(HasUd2) of
                                        true -> al_cdr(Rest);
                                        false -> Rest
                                    end,
                                    Nic1 = case al_truthy(HasUd2) of
                                        true -> al_wrap((Nic + 1));
                                        false -> Nic
                                    end,
                                    Blk_3 = xa_acr_cfg_mk_raw(Bid, Nic1, nil, trap, Tgt, nil, LblsRev),
                                    xa_acr_cfg_split(
                                        Rest1,
                                        al_wrap((Bid + 1)),
                                        0,
                                        nil,
                                        nil,
                                        LblMap,
                                        al_cons(Blk_3, RawAcc),
                                        ColdMap,
                                        DecB
                                    );
                                    false -> xa_acr_cfg_split(Rest, Bid, Nic, nil, LblsRev, LblMap, RawAcc, ColdMap, DecB)
                                end
                            end;
                            false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                                true -> Blk_4 = xa_acr_cfg_mk_raw(Bid, al_wrap((Icnt + 1)), nil, jcc, al_nth(2, Ins), true, LblsRev),
                                xa_acr_cfg_split(
                                    Rest,
                                    al_wrap((Bid + 1)),
                                    0,
                                    nil,
                                    nil,
                                    LblMap,
                                    al_cons(Blk_4, RawAcc),
                                    ColdMap,
                                    DecB
                                );
                                false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                    true -> Blk_5 = xa_acr_cfg_mk_raw(Bid, al_wrap((Icnt + 1)), nil, jmp, al_nth(1, Ins), nil, LblsRev),
                                    xa_acr_cfg_split(
                                        Rest,
                                        al_wrap((Bid + 1)),
                                        0,
                                        nil,
                                        nil,
                                        LblMap,
                                        al_cons(Blk_5, RawAcc),
                                        ColdMap,
                                        DecB
                                    );
                                    false -> case (Op =:= 21) of
                                        true -> Blk_6 = xa_acr_cfg_mk_raw(Bid, al_wrap((Icnt + 1)), nil, ret, nil, nil, LblsRev),
                                        xa_acr_cfg_split(
                                            Rest,
                                            al_wrap((Bid + 1)),
                                            0,
                                            nil,
                                            nil,
                                            LblMap,
                                            al_cons(Blk_6, RawAcc),
                                            ColdMap,
                                            DecB
                                        );
                                        false -> case (Op =:= 60) of
                                            true -> R = al_nth(1, Ins),
                                            IsJtbl = ((is_list(Jst) andalso Jst =/= []) andalso
                                                (al_car(Jst) =:= loaded) andalso
                                                (al_nth(1, Jst) =:= R)),
                                            Blk_7 = xa_acr_cfg_mk_raw(
                                                Bid,
                                                al_wrap((Icnt + 1)),
                                                nil,
                                                case al_truthy(IsJtbl) of
                                                    true -> jtbl;
                                                    false -> 'jmp-r'
                                                end,
                                                case al_truthy(IsJtbl) of
                                                    true -> al_nth(2, Jst);
                                                    false -> R
                                                end,
                                                nil,
                                                LblsRev
                                            ),
                                            xa_acr_cfg_split(
                                                Rest,
                                                al_wrap((Bid + 1)),
                                                0,
                                                nil,
                                                nil,
                                                LblMap,
                                                al_cons(Blk_7, RawAcc),
                                                ColdMap,
                                                DecB
                                            );
                                            false -> xa_acr_cfg_split(
                                                Rest,
                                                Bid,
                                                al_wrap((Icnt + 1)),
                                                xa_acr_cfg_step_jtbl(Op, Ins, Jst),
                                                LblsRev,
                                                LblMap,
                                                RawAcc,
                                                ColdMap,
                                                DecB
                                            )
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True iff any label in lbls starts with pfx.
% local
xa_acr_cfg_lbls_has_pfx_p(Lbls, Pfx) ->
    case (Lbls =:= nil orelse Lbls =:= []) of
        true -> nil;
        false -> case al_truthy(xa_acr_p_starts_with_p(al_car(Lbls), Pfx)) of
            true -> true;
            false -> xa_acr_cfg_lbls_has_pfx_p(al_cdr(Lbls), Pfx)
        end
    end.

%% Collect local block IDs for one switch jump table starting immediately after its jmp-r block:
%% contiguous xjta_* trampoline blocks up through the switch's xjtd_* default block.
% local
xa_acr_cfg_scan_local_jtbl(RawVec, I, Nb, Acc) ->
    case (I >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Lbls = al_nth(6, al_at(RawVec, I)),
            case al_truthy(xa_acr_cfg_lbls_has_pfx_p(Lbls, "xjta_")) of
                true -> xa_acr_cfg_scan_local_jtbl(RawVec, al_wrap((I + 1)), Nb, al_cons(I, Acc));
                false -> case al_truthy(xa_acr_cfg_lbls_has_pfx_p(Lbls, "xjtd_")) of
                    true -> lists:reverse(al_cons(I, Acc));
                    false -> case al_truthy(xa_acr_cfg_lbls_has_pfx_p(Lbls, ".Lswdr_")) of
                        true -> xa_acr_cfg_scan_local_jtbl(RawVec, al_wrap((I + 1)), Nb, Acc);
                        false -> lists:reverse(Acc)
                    end
                end
            end
    end.

%% Fallback: collect all block IDs in the function carrying any xjta_* or xjtd_* label.
% local
xa_acr_cfg_all_jtbl_targets(RawVec, I, Nb, Acc) ->
    case (I >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Lbls = al_nth(6, al_at(RawVec, I)),
            case (al_truthy(xa_acr_cfg_lbls_has_pfx_p(Lbls, "xjta_")) orelse
                al_truthy(xa_acr_cfg_lbls_has_pfx_p(Lbls, "xjtd_"))) of
                true -> xa_acr_cfg_all_jtbl_targets(RawVec, al_wrap((I + 1)), Nb, al_cons(I, Acc));
                false -> xa_acr_cfg_all_jtbl_targets(RawVec, al_wrap((I + 1)), Nb, Acc)
            end
    end.

%% Append block ID dst to succs if not already present.
% local
xa_acr_cfg_add_succ(Dst, Succs) ->
    case al_truthy(xa_air_v_in_list_p(Dst, Succs)) of
        true -> Succs;
        false -> al_cons(Dst, Succs)
    end.

%% Walk newly prepended cmod .data entries (from cur down to stop-tail) and map each xjtbl_* label
%% to its list of target label strings for exact post-RA x86-64 jump-table CFG verification.
xa_acr_extract_jtbls(Cur, StopTail, Tgts, Acc) ->
    case ((Cur =:= nil orelse Cur =:= []) orelse (Cur =:= StopTail)) of
        true -> Acc;
        false ->
            It = al_car(Cur),
            Op = case ((is_list(It) andalso It =/= []) andalso is_number(al_car(It))) of
                true -> al_car(It);
                false -> -1
            end,
            case ((Op =:= 47) andalso al_pairp(al_cdr(It)) andalso is_list(al_nth(1, It))) of
                true -> xa_acr_extract_jtbls(al_cdr(Cur), StopTail, al_cons(al_nth(1, It), Tgts), Acc);
                false -> case ((Op =:= 0) andalso
                    al_pairp(al_cdr(It)) andalso
                    is_list(al_nth(1, It)) andalso
                    al_truthy(xa_acr_p_starts_with_p(al_nth(1, It), "xjtbl_"))) of
                    true -> xa_acr_extract_jtbls(al_cdr(Cur), StopTail, nil, xa_sb_put(al_nth(1, It), Tgts, Acc));
                    false -> xa_acr_extract_jtbls(al_cdr(Cur), StopTail, nil, Acc)
                end
            end
    end.

%% Resolve a table's target labels to unique blocks, including repeated default slots and aliases.
% local
xa_acr_cfg_resolve_jtbl_tgts(Tgts, LblMap, FnName, Tlbl, Seen, Acc) ->
    case (Tgts =:= nil orelse Tgts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Bid = xa_sb_get_val(al_car(Tgts), LblMap),
            case (Bid =:= nil orelse Bid =:= []) of
                true -> error(xa_cat4("acr-cfg: jump table ", Tlbl, " references unknown label in ", FnName));
                false -> case al_truthy(xa_sb_has_p(Bid, Seen)) of
                    true -> xa_acr_cfg_resolve_jtbl_tgts(al_cdr(Tgts), LblMap, FnName, Tlbl, Seen, Acc);
                    false -> xa_acr_cfg_resolve_jtbl_tgts(
                        al_cdr(Tgts),
                        LblMap,
                        FnName,
                        Tlbl,
                        xa_sb_put(Bid, true, Seen),
                        al_cons(Bid, Acc)
                    )
                end
            end
    end.

%% Resolve raw machine blocks into (list icnt-vec succs-vec ext-vec) representing the poll-free CFG.
% local
xa_acr_cfg_resolve(RawVec, I, Nb, LblMap, JtblMap, FnName, IcAcc, ScAcc, ExAcc) ->
    case (I >= Nb) of
        true ->
            [
                xa_air_list_to_vec(lists:reverse(IcAcc)),
                xa_air_list_to_vec(lists:reverse(ScAcc)),
                xa_air_list_to_vec(lists:reverse(ExAcc))
            ];
        false ->
            Rb = al_at(RawVec, I),
            Icnt = al_nth(1, Rb),
            PollP = al_nth(2, Rb),
            Tkind = al_nth(3, Rb),
            Targ = al_nth(4, Rb),
            FallP = al_nth(5, Rb),
            NextBid = al_wrap((I + 1)),
            S0 = case ((not al_truthy(PollP)) andalso al_truthy(FallP) andalso (NextBid < Nb)) of
                true -> [NextBid];
                false -> nil
            end,
            Res = case al_truthy(PollP) of
                true -> [nil];
                false -> case ((Tkind =:= jmp) orelse (Tkind =:= jcc)) of
                    true -> Hit = xa_sb_get(Targ, LblMap),
                    case (not (Hit =:= nil orelse Hit =:= [])) of
                        true -> [xa_acr_cfg_add_succ(al_cdr(Hit), S0)];
                        false -> case al_truthy(xa_acr_cfg_known_trap_p(Targ)) of
                            true -> [S0];
                            false -> al_cons(S0, Targ)
                        end
                    end;
                    false -> case (Tkind =:= jtbl) of
                        true -> Jhit = case (JtblMap =:= nil orelse JtblMap =:= []) of
                            true -> nil;
                            false -> xa_sb_get(Targ, JtblMap)
                        end,
                        case (not (Jhit =:= nil orelse Jhit =:= [])) of
                            true -> Tgts = xa_acr_cfg_resolve_jtbl_tgts(al_cdr(Jhit), LblMap, FnName, al_str(Targ), nil, nil),
                            case (Tgts =:= nil orelse Tgts =:= []) of
                                true -> error(("acr-cfg: empty jump table " ++ (al_str(Targ) ++ (" in " ++ FnName))));
                                false -> [Tgts]
                            end;
                            false -> case (not (JtblMap =:= nil orelse JtblMap =:= [])) of
                                true -> error(xa_cat4("acr-cfg: jump table ", al_str(Targ), " missing from .data metadata in ", FnName));
                                false -> Loc = xa_acr_cfg_scan_local_jtbl(RawVec, NextBid, Nb, nil),
                                Tgts_1 = case (not (Loc =:= nil orelse Loc =:= [])) of
                                    true -> Loc;
                                    false -> xa_acr_cfg_all_jtbl_targets(RawVec, 0, Nb, nil)
                                end,
                                case (Tgts_1 =:= nil orelse Tgts_1 =:= []) of
                                    true -> error(("acr-cfg: switch jump table has no local xjta_/xjtd_ targets in " ++ FnName));
                                    false -> [Tgts_1]
                                end
                            end
                        end;
                        false -> case (Tkind =:= 'jmp-r') of
                            true -> al_cons(nil, ("jmp-r:" ++ al_str(Targ)));
                            false -> [S0]
                        end
                    end
                end
            end,
            xa_acr_cfg_resolve(
                RawVec,
                al_wrap((I + 1)),
                Nb,
                LblMap,
                JtblMap,
                FnName,
                al_cons(Icnt, IcAcc),
                al_cons(al_car(Res), ScAcc),
                al_cons(al_cdr(Res), ExAcc)
            )
    end.

%% Mark every target in succs as having at least one incoming CFG edge.
% local
xa_acr_cfg_mark_succs(Succs, HasIn) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> HasIn;
        false -> xa_acr_cfg_mark_succs(al_cdr(Succs), xa_sb_put(al_car(Succs), true, HasIn))
    end.

%% Build set of blocks with at least one incoming edge (including fallthrough from poll blocks).
% local
xa_acr_cfg_collect_indeg(RawVec, SuccsV, I, Nb, HasIn) ->
    case (I >= Nb) of
        true -> HasIn;
        false ->
            Rb = al_at(RawVec, I),
            PollP = al_nth(2, Rb),
            Has1 = xa_acr_cfg_mark_succs(al_at(SuccsV, I), HasIn),
            Has2 = case (al_truthy(PollP) andalso (al_wrap((I + 1)) < Nb)) of
                true -> xa_sb_put(al_wrap((I + 1)), true, Has1);
                false -> Has1
            end,
            xa_acr_cfg_collect_indeg(RawVec, SuccsV, al_wrap((I + 1)), Nb, Has2)
    end.

%% True iff lbl is function-local: a number (the encoder resolves numeric labels only inside their own
%% function) or a ".L" string. Any other string label is global and can be entered from outside.
% local
xa_acr_cfg_local_lbl_p(Lbl) ->
    case is_number(Lbl) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_acr_p_starts_with_p(Lbl, ".L")
    end.

%% True iff a block's labels include a global entry label other than an xjta_/xjtd_ jump-table target, which
%% is entered only through a jtbl edge (enforced by xa-acr-cfg-check-jtbl-covered).
% local
xa_acr_cfg_lbls_global_p(Lbls) ->
    case (Lbls =:= nil orelse Lbls =:= []) of
        true -> nil;
        false -> case ((not al_truthy(xa_acr_cfg_local_lbl_p(al_car(Lbls)))) andalso
            (not al_truthy(xa_acr_p_starts_with_p(al_car(Lbls), "xjta_"))) andalso
            (not al_truthy(xa_acr_p_starts_with_p(al_car(Lbls), "xjtd_")))) of
            true -> true;
            false -> xa_acr_cfg_lbls_global_p(al_cdr(Lbls))
        end
    end.

%% Add every string operand of one instruction to refs. A string always names a label; a number in a non-label
%% op is a register or an immediate that the encoder never resolves as a label.
% local
xa_acr_cfg_add_str_operands(Ops, Refs) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Refs;
        false -> case is_list(al_car(Ops)) of
            true -> xa_acr_cfg_add_str_operands(al_cdr(Ops), xa_sb_put(al_car(Ops), true, Refs));
            false -> xa_acr_cfg_add_str_operands(al_cdr(Ops), Refs)
        end
    end.

%% Collect address-taken labels over every instruction, dead blocks included: the label operand of each non-branch
%% label op (call 9, lea/load/store-rip 15-17, quad-label 47) plus any string operand of other non-label ops. A
%% catch frame's handler lea makes its landing pad enterable by runtime unwind. Branch targets (ops 5-8) are CFG
%% edges, not entries, and label definitions (op 0) are not references.
% local
xa_acr_cfg_addr_refs(Xs, Refs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Refs;
        false ->
            Ins = al_car(Xs),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> -1
            end,
            case ((Op =< 0) orelse (Op =:= 5) orelse (Op =:= 6) orelse (Op =:= 7) orelse (Op =:= 8)) of
                true -> xa_acr_cfg_addr_refs(al_cdr(Xs), Refs);
                false -> case ((Op =:= 15) orelse (Op =:= 16)) of
                    true -> xa_acr_cfg_addr_refs(al_cdr(Xs), xa_sb_put(al_nth(2, Ins), true, Refs));
                    false -> case ((Op =:= 9) orelse (Op =:= 17) orelse (Op =:= 47)) of
                        true -> xa_acr_cfg_addr_refs(al_cdr(Xs), xa_sb_put(al_nth(1, Ins), true, Refs));
                        false -> xa_acr_cfg_addr_refs(al_cdr(Xs), xa_acr_cfg_add_str_operands(al_cdr(Ins), Refs))
                    end
                end
            end
    end.

%% True iff any label in lbls is in the address-taken label set refs.
% local
xa_acr_cfg_lbls_in_refs_p(Lbls, Refs) ->
    case (Lbls =:= nil orelse Lbls =:= []) of
        true -> nil;
        false -> case al_truthy(xa_sb_has_p(al_car(Lbls), Refs)) of
            true -> true;
            false -> xa_acr_cfg_lbls_in_refs_p(al_cdr(Lbls), Refs)
        end
    end.

%% Collect the poll-free entry roots: block 0, every block with a global entry label, and every block with an
%% address-taken label, regardless of incoming edges. An edge from a dead block or a polled path never shields a
%% landing pad that runtime unwind enters directly. An unreferenced local label (dead code left behind by -O2
%% jump threading) never executes, so its block is not a root.
% local
xa_acr_cfg_collect_roots(RawVec, I, Nb, Refs, Acc) ->
    case (I >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Lbls = al_nth(6, al_at(RawVec, I)),
            case ((I =:= 0) orelse
                al_truthy(xa_acr_cfg_lbls_global_p(Lbls)) orelse
                al_truthy(xa_acr_cfg_lbls_in_refs_p(Lbls, Refs))) of
                true -> xa_acr_cfg_collect_roots(RawVec, al_wrap((I + 1)), Nb, Refs, al_cons(I, Acc));
                false -> xa_acr_cfg_collect_roots(RawVec, al_wrap((I + 1)), Nb, Refs, Acc)
            end
    end.

%% Fail closed if any xjta_/xjtd_ jump-table target block was not claimed by at least one jtbl edge.
% local
xa_acr_cfg_check_jtbl_covered(RawVec, I, Nb, HasIn, FnName) ->
    case (I >= Nb) of
        true -> true;
        false ->
            Lbls = al_nth(6, al_at(RawVec, I)),
            case ((al_truthy(xa_acr_cfg_lbls_has_pfx_p(Lbls, "xjta_")) orelse
                    al_truthy(xa_acr_cfg_lbls_has_pfx_p(Lbls, "xjtd_"))) andalso
                (not al_truthy(xa_sb_has_p(I, HasIn)))) of
                true -> error(xa_cat4("acr-cfg: unclaimed jump-table target in ", FnName, " at block ", al_str(I)));
                false -> xa_acr_cfg_check_jtbl_covered(RawVec, al_wrap((I + 1)), Nb, HasIn, FnName)
            end
    end.

%% Iterative reachability from root blocks over the poll-free CFG; fail closed on any external tail-jump.
% local
xa_acr_cfg_check_entry_tail(Stk, Seen, SuccsV, ExtV, FnName) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            U = al_car(Stk),
            Rest = al_cdr(Stk),
            case al_truthy(xa_sb_has_p(U, Seen)) of
                true -> xa_acr_cfg_check_entry_tail(Rest, Seen, SuccsV, ExtV, FnName);
                false ->
                    Ext = al_at(ExtV, U),
                    case (not (Ext =:= nil orelse Ext =:= [])) of
                        true -> error(xa_cat4("acr-cfg: unpolled external tail-jump in ", FnName, " -> ", Ext));
                        false ->
                            xa_acr_cfg_check_entry_tail(
                                xa_append_fast(al_at(SuccsV, U), Rest),
                                xa_sb_put(U, true, Seen),
                                SuccsV,
                                ExtV,
                                FnName
                            )
                    end
            end
    end.

%% Reject a poll-free cycle and compute longest paths in one DFS. A node absent from state is
%% unvisited, -1 is on the current DFS stack, and a nonnegative entry is its finished path length.
% local
xa_acr_cfg_dfs_paths(Stk, State, Mx, IcntV, SuccsV, FnName, Prefix) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(State, Mx);
        false ->
            Top = al_car(Stk),
            U = al_car(Top),
            Best = al_nth(1, Top),
            Rem = al_cdr(al_cdr(Top)),
            Rest = al_cdr(Stk),
            case (Rem =:= nil orelse Rem =:= []) of
                true ->
                    Du = al_wrap((al_at(IcntV, U) + Best)),
                    Parent = case (Rest =:= nil orelse Rest =:= []) of
                        true -> nil;
                        false -> al_car(Rest)
                    end,
                    Next = case ((not (Parent =:= nil orelse Parent =:= [])) andalso (Du > al_nth(1, Parent))) of
                        true -> al_cons([al_car(Parent) | al_cons(Du, al_cdr(al_cdr(Parent)))], al_cdr(Rest));
                        false -> Rest
                    end,
                    xa_acr_cfg_dfs_paths(
                        Next,
                        xa_sb_put(U, Du, State),
                        case (Du > Mx) of
                            true -> Du;
                            false -> Mx
                        end,
                        IcntV,
                        SuccsV,
                        FnName,
                        Prefix
                    );
                false ->
                    V = al_car(Rem),
                    Dv = xa_sb_get_val(V, State),
                    case (Dv =:= nil orelse Dv =:= []) of
                        true -> xa_acr_cfg_dfs_paths(
                            [[V | al_cons(0, al_at(SuccsV, V))] | al_cons([U | al_cons(Best, al_cdr(Rem))], Rest)],
                            xa_sb_put(V, -1, State),
                            Mx,
                            IcntV,
                            SuccsV,
                            FnName,
                            Prefix
                        );
                        false -> case (Dv =:= -1) of
                            true -> error(xa_cat4(Prefix, FnName, " at block ", al_str(V)));
                            false -> xa_acr_cfg_dfs_paths(
                                al_cons([U | al_cons(case (Dv > Best) of
                                    true -> Dv;
                                    false -> Best
                                end, al_cdr(Rem))], Rest),
                                State,
                                Mx,
                                IcntV,
                                SuccsV,
                                FnName,
                                Prefix
                            )
                        end
                    end
            end
    end.

%% Verify every block, not just entry-reachable blocks, and return the longest poll-free path.
xa_acr_cfg_all_paths(B, Nb, State, Mx, IcntV, SuccsV, FnName, Prefix) ->
    case (B >= Nb) of
        true -> Mx;
        false -> case al_truthy(xa_sb_has_p(B, State)) of
            true -> xa_acr_cfg_all_paths(al_wrap((B + 1)), Nb, State, Mx, IcntV, SuccsV, FnName, Prefix);
            false -> R = xa_acr_cfg_dfs_paths(
                [[B | al_cons(0, al_at(SuccsV, B))]],
                xa_sb_put(B, -1, State),
                Mx,
                IcntV,
                SuccsV,
                FnName,
                Prefix
            ),
            xa_acr_cfg_all_paths(al_wrap((B + 1)), Nb, al_car(R), al_cdr(R), IcntV, SuccsV, FnName, Prefix)
        end
    end.

%% Verify post-RA numeric IR from the peepholer, which has already normalized every opcode.
%% r15-p selects the sole accepted inline decrement encoding (nil = GS-mode ELF, truthy = tc-r15 Android obj).
%% An exact .data jump-table map, when supplied, still controls all indirect-switch edges.
xa_acr_verify_post_ra_cfg_norm(FnName, Insts, JtblMap, R15P) ->
    Insts_1 = Insts,
    case (Insts_1 =:= nil orelse Insts_1 =:= []) of
        true -> error(("acr-cfg: empty IR for " ++ FnName));
        false ->
            AddrRefs = xa_acr_cfg_addr_refs(Insts_1, #{}),
            ColdMap = xa_acr_cfg_scan_cold_stubs(Insts_1, AddrRefs, #{}),
            DecB = case al_truthy(R15P) of
                true -> xa_acr_inline_dec_bytes_r15();
                false -> xa_acr_inline_dec_bytes_gs()
            end,
            Sr = xa_acr_cfg_split(Insts_1, 0, 0, nil, nil, #{}, nil, ColdMap, DecB),
            RawBlks = al_car(Sr),
            LblMap = al_cdr(Sr),
            RawVec = xa_air_list_to_vec(RawBlks),
            Nb = al_len(RawVec),
            case (Nb =< 0) of
                true -> error(("acr-cfg: no machine blocks for " ++ FnName));
                false ->
                    Rr = xa_acr_cfg_resolve(RawVec, 0, Nb, LblMap, JtblMap, FnName, nil, nil, nil),
                    IcntV = al_nth(0, Rr),
                    SuccsV = al_nth(1, Rr),
                    ExtV = al_nth(2, Rr),
                    HasIn = xa_acr_cfg_collect_indeg(RawVec, SuccsV, 0, Nb, #{}),
                    _Jcov = xa_acr_cfg_check_jtbl_covered(RawVec, 0, Nb, HasIn, FnName),
                    Roots = xa_acr_cfg_collect_roots(RawVec, 0, Nb, AddrRefs, nil),
                    _E = xa_acr_cfg_check_entry_tail(Roots, #{}, SuccsV, ExtV, FnName),
                    Mx = xa_acr_cfg_all_paths(0, Nb, nil, 0, IcntV, SuccsV, FnName, "acr-cfg: poll-free cycle detected in "),
                    case (Mx > 100000) of
                        true -> error(xa_cat4("acr-cfg: straight-line non-poll bound exceeded in ", FnName, " max=", al_str(Mx)));
                        false -> al_cons(true, Mx)
                    end
            end
    end.

%% Normalize symbolic and mixed-opcode fixtures before using the numeric verifier (defaults to GS mode).
xa_acr_verify_post_ra_cfg_opts(FnName, IrList, JtblMap) ->
    xa_acr_verify_post_ra_cfg_norm(FnName, xa_norm_insts(IrList), JtblMap, nil).

%% Verify post-RA x86-64 machine CFG of one user function using fallback jump-table target discovery.
xa_acr_verify_post_ra_cfg(FnName, IrList) ->
    xa_acr_verify_post_ra_cfg_opts(FnName, IrList, nil).

%% Register the 7 __acr_b_* actor closure labels in fn-lbl-map for backend compile-fn selftests.
% local
xa_acr_st_add_acr_bclos(Fm) ->
    _Th1 = Fm,
    _Th2 = xa_sb_put("__acr_b_self", ["rt_acr_self", "rt_acr_clo_self", 0], _Th1),
    _Th3 = xa_sb_put("__acr_b_spawn", ["rt_acr_spawn", "rt_acr_clo_spawn", 2], _Th2),
    _Th4 = xa_sb_put("__acr_b_send", ["rt_acr_send", "rt_acr_clo_send", 2], _Th3),
    _Th5 = xa_sb_put("__acr_b_recv", ["rt_acr_recv", "rt_acr_clo_recv", 0], _Th4),
    _Th6 = xa_sb_put("__acr_b_recv_timeout", ["rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1], _Th5),
    _Th7 = xa_sb_put("__acr_b_recv_mbox_raw", ["rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1], _Th6),
    _Th8 = xa_sb_put("__acr_b_monitor", ["rt_acr_monitor", "rt_acr_clo_monitor", 1], _Th7),
    _Th9 = xa_sb_put("__acr_b_future", ["rt_acr_future", "rt_acr_clo_future", 1], _Th8),
    _Th10 = xa_sb_put("__acr_b_force", ["rt_acr_force", "rt_acr_clo_force", 1], _Th9),
    _Th11 = xa_sb_put("__acr_b_pmap", ["rt_acr_pmap", "rt_acr_clo_pmap", 2], _Th10),
    _Th12 = xa_sb_put("__acr_b_pmap_vec", ["rt_acr_pmap_vec", "rt_acr_clo_pmap_vec", 2], _Th11),
    _Th13 = xa_sb_put("__acr_b_pfold", ["rt_acr_pfold", "rt_acr_clo_pfold", 4], _Th12),
    _Th14 = xa_sb_put("__acr_b_par_run", ["rt_acr_par_run", "rt_acr_clo_par_run", 1], _Th13),
    _Th15 = xa_sb_put("__acr_b_node_listen", ["rt_acr_node_listen", "rt_acr_clo_node_listen", 2], _Th14),
    xa_sb_put("__acr_b_node_connect", ["rt_acr_node_connect", "rt_acr_clo_node_connect", 3], _Th15).

%% Run Stage 1 + xa-acr-audit-and-rewrite-mod on forms and assert that acr-pass fails closed.
% local
% !caps: (!jit !io !try)
xa_acr_st_expect_audit_err(Label, Forms) ->
    S1 = xa_air_m4b_stage1_user(Forms, "all", true, nil, nil),
    R = al_try(fun() -> xa_acr_audit_and_rewrite_mod(al_nth(4, S1), al_nth(2, S1), al_nth(6, S1), true) end),
    case ((al_at(R, 0) =:= err) andalso al_truthy(xa_acr_p_starts_with_p(al_at(R, 1), "acr-pass:"))) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED (expected acr-pass reject for " ++ (Label ++ ("): " ++ format_sexp(R)))))
    end.

%% Assert that xa-try result r is an acr-pass error whose message contains needle, so each hook-stub case is
%% rejected for its own reason rather than by an earlier, unrelated check.
% local
xa_acr_st_expect_msg(Label, R, Needle) ->
    case ((al_at(R, 0) =:= err) andalso
        al_truthy(xa_acr_p_starts_with_p(al_at(R, 1), "acr-pass:")) andalso
        (string_find(al_at(R, 1), Needle, 0) >= 0)) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED (expected acr-pass reject containing \"" ++ Needle ++ "\" for " ++ Label ++ "): " ++ format_sexp(R)))
    end.

%% Run Stage 1 (o2-p selects -O2) + xa-acr-audit-and-rewrite-mod on forms and assert an acr-pass reject naming
%% needle.
% local
% !caps: (!jit !io !try)
xa_acr_st_expect_audit_msg(Label, Forms, O2P, Needle) ->
    S1 = xa_air_m4b_stage1_user(Forms, "all", true, nil, O2P),
    R = al_try(fun() -> xa_acr_audit_and_rewrite_mod(al_nth(4, S1), al_nth(2, S1), al_nth(6, S1), true) end),
    xa_acr_st_expect_msg(Label, R, Needle).

%% Append a synthetic one-block caller fname (val parameter p, return list rets, instructions insts, terminator
%% term) to the Stage 1 module of forms and assert that acr-pass rejects its hook call site naming needle.
% local
% !caps: (!jit !io !try)
xa_acr_st_expect_site_msg(Label, Forms, Fname, Rets, Insts, Term, Needle) ->
    S1 = xa_air_m4b_stage1_user(Forms, "all", true, nil, nil),
    Lmod = al_nth(4, S1),
    BadFn = xa_air_opt_rebuild_fn(
        xa_air_mk_fn(Fname, [["p", "val", nil]], Rets, 0, 0, nil, nil, nil, nil, nil),
        xa_air_list_to_vec([xa_air_mk_blk(0, "entry", [["p", "val", nil]], xa_air_list_to_vec(Insts), Term, nil)])
    ),
    Mut = xa_air_mk_mod(
        xa_air_mod_name(Lmod),
        xa_air_mod_data(Lmod),
        al_cons(BadFn, xa_air_mod_funcs(Lmod)),
        xa_air_mod_attrs(Lmod)
    ),
    R = al_try(fun() -> xa_acr_audit_and_rewrite_mod(Mut, al_nth(2, S1), al_nth(6, S1), true) end),
    xa_acr_st_expect_msg(Label, R, Needle).

%% Return t iff attribute list attrs carries (cap c), or (caps c) when c is a capability bitmask.
% local
xa_acr_st_attrs_cap_p(Attrs, C) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> nil;
        false -> case (is_list(C) andalso
            al_pairp(al_car(Attrs)) andalso
            (al_str(al_car(al_car(Attrs))) =:= "cap") andalso
            al_pairp(al_cdr(al_car(Attrs))) andalso
            (al_str(al_nth(1, al_car(Attrs))) =:= C)) of
            true -> true;
            false -> case (is_number(C) andalso
                al_pairp(al_car(Attrs)) andalso
                (al_str(al_car(al_car(Attrs))) =:= "caps") andalso
                al_pairp(al_cdr(al_car(Attrs))) andalso
                (al_nth(1, al_car(Attrs)) =:= C)) of
                true -> true;
                false -> xa_acr_st_attrs_cap_p(al_cdr(Attrs), C)
            end
        end
    end.

%% Count call.rt instructions to rt-name in insts[i..n) that lack (cap c), plus those that carry it, as
%% (cons missing present).
% local
xa_acr_st_cap_insts(Insts, I, N, RtName, C, Miss, Pres) ->
    case (I >= N) of
        true -> al_cons(Miss, Pres);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            case ((al_str(xa_air_inst_op(Ins)) =:= "call.rt") andalso
                (xa_air_v_callee_name(xa_air_inst_args(Ins)) =:= RtName)) of
                true ->
                    case al_truthy(xa_acr_st_attrs_cap_p(xa_air_inst_attrs(Ins), C)) of
                        true -> xa_acr_st_cap_insts(Insts, al_wrap((I + 1)), N, RtName, C, Miss, al_wrap((Pres + 1)));
                        false -> xa_acr_st_cap_insts(Insts, al_wrap((I + 1)), N, RtName, C, al_wrap((Miss + 1)), Pres)
                    end;
                false -> xa_acr_st_cap_insts(Insts, al_wrap((I + 1)), N, RtName, C, Miss, Pres)
            end
    end.

%% Count rewritten hook call.rt/tailcall.rt sites to rt-name across blocks[b..nb) as (cons missing-cap present).
% local
xa_acr_st_cap_blks(Blks, B, Nb, RtName, C, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Blk = xa_air_v_blk_at(Blks, B),
            Insts = xa_air_blk_insts(Blk),
            R = xa_acr_st_cap_insts(Insts, 0, xa_air_v_ninsts(Insts), RtName, C, al_car(Acc), al_cdr(Acc)),
            Tm = xa_air_blk_term(Blk),
            TailP = ((not (Tm =:= nil orelse Tm =:= [])) andalso
                (al_str(xa_air_term_op(Tm)) =:= "tailcall.rt") andalso
                (xa_air_v_callee_name(xa_air_term_args(Tm)) =:= RtName)),
            R2 = case (not al_truthy(TailP)) of
                true -> R;
                false -> case al_truthy(xa_acr_st_attrs_cap_p(xa_air_term_attrs(Tm), C)) of
                    true -> al_cons(al_car(R), al_wrap((al_cdr(R) + 1)));
                    false -> al_cons(al_wrap((al_car(R) + 1)), al_cdr(R))
                end
            end,
            xa_acr_st_cap_blks(Blks, al_wrap((B + 1)), Nb, RtName, C, R2)
    end.

%% Assert that every rewritten site of rt-name across fns carries (cap c) and that at least one site exists.
% local
xa_acr_st_assert_hook_cap(Fns, RtName, C, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true ->
            case ((al_car(Acc) =:= 0) andalso (al_cdr(Acc) > 0)) of
                true -> true;
                false -> error(("acr-pass-selftest FAILED: hook sites of " ++ RtName ++ " missing (cap " ++ al_str(C) ++ "): " ++ format_sexp(Acc)))
            end;
        false ->
            Blks = xa_air_fn_blocks(al_car(Fns)),
            xa_acr_st_assert_hook_cap(
                al_cdr(Fns),
                RtName,
                C,
                xa_acr_st_cap_blks(Blks, 0, xa_air_v_nblks(Blks), RtName, C, Acc)
            )
    end.

%% Run xa-acr-verify-post-ra-cfg-norm with explicit TC-addressing mode r15-p and assert acr-cfg fails closed.
% local
% !caps: !try
xa_acr_st_expect_cfg_err_mode(Label, FnName, Ir, R15P) ->
    R = al_try(fun() -> xa_acr_verify_post_ra_cfg_norm(FnName, xa_norm_insts(Ir), nil, R15P) end),
    case ((al_at(R, 0) =:= err) andalso al_truthy(xa_acr_p_starts_with_p(al_at(R, 1), "acr-cfg:"))) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED (expected acr-cfg reject for " ++ (Label ++ ("): " ++ format_sexp(R)))))
    end.

%% Run xa-acr-verify-post-ra-cfg on a mutant IR list and assert that acr-cfg fails closed.
% local
% !caps: !try
xa_acr_st_expect_cfg_err(Label, FnName, Ir) ->
    xa_acr_st_expect_cfg_err_jt(Label, FnName, Ir, nil).

%% Run xa-acr-verify-post-ra-cfg-opts with jump-table map jm on a mutant IR list and assert that acr-cfg fails closed.
% local
% !caps: !try
xa_acr_st_expect_cfg_err_jt(Label, FnName, Ir, Jm) ->
    R = al_try(fun() -> xa_acr_verify_post_ra_cfg_opts(FnName, Ir, Jm) end),
    case ((al_at(R, 0) =:= err) andalso al_truthy(xa_acr_p_starts_with_p(al_at(R, 1), "acr-cfg:"))) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED (expected acr-cfg reject for " ++ (Label ++ ("): " ++ format_sexp(R)))))
    end.

%% Collect call.rt/tailcall.rt and h.clo.new target names across one block's instructions.
% local
xa_acr_st_scan_insts(Insts, I, N, RtM, CloM) ->
    case (I >= N) of
        true -> al_cons(RtM, CloM);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Tgt = xa_air_v_callee_name(xa_air_inst_args(Ins)),
            case (Op =:= "call.rt") of
                true -> xa_acr_st_scan_insts(Insts, al_wrap((I + 1)), N, xa_sb_put(Tgt, true, RtM), CloM);
                false -> case (Op =:= "h.clo.new") of
                    true -> xa_acr_st_scan_insts(Insts, al_wrap((I + 1)), N, RtM, xa_sb_put(Tgt, true, CloM));
                    false -> xa_acr_st_scan_insts(Insts, al_wrap((I + 1)), N, RtM, CloM)
                end
            end
    end.

%% Collect call.rt/tailcall.rt and h.clo.new target names across all blocks of a function.
% local
xa_acr_st_scan_blks(Blks, I, Nb, RtM, CloM) ->
    case (I >= Nb) of
        true -> al_cons(RtM, CloM);
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            R0 = xa_acr_st_scan_insts(Insts, 0, xa_air_v_ninsts(Insts), RtM, CloM),
            Tm = xa_air_blk_term(Blk),
            Rt1 = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "tailcall.rt")) of
                true -> xa_sb_put(xa_air_v_callee_name(xa_air_term_args(Tm)), true, al_car(R0));
                false -> al_car(R0)
            end,
            xa_acr_st_scan_blks(Blks, al_wrap((I + 1)), Nb, Rt1, al_cdr(R0))
    end.

%% Collect all call.rt/tailcall.rt and h.clo.new target names across an AIR-L module.
% local
xa_acr_st_scan_mod(Fns, RtM, CloM) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(RtM, CloM);
        false ->
            Blks = xa_air_fn_blocks(al_car(Fns)),
            R = xa_acr_st_scan_blks(Blks, 0, xa_air_v_nblks(Blks), RtM, CloM),
            xa_acr_st_scan_mod(al_cdr(Fns), al_car(R), al_cdr(R))
    end.

%% Compile every AIR-L function via xa-be-x64-compile-fn, apply the production peephole (xa-peephole-o2 when o2-p,
%% else the module's tier) and verify its post-RA machine CFG with its exact jump tables, as
%% xa-acr-c-compile-user-fns does.
% local
xa_acr_st_compile_and_verify(Fns, FnLblMap, DataMap, Cmod, O2P, Cnt, MaxNp) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(Cnt, MaxNp);
        false ->
            Fn = al_car(Fns),
            Fname = xa_air_fn_name(Fn),
            OldData = xa_cmod_xcmdata(Cmod),
            Cr = xa_be_x64_compile_fn(Fn, FnLblMap, DataMap, Cmod, nil),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> error(xa_cat4("acr-pass-selftest: x64 compile failed for ", Fname, ": ", al_cdr(Cr)));
                false ->
                    Ir0 = al_nth(0, al_cdr(Cr)),
                    Ncmod = al_nth(1, al_cdr(Cr)),
                    Ir = case al_truthy(O2P) of
                        true -> xa_peephole_o2(Ir0);
                        false -> xa_peephole_for_mod(Ir0, Ncmod)
                    end,
                    JtblMap = xa_acr_extract_jtbls(xa_cmod_xcmdata(Ncmod), OldData, nil, #{}),
                    Vr = xa_acr_verify_post_ra_cfg_opts(Fname, Ir, JtblMap),
                    case (al_null(al_car(Vr)) orelse (al_cdr(Vr) =< 0)) of
                        true -> error(("acr-pass-selftest: bad CFG verifier result for " ++ Fname));
                        false ->
                            xa_acr_st_compile_and_verify(
                                al_cdr(Fns),
                                FnLblMap,
                                DataMap,
                                Ncmod,
                                O2P,
                                al_wrap((Cnt + 1)),
                                case (al_cdr(Vr) > MaxNp) of
                                    true -> al_cdr(Vr);
                                    false -> MaxNp
                                end
                            )
                    end
            end
    end.

%% Assert that condition cond-p holds, otherwise abort selftest with msg.
% local
xa_acr_st_assert(CondP, Msg) ->
    case al_truthy(CondP) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED: " ++ Msg))
    end.

%% Cons n trivial filler definitions (st-fill-<i>) onto acc, so a selftest module reaches the parallel size of the
%% fused front half.
% local
xa_acr_st_fill_forms(I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_acr_st_fill_forms(
                al_wrap((I + 1)),
                N,
                al_cons([def, al_sym(("st-fill-" ++ al_str(I))), [x], ['fx+', x, I]], Acc)
            )
    end.

%% Prepare forms as xa-acr-front does, then run the fused fast path (fast-p) or the canonical front half on them.
% local
% !caps: (!jit !io !try)
xa_acr_st_front_run(Forms, O2P, FastP) ->
    Cmod0 = xa_air_prep_cmod_opts(Forms, "all", true, nil, true, O2P, nil, nil, true),
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    Lm = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    case al_truthy(FastP) of
        true -> xa_acr_fr_fast(Cmod0, TopFn, Lm, true, "acr-st: jit");
        false -> xa_acr_fr_seq(Cmod0, TopFn, Lm, true, true, "acr-st: jit")
    end.

%% Assert that the fused fast path returns exactly the canonical front half (-O1 and -O2) on a parallel-size module
%% with a hook stub, and that a malformed stub there fails the fast path and draws the canonical rejection.
% local
% !caps: (!jit !io !try)
xa_acr_st_front_fast_path() ->
    Good = xa_acr_st_fill_forms(
        0,
        180,
        [
            [def, '__acr_rt_link', [p], ['!actors'], ['let', [[s, [self]]], [eq, p, s]]],
            [def, 'do-link', [p], ['!actors'], ['__acr_rt_link', p]]
        ]
    ),
    Bad = xa_acr_st_fill_forms(
        0,
        180,
        [[def, '__acr_rt_link', [p], [eq, p, p]], [def, 'do-link', [p], ['!actors'], ['__acr_rt_link', p]]]
    ),
    FastBad = al_try(fun() -> xa_acr_st_front_run(Bad, nil, true) end),
    FrontBad = al_try(fun() -> xa_acr_front(Bad, nil, true, "acr-st: jit") end),
    xa_acr_st_assert(
        (xa_acr_st_front_run(Good, nil, true) =:= xa_acr_st_front_run(Good, nil, nil)),
        "fused front half differs from the canonical front half (-O1)"
    ),
    xa_acr_st_assert(
        (xa_acr_st_front_run(Good, true, true) =:= xa_acr_st_front_run(Good, true, nil)),
        "fused front half differs from the canonical front half (-O2)"
    ),
    xa_acr_st_assert((al_at(FastBad, 0) =:= err), "fused front half accepted a malformed hook stub"),
    xa_acr_st_expect_msg("front-fast-path-bad-stub", FrontBad, "must declare !actors").

%% Check that no stock actor rt_clo_* label remains in bclo-refs.
% local
xa_acr_st_no_stock_actor_bclos(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> true;
        false -> case al_truthy(xa_acr_p_actor_stock_clo_p(al_car(Refs))) of
            true -> nil;
            false -> xa_acr_st_no_stock_actor_bclos(al_cdr(Refs))
        end
    end.

%% Check feature gating, hook rewrites and forbidden runtime references in audit order.
% local
% !caps: (!jit !io !try)
xa_acr_st_audit_cases() ->
    xa_acr_st_expect_audit_err("mmap-file", [[def, f, nil, ['!fs-ro'], ['mmap-file', "/tmp/x"]]]),
    xa_acr_st_expect_audit_err(
        "xa-jit-call",
        [
            [
                def,
                f,
                nil,
                ['!jit', '!io', '!try'],
                ['xa-jit-call', [quote, [[def, g, nil, 1]]], [quote, g], nil]
            ]
        ]
    ),
    xa_acr_st_expect_audit_err(
        "hclo-mmap-file",
        [[def, f, nil, ['!fs-ro', '!dyn'], ['let', [[g, 'mmap-file']], g]]]
    ),
    begin
        NlForms = [[def, f, nil, ['!net', '!actors'], ['node-listen', 1, 9000]]],
        NlS1 = xa_air_m4b_stage1_user(NlForms, "all", true, nil, nil),
        NlR = al_try(fun() -> xa_acr_audit_and_rewrite_mod(al_nth(4, NlS1), al_nth(2, NlS1), al_nth(6, NlS1), true) end),
        xa_acr_st_assert((al_at(NlR, 0) =:= ok), "node-listen should be accepted by acr-pass now")
    end,
    xa_acr_st_expect_audit_msg(
        "hook-stub-no-cap",
        [[def, '__acr_rt_link', [p], [eq, p, p]], [def, f, [p], ['__acr_rt_link', p]]],
        nil,
        "must declare !actors"
    ),
    xa_acr_st_expect_audit_msg(
        "hook-stub-first-class",
        [
            [def, '__acr_rt_trap_exit', [flag], ['!actors'], ['let', [[s, [self]]], ['if', flag, true, nil]]],
            [def, f, nil, ['!actors', '!dyn'], ['let', [[g, '__acr_rt_trap_exit']], [funcall, g, true]]]
        ],
        nil,
        "first-class value"
    ),
    xa_acr_st_expect_audit_msg(
        "hook-stub-wrong-arity",
        [
            [def, '__acr_rt_exit_signal', [p], ['!actors'], ['let', [[s, [self]]], [eq, p, s]]],
            [def, f, [p], ['!actors'], ['__acr_rt_exit_signal', p]]
        ],
        nil,
        "takes 1 parameter(s), expected 2"
    ),
    xa_acr_st_expect_audit_msg(
        "hook-stub-extra-arity",
        [
            [
                def,
                '__acr_rt_tcp_close',
                [fd, x],
                '!io',
                ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], nil, [eq, fd, x]]]
            ],
            [def, f, [fd], '!io', ['__acr_rt_tcp_close', fd, fd]]
        ],
        nil,
        "takes 2 parameter(s), expected 1"
    ),
    xa_acr_st_expect_audit_msg(
        "hook-stub-f64-o1",
        [
            [
                'def-',
                '__acr_rt_trap_exit',
                [[x, f64]],
                '->',
                f64,
                ['!actors'],
                ['let', [[s, [self]]], ['+', x, 1.0]]
            ],
            [def, f, nil, ['!actors'], [list, "got", ['__acr_rt_trap_exit', 3.14]]]
        ],
        nil,
        "hook stub __acr_rt_trap_exit"
    ),
    xa_acr_st_expect_audit_msg(
        "hook-stub-f64-o2",
        [
            [
                'def-',
                '__acr_rt_trap_exit',
                [[x, f64]],
                '->',
                f64,
                ['!actors'],
                ['let', [[s, [self]]], ['+', x, 1.0]]
            ],
            [def, f, nil, ['!actors'], [list, "got", ['__acr_rt_trap_exit', 3.14]]]
        ],
        true,
        "hook stub __acr_rt_trap_exit"
    ),
    begin
        LinkForms = [
            [def, '__acr_rt_link', [p], ['!actors'], ['let', [[s, [self]]], [eq, p, s]]],
            [def, 'do-link', [p], ['!actors'], ['__acr_rt_link', p]]
        ],
        xa_acr_st_expect_site_msg(
            "hook-site-tailcall-arity",
            LinkForms,
            "bad_site_arity",
            ["val"],
            nil,
            xa_air_mk_term("tailcall", [['imm-sym', "__acr_rt_link"], [var, "p"], [var, "p"]], nil, nil),
            "called with 2 argument(s)"
        ),
        xa_acr_st_expect_site_msg(
            "hook-site-call-arity",
            LinkForms,
            "bad_site_call0",
            ["val"],
            [xa_air_mk_inst([["r", "val"]], "call", [['imm-sym', "__acr_rt_link"]], nil, nil, nil)],
            xa_air_mk_term("ret", [[var, "r"]], nil, nil),
            "called with 0 argument(s)"
        ),
        xa_acr_st_expect_site_msg(
            "hook-site-raw-i64-arg",
            LinkForms,
            "bad_site_i64",
            ["val"],
            nil,
            xa_air_mk_term("tailcall.u", [['imm-sym', "__acr_rt_link"], ['imm-i', 5]], nil, nil),
            "non-val argument"
        ),
        xa_acr_st_expect_site_msg(
            "hook-site-f64-dst",
            LinkForms,
            "bad_site_f64",
            ["val"],
            [xa_air_mk_inst([["r", "f64"]], "call.u", [['imm-sym', "__acr_rt_link"], [var, "p"]], nil, nil, nil)],
            xa_air_mk_term("ret", [[var, "p"]], nil, nil),
            "result is not a single val"
        ),
        xa_acr_st_expect_site_msg(
            "hook-site-f64-tail",
            LinkForms,
            "bad_site_f64_tail",
            ["f64"],
            nil,
            xa_air_mk_term("tailcall", [['imm-sym', "__acr_rt_link"], [var, "p"]], nil, nil),
            "result is not a single val"
        )
    end,
    begin
        SH = xa_air_m4b_stage1_user(
            [
                [
                    def,
                    evil__acr_rt_exit_signal,
                    [p, r],
                    '!io',
                    ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], r, p]]
                ],
                [def, 'pure-kill', [p], '!io', [evil__acr_rt_exit_signal, p, [quote, kill]]],
                [
                    def,
                    '__acr_rt_epoll_wait_fd',
                    [fd, ev, tmo],
                    '!io',
                    ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], nil, fd]]
                ],
                [def, 'raw-wait', [fd], '!io', ['__acr_rt_epoll_wait_fd', fd, 1, 0]],
                [def, '__acr_rt_unlink', [p], ['!actors'], ['let', [[s, [self]]], [eq, p, s]]],
                [def, 'do-unlink', [p], ['!actors'], ['__acr_rt_unlink', p]]
            ],
            "all",
            true,
            nil,
            nil
        ),
        HR = xa_acr_audit_and_rewrite_mod(al_nth(4, SH), al_nth(2, SH), al_nth(6, SH), nil),
        HFns = xa_air_mod_funcs(al_nth(0, HR)),
        HRt = al_car(xa_acr_st_scan_mod(HFns, #{}, #{})),
        SA = xa_air_m4b_stage1_user(
            [
                [
                    def,
                    '__acr_rt_exit_signal',
                    [p, r],
                    ['!actors'],
                    ['let', [[s, [self]]], ['if', [eq, p, s], r, true]]
                ],
                [
                    def,
                    'do-exit',
                    [p, r],
                    ['!actors'],
                    ['let', [[x, ['__acr_rt_exit_signal', p, r]]], ['if', x, 1, 0]]
                ],
                [
                    def,
                    '__acr_rt_udp_send_to',
                    [fd, host, port, data, tmo],
                    '!io',
                    ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], nil, [list, fd, host, port, data, tmo]]]
                ],
                [def, 'do-udp', [fd], '!io', ['__acr_rt_udp_send_to', fd, "127.0.0.1", 9, "x", 0]]
            ],
            "all",
            true,
            nil,
            true
        ),
        AR = xa_acr_audit_and_rewrite_mod(al_nth(4, SA), al_nth(2, SA), al_nth(6, SA), true),
        AFns = xa_air_mod_funcs(al_nth(0, AR)),
        ARt = al_car(xa_acr_st_scan_mod(AFns, #{}, #{})),
        xa_acr_st_assert(
            (not al_truthy(xa_sb_has_p("rt_acr_exit_signal", HRt))),
            "suffix-named function rewritten to a hook"
        ),
        xa_acr_st_assert(
            (not al_truthy(xa_sb_has_p("rt_acr_epoll_wait_fd", HRt))),
            "raw-i64 epoll name rewritten to a hook"
        ),
        xa_acr_st_assert(xa_sb_has_p("rt_acr_unlink", HRt), "missing rt_acr_unlink hook rewrite"),
        xa_acr_st_assert(
            xa_sb_has_p("rt_acr_exit_signal", ARt),
            "missing rt_acr_exit_signal hook rewrite (-O2)"
        ),
        xa_acr_st_assert(
            xa_sb_has_p("rt_acr_udp_send_to", ARt),
            "missing rt_acr_udp_send_to hook rewrite (-O2)"
        ),
        xa_acr_st_assert_hook_cap(HFns, "rt_acr_unlink", "actors", al_cons(0, 0)),
        xa_acr_st_assert_hook_cap(AFns, "rt_acr_exit_signal", "actors", al_cons(0, 0)),
        xa_acr_st_assert_hook_cap(AFns, "rt_acr_udp_send_to", "io", al_cons(0, 0))
    end,
    xa_acr_st_expect_audit_msg(
        "hook-stub-sendfile-io-only",
        [
            [
                def,
                '__acr_rt_tcp_sendfile',
                [fd, spec, tmo],
                '!io',
                ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], nil, fd]]
            ],
            [def, f, [fd], '!io', ['__acr_rt_tcp_sendfile', fd, "x", 0]]
        ],
        nil,
        "must declare !io !fs-ro"
    ),
    begin
        SF = xa_air_m4b_stage1_user(
            [
                [
                    def,
                    '__acr_rt_tcp_sendfile',
                    [fd, spec, tmo],
                    ['!io', '!fs-ro'],
                    ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], nil, fd]]
                ],
                [def, 'do-sendfile', [fd], ['!io', '!fs-ro'], ['__acr_rt_tcp_sendfile', fd, "x", 0]]
            ],
            "all",
            true,
            nil,
            nil
        ),
        FR = xa_acr_audit_and_rewrite_mod(al_nth(4, SF), al_nth(2, SF), al_nth(6, SF), true),
        FFns = xa_air_mod_funcs(al_nth(0, FR)),
        xa_acr_st_assert_hook_cap(FFns, "rt_acr_tcp_sendfile", 3, al_cons(0, 0))
    end,
    SOk = xa_air_m4b_stage1_user([[def, id, [x], x]], "all", true, nil, nil),
    RBclo = al_try(fun() -> xa_acr_audit_and_rewrite_mod(al_nth(4, SOk), al_nth(2, SOk), ["rt_clo_mmap_file"], true) end),
    BadLmod = xa_air_mk_mod(
        "m",
        [["d0", "sym", "rt_b_mmap_file"]],
        xa_air_mod_funcs(al_nth(4, SOk)),
        xa_air_mod_attrs(al_nth(4, SOk))
    ),
    RData = al_try(fun() -> xa_acr_audit_and_rewrite_mod(BadLmod, al_nth(2, SOk), nil, true) end),
    xa_acr_st_assert((al_at(RBclo, 0) =:= err), "bclo-refs0 rt_clo_mmap_file not rejected"),
    xa_acr_st_assert((al_at(RData, 0) =:= err), "lmod-data rt_b_mmap_file not rejected").

%% Exercise rewriting, poll insertion and compilation at both optimization levels; retain O1 stats.
% local
% !caps: (!jit !io !try)
xa_acr_st_rewrite_program() ->
    Forms = [
        [
            def,
            'spin-sum',
            [n, acc],
            ['if', ['fx<=', n, 0], acc, ['spin-sum', ['fx-', n, 1], ['fx+', acc, n]]]
        ],
        [
            def,
            'nested-loop',
            [i, j, acc],
            [
                'if',
                ['fx<=', i, 0],
                acc,
                [
                    'if',
                    ['fx<=', j, 0],
                    ['nested-loop', ['fx-', i, 1], 5, acc],
                    ['nested-loop', i, ['fx-', j, 1], ['fx+', acc, ['fx+', i, j]]]
                ]
            ]
        ],
        [
            def,
            'two-switches',
            [x, y],
            [
                'let',
                [
                    [a, ['case', x, [0, 10], [1, 20], [2, 30], [3, 40], [4, 50], [5, 60], ['else', 99]]],
                    [b, ['case', y, [0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], ['else', 7]]]
                ],
                ['fx+', a, b]
            ]
        ],
        [
            def,
            'mixed-switch',
            [x, y],
            [
                'let',
                [
                    [
                        r,
                        [
                            'case',
                            x,
                            [0, ['fx+', y, 1]],
                            [1, y],
                            [2, ['fx*', y, 2]],
                            [3, 7],
                            [4, y],
                            [5, ['fx-', y, 3]],
                            ['else', 0]
                        ]
                    ]
                ],
                ['fx+', r, 1]
            ]
        ],
        [def, 'make-adder', [k], [lambda, [x], ['fx+', x, k]]],
        [def, ping, [n], ['if', ['fx<=', n, 0], 0, [pong, ['fx-', n, 1]]]],
        [def, pong, [n], ['if', ['fx<=', n, 0], 1, [ping, ['fx-', n, 1]]]],
        [
            def,
            'try-demo',
            [x],
            ['!try'],
            ['xa-try', [lambda, nil, ['if', ['fx=', x, 0], [error, "boom"], ['fx+', x, 1]]]]
        ],
        [
            def,
            'par-demo',
            [xs, v],
            ['!actors', '!dyn'],
            [
                'let*',
                [
                    [f, [future, ['+', 1, 2]]],
                    [fv, [force, f]],
                    [pl, ['par-let', [[a, ['+', 10, 20]], [b, ['+', 30, 40]]], ['+', a, b]]],
                    [m1, [pmap, [lambda, [x], ['+', x, 1]], xs]],
                    [m2, ['pmap-vec', [lambda, [x], ['+', x, 1]], v]],
                    [pf, [pfold, [lambda, [x], x], [lambda, [a, b], ['+', a, b]], 0, xs]],
                    [pclos, [list, force]]
                ],
                [list, fv, pl, m1, m2, pf, pclos]
            ]
        ],
        [
            def,
            'actor-demo',
            [target],
            ['!actors', '!dyn'],
            [
                'let*',
                [
                    [me, [self]],
                    [child, [spawn, [lambda, [a, b], ['fx+', a, b]], [list, 1, 2]]],
                    [mon, [monitor, child]],
                    [t1, ['recv-timeout', 10]],
                    [m1, [recv]],
                    [m2, ['recv-match', [[list, [quote, ok], v], v], ['after', 5, [quote, to]]]],
                    [clos, [list, self, spawn, send, recv, 'recv-timeout', monitor, car]]
                ],
                ['if', [null, target], [list, me, child, mon, t1, m1, m2, clos], [send, target, m2]]
            ]
        ]
    ],
    S1 = xa_air_m4b_stage1_user(Forms, "all", true, nil, nil),
    FnLblMap = xa_acr_st_add_acr_bclos(al_nth(1, S1)),
    Cmod0b = al_nth(2, S1),
    DataMap = al_nth(3, S1),
    Lmod0 = al_nth(4, S1),
    Bclo0 = al_nth(6, S1),
    CoopR = xa_acr_audit_and_rewrite_mod(Lmod0, Cmod0b, Bclo0, nil),
    CoopStats = al_nth(2, CoopR),
    PreR = xa_acr_audit_and_rewrite_mod(Lmod0, Cmod0b, Bclo0, true),
    LmodNew = al_nth(0, PreR),
    BcloNew = al_nth(1, PreR),
    Stats = al_nth(2, PreR),
    Scan = xa_acr_st_scan_mod(xa_air_mod_funcs(LmodNew), #{}, #{}),
    RtSeen = al_car(Scan),
    CloSeen = al_cdr(Scan),
    xa_acr_st_assert((al_nth(2, CoopStats) =:= 0), "coop mode should insert 0 polls"),
    xa_acr_st_assert((al_nth(1, CoopStats) > 0), "coop mode should rewrite actor ops"),
    xa_acr_st_assert((al_nth(0, Stats) > 0), "expected non-zero function count"),
    xa_acr_st_assert((al_nth(1, Stats) >= 12), "expected actor call + closure rewrites"),
    xa_acr_st_assert((al_nth(2, Stats) > 0), "expected preemption polls inserted"),
    xa_acr_st_assert(
        xa_acr_st_no_stock_actor_bclos(BcloNew),
        "stock actor rt_clo_* leaked into bclo-refs-new"
    ),
    xa_acr_st_assert((not al_truthy(xa_sb_has_p("rt_b_self", RtSeen))), "rt_b_self not rewritten"),
    xa_acr_st_assert((not al_truthy(xa_sb_has_p("rt_b_spawn", RtSeen))), "rt_b_spawn not rewritten"),
    xa_acr_st_assert((not al_truthy(xa_sb_has_p("rt_b_send", RtSeen))), "rt_b_send not rewritten"),
    xa_acr_st_assert((not al_truthy(xa_sb_has_p("rt_b_recv", RtSeen))), "rt_b_recv not rewritten"),
    xa_acr_st_assert(
        (not al_truthy(xa_sb_has_p("rt_b_recv_timeout", RtSeen))),
        "rt_b_recv_timeout not rewritten"
    ),
    xa_acr_st_assert(
        (not al_truthy(xa_sb_has_p("rt_b_recv_mbox_raw", RtSeen))),
        "rt_b_recv_mbox_raw not rewritten"
    ),
    xa_acr_st_assert((not al_truthy(xa_sb_has_p("rt_b_monitor", RtSeen))), "rt_b_monitor not rewritten"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_self", RtSeen), "missing rt_acr_self"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_spawn", RtSeen), "missing rt_acr_spawn"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_send", RtSeen), "missing rt_acr_send"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv", RtSeen), "missing rt_acr_recv"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv_timeout", RtSeen), "missing rt_acr_recv_timeout"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv_mbox_raw", RtSeen), "missing rt_acr_recv_mbox_raw"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_monitor", RtSeen), "missing rt_acr_monitor"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_poll", RtSeen), "missing rt_acr_poll"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_self", CloSeen), "missing __acr_b_self"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_spawn", CloSeen), "missing __acr_b_spawn"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_send", CloSeen), "missing __acr_b_send"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_recv", CloSeen), "missing __acr_b_recv"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_recv_timeout", CloSeen), "missing __acr_b_recv_timeout"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_monitor", CloSeen), "missing __acr_b_monitor"),
    Cv = xa_acr_st_compile_and_verify(xa_air_mod_funcs(LmodNew), FnLblMap, DataMap, Cmod0b, nil, 0, 0),
    S1O2 = xa_air_m4b_stage1_user(Forms, "all", true, nil, true),
    PreO2 = xa_acr_audit_and_rewrite_mod(al_nth(4, S1O2), al_nth(2, S1O2), al_nth(6, S1O2), true),
    CvO2 = xa_acr_st_compile_and_verify(
        xa_air_mod_funcs(al_nth(0, PreO2)),
        xa_acr_st_add_acr_bclos(al_nth(1, S1O2)),
        al_nth(3, S1O2),
        al_nth(2, S1O2),
        true,
        0,
        0
    ),
    DtS1 = xa_air_m4b_stage1_user(
        [
            [def, g, [b, x, n], [list, b, x, n]],
            ['def-', f, [[b, str], [m, map]], [g, b, [get, m, 51], 3]],
            [def, 'use-f', [b, m], [f, b, m]]
        ],
        "all",
        true,
        true,
        true
    ),
    DtPre = xa_acr_audit_and_rewrite_mod(al_nth(4, DtS1), al_nth(2, DtS1), al_nth(6, DtS1), true),
    DtCv = xa_acr_st_compile_and_verify(
        xa_air_mod_funcs(al_nth(0, DtPre)),
        xa_acr_st_add_acr_bclos(al_nth(1, DtS1)),
        al_nth(3, DtS1),
        al_nth(2, DtS1),
        true,
        0,
        0
    ),
    xa_acr_st_assert((al_car(CvO2) > 0), "-O2 compile-and-verify returned 0 funcs"),
    xa_acr_st_assert((al_car(DtCv) > 0), "-O2 dead-trampoline program returned 0 funcs"),
    al_cons(Cv, Stats).

%% Check cycle-header safety, exact path lengths and post-RA CFG acceptance and rejection.
% local
% !caps: !try
xa_acr_st_cfg_cases() ->
    begin
        PtrFn = xa_air_opt_rebuild_fn(
            xa_air_mk_fn("ptr_hdr_bad", [["p", "ptr", nil]], ["val"], 0, 0, nil, nil, nil, nil, nil),
            xa_air_list_to_vec(
                [
                    xa_air_mk_blk(
                        0,
                        "entry",
                        [["p", "ptr", nil]],
                        al_vec([]),
                        xa_air_mk_term("jump", [['blk-ref', "hdr", [[var, "p"]]]], nil, nil),
                        nil
                    ),
                    xa_air_mk_blk(
                        1,
                        "hdr",
                        [["q", "ptr", nil]],
                        al_vec([]),
                        xa_air_mk_term("jump", [['blk-ref', "hdr", [[var, "q"]]]], nil, nil),
                        nil
                    )
                ]
            )
        ),
        PtrMod = xa_air_mk_mod("ptr_bad", nil, [PtrFn], nil),
        PtrR = al_try(fun() -> xa_acr_audit_and_rewrite_mod(PtrMod, nil, nil, true) end),
        xa_acr_st_assert((al_at(PtrR, 0) =:= err), "cycle header with raw ptr param was not rejected")
    end,
    xa_acr_st_assert(
        (xa_acr_cfg_all_paths(
            0,
            5,
            nil,
            0,
            al_vec([1, 2, 4, 3, 7]),
            al_vec([[1, 2], [3], [3], nil, nil]),
            "decimal_diamond",
            "acr-cfg: poll-free cycle detected in "
        ) =:= 8),
        "longest post-RA path did not include the longer arm and shared join"
    ),
    xa_acr_st_expect_cfg_err(
        "poll-free-loop-after-entry",
        "mut_loop",
        [
            [0, "xfn_mut_loop"],
            [18, 5],
            [9, "rt_acr_poll"],
            [0, ".Lhdr"],
            [12, 7, 8],
            [10, 7, 0],
            [5, "ne", ".Lhdr"],
            [19, 5],
            [21]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "poll-free-entry-loop",
        "mut_entry_loop",
        [[0, "xfn_mut_el"], [12, 7, 8], [5, "ne", "xfn_mut_el"], [21]]
    ),
    xa_acr_st_expect_cfg_err(
        "unpolled-ext-tail-jmp",
        "mut_tail",
        [[0, "xfn_mut_tail"], [7, "xfn_other"]]
    ),
    xa_acr_st_expect_cfg_err(
        "unpolled-indirect-jmp-r",
        "mut_ind",
        [[0, "xfn_mut_ind"], [2, 11, 10, 4], [60, 11]]
    ),
    xa_acr_st_expect_cfg_err(
        "spoofed-jtbl-clobbered-reg",
        "mut_spoof",
        [[0, "xfn_mut_spoof"], [15, 11, "xjtbl_0"], [2, 11, 10, 4], [60, 11], [0, "xjta_0"], [21]]
    ),
    xa_acr_st_expect_cfg_err(
        "backedge-lands-after-poll",
        "mut_after_poll",
        [[0, "xfn_mut_ap"], [9, "rt_acr_poll"], [0, ".Lafter"], [11, 7, 8], [7, ".Lafter"]]
    ),
    xa_acr_st_expect_cfg_err(
        "address-taken-pad-ext-tail-jmp",
        "mut_pad",
        [[0, "xfn_mut_pad"], [15, 0, 90000002], [9, "rt_acr_poll"], [21], [0, 90000002], [7, "xfn_other"]]
    ),
    xa_acr_st_expect_cfg_err(
        "shield-bypass-dead-edge-into-pad",
        "shield_bypass",
        [
            [0, "xfn_shield"],
            [15, 0, 90000002],
            [9, "rt_acr_poll"],
            [21],
            [0, 90000001],
            [7, 90000002],
            [0, 90000002],
            [7, "xfn_other"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "polled-edge-into-pad",
        "mut_polled_pad",
        [
            [0, "xfn_mut_pp"],
            [15, 0, 90000002],
            [9, "rt_acr_poll"],
            [7, 90000002],
            [0, 90000002],
            [7, "xfn_other"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "rip-load-addr-taken-pad",
        "mut_rip_pad",
        [[0, "xfn_mut_rp"], [16, 1, 90000002], [9, "rt_acr_poll"], [0, 90000002], [7, "xfn_other"]]
    ),
    xa_acr_st_expect_cfg_err(
        "local-call-target-entry",
        "mut_lcall",
        [[0, "xfn_mut_lc"], [9, "rt_acr_poll"], [9, 90000002], [21], [0, 90000002], [7, "xfn_other"]]
    ),
    xa_acr_st_expect_cfg_err(
        "global-entry-after-poll",
        "mut_global",
        [[0, "xfn_mut_ge"], [9, "rt_acr_poll"], [0, "xfn_mut_ge_alt"], [7, "xfn_other"]]
    ),
    begin
        DeadR = xa_acr_verify_post_ra_cfg(
            "dead_tramp",
            [
                [0, "xfn_dead_tramp"],
                [9, "rt_acr_poll"],
                [10, 1, 7],
                [5, "ne", 90000040],
                [7, 90000042],
                [0, 90000039],
                [7, 90000040],
                [0, 90000042],
                [7, "xfn_other"],
                [0, 90000040],
                [9, "rt_b_map_get_raw"],
                [7, 90000042]
            ]
        ),
        ImmR = xa_acr_verify_post_ra_cfg(
            "dead_tramp_imm",
            [
                [0, "xfn_dead_imm"],
                [9, "rt_acr_poll"],
                [4, 1, 90000042],
                [10, 1, 90000039],
                [5, "ne", 90000040],
                [7, 90000042],
                [0, 90000039],
                [7, 90000040],
                [0, 90000042],
                [7, "xfn_other"],
                [0, 90000040],
                [9, "rt_b_map_get_raw"],
                [7, 90000042]
            ]
        ),
        xa_acr_st_assert(
            (al_car(DeadR) =:= true),
            "dead -O2 trampoline label wrongly treated as an entry root"
        ),
        xa_acr_st_assert((al_car(ImmR) =:= true), "numeric immediate wrongly treated as a label reference")
    end,
    JtIr = [
        [0, "xfn_jt"],
        [9, "rt_acr_poll"],
        [10, 0, 0],
        [5, "e", "xjta_b_1"],
        [0, ".Ldisp"],
        [15, 11, "xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "xjta_b_2"],
        [21],
        [4, 0, 1],
        [21],
        [0, "xjta_b_1"],
        [7, ".Ldisp"]
    ],
    JtOkIr = [
        [0, "xfn_jt_ok"],
        [9, "rt_acr_poll"],
        [15, 11, "xjtbl_8"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "xjta_b_3"],
        [21],
        [4, 0, 1],
        [21],
        [0, "xjta_b_4"],
        [4, 0, 2],
        [21]
    ],
    JtOk = xa_acr_verify_post_ra_cfg_opts("jt_ok", JtOkIr, xa_sb_put("xjtbl_8", ["xjta_b_3", "xjta_b_4"], #{})),
    xa_acr_st_expect_cfg_err_jt(
        "jtbl-exact-target-poll-free-cycle",
        "jt_cycle",
        JtIr,
        xa_sb_put("xjtbl_7", ["xjta_b_2", "xjta_b_1"], #{})
    ),
    xa_acr_st_expect_cfg_err_jt(
        "jtbl-nonlocal-target",
        "jt_ext",
        JtOkIr,
        xa_sb_put("xjtbl_8", ["xjta_b_3", "xfn_other"], #{})
    ),
    xa_acr_st_expect_cfg_err_jt(
        "jtbl-missing-table",
        "jt_missing",
        JtOkIr,
        xa_sb_put("xjtbl_9", ["xjta_b_3"], #{})
    ),
    xa_acr_st_assert((al_car(JtOk) =:= true), "exact jump-table wiring rejected a valid dispatch").

%% In the load-to-jump window, only the whitelisted non-clobbering moves preserve the exact table edge.
% local
% !caps: !try
xa_acr_st_jtbl_move_cases() ->
    Prefix = [[0, "xfn_jt_move"], [9, "rt_acr_poll"], [15, 11, "xjtbl_8"], [44, 11, 11, 0]],
    Suffix = [[60, 11], [0, "xjta_b_3"], [21]],
    Tables = xa_sb_put("xjtbl_8", ["xjta_b_3"], #{}),
    Valid = xa_append_fast(Prefix, [[1, 0, 3] | [[1, 1, 11] | al_cons([2, 10, 5, -16], Suffix)]]),
    Clobber = xa_append_fast(Prefix, [[1, 0, 3] | al_cons([1, 11, 3], Suffix)]),
    ClobberMem = xa_append_fast(Prefix, al_cons([2, 11, 5, -16], Suffix)),
    NonFrame = xa_append_fast(Prefix, al_cons([2, 0, 11, 0], Suffix)),
    xa_acr_st_assert(
        al_car(xa_acr_verify_post_ra_cfg_opts("jt_move", Valid, Tables)),
        "unrelated moves invalidated a loaded jump table"
    ),
    xa_acr_st_expect_cfg_err_jt("jtbl-loaded-target-clobbered", "jt_move", Clobber, Tables),
    xa_acr_st_expect_cfg_err_jt("jtbl-restore-clobbers-target", "jt_move", ClobberMem, Tables),
    xa_acr_st_expect_cfg_err_jt("jtbl-non-frame-load", "jt_move", NonFrame, Tables).

%% Jump-table dispatch fixture with the instructions `mid` between its table load and `jmp r11` (two copy-free targets
%% listed in table xjtbl_jr, plus the bounds-check default).
% local
xa_acr_st_jr_ir(Mid) ->
    xa_append_fast(
        [
            [0, "xfn_jr"],
            [9, "rt_acr_poll"],
            [1, 0, 3],
            [10, 0, 2],
            [5, "ae", ".Ljr_def"],
            [15, 11, "xjtbl_jr"],
            [44, 11, 11, 0]
        ],
        xa_append_fast(
            Mid,
            [
                [60, 11],
                [0, "xjta_b_jr0"],
                [4, 0, 1],
                [21],
                [0, "xjta_b_jr1"],
                [4, 0, 2],
                [21],
                [0, ".Ljr_def"],
                [4, 0, 3],
                [21]
            ]
        )
    ).

%% Poll-free cycle fixture: target xjta_b_jr1 of the xjtbl_jr dispatch, with the instructions `mid` between its table
%% load and `jmp r11`, jumps straight back to the dispatch.
% local
xa_acr_st_jr_cycle_ir(Mid) ->
    xa_append_fast(
        [[0, "xfn_jrc"], [9, "rt_acr_poll"], [0, ".Ljr_disp"], [15, 11, "xjtbl_jr"], [44, 11, 11, 0]],
        xa_append_fast(Mid, [[60, 11], [0, "xjta_b_jr0"], [21], [0, "xjta_b_jr1"], [7, ".Ljr_disp"]])
    ).

%% Run the x86-64 verifier on IR with jump-table map jm and assert an acr-cfg reject naming needle.
% local
% !caps: !try
xa_acr_st_expect_cfg_msg(Label, Ir, Jm, Needle) ->
    R = al_try(fun() -> xa_acr_verify_post_ra_cfg_opts(Label, Ir, Jm) end),
    case ((al_at(R, 0) =:= err) andalso
        al_truthy(xa_acr_p_starts_with_p(al_at(R, 1), "acr-cfg:")) andalso
        (string_find(al_at(R, 1), Needle, 0) >= 0)) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED (expected acr-cfg reject containing \"" ++ Needle ++ "\" for " ++ Label ++ "): " ++ format_sexp(R)))
    end.

%% Compile forms through Stage 1, the ACR rewrite, the x86-64 backend and the production peephole at -O1 and -O2,
%% verifying each function's post-RA CFG with its exact jump tables (an unclaimed target aborts the selftest).
% local
% !caps: (!jit !io !try)
xa_acr_st_jt_pipeline(Label, Forms) ->
    S1 = xa_air_m4b_stage1_user(Forms, "all", true, nil, nil),
    R1 = xa_acr_audit_and_rewrite_mod(al_nth(4, S1), al_nth(2, S1), al_nth(6, S1), true),
    Cv1 = xa_acr_st_compile_and_verify(
        xa_air_mod_funcs(al_nth(0, R1)),
        xa_acr_st_add_acr_bclos(al_nth(1, S1)),
        al_nth(3, S1),
        al_nth(2, S1),
        nil,
        0,
        0
    ),
    S2 = xa_air_m4b_stage1_user(Forms, "all", true, nil, true),
    R2 = xa_acr_audit_and_rewrite_mod(al_nth(4, S2), al_nth(2, S2), al_nth(6, S2), true),
    Cv2 = xa_acr_st_compile_and_verify(
        xa_air_mod_funcs(al_nth(0, R2)),
        xa_acr_st_add_acr_bclos(al_nth(1, S2)),
        al_nth(3, S2),
        al_nth(2, S2),
        true,
        0,
        0
    ),
    xa_acr_st_assert(((al_car(Cv1) > 0) andalso (al_car(Cv2) > 0)), (Label ++ " compiled 0 funcs")).

%% Source of `name`, a dense switch on code (keys 20..29, default arm dflt) that runs only when p0 equals k: the
%% backend then knows the value its saved temp is restored to before `jmp r11` and constant forwarding rewrites
%% that restore into `mov reg, imm`, or `xor reg, reg` for 0.
% local
xa_acr_st_jt_const_sw(Name, K, Dflt) ->
    [
        def,
        Name,
        [[p0, i64], [code, i64]],
        '->',
        str,
        [
            'if',
            ['fx=', p0, K],
            [
                'case',
                code,
                [20, "a"],
                [21, "b"],
                [22, "c"],
                [23, "d"],
                [24, "e"],
                [25, "f"],
                [26, "g"],
                [27, "h"],
                [28, "i"],
                [29, "j"],
                ['else', Dflt]
            ],
            [str, p0]
        ]
    ].

%% Constant-forwarded temp restores keep the dispatch: `mov reg, imm` and a self-zeroing xor32/xor64 verify, a
%% poll-free cycle through either stays caught through the exact table edges, and the same forms writing r11 and a
%% non-self xor32 fail closed. The switches whose restore the production peephole forwards from p0 = 999, 0, -42 and
%% 268435455 (the largest fixnum whose tagged value fits an i32), and with p0 absent from the arms, verify.
% local
% !caps: (!jit !io !try)
xa_acr_st_jt_const_restore_cases(Jm) ->
    xa_acr_st_assert(
        al_car(xa_acr_verify_post_ra_cfg_opts("jr_mov_imm", xa_acr_st_jr_ir([[4, 0, 42]]), Jm)),
        "a mov reg, imm temp restore dropped the jump-table dispatch"
    ),
    xa_acr_st_assert(
        al_car(xa_acr_verify_post_ra_cfg_opts("jr_xor32_self", xa_acr_st_jr_ir([[163, 0, 0]]), Jm)),
        "a self-zeroing xor32 temp restore dropped the jump-table dispatch"
    ),
    xa_acr_st_assert(
        al_car(xa_acr_verify_post_ra_cfg_opts("jr_xor64_self", xa_acr_st_jr_ir([[27, 0, 0]]), Jm)),
        "a self-zeroing xor64 temp restore dropped the jump-table dispatch"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_cycle_mov_imm",
        xa_acr_st_jr_cycle_ir([[4, 0, 42]]),
        Jm,
        "poll-free cycle"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_cycle_xor32",
        xa_acr_st_jr_cycle_ir([[163, 0, 0]]),
        Jm,
        "poll-free cycle"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_mov_imm_r11",
        xa_acr_st_jr_ir([[4, 11, 42]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_xor32_r11",
        xa_acr_st_jr_ir([[163, 11, 11]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_xor64_r11",
        xa_acr_st_jr_ir([[27, 11, 11]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_xor32_mix",
        xa_acr_st_jr_ir([[163, 0, 3]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_jt_pipeline(
        "constant-forwarded restore program",
        [
            xa_acr_st_jt_const_sw('jr-b2', 999, [cat, [str, p0], [str, code]]),
            xa_acr_st_jt_const_sw('jr-b2-zero', 0, [cat, [str, p0], [str, code]]),
            xa_acr_st_jt_const_sw('jr-b2-neg', -42, [cat, [str, p0], [str, code]]),
            xa_acr_st_jt_const_sw('jr-b2-i32', 268435455, [cat, [str, p0], [str, code]]),
            xa_acr_st_jt_const_sw('jr-b2-min', 999, [str, code])
        ]
    ).

%% Complements xa-acr-st-jtbl-move-cases: a poll-free cycle through a target of a dispatch whose temp restore was
%% forwarded into a copy is still caught (its edges stay the exact table), any other instruction in the load-to-jump
%% window (an ALU op, a lea, a store, a call) drops the dispatch, constant-forwarded restores keep it
%% (xa-acr-st-jt-const-restore-cases), and the nested switches of exp.cron err-text, whose restore slot forwarding
%% rewrites into a copy (as in exp.protobuf dec-scalar and exp.dwarf_line exec-ext), verify.
% local
% !caps: (!jit !io !try)
xa_acr_st_jt_restore_cases() ->
    Jm = xa_sb_put("xjtbl_jr", ["xjta_b_jr0", "xjta_b_jr1"], #{}),
    xa_acr_st_expect_cfg_msg("jr_cycle", xa_acr_st_jr_cycle_ir([[1, 0, 3]]), Jm, "poll-free cycle"),
    xa_acr_st_expect_cfg_msg(
        "jr_xor_mix",
        xa_acr_st_jr_ir([[27, 0, 3]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_lea",
        xa_acr_st_jr_ir([[14, 0, 3, 8]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_store",
        xa_acr_st_jr_ir([[3, 5, -16, 0]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_call",
        xa_acr_st_jr_ir([[9, "rt_b_cons"]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_jt_const_restore_cases(Jm),
    xa_acr_st_jt_pipeline(
        "nested switch program",
        [
            [
                'def-',
                'nest-sw',
                [[code, i64]],
                '->',
                str,
                [
                    'case',
                    code,
                    [20, "unknown rule part"],
                    [21, "duplicate rule part"],
                    [22, "malformed rule part"],
                    [23, "unsupported rule part"],
                    [24, "FREQ is required"],
                    [25, "COUNT and UNTIL are mutually exclusive"],
                    [26, "BYDAY ordinals need FREQ=MONTHLY or YEARLY"],
                    [27, "BYMONTHDAY is not allowed with FREQ=WEEKLY"],
                    [28, "BYSETPOS needs another BYxxx part"],
                    [29, "BYDAY ordinal outside -5..5 for a monthly scope"],
                    [
                        'else',
                        [
                            cat,
                            "invalid value for ",
                            [
                                'case',
                                code,
                                [0, "FREQ"],
                                [1, "INTERVAL (1..10000)"],
                                [2, "COUNT (1..100000)"],
                                [3, "UNTIL (YYYYMMDDTHHMMSSZ)"],
                                [4, "WKST"],
                                [5, "BYMONTH"],
                                [6, "BYMONTHDAY"],
                                [7, "BYDAY"],
                                [8, "BYHOUR"],
                                [9, "BYMINUTE"],
                                [10, "BYSECOND"],
                                ['else', "BYSETPOS"]
                            ]
                        ]
                    ]
                ]
            ],
            [def, 'use-nest-sw', [c], ['nest-sw', c]]
        ]
    ).

%% Verify inline 2-instruction x86-64 preemption fast-path acceptance (GS + tc-r15) and fail-closed mutation rejection.
% local
% !caps: !try
xa_acr_st_inline_poll_cases() ->
    GsB = xa_acr_inline_dec_bytes_gs(),
    R15B = xa_acr_inline_dec_bytes_r15(),
    BadOffB = bytes_concat([bytes_u32(746801253), bytes_byte(37), bytes_u32(122888), bytes_byte(1)]),
    BadImmB = bytes_concat([bytes_u32(746801253), bytes_byte(37), bytes_u32(122880), bytes_byte(0)]),
    LoopSrc = [
        [0, "xfn_ip_ok"],
        [9, "rt_acr_poll"],
        [0, ".Lhdr"],
        [9, "rt_acr_poll"],
        [12, 7, 8],
        [10, 7, 0],
        [5, "ne", ".Lhdr"],
        [21]
    ],
    GsIr = xa_acr_inline_poll_x64(LoopSrc, "ip_ok", nil),
    R15Ir = xa_acr_inline_poll_x64(LoopSrc, "ip_ok_r15", true),
    GsV = xa_acr_verify_post_ra_cfg_norm("ip_ok", GsIr, nil, nil),
    R15V = xa_acr_verify_post_ra_cfg_norm("ip_ok_r15", R15Ir, nil, true),
    xa_acr_st_assert((al_car(GsV) =:= true), "valid GS inline poll loop rejected"),
    xa_acr_st_assert((al_car(R15V) =:= true), "valid tc-r15 inline poll loop rejected"),
    xa_acr_st_expect_cfg_err_mode("inline-r15-loop-in-gs-mode", "ip_r15_gs", R15Ir, nil),
    xa_acr_st_expect_cfg_err_mode("inline-gs-loop-in-r15-mode", "ip_gs_r15", GsIr, true),
    xa_acr_st_expect_cfg_err_mode(
        "inline-r15-tail-in-gs-mode",
        "ip_r15_t_gs",
        [
            [0, "xfn_ip_rg"],
            [48, R15B],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ],
        nil
    ),
    xa_acr_st_expect_cfg_err_mode(
        "inline-gs-tail-in-r15-mode",
        "ip_gs_t_r15",
        [
            [0, "xfn_ip_gr"],
            [48, GsB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ],
        true
    ),
    xa_acr_st_expect_cfg_err(
        "inline-missing-dec",
        "ip_no_dec",
        [
            [0, "xfn_ip_nd"],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-wrong-off",
        "ip_bad_off",
        [
            [0, "xfn_ip_bo"],
            [48, BadOffB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-wrong-imm",
        "ip_bad_imm",
        [
            [0, "xfn_ip_bi"],
            [48, BadImmB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-wrong-cc",
        "ip_bad_cc",
        [
            [0, "xfn_ip_cc"],
            [48, GsB],
            [5, "l", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-wrong-callee",
        "ip_bad_callee",
        [
            [0, "xfn_ip_cal"],
            [48, GsB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_self"],
            [7, ".Lacr_pr_0"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-missing-resume-jmp",
        "ip_no_jmp",
        [
            [0, "xfn_ip_nj"],
            [48, GsB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [21]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-wrong-resume-target",
        "ip_bad_res",
        [
            [0, "xfn_ip_br"],
            [48, GsB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_other"],
            [0, ".Lacr_other"],
            [21]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-dup-cold-lbl",
        "ip_dup_cold",
        [
            [0, "xfn_ip_dc"],
            [48, GsB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"],
            [0, ".Lacr_p_0"],
            [21]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-loop-bad-cc",
        "ip_loop_cc",
        [
            [0, "xfn_ip_lc"],
            [9, "rt_acr_poll"],
            [0, ".Lhdr"],
            [48, GsB],
            [5, "l", ".Lacr_p_1"],
            [0, ".Lacr_pr_1"],
            [12, 7, 8],
            [5, "ne", ".Lhdr"],
            [21],
            [0, ".Lacr_p_1"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_1"]
        ]
    ).

%% Check audit, actor rewrites, polls and post-RA CFG safety in pipeline order.
% !caps: (!jit !io !try)
xa_acr_selftest_pass() ->
    xa_acr_st_audit_cases(),
    R = xa_acr_st_rewrite_program(),
    Cv = al_car(R),
    Stats = al_cdr(R),
    xa_acr_st_cfg_cases(),
    xa_acr_st_jtbl_move_cases(),
    xa_acr_st_jt_restore_cases(),
    xa_acr_st_inline_poll_cases(),
    xa_acr_st_front_fast_path(),
    ("acr-pass-selftest ok: funcs=" ++ al_str(al_car(Cv)) ++ " rewrites=" ++ al_str(al_nth(1, Stats)) ++ " polls=" ++ al_str(al_nth(2, Stats)) ++ " max_nonpoll=" ++ al_str(al_cdr(Cv))).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

