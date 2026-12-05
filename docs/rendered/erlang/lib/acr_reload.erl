% [Alien pure view (erlang) | 128 fns, 22 structs | 81 effectful]
% effects: spawn=5
-module(acr_reload).
-export([reload_sha256_hex/1, reload_validate_xao_bytes/3, reload_validate_xao_file/3, reload_build_xao7_bytes/5, versionspec_version/1, versionspec_metadata/1, versionspec_xao_info/1, make_version_spec/7, reload_registry_start/0, reload_register_version/2, reload_load_xao_version/5, reload_get_version/2, reload_current_version/1, reload_history/1, reload_registry_stop/1, reload_server_start/3, reload_call_result/3, reload_call/3, reload_cast/2, reload_upgrade/5, reload_downgrade/4, reload_suspend_lease/3, reload_suspend/2, reload_resume/2, reload_status/2, reload_server_stop/2, reload_fleet_start/4, reload_fleet_stop/2, reload_fleet_upgrade/8]).
-export_type([reloadsrvpid/5, modactorpid/5, reloadregpid/5]).

%% Verified metadata extracted from a real XAO7 (.xao2) or XAO1 (.xao) artifact.
-record(xaoinfo, {format, obj_id, arch, flags, text_len, gdata_len, cdata_len, sha256_hex, byte_len}).

%% Keep section lengths and definition/relocation bounds for final cross-checks.
-record(xao1bound, {section, offset, width, arch, reference}).

%% Descriptor for one versioned actor behavior module supporting hot upgrade and rollback.
%% The !e parameter publishes the behavior callbacks' capabilities, so the whole reload path
%% invokes them through statically checked calls instead of dynamic dispatch.
-record(versionspece, {version, handle_call, handle_cast, code_change, rollback_fn, health_check, metadata, xao_info}).

%% Structured audit record capturing every registry and lifecycle reload transition.
-record(reloadauditentry, {seq, timestamp_ns, action, from_vsn, to_vsn, outcome, detail}).

%% Point-in-time status snapshot returned by reload-status.
-record(reloadstatus, {version, suspended, queued_count, upgrade_count, downgrade_count, rollback_count, canary_active, last_error, shadow_divergences}).

%% Per-worker result in input order, including unconfirmed status/restore/resume.
-record(fleetworkeroutcome, {version, upgrade, rollback, resume, error}).

%% Summary returned by reload-fleet-upgrade after a canary or atomic fleet rollout.
-record(fleetupgradereport, {strategy, target_vsn, upgraded_count, rolled_back_count, committed, completed, error, workers}).

%% Serializable registry entry referencing a stable behavior module actor.
-record(regmodentry, {version, mod_pid, metadata, xao_info}).

%% Internal state maintained by the versioned code registry GenServer.
-record(regstate, {entries, current, history_rev, next_seq, committed}).

%% Two-list FIFO keeps takes and pushes amortized constant time.
-record(reloadqueue, {front, back, count}).

%% Keep the exact old behavior and state plus a continuously replayed old-schema state.
-record(rollbacksnap, {old_entry, old_state, replayed_state, canary_deadline, restored}).

%% Reserve a server for a coordinator and release it automatically when its lease expires.
-record(lease, {owner, deadline, hold}).

%% Complete server state; the receive loop serializes all changes to these fields.
-record(srvstate, {reg, entry, app, lease, queue, snap, ups, downs, rollbacks, last_error, divergences}).

%% Pair each worker with its rollout state, preserving input order in the final report.
-record(fleetitem, {worker, reserved, upgrade, error}).

%% Backwards-compatible 5-parameter spelling of a spec whose callbacks publish no effects:
%% only this instantiation pays for dynamic invocation.
%% -type versionspec(S, Q, R, K, X) :: versionspece(S, Q, R, K, X).

%% Correlated replies use a one-shot inbox for each public operation.
%% -type reloadsrvreply(R) :: {srvcallreply, integer(), R} | {srvcallfailed, integer(), string()} | {srvupgradereply, integer(), result:result(atom(), string())} | {srvboolreply, integer(), boolean()} | {srvstatusreply, integer(), reloadstatus()} | {srvrestored, integer(), atom()} | {srvstopped, integer()} | {srvrpcdone, pid(), reloadsrvreply(R) | nil}.

%% A worker returns exactly one typed value or a failure before exiting. WorkRefused is produced
%% only by the server itself, when an operation could not be forwarded and no user code ran.
%% -type workvalue(S, R) :: {workcall, S, R} | {workstate, S} | {workhealth} | {workrefused, string()}.

%% Mailbox commands carry absolute monotonic deadlines on mutations that can arrive late.
%% -type reloadsrvmsg(S, Q, R, K, X) :: {srvcall, integer(), pid(), Q} | {srvcast, K} | {srvupgrade, integer(), pid(), atom(), X, integer(), integer(), pid() | nil, boolean()} | {srvsuspend, integer(), pid(), integer(), integer(), pid() | nil, boolean()} | {srvresume, integer(), pid(), pid() | nil, boolean()} | {srvrestoresnapshot, integer(), pid(), pid()} | {srvgetstatus, integer(), pid()} | {srvgetfleetstatus, integer(), pid(), pid()} | {srvstop, integer(), pid()} | {srvdrain} | {srvworkstarted, integer(), pid()} | {srvworkdone, integer(), result:result(workvalue(S, R), string())}.

%% Typed address for servers carrying the same behavior schema.
-type reloadsrvpid(_S, _Q, _R, _K, _X) :: pid().

%% Serializable behavior invocation, executed only inside an isolated worker.
%% -type workop(S, Q, K, X) :: {docall, S, Q} | {docast, S, K} | {dochange, atom(), S, X} | {dohealth, S} | {dorollback, atom(), atom(), S}.

%% A module actor owns the closures but never executes application code itself.
%% -type modactormsg(S, Q, R, K, X) :: {modwork, integer(), reloadsrvpid(S, Q, R, K, X), integer(), workop(S, Q, K, X)} | {modstop}.

%% Typed address for the dispatch-only module actor.
-type modactorpid(_S, _Q, _R, _K, _X) :: pid().

%% Synchronous request protocol for the versioned code registry GenServer.
%% -type reloadregreq(S, Q, R, K, X) :: {regregister, regmodentry(S, Q, R, K, X), atom(), string()} | {reggetentry, atom()} | {regsetcurrent, atom(), integer()} | {regcommitfleet, pid(), atom(), integer()} | {regfleetcommitted, pid()} | {regforgetfleet, pid()} | {reggetcurrent} | {regrecordaudit, atom(), atom() | nil, atom(), atom(), string()} | {reggethistory} | {regshutdownmods}.

%% Synchronous reply protocol returned by the versioned code registry GenServer.
%% -type reloadregresp(S, Q, R, K, X) :: {regok, atom()} | {regerr, string()} | {regentry, regmodentry(S, Q, R, K, X) | nil} | {regcurrent, atom() | nil} | {reghistory, list(reloadauditentry())}.

%% Typed pid alias for a versioned code registry actor.
-type reloadregpid(_S, _Q, _R, _K, _X) :: pid().

%% Buffered business traffic is separate from control messages, with a fixed capacity.
%% -type reloadpending(Q, R, K) :: {pendcall, integer(), pid(), Q} | {pendcast, K}.

% module acr_reload

make_xaoinfo(Format, ObjId, Arch, Flags, TextLen, GdataLen, CdataLen, Sha256Hex, ByteLen) -> #xaoinfo{format = Format, obj_id = ObjId, arch = Arch, flags = Flags, text_len = TextLen, gdata_len = GdataLen, cdata_len = CdataLen, sha256_hex = Sha256Hex, byte_len = ByteLen}.
xaoinfo_p(X) -> is_record(X, xaoinfo).
xaoinfo_format(#xaoinfo{format = Val}) -> Val.
xaoinfo_with_format(Rec, Val) -> Rec#xaoinfo{format = Val}.
xaoinfo_obj_id(#xaoinfo{obj_id = Val}) -> Val.
xaoinfo_with_obj_id(Rec, Val) -> Rec#xaoinfo{obj_id = Val}.
xaoinfo_arch(#xaoinfo{arch = Val}) -> Val.
xaoinfo_with_arch(Rec, Val) -> Rec#xaoinfo{arch = Val}.
xaoinfo_flags(#xaoinfo{flags = Val}) -> Val.
xaoinfo_with_flags(Rec, Val) -> Rec#xaoinfo{flags = Val}.
xaoinfo_text_len(#xaoinfo{text_len = Val}) -> Val.
xaoinfo_with_text_len(Rec, Val) -> Rec#xaoinfo{text_len = Val}.
xaoinfo_gdata_len(#xaoinfo{gdata_len = Val}) -> Val.
xaoinfo_with_gdata_len(Rec, Val) -> Rec#xaoinfo{gdata_len = Val}.
xaoinfo_cdata_len(#xaoinfo{cdata_len = Val}) -> Val.
xaoinfo_with_cdata_len(Rec, Val) -> Rec#xaoinfo{cdata_len = Val}.
xaoinfo_sha256_hex(#xaoinfo{sha256_hex = Val}) -> Val.
xaoinfo_with_sha256_hex(Rec, Val) -> Rec#xaoinfo{sha256_hex = Val}.
xaoinfo_byte_len(#xaoinfo{byte_len = Val}) -> Val.
xaoinfo_with_byte_len(Rec, Val) -> Rec#xaoinfo{byte_len = Val}.

%% Convert a 0..15 nibble integer to its lowercase ASCII hex character code.
% local
% -spec hex_nibble(integer()) -> integer().
hex_nibble(N) ->
    case (N < 10) of
        true -> al_wrap((48 + N));
        false -> al_wrap((87 + N))
    end.

%% Tail-recursively encode a binary byte string into lowercase hexadecimal.
% local
% -spec bytes_to_hex_loop(string(), integer(), integer(), list(string())) -> string().
bytes_to_hex_loop(Raw, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            B = al_at(Raw, Pos),
            Hi = bytes_byte(hex_nibble((B bsr 4))),
            Lo = bytes_byte(hex_nibble((B band 15))),
            bytes_to_hex_loop(Raw, al_wrap((Pos + 1)), N, [Lo | al_cons(Hi, Acc)])
    end.

%% Compute the lowercase 64-character SHA-256 hex digest of an arbitrary byte string.
% -spec reload_sha256_hex(string()) -> string().
reload_sha256_hex(Raw) ->
    Digest = sha256(Raw),
    bytes_to_hex_loop(Digest, 0, al_len(Digest), nil).

%% Return true when section length v is non-negative and within the 256 MiB XAO cap.
% local
% -spec xao_sec_len_ok(integer()) -> boolean().
xao_sec_len_ok(V) ->
    ((V >= 0) andalso (V =< 268435456)).

%% Advance across one packed BTBL field in an XAO7 binary, returning -1 on bounds error.
% local
% -spec xao_btbl_field_end(string(), integer(), integer(), integer(), integer()) -> integer().
xao_btbl_field_end(Bin, Pos, N, Clen, Need) ->
    P1 = al_wrap((Pos + 4)),
    case (P1 > N) of
        true -> -1;
        false ->
            Off = bytes_u32_at(Bin, Pos),
            case (Off =:= 4294967295) of
                true -> P2 = al_wrap((P1 + 4)),
                case (P2 > N) of
                    true -> -1;
                    false ->
                        End = al_wrap((P2 + bytes_u32_at(Bin, P1))),
                        case (End =< N) of
                            true -> End;
                            false -> -1
                        end
                end;
                false -> case (al_wrap((Off + Need)) =< Clen) of
                    true -> P1;
                    false -> -1
                end
            end
    end.

%% Validate packed XAO7 BTBL framing and .cdata offset bounds without raising.
% local
% -spec xao_validate_btbl(string(), integer(), integer(), integer()) -> boolean().
xao_validate_btbl(Bin, Pos, N, Clen) ->
    case (Pos =:= N) of
        true -> true;
        false -> case (al_wrap((Pos + 8)) > N) of
            true -> nil;
            false -> Clo = bytes_u32_at(Bin, Pos),
            Name = bytes_u32_at(Bin, al_wrap((Pos + 4))),
            case ((not (Clo =:= 4294967295)) andalso (not (Name =:= 4294967295))) of
                true ->
                    case (al_wrap((Clo + 16)) =< Clen) of
                        true ->
                            case (Name < Clen) of
                                true ->
                                    xao_validate_btbl(Bin, al_wrap((Pos + 8)), N, Clen);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false ->
                    P1 = xao_btbl_field_end(Bin, Pos, N, Clen, 16),
                    case (P1 < 0) of
                        true -> nil;
                        false ->
                            P2 = xao_btbl_field_end(Bin, P1, N, Clen, 1),
                            case (P2 >= 0) of true -> xao_validate_btbl(Bin, P2, N, Clen); false -> nil end
                    end
            end
        end
    end.

%% Check that a CAP_CHECKED capability bitmask uses only defined capability bits.
% local
% -spec xao_cchk_mask_ok(integer()) -> boolean().
xao_cchk_mask_ok(V) ->
    ((V >= 0) andalso
        (V =< 131071) andalso
        ((V band 66559) =:= V) andalso
        (((V band 65536) =:= 0) orelse ((V band 1023) > 0))).

%% Walk a packed XAO7 CAP_CHECKED section and reject malformed framing or forged masks.
% local
% -spec xao_validate_cchk(string(), integer(), integer()) -> boolean().
xao_validate_cchk(Bin, Pos, End) ->
    case (Pos >= End) of
        true -> (Pos =:= End);
        false -> case (al_wrap((Pos + 4)) > End) of
            true -> nil;
            false -> Slen = bytes_u32_at(Bin, Pos),
            case ((Slen > 268435456) orelse (Slen > al_wrap((End - al_wrap((Pos + 4)))))) of
                true -> nil;
                false ->
                    Vpos = al_wrap((al_wrap((Pos + 4)) + Slen)),
                    Npos = al_wrap((Vpos + 8)),
                    case (Npos > End) of
                        true -> nil;
                        false ->
                            case (bytes_u32_at(Bin, al_wrap((Vpos + 4))) =:= 0) of
                                true ->
                                    case al_truthy(xao_cchk_mask_ok(bytes_u32_at(Bin, Vpos))) of
                                        true ->
                                            xao_validate_cchk(Bin, Npos, End);
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end
            end
        end
    end.

%% Sum the 20 XAO7 u32 section lengths at offsets [8..88), returning -1 if any exceeds cap.
% local
% -spec xao7_sum_sections(string(), integer(), integer()) -> integer().
xao7_sum_sections(Raw, Idx, Acc) ->
    case (Idx >= 20) of
        true -> Acc;
        false ->
            V = bytes_u32_at(Raw, al_wrap((8 + al_wrap((Idx * 4))))),
            case (not al_truthy(xao_sec_len_ok(V))) of
                true -> -1;
                false -> xao7_sum_sections(Raw, al_wrap((Idx + 1)), al_wrap((Acc + V)))
            end
    end.

%% Walk packed [u32 off, u32 len, name] definitions exactly to end. Every offset must lie in
%% [0, sec-len] below the linker's 29-bit local-reloc limit, and a data section must be non-empty.
% local
% -spec xao7_defs_ok(string(), integer(), integer(), integer(), boolean()) -> boolean().
xao7_defs_ok(Bin, Pos, End, SecLen, Data) ->
    case (Pos =:= End) of
        true -> true;
        false -> case (al_wrap((Pos + 8)) > End) of
            true -> nil;
            false -> Off = bytes_u32_at(Bin, Pos),
            Slen = bytes_u32_at(Bin, al_wrap((Pos + 4))),
            case (Off =< SecLen) of
                true ->
                    case (Off < 536870912) of
                        true ->
                            case (not (al_truthy(Data) andalso (SecLen =:= 0))) of
                                true ->
                                    case (Slen =< al_wrap((End - al_wrap((Pos + 8))))) of
                                        true ->
                                            xao7_defs_ok(Bin, al_wrap((al_wrap((Pos + 8)) + Slen)), End, SecLen, Data);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Count the packed [u32 len, bytes] relocation symbol names that exactly fill [pos, end), or -1.
% local
% -spec xao7_syms_count(string(), integer(), integer(), integer()) -> integer().
xao7_syms_count(Bin, Pos, End, N) ->
    case (Pos =:= End) of
        true -> N;
        false -> case (al_wrap((Pos + 4)) > End) of
            true -> -1;
            false -> Slen = bytes_u32_at(Bin, Pos),
            case (Slen > al_wrap((End - al_wrap((Pos + 4))))) of
                true -> -1;
                false -> xao7_syms_count(Bin, al_wrap((al_wrap((Pos + 4)) + Slen)), End, al_wrap((N + 1)))
            end
        end
    end.

%% A relocation target is a symbol-table index or a local code 0x80000000 | sec << 29 | off whose
%% offset stays inside that section (lens holds the text, gdata, mdata and cdata lengths).
% local
% -spec xao7_target_ok(integer(), integer(), list(integer())) -> boolean().
xao7_target_ok(Target, Nsyms, Lens) ->
    case ((Target band 2147483648) =:= 0) of
        true -> (Target < Nsyms);
        false -> ((Target band 536870911) =< al_at(Lens, ((Target bsr 29) band 3)))
    end.

%% Walk 8-byte [u32 site, u32 target] records. The patched field must fit its section: cdata (mode 0)
%% 8 bytes, x86-64 text (mode 1) 4, AArch64 text (mode 2) a word-aligned 4 except kind-3 ABS64 (8).
% local
% -spec xao7_rels_ok(string(), integer(), integer(), integer(), integer(), integer(), list(integer())) -> boolean().
xao7_rels_ok(Bin, Pos, End, SecLen, Mode, Nsyms, Lens) ->
    case (Pos >= End) of
        true -> (Pos =:= End);
        false ->
            Site = bytes_u32_at(Bin, Pos),
            A64 = (Mode =:= 2),
            Kind = case al_truthy(A64) of
                true -> (Site bsr 29);
                false -> 0
            end,
            Off = case al_truthy(A64) of
                true -> (Site band 536870911);
                false -> Site
            end,
            Need = case ((Mode =:= 0) orelse (Kind =:= 3)) of
                true -> 8;
                false -> 4
            end,
            case (Kind =< 3) of
                true ->
                    case ((not al_truthy(A64)) orelse (Kind =:= 3) orelse ((Off band 3) =:= 0)) of
                        true ->
                            case (al_wrap((Off + Need)) =< SecLen) of
                                true ->
                                    case al_truthy(xao7_target_ok(bytes_u32_at(Bin, al_wrap((Pos + 4))), Nsyms, Lens)) of
                                        true ->
                                            xao7_rels_ok(Bin, al_wrap((Pos + 8)), End, SecLen, Mode, Nsyms, Lens);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Walk packed exports: a [u32 len, name] function, a 16-byte closure and an 8-byte cstring field
%% (local .cdata offset or external name, as in BTBL), then a u32 arity, exactly filling [pos, end).
% local
% -spec xao7_exports_ok(string(), integer(), integer(), integer()) -> boolean().
xao7_exports_ok(Bin, Pos, End, Clen) ->
    case (Pos =:= End) of
        true -> true;
        false -> case (al_wrap((Pos + 4)) > End) of
            true -> nil;
            false -> Slen = bytes_u32_at(Bin, Pos),
            case (Slen > al_wrap((End - al_wrap((Pos + 4))))) of
                true -> nil;
                false ->
                    P1 = xao_btbl_field_end(Bin, al_wrap((al_wrap((Pos + 4)) + Slen)), End, Clen, 16),
                    P2 = case (P1 < 0) of
                        true -> -1;
                        false -> xao_btbl_field_end(Bin, P1, End, Clen, 8)
                    end,
                    case (P2 >= 0) of
                        true ->
                            case (al_wrap((P2 + 4)) =< End) of
                                true ->
                                    xao7_exports_ok(Bin, al_wrap((P2 + 4)), End, Clen);
                                false -> nil
                            end;
                        false -> nil
                    end
            end
        end
    end.

%% Walk packed [u32 len, name, u64 value] uniqueness or capability entries exactly filling [pos, end).
% local
% -spec xao7_u64map_ok(string(), integer(), integer()) -> boolean().
xao7_u64map_ok(Bin, Pos, End) ->
    case (Pos =:= End) of
        true -> true;
        false -> case (al_wrap((Pos + 12)) > End) of
            true -> nil;
            false -> Slen = bytes_u32_at(Bin, Pos),
            case (Slen =< al_wrap((End - al_wrap((Pos + 12))))) of
                true ->
                    xao7_u64map_ok(Bin, al_wrap((al_wrap((Pos + 12)) + Slen)), End);
                false -> nil
            end
        end
    end.

%% Validate the internal framing the linker parses after decoding: definition tables, relocation
%% tables (sites and targets), relocation symbols, exports, and the uniqueness/capability tables.
% local
% -spec xao7_tables_ok(string(), list(integer()), list(integer()), boolean()) -> boolean().
xao7_tables_ok(Raw, Pos, Lens, IsA64) ->
    Nsyms = xao7_syms_count(Raw, al_at(Pos, 12), al_at(Pos, 13), 0),
    case al_truthy(xao7_defs_ok(Raw, al_at(Pos, 6), al_at(Pos, 7), al_at(Lens, 0), nil)) of
        true ->
            case al_truthy(xao7_defs_ok(Raw, al_at(Pos, 7), al_at(Pos, 8), al_at(Lens, 1), true)) of
                true ->
                    case al_truthy(xao7_defs_ok(Raw, al_at(Pos, 8), al_at(Pos, 9), al_at(Lens, 2), true)) of
                        true ->
                            case al_truthy(xao7_defs_ok(Raw, al_at(Pos, 9), al_at(Pos, 10), al_at(Lens, 3), true)) of
                                true ->
                                    case al_truthy(xao7_defs_ok(Raw, al_at(Pos, 14), al_at(Pos, 15), al_at(Lens, 3), true)) of
                                        true ->
                                            case (Nsyms >= 0) of
                                                true ->
                                                    case al_truthy(xao7_rels_ok(
                                                        Raw,
                                                        al_at(Pos, 10),
                                                        al_at(Pos, 11),
                                                        al_at(Lens, 0),
                                                        case al_truthy(IsA64) of
                                                            true -> 2;
                                                            false -> 1
                                                        end,
                                                        Nsyms,
                                                        Lens
                                                    )) of
                                                        true ->
                                                            case al_truthy(xao7_rels_ok(Raw, al_at(Pos, 11), al_at(Pos, 12), al_at(Lens, 3), 0, Nsyms, Lens)) of
                                                                true ->
                                                                    case al_truthy(xao7_exports_ok(Raw, al_at(Pos, 13), al_at(Pos, 14), al_at(Lens, 3))) of
                                                                        true ->
                                                                            case al_truthy(xao7_u64map_ok(Raw, al_at(Pos, 15), al_at(Pos, 16))) of
                                                                                true ->
                                                                                    case al_truthy(xao7_u64map_ok(Raw, al_at(Pos, 16), al_at(Pos, 17))) of
                                                                                        true ->
                                                                                            xao7_u64map_ok(Raw, al_at(Pos, 17), al_at(Pos, 18));
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Start offsets of the 20 XAO7 sections (plus the payload end), accumulated from the header lengths.
% local
% -spec xao7_positions(string(), integer(), integer(), list(integer())) -> list(integer()).
xao7_positions(Raw, Idx, P, Acc) ->
    case (Idx > 20) of
        true -> al_vec(lists:reverse(Acc));
        false ->
            xao7_positions(
                Raw,
                al_wrap((Idx + 1)),
                case (Idx < 20) of
                    true -> al_wrap((P + bytes_u32_at(Raw, al_wrap((8 + al_wrap((Idx * 4)))))));
                    false -> P
                end,
                al_cons(P, Acc)
            )
    end.

%% Validate a binary XAO7 (.xao2) payload against header, alignment, framing, and arch rules.
% local
% -spec validate_xao7_bytes(string(), string(), atom() | nil) -> result:result(xaoinfo(), string()).
validate_xao7_bytes(Raw, ActualSha, ExpectedArch) ->
    N = al_len(Raw),
    case (N < 92) of
        true -> result:err("xao7: truncated header (< 92 bytes)");
        false ->
            Flags = bytes_u32_at(Raw, 4),
            IsA64 = (not ((Flags band 16) =:= 0)),
            Arch = case al_truthy(IsA64) of
                true -> aarch64;
                false -> 'x86-64'
            end,
            SecSum = xao7_sum_sections(Raw, 0, 0),
            case (not ((Flags band -32) =:= 0)) of
                true -> result:err("xao7: reserved header flag bits set");
                false -> case (SecSum < 0) of
                    true -> result:err("xao7: section length exceeds 256 MiB cap");
                    false -> case (not (al_wrap((92 + SecSum)) =:= N)) of
                        true -> result:err("xao7: payload length mismatch or truncated");
                        false -> LId = bytes_u32_at(Raw, 8),
                        LIn = bytes_u32_at(Raw, 12),
                        LTb = bytes_u32_at(Raw, 16),
                        LGb = bytes_u32_at(Raw, 20),
                        LMb = bytes_u32_at(Raw, 24),
                        LCb = bytes_u32_at(Raw, 28),
                        LTr = bytes_u32_at(Raw, 48),
                        LCr = bytes_u32_at(Raw, 52),
                        UteRaw = bytes_u32_at(Raw, 88),
                        HasUte = (not (UteRaw =:= 4294967295)),
                        Pos = xao7_positions(Raw, 0, 92, nil),
                        PCc = al_at(Pos, 18),
                        PBt = al_at(Pos, 19),
                        case (LId =:= 0) of
                            true -> result:err("xao7: empty obj_id");
                            false -> case (not (((Flags band 2) =:= 0) =:= (LIn =:= 0))) of
                                true -> result:err("xao7: init flag does not match init_sym length");
                                false -> case (al_truthy(IsA64) andalso (not ((LTb band 3) =:= 0))) of
                                    true -> result:err("xao7: AArch64 .text length is not 4-byte aligned");
                                    false -> case ((not ((LTr band 7) =:= 0)) orelse (not ((LCr band 7) =:= 0))) of
                                        true -> result:err("xao7: relocation table length not a multiple of 8");
                                        false -> case (al_truthy(HasUte) andalso
                                            ((UteRaw < 0) orelse
                                                (UteRaw > LTb) orelse
                                                (al_truthy(IsA64) andalso (not ((UteRaw band 3) =:= 0))))) of
                                            true -> result:err("xao7: invalid user_text_end");
                                            false -> case (not al_truthy(xao_validate_cchk(Raw, PCc, PBt))) of
                                                true -> result:err("xao7: malformed cchk capability section");
                                                false -> case (not al_truthy(xao_validate_btbl(Raw, PBt, N, LCb))) of
                                                    true -> result:err("xao7: malformed btbl section");
                                                    false -> case (not al_truthy(xao7_tables_ok(Raw, Pos, al_vec([LTb, LGb, LMb, LCb]), IsA64))) of
                                                        true -> result:err("xao7: malformed definition, relocation, symbol, export or table section");
                                                        false -> case ((not (ExpectedArch =:= nil orelse ExpectedArch =:= [])) andalso (not (Arch =:= ExpectedArch))) of
                                                            true -> result:err(("xao7: arch mismatch (got " ++ al_str(Arch) ++ ", expected " ++ al_str(ExpectedArch) ++ ")"));
                                                            false -> result:ok(make_xaoinfo(xao7, al_sub(Raw, 92, al_wrap((92 + LId))), Arch, Flags, LTb, LGb, LCb, ActualSha, N))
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

%% Return true when every character in s[pos..end) is an ASCII hexadecimal digit.
% local
% -spec hex_chars_ok(string(), integer(), integer()) -> boolean().
hex_chars_ok(S, Pos, End) ->
    case (Pos >= End) of
        true -> true;
        false ->
            C = al_at(S, Pos),
            case (((C >= 48) andalso (C =< 57)) orelse
                ((C >= 97) andalso (C =< 102)) orelse
                ((C >= 65) andalso (C =< 70))) of
                true -> hex_chars_ok(S, al_wrap((Pos + 1)), End);
                false -> nil
            end
    end.

%% Parse a decimal bounded by cap, checking each digit before multiplying.
% local
% -spec parse_nonneg_dec(string(), integer(), integer(), integer()) -> integer().
parse_nonneg_dec(S, Pos, Acc, Cap) ->
    case (Pos =:= al_len(S)) of
        true -> Acc;
        false ->
            D = al_wrap((al_at(S, Pos) - 48)),
            case ((D < 0) orelse (D > 9) orelse (D > Cap) orelse (Acc > al_div(al_wrap((Cap - D)), 10))) of
                true -> -1;
                false -> parse_nonneg_dec(S, al_wrap((Pos + 1)), al_wrap((al_wrap((Acc * 10)) + D)), Cap)
            end
    end.

%% Match the linker's horizontal whitespace when tokenizing directives.
% local
% -spec xao_space(integer()) -> boolean().
xao_space(C) ->
    ((C =:= 32) orelse (C =:= 9) orelse (C =:= 13)).

%% Walk to the next whitespace/non-whitespace transition within a line.
% local
% -spec xao_token_end(string(), integer(), integer(), boolean()) -> integer().
xao_token_end(S, I, End, Space) ->
    case ((I >= End) orelse (not (xao_space(al_at(S, I)) =:= Space))) of
        true -> I;
        false -> xao_token_end(S, al_wrap((I + 1)), End, Space)
    end.

%% Read up to the largest legal directive arity, using an extra token to detect overflow.
% local
% -spec xao_tokens(string(), integer(), integer(), integer(), list(string())) -> list(string()).
xao_tokens(S, I, End, Left, Rev) ->
    Start = xao_token_end(S, I, End, true),
    case ((Start =:= End) orelse (Left =:= 0)) of
        true -> lists:reverse(Rev);
        false ->
            Stop = xao_token_end(S, Start, End, nil),
            xao_tokens(S, Stop, End, al_wrap((Left - 1)), al_cons(al_sub(S, Start, Stop), Rev))
    end.

make_xao1bound(Section, Offset, Width, Arch, Reference) -> #xao1bound{section = Section, offset = Offset, width = Width, arch = Arch, reference = Reference}.
xao1bound_p(X) -> is_record(X, xao1bound).
xao1bound_section(#xao1bound{section = Val}) -> Val.
xao1bound_with_section(Rec, Val) -> Rec#xao1bound{section = Val}.
xao1bound_offset(#xao1bound{offset = Val}) -> Val.
xao1bound_with_offset(Rec, Val) -> Rec#xao1bound{offset = Val}.
xao1bound_width(#xao1bound{width = Val}) -> Val.
xao1bound_with_width(Rec, Val) -> Rec#xao1bound{width = Val}.
xao1bound_arch(#xao1bound{arch = Val}) -> Val.
xao1bound_with_arch(Rec, Val) -> Rec#xao1bound{arch = Val}.
xao1bound_reference(#xao1bound{reference = Val}) -> Val.
xao1bound_with_reference(Rec, Val) -> Rec#xao1bound{reference = Val}.

%% Accept the same name escapes as the linker without allocating a decoded name.
% local
% -spec xao1_name_ok(string(), integer()) -> boolean().
xao1_name_ok(S, Pos) ->
    case (Pos =:= al_len(S)) of
        true -> true;
        false -> case (not (al_at(S, Pos) =:= 92)) of
            true -> xao1_name_ok(S, al_wrap((Pos + 1)));
            false -> case (S =:= "\\e") of
                true -> true;
                false -> case (al_wrap((Pos + 1)) >= al_len(S)) of
                    true -> nil;
                    false -> C = al_at(S, al_wrap((Pos + 1))),
                    case ((C =:= 92) orelse (C =:= 115) orelse (C =:= 116) orelse (C =:= 110) orelse (C =:= 114)) of
                        true ->
                            xao1_name_ok(S, al_wrap((Pos + 2)));
                        false -> nil
                    end
                end
            end
        end
    end.

%% Classify section offsets so definitions and relocations are checked after scanning.
% local
% -spec xao1_bound(string(), string(), string()) -> xao1bound() | nil.
xao1_bound(Tag, A, B) ->
    case ((Tag =:= "TEXT_DEF") orelse
        (Tag =:= "GDATA_DEF") orelse
        (Tag =:= "CDATA_DEF") orelse
        (Tag =:= "MDATA_DEF")) of
        true -> case al_truthy(xao1_name_ok(A, 0)) of
            true ->
                make_xao1bound(
                    (al_sub(Tag, 0, al_wrap((al_len(Tag) - 3))) ++ "HEX"),
                    parse_nonneg_dec(B, 0, 0, 268435456),
                    0,
                    nil,
                    nil
                );
            false -> nil
        end;
        false -> case (Tag =:= "CDATA_REL64") of
            true -> case al_truthy(xao1_name_ok(B, 0)) of
                true -> make_xao1bound("CDATA_HEX", parse_nonneg_dec(A, 0, 0, 268435456), 8, nil, nil);
                false -> nil
            end;
            false -> case (Tag =:= "TEXT_REL32") of
                true -> case al_truthy(xao1_name_ok(B, 0)) of
                    true -> make_xao1bound("TEXT_HEX", parse_nonneg_dec(A, 0, 0, 268435456), 4, 'x86-64', nil);
                    false -> nil
                end;
                false -> case ((Tag =:= "TEXT_REL_A64_CALL26") orelse
                    (Tag =:= "TEXT_REL_A64_JUMP26") orelse
                    (Tag =:= "TEXT_REL_A64_ADR21") orelse
                    (Tag =:= "TEXT_REL_A64_ABS64")) of
                    true -> Off = parse_nonneg_dec(A, 0, 0, 268435456),
                    Abs64 = (Tag =:= "TEXT_REL_A64_ABS64"),
                    case (al_truthy(xao1_name_ok(B, 0)) andalso (al_truthy(Abs64) orelse ((Off band 3) =:= 0))) of
                        true ->
                            make_xao1bound(
                                "TEXT_HEX",
                                Off,
                                case al_truthy(Abs64) of
                                    true -> 8;
                                    false -> 4
                                end,
                                aarch64,
                                nil
                            );
                        false -> nil
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Reject unknown directives, bad arities, and invalid numeric metadata arguments.
% local
% -spec xao1_metadata_ok(string(), integer(), string(), string(), list(string())) -> boolean().
xao1_metadata_ok(Tag, N, A, B, Args) ->
    case (Tag =:= "INIT") of
        true -> (N =< 1);
        false -> case (Tag =:= "BTBL") of
            true -> case (N =:= 2) of
                true ->
                    case al_truthy(xao1_name_ok(A, 0)) of true -> xao1_name_ok(B, 0); false -> nil end;
                false -> nil
            end;
            false -> case (Tag =:= "EXPORT") of
                true -> case (N =:= 4) of
                    true ->
                        case al_truthy(xao1_name_ok(A, 0)) of
                            true ->
                                case al_truthy(xao1_name_ok(B, 0)) of
                                    true ->
                                        case al_truthy(xao1_name_ok(al_nth(2, Args), 0)) of
                                            true ->
                                                (parse_nonneg_dec(al_nth(3, Args), 0, 0, 1000000000000000) >= 0);
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> case ((Tag =:= "EFF_ESCAPE") orelse (Tag =:= "PURE_IND_CALL")) of
                    true -> ((N =:= 1) andalso ((A =:= "0") orelse (A =:= "1")));
                    false -> case ((Tag =:= "UNIQ_EXPORT") orelse
                        (Tag =:= "UNIQ_CHECKED") orelse
                        (Tag =:= "CAP_EXPORT") orelse
                        (Tag =:= "CAP_CHECKED")) of
                        true -> case (N =:= 2) of
                            true ->
                                case al_truthy(xao1_name_ok(A, 0)) of
                                    true ->
                                        begin
                                            V = parse_nonneg_dec(B, 0, 0, 1152921504606846975),
                                            case (V >= 0) of
                                                true ->
                                                    case (not (Tag =:= "CAP_CHECKED")) of
                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                        _ ->
                                                            xao_cchk_mask_ok(V)
                                                    end;
                                                false -> nil
                                            end
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Resolve BTBL/EXPORT cdata fields, using -2 for symbols that will be linked externally.
% local
% -spec xao1_ref_offset(string(), #{string() => integer()}) -> integer().
xao1_ref_offset(Name, Sizes) ->
    case al_truthy(string_eq_at(Name, 0, "@cdata+")) of
        true ->
            case (al_len(Name) =:= 7) of
                true -> -1;
                false -> parse_nonneg_dec(Name, 7, 0, 268435456)
            end;
        false -> al_map_get_or(Sizes, ("CDATA_DEF:" ++ Name), -2)
    end.

%% Key of a directive or definition name that may appear only once, since the linker silently keeps
%% the last copy (INIT, flags, any *_DEF symbol, case-folded UNIQ/CAP names); nil when it may repeat.
% local
% -spec xao1_once_key(string(), string()) -> string() | nil.
xao1_once_key(Tag, A) ->
    case ((Tag =:= "INIT") orelse (Tag =:= "EFF_ESCAPE") orelse (Tag =:= "PURE_IND_CALL")) of
        true -> Tag;
        false -> case ((Tag =:= "TEXT_DEF") orelse
            (Tag =:= "GDATA_DEF") orelse
            (Tag =:= "CDATA_DEF") orelse
            (Tag =:= "MDATA_DEF")) of
            true -> ("DEF:" ++ A);
            false -> case ((Tag =:= "UNIQ_EXPORT") orelse
                (Tag =:= "UNIQ_CHECKED") orelse
                (Tag =:= "CAP_EXPORT") orelse
                (Tag =:= "CAP_CHECKED")) of
                true -> (Tag ++ ":" ++ string:lowercase(A));
                false -> nil
            end
        end
    end.

%% Record a once-only key in the scan table.
% local
% -spec xao1_mark(#{string() => integer()}, string() | nil) -> #{string() => integer()}.
xao1_mark(Sizes, Key) ->
    case (Key =:= nil orelse Key =:= []) of
        true -> Sizes;
        false -> al_put(Sizes, Key, 1)
    end.

%% Check deferred section offset bounds and relocation/architecture consistency.
% local
% -spec xao1_bounds_ok(list(xao1bound()), #{string() => integer()}, atom()) -> boolean().
xao1_bounds_ok(Bounds, Sizes, Arch) ->
    case (Bounds =:= nil orelse Bounds =:= []) of
        true -> true;
        false ->
            B = al_car(Bounds),
            Sec = xao1bound_section(B),
            Size = al_map_get_or(Sizes, Sec, 0),
            Ref = xao1bound_reference(B),
            Off = case (Ref =:= nil orelse Ref =:= []) of
                true -> xao1bound_offset(B);
                false -> xao1_ref_offset(Ref, Sizes)
            end,
            Kind = xao1bound_arch(B),
            case ((Off =:= -2) orelse
                ((Off >= 0) andalso
                    (al_wrap((Off + xao1bound_width(B))) =< Size) andalso
                    ((Size > 0) orelse (Sec =:= "TEXT_HEX")))) of
                true ->
                    case ((Kind =:= nil orelse Kind =:= []) orelse (Kind =:= Arch)) of
                        true ->
                            xao1_bounds_ok(al_cdr(Bounds), Sizes, Arch);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Compare decoded byte counts to declarations, allowing omitted empty data sections.
% local
% -spec xao1_section_ok(#{string() => integer()}, string(), string()) -> boolean().
xao1_section_ok(Sizes, Decl, Hex) ->
    (al_map_get_or(Sizes, Decl, al_map_get_or(Sizes, Hex, 0)) =:= al_map_get_or(Sizes, Hex, 0)).

%% Scan XAO1 directives through EOF, rejecting any non-whitespace after END.
% local
% -spec scan_xao1_lines(string(), integer(), string(), atom() | nil, #{string() => integer()}, list(xao1bound()), boolean(), string(), atom() | nil) -> result:result(xaoinfo(), string()).
scan_xao1_lines(Raw, Pos, Id, Arch, Sizes, Bounds, Done, Sha, Expected) ->
    N = al_len(Raw),
    case (Pos >= N) of
        true ->
            Target = case (Arch =:= nil orelse Arch =:= []) of
                true -> 'x86-64';
                false -> Arch
            end,
            Text = al_map_get_or(Sizes, "TEXT_HEX", -1),
            Ute = al_map_get_or(Sizes, "USER_TEXT_END", 0),
            case (not al_truthy(Done)) of
                true -> result:err("xao1: missing END terminator");
                false -> case ((Text < 0) orelse
                    (not maps:is_key("TEXT_LEN", Sizes)) orelse
                    (not al_truthy(xao1_section_ok(Sizes, "TEXT_LEN", "TEXT_HEX"))) orelse
                    (not al_truthy(xao1_section_ok(Sizes, "GDATA_LEN", "GDATA_HEX"))) orelse
                    (not al_truthy(xao1_section_ok(Sizes, "MDATA_LEN", "MDATA_HEX"))) orelse
                    (not al_truthy(xao1_section_ok(Sizes, "CDATA_LEN", "CDATA_HEX")))) of
                    true -> result:err("xao1: section length mismatch");
                    false -> case ((Ute > Text) orelse
                        ((Target =:= aarch64) andalso ((not ((Text band 3) =:= 0)) orelse (not ((Ute band 3) =:= 0))))) of
                        true -> result:err("xao1: invalid text alignment or USER_TEXT_END");
                        false -> case (not al_truthy(xao1_bounds_ok(Bounds, Sizes, Target))) of
                            true -> result:err("xao1: invalid section offset");
                            false -> case ((not (Expected =:= nil orelse Expected =:= [])) andalso (not (Target =:= Expected))) of
                                true -> result:err("xao1: arch mismatch");
                                false -> result:ok(
                                    make_xaoinfo(
                                        xao1,
                                        Id,
                                        Target,
                                        0,
                                        Text,
                                        al_map_get_or(Sizes, "GDATA_HEX", 0),
                                        al_map_get_or(Sizes, "CDATA_HEX", 0),
                                        Sha,
                                        N
                                    )
                                )
                            end
                        end
                    end
                end
            end;
        false ->
            Nl = string_find(Raw, "\n", Pos),
            End = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Next = case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end,
            Tokens = xao_tokens(Raw, Pos, End, 6, nil),
            case (Tokens =:= nil orelse Tokens =:= []) of
                true -> scan_xao1_lines(Raw, Next, Id, Arch, Sizes, Bounds, Done, Sha, Expected);
                false ->
                    Tag = al_car(Tokens),
                    Args = al_cdr(Tokens),
                    Argc = al_len(Args),
                    A = case (Args =:= nil orelse Args =:= []) of
                        true -> "";
                        false -> al_car(Args)
                    end,
                    B = case (Argc < 2) of
                        true -> "";
                        false -> al_nth(1, Args)
                    end,
                    case al_truthy(Done) of
                        true -> result:err("xao1: trailing tokens after END");
                        false -> case ((Tag =:= "END") andalso (Argc =:= 0)) of
                            true -> scan_xao1_lines(Raw, Next, Id, Arch, Sizes, Bounds, true, Sha, Expected);
                            false -> case (Tag =:= "ARCH") of
                                true -> case (al_truthy(Arch) orelse (not (Argc =:= 1))) of
                                    true -> result:err("xao1: duplicate or malformed ARCH");
                                    false -> case (A =:= "aarch64") of
                                        true -> scan_xao1_lines(Raw, Next, Id, aarch64, Sizes, Bounds, nil, Sha, Expected);
                                        false -> case (A =:= "x86_64") of
                                            true -> scan_xao1_lines(Raw, Next, Id, 'x86-64', Sizes, Bounds, nil, Sha, Expected);
                                            false -> result:err("xao1: unknown ARCH (the linker accepts aarch64 or x86_64)")
                                        end
                                    end
                                end;
                                false -> case ((Tag =:= "TEXT_LEN") orelse
                                    (Tag =:= "GDATA_LEN") orelse
                                    (Tag =:= "CDATA_LEN") orelse
                                    (Tag =:= "MDATA_LEN") orelse
                                    (Tag =:= "USER_TEXT_END")) of
                                    true -> V = parse_nonneg_dec(A, 0, 0, 268435456),
                                    case (maps:is_key(Tag, Sizes) orelse (not (Argc =:= 1)) orelse (V < 0)) of
                                        true -> result:err(("xao1: duplicate or invalid " ++ Tag));
                                        false -> scan_xao1_lines(Raw, Next, Id, Arch, al_put(Sizes, Tag, V), Bounds, nil, Sha, Expected)
                                    end;
                                    false -> case ((Tag =:= "TEXT_HEX") orelse
                                        (Tag =:= "GDATA_HEX") orelse
                                        (Tag =:= "CDATA_HEX") orelse
                                        (Tag =:= "MDATA_HEX")) of
                                        true -> H = al_len(A),
                                        case (maps:is_key(Tag, Sizes) orelse
                                            (Argc > 1) orelse
                                            (H > 536870912) orelse
                                            (not ((H band 1) =:= 0)) orelse
                                            (not al_truthy(hex_chars_ok(A, 0, H)))) of
                                            true -> result:err(("xao1: duplicate or invalid " ++ Tag));
                                            false -> scan_xao1_lines(Raw, Next, Id, Arch, al_put(Sizes, Tag, (H bsr 1)), Bounds, nil, Sha, Expected)
                                        end;
                                        false -> Bound = case (Argc =:= 2) of
                                            true -> xao1_bound(Tag, A, B);
                                            false -> nil
                                        end,
                                        Once = xao1_once_key(Tag, A),
                                        case ((not (Once =:= nil orelse Once =:= [])) andalso maps:is_key(Once, Sizes)) of
                                            true -> result:err(("xao1: duplicate " ++ Tag ++ " " ++ A));
                                            false -> case al_truthy(Bound) of
                                                true -> Table = case (Tag =:= "CDATA_DEF") of
                                                    true -> al_put(Sizes, ("CDATA_DEF:" ++ A), xao1bound_offset(Bound));
                                                    false -> Sizes
                                                end,
                                                scan_xao1_lines(
                                                    Raw,
                                                    Next,
                                                    Id,
                                                    Arch,
                                                    xao1_mark(Table, Once),
                                                    al_cons(Bound, Bounds),
                                                    nil,
                                                    Sha,
                                                    Expected
                                                );
                                                false -> case al_truthy(xao1_metadata_ok(Tag, Argc, A, B, Args)) of
                                                    true -> Export = (Tag =:= "EXPORT"),
                                                    Checked = case (al_truthy(Export) orelse (Tag =:= "BTBL")) of
                                                        true ->
                                                            [make_xao1bound(
    "CDATA_HEX",
    0,
    16,
    nil,
    case al_truthy(Export) of
        true -> B;
        false -> A
    end
) | al_cons(make_xao1bound(
    "CDATA_HEX",
    0,
    case al_truthy(Export) of
        true -> 8;
        false -> 1
    end,
    nil,
    case al_truthy(Export) of
        true -> al_nth(2, Args);
        false -> B
    end
), Bounds)];
                                                        false -> Bounds
                                                    end,
                                                    scan_xao1_lines(Raw, Next, Id, Arch, xao1_mark(Sizes, Once), Checked, nil, Sha, Expected);
                                                    false -> result:err(("xao1: unknown or malformed directive " ++ Tag))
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

%% Validate an XAO1 manifest without decoding or loading executable sections.
% local
% -spec validate_xao1_bytes(string(), string(), atom() | nil) -> result:result(xaoinfo(), string()).
validate_xao1_bytes(Raw, Sha, ExpectedArch) ->
    Nl = string_find(Raw, "\n", 0),
    Header = case (Nl < 0) of
        true -> nil;
        false -> xao_tokens(Raw, 0, Nl, 3, nil)
    end,
    Sizes = #{},
    case ((al_len(Header) =:= 2) andalso (al_car(Header) =:= "XAO1")) of
        true -> scan_xao1_lines(Raw, al_wrap((Nl + 1)), al_nth(1, Header), nil, Sizes, nil, nil, Sha, ExpectedArch);
        false -> result:err("xao1: malformed header")
    end.

%% Verify an XAO manifest against a required SHA-256 digest and optional target architecture.
% -spec reload_validate_xao_bytes(string(), string() | nil, atom() | nil) -> result:result(xaoinfo(), string()).
reload_validate_xao_bytes(Raw, ExpectedSha256, ExpectedArch) ->
    case ((ExpectedSha256 =:= nil orelse ExpectedSha256 =:= []) orelse (al_len(ExpectedSha256) =:= 0)) of
        true -> result:err("xao: expected sha256 is required");
        false ->
            ActualSha = reload_sha256_hex(Raw),
            case (not (ActualSha =:= ExpectedSha256)) of
                true -> result:err("xao: sha256 mismatch");
                false -> case al_truthy(string_eq_at(Raw, 0, "XAO7")) of
                    true -> validate_xao7_bytes(Raw, ActualSha, ExpectedArch);
                    false -> case al_truthy(string_eq_at(Raw, 0, "XAO1")) of
                        true -> validate_xao1_bytes(Raw, ActualSha, ExpectedArch);
                        false -> result:err("xao: unrecognized magic (expected XAO7 or XAO1)")
                    end
                end
            end
    end.

%% Verify a regular file below the 64 MiB cap. Use a stable path in a trusted directory:
%% the ACR filesystem API cannot atomically open, stat and bound a read on one descriptor.
% !caps: (!fs-ro !try)
% -spec reload_validate_xao_file(string(), string() | nil, atom() | nil) -> result:result(xaoinfo(), string()).
reload_validate_xao_file(Path, ExpectedSha256, ExpectedArch) ->
    case ((ExpectedSha256 =:= nil orelse ExpectedSha256 =:= []) orelse (al_len(ExpectedSha256) =:= 0)) of
        true -> result:err("xao: expected sha256 is required");
        false ->
            R = al_try(fun() -> St = sys_stat(Path),
    case ((not (St =:= nil orelse St =:= [])) andalso
        ((al_nth(2, St) band 61440) =:= 32768) andalso
        (al_car(St) > 0) andalso
        (al_car(St) =< 67108864)) of
        true -> read_file(Path);
        false -> nil
    end end),
            case ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso
                (al_at(R, 0) =:= ok) andalso
                is_list(al_at(R, 1)) andalso
                (al_len(al_at(R, 1)) =< 67108864)) of
                true -> reload_validate_xao_bytes(al_at(R, 1), ExpectedSha256, ExpectedArch);
                false -> result:err(("xao: expected a readable regular file of 1 to 67108864 bytes: " ++ Path))
            end
    end.

%% Build a minimal valid XAO7 binary object with the given obj-id, arch, and section bytes.
% -spec reload_build_xao7_bytes(string(), atom(), string(), string(), string()) -> string().
reload_build_xao7_bytes(ObjId, Arch, TextBytes, GdataBytes, CdataBytes) ->
    Flags = case (Arch =:= aarch64) of
        true -> 16;
        false -> 0
    end,
    bytes_concat(
        [
            "XAO7",
            bytes_u32(Flags),
            bytes_u32(al_len(ObjId)),
            bytes_u32(0),
            bytes_u32(al_len(TextBytes)),
            bytes_u32(al_len(GdataBytes)),
            bytes_u32(0),
            bytes_u32(al_len(CdataBytes)),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(4294967295),
            ObjId,
            TextBytes,
            GdataBytes,
            CdataBytes
        ]
    ).

make_versionspece(Version, HandleCall, HandleCast, CodeChange, RollbackFn, HealthCheck, Metadata, XaoInfo) -> #versionspece{version = Version, handle_call = HandleCall, handle_cast = HandleCast, code_change = CodeChange, rollback_fn = RollbackFn, health_check = HealthCheck, metadata = Metadata, xao_info = XaoInfo}.
versionspece_p(X) -> is_record(X, versionspece).
versionspece_version(#versionspece{version = Val}) -> Val.
versionspece_with_version(Rec, Val) -> Rec#versionspece{version = Val}.
versionspece_handle_call(#versionspece{handle_call = Val}) -> Val.
versionspece_with_handle_call(Rec, Val) -> Rec#versionspece{handle_call = Val}.
versionspece_handle_cast(#versionspece{handle_cast = Val}) -> Val.
versionspece_with_handle_cast(Rec, Val) -> Rec#versionspece{handle_cast = Val}.
versionspece_code_change(#versionspece{code_change = Val}) -> Val.
versionspece_with_code_change(Rec, Val) -> Rec#versionspece{code_change = Val}.
versionspece_rollback_fn(#versionspece{rollback_fn = Val}) -> Val.
versionspece_with_rollback_fn(Rec, Val) -> Rec#versionspece{rollback_fn = Val}.
versionspece_health_check(#versionspece{health_check = Val}) -> Val.
versionspece_with_health_check(Rec, Val) -> Rec#versionspece{health_check = Val}.
versionspece_metadata(#versionspece{metadata = Val}) -> Val.
versionspece_with_metadata(Rec, Val) -> Rec#versionspece{metadata = Val}.
versionspece_xao_info(#versionspece{xao_info = Val}) -> Val.
versionspece_with_xao_info(Rec, Val) -> Rec#versionspece{xao_info = Val}.

%% Stable accessor name for the version symbol at any effect instantiation.
% !caps: !e
% -spec versionspec_version(versionspece(S, Q, R, K, X)) -> atom().
versionspec_version(Spec) ->
    versionspece_version(Spec).

%% Stable accessor name for the release metadata at any effect instantiation.
% !caps: !e
% -spec versionspec_metadata(versionspece(S, Q, R, K, X)) -> #{atom() => string()}.
versionspec_metadata(Spec) ->
    versionspece_metadata(Spec).

%% Stable accessor name for the attached artifact record at any effect instantiation.
% !caps: !e
% -spec versionspec_xao_info(versionspece(S, Q, R, K, X)) -> xaoinfo() | nil.
versionspec_xao_info(Spec) ->
    versionspece_xao_info(Spec).

%% Convenience constructor for a VersionSpecE without an attached XAO artifact.
% !caps: !e
% -spec make_version_spec(atom(), fun((S, Q) -> {S, R}), fun((S, K) -> S), fun((atom(), S, X) -> result:result(S, string())), fun((atom(), atom(), S) -> S) | nil, fun((S) -> result:result(boolean(), string())) | nil, #{atom() => string()}) -> versionspece(S, Q, R, K, X).
make_version_spec(Version, HandleCall, HandleCast, CodeChange, RollbackFn, HealthCheck, Metadata) ->
    make_versionspece(
        Version,
        HandleCall,
        HandleCast,
        CodeChange,
        RollbackFn,
        HealthCheck,
        Metadata,
        nil
    ).

make_reloadauditentry(Seq, TimestampNs, Action, FromVsn, ToVsn, Outcome, Detail) -> #reloadauditentry{seq = Seq, timestamp_ns = TimestampNs, action = Action, from_vsn = FromVsn, to_vsn = ToVsn, outcome = Outcome, detail = Detail}.
reloadauditentry_p(X) -> is_record(X, reloadauditentry).
reloadauditentry_seq(#reloadauditentry{seq = Val}) -> Val.
reloadauditentry_with_seq(Rec, Val) -> Rec#reloadauditentry{seq = Val}.
reloadauditentry_timestamp_ns(#reloadauditentry{timestamp_ns = Val}) -> Val.
reloadauditentry_with_timestamp_ns(Rec, Val) -> Rec#reloadauditentry{timestamp_ns = Val}.
reloadauditentry_action(#reloadauditentry{action = Val}) -> Val.
reloadauditentry_with_action(Rec, Val) -> Rec#reloadauditentry{action = Val}.
reloadauditentry_from_vsn(#reloadauditentry{from_vsn = Val}) -> Val.
reloadauditentry_with_from_vsn(Rec, Val) -> Rec#reloadauditentry{from_vsn = Val}.
reloadauditentry_to_vsn(#reloadauditentry{to_vsn = Val}) -> Val.
reloadauditentry_with_to_vsn(Rec, Val) -> Rec#reloadauditentry{to_vsn = Val}.
reloadauditentry_outcome(#reloadauditentry{outcome = Val}) -> Val.
reloadauditentry_with_outcome(Rec, Val) -> Rec#reloadauditentry{outcome = Val}.
reloadauditentry_detail(#reloadauditentry{detail = Val}) -> Val.
reloadauditentry_with_detail(Rec, Val) -> Rec#reloadauditentry{detail = Val}.

make_reloadstatus(Version, Suspended, QueuedCount, UpgradeCount, DowngradeCount, RollbackCount, CanaryActive, LastError, ShadowDivergences) -> #reloadstatus{version = Version, suspended = Suspended, queued_count = QueuedCount, upgrade_count = UpgradeCount, downgrade_count = DowngradeCount, rollback_count = RollbackCount, canary_active = CanaryActive, last_error = LastError, shadow_divergences = ShadowDivergences}.
reloadstatus_p(X) -> is_record(X, reloadstatus).
reloadstatus_version(#reloadstatus{version = Val}) -> Val.
reloadstatus_with_version(Rec, Val) -> Rec#reloadstatus{version = Val}.
reloadstatus_suspended(#reloadstatus{suspended = Val}) -> Val.
reloadstatus_with_suspended(Rec, Val) -> Rec#reloadstatus{suspended = Val}.
reloadstatus_queued_count(#reloadstatus{queued_count = Val}) -> Val.
reloadstatus_with_queued_count(Rec, Val) -> Rec#reloadstatus{queued_count = Val}.
reloadstatus_upgrade_count(#reloadstatus{upgrade_count = Val}) -> Val.
reloadstatus_with_upgrade_count(Rec, Val) -> Rec#reloadstatus{upgrade_count = Val}.
reloadstatus_downgrade_count(#reloadstatus{downgrade_count = Val}) -> Val.
reloadstatus_with_downgrade_count(Rec, Val) -> Rec#reloadstatus{downgrade_count = Val}.
reloadstatus_rollback_count(#reloadstatus{rollback_count = Val}) -> Val.
reloadstatus_with_rollback_count(Rec, Val) -> Rec#reloadstatus{rollback_count = Val}.
reloadstatus_canary_active(#reloadstatus{canary_active = Val}) -> Val.
reloadstatus_with_canary_active(Rec, Val) -> Rec#reloadstatus{canary_active = Val}.
reloadstatus_last_error(#reloadstatus{last_error = Val}) -> Val.
reloadstatus_with_last_error(Rec, Val) -> Rec#reloadstatus{last_error = Val}.
reloadstatus_shadow_divergences(#reloadstatus{shadow_divergences = Val}) -> Val.
reloadstatus_with_shadow_divergences(Rec, Val) -> Rec#reloadstatus{shadow_divergences = Val}.

make_fleetworkeroutcome(Version, Upgrade, Rollback, Resume, Error) -> #fleetworkeroutcome{version = Version, upgrade = Upgrade, rollback = Rollback, resume = Resume, error = Error}.
fleetworkeroutcome_p(X) -> is_record(X, fleetworkeroutcome).
fleetworkeroutcome_version(#fleetworkeroutcome{version = Val}) -> Val.
fleetworkeroutcome_with_version(Rec, Val) -> Rec#fleetworkeroutcome{version = Val}.
fleetworkeroutcome_upgrade(#fleetworkeroutcome{upgrade = Val}) -> Val.
fleetworkeroutcome_with_upgrade(Rec, Val) -> Rec#fleetworkeroutcome{upgrade = Val}.
fleetworkeroutcome_rollback(#fleetworkeroutcome{rollback = Val}) -> Val.
fleetworkeroutcome_with_rollback(Rec, Val) -> Rec#fleetworkeroutcome{rollback = Val}.
fleetworkeroutcome_resume(#fleetworkeroutcome{resume = Val}) -> Val.
fleetworkeroutcome_with_resume(Rec, Val) -> Rec#fleetworkeroutcome{resume = Val}.
fleetworkeroutcome_error(#fleetworkeroutcome{error = Val}) -> Val.
fleetworkeroutcome_with_error(Rec, Val) -> Rec#fleetworkeroutcome{error = Val}.

make_fleetupgradereport(Strategy, TargetVsn, UpgradedCount, RolledBackCount, Committed, Completed, Error, Workers) -> #fleetupgradereport{strategy = Strategy, target_vsn = TargetVsn, upgraded_count = UpgradedCount, rolled_back_count = RolledBackCount, committed = Committed, completed = Completed, error = Error, workers = Workers}.
fleetupgradereport_p(X) -> is_record(X, fleetupgradereport).
fleetupgradereport_strategy(#fleetupgradereport{strategy = Val}) -> Val.
fleetupgradereport_with_strategy(Rec, Val) -> Rec#fleetupgradereport{strategy = Val}.
fleetupgradereport_target_vsn(#fleetupgradereport{target_vsn = Val}) -> Val.
fleetupgradereport_with_target_vsn(Rec, Val) -> Rec#fleetupgradereport{target_vsn = Val}.
fleetupgradereport_upgraded_count(#fleetupgradereport{upgraded_count = Val}) -> Val.
fleetupgradereport_with_upgraded_count(Rec, Val) -> Rec#fleetupgradereport{upgraded_count = Val}.
fleetupgradereport_rolled_back_count(#fleetupgradereport{rolled_back_count = Val}) -> Val.
fleetupgradereport_with_rolled_back_count(Rec, Val) -> Rec#fleetupgradereport{rolled_back_count = Val}.
fleetupgradereport_committed(#fleetupgradereport{committed = Val}) -> Val.
fleetupgradereport_with_committed(Rec, Val) -> Rec#fleetupgradereport{committed = Val}.
fleetupgradereport_completed(#fleetupgradereport{completed = Val}) -> Val.
fleetupgradereport_with_completed(Rec, Val) -> Rec#fleetupgradereport{completed = Val}.
fleetupgradereport_error(#fleetupgradereport{error = Val}) -> Val.
fleetupgradereport_with_error(Rec, Val) -> Rec#fleetupgradereport{error = Val}.
fleetupgradereport_workers(#fleetupgradereport{workers = Val}) -> Val.
fleetupgradereport_with_workers(Rec, Val) -> Rec#fleetupgradereport{workers = Val}.

%% Format a caught xa-try error vector into a human-readable error string.
% local
% -spec try_err_str(A) -> string().
try_err_str(R) ->
    case ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_len(R) >= 2)) of
        true ->
            Payload = al_at(R, 1),
            case is_list(Payload) of
                true -> Payload;
                false -> format_sexp(Payload)
            end;
        false -> "unknown exception"
    end.

make_regmodentry(Version, ModPid, Metadata, XaoInfo) -> #regmodentry{version = Version, mod_pid = ModPid, metadata = Metadata, xao_info = XaoInfo}.
regmodentry_p(X) -> is_record(X, regmodentry).
regmodentry_version(#regmodentry{version = Val}) -> Val.
regmodentry_with_version(Rec, Val) -> Rec#regmodentry{version = Val}.
regmodentry_mod_pid(#regmodentry{mod_pid = Val}) -> Val.
regmodentry_with_mod_pid(Rec, Val) -> Rec#regmodentry{mod_pid = Val}.
regmodentry_metadata(#regmodentry{metadata = Val}) -> Val.
regmodentry_with_metadata(Rec, Val) -> Rec#regmodentry{metadata = Val}.
regmodentry_xao_info(#regmodentry{xao_info = Val}) -> Val.
regmodentry_with_xao_info(Rec, Val) -> Rec#regmodentry{xao_info = Val}.

%% Round up the remaining budget so a positive sub-millisecond budget is not lost.
% local
% !caps: !io
% -spec remaining_ms(integer()) -> integer().
remaining_ms(Deadline) ->
    Left = al_wrap((Deadline - acr_monotonic_ns())),
    case (Left =< 0) of
        true -> 0;
        false -> al_wrap((1 + al_div(al_wrap((Left - 1)), 1000000)))
    end.

%% Clamp public budgets before converting to nanoseconds to avoid integer wraparound.
% local
% -spec bounded_ms(integer(), integer()) -> integer().
bounded_ms(Ms, Fallback) ->
    case (Ms < 0) of
        true -> Fallback;
        false -> case (Ms > 86400000) of
            true -> 86400000;
            false -> Ms
        end
    end.

%% Convert a bounded millisecond budget into an absolute monotonic deadline.
% local
% !caps: !io
% -spec deadline_in(integer()) -> integer().
deadline_in(Ms) ->
    al_wrap((acr_monotonic_ns() + al_wrap((Ms * 1000000)))).

%% Runtime hook for CLOCK_MONOTONIC; the ACR pass replaces this non-inlined stub.
% local
% !caps: !io
% -spec a___acr_rt_monotonic_ns(integer()) -> integer().
a___acr_rt_monotonic_ns(Unused) ->
    al_wrap((sys_time_ns() + Unused)).

%% Use the same monotonic clock as ACR timers, not the audit timestamp clock.
% local
% !caps: !io
% -spec acr_monotonic_ns() -> integer().
acr_monotonic_ns() ->
    a___acr_rt_monotonic_ns(0).

%% Interpret an invocation inside the worker's exception boundary. The spec's !e instantiation
%% publishes exactly what the behavior callbacks may do, so every call here is statically checked
%% and the module composes with programs holding escaping effectful closures.
% local
% !caps: !e
% -spec run_work(versionspece(S, Q, R, K, X), workop(S, Q, K, X)) -> result:result(workvalue(S, R), string()).
run_work(Spec, Op) ->
    case Op of
        {docall, St, Req} -> P = (versionspece_handle_call(Spec))(St, Req),
        result:ok({workcall, al_car(P), al_cdr(P)});
        {docast, St_1, Msg} -> result:ok({workstate, (versionspece_handle_cast(Spec))(St_1, Msg)});
        {dochange, Vsn, St_2, Extra} -> case (versionspece_code_change(Spec))(Vsn, St_2, Extra) of
            _ -> result:ok({workstate, migrated});
            _ -> result:err(e);
            _ -> nil
        end;
        {dohealth, St_3} -> Check = versionspece_health_check(Spec),
        case (Check =:= nil orelse Check =:= []) of
            true -> result:ok({workhealth});
            false ->
                case Check(St_3) of
                    _ -> case al_truthy(ok) of
                        true -> result:ok({workhealth});
                        false -> result:err("health-check returned false")
                    end;
                    _ -> result:err(e);
                    _ -> nil
                end
        end;
        {dorollback, Failed, Old, Live} -> Hook = versionspece_rollback_fn(Spec),
        case (Hook =:= nil orelse Hook =:= []) of
            true -> result:err("no rollback hook");
            false -> result:ok({workstate, Hook(Failed, Old, Live)})
        end;
        _ -> nil
    end.

%% Run the operation once the server sent 'run, unless its exit was already queued, and report back.
% local
% !caps: (!io !actors !try !e)
% -spec work_run(versionspece(S, Q, R, K, X), workop(S, Q, K, X), reloadsrvpid(S, Q, R, K, X), integer(), integer()) -> atom().
work_run(Spec, Op, To, Ref, Deadline) ->
    receive
        [exit, P, _] when (P =:= To) -> dead
    after 0 ->
        case (remaining_ms(Deadline) > 0) of
            true ->
                Tr = al_try(fun() -> run_work(Spec, Op) end),
                (To ! {srvworkdone, Ref, case (al_at(Tr, 0) =:= ok) of
    true -> al_at(Tr, 1);
    false -> result:err(try_err_str(Tr))
end});
            false -> nil
        end,
        done
    end.

%% Park until the server has the pid and monitors it; late workers never enter user code. The worker
%% links the server before parking, trapping exits only while parked, so a server that is already dead
%% (noproc) or dies before sending 'run ends it at once instead of leaving it parked until the deadline;
%% once running, the untrapped link kills it with its server.
% local
% !caps: (!io !actors !try !e)
% -spec work_loop(versionspece(S, Q, R, K, X), workop(S, Q, K, X), reloadsrvpid(S, Q, R, K, X), integer(), integer()) -> atom().
work_loop(Spec, Op, To, Ref, Deadline) ->
    acr_supervisor:trap_exit(true),
    acr_supervisor:link(To),
    receive
        run -> acr_supervisor:trap_exit(nil),
        work_run(Spec, Op, To, Ref, Deadline);
        [exit, P, _] when (P =:= To) -> dead
    after remaining_ms(Deadline) ->
        expired
    end.

%% Spawn one parked worker and announce it, killing it when the announcement raises (a dead server is
%% caught by the worker's own link); a failed spawn or send never escapes, since every server of this
%% version shares the dispatcher.
% local
% !caps: (!io !actors !try !e)
% -spec mod_dispatch(versionspece(S, Q, R, K, X), workop(S, Q, K, X), reloadsrvpid(S, Q, R, K, X), integer(), integer()) -> boolean().
mod_dispatch(Spec, Op, To, Ref, Deadline) ->
    R = al_try(fun() -> Worker = spawn(fun() -> al_apply(fun() -> work_loop(Spec, Op, To, Ref, Deadline) end, nil) end),
    case al_truthy(srv_send(To, {srvworkstarted, Ref, Worker})) of
        true -> true;
        false -> acr_supervisor:exit_actor(Worker, kill)
    end end),
    ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)).

%% Dispatch without invoking user code or waiting for another server's worker.
% local
% !caps: (!io !actors !try !e)
% -spec mod_actor_loop(versionspece(S, Q, R, K, X)) -> atom().
mod_actor_loop(Spec) ->
    receive
        {modwork, Ref, To, Deadline, Op} -> case (remaining_ms(Deadline) > 0) of
            true -> mod_dispatch(Spec, Op, To, Ref, Deadline);
            false -> nil
        end,
        mod_actor_loop(Spec);
        {modstop} -> stopped;
        _ -> mod_actor_loop(Spec)
    end.

%% Spawn a dispatch-only actor encapsulating a registered version's compiled functions. It traps exits:
%% servers link it while they dispatch, and a server killed mid-dispatch must not take the shared
%% dispatcher (and with it every other server on the version) down; the exit notices are discarded.
% local
% !caps: (!io !actors !try !e)
% -spec spawn_mod_actor(versionspece(S, Q, R, K, X)) -> modactorpid(S, Q, R, K, X).
spawn_mod_actor(Spec) ->
    spawn(fun() -> al_apply(fun() -> acr_supervisor:trap_exit(true),
    mod_actor_loop(Spec) end, nil) end).

make_regstate(Entries, Current, HistoryRev, NextSeq, Committed) -> #regstate{entries = Entries, current = Current, history_rev = HistoryRev, next_seq = NextSeq, committed = Committed}.
regstate_p(X) -> is_record(X, regstate).
regstate_entries(#regstate{entries = Val}) -> Val.
regstate_with_entries(Rec, Val) -> Rec#regstate{entries = Val}.
regstate_current(#regstate{current = Val}) -> Val.
regstate_with_current(Rec, Val) -> Rec#regstate{current = Val}.
regstate_history_rev(#regstate{history_rev = Val}) -> Val.
regstate_with_history_rev(Rec, Val) -> Rec#regstate{history_rev = Val}.
regstate_next_seq(#regstate{next_seq = Val}) -> Val.
regstate_with_next_seq(Rec, Val) -> Rec#regstate{next_seq = Val}.
regstate_committed(#regstate{committed = Val}) -> Val.
regstate_with_committed(Rec, Val) -> Rec#regstate{committed = Val}.

%% Append a timestamped audit entry to the registry state.
% local
% !caps: !io
% -spec reg_append_audit(regstate(S, Q, R, K, X), atom(), atom() | nil, atom(), atom(), string()) -> regstate(S, Q, R, K, X).
reg_append_audit(St, Action, FromVsn, ToVsn, Outcome, Detail) ->
    Seq = regstate_next_seq(St),
    Entry = make_reloadauditentry(Seq, sys_time_ns(), Action, FromVsn, ToVsn, Outcome, Detail),
    make_regstate(
        regstate_entries(St),
        regstate_current(St),
        al_cons(Entry, regstate_history_rev(St)),
        al_wrap((Seq + 1)),
        regstate_committed(St)
    ).

%% Stop all behavior module actors registered in entries.
% local
% !caps: !actors
% -spec reg_stop_mods_loop(list(atom()), #{atom() => regmodentry(S, Q, R, K, X)}) -> boolean().
reg_stop_mods_loop(Ks, Entries) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            Ent = al_map_get_or(Entries, al_car(Ks), nil),
            case (not (Ent =:= nil orelse Ent =:= [])) of
                true -> (regmodentry_mod_pid(Ent) ! {modstop});
                false -> nil
            end,
            reg_stop_mods_loop(al_cdr(Ks), Entries)
    end.

%% Handle synchronous registry requests inside the acr_otp GenServer loop.
% local
% !caps: (!io !actors)
% -spec reg_handle_call(regstate(S, Q, R, K, X), reloadregreq(S, Q, R, K, X)) -> {regstate(S, Q, R, K, X), reloadregresp(S, Q, R, K, X)}.
reg_handle_call(St, Req) ->
    case Req of
        {regregister, Entry, Action, Detail} -> Vsn = regmodentry_version(Entry),
        case maps:is_key(Vsn, regstate_entries(St)) of
            true -> al_cons(St, {regerr, "reload: version already registered"});
            false ->
                Entries = al_put(regstate_entries(St), Vsn, Entry),
                Cur = case al_null(regstate_current(St)) of
                    true -> Vsn;
                    false -> regstate_current(St)
                end,
                Next = make_regstate(Entries, Cur, regstate_history_rev(St), regstate_next_seq(St), regstate_committed(St)),
                al_cons(reg_append_audit(Next, Action, regstate_current(St), Vsn, ok, Detail), {regok, Vsn})
        end;
        {reggetentry, Vsn_1} -> al_cons(St, {regentry, al_map_get_or(regstate_entries(St), Vsn_1, nil)});
        {regsetcurrent, Vsn_2, Deadline} -> reg_publish(St, Vsn_2, Deadline, regstate_committed(St));
        {regcommitfleet, Owner, Vsn_3, Deadline_1} -> reg_publish(St, Vsn_3, Deadline_1, al_cons(Owner, regstate_committed(St)));
        {regfleetcommitted, Owner_1} -> al_cons(St, case al_truthy(member(Owner_1, regstate_committed(St))) of
    true -> {regok, committed};
    false -> {regerr, "not committed"}
end);
        {regforgetfleet, Owner_2} -> al_cons(make_regstate(
    regstate_entries(St),
    regstate_current(St),
    regstate_history_rev(St),
    regstate_next_seq(St),
    forget_fleet(regstate_committed(St), Owner_2, nil)
), {regok, forgotten});
        {reggetcurrent} -> al_cons(St, {regcurrent, regstate_current(St)});
        {regrecordaudit, Action_1, FromVsn, ToVsn, Outcome, Detail_1} -> St2 = reg_append_audit(St, Action_1, FromVsn, ToVsn, Outcome, Detail_1),
        al_cons(St2, {regok, ToVsn});
        {reggethistory} -> al_cons(St, {reghistory, lists:reverse(regstate_history_rev(St))});
        {regshutdownmods} -> reg_stop_mods_loop(maps:keys(regstate_entries(St)), regstate_entries(St)),
        al_cons(St, {regok, stopped});
        _ -> nil
    end.

%% Remove a resolved fleet decision after all of its workers acknowledged release.
% local
% -spec forget_fleet(list(pid()), pid(), list(pid())) -> list(pid()).
forget_fleet(Xs, Owner, Rev) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Rev);
        false -> case (al_car(Xs) =:= Owner) of
            true -> (lists:reverse(Rev) ++ al_cdr(Xs));
            false -> forget_fleet(al_cdr(Xs), Owner, al_cons(al_car(Xs), Rev))
        end
    end.

%% Publish only a registered version before the request deadline.
% local
% !caps: !io
% -spec reg_publish(regstate(S, Q, R, K, X), atom(), integer(), list(pid())) -> {regstate(S, Q, R, K, X), reloadregresp(S, Q, R, K, X)}.
reg_publish(St, Vsn, Deadline, Owners) ->
    case ((Deadline > 0) andalso (remaining_ms(Deadline) =:= 0)) of
        true -> al_cons(St, {regerr, "registry deadline expired"});
        false -> case (not maps:is_key(Vsn, regstate_entries(St))) of
            true -> al_cons(St, {regerr, "unknown version"});
            false -> al_cons(make_regstate(regstate_entries(St), Vsn, regstate_history_rev(St), regstate_next_seq(St), Owners), {regok, Vsn})
        end
    end.

%% Send local audit events without waiting on the registry from inside the server loop.
% local
% !caps: (!actors !try)
% -spec reg_audit_async(reloadregpid(S, Q, R, K, X), atom(), atom() | nil, atom(), atom(), string()) -> boolean().
reg_audit_async(Reg, Action, From, To, Outcome, Detail) ->
    R = al_try(fun() -> acr_otp:gen_cast(Reg, {regrecordaudit, Action, From, To, Outcome, Detail}) end),
    ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)).

%% Apply fire-and-forget registry messages through the same state transition as calls.
% local
% !caps: (!io !actors)
% -spec reg_handle_cast(regstate(S, Q, R, K, X), reloadregreq(S, Q, R, K, X)) -> regstate(S, Q, R, K, X).
reg_handle_cast(St, Msg) ->
    al_car(reg_handle_call(St, Msg)).

%% Start a new versioned code registry actor backed by acr_otp GenServer.
% !caps: (!io !actors)
% -spec reload_registry_start() -> reloadregpid(S, Q, R, K, X).
reload_registry_start() ->
    EmptyEntries = #{},
    EmptyHist = nil,
    Init = make_regstate(EmptyEntries, nil, EmptyHist, 1, nil),
    acr_otp:gen_start(Init, fun reg_handle_call/2, fun reg_handle_cast/2).

%% Append a lifecycle audit event to the registry.
% local
% !caps: (!io !actors)
% -spec reg_record_audit(reloadregpid(S, Q, R, K, X), atom(), atom() | nil, atom(), atom(), string()) -> boolean().
reg_record_audit(Reg, Action, FromVsn, ToVsn, Outcome, Detail) ->
    Resp = acr_otp:gen_call(Reg, {regrecordaudit, Action, FromVsn, ToVsn, Outcome, Detail}, 5000),
    (not (Resp =:= nil orelse Resp =:= [])).

%% Register an immutable version identity. Reusing a version name would invalidate saved entries.
%% The spec's !e instantiation carries the callbacks' capabilities to this caller, so installing them
%% needs no dynamic dispatch.
% !caps: (!io !actors !try !e)
% -spec reload_register_version(reloadregpid(S, Q, R, K, X), versionspece(S, Q, R, K, X)) -> result:result(atom(), string()).
reload_register_version(Reg, Spec) ->
    Vsn = versionspece_version(Spec),
    Mpid = spawn_mod_actor(Spec),
    Ent = make_regmodentry(Vsn, Mpid, versionspece_metadata(Spec), versionspece_xao_info(Spec)),
    Resp = acr_otp:gen_call(Reg, {regregister, Ent, register, "registered"}, 5000),
    case (Resp =:= nil orelse Resp =:= []) of
        true ->
            (Mpid ! {modstop}),
            result:err("registry call failed");
        false ->
            case Resp of
                {regok, V} -> result:ok(V);
                {regerr, Reason} -> (Mpid ! {modstop}),
                result:err(Reason);
                _ -> (Mpid ! {modstop}),
                result:err("unexpected registry reply")
            end
    end.

%% Verify the compiled artifact manifest/checksum alongside the registered in-process behavior.
%% This neither loads the XAO's code nor proves that the behavior was built from the artifact.
% !caps: (!io !fs-ro !actors !try !e)
% -spec reload_load_xao_version(reloadregpid(S, Q, R, K, X), versionspece(S, Q, R, K, X), string(), string() | nil, atom() | nil) -> result:result(xaoinfo(), string()).
reload_load_xao_version(Reg, Spec, XaoPath, ExpectedSha256, ExpectedArch) ->
    Vsn = versionspece_version(Spec),
    case reload_validate_xao_file(XaoPath, ExpectedSha256, ExpectedArch) of
        _ -> reg_record_audit(Reg, 'load-xao', reload_current_version(Reg), Vsn, rejected, reason),
        result:err(reason);
        _ -> Mpid = spawn_mod_actor(Spec),
        Ent = make_regmodentry(Vsn, Mpid, versionspece_metadata(Spec), info),
        Detail = ("manifest-only (behavior registered separately): xao=" ++ xaoinfo_obj_id(info) ++ " sha256=" ++ xaoinfo_sha256_hex(info)),
        Resp = acr_otp:gen_call(Reg, {regregister, Ent, 'load-xao', Detail}, 5000),
        case (Resp =:= nil orelse Resp =:= []) of
            true ->
                (Mpid ! {modstop}),
                result:err("registry call failed");
            false ->
                case Resp of
                    {regok, _} -> result:ok(info);
                    {regerr, Reason} -> (Mpid ! {modstop}),
                    result:err(Reason);
                    _ -> (Mpid ! {modstop}),
                    result:err("unexpected registry reply")
                end
        end;
        _ -> nil
    end.

%% Look up a registered module entry by version symbol, returning nil if absent.
% !caps: (!io !actors)
% -spec reload_get_version(reloadregpid(S, Q, R, K, X), atom()) -> regmodentry(S, Q, R, K, X) | nil.
reload_get_version(Reg, Vsn) ->
    Resp = acr_otp:gen_call(Reg, {reggetentry, Vsn}, 5000),
    case (Resp =:= nil orelse Resp =:= []) of
        true -> nil;
        false ->
            case Resp of
                {regentry, Ent} -> Ent;
                _ -> nil
            end
    end.

%% Query the registry's current active version symbol.
% !caps: (!io !actors)
% -spec reload_current_version(reloadregpid(S, Q, R, K, X)) -> atom() | nil.
reload_current_version(Reg) ->
    Resp = acr_otp:gen_call(Reg, {reggetcurrent}, 5000),
    case (Resp =:= nil orelse Resp =:= []) of
        true -> nil;
        false ->
            case Resp of
                {regcurrent, Vsn} -> Vsn;
                _ -> nil
            end
    end.

%% Return the chronological audit history of all registry and reload events.
% !caps: (!io !actors)
% -spec reload_history(reloadregpid(S, Q, R, K, X)) -> list(reloadauditentry()).
reload_history(Reg) ->
    Resp = acr_otp:gen_call(Reg, {reggethistory}, 5000),
    case (Resp =:= nil orelse Resp =:= []) of
        true -> nil;
        false ->
            case Resp of
                {reghistory, Entries} -> Entries;
                _ -> nil
            end
    end.

%% Read the entry using only the remaining shared transition budget.
% local
% !caps: (!io !actors)
% -spec reg_get_before(reloadregpid(S, Q, R, K, X), atom(), integer()) -> regmodentry(S, Q, R, K, X) | nil.
reg_get_before(Reg, Vsn, Deadline) ->
    Answer = acr_otp:gen_call(Reg, {reggetentry, Vsn}, remaining_ms(Deadline)),
    case (Answer =:= nil orelse Answer =:= []) of
        true -> nil;
        false ->
            case Answer of
                {regentry, Ent} -> Ent;
                _ -> nil
            end
    end.

%% Recover the fleet decision, keeping absence distinct from a failed registry query.
% local
% !caps: (!io !actors)
% -spec reg_fleet_decision(reloadregpid(S, Q, R, K, X), pid()) -> atom().
reg_fleet_decision(Reg, Owner) ->
    Answer = acr_otp:gen_call(Reg, {regfleetcommitted, Owner}, 500),
    case (Answer =:= nil orelse Answer =:= []) of
        true -> unknown;
        false ->
            case Answer of
                {regok, _} -> committed;
                _ -> aborted
            end
    end.

%% Record the commit decision atomically with publication. On missing reply, re-read it.
% local
% !caps: (!io !actors)
% -spec reg_commit_fleet(reloadregpid(S, Q, R, K, X), pid(), atom(), integer()) -> atom().
reg_commit_fleet(Reg, Owner, Vsn, Timeout) ->
    Answer = acr_otp:gen_call(Reg, {regcommitfleet, Owner, Vsn, deadline_in(Timeout)}, Timeout),
    case (Answer =:= nil orelse Answer =:= []) of
        true -> reg_fleet_decision(Reg, Owner);
        false ->
            case Answer of
                {regok, _} -> committed;
                _ -> aborted
            end
    end.

%% Stop all registered behavior module actors and cleanly stop the registry GenServer.
% !caps: (!io !actors)
% -spec reload_registry_stop(reloadregpid(S, Q, R, K, X)) -> boolean().
reload_registry_stop(Reg) ->
    acr_otp:gen_call(Reg, {regshutdownmods}, 5000),
    acr_otp:gen_stop(Reg, 5000).

make_reloadqueue(Front, Back, Count) -> #reloadqueue{front = Front, back = Back, count = Count}.
reloadqueue_p(X) -> is_record(X, reloadqueue).
reloadqueue_front(#reloadqueue{front = Val}) -> Val.
reloadqueue_with_front(Rec, Val) -> Rec#reloadqueue{front = Val}.
reloadqueue_back(#reloadqueue{back = Val}) -> Val.
reloadqueue_with_back(Rec, Val) -> Rec#reloadqueue{back = Val}.
reloadqueue_count(#reloadqueue{count = Val}) -> Val.
reloadqueue_with_count(Rec, Val) -> Rec#reloadqueue{count = Val}.

make_rollbacksnap(OldEntry, OldState, ReplayedState, CanaryDeadline, Restored) -> #rollbacksnap{old_entry = OldEntry, old_state = OldState, replayed_state = ReplayedState, canary_deadline = CanaryDeadline, restored = Restored}.
rollbacksnap_p(X) -> is_record(X, rollbacksnap).
rollbacksnap_old_entry(#rollbacksnap{old_entry = Val}) -> Val.
rollbacksnap_with_old_entry(Rec, Val) -> Rec#rollbacksnap{old_entry = Val}.
rollbacksnap_old_state(#rollbacksnap{old_state = Val}) -> Val.
rollbacksnap_with_old_state(Rec, Val) -> Rec#rollbacksnap{old_state = Val}.
rollbacksnap_replayed_state(#rollbacksnap{replayed_state = Val}) -> Val.
rollbacksnap_with_replayed_state(Rec, Val) -> Rec#rollbacksnap{replayed_state = Val}.
rollbacksnap_canary_deadline(#rollbacksnap{canary_deadline = Val}) -> Val.
rollbacksnap_with_canary_deadline(Rec, Val) -> Rec#rollbacksnap{canary_deadline = Val}.
rollbacksnap_restored(#rollbacksnap{restored = Val}) -> Val.
rollbacksnap_with_restored(Rec, Val) -> Rec#rollbacksnap{restored = Val}.

make_lease(Owner, Deadline, Hold) -> #lease{owner = Owner, deadline = Deadline, hold = Hold}.
lease_p(X) -> is_record(X, lease).
lease_owner(#lease{owner = Val}) -> Val.
lease_with_owner(Rec, Val) -> Rec#lease{owner = Val}.
lease_deadline(#lease{deadline = Val}) -> Val.
lease_with_deadline(Rec, Val) -> Rec#lease{deadline = Val}.
lease_hold(#lease{hold = Val}) -> Val.
lease_with_hold(Rec, Val) -> Rec#lease{hold = Val}.

make_srvstate(Reg, Entry, App, Lease, Queue, Snap, Ups, Downs, Rollbacks, LastError, Divergences) -> #srvstate{reg = Reg, entry = Entry, app = App, lease = Lease, queue = Queue, snap = Snap, ups = Ups, downs = Downs, rollbacks = Rollbacks, last_error = LastError, divergences = Divergences}.
srvstate_p(X) -> is_record(X, srvstate).
srvstate_reg(#srvstate{reg = Val}) -> Val.
srvstate_with_reg(Rec, Val) -> Rec#srvstate{reg = Val}.
srvstate_entry(#srvstate{entry = Val}) -> Val.
srvstate_with_entry(Rec, Val) -> Rec#srvstate{entry = Val}.
srvstate_app(#srvstate{app = Val}) -> Val.
srvstate_with_app(Rec, Val) -> Rec#srvstate{app = Val}.
srvstate_lease(#srvstate{lease = Val}) -> Val.
srvstate_with_lease(Rec, Val) -> Rec#srvstate{lease = Val}.
srvstate_queue(#srvstate{queue = Val}) -> Val.
srvstate_with_queue(Rec, Val) -> Rec#srvstate{queue = Val}.
srvstate_snap(#srvstate{snap = Val}) -> Val.
srvstate_with_snap(Rec, Val) -> Rec#srvstate{snap = Val}.
srvstate_ups(#srvstate{ups = Val}) -> Val.
srvstate_with_ups(Rec, Val) -> Rec#srvstate{ups = Val}.
srvstate_downs(#srvstate{downs = Val}) -> Val.
srvstate_with_downs(Rec, Val) -> Rec#srvstate{downs = Val}.
srvstate_rollbacks(#srvstate{rollbacks = Val}) -> Val.
srvstate_with_rollbacks(Rec, Val) -> Rec#srvstate{rollbacks = Val}.
srvstate_last_error(#srvstate{last_error = Val}) -> Val.
srvstate_with_last_error(Rec, Val) -> Rec#srvstate{last_error = Val}.
srvstate_divergences(#srvstate{divergences = Val}) -> Val.
srvstate_with_divergences(Rec, Val) -> Rec#srvstate{divergences = Val}.

%% Check whether this lease currently holds business traffic.
% local
% -spec srv_held(srvstate(S, Q, R, K, X)) -> boolean().
srv_held(St) ->
    Lease = srvstate_lease(St),
    case (not (Lease =:= nil orelse Lease =:= [])) of true -> lease_hold(Lease); false -> nil end.

%% Identify a fleet reservation without treating a manual lease as a transaction.
% local
% -spec srv_owner(srvstate(S, Q, R, K, X)) -> pid() | nil.
srv_owner(St) ->
    Lease = srvstate_lease(St),
    case (Lease =:= nil orelse Lease =:= []) of
        true -> nil;
        false -> lease_owner(Lease)
    end.

%% A local canary can expire; a fleet canary protects writes until the transaction decides.
% local
% !caps: !io
% -spec srv_canary_active(srvstate(S, Q, R, K, X)) -> boolean().
srv_canary_active(St) ->
    Snap = srvstate_snap(St),
    ((not (Snap =:= nil orelse Snap =:= [])) andalso
        (not al_truthy(rollbacksnap_restored(Snap))) andalso
        ((not al_null(srv_owner(St))) orelse (remaining_ms(rollbacksnap_canary_deadline(Snap)) > 0))).

%% Report committed state, including while an isolated rollback hook is still running.
% local
% !caps: !io
% -spec srv_make_status(srvstate(S, Q, R, K, X)) -> reloadstatus().
srv_make_status(St) ->
    make_reloadstatus(
        regmodentry_version(srvstate_entry(St)),
        srv_held(St),
        reloadqueue_count(srvstate_queue(St)),
        srvstate_ups(St),
        srvstate_downs(St),
        srvstate_rollbacks(St),
        srv_canary_active(St),
        srvstate_last_error(St),
        srvstate_divergences(St)
    ).

%% Change only the lease and queue, preserving the exact committed application state.
% local
% -spec srv_flow(srvstate(S, Q, R, K, X), lease() | nil, reloadqueue(Q, R, K)) -> srvstate(S, Q, R, K, X).
srv_flow(St, Lease, Qu) ->
    make_srvstate(
        srvstate_reg(St),
        srvstate_entry(St),
        srvstate_app(St),
        Lease,
        Qu,
        srvstate_snap(St),
        srvstate_ups(St),
        srvstate_downs(St),
        srvstate_rollbacks(St),
        srvstate_last_error(St),
        srvstate_divergences(St)
    ).

%% Commit application state or update the rollback shadow without changing queue order.
% local
% -spec srv_app(srvstate(S, Q, R, K, X), S, rollbacksnap(S, Q, R, K, X) | nil, string()) -> srvstate(S, Q, R, K, X).
srv_app(St, App, Snap, Err) ->
    make_srvstate(
        srvstate_reg(St),
        srvstate_entry(St),
        App,
        srvstate_lease(St),
        srvstate_queue(St),
        Snap,
        srvstate_ups(St),
        srvstate_downs(St),
        srvstate_rollbacks(St),
        Err,
        srvstate_divergences(St)
    ).

%% Count one canary request the old version could not replay and record why as the last error.
% local
% -spec srv_diverged(srvstate(S, Q, R, K, X), string()) -> srvstate(S, Q, R, K, X).
srv_diverged(St, Why) ->
    make_srvstate(
        srvstate_reg(St),
        srvstate_entry(St),
        srvstate_app(St),
        srvstate_lease(St),
        srvstate_queue(St),
        srvstate_snap(St),
        srvstate_ups(St),
        srvstate_downs(St),
        srvstate_rollbacks(St),
        ("canary shadow diverged: " ++ Why),
        al_wrap((srvstate_divergences(St) + 1))
    ).

%% Send from a long-lived server without letting a failed send (a message nested past the wire
%% encoder's depth limit, a full mailbox) raise and kill it: t when the runtime took the message, nil
%% when the send raised. A send to a dead pid is taken and dropped; links detect dead peers instead.
% local
% !caps: (!actors !try)
% -spec srv_send(pid(), M) -> boolean().
srv_send(P, Msg) ->
    R = al_try(fun() -> (P ! Msg) end),
    ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)).

%% Fire-and-forget registry update that can never raise inside the server loop.
% local
% !caps: (!actors !try)
% -spec srv_reg_cast(reloadregpid(S, Q, R, K, X), reloadregreq(S, Q, R, K, X)) -> boolean().
srv_reg_cast(Reg, Msg) ->
    R = al_try(fun() -> acr_otp:gen_cast(Reg, Msg) end),
    ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)).

%% Reject overflow explicitly for calls; fire-and-forget casts may be dropped and leave a status error.
% local
% !caps: (!actors !try)
% -spec srv_enqueue(srvstate(S, Q, R, K, X), reloadpending(Q, R, K)) -> srvstate(S, Q, R, K, X).
srv_enqueue(St, Item) ->
    Qu = srvstate_queue(St),
    case (reloadqueue_count(Qu) >= 4096) of
        true ->
            Err = "reload: suspended queue full",
            case Item of
                {pendcall, Ref, From, _} -> srv_send(From, {srvcallfailed, Ref, Err});
                _ -> nil
            end,
            srv_app(St, srvstate_app(St), srvstate_snap(St), Err);
        false ->
            srv_flow(
                St,
                srvstate_lease(St),
                make_reloadqueue(
                    reloadqueue_front(Qu),
                    al_cons(Item, reloadqueue_back(Qu)),
                    al_wrap((reloadqueue_count(Qu) + 1))
                )
            )
    end.

%% The worker is monitored only once and is always killed on timeout.
% local
% !caps: (!io !actors !try)
% -spec srv_await_work(srvstate(S, Q, R, K, X), integer(), pid(), integer(), string(), boolean()) -> result:result(workvalue(S, R), string()).
srv_await_work(St, Ref, Worker, Deadline, Phase, StatusOk) ->
    Ms = remaining_ms(Deadline),
    Timeout = (Phase ++ " timed out"),
    case (Ms =:= 0) of
        true -> result:err(Timeout);
        false ->
            receive
                {srvworkdone, Got, Outcome} when (Got =:= Ref) -> Outcome;
                [down, P, _] when (P =:= Worker) -> receive
                    {srvworkdone, Got_1, Outcome_1} when (Got_1 =:= Ref) -> Outcome_1
                after 0 ->
                    result:err((Phase ++ " worker exited"))
                end;
                {srvgetstatus, Ticket, From} when ((StatusOk =/= nil) andalso (StatusOk =/= false)) -> srv_send(From, {srvstatusreply, Ticket, srv_make_status(St)}),
                srv_await_work(St, Ref, Worker, Deadline, Phase, StatusOk)
            after Ms ->
                result:err(Timeout)
            end
    end.

%% Watch the dispatcher through a removable link until its parked worker has been announced.
% local
% !caps: (!io !actors !try)
% -spec srv_await_worker(srvstate(S, Q, R, K, X), integer(), modactorpid(S, Q, R, K, X), integer(), boolean()) -> pid() | nil.
srv_await_worker(St, Ref, Mp, Deadline, StatusOk) ->
    Ms = remaining_ms(Deadline),
    case (Ms =:= 0) of
        true -> nil;
        false ->
            receive
                {srvworkstarted, Got, Worker} when (Got =:= Ref) -> Worker;
                [exit, P, _] when (P =:= Mp) -> nil;
                {srvgetstatus, Ticket, From} when ((StatusOk =/= nil) andalso (StatusOk =/= false)) -> srv_send(From, {srvstatusreply, Ticket, srv_make_status(St)}),
                srv_await_worker(St, Ref, Mp, Deadline, StatusOk)
            after Ms ->
                nil
            end
    end.

%% Leave all business and mutating control traffic in the native FIFO mailbox during work. An operation
%% the runtime cannot forward (its payload nested past the wire depth limit) is WorkRefused: no user code ran.
% local
% !caps: (!io !actors !try)
% -spec srv_work(srvstate(S, Q, R, K, X), regmodentry(S, Q, R, K, X), integer(), workop(S, Q, K, X), integer(), string(), boolean()) -> result:result(workvalue(S, R), string()).
srv_work(St, Ent, Ref, Op, Deadline, Phase, StatusOk) ->
    case (remaining_ms(Deadline) =:= 0) of
        true -> result:err((Phase ++ " timed out"));
        false ->
            Me = self(),
            Mp = regmodentry_mod_pid(Ent),
            _Watch = acr_supervisor:link(Mp),
            Sent = al_try(fun() -> (Mp ! {modwork, Ref, Me, Deadline, Op}) end),
            Refused = (not ((is_tuple(Sent) andalso element(1, Sent) =:= al_vec) andalso (al_at(Sent, 0) =:= ok))),
            Worker = case al_truthy(Refused) of
                true -> nil;
                false -> srv_await_worker(St, Ref, Mp, Deadline, StatusOk)
            end,
            acr_supervisor:unlink(Mp),
            case al_truthy(Refused) of
                true -> result:ok({workrefused, (Phase ++ " request not deliverable: " ++ try_err_str(Sent))});
                false -> case (Worker =:= nil orelse Worker =:= []) of
                    true -> result:err(
                        (Phase ++ case (remaining_ms(Deadline) =:= 0) of
                            true -> " timed out";
                            false -> " module unavailable"
                        end)
                    );
                    false -> case (remaining_ms(Deadline) =:= 0) of
                        true -> acr_supervisor:exit_actor(Worker, kill),
                        result:err((Phase ++ " timed out"));
                        false -> erlang:monitor(process, Worker),
                        (Worker ! run),
                        Outcome = srv_await_work(St, Ref, Worker, Deadline, Phase, StatusOk),
                        acr_supervisor:exit_actor(Worker, kill),
                        case (remaining_ms(Deadline) =:= 0) of
                            true -> result:err((Phase ++ " timed out"));
                            false -> Outcome
                        end
                    end
                end
            end
    end.

%% Snapshot restoration never runs code-change. The failed version's rollback hook, when it has one,
%% sees the CURRENT live state and must preserve its writes (local and fleet restores alike); without
%% a successful hook the pre-ack replay shadow is restored.
% local
% !caps: (!io !actors !try)
% -spec srv_restore(srvstate(S, Q, R, K, X), rollbacksnap(S, Q, R, K, X), integer(), string()) -> srvstate(S, Q, R, K, X).
srv_restore(St, Snap, Ref, Reason) ->
    Ent = srvstate_entry(St),
    Old = rollbacksnap_old_entry(Snap),
    Failed = regmodentry_version(Ent),
    Vsn = regmodentry_version(Old),
    Fallback = rollbacksnap_replayed_state(Snap),
    App = case srv_work(
    St,
    Ent,
    Ref,
    {dorollback, Failed, Vsn, srvstate_app(St)},
    deadline_in(2000),
    "rollback hook",
    true
) of
        _ -> v;
        _ -> Fallback
    end,
    Reg = srvstate_reg(St),
    Owner = srv_owner(St),
    Saved = case (Owner =:= nil orelse Owner =:= []) of
        true -> nil;
        false -> make_rollbacksnap(Old, rollbacksnap_old_state(Snap), App, rollbacksnap_canary_deadline(Snap), true)
    end,
    case (Owner =:= nil orelse Owner =:= []) of
        true -> srv_reg_cast(Reg, {regsetcurrent, Vsn, 0});
        false -> nil
    end,
    reg_audit_async(Reg, rollback, Failed, Vsn, 'rolled-back', Reason),
    make_srvstate(
        Reg,
        Old,
        App,
        srvstate_lease(St),
        srvstate_queue(St),
        Saved,
        srvstate_ups(St),
        srvstate_downs(St),
        al_wrap((srvstate_rollbacks(St) + 1)),
        Reason,
        srvstate_divergences(St)
    ).

%% Replay an operation the new version already served on the old version, advancing the rollback
%% shadow. The replay is diagnostic only: when the old version cannot handle it, the divergence is
%% reported (second) and the shadow keeps its last replayed state.
% local
% !caps: (!io !actors !try)
% -spec srv_shadow(srvstate(S, Q, R, K, X), rollbacksnap(S, Q, R, K, X), reloadpending(Q, R, K), integer(), integer()) -> {rollbacksnap(S, Q, R, K, X), string() | nil}.
srv_shadow(St, Snap, Item, Ref, Deadline) ->
    OldApp = rollbacksnap_replayed_state(Snap),
    OldOp = case Item of
        {pendcall, _, _, Req} -> {docall, OldApp, Req};
        {pendcast, Msg} -> {docast, OldApp, Msg};
        _ -> nil
    end,
    Shadow = srv_work(St, rollbacksnap_old_entry(Snap), Ref, OldOp, Deadline, "canary replay", nil),
    case Shadow of
        _ -> [srv_replayed(Snap, v)];
        _ -> [srv_replayed(Snap, v)];
        _ -> al_cons(Snap, why);
        _ -> al_cons(Snap, "unexpected replay reply");
        _ -> al_cons(Snap, why);
        _ -> nil
    end.

%% Advance the old-schema shadow state, keeping the snapshot's entry, base state and canary window.
% local
% -spec srv_replayed(rollbacksnap(S, Q, R, K, X), S) -> rollbacksnap(S, Q, R, K, X).
srv_replayed(Snap, Replayed) ->
    make_rollbacksnap(
        rollbacksnap_old_entry(Snap),
        rollbacksnap_old_state(Snap),
        Replayed,
        rollbacksnap_canary_deadline(Snap),
        nil
    ).

%% Run on the new behavior, then replay each successful operation on the old behavior before
%% acknowledging it, so a throwing or timed-out rollback hook cannot discard acknowledged writes.
%% A handler failure during the canary rolls back and retries on the old version; an operation that
%% could not be forwarded is rejected without a rollback (the new version never saw it).
% local
% !caps: (!io !actors !try)
% -spec srv_business(srvstate(S, Q, R, K, X), reloadpending(Q, R, K), integer(), boolean()) -> srvstate(S, Q, R, K, X).
srv_business(St, Item, Ref, Retry) ->
    Ent = srvstate_entry(St),
    App = srvstate_app(St),
    Snap = srvstate_snap(St),
    Canary = case (not (Snap =:= nil orelse Snap =:= [])) of true -> srv_canary_active(St); false -> nil end,
    Deadline = deadline_in(5000),
    Op = case Item of
        {pendcall, _, _, Req} -> {docall, App, Req};
        {pendcast, Msg} -> {docast, App, Msg};
        _ -> nil
    end,
    Result = srv_work(St, Ent, Ref, Op, Deadline, "handler", nil),
    case Result of
        _ -> srv_reject(St, Item, why);
        _ -> case (al_truthy(Retry) andalso al_truthy(Canary) andalso (not (Snap =:= nil orelse Snap =:= []))) of
            true ->
                srv_business(
                    srv_restore(St, Snap, al_wrap((Ref + 1)), ("canary-crash: " ++ reason)),
                    Item,
                    al_wrap((Ref + 2)),
                    nil
                );
            false -> srv_reject(St, Item, reason)
        end;
        _ -> case (al_truthy(Canary) andalso (not (Snap =:= nil orelse Snap =:= []))) of
            true ->
                Sh = srv_shadow(St, Snap, Item, al_wrap((Ref + 1)), Deadline),
                Why = al_cdr(Sh),
                srv_accept(
                    case (Why =:= nil orelse Why =:= []) of
                        true -> St;
                        false -> srv_diverged(St, Why)
                    end,
                    Item,
                    value,
                    al_car(Sh)
                );
            false -> srv_accept(St, Item, value, Snap)
        end;
        _ -> nil
    end.

%% Report a rejected operation without changing either application state.
% local
% !caps: (!actors !try)
% -spec srv_reject(srvstate(S, Q, R, K, X), reloadpending(Q, R, K), string()) -> srvstate(S, Q, R, K, X).
srv_reject(St, Item, Reason) ->
    case Item of
        {pendcall, Ref, From, _} -> srv_send(From, {srvcallfailed, Ref, Reason});
        _ -> nil
    end,
    srv_app(St, srvstate_app(St), srvstate_snap(St), Reason).

%% Publish the result only after both new and rollback states have been computed.
% local
% !caps: (!actors !try)
% -spec srv_accept(srvstate(S, Q, R, K, X), reloadpending(Q, R, K), workvalue(S, R), rollbacksnap(S, Q, R, K, X) | nil) -> srvstate(S, Q, R, K, X).
srv_accept(St, Item, Value, Snap) ->
    case Value of
        {workcall, App, Answer} -> case Item of
            {pendcall, Ref, From, _} -> srv_send(From, {srvcallreply, Ref, Answer});
            _ -> nil
        end,
        srv_app(St, App, Snap, srvstate_last_error(St));
        {workstate, App_1} -> srv_app(St, App_1, Snap, srvstate_last_error(St));
        _ -> srv_reject(St, Item, "reload: unexpected handler reply")
    end.

%% Keep the original state on failed validation and record the reason without blocking the server.
% local
% !caps: (!actors !try)
% -spec srv_transition_error(srvstate(S, Q, R, K, X), atom(), string()) -> {srvstate(S, Q, R, K, X), result:result(atom(), string())}.
srv_transition_error(St, Vsn, Reason) ->
    reg_audit_async(
        srvstate_reg(St),
        rollback,
        regmodentry_version(srvstate_entry(St)),
        Vsn,
        'rolled-back',
        Reason
    ),
    al_cons(make_srvstate(
    srvstate_reg(St),
    srvstate_entry(St),
    srvstate_app(St),
    srvstate_lease(St),
    srvstate_queue(St),
    srvstate_snap(St),
    srvstate_ups(St),
    srvstate_downs(St),
    al_wrap((srvstate_rollbacks(St) + 1)),
    Reason,
    srvstate_divergences(St)
), result:err(Reason)).

%% Registry lookup, migration and health check all share the caller's absolute deadline.
% local
% !caps: (!io !actors !try)
% -spec srv_run_transition(srvstate(S, Q, R, K, X), atom(), X, integer(), integer(), pid() | nil, boolean(), integer()) -> {srvstate(S, Q, R, K, X), result:result(atom(), string())}.
srv_run_transition(St, Target, Extra, Deadline, CanaryMs, Owner, Down, Ref) ->
    Lease = srvstate_lease(St),
    Limit = case (al_truthy(Owner) andalso al_truthy(Lease) andalso (lease_deadline(Lease) < Deadline)) of
        true -> lease_deadline(Lease);
        false -> Deadline
    end,
    Old = srvstate_entry(St),
    OldVsn = regmodentry_version(Old),
    App = srvstate_app(St),
    Reg = srvstate_reg(St),
    case (not (Owner =:= srv_owner(St))) of
        true -> al_cons(St, result:err("reload: another fleet owns the server"));
        false -> case (remaining_ms(Limit) =:= 0) of
            true -> al_cons(St, result:err("reload: upgrade deadline expired"));
            false -> case (al_truthy(Owner) andalso al_truthy(srvstate_snap(St))) of
                true -> al_cons(St, result:err("reload: fleet already upgraded this server"));
                false -> Ent = reg_get_before(Reg, Target, Limit),
                case (Ent =:= nil orelse Ent =:= []) of
                    true -> al_cons(St, result:err(("reload: target version unavailable: " ++ al_str(Target))));
                    false ->
                        case srv_work(St, Ent, Ref, {dochange, OldVsn, App, Extra}, Limit, "code-change", nil) of
                            _ -> al_cons(St, result:err(why));
                            _ -> srv_transition_error(St, Target, err);
                            _ -> case srv_work(St, Ent, al_wrap((Ref + 1)), {dohealth, migrated}, Limit, "health-check", nil) of
                                _ -> srv_transition_error(St, Target, err);
                                _ -> srv_transition_error(St, Target, why);
                                _ -> Snap = make_rollbacksnap(Old, App, App, deadline_in(CanaryMs), nil),
                                Next = make_srvstate(
                                    Reg,
                                    Ent,
                                    migrated,
                                    Lease,
                                    srvstate_queue(St),
                                    Snap,
                                    al_wrap((srvstate_ups(St) + case al_truthy(Down) of
                                        true -> 0;
                                        false -> 1
                                    end)),
                                    al_wrap((srvstate_downs(St) + case al_truthy(Down) of
                                        true -> 1;
                                        false -> 0
                                    end)),
                                    srvstate_rollbacks(St),
                                    "",
                                    srvstate_divergences(St)
                                ),
                                case (remaining_ms(Limit) =:= 0) of
                                    true -> srv_transition_error(St, Target, "reload: upgrade deadline expired");
                                    false ->
                                        case (Owner =:= nil orelse Owner =:= []) of
                                            true -> srv_reg_cast(Reg, {regsetcurrent, Target, 0});
                                            false -> nil
                                        end,
                                        reg_audit_async(
                                            Reg,
                                            case al_truthy(Down) of
                                                true -> downgrade;
                                                false -> upgrade
                                            end,
                                            OldVsn,
                                            Target,
                                            ok,
                                            "transition committed"
                                        ),
                                        al_cons(Next, result:ok(Target))
                                end;
                                _ -> srv_transition_error(St, Target, "invalid health reply")
                            end;
                            _ -> srv_transition_error(St, Target, "invalid migration reply")
                        end
                end
            end
        end
    end.

%% A single self-tick drains one pending item, then yields to FIFO mailbox controls.
% local
% !caps: (!actors !try)
% -spec srv_kick(srvstate(S, Q, R, K, X)) -> boolean().
srv_kick(St) ->
    case (al_truthy(srv_held(St)) orelse (reloadqueue_count(srvstate_queue(St)) =:= 0)) of
        true -> nil;
        false ->
            Me = self(),
            srv_send(Me, {srvdrain})
    end.

%% With the fleet decision unconfirmed (registry unreachable), keep holding the staged version and its
%% snapshot and re-check after a short re-lease: guessing either way could split the fleet's versions.
% local
% !caps: !io
% -spec srv_hold_unconfirmed(srvstate(S, Q, R, K, X), lease()) -> srvstate(S, Q, R, K, X).
srv_hold_unconfirmed(St, Lease) ->
    srv_app(
        srv_flow(
            St,
            make_lease(lease_owner(Lease), deadline_in(1000), lease_hold(Lease)),
            srvstate_queue(St)
        ),
        srvstate_app(St),
        srvstate_snap(St),
        "reload: fleet decision unconfirmed; holding staged version"
    ).

%% An expired fleet lease restores the old snapshot only on a definitive 'aborted decision, keeps the
%% staged version on 'committed, and keeps holding while the registry answer is 'unknown.
% local
% !caps: (!io !actors !try)
% -spec srv_expire(srvstate(S, Q, R, K, X), integer()) -> srvstate(S, Q, R, K, X).
srv_expire(St, Ref) ->
    Lease = srvstate_lease(St),
    Snap = srvstate_snap(St),
    case (al_truthy(Lease) andalso (remaining_ms(lease_deadline(Lease)) =:= 0)) of
        true -> Owner = lease_owner(Lease),
        Decision = case (al_truthy(Owner) andalso al_truthy(Snap) andalso (not al_truthy(rollbacksnap_restored(Snap)))) of
            true -> reg_fleet_decision(srvstate_reg(St), Owner);
            false -> released
        end,
        case (Decision =:= unknown) of
            true -> srv_hold_unconfirmed(St, Lease);
            false ->
                Old = case (al_truthy(Snap) andalso (Decision =:= aborted)) of
                    true -> srv_restore(St, Snap, Ref, "fleet lease expired");
                    false -> St
                end,
                Released = srv_flow(Old, nil, srvstate_queue(Old)),
                Next = case al_truthy(Owner) of
                    true -> srv_app(Released, srvstate_app(Old), nil, srvstate_last_error(Old));
                    false -> Released
                end,
                srv_kick(Next),
                Next
        end;
        false -> case (al_truthy(Snap) andalso al_null(srv_owner(St)) andalso (not al_truthy(srv_canary_active(St)))) of
            true -> srv_app(St, srvstate_app(St), nil, srvstate_last_error(St));
            false -> St
        end
    end.

%% Wait for the next server message: block indefinitely when no lease is active (0% idle CPU),
%% or bound the wait by the active lease deadline. Discard trapped exit/down notices cleanly.
% local
% !caps: (!io !actors)
% -spec srv_next_msg(lease() | nil) -> reloadsrvmsg(S, Q, R, K, X) | nil.
srv_next_msg(Lease) ->
    case (Lease =:= nil orelse Lease =:= []) of
        true ->
            receive
                [exit, _, _] -> nil;
                [down, _, _] -> nil;
                M -> M
            end;
        false ->
            receive
                [exit, _, _] -> nil;
                [down, _, _] -> nil;
                M_1 -> M_1
            after remaining_ms(lease_deadline(Lease)) ->
                nil
            end
    end.

%% Receive all public messages in order; only isolated worker completions use selective receive.
%% Each turn reserves eight monotonic correlation ids, including for shadow and retry workers.
% local
% !caps: (!io !actors !try)
% -spec srv_loop(srvstate(S, Q, R, K, X), integer()) -> atom().
srv_loop(St0, Ref) ->
    St = srv_expire(St0, Ref),
    Next = al_wrap((Ref + 8)),
    Lease = srvstate_lease(St),
    Qu = srvstate_queue(St),
    Hold = srv_held(St),
    Msg = srv_next_msg(Lease),
    case (Msg =:= nil orelse Msg =:= []) of
        true -> srv_loop(St, Next);
        false ->
            case Msg of
                {srvcall, Ticket, From, Req} -> Item = {pendcall, Ticket, From, Req},
                srv_loop(
                    case (al_truthy(Hold) orelse (reloadqueue_count(Qu) > 0)) of
                        true -> srv_enqueue(St, Item);
                        false -> srv_business(St, Item, al_wrap((Ref + 1)), true)
                    end,
                    Next
                );
                {srvcast, Msg_1} -> Item_1 = {pendcast, Msg_1},
                srv_loop(
                    case (al_truthy(Hold) orelse (reloadqueue_count(Qu) > 0)) of
                        true -> srv_enqueue(St, Item_1);
                        false -> srv_business(St, Item_1, al_wrap((Ref + 1)), true)
                    end,
                    Next
                );
                {srvdrain} -> case (al_truthy(Hold) orelse (reloadqueue_count(Qu) =:= 0)) of
                    true -> srv_loop(St, Next);
                    false ->
                        Front = case al_null(reloadqueue_front(Qu)) of
                            true -> lists:reverse(reloadqueue_back(Qu));
                            false -> reloadqueue_front(Qu)
                        end,
                        Back = case al_null(reloadqueue_front(Qu)) of
                            true -> nil;
                            false -> reloadqueue_back(Qu)
                        end,
                        Rest = make_reloadqueue(al_cdr(Front), Back, al_wrap((reloadqueue_count(Qu) - 1))),
                        After = srv_business(srv_flow(St, Lease, Rest), al_car(Front), al_wrap((Ref + 1)), true),
                        srv_kick(After),
                        srv_loop(After, Next)
                end;
                {srvupgrade, Ticket_1, From_1, Target, Extra, Deadline, Canary, Owner, Down} -> Tr = srv_run_transition(St, Target, Extra, Deadline, Canary, Owner, Down, al_wrap((Ref + 1))),
                srv_send(From_1, {srvupgradereply, Ticket_1, al_cdr(Tr)}),
                srv_loop(al_car(Tr), Next);
                {srvsuspend, Ticket_2, From_2, Deadline_1, Expires, Owner_1, NewHold} -> Ok = ((remaining_ms(Deadline_1) > 0) andalso
                    (remaining_ms(Expires) > 0) andalso
                    ((Lease =:= nil orelse Lease =:= []) orelse (Owner_1 =:= lease_owner(Lease)))),
                Base = case (al_truthy(Ok) andalso al_truthy(Owner_1) andalso (Lease =:= nil orelse Lease =:= [])) of
                    true -> srv_app(St, srvstate_app(St), nil, srvstate_last_error(St));
                    false -> St
                end,
                After_1 = case al_truthy(Ok) of
                    true -> srv_flow(Base, make_lease(Owner_1, Expires, NewHold), Qu);
                    false -> St
                end,
                srv_send(From_2, {srvboolreply, Ticket_2, Ok}),
                case (al_truthy(Ok) andalso al_truthy(Hold) andalso (not al_truthy(NewHold))) of
                    true -> srv_kick(After_1);
                    false -> nil
                end,
                srv_loop(After_1, Next);
                {srvrestoresnapshot, Ticket_3, From_3, Owner_2} -> Snap = srvstate_snap(St),
                Belongs = (Owner_2 =:= srv_owner(St)),
                Outcome = case (not al_truthy(Belongs)) of
                    true -> 'restore-failed';
                    false -> case (Snap =:= nil orelse Snap =:= []) of
                        true -> unchanged;
                        false -> case al_truthy(rollbacksnap_restored(Snap)) of
                            true -> 'already-restored';
                            false -> restored
                        end
                    end
                end,
                After_2 = case (al_truthy(Snap) andalso (Outcome =:= restored)) of
                    true -> srv_restore(St, Snap, al_wrap((Ref + 1)), "fleet aborted");
                    false -> St
                end,
                srv_send(From_3, {srvrestored, Ticket_3, Outcome}),
                srv_loop(After_2, Next);
                {srvresume, Ticket_4, From_4, Owner_3, Commit} -> Snap_1 = srvstate_snap(St),
                Ok_1 = case (Owner_3 =:= srv_owner(St)) of
                    true ->
                        case (Owner_3 =:= nil orelse Owner_3 =:= []) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case Commit of
                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                    _ ->
                                        case (Snap_1 =:= nil orelse Snap_1 =:= []) of
                                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                            _ ->
                                                rollbacksnap_restored(Snap_1)
                                        end
                                end
                        end;
                    false -> nil
                end,
                Base_1 = case (al_truthy(Ok_1) andalso al_truthy(Owner_3)) of
                    true -> srv_app(St, srvstate_app(St), nil, srvstate_last_error(St));
                    false -> St
                end,
                After_3 = case al_truthy(Ok_1) of
                    true -> srv_flow(Base_1, nil, Qu);
                    false -> St
                end,
                srv_send(From_4, {srvboolreply, Ticket_4, Ok_1}),
                case (al_truthy(Ok_1) andalso al_truthy(Hold)) of
                    true -> srv_kick(After_3);
                    false -> nil
                end,
                srv_loop(After_3, Next);
                {srvgetstatus, Ticket_5, From_5} -> srv_send(From_5, {srvstatusreply, Ticket_5, srv_make_status(St)}),
                srv_loop(St, Next);
                {srvgetfleetstatus, Ticket_6, From_6, Owner_4} -> case (Owner_4 =:= srv_owner(St)) of
                    true -> srv_send(From_6, {srvstatusreply, Ticket_6, srv_make_status(St)});
                    false -> srv_send(From_6, {srvboolreply, Ticket_6, nil})
                end,
                srv_loop(St, Next);
                {srvstop, Ticket_7, From_7} -> srv_send(From_7, {srvstopped, Ticket_7}),
                stopped;
                {srvworkstarted, _, Worker} -> acr_supervisor:exit_actor(Worker, kill),
                srv_loop(St, Next);
                _ -> srv_loop(St, Next)
            end
    end.

%% Start a server using the registered version and an empty bounded queue.
% !caps: (!io !actors !try)
% -spec reload_server_start(reloadregpid(S, Q, R, K, X), atom(), S) -> result:result(reloadsrvpid(S, Q, R, K, X), string()).
reload_server_start(Reg, InitVsn, App) ->
    Ent = reload_get_version(Reg, InitVsn),
    case (Ent =:= nil orelse Ent =:= []) of
        true -> result:err(("reload-server-start: unknown version " ++ al_str(InitVsn)));
        false ->
            Qu = make_reloadqueue(nil, nil, 0),
            St = make_srvstate(Reg, Ent, App, nil, Qu, nil, 0, 0, 0, "", 0),
            Srv = spawn(fun() -> al_apply(fun() -> acr_supervisor:trap_exit(true),
    srv_loop(St, 1) end, nil) end),
            result:ok(Srv)
    end.

%% A one-shot proxy watches the server through a removable link, absorbs late replies and
%% identifies itself to the caller by pid, so concurrent actors never share a clock-based ref. A request
%% the runtime cannot send (nested past the wire depth limit) is answered at once with SrvCallFailed.
% local
% !caps: (!io !actors !try)
% -spec srv_rpc_proxy(reloadsrvpid(S, Q, R, K, X), fun((pid()) -> boolean()), pid(), integer()) -> atom().
srv_rpc_proxy(Srv, Request, Caller, Deadline) ->
    acr_supervisor:trap_exit(true),
    acr_supervisor:link(Srv),
    Me = self(),
    Tag = self(),
    Sent = al_try(fun() -> Request(Me) end),
    Answer = case ((is_tuple(Sent) andalso element(1, Sent) =:= al_vec) andalso (al_at(Sent, 0) =:= ok)) of
        true ->
            receive
                [exit, P, _] when (P =:= Srv) -> nil;
                Message -> Message
            after remaining_ms(Deadline) ->
                nil
            end;
        false -> {srvcallfailed, 0, ("reload: request not deliverable: " ++ try_err_str(Sent))}
    end,
    acr_supervisor:unlink(Srv),
    (Caller ! {srvrpcdone, Tag, Answer}),
    done.

%% Drain stale proxy completions without mistaking one for this operation or resetting its timer.
% local
% !caps: (!io !actors)
% -spec srv_await_rpc(pid(), integer()) -> reloadsrvreply(R) | nil.
srv_await_rpc(Proxy, Deadline) ->
    receive
        {srvrpcdone, P, Answer} -> case (P =:= Proxy) of
            true -> Answer;
            false -> case (remaining_ms(Deadline) =:= 0) of
                true -> nil;
                false -> srv_await_rpc(Proxy, Deadline)
            end
        end
    after remaining_ms(Deadline) ->
        nil
    end.

%% Use a small bounded grace for scheduling the proxy's final reply.
% local
% !caps: (!io !actors !try)
% -spec srv_rpc(reloadsrvpid(S, Q, R, K, X), fun((pid()) -> boolean()), integer()) -> reloadsrvreply(R) | nil.
srv_rpc(Srv, Request, Deadline) ->
    Me = self(),
    Proxy = spawn(fun() -> al_apply(fun() -> srv_rpc_proxy(Srv, Request, Me, Deadline) end, nil) end),
    srv_await_rpc(Proxy, al_wrap((Deadline + 100000000))).

%% Return the failure reason (including queue overflow) rather than conflating errors with nil. A zero
%% timeout can never observe a reply, so it fails at once without sending (no unobserved state change).
% !caps: (!io !actors !try)
% -spec reload_call_result(reloadsrvpid(S, Q, R, K, X), Q, integer()) -> result:result(R, string()).
reload_call_result(Srv, Req, TimeoutMs) ->
    case (TimeoutMs < 0) of
        true -> result:err("reload: call timeout must be non-negative");
        false -> case (TimeoutMs =:= 0) of
            true -> result:err("reload: call timed out (zero timeout; request not sent)");
            false -> Reply = srv_rpc(
                Srv,
                fun(From) -> (Srv ! {srvcall, 0, From, Req}) end,
                deadline_in(bounded_ms(TimeoutMs, 0))
            ),
            Err = "reload: call timed out or server unavailable",
            case (Reply =:= nil orelse Reply =:= []) of
                true -> result:err(Err);
                false ->
                    case Reply of
                        {srvcallreply, _, Val} -> result:ok(Val);
                        {srvcallfailed, _, Reason} -> result:err(Reason);
                        _ -> result:err(Err)
                    end
            end
        end
    end.

%% Preserve the optional-value call API, rejecting negative timeouts without sending anything.
% !caps: (!io !actors !try)
% -spec reload_call(reloadsrvpid(S, Q, R, K, X), Q, integer()) -> R | nil.
reload_call(Srv, Req, TimeoutMs) ->
    case reload_call_result(Srv, Req, TimeoutMs) of
        _ -> val;
        _ -> nil
    end.

%% Fire-and-forget casts acknowledge mailbox delivery, not successful application or buffering.
% !caps: !actors
% -spec reload_cast(reloadsrvpid(S, Q, R, K, X), K) -> boolean().
reload_cast(Srv, Msg) ->
    (Srv ! {srvcast, Msg}).

%% Use the deadline computed before enqueue for both the server and its caller.
% local
% !caps: (!io !actors !try)
% -spec request_upgrade(reloadsrvpid(S, Q, R, K, X), atom(), X, integer(), integer(), pid() | nil, boolean()) -> result:result(atom(), string()).
request_upgrade(Srv, Vsn, Extra, TimeoutMs, Canary, Owner, Down) ->
    Deadline = deadline_in(bounded_ms(TimeoutMs, 5000)),
    Window = bounded_ms(Canary, 0),
    Reply = srv_rpc(
        Srv,
        fun(From) -> (Srv ! {srvupgrade, 0, From, Vsn, Extra, Deadline, Window, Owner, Down}) end,
        al_wrap((Deadline + 100000000))
    ),
    Err = "reload: upgrade reply timed out or server unavailable",
    case (Reply =:= nil orelse Reply =:= []) of
        true -> result:err(Err);
        false ->
            case Reply of
                {srvupgradereply, _, Outcome} -> Outcome;
                _ -> result:err(Err)
            end
    end.

%% Migrate and health-check under one caller deadline, optionally protecting canary writes.
% !caps: (!io !actors !try)
% -spec reload_upgrade(reloadsrvpid(S, Q, R, K, X), atom(), X, integer(), integer()) -> result:result(atom(), string()).
reload_upgrade(Srv, Vsn, Extra, TimeoutMs, CanaryMs) ->
    request_upgrade(Srv, Vsn, Extra, TimeoutMs, CanaryMs, nil, nil).

%% Explicit downgrade deliberately runs the target code-change, unlike snapshot restoration.
% !caps: (!io !actors !try)
% -spec reload_downgrade(reloadsrvpid(S, Q, R, K, X), atom(), X, integer()) -> result:result(atom(), string()).
reload_downgrade(Srv, Vsn, Extra, TimeoutMs) ->
    request_upgrade(Srv, Vsn, Extra, TimeoutMs, 0, nil, true).

%% Reserve or suspend only while this request's deadline and requested lease are still live.
% local
% !caps: (!io !actors !try)
% -spec request_suspend(reloadsrvpid(S, Q, R, K, X), integer(), integer(), pid() | nil, boolean()) -> boolean().
request_suspend(Srv, TimeoutMs, LeaseMs, Owner, Hold) ->
    Deadline = deadline_in(bounded_ms(TimeoutMs, 5000)),
    Lease = deadline_in(LeaseMs),
    Reply = srv_rpc(Srv, fun(From) -> (Srv ! {srvsuspend, 0, From, Deadline, Lease, Owner, Hold}) end, Deadline),
    case (Reply =:= nil orelse Reply =:= []) of
        true -> nil;
        false ->
            case Reply of
                {srvboolreply, _, Ok} -> Ok;
                _ -> nil
            end
    end.

%% Buffer business traffic until explicitly resumed or the positive suspend lease elapses.
% !caps: (!io !actors !try)
% -spec reload_suspend_lease(reloadsrvpid(S, Q, R, K, X), integer(), integer()) -> boolean().
reload_suspend_lease(Srv, TimeoutMs, LeaseMs) ->
    case (LeaseMs > 0) of
        true ->
            request_suspend(Srv, TimeoutMs, bounded_ms(LeaseMs, 30000), nil, true);
        false -> nil
    end.

%% Default suspension leases expire after 30 seconds; an abandoned controller cannot wedge the server.
% !caps: (!io !actors !try)
% -spec reload_suspend(reloadsrvpid(S, Q, R, K, X), integer()) -> boolean().
reload_suspend(Srv, TimeoutMs) ->
    reload_suspend_lease(Srv, TimeoutMs, 30000).

%% End a reservation only for its owner and never release an unrestored abort snapshot.
% local
% !caps: (!io !actors !try)
% -spec request_resume(reloadsrvpid(S, Q, R, K, X), integer(), pid() | nil, boolean()) -> boolean().
request_resume(Srv, TimeoutMs, Owner, Commit) ->
    Reply = srv_rpc(
        Srv,
        fun(From) -> (Srv ! {srvresume, 0, From, Owner, Commit}) end,
        deadline_in(bounded_ms(TimeoutMs, 5000))
    ),
    case (Reply =:= nil orelse Reply =:= []) of
        true -> nil;
        false ->
            case Reply of
                {srvboolreply, _, Ok} -> Ok;
                _ -> nil
            end
    end.

%% Resume pending work in FIFO order without waiting for handlers to finish.
% !caps: (!io !actors !try)
% -spec reload_resume(reloadsrvpid(S, Q, R, K, X), integer()) -> boolean().
reload_resume(Srv, TimeoutMs) ->
    request_resume(Srv, TimeoutMs, nil, nil).

%% Query committed live status, or return nil if the server does not respond.
% !caps: (!io !actors !try)
% -spec reload_status(reloadsrvpid(S, Q, R, K, X), integer()) -> reloadstatus() | nil.
reload_status(Srv, TimeoutMs) ->
    Reply = srv_rpc(
        Srv,
        fun(From) -> (Srv ! {srvgetstatus, 0, From}) end,
        deadline_in(bounded_ms(TimeoutMs, 5000))
    ),
    case (Reply =:= nil orelse Reply =:= []) of
        true -> nil;
        false ->
            case Reply of
                {srvstatusreply, _, St} -> St;
                _ -> nil
            end
    end.

%% Stop at the next FIFO control opportunity, even when business traffic is suspended.
% !caps: (!io !actors !try)
% -spec reload_server_stop(reloadsrvpid(S, Q, R, K, X), integer()) -> boolean().
reload_server_stop(Srv, TimeoutMs) ->
    Reply = srv_rpc(Srv, fun(From) -> (Srv ! {srvstop, 0, From}) end, deadline_in(bounded_ms(TimeoutMs, 5000))),
    case (Reply =:= nil orelse Reply =:= []) of
        true -> nil;
        false ->
            case Reply of
                {srvstopped, _} -> true;
                _ -> nil
            end
    end.

%% Kill servers started by a fleet start that failed part-way, so no orphan keeps running.
% local
% !caps: !actors
% -spec fleet_kill_all(list(reloadsrvpid(S, Q, R, K, X))) -> boolean().
fleet_kill_all(Srvs) ->
    case (Srvs =:= nil orelse Srvs =:= []) of
        true -> true;
        false ->
            acr_supervisor:exit_actor(al_car(Srvs), kill),
            fleet_kill_all(al_cdr(Srvs))
    end.

%% Spawn n hot-upgradeable worker actors initialized at init-vsn; on a failure, the servers already
%% started are killed before the error is returned.
% local
% !caps: (!io !actors !try)
% -spec fleet_start_loop(reloadregpid(S, Q, R, K, X), atom(), S, integer(), list(reloadsrvpid(S, Q, R, K, X))) -> result:result(list(reloadsrvpid(S, Q, R, K, X)), string()).
fleet_start_loop(Reg, InitVsn, InitState, Rem, Acc) ->
    case (Rem =< 0) of
        true -> result:ok(lists:reverse(Acc));
        false ->
            case reload_server_start(Reg, InitVsn, InitState) of
                _ -> fleet_kill_all(Acc),
                result:err(e);
                _ -> fleet_start_loop(Reg, InitVsn, InitState, al_wrap((Rem - 1)), al_cons(srv, Acc));
                _ -> nil
            end
    end.

%% Start a managed fleet of count hot-upgradeable worker actors on init-vsn (all or none).
% !caps: (!io !actors !try)
% -spec reload_fleet_start(reloadregpid(S, Q, R, K, X), atom(), S, integer()) -> result:result(list(reloadsrvpid(S, Q, R, K, X)), string()).
reload_fleet_start(Reg, InitVsn, InitState, Count) ->
    case (Count =< 0) of
        true -> result:err("reload-fleet-start: count must be positive");
        false -> fleet_start_loop(Reg, InitVsn, InitState, Count, nil)
    end.

%% Stop all worker actors in a fleet.
% !caps: (!io !actors !try)
% -spec reload_fleet_stop(list(reloadsrvpid(S, Q, R, K, X)), integer()) -> boolean().
reload_fleet_stop(Workers, TimeoutMs) ->
    case (Workers =:= nil orelse Workers =:= []) of
        true -> true;
        false ->
            reload_server_stop(al_car(Workers), TimeoutMs),
            reload_fleet_stop(al_cdr(Workers), TimeoutMs)
    end.

make_fleetitem(Worker, Reserved, Upgrade, Error) -> #fleetitem{worker = Worker, reserved = Reserved, upgrade = Upgrade, error = Error}.
fleetitem_p(X) -> is_record(X, fleetitem).
fleetitem_worker(#fleetitem{worker = Val}) -> Val.
fleetitem_with_worker(Rec, Val) -> Rec#fleetitem{worker = Val}.
fleetitem_reserved(#fleetitem{reserved = Val}) -> Val.
fleetitem_with_reserved(Rec, Val) -> Rec#fleetitem{reserved = Val}.
fleetitem_upgrade(#fleetitem{upgrade = Val}) -> Val.
fleetitem_with_upgrade(Rec, Val) -> Rec#fleetitem{upgrade = Val}.
fleetitem_error(#fleetitem{error = Val}) -> Val.
fleetitem_with_error(Rec, Val) -> Rec#fleetitem{error = Val}.

%% True when some pid occurs twice in the worker list.
% local
% -spec fleet_dup_p(list(reloadsrvpid(S, Q, R, K, X))) -> boolean().
fleet_dup_p(Workers) ->
    case (Workers =:= nil orelse Workers =:= []) of
        true -> nil;
        false -> case al_truthy(member(al_car(Workers), al_cdr(Workers))) of
            true -> true;
            false -> fleet_dup_p(al_cdr(Workers))
        end
    end.

%% Reserve and query every worker before starting migration; nil status is a failure, not a skip.
% local
% !caps: (!io !actors !try)
% -spec fleet_reserve(list(reloadsrvpid(S, Q, R, K, X)), pid(), integer(), integer(), boolean(), boolean(), list(fleetitem(S, Q, R, K, X))) -> list(fleetitem(S, Q, R, K, X)).
fleet_reserve(Workers, Owner, Timeout, LeaseMs, ProbeFirst, Blocked, Rev) ->
    case (Workers =:= nil orelse Workers =:= []) of
        true -> lists:reverse(Rev);
        false ->
            W = al_car(Workers),
            Status = case al_truthy(Blocked) of
                true -> nil;
                false -> reload_status(W, Timeout)
            end,
            Reserved = case (not (Status =:= nil orelse Status =:= [])) of
                true ->
                    request_suspend(W, Timeout, LeaseMs, Owner, (not al_truthy(ProbeFirst)));
                false -> nil
            end,
            Err = case al_truthy(Blocked) of
                true -> "";
                false -> case (Status =:= nil orelse Status =:= []) of
                    true -> "worker status unavailable";
                    false -> case (not al_truthy(Reserved)) of
                        true -> "worker reservation failed";
                        false -> ""
                    end
                end
            end,
            Row = make_fleetitem(W, Reserved, 'not-attempted', Err),
            fleet_reserve(
                al_cdr(Workers),
                Owner,
                Timeout,
                LeaseMs,
                nil,
                case Blocked of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (not al_truthy(Reserved))
                end,
                al_cons(Row, Rev)
            )
    end.

%% Find the first failed phase, retaining other workers' independent outcomes in the report.
% local
% -spec fleet_first_error(list(fleetitem(S, Q, R, K, X))) -> string().
fleet_first_error(Items) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> "";
        false -> case (not (fleetitem_error(al_car(Items)) =:= "")) of
            true -> fleetitem_error(al_car(Items));
            false -> fleet_first_error(al_cdr(Items))
        end
    end.

%% Catch probe exceptions and verify the canary still serves the new version after the probe.
% local
% !caps: (!io !actors !try)
% -spec fleet_probe(reloadsrvpid(S, Q, R, K, X), atom(), integer(), fun((reloadsrvpid(S, Q, R, K, X)) -> result:result(boolean(), string())) | nil) -> string().
fleet_probe(W, Target, Timeout, Probe) ->
    Err = case (Probe =:= nil orelse Probe =:= []) of
        true -> "";
        false ->
            Tr = al_try(fun() -> Probe(W) end),
            case (al_at(Tr, 0) =:= ok) of
                true ->
                    case al_at(Tr, 1) of
                        _ -> case al_truthy(ok) of
                            true -> "";
                            false -> "canary probe returned false"
                        end;
                        _ -> e;
                        _ -> nil
                    end;
                false -> try_err_str(Tr)
            end
    end,
    case (not (Err =:= "")) of
        true -> Err;
        false ->
            Status = reload_status(W, Timeout),
            case (Status =:= nil orelse Status =:= []) of
                true -> "canary status unavailable";
                false -> case (not (Target =:= reloadstatus_version(Status))) of
                    true -> "canary rolled back";
                    false -> ""
                end
            end
    end.

%% Upgrade held workers; only the first canary is allowed to serve traffic before the decision.
% local
% !caps: (!io !actors !try)
% -spec fleet_migrate(list(fleetitem(S, Q, R, K, X)), pid(), atom(), X, integer(), integer(), integer(), boolean(), fun((reloadsrvpid(S, Q, R, K, X)) -> result:result(boolean(), string())) | nil, list(fleetitem(S, Q, R, K, X))) -> list(fleetitem(S, Q, R, K, X)).
fleet_migrate(Items, Owner, Target, Extra, Timeout, LeaseMs, CanaryMs, ProbeFirst, Probe, Rev) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Rev);
        false ->
            Row = al_car(Items),
            W = fleetitem_worker(Row),
            case request_upgrade(W, Target, Extra, Timeout, CanaryMs, Owner, nil) of
                _ -> (lists:reverse(al_cons(make_fleetitem(W, true, failed, e), Rev)) ++ al_cdr(Items));
                _ -> ProbeErr = case al_truthy(ProbeFirst) of
                    true -> fleet_probe(W, Target, Timeout, Probe);
                    false -> ""
                end,
                Err = case (al_truthy(ProbeFirst) andalso
                    (not al_truthy(request_suspend(W, Timeout, LeaseMs, Owner, true))) andalso
                    (ProbeErr =:= "")) of
                    true -> "canary could not be held";
                    false -> ProbeErr
                end,
                Next = make_fleetitem(W, true, upgraded, Err),
                case (Err =:= "") of
                    true ->
                        fleet_migrate(
                            al_cdr(Items),
                            Owner,
                            Target,
                            Extra,
                            Timeout,
                            LeaseMs,
                            CanaryMs,
                            nil,
                            Probe,
                            al_cons(Next, Rev)
                        );
                    false -> (lists:reverse(al_cons(Next, Rev)) ++ al_cdr(Items))
                end;
                _ -> nil
            end
    end.

%% Ensure the held worker still belongs to this transaction when checking its version.
% local
% !caps: (!io !actors !try)
% -spec request_fleet_status(reloadsrvpid(S, Q, R, K, X), pid(), integer()) -> reloadstatus() | nil.
request_fleet_status(Srv, Owner, Timeout) ->
    Reply = srv_rpc(Srv, fun(From) -> (Srv ! {srvgetfleetstatus, 0, From, Owner}) end, deadline_in(Timeout)),
    case (Reply =:= nil orelse Reply =:= []) of
        true -> nil;
        false ->
            case Reply of
                {srvstatusreply, _, St} -> St;
                _ -> nil
            end
    end.

%% Check every held worker and reject missing status or uncommitted versions before publication.
% local
% !caps: (!io !actors !try)
% -spec fleet_ready(list(fleetitem(S, Q, R, K, X)), pid(), atom(), integer(), list(fleetitem(S, Q, R, K, X))) -> list(fleetitem(S, Q, R, K, X)).
fleet_ready(Items, Owner, Target, Timeout, Rev) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Rev);
        false ->
            Row = al_car(Items),
            W = fleetitem_worker(Row),
            St = request_fleet_status(W, Owner, Timeout),
            Err = case (St =:= nil orelse St =:= []) of
                true -> "worker status unavailable before commit";
                false -> case (not al_truthy(reloadstatus_suspended(St))) of
                    true -> "worker lost its suspension before commit";
                    false -> case ((not (reloadstatus_version(St) =:= Target)) orelse
                        (not al_truthy(reloadstatus_canary_active(St)))) of
                        true -> "worker did not retain staged target version";
                        false -> ""
                    end
                end
            end,
            fleet_ready(
                al_cdr(Items),
                Owner,
                Target,
                Timeout,
                al_cons(make_fleetitem(W, true, fleetitem_upgrade(Row), Err), Rev)
            )
    end.

%% Ask the worker to restore its own saved entry and state, and distinguish failure from no-op.
% local
% !caps: (!io !actors !try)
% -spec request_restore(reloadsrvpid(S, Q, R, K, X), pid(), integer()) -> atom().
request_restore(Srv, Owner, Timeout) ->
    Reply = srv_rpc(Srv, fun(From) -> (Srv ! {srvrestoresnapshot, 0, From, Owner}) end, deadline_in(Timeout)),
    case (Reply =:= nil orelse Reply =:= []) of
        true -> 'restore-failed';
        false ->
            case Reply of
                {srvrestored, _, Outcome} -> Outcome;
                _ -> 'restore-failed'
            end
    end.

%% Verify restore and resume independently, and report unavailable versions explicitly as nil.
% local
% !caps: (!io !actors !try)
% -spec fleet_finish(list(fleetitem(S, Q, R, K, X)), pid(), integer(), atom(), list(fleetworkeroutcome())) -> list(fleetworkeroutcome()).
fleet_finish(Items, Owner, Timeout, Decision, Rev) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Rev);
        false ->
            Row = al_car(Items),
            W = fleetitem_worker(Row),
            Reserved = fleetitem_reserved(Row),
            Rollback = case (al_truthy(Reserved) andalso (Decision =:= aborted)) of
                true -> request_restore(W, Owner, Timeout);
                false -> 'not-requested'
            end,
            Status = reload_status(W, Timeout),
            Version = case (Status =:= nil orelse Status =:= []) of
                true -> nil;
                false -> reloadstatus_version(Status)
            end,
            Resumed = case (not al_truthy(Reserved)) of
                true -> 'not-requested';
                false -> case (Decision =:= unknown) of
                    true -> 'deferred-to-lease';
                    false -> case al_truthy(request_resume(W, Timeout, Owner, (Decision =:= committed))) of
                        true -> resumed;
                        false -> 'resume-failed'
                    end
                end
            end,
            Outcome = make_fleetworkeroutcome(Version, fleetitem_upgrade(Row), Rollback, Resumed, fleetitem_error(Row)),
            fleet_finish(al_cdr(Items), Owner, Timeout, Decision, al_cons(Outcome, Rev))
    end.

%% Count only explicit phase acknowledgements and mark unconfirmed cleanup in the report.
% local
% -spec fleet_summary(list(fleetworkeroutcome()), integer(), integer(), boolean()) -> {integer(), integer(), boolean()}.
fleet_summary(Rows, Ups, Backs, Clean) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> {values, Ups, Backs, Clean};
        false ->
            Row = al_car(Rows),
            Rb = fleetworkeroutcome_rollback(Row),
            Resume = fleetworkeroutcome_resume(Row),
            fleet_summary(
                al_cdr(Rows),
                al_wrap((Ups + case (fleetworkeroutcome_upgrade(Row) =:= upgraded) of
                    true -> 1;
                    false -> 0
                end)),
                al_wrap((Backs + case ((Rb =:= restored) orelse (Rb =:= 'already-restored')) of
                    true -> 1;
                    false -> 0
                end)),
                case al_truthy(Clean) of
                    true ->
                        ((not (Rb =:= 'restore-failed')) andalso
                            (not (Resume =:= 'resume-failed')) andalso
                            (not al_null(fleetworkeroutcome_version(Row))));
                    false -> nil
                end
            )
    end.

%% Roll out atomically or canary-first. The fleet canary protects writes through the decision;
%% once committed, individual workers do not roll back independently. Invalid requests return Err.
%% Attempted rollouts return a report in input order. Committed and completed differ if registry
%% publication succeeded but a worker's resume could not be confirmed.
% !caps: (!io !actors !try)
% -spec reload_fleet_upgrade(reloadregpid(S, Q, R, K, X), list(reloadsrvpid(S, Q, R, K, X)), atom(), X, atom(), integer(), integer(), fun((reloadsrvpid(S, Q, R, K, X)) -> result:result(boolean(), string())) | nil) -> result:result(fleetupgradereport(), string()).
reload_fleet_upgrade(Reg, Workers, Target, Extra, Strategy, TimeoutMs, CanaryMs, Probe) ->
    case (Workers =:= nil orelse Workers =:= []) of
        true -> result:err("reload-fleet-upgrade: empty worker fleet");
        false -> case (not ((Strategy =:= atomic) orelse (Strategy =:= canary))) of
            true -> result:err("reload-fleet-upgrade: unknown strategy");
            false -> case al_truthy(fleet_dup_p(Workers)) of
                true -> result:err("reload-fleet-upgrade: duplicate worker pid");
                false -> Owner = spawn(fun() -> al_apply(fun() -> 'fleet-token' end, nil) end),
                Timeout = case (TimeoutMs =< 0) of
                    true -> 5000;
                    false -> bounded_ms(TimeoutMs, 5000)
                end,
                LeaseMs = bounded_ms((30000 + ((8 + (10 * al_len(Workers))) * Timeout)), 86400000),
                Canary = (Strategy =:= canary),
                Old = reload_current_version(Reg),
                Reserved = fleet_reserve(Workers, Owner, Timeout, LeaseMs, Canary, nil, nil),
                Migrated = case (fleet_first_error(Reserved) =:= "") of
                    true -> fleet_migrate(Reserved, Owner, Target, Extra, Timeout, LeaseMs, CanaryMs, Canary, Probe, nil);
                    false -> Reserved
                end,
                Ready = case (fleet_first_error(Migrated) =:= "") of
                    true -> fleet_ready(Migrated, Owner, Target, Timeout, nil);
                    false -> Migrated
                end,
                Reason = fleet_first_error(Ready),
                Decision = case (Reason =:= "") of
                    true -> reg_commit_fleet(Reg, Owner, Target, Timeout);
                    false -> aborted
                end,
                Committed = (Decision =:= committed),
                Rows = fleet_finish(Ready, Owner, Timeout, Decision, nil),
                {values, Up, Back, Clean} = fleet_summary(Rows, 0, 0, true),
                Err = case (not (Reason =:= "")) of
                    true -> Reason;
                    false -> case (Decision =:= unknown) of
                        true -> "registry decision unconfirmed; cleanup deferred to lease";
                        false -> case (not al_truthy(Committed)) of
                            true -> "registry rejected commit";
                            false -> case (not al_truthy(Clean)) of
                                true -> "worker cleanup unconfirmed";
                                false -> ""
                            end
                        end
                    end
                end,
                case (al_truthy(Committed) andalso al_truthy(Clean)) of
                    true -> acr_otp:gen_cast(Reg, {regforgetfleet, Owner});
                    false -> nil
                end,
                reg_record_audit(
                    Reg,
                    case al_truthy(Committed) of
                        true -> 'fleet-upgrade';
                        false -> 'fleet-abort'
                    end,
                    Old,
                    Target,
                    case al_truthy(Committed) of
                        true -> ok;
                        false -> aborted
                    end,
                    (Err ++ "; restored=" ++ al_str(Back))
                ),
                result:ok(
                    make_fleetupgradereport(
                        Strategy,
                        Target,
                        Up,
                        Back,
                        Committed,
                        case al_truthy(Committed) of true -> Clean; false -> nil end,
                        Err,
                        Rows
                    )
                )
            end
        end
    end.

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

