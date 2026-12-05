% [Alien pure view (erlang) | 48 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_macho_pack_ver/3, xa_macho_align_up/2, xa_macho_platform_id/1, xa_macho_default_minos/1, xa_macho_sec_ord/1, xa_macho_sec_base/3, xa_macho_push_u8/2, xa_macho_push_u16/2, xa_macho_push_u32/2, xa_macho_push_u64/2, xa_macho_push_zeros/2, xa_macho_push_str_loop/4, xa_macho_push_fixed_str/3, xa_macho_vec_to_list_loop/4, xa_macho_str_to_list_loop/4, xa_macho_norm_bytes_list/1, xa_macho_close_blk/2, xa_macho_join_done/1, xa_macho_blist_str_loop/4, xa_macho_bytes_str/1, xa_macho_zeros_str/1, xa_macho_u64_str/1, xa_macho_data_str_loop/6, xa_macho_list_drop/2, xa_macho_dedup_strs_loop/3, xa_macho_merge_strs/3, xa_macho_merge_str_runs/2, xa_macho_wrap_runs/2, xa_macho_sort_str_runs/1, xa_macho_sort_dedup_strs/1, xa_macho_merge_relocs/3, xa_macho_merge_reloc_runs/2, xa_macho_sort_reloc_runs/1, xa_macho_sort_relocs_desc/1, xa_macho_sec_size/2, xa_macho_build_locals/7, xa_macho_build_globals/7, xa_macho_build_exts/5, xa_macho_reloc_word1/5, xa_macho_chk_addend24/2, xa_macho_resolve_target/4, xa_macho_encode_trelocs/5, xa_macho_encode_drelocs/6, xa_macho_build_strtab/4, xa_macho_push_sect64/10, xa_macho_relocs_str_loop/4, xa_macho_nlists_str_loop/4, xa_obj_macho_emit/1]).

%% Pack a major.minor.patch Apple version tuple into LC_BUILD_VERSION u32 format.
xa_macho_pack_ver(Major, Minor, Patch) ->
    (al_wrap(((Major band 65535) bsl 16)) bor (al_wrap(((Minor band 255) bsl 8)) bor (Patch band 255))).

%% Align a non-negative byte offset up to a power-of-two boundary.
xa_macho_align_up(N, Align) ->
    Rem = (N band al_wrap((Align - 1))),
    case (Rem =:= 0) of
        true -> N;
        false -> al_wrap((N + al_wrap((Align - Rem))))
    end.

%% Map an Apple OS string ("darwin", "ios", "ios-sim") to its Mach-O LC_BUILD_VERSION platform id.
xa_macho_platform_id(Os) ->
    case (Os =:= "darwin") of
        true -> 1;
        false -> case (Os =:= "ios") of
            true -> 2;
            false -> case (Os =:= "ios-sim") of
                true -> 7;
                false -> error(("xa-obj-macho-emit: unsupported Apple OS: " ++ al_str(Os)))
            end
        end
    end.

%% Return the default LC_BUILD_VERSION minos value for an Apple OS (14.0.0 macOS, 17.0.0 iOS/iOS-sim).
xa_macho_default_minos(Os) ->
    case (Os =:= "darwin") of
        true -> xa_macho_pack_ver(14, 0, 0);
        false -> xa_macho_pack_ver(17, 0, 0)
    end.

%% Map an ObjBundle section symbol (text, data, bss) to its 1-based Mach-O section ordinal.
xa_macho_sec_ord(Sec) ->
    case (Sec =:= text) of
        true -> 1;
        false -> case (Sec =:= data) of
            true -> 2;
            false -> case (Sec =:= bss) of
                true -> 3;
                false -> error(("xa-obj-macho-emit: invalid section: " ++ al_str(Sec)))
            end
        end
    end.

%% Return the segment-relative virtual address base of a 1-based Mach-O section ordinal.
xa_macho_sec_base(Ord, DataAddr, BssAddr) ->
    case (Ord =:= 1) of
        true -> 0;
        false -> case (Ord =:= 2) of
            true -> DataAddr;
            false -> case (Ord =:= 3) of
                true -> BssAddr;
                false -> error(("xa-obj-macho-emit: invalid section ordinal: " ++ al_str(Ord)))
            end
        end
    end.

%% Push a single unsigned byte onto a reversed byte accumulator.
xa_macho_push_u8(V, Acc) ->
    al_cons((V band 255), Acc).

%% Push a 16-bit little-endian integer onto a reversed byte accumulator.
xa_macho_push_u16(V, Acc) ->
    [((V bsr 8) band 255) | al_cons((V band 255), Acc)].

%% Push a 32-bit little-endian integer onto a reversed byte accumulator.
xa_macho_push_u32(V, Acc) ->
    [((V bsr 24) band 255) | [((V bsr 16) band 255) | [((V bsr 8) band 255) | al_cons((V band 255), Acc)]]].

%% Push a 64-bit little-endian integer onto a reversed byte accumulator (handles negative values via two's complement).
xa_macho_push_u64(V, Acc) ->
    Lo = (V band 4294967295),
    Hi = ((V bsr 32) band 4294967295),
    xa_macho_push_u32(Hi, xa_macho_push_u32(Lo, Acc)).

%% Push `cnt` zero bytes onto a reversed byte accumulator.
xa_macho_push_zeros(Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> Acc;
        false -> xa_macho_push_zeros(al_wrap((Cnt - 1)), al_cons(0, Acc))
    end.

%% Push ASCII characters of string `s` onto a reversed byte accumulator starting at index `i`.
xa_macho_push_str_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xa_macho_push_str_loop(S, al_wrap((I + 1)), N, al_cons((al_at(S, I) band 255), Acc))
    end.

%% Push a fixed-width NUL-padded ASCII field (e.g. 16-byte segname/sectname) onto a reversed byte accumulator.
xa_macho_push_fixed_str(S, Width, Acc) ->
    N = al_len(S),
    Take = case (N > Width) of
        true -> Width;
        false -> N
    end,
    A1 = xa_macho_push_str_loop(S, 0, Take, Acc),
    xa_macho_push_zeros(al_wrap((Width - Take)), A1).

%% Convert a vector of byte integers into a plain list of byte integers.
xa_macho_vec_to_list_loop(V, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_macho_vec_to_list_loop(V, al_wrap((I + 1)), N, al_cons((al_at(V, I) band 255), Acc))
    end.

%% Convert a byte string into a plain list of byte integers.
xa_macho_str_to_list_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_macho_str_to_list_loop(S, al_wrap((I + 1)), N, al_cons((al_at(S, I) band 255), Acc))
    end.

%% Normalize raw section bytes (list of ints, vector of ints, or string) into a list of byte integers.
xa_macho_norm_bytes_list(Bs) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> nil;
        false -> case is_list(Bs) of
            true -> xa_macho_str_to_list_loop(Bs, 0, al_len(Bs), nil);
            false -> case (is_tuple(Bs) andalso element(1, Bs) =:= al_vec) of
                true -> xa_macho_vec_to_list_loop(Bs, 0, al_len(Bs), nil);
                false -> case (is_list(Bs) andalso Bs =/= []) of
                    true -> Bs;
                    false -> error("xa-obj-macho-emit: section bytes must be list, vec, or string")
                end
            end
        end
    end.

%% Close a reversed block of small byte strings into one string pushed onto the reversed done list (no-op when empty).
xa_macho_close_blk(Blk, Done) ->
    case (Blk =:= nil orelse Blk =:= []) of
        true -> Done;
        false -> al_cons(bytes_concat(lists:reverse(Blk)), Done)
    end.

%% Join a reversed list of finished chunk strings into one flat string ("" when empty).
xa_macho_join_done(Done) ->
    case (Done =:= nil orelse Done =:= []) of
        true -> "";
        false -> bytes_concat(lists:reverse(Done))
    end.

%% Convert a byte-integer list into a flat string, packing 4 bytes per chunk and closing a 4 KiB block every 1024 chunks
%% so the transient garbage stays bounded and only flat strings stay live (avoids OOM on multi-MB sections).
xa_macho_blist_str_loop(Bs, Blk, Nblk, Done) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> xa_macho_join_done(xa_macho_close_blk(Blk, Done));
        false -> case (Nblk >= 1024) of
            true -> xa_macho_blist_str_loop(Bs, nil, 0, xa_macho_close_blk(Blk, Done));
            false -> case ((not al_null(al_cdr(Bs))) andalso
                (not al_null(al_cdr(al_cdr(Bs)))) andalso
                (not al_null(al_cdr(al_cdr(al_cdr(Bs)))))) of
                true -> W = ((al_car(Bs) band 255) bor (al_wrap(((al_car(al_cdr(Bs)) band 255) bsl 8)) bor (al_wrap(((al_car(al_cdr(al_cdr(Bs))) band 255) bsl 16)) bor al_wrap(((al_car(al_cdr(al_cdr(al_cdr(Bs)))) band 255) bsl 24))))),
                xa_macho_blist_str_loop(
                    al_cdr(al_cdr(al_cdr(al_cdr(Bs)))),
                    al_cons(bytes_u32(W), Blk),
                    al_wrap((Nblk + 1)),
                    Done
                );
                false -> xa_macho_blist_str_loop(
                    al_cdr(Bs),
                    al_cons(bytes_byte((al_car(Bs) band 255)), Blk),
                    al_wrap((Nblk + 1)),
                    Done
                )
            end
        end
    end.

%% Convert raw section bytes (list of ints, vector of ints, or string) into a flat string.
xa_macho_bytes_str(Bs) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> "";
        false -> case is_list(Bs) of
            true -> Bs;
            false -> case (is_tuple(Bs) andalso element(1, Bs) =:= al_vec) of
                true -> xa_macho_blist_str_loop(xa_macho_vec_to_list_loop(Bs, 0, al_len(Bs), nil), nil, 0, nil);
                false -> case (is_list(Bs) andalso Bs =/= []) of
                    true -> xa_macho_blist_str_loop(Bs, nil, 0, nil);
                    false -> error("xa-obj-macho-emit: section bytes must be list, vec, or string")
                end
            end
        end
    end.

%% Return a string of n zero bytes (n is a small alignment pad).
xa_macho_zeros_str(N) ->
    xa_macho_blist_str_loop(xa_macho_push_zeros(N, nil), nil, 0, nil).

%% Return the 8-byte little-endian encoding of a 64-bit value (two's complement for negative addends).
xa_macho_u64_str(V) ->
    bytes_concat([bytes_u32((V band 4294967295)), bytes_u32(((V bsr 32) band 4294967295))]).

%% Convert __data bytes into a flat string, writing each ascending (off . addend) relocation patch as an 8-byte
%% little-endian addend over the original bytes. Overlapping data relocations fail closed.
xa_macho_data_str_loop(Bs, Idx, Pats, Blk, Nblk, Done) ->
    case ((not (Pats =:= nil orelse Pats =:= [])) andalso (al_car(al_car(Pats)) < Idx)) of
        true -> error(("xa-obj-macho-emit: overlapping .data relocations at offset " ++ al_str(al_car(al_car(Pats)))));
        false -> case (Bs =:= nil orelse Bs =:= []) of
            true -> xa_macho_join_done(xa_macho_close_blk(Blk, Done));
            false -> case (Nblk >= 1024) of
                true -> xa_macho_data_str_loop(Bs, Idx, Pats, nil, 0, xa_macho_close_blk(Blk, Done));
                false -> case ((not (Pats =:= nil orelse Pats =:= [])) andalso (al_car(al_car(Pats)) =:= Idx)) of
                    true -> xa_macho_data_str_loop(
                        xa_macho_list_drop(Bs, 8),
                        al_wrap((Idx + 8)),
                        al_cdr(Pats),
                        al_cons(xa_macho_u64_str(al_cdr(al_car(Pats))), Blk),
                        al_wrap((Nblk + 1)),
                        Done
                    );
                    false -> case (((Pats =:= nil orelse Pats =:= []) orelse (al_car(al_car(Pats)) >= al_wrap((Idx + 4)))) andalso
                        (not al_null(al_cdr(Bs))) andalso
                        (not al_null(al_cdr(al_cdr(Bs)))) andalso
                        (not al_null(al_cdr(al_cdr(al_cdr(Bs)))))) of
                        true -> W = ((al_car(Bs) band 255) bor (al_wrap(((al_car(al_cdr(Bs)) band 255) bsl 8)) bor (al_wrap(((al_car(al_cdr(al_cdr(Bs))) band 255) bsl 16)) bor al_wrap(((al_car(al_cdr(al_cdr(al_cdr(Bs)))) band 255) bsl 24))))),
                        xa_macho_data_str_loop(
                            al_cdr(al_cdr(al_cdr(al_cdr(Bs)))),
                            al_wrap((Idx + 4)),
                            Pats,
                            al_cons(bytes_u32(W), Blk),
                            al_wrap((Nblk + 1)),
                            Done
                        );
                        false -> xa_macho_data_str_loop(
                            al_cdr(Bs),
                            al_wrap((Idx + 1)),
                            Pats,
                            al_cons(bytes_byte((al_car(Bs) band 255)), Blk),
                            al_wrap((Nblk + 1)),
                            Done
                        )
                    end
                end
            end
        end
    end.

%% Drop the first n elements of a list (fewer when the list is shorter).
xa_macho_list_drop(Xs, N) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (N =< 0)) of
        true -> Xs;
        false -> xa_macho_list_drop(al_cdr(Xs), al_wrap((N - 1)))
    end.

%% Deduplicate and sort a list of strings in ascending lexicographic order (insertion/merge helper).
xa_macho_dedup_strs_loop(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Xs),
            case maps:is_key(S, Seen) of
                true -> xa_macho_dedup_strs_loop(al_cdr(Xs), Seen, Acc);
                false -> xa_macho_dedup_strs_loop(al_cdr(Xs), al_put(Seen, S, true), al_cons(S, Acc))
            end
    end.

%% Merge two sorted string lists in ascending order.
xa_macho_merge_strs(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_append_fast(lists:reverse(Acc), B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_append_fast(lists:reverse(Acc), A);
            false -> case (xa_str_cmp(al_car(A), al_car(B)) =< 0) of
                true -> xa_macho_merge_strs(al_cdr(A), B, al_cons(al_car(A), Acc));
                false -> xa_macho_merge_strs(A, al_cdr(B), al_cons(al_car(B), Acc))
            end
        end
    end.

%% Pairwise bottom-up merge pass over a list of sorted string runs.
xa_macho_merge_str_runs(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse(al_cons(al_car(Runs), Acc));
            false -> xa_macho_merge_str_runs(
                al_cdr(al_cdr(Runs)),
                al_cons(xa_macho_merge_strs(al_car(Runs), al_car(al_cdr(Runs)), nil), Acc)
            )
        end
    end.

%% Wrap each element in a singleton run for bottom-up merge sort.
xa_macho_wrap_runs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_macho_wrap_runs(al_cdr(Xs), al_cons([al_car(Xs)], Acc))
    end.

%% Bottom-up merge-sort driver for string runs.
xa_macho_sort_str_runs(Runs) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xa_macho_sort_str_runs(xa_macho_merge_str_runs(Runs, nil))
        end
    end.

%% Sort and deduplicate a list of symbol name strings deterministically.
xa_macho_sort_dedup_strs(Xs) ->
    xa_macho_sort_str_runs(xa_macho_wrap_runs(xa_macho_dedup_strs_loop(Xs, #{}, nil), nil)).

%% Compare two Mach-O relocation pairs (addr . word1) for strict descending r_address order.
%% When addresses match, preserve original relative order (so ADDEND precedes PAGE21/PAGEOFF12).
xa_macho_merge_relocs(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_append_fast(lists:reverse(Acc), B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_append_fast(lists:reverse(Acc), A);
            false -> case (al_car(al_car(A)) >= al_car(al_car(B))) of
                true -> xa_macho_merge_relocs(al_cdr(A), B, al_cons(al_car(A), Acc));
                false -> xa_macho_merge_relocs(A, al_cdr(B), al_cons(al_car(B), Acc))
            end
        end
    end.

%% Pairwise bottom-up merge pass over sorted relocation runs.
xa_macho_merge_reloc_runs(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse(al_cons(al_car(Runs), Acc));
            false -> xa_macho_merge_reloc_runs(
                al_cdr(al_cdr(Runs)),
                al_cons(xa_macho_merge_relocs(al_car(Runs), al_car(al_cdr(Runs)), nil), Acc)
            )
        end
    end.

%% Bottom-up merge-sort driver for relocation runs.
xa_macho_sort_reloc_runs(Runs) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xa_macho_sort_reloc_runs(xa_macho_merge_reloc_runs(Runs, nil))
        end
    end.

%% Sort relocation entries (list of (r_address . r_word1)) in descending r_address order,
%% preserving ADDEND-before-target ordering at identical r_address.
xa_macho_sort_relocs_desc(Rels) ->
    xa_macho_sort_reloc_runs(xa_macho_wrap_runs(Rels, nil)).

%% Return the byte size of the Mach-O section identified by ordinal (1=.text, 2=.data, 3=.bss).
xa_macho_sec_size(Ord, SecSzs) ->
    case (Ord =:= 1) of
        true -> al_nth(0, SecSzs);
        false -> case (Ord =:= 2) of
            true -> al_nth(1, SecSzs);
            false -> al_nth(2, SecSzs)
        end
    end.

%% Build local N_SECT symbol entries and a name -> (sym-idx sec-ord off) lookup map from ObjBundle.local-defs.
xa_macho_build_locals(Locals, Idx, DataAddr, BssAddr, SecSzs, LocMap, SymsAcc) ->
    case (Locals =:= nil orelse Locals =:= []) of
        true -> [Idx, LocMap, lists:reverse(SymsAcc)];
        false ->
            D = al_car(Locals),
            Nm = xa_obj_sym_name(D),
            Sec = xa_obj_sym_sec(D),
            Off = xa_obj_sym_off(D),
            Ord = xa_macho_sec_ord(Sec),
            SecSz = xa_macho_sec_size(Ord, SecSzs),
            Val = al_wrap((xa_macho_sec_base(Ord, DataAddr, BssAddr) + Off)),
            Mname = ("l_xa_" ++ al_str(Idx)),
            case ((Off < 0) orelse (Off > SecSz)) of
                true -> error(("xa-obj-macho-emit: local symbol offset out of bounds: " ++ al_str(Nm)));
                false -> case maps:is_key(Nm, LocMap) of
                    true -> error(("xa-obj-macho-emit: duplicate local symbol: " ++ al_str(Nm)));
                    false -> xa_macho_build_locals(
                        al_cdr(Locals),
                        al_wrap((Idx + 1)),
                        DataAddr,
                        BssAddr,
                        SecSzs,
                        al_put(LocMap, Nm, [Idx, Ord, Off]),
                        al_cons([Mname, 14, Ord, Val], SymsAcc)
                    )
                end
            end
    end.

%% Build external defined N_SECT|N_EXT symbol entries (with leading '_') and reject duplicate global symbols.
xa_macho_build_globals(Globals, Idx, DataAddr, BssAddr, SecSzs, GlobSeen, SymsAcc) ->
    case (Globals =:= nil orelse Globals =:= []) of
        true -> [Idx, GlobSeen, lists:reverse(SymsAcc)];
        false ->
            D = al_car(Globals),
            Nm = xa_obj_sym_name(D),
            Sec = xa_obj_sym_sec(D),
            Off = xa_obj_sym_off(D),
            Ord = xa_macho_sec_ord(Sec),
            SecSz = xa_macho_sec_size(Ord, SecSzs),
            Val = al_wrap((xa_macho_sec_base(Ord, DataAddr, BssAddr) + Off)),
            Mname = ("_" ++ Nm),
            case ((Off < 0) orelse (Off > SecSz)) of
                true -> error(("xa-obj-macho-emit: global symbol offset out of bounds: " ++ al_str(Nm)));
                false -> case maps:is_key(Nm, GlobSeen) of
                    true -> error(("xa-obj-macho-emit: duplicate global symbol: " ++ al_str(Nm)));
                    false -> xa_macho_build_globals(
                        al_cdr(Globals),
                        al_wrap((Idx + 1)),
                        DataAddr,
                        BssAddr,
                        SecSzs,
                        al_put(GlobSeen, Nm, Idx),
                        al_cons([Mname, 15, Ord, Val], SymsAcc)
                    )
                end
            end
    end.

%% Build undefined external N_UNDF|N_EXT symbol entries (with leading '_') and name -> sym-idx map.
xa_macho_build_exts(Exts, Idx, GlobSeen, ExtMap, SymsAcc) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> [Idx, ExtMap, lists:reverse(SymsAcc)];
        false ->
            Nm = al_car(Exts),
            Mname = ("_" ++ Nm),
            case maps:is_key(Nm, GlobSeen) of
                true -> error(("xa-obj-macho-emit: external symbol collides with defined global: " ++ al_str(Nm)));
                false ->
                    xa_macho_build_exts(
                        al_cdr(Exts),
                        al_wrap((Idx + 1)),
                        GlobSeen,
                        al_put(ExtMap, Nm, Idx),
                        al_cons([Mname, 1, 0, 0], SymsAcc)
                    )
            end
    end.

%% Pack the second 32-bit word of a Mach-O relocation_info entry.
xa_macho_reloc_word1(Symnum, Pcrel, Rlen, Ext, Rtype) ->
    ((Symnum band 16777215) bor (al_wrap(((Pcrel band 1) bsl 24)) bor (al_wrap(((Rlen band 3) bsl 25)) bor (al_wrap(((Ext band 1) bsl 27)) bor al_wrap(((Rtype band 15) bsl 28)))))).

%% Validate that a signed addend fits in ARM64_RELOC_ADDEND's 24-bit signed field [-8388608, 8388607].
xa_macho_chk_addend24(Addend, SymName) ->
    case ((Addend >= -8388608) andalso (Addend =< 8388607)) of
        true -> (Addend band 16777215);
        false -> error(("xa-obj-macho-emit: ARM64_RELOC_ADDEND out of 24-bit signed range (" ++ al_str(Addend) ++ ") for symbol " ++ al_str(SymName)))
    end.

%% Resolve a relocation target (sym-kind, sym-name) to (sym-idx . base-off), failing closed if missing.
xa_macho_resolve_target(Skind, Sname, LocMap, ExtMap) ->
    case (Skind =:= ext) of
        true -> Eidx = maps:get(Sname, ExtMap, nil),
        case (Eidx =:= nil orelse Eidx =:= []) of
            true -> error(("xa-obj-macho-emit: missing external symbol in ext-syms: " ++ al_str(Sname)));
            false -> al_cons(Eidx, 0)
        end;
        false -> case ((Skind =:= text) orelse (Skind =:= data) orelse (Skind =:= bss)) of
            true -> Linfo = maps:get(Sname, LocMap, nil),
            case (Linfo =:= nil orelse Linfo =:= []) of
                true -> error(("xa-obj-macho-emit: internal reloc target missing from local-defs: " ++ al_str(Sname)));
                false ->
                    WantOrd = xa_macho_sec_ord(Skind),
                    case (not (al_nth(1, Linfo) =:= WantOrd)) of
                        true -> error(("xa-obj-macho-emit: local symbol section mismatch for " ++ al_str(Sname)));
                        false -> al_cons(al_nth(0, Linfo), al_nth(2, Linfo))
                    end
            end;
            false -> error(("xa-obj-macho-emit: invalid relocation sym-kind: " ++ al_str(Skind)))
        end
    end.

%% Encode all .text relocations into Mach-O relocation_info pairs, validating ranges and alignments.
xa_macho_encode_trelocs(Trelocs, TextSz, LocMap, ExtMap, Acc) ->
    case (Trelocs =:= nil orelse Trelocs =:= []) of
        true -> xa_macho_sort_relocs_desc(lists:reverse(Acc));
        false ->
            R = al_car(Trelocs),
            Off = xa_obj_tr_off(R),
            Kind = xa_obj_tr_kind(R),
            Skind = xa_obj_tr_skind(R),
            Sname = xa_obj_tr_sname(R),
            Addend = xa_obj_tr_addend(R),
            case ((Off < 0) orelse ((Off + 4) > TextSz) orelse (not ((Off band 3) =:= 0))) of
                true -> error(("xa-obj-macho-emit: invalid .text reloc offset " ++ al_str(Off) ++ " for " ++ al_str(Sname)));
                false ->
                    Tgt = xa_macho_resolve_target(Skind, Sname, LocMap, ExtMap),
                    Sidx = al_car(Tgt),
                    BaseOff = al_cdr(Tgt),
                    case ((Kind =:= 'a64-call26') orelse (Kind =:= 'a64-jump26')) of
                        true -> case (not (Addend =:= 0)) of
                            true -> error(("xa-obj-macho-emit: non-zero addend on branch26 for " ++ al_str(Sname)));
                            false ->
                                W1 = xa_macho_reloc_word1(Sidx, 1, 2, 1, 2),
                                xa_macho_encode_trelocs(al_cdr(Trelocs), TextSz, LocMap, ExtMap, al_cons(al_cons(Off, W1), Acc))
                        end;
                        false -> case (Kind =:= 'a64-adrp') of
                            true -> WPg = xa_macho_reloc_word1(Sidx, 1, 2, 1, 3),
                            Acc1 = case (Addend =:= 0) of
                                true -> Acc;
                                false ->
                                    A24 = xa_macho_chk_addend24(Addend, Sname),
                                    al_cons(al_cons(Off, xa_macho_reloc_word1(A24, 0, 2, 0, 10)), Acc)
                            end,
                            xa_macho_encode_trelocs(al_cdr(Trelocs), TextSz, LocMap, ExtMap, al_cons(al_cons(Off, WPg), Acc1));
                            false -> case ((Kind =:= 'a64-add-lo12') orelse
                                (Kind =:= 'a64-ldst64-lo12') orelse
                                (Kind =:= 'a64-ldst32-lo12') orelse
                                (Kind =:= 'a64-ldst16-lo12') orelse
                                (Kind =:= 'a64-ldst8-lo12')) of
                                true -> EffOff = (BaseOff + Addend),
                                _Al = case (Kind =:= 'a64-ldst64-lo12') of
                                    true -> case ((EffOff band 7) =:= 0) of
                                        true -> true;
                                        false -> error(("xa-obj-macho-emit: unaligned ldst64-lo12 for " ++ al_str(Sname)))
                                    end;
                                    false -> case (Kind =:= 'a64-ldst32-lo12') of
                                        true -> case ((EffOff band 3) =:= 0) of
                                            true -> true;
                                            false -> error(("xa-obj-macho-emit: unaligned ldst32-lo12 for " ++ al_str(Sname)))
                                        end;
                                        false -> case (Kind =:= 'a64-ldst16-lo12') of
                                            true -> case ((EffOff band 1) =:= 0) of
                                                true -> true;
                                                false -> error(("xa-obj-macho-emit: unaligned ldst16-lo12 for " ++ al_str(Sname)))
                                            end;
                                            false -> true
                                        end
                                    end
                                end,
                                WLo = xa_macho_reloc_word1(Sidx, 0, 2, 1, 4),
                                Acc1_1 = case (Addend =:= 0) of
                                    true -> Acc;
                                    false ->
                                        A24_1 = xa_macho_chk_addend24(Addend, Sname),
                                        al_cons(al_cons(Off, xa_macho_reloc_word1(A24_1, 0, 2, 0, 10)), Acc)
                                end,
                                xa_macho_encode_trelocs(al_cdr(Trelocs), TextSz, LocMap, ExtMap, al_cons(al_cons(Off, WLo), Acc1_1));
                                false -> error(("xa-obj-macho-emit: unsupported AArch64 text reloc kind: " ++ al_str(Kind)))
                            end
                        end
                    end
            end
    end.

%% Encode all .data 64-bit pointer relocations into ARM64_RELOC_UNSIGNED pairs and collect (off . addend) patches;
%% returns (ascending-patches . descending-relocs).
xa_macho_encode_drelocs(Drelocs, DataSz, LocMap, ExtMap, Pm, Acc) ->
    case (Drelocs =:= nil orelse Drelocs =:= []) of
        true -> al_cons(lists:reverse(xa_macho_sort_relocs_desc(lists:reverse(Pm))), xa_macho_sort_relocs_desc(lists:reverse(Acc)));
        false ->
            R = al_car(Drelocs),
            Off = xa_obj_dr_off(R),
            Skind = xa_obj_dr_skind(R),
            Sname = xa_obj_dr_sname(R),
            Addend = xa_obj_dr_addend(R),
            case ((Off < 0) orelse ((Off + 8) > DataSz)) of
                true -> error(("xa-obj-macho-emit: invalid .data reloc offset " ++ al_str(Off) ++ " for " ++ al_str(Sname)));
                false ->
                    Tgt = xa_macho_resolve_target(Skind, Sname, LocMap, ExtMap),
                    Sidx = al_car(Tgt),
                    Pm1 = al_cons(al_cons(Off, Addend), Pm),
                    W1 = xa_macho_reloc_word1(Sidx, 0, 3, 1, 0),
                    xa_macho_encode_drelocs(
                        al_cdr(Drelocs),
                        DataSz,
                        LocMap,
                        ExtMap,
                        Pm1,
                        al_cons(al_cons(Off, W1), Acc)
                    )
            end
    end.

%% Build the NUL-terminated string table and assign n_strx offsets to each symbol record (name n_type n_sect n_value).
%% str-acc is a reversed list of chunk strings; returns (size flat-string nlists).
xa_macho_build_strtab(Syms, CurOff, StrAcc, NlistAcc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true ->
            Pad = al_wrap((xa_macho_align_up(CurOff, 8) - CurOff)),
            StrAcc2 = al_cons(xa_macho_zeros_str(Pad), StrAcc),
            [al_wrap((CurOff + Pad)), bytes_concat(lists:reverse(StrAcc2)), lists:reverse(NlistAcc)];
        false ->
            S = al_car(Syms),
            Nm = al_nth(0, S),
            Nty = al_nth(1, S),
            Nsec = al_nth(2, S),
            Nval = al_nth(3, S),
            Slen = al_wrap((al_len(Nm) + 1)),
            StrAcc1 = [bytes_byte(0) | al_cons(Nm, StrAcc)],
            xa_macho_build_strtab(
                al_cdr(Syms),
                al_wrap((CurOff + Slen)),
                StrAcc1,
                al_cons([CurOff, Nty, Nsec, Nval], NlistAcc)
            )
    end.

%% Push an 80-byte Mach-O section_64 header onto the reversed byte accumulator.
xa_macho_push_sect64(Sectname, Segname, Addr, Sz, Off, Align, Reloff, Nreloc, Flags, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_macho_push_fixed_str(Sectname, 16, _Th1),
    _Th3 = xa_macho_push_fixed_str(Segname, 16, _Th2),
    _Th4 = xa_macho_push_u64(Addr, _Th3),
    _Th5 = xa_macho_push_u64(Sz, _Th4),
    _Th6 = xa_macho_push_u32(Off, _Th5),
    _Th7 = xa_macho_push_u32(Align, _Th6),
    _Th8 = xa_macho_push_u32(Reloff, _Th7),
    _Th9 = xa_macho_push_u32(Nreloc, _Th8),
    _Th10 = xa_macho_push_u32(Flags, _Th9),
    _Th11 = xa_macho_push_u32(0, _Th10),
    _Th12 = xa_macho_push_u32(0, _Th11),
    xa_macho_push_u32(0, _Th12).

%% Encode Mach-O relocation_info (r_address . r_word1) pairs as a flat string in bounded 512-entry blocks.
xa_macho_relocs_str_loop(Rels, Blk, Nblk, Done) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> xa_macho_join_done(xa_macho_close_blk(Blk, Done));
        false -> case (Nblk >= 512) of
            true -> xa_macho_relocs_str_loop(Rels, nil, 0, xa_macho_close_blk(Blk, Done));
            false -> R = al_car(Rels),
            xa_macho_relocs_str_loop(
                al_cdr(Rels),
                [bytes_u32((al_cdr(R) band 4294967295)) | al_cons(bytes_u32((al_car(R) band 4294967295)), Blk)],
                al_wrap((Nblk + 1)),
                Done
            )
        end
    end.

%% Encode nlist_64 records (n_strx n_type n_sect n_value) as a flat string in bounded 512-entry blocks.
xa_macho_nlists_str_loop(Nlists, Blk, Nblk, Done) ->
    case (Nlists =:= nil orelse Nlists =:= []) of
        true -> xa_macho_join_done(xa_macho_close_blk(Blk, Done));
        false -> case (Nblk >= 512) of
            true -> xa_macho_nlists_str_loop(Nlists, nil, 0, xa_macho_close_blk(Blk, Done));
            false -> Nl = al_car(Nlists),
            xa_macho_nlists_str_loop(
                al_cdr(Nlists),
                [xa_macho_u64_str(al_nth(3, Nl)) | [bytes_byte(0) | [bytes_byte(0) | [bytes_byte((al_nth(2, Nl) band 255)) | [bytes_byte((al_nth(1, Nl) band 255)) | al_cons(bytes_u32((al_nth(0, Nl) band 4294967295)), Blk)]]]]],
                al_wrap((Nblk + 1)),
                Done
            )
        end
    end.

%% Emit a standard Mach-O 64-bit ARM64 relocatable object (MH_OBJECT) from an ObjBundle as one flat byte string
%% (sections are packed into bounded string blocks, never one cons cell per output byte).
xa_obj_macho_emit(Bundle) ->
    Arch = xa_obj_b_arch(Bundle),
    Os = xa_obj_b_os(Bundle),
    _ChkArch = case (Arch =:= "aarch64") of
        true -> true;
        false -> error(("xa-obj-macho-emit: unsupported arch: " ++ al_str(Arch)))
    end,
    Plat = xa_macho_platform_id(Os),
    Minos0 = xa_obj_b_minos(Bundle),
    Minos = case (is_number(Minos0) andalso (Minos0 > 0)) of
        true -> Minos0;
        false -> xa_macho_default_minos(Os)
    end,
    Sdk0 = xa_obj_b_sdk(Bundle),
    Sdk = case (is_number(Sdk0) andalso (Sdk0 > 0)) of
        true -> Sdk0;
        false -> 0
    end,
    TextStr = xa_macho_bytes_str(xa_obj_b_text(Bundle)),
    DataBs = xa_macho_norm_bytes_list(xa_obj_b_data(Bundle)),
    TextSz = al_len(TextStr),
    DataSz = xa_list_len(DataBs),
    BssSz = begin
        B = xa_obj_b_bss(Bundle),
        case (is_number(B) andalso (B > 0)) of
            true -> B;
            false -> 0
        end
    end,
    Fileoff = 480,
    DataAddr = xa_macho_align_up(TextSz, 16),
    TextPad = al_wrap((DataAddr - TextSz)),
    DataOff = al_wrap((Fileoff + DataAddr)),
    BssAddr = xa_macho_align_up(al_wrap((DataAddr + DataSz)), 16),
    Vmsize = al_wrap((BssAddr + BssSz)),
    Filesize = al_wrap((al_wrap((DataOff + DataSz)) - Fileoff)),
    SecSzs = [TextSz, DataSz, BssSz],
    LocRes = xa_macho_build_locals(xa_obj_b_locals(Bundle), 0, DataAddr, BssAddr, SecSzs, #{}, nil),
    NLoc = al_nth(0, LocRes),
    LocMap = al_nth(1, LocRes),
    LocSyms = al_nth(2, LocRes),
    GlobRes = xa_macho_build_globals(xa_obj_b_globals(Bundle), NLoc, DataAddr, BssAddr, SecSzs, #{}, nil),
    AfterGlob = al_nth(0, GlobRes),
    GlobSeen = al_nth(1, GlobRes),
    NExtdef = al_wrap((AfterGlob - NLoc)),
    GlobSyms = al_nth(2, GlobRes),
    ExtsSorted = xa_macho_sort_dedup_strs(xa_obj_b_exts(Bundle)),
    ExtRes = xa_macho_build_exts(ExtsSorted, AfterGlob, GlobSeen, #{}, nil),
    Nsyms = al_nth(0, ExtRes),
    ExtMap = al_nth(1, ExtRes),
    ExtSyms = al_nth(2, ExtRes),
    NUndef = al_wrap((Nsyms - AfterGlob)),
    AllSyms = xa_append_fast(LocSyms, xa_append_fast(GlobSyms, ExtSyms)),
    TrelEnc = xa_macho_encode_trelocs(xa_obj_b_trelocs(Bundle), TextSz, LocMap, ExtMap, nil),
    DrelRes = xa_macho_encode_drelocs(xa_obj_b_drelocs(Bundle), DataSz, LocMap, ExtMap, #{}, nil),
    DataPats = al_car(DrelRes),
    DrelEnc = al_cdr(DrelRes),
    NTrel = xa_list_len(TrelEnc),
    NDrel = xa_list_len(DrelEnc),
    AfterData = al_wrap((DataOff + DataSz)),
    RelBase = xa_macho_align_up(AfterData, 8),
    RelPad = al_wrap((RelBase - AfterData)),
    TrelOff = case (NTrel > 0) of
        true -> RelBase;
        false -> 0
    end,
    DrelBase = al_wrap((RelBase + al_wrap((NTrel * 8)))),
    DrelOff = case (NDrel > 0) of
        true -> DrelBase;
        false -> 0
    end,
    SymOff = xa_macho_align_up(al_wrap((DrelBase + al_wrap((NDrel * 8)))), 8),
    StrOff = al_wrap((SymOff + al_wrap((Nsyms * 16)))),
    StRes = xa_macho_build_strtab(AllSyms, 1, [bytes_byte(0)], nil),
    StrSz = al_nth(0, StRes),
    StrBytes = al_nth(1, StRes),
    Nlists = al_nth(2, StRes),
    A0 = begin
        _Th1 = nil,
        _Th2 = xa_macho_push_u32(4277009103, _Th1),
        _Th3 = xa_macho_push_u32(16777228, _Th2),
        _Th4 = xa_macho_push_u32(0, _Th3),
        _Th5 = xa_macho_push_u32(1, _Th4),
        _Th6 = xa_macho_push_u32(4, _Th5),
        _Th7 = xa_macho_push_u32(440, _Th6),
        _Th8 = xa_macho_push_u32(0, _Th7),
        xa_macho_push_u32(0, _Th8)
    end,
    A1 = begin
        _Th1_1 = A0,
        _Th2_1 = xa_macho_push_u32(25, _Th1_1),
        _Th3_1 = xa_macho_push_u32(312, _Th2_1),
        _Th4_1 = xa_macho_push_fixed_str("", 16, _Th3_1),
        _Th5_1 = xa_macho_push_u64(0, _Th4_1),
        _Th6_1 = xa_macho_push_u64(Vmsize, _Th5_1),
        _Th7_1 = xa_macho_push_u64(Fileoff, _Th6_1),
        _Th8_1 = xa_macho_push_u64(Filesize, _Th7_1),
        _Th9 = xa_macho_push_u32(7, _Th8_1),
        _Th10 = xa_macho_push_u32(7, _Th9),
        _Th11 = xa_macho_push_u32(3, _Th10),
        xa_macho_push_u32(0, _Th11)
    end,
    A2 = begin
        _Th1_2 = A1,
        _Th2_2 = xa_macho_push_sect64("__text", "__TEXT", 0, TextSz, Fileoff, 4, TrelOff, NTrel, 2147484672, _Th1_2),
        _Th3_2 = xa_macho_push_sect64("__data", "__DATA", DataAddr, DataSz, DataOff, 4, DrelOff, NDrel, 0, _Th2_2),
        xa_macho_push_sect64("__bss", "__DATA", BssAddr, BssSz, 0, 4, 0, 0, 1, _Th3_2)
    end,
    A3 = begin
        _Th1_3 = A2,
        _Th2_3 = xa_macho_push_u32(50, _Th1_3),
        _Th3_3 = xa_macho_push_u32(24, _Th2_3),
        _Th4_2 = xa_macho_push_u32(Plat, _Th3_3),
        _Th5_2 = xa_macho_push_u32(Minos, _Th4_2),
        _Th6_2 = xa_macho_push_u32(Sdk, _Th5_2),
        xa_macho_push_u32(0, _Th6_2)
    end,
    A4 = begin
        _Th1_4 = A3,
        _Th2_4 = xa_macho_push_u32(2, _Th1_4),
        _Th3_4 = xa_macho_push_u32(24, _Th2_4),
        _Th4_3 = xa_macho_push_u32(SymOff, _Th3_4),
        _Th5_3 = xa_macho_push_u32(Nsyms, _Th4_3),
        _Th6_3 = xa_macho_push_u32(StrOff, _Th5_3),
        xa_macho_push_u32(StrSz, _Th6_3)
    end,
    A5 = begin
        _Th1_5 = A4,
        _Th2_5 = xa_macho_push_u32(11, _Th1_5),
        _Th3_5 = xa_macho_push_u32(80, _Th2_5),
        _Th4_4 = xa_macho_push_u32(0, _Th3_5),
        _Th5_4 = xa_macho_push_u32(NLoc, _Th4_4),
        _Th6_4 = xa_macho_push_u32(NLoc, _Th5_4),
        _Th7_2 = xa_macho_push_u32(NExtdef, _Th6_4),
        _Th8_2 = xa_macho_push_u32(AfterGlob, _Th7_2),
        _Th9_1 = xa_macho_push_u32(NUndef, _Th8_2),
        xa_macho_push_zeros(48, _Th9_1)
    end,
    HdrStr = xa_macho_blist_str_loop(lists:reverse(xa_macho_push_zeros(8, A5)), nil, 0, nil),
    bytes_concat(
        [
            HdrStr,
            TextStr,
            xa_macho_zeros_str(TextPad),
            xa_macho_data_str_loop(DataBs, 0, DataPats, nil, 0, nil),
            xa_macho_zeros_str(RelPad),
            xa_macho_relocs_str_loop(TrelEnc, nil, 0, nil),
            xa_macho_relocs_str_loop(DrelEnc, nil, 0, nil),
            xa_macho_nlists_str_loop(Nlists, nil, 0, nil),
            StrBytes
        ]
    ).

%% Alien semantics helpers

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

