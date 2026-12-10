% [Alien pure view (erlang) | 116 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xa_obj_mk_bundle/15, xa_obj_b_arch/1, xa_obj_b_os/1, xa_obj_b_fmt/1, xa_obj_b_lib_p/1, xa_obj_b_lib_pfx/1, xa_obj_b_minos/1, xa_obj_b_sdk/1, xa_obj_b_text/1, xa_obj_b_data/1, xa_obj_b_bss/1, xa_obj_b_trelocs/1, xa_obj_b_drelocs/1, xa_obj_b_locals/1, xa_obj_b_globals/1, xa_obj_b_exts/1, xa_obj_mk_treloc/6, xa_obj_tr_off/1, xa_obj_tr_kind/1, xa_obj_tr_skind/1, xa_obj_tr_sname/1, xa_obj_tr_addend/1, xa_obj_tr_nextoff/1, xa_obj_mk_dreloc/4, xa_obj_dr_off/1, xa_obj_dr_skind/1, xa_obj_dr_sname/1, xa_obj_dr_addend/1, xa_obj_mk_sym/5, xa_obj_sym_name/1, xa_obj_sym_sec/1, xa_obj_sym_off/1, xa_obj_sym_size/1, xa_obj_sym_kind/1, xa_obj_sym_display_name/1, xa_obj_lbl_name/1, xa_obj_lbl_off/2, xa_obj_num_lbl_def/5, xa_obj_map_num_trelocs/6, xa_obj_map_num_drelocs/6, xa_obj_elf_push_u16/2, xa_obj_elf_push_u32/2, xa_obj_elf_push_u64/2, xa_obj_elf_push_zeros/2, xa_obj_elf_push_str_loop/4, xa_obj_elf_push_cstr/2, xa_obj_elf_close_blk/2, xa_obj_elf_join_done/1, xa_obj_elf_u64_str/1, xa_obj_elf_blist_str_loop/4, xa_obj_elf_vec_str_loop/6, xa_obj_elf_payload_str/1, xa_obj_elf_zeros_str/1, xa_obj_elf_push_bytes_list/2, xa_obj_elf_push_vec_loop/4, xa_obj_elf_payload_len/1, xa_obj_elf_push_payload/2, xa_obj_elf_align/2, xa_obj_elf_sec_shndx/1, xa_obj_elf_sec_size/4, xa_obj_elf_sym_type/1, xa_obj_elf_insert_sorted/3, xa_obj_elf_sort_unique_strs/2, xa_obj_elf_index_locals/5, xa_obj_elf_check_globals/5, xa_obj_elf_check_exts/2, xa_obj_elf_strtab_add/2, xa_obj_elf_strtab_add_blk/2, xa_obj_elf_strtab_finish/1, xa_obj_elf_blk_finish/1, xa_obj_elf_push_sym/7, xa_obj_elf_symblk_push/7, xa_obj_elf_emit_def_syms_blk/4, xa_obj_elf_emit_ext_syms_blk/5, xa_obj_elf_emit_def_syms/4, xa_obj_elf_emit_ext_syms/5, xa_obj_elf_push_rela/5, xa_obj_elf_relablk_push/5, xa_obj_elf_chk_pic_addend/2, xa_obj_elf_resolve_local/3, xa_obj_elf_resolve_ext/2, xa_obj_elf_decode_x64_treloc/4, xa_obj_elf_emit_x64_treloc/5, xa_obj_elf_decode_a64_treloc/4, xa_obj_elf_emit_a64_treloc/5, xa_obj_elf_emit_trelocs/6, xa_obj_elf_emit_trelocs_str/6, xa_obj_elf_emit_drelocs/6, xa_obj_elf_emit_drelocs_str/6, xa_obj_elf_push_ehdr/5, xa_obj_elf_push_shdr/11, xa_obj_elf_private_lbl_p/1, xa_obj_elf_filter_locals/3, xa_obj_elf_entry_func_p/1, xa_obj_elf_func_offs/2, xa_obj_elf_merge_ints/3, xa_obj_elf_merge_runs/2, xa_obj_elf_sort_runs/1, xa_obj_elf_sort_ints/1, xa_obj_elf_singletons/2, xa_obj_elf_next_map/3, xa_obj_elf_size_funcs/3, xa_obj_prune_bss_bundle/1, xa_obj_elf_emit/1, xa_obj_bytes_to_strs/2, xa_obj_write_file/2]).

%% Construct a unified relocatable object bundle consumed by ELF64 and Mach-O emitters.
xa_obj_mk_bundle(Arch, Os, ObjFmt, LibP, LibPfx, Minos, Sdk, TextBytes, DataBytes, BssSize, TextRelocs, DataRelocs, LocalDefs, GlobalDefs, ExtSyms) ->
    [
        Arch,
        Os,
        ObjFmt,
        LibP,
        LibPfx,
        Minos,
        Sdk,
        TextBytes,
        DataBytes,
        BssSize,
        TextRelocs,
        DataRelocs,
        LocalDefs,
        GlobalDefs,
        ExtSyms
    ].

%% Accessors for ObjBundle fields (arch..ext-syms).
xa_obj_b_arch(B) ->
    al_nth(0, B).

%% Return the OS name string ("linux", "darwin", "ios", "ios-sim") of an ObjBundle.
xa_obj_b_os(B) ->
    al_nth(1, B).

%% Return the object format string ("elf64" or "macho64") of an ObjBundle.
xa_obj_b_fmt(B) ->
    al_nth(2, B).

%% Return non-nil when the ObjBundle targets library mode (--lib).
xa_obj_b_lib_p(B) ->
    al_nth(3, B).

%% Return the --lib-prefix string for lifecycle symbol exports.
xa_obj_b_lib_pfx(B) ->
    al_nth(4, B).

%% Return the packed Apple minos version (major<<16 | minor<<8 | patch) or 0.
xa_obj_b_minos(B) ->
    al_nth(5, B).

%% Return the packed Apple sdk version (major<<16 | minor<<8 | patch) or 0.
xa_obj_b_sdk(B) ->
    al_nth(6, B).

%% Return the raw .text byte list/vector of an ObjBundle.
xa_obj_b_text(B) ->
    al_nth(7, B).

%% Return the raw .data byte list/vector of an ObjBundle.
xa_obj_b_data(B) ->
    al_nth(8, B).

%% Return the .bss byte size of an ObjBundle.
xa_obj_b_bss(B) ->
    al_nth(9, B).

%% Return the list of text-section relocation descriptors.
xa_obj_b_trelocs(B) ->
    al_nth(10, B).

%% Return the list of data-section 64-bit pointer relocation descriptors.
xa_obj_b_drelocs(B) ->
    al_nth(11, B).

%% Return the list of local symbol definitions (required for every internal reloc target).
xa_obj_b_locals(B) ->
    al_nth(12, B).

%% Return the list of global exported symbol definitions (unprefixed logical C names).
xa_obj_b_globals(B) ->
    al_nth(13, B).

%% Return the deduplicated list of external undefined C symbol names (unprefixed).
xa_obj_b_exts(B) ->
    al_nth(14, B).

%% Construct one .text relocation record: (off kind sym-kind sym-name addend next-off).
xa_obj_mk_treloc(Off, Kind, SymKind, SymName, Addend, NextOff) ->
    [Off, Kind, SymKind, SymName, Addend, NextOff].

%% Return the byte offset inside .text of a text relocation record.
xa_obj_tr_off(R) ->
    al_nth(0, R).

%% Return the relocation kind symbol (x64-plt32, x64-pc32, a64-call26, a64-adrp, etc.).
xa_obj_tr_kind(R) ->
    al_nth(1, R).

%% Return the target section/binding symbol (ext, text, data, bss).
xa_obj_tr_skind(R) ->
    al_nth(2, R).

%% Return the logical target symbol name string.
xa_obj_tr_sname(R) ->
    al_nth(3, R).

%% Return the signed byte addend of a text relocation record.
xa_obj_tr_addend(R) ->
    al_nth(4, R).

%% Return the byte offset of the instruction immediately following this relocation.
xa_obj_tr_nextoff(R) ->
    al_nth(5, R).

%% Construct one .data 64-bit pointer relocation record: (off sym-kind sym-name addend).
xa_obj_mk_dreloc(Off, SymKind, SymName, Addend) ->
    [Off, SymKind, SymName, Addend].

%% Return the byte offset inside .data of a data relocation record.
xa_obj_dr_off(R) ->
    al_nth(0, R).

%% Return the target section/binding symbol (ext, text, data, bss).
xa_obj_dr_skind(R) ->
    al_nth(1, R).

%% Return the logical target symbol name string.
xa_obj_dr_sname(R) ->
    al_nth(2, R).

%% Return the signed byte addend of a data relocation record.
xa_obj_dr_addend(R) ->
    al_nth(3, R).

%% Construct one symbol definition record: (name sec off size kind).
xa_obj_mk_sym(Name, Sec, Off, Size, Kind) ->
    [Name, Sec, Off, Size, Kind].

%% Return the symbol name string of a symbol definition record.
xa_obj_sym_name(S) ->
    al_nth(0, S).

%% Return the section symbol (text, data, bss) of a symbol definition record.
xa_obj_sym_sec(S) ->
    al_nth(1, S).

%% Return the section-relative byte offset of a symbol definition record.
xa_obj_sym_off(S) ->
    al_nth(2, S).

%% Return the byte size of a symbol definition record.
xa_obj_sym_size(S) ->
    al_nth(3, S).

%% Return the symbol kind (func or obj) of a symbol definition record.
xa_obj_sym_kind(S) ->
    al_nth(4, S).

%% Return the optional human-readable display name of a symbol definition record, falling back to its internal name.
xa_obj_sym_display_name(S) ->
    case (xa_list_len(S) >= 6) of
        true -> al_nth(5, S);
        false -> al_nth(0, S)
    end.

%% Map a relocation target label to its object-file symbol name: numeric AIR block labels (catch-return handlers,
%% jump-table arms) become local `.Lxa_blk_<n>` symbols, string labels keep their name.
xa_obj_lbl_name(Lbl) ->
    case is_list(Lbl) of
        true -> Lbl;
        false -> (".Lxa_blk_" ++ al_str(Lbl))
    end.

%% Return the section offset recorded for lbl in a label map whose values are offsets or (offset . extra) pairs.
xa_obj_lbl_off(M, Lbl) ->
    Info = maps:get(Lbl, M, nil),
    case (is_list(Info) andalso Info =/= []) of
        true -> al_car(Info);
        false -> Info
    end.

%% Add one local def for numeric block label nm (text if text-m holds it, else data) unless seen already.
xa_obj_num_lbl_def(Nm, TextM, DataM, Seen, Defs) ->
    case maps:is_key(Nm, Seen) of
        true -> Defs;
        false -> case maps:is_key(Nm, TextM) of
            true -> al_cons(xa_obj_mk_sym(xa_obj_lbl_name(Nm), text, xa_obj_lbl_off(TextM, Nm), 0, func), Defs);
            false -> case maps:is_key(Nm, DataM) of
                true -> al_cons(xa_obj_mk_sym(xa_obj_lbl_name(Nm), data, xa_obj_lbl_off(DataM, Nm), 0, obj), Defs);
                false -> error(("xa-obj: relocation against undefined block label " ++ al_str(Nm)))
            end
        end
    end.

%% Rename numeric block-label targets of text relocations to `.Lxa_blk_<n>`, collecting one local def per label.
%% Returns (renamed-relocs new-defs seen).
xa_obj_map_num_trelocs(Rels, TextM, DataM, Seen, Defs, Acc) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> [lists:reverse(Acc), Defs, Seen];
        false ->
            R = al_car(Rels),
            Nm = xa_obj_tr_sname(R),
            case is_list(Nm) of
                true -> xa_obj_map_num_trelocs(al_cdr(Rels), TextM, DataM, Seen, Defs, al_cons(R, Acc));
                false ->
                    xa_obj_map_num_trelocs(
                        al_cdr(Rels),
                        TextM,
                        DataM,
                        al_put(Seen, Nm, true),
                        xa_obj_num_lbl_def(Nm, TextM, DataM, Seen, Defs),
                        al_cons(xa_obj_mk_treloc(
                            xa_obj_tr_off(R),
                            xa_obj_tr_kind(R),
                            xa_obj_tr_skind(R),
                            xa_obj_lbl_name(Nm),
                            xa_obj_tr_addend(R),
                            xa_obj_tr_nextoff(R)
                        ), Acc)
                    )
            end
    end.

%% Data-relocation twin of xa-obj-map-num-trelocs. Returns (renamed-relocs new-defs seen).
xa_obj_map_num_drelocs(Rels, TextM, DataM, Seen, Defs, Acc) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> [lists:reverse(Acc), Defs, Seen];
        false ->
            R = al_car(Rels),
            Nm = xa_obj_dr_sname(R),
            case is_list(Nm) of
                true -> xa_obj_map_num_drelocs(al_cdr(Rels), TextM, DataM, Seen, Defs, al_cons(R, Acc));
                false ->
                    xa_obj_map_num_drelocs(
                        al_cdr(Rels),
                        TextM,
                        DataM,
                        al_put(Seen, Nm, true),
                        xa_obj_num_lbl_def(Nm, TextM, DataM, Seen, Defs),
                        al_cons(xa_obj_mk_dreloc(xa_obj_dr_off(R), xa_obj_dr_skind(R), xa_obj_lbl_name(Nm), xa_obj_dr_addend(R)), Acc)
                    )
            end
    end.

%% Emit little-endian unsigned 16-bit integer bytes onto reversed byte accumulator.
xa_obj_elf_push_u16(V, Acc) ->
    [((V bsr 8) band 255) | al_cons((V band 255), Acc)].

%% Emit little-endian unsigned 32-bit integer bytes onto reversed byte accumulator.
xa_obj_elf_push_u32(V, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons((V band 255), _Th1),
    _Th3 = al_cons(((V bsr 8) band 255), _Th2),
    _Th4 = al_cons(((V bsr 16) band 255), _Th3),
    al_cons(((V bsr 24) band 255), _Th4).

%% Emit little-endian 64-bit integer (signed or unsigned, including negative addends) onto reversed byte accumulator.
xa_obj_elf_push_u64(V, Acc) ->
    case ((V >= 0) andalso (V =< 1152921504606846975)) of
        true ->
            Lo = (V band 4294967295),
            Hi = (V bsr 32),
            xa_obj_elf_push_u32(Hi, xa_obj_elf_push_u32(Lo, Acc));
        false ->
            U = case (V < 0) of
                true -> (V + 18446744073709551616);
                false -> V
            end,
            Lo_1 = al_mod(U, 4294967296),
            Hi_1 = al_mod(al_div((U - Lo_1), 4294967296), 4294967296),
            xa_obj_elf_push_u32(Hi_1, xa_obj_elf_push_u32(Lo_1, Acc))
    end.

%% Emit n zero bytes onto reversed byte accumulator.
xa_obj_elf_push_zeros(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_obj_elf_push_zeros(al_wrap((N - 1)), al_cons(0, Acc))
    end.

%% Push ASCII/raw bytes of string s onto reversed byte accumulator, optionally followed by a NUL terminator.
xa_obj_elf_push_str_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xa_obj_elf_push_str_loop(S, al_wrap((I + 1)), N, al_cons(al_at(S, I), Acc))
    end.

%% Push string bytes with a trailing NUL byte onto reversed byte accumulator.
xa_obj_elf_push_cstr(S, Acc) ->
    al_cons(0, xa_obj_elf_push_str_loop(S, 0, al_len(S), Acc)).

%% Close a reversed block of small byte strings into one string pushed onto the reversed done list (no-op when empty).
xa_obj_elf_close_blk(Blk, Done) ->
    case (Blk =:= nil orelse Blk =:= []) of
        true -> Done;
        false -> al_cons(bytes_concat(lists:reverse(Blk)), Done)
    end.

%% Join a reversed list of finished chunk strings into one flat string ("" when empty).
xa_obj_elf_join_done(Done) ->
    case (Done =:= nil orelse Done =:= []) of
        true -> "";
        false -> bytes_concat(lists:reverse(Done))
    end.

%% Encode a 64-bit signed or unsigned integer as an 8-byte little-endian string.
xa_obj_elf_u64_str(V) ->
    case ((V >= -1152921504606846976) andalso (V =< 1152921504606846975)) of
        true -> bytes_u64(V);
        false ->
            R = al_mod(V, 18446744073709551616),
            bytes_u64(
                case (R < 0) of
                    true -> (R + 18446744073709551616);
                    false -> R
                end
            )
    end.

%% Stream a byte-integer list into a flat string in bounded 4 KiB blocks (avoids per-byte cons OOM on large objects).
xa_obj_elf_blist_str_loop(Bs, Blk, Nblk, Done) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> xa_obj_elf_join_done(xa_obj_elf_close_blk(Blk, Done));
        false -> case (Nblk >= 1024) of
            true -> xa_obj_elf_blist_str_loop(Bs, nil, 0, xa_obj_elf_close_blk(Blk, Done));
            false -> case ((not al_null(al_cdr(Bs))) andalso
                (not al_null(al_cdr(al_cdr(Bs)))) andalso
                (not al_null(al_cdr(al_cdr(al_cdr(Bs)))))) of
                true -> W = ((al_car(Bs) band 255) bor (al_wrap(((al_car(al_cdr(Bs)) band 255) bsl 8)) bor (al_wrap(((al_car(al_cdr(al_cdr(Bs))) band 255) bsl 16)) bor al_wrap(((al_car(al_cdr(al_cdr(al_cdr(Bs)))) band 255) bsl 24))))),
                xa_obj_elf_blist_str_loop(
                    al_cdr(al_cdr(al_cdr(al_cdr(Bs)))),
                    al_cons(bytes_u32(W), Blk),
                    al_wrap((Nblk + 1)),
                    Done
                );
                false -> xa_obj_elf_blist_str_loop(
                    al_cdr(Bs),
                    al_cons(bytes_byte((al_car(Bs) band 255)), Blk),
                    al_wrap((Nblk + 1)),
                    Done
                )
            end
        end
    end.

%% Stream a byte-integer vector directly into a flat string in bounded 4 KiB blocks without building a byte list.
xa_obj_elf_vec_str_loop(V, I, N, Blk, Nblk, Done) ->
    case (I >= N) of
        true -> xa_obj_elf_join_done(xa_obj_elf_close_blk(Blk, Done));
        false -> case (Nblk >= 1024) of
            true -> xa_obj_elf_vec_str_loop(V, I, N, nil, 0, xa_obj_elf_close_blk(Blk, Done));
            false -> case (al_wrap((I + 4)) =< N) of
                true -> W = ((al_at(V, I) band 255) bor (al_wrap(((al_at(V, al_wrap((I + 1))) band 255) bsl 8)) bor (al_wrap(((al_at(V, al_wrap((I + 2))) band 255) bsl 16)) bor al_wrap(((al_at(V, al_wrap((I + 3))) band 255) bsl 24))))),
                xa_obj_elf_vec_str_loop(
                    V,
                    al_wrap((I + 4)),
                    N,
                    al_cons(bytes_u32(W), Blk),
                    al_wrap((Nblk + 1)),
                    Done
                );
                false -> xa_obj_elf_vec_str_loop(
                    V,
                    al_wrap((I + 1)),
                    N,
                    al_cons(bytes_byte((al_at(V, I) band 255)), Blk),
                    al_wrap((Nblk + 1)),
                    Done
                )
            end
        end
    end.

%% Normalize a section payload (nil, binary string, byte list, or byte vec) into one flat byte string.
xa_obj_elf_payload_str(P) ->
    case (P =:= nil orelse P =:= []) of
        true -> "";
        false -> case is_list(P) of
            true -> P;
            false -> case (is_list(P) andalso P =/= []) of
                true -> xa_obj_elf_blist_str_loop(P, nil, 0, nil);
                false -> case (is_tuple(P) andalso element(1, P) =:= al_vec) of
                    true -> xa_obj_elf_vec_str_loop(P, 0, al_len(P), nil, 0, nil);
                    false -> error("xa-obj-elf-emit: section payload must be byte list, string, or vec")
                end
            end
        end
    end.

%% Return a flat string of n zero bytes (used for small ELF section alignment pads).
xa_obj_elf_zeros_str(N) ->
    case (N =< 0) of
        true -> "";
        false -> xa_obj_elf_blist_str_loop(xa_obj_elf_push_zeros(N, nil), nil, 0, nil)
    end.

%% Push a byte list in forward order onto reversed byte accumulator (retained for COFF/small-buffer callers).
xa_obj_elf_push_bytes_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_obj_elf_push_bytes_list(al_cdr(Xs), al_cons((al_car(Xs) band 255), Acc))
    end.

%% Normalize raw section payload (list of byte ints, binary string, or vec) into a reversed byte accumulator.
xa_obj_elf_push_vec_loop(V, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xa_obj_elf_push_vec_loop(V, al_wrap((I + 1)), N, al_cons((al_at(V, I) band 255), Acc))
    end.

%% Return the byte length of a section payload (list, string, or vec).
xa_obj_elf_payload_len(P) ->
    case (P =:= nil orelse P =:= []) of
        true -> 0;
        false -> case (is_list(P) andalso P =/= []) of
            true -> xa_list_len(P);
            false -> case is_list(P) of
                true -> al_len(P);
                false -> case (is_tuple(P) andalso element(1, P) =:= al_vec) of
                    true -> al_len(P);
                    false -> error("xa-obj-elf-emit: section payload must be byte list, string, or vec")
                end
            end
        end
    end.

%% Append a section payload (list, string, or vec) onto reversed byte accumulator.
xa_obj_elf_push_payload(P, Acc) ->
    case (P =:= nil orelse P =:= []) of
        true -> Acc;
        false -> case (is_list(P) andalso P =/= []) of
            true -> xa_obj_elf_push_bytes_list(P, Acc);
            false -> case is_list(P) of
                true -> xa_obj_elf_push_str_loop(P, 0, al_len(P), Acc);
                false -> case (is_tuple(P) andalso element(1, P) =:= al_vec) of
                    true -> xa_obj_elf_push_vec_loop(P, 0, al_len(P), Acc);
                    false -> error("xa-obj-elf-emit: unsupported section payload")
                end
            end
        end
    end.

%% Round n up to a multiple of align (power of two).
xa_obj_elf_align(N, Align) ->
    Mask = al_wrap((Align - 1)),
    (al_wrap((N + Mask)) band al_wrap((0 - Align))).

%% Map logical section symbol (text, data, bss) to its ELF64 section header index (1, 2, 3).
xa_obj_elf_sec_shndx(Sec) ->
    case ((Sec =:= text) orelse (Sec =:= "text")) of
        true -> 1;
        false -> case ((Sec =:= data) orelse (Sec =:= "data")) of
            true -> 2;
            false -> case ((Sec =:= bss) orelse (Sec =:= "bss")) of
                true -> 3;
                false -> error(("xa-obj-elf-emit: invalid section " ++ al_str(Sec)))
            end
        end
    end.

%% Return byte size of section sec from (text-sz data-sz bss-sz).
xa_obj_elf_sec_size(Sec, TextSz, DataSz, BssSz) ->
    case ((Sec =:= text) orelse (Sec =:= "text")) of
        true -> TextSz;
        false -> case ((Sec =:= data) orelse (Sec =:= "data")) of
            true -> DataSz;
            false -> case ((Sec =:= bss) orelse (Sec =:= "bss")) of
                true -> BssSz;
                false -> error(("xa-obj-elf-emit: invalid section " ++ al_str(Sec)))
            end
        end
    end.

%% Map symbol kind (func, obj, notype) to ELF64 STT_* constant.
xa_obj_elf_sym_type(Kind) ->
    case ((Kind =:= func) orelse (Kind =:= "func")) of
        true -> 2;
        false -> case ((Kind =:= obj) orelse (Kind =:= "obj")) of
            true -> 1;
            false -> 0
        end
    end.

%% Insert string into sorted unique list using xa-str-cmp.
xa_obj_elf_insert_sorted(S, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_rev_prepend(Acc, [S]);
        false -> case (S =:= al_car(Xs)) of
            true -> xa_rev_prepend(Acc, Xs);
            false -> case (xa_str_cmp(S, al_car(Xs)) < 0) of
                true -> xa_rev_prepend(Acc, al_cons(S, Xs));
                false -> xa_obj_elf_insert_sorted(S, al_cdr(Xs), al_cons(al_car(Xs), Acc))
            end
        end
    end.

%% Deduplicate and sort external symbol name strings deterministically.
xa_obj_elf_sort_unique_strs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_obj_elf_sort_unique_strs(al_cdr(Xs), xa_obj_elf_insert_sorted(al_car(Xs), Acc, nil))
    end.

%% Build a lookup map of local-defs (name -> sym-rec) and validate section bounds.
xa_obj_elf_index_locals(Defs, TextSz, DataSz, BssSz, M) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> M;
        false ->
            D = al_car(Defs),
            Nm = xa_obj_sym_name(D),
            Sec = xa_obj_sym_sec(D),
            Off = xa_obj_sym_off(D),
            Sz = xa_obj_sym_size(D),
            Lim = xa_obj_elf_sec_size(Sec, TextSz, DataSz, BssSz),
            case ((Off < 0) orelse (Off > Lim) orelse (Sz < 0) orelse ((Off + Sz) > Lim)) of
                true -> error(("xa-obj-elf-emit: local symbol out of section bounds: " ++ Nm));
                false -> xa_obj_elf_index_locals(al_cdr(Defs), TextSz, DataSz, BssSz, al_put(M, Nm, D))
            end
    end.

%% Validate global-defs for duplicates and section bounds, returning a set map of global names.
xa_obj_elf_check_globals(Defs, TextSz, DataSz, BssSz, Seen) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Seen;
        false ->
            D = al_car(Defs),
            Nm = xa_obj_sym_name(D),
            Sec = xa_obj_sym_sec(D),
            Off = xa_obj_sym_off(D),
            Sz = xa_obj_sym_size(D),
            Lim = xa_obj_elf_sec_size(Sec, TextSz, DataSz, BssSz),
            case maps:is_key(Nm, Seen) of
                true -> error(("xa-obj-elf-emit: duplicate global symbol: " ++ Nm));
                false -> case ((Off < 0) orelse (Off > Lim) orelse (Sz < 0) orelse ((Off + Sz) > Lim)) of
                    true -> error(("xa-obj-elf-emit: global symbol out of section bounds: " ++ Nm));
                    false -> xa_obj_elf_check_globals(al_cdr(Defs), TextSz, DataSz, BssSz, al_put(Seen, Nm, true))
                end
            end
    end.

%% Verify no external symbol collides with a defined global symbol.
xa_obj_elf_check_exts(Exts, Gseen) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> true;
        false -> case maps:is_key(al_car(Exts), Gseen) of
            true -> error(("xa-obj-elf-emit: external symbol collides with global definition: " ++ al_car(Exts)));
            false -> xa_obj_elf_check_exts(al_cdr(Exts), Gseen)
        end
    end.

%% Intern a symbol name into the .strtab builder state (off-map . (next-off . rev-bytes)).
xa_obj_elf_strtab_add(S, St) ->
    Om = al_car(St),
    Hit = maps:get(S, Om, nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, St);
        false ->
            Rest = al_cdr(St),
            Off = al_car(Rest),
            Rbytes = al_cdr(Rest),
            Nbytes = xa_obj_elf_push_cstr(S, Rbytes),
            Noff = al_wrap((Off + al_wrap((al_len(S) + 1)))),
            [Off | [al_put(Om, S, Off) | al_cons(Noff, Nbytes)]]
    end.

%% Intern a symbol name into the chunked .strtab state (off-map next-off blk nblk done).
xa_obj_elf_strtab_add_blk(S, St) ->
    Om = al_nth(0, St),
    Hit = maps:get(S, Om, nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, St);
        false ->
            Off = al_nth(1, St),
            Blk0 = al_nth(2, St),
            N0 = al_nth(3, St),
            Done0 = al_nth(4, St),
            Flush = (N0 >= 1024),
            Blk = case al_truthy(Flush) of
                true -> nil;
                false -> Blk0
            end,
            N = case al_truthy(Flush) of
                true -> 0;
                false -> N0
            end,
            Done = case al_truthy(Flush) of
                true -> xa_obj_elf_close_blk(Blk0, Done0);
                false -> Done0
            end,
            Blk1 = [bytes_byte(0) | al_cons(S, Blk)],
            Noff = al_wrap((Off + al_wrap((al_len(S) + 1)))),
            [Off | [al_put(Om, S, Off), Noff, Blk1, al_wrap((N + 2)), Done]]
    end.

%% Finalize a chunked .strtab builder state into one flat byte string.
xa_obj_elf_strtab_finish(St) ->
    xa_obj_elf_join_done(xa_obj_elf_close_blk(al_nth(2, St), al_nth(4, St))).

%% Finalize a bounded-block chunk writer state (blk nblk done) into one flat byte string.
xa_obj_elf_blk_finish(St) ->
    xa_obj_elf_join_done(xa_obj_elf_close_blk(al_nth(0, St), al_nth(2, St))).

%% Encode one 24-byte Elf64_Sym entry onto reversed byte accumulator.
xa_obj_elf_push_sym(StName, StInfo, StOther, StShndx, StValue, StSize, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_elf_push_u32(StName, _Th1),
    _Th3 = al_cons((StInfo band 255), _Th2),
    _Th4 = al_cons((StOther band 255), _Th3),
    _Th5 = xa_obj_elf_push_u16(StShndx, _Th4),
    _Th6 = xa_obj_elf_push_u64(StValue, _Th5),
    xa_obj_elf_push_u64(StSize, _Th6).

%% Append one 24-byte Elf64_Sym entry onto a bounded-block chunk writer state (blk nblk done).
xa_obj_elf_symblk_push(StName, StInfo, StOther, StShndx, StValue, StSize, SymSt) ->
    Blk0 = al_nth(0, SymSt),
    N0 = al_nth(1, SymSt),
    Done0 = al_nth(2, SymSt),
    Flush = (N0 >= 512),
    Blk = case al_truthy(Flush) of
        true -> nil;
        false -> Blk0
    end,
    N = case al_truthy(Flush) of
        true -> 0;
        false -> N0
    end,
    Done = case al_truthy(Flush) of
        true -> xa_obj_elf_close_blk(Blk0, Done0);
        false -> Done0
    end,
    W1 = ((StInfo band 255) bor (al_wrap(((StOther band 255) bsl 8)) bor al_wrap(((StShndx band 65535) bsl 16)))),
    Blk1 = [xa_obj_elf_u64_str(StSize) | [xa_obj_elf_u64_str(StValue) | [bytes_u32(W1) | al_cons(bytes_u32((StName band 4294967295)), Blk)]]],
    [Blk1, al_wrap((N + 1)), Done].

%% Append local or global defined symbols to chunked .symtab and .strtab, returning (sym-st . str-st).
xa_obj_elf_emit_def_syms_blk(Defs, Bind, SymSt, StrSt) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_cons(SymSt, StrSt);
        false ->
            D = al_car(Defs),
            Nm = case (Bind =:= 0) of
                true -> xa_obj_sym_display_name(D);
                false -> xa_obj_sym_name(D)
            end,
            Shndx = xa_obj_elf_sec_shndx(xa_obj_sym_sec(D)),
            Off = xa_obj_sym_off(D),
            Sz = xa_obj_sym_size(D),
            Stt = xa_obj_elf_sym_type(xa_obj_sym_kind(D)),
            Info = (al_wrap((Bind bsl 4)) bor Stt),
            Sr = xa_obj_elf_strtab_add_blk(Nm, StrSt),
            Nsym = xa_obj_elf_symblk_push(al_car(Sr), Info, 0, Shndx, Off, Sz, SymSt),
            xa_obj_elf_emit_def_syms_blk(al_cdr(Defs), Bind, Nsym, al_cdr(Sr))
    end.

%% Append undefined external symbols to chunked .symtab and .strtab, recording name -> symtab index.
xa_obj_elf_emit_ext_syms_blk(Exts, Idx, ExtIdxM, SymSt, StrSt) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> [ExtIdxM, SymSt, StrSt];
        false ->
            Nm = al_car(Exts),
            Sr = xa_obj_elf_strtab_add_blk(Nm, StrSt),
            Nsym = xa_obj_elf_symblk_push(al_car(Sr), 16, 0, 0, 0, 0, SymSt),
            xa_obj_elf_emit_ext_syms_blk(
                al_cdr(Exts),
                al_wrap((Idx + 1)),
                al_put(ExtIdxM, Nm, Idx),
                Nsym,
                al_cdr(Sr)
            )
    end.

%% Append local or global defined symbols to .symtab and .strtab, returning (rev-sym-bytes . strtab-st).
xa_obj_elf_emit_def_syms(Defs, Bind, SymAcc, StrSt) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_cons(SymAcc, StrSt);
        false ->
            D = al_car(Defs),
            Nm = case (Bind =:= 0) of
                true -> xa_obj_sym_display_name(D);
                false -> xa_obj_sym_name(D)
            end,
            Shndx = xa_obj_elf_sec_shndx(xa_obj_sym_sec(D)),
            Off = xa_obj_sym_off(D),
            Sz = xa_obj_sym_size(D),
            Stt = xa_obj_elf_sym_type(xa_obj_sym_kind(D)),
            Info = (al_wrap((Bind bsl 4)) bor Stt),
            Sr = xa_obj_elf_strtab_add(Nm, StrSt),
            Nsym = xa_obj_elf_push_sym(al_car(Sr), Info, 0, Shndx, Off, Sz, SymAcc),
            xa_obj_elf_emit_def_syms(al_cdr(Defs), Bind, Nsym, al_cdr(Sr))
    end.

%% Append undefined external symbols to .symtab and .strtab, recording name -> symtab index.
xa_obj_elf_emit_ext_syms(Exts, Idx, ExtIdxM, SymAcc, StrSt) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> [ExtIdxM, SymAcc, StrSt];
        false ->
            Nm = al_car(Exts),
            Sr = xa_obj_elf_strtab_add(Nm, StrSt),
            Nsym = xa_obj_elf_push_sym(al_car(Sr), 16, 0, 0, 0, 0, SymAcc),
            xa_obj_elf_emit_ext_syms(
                al_cdr(Exts),
                al_wrap((Idx + 1)),
                al_put(ExtIdxM, Nm, Idx),
                Nsym,
                al_cdr(Sr)
            )
    end.

%% Encode one 24-byte Elf64_Rela entry onto reversed byte accumulator.
xa_obj_elf_push_rela(ROff, SymIdx, RType, RAddend, Acc) ->
    RInfo = ((SymIdx * 4294967296) + RType),
    _Th1 = Acc,
    _Th2 = xa_obj_elf_push_u64(ROff, _Th1),
    _Th3 = xa_obj_elf_push_u64(RInfo, _Th2),
    xa_obj_elf_push_u64(RAddend, _Th3).

%% Append one 24-byte Elf64_Rela entry onto a bounded-block chunk writer state (blk nblk done).
xa_obj_elf_relablk_push(ROff, SymIdx, RType, RAddend, RelaSt) ->
    Blk0 = al_nth(0, RelaSt),
    N0 = al_nth(1, RelaSt),
    Done0 = al_nth(2, RelaSt),
    Flush = (N0 >= 512),
    Blk = case al_truthy(Flush) of
        true -> nil;
        false -> Blk0
    end,
    N = case al_truthy(Flush) of
        true -> 0;
        false -> N0
    end,
    Done = case al_truthy(Flush) of
        true -> xa_obj_elf_close_blk(Blk0, Done0);
        false -> Done0
    end,
    Blk1 = [xa_obj_elf_u64_str(RAddend) | [bytes_u32((SymIdx band 4294967295)) | [bytes_u32((RType band 4294967295)) | al_cons(xa_obj_elf_u64_str(ROff), Blk)]]],
    [Blk1, al_wrap((N + 1)), Done].

%% Fail-closed check that addend fits within small PIC signed 32-bit range (±2 GiB).
xa_obj_elf_chk_pic_addend(A, Ctx) ->
    case ((A < -2147483648) orelse (A > 2147483647)) of
        true -> error(("xa-obj-elf-emit: small-PIC addend overflow in " ++ (Ctx ++ (": " ++ al_str(A)))));
        false -> A
    end.

%% Resolve an internal relocation target symbol against local-defs, verifying existence and section match.
xa_obj_elf_resolve_local(Skind, Sname, LocalM) ->
    Ldef = maps:get(Sname, LocalM, nil),
    case (Ldef =:= nil orelse Ldef =:= []) of
        true -> error(("xa-obj-elf-emit: unresolved internal reloc symbol: " ++ Sname));
        false ->
            Lsec = xa_obj_sym_sec(Ldef),
            case (not (xa_obj_elf_sec_shndx(Lsec) =:= xa_obj_elf_sec_shndx(Skind))) of
                true -> error(("xa-obj-elf-emit: section mismatch for symbol " ++ (Sname ++ (": expected " ++ (al_str(Skind) ++ (", got " ++ al_str(Lsec)))))));
                false -> al_cons(xa_obj_elf_sec_shndx(Skind), xa_obj_sym_off(Ldef))
            end
    end.

%% Resolve an external relocation symbol against the undefined symbol index map.
xa_obj_elf_resolve_ext(Sname, ExtIdxM) ->
    Idx = maps:get(Sname, ExtIdxM, nil),
    case (Idx =:= nil orelse Idx =:= []) of
        true -> error(("xa-obj-elf-emit: unresolved external symbol: " ++ Sname));
        false -> Idx
    end.

%% Validate and resolve one x86-64 .text relocation record into (off sym-idx r-type r-addend).
xa_obj_elf_decode_x64_treloc(R, TextSz, LocalM, ExtIdxM) ->
    Off = xa_obj_tr_off(R),
    Kind = xa_obj_tr_kind(R),
    Skind = xa_obj_tr_skind(R),
    Sname = xa_obj_tr_sname(R),
    Addend = xa_obj_tr_addend(R),
    Nextoff = xa_obj_tr_nextoff(R),
    Delta = case (Nextoff > Off) of
        true -> al_wrap((Nextoff - Off));
        false -> 4
    end,
    case ((Off < 0) orelse ((Off + 4) > TextSz)) of
        true -> error(("xa-obj-elf-emit: x86-64 text reloc offset out of bounds: " ++ al_str(Off)));
        false -> case ((Kind =:= 'x64-plt32') orelse (Kind =:= "x64-plt32")) of
            true -> case ((Skind =:= ext) orelse (Skind =:= "ext")) of
                true ->
                    Sidx = xa_obj_elf_resolve_ext(Sname, ExtIdxM),
                    Ra = al_wrap((Addend - Delta)),
                    xa_obj_elf_chk_pic_addend(Ra, Sname),
                    [Off, Sidx, 4, Ra];
                false ->
                    Lr = xa_obj_elf_resolve_local(Skind, Sname, LocalM),
                    Ra_1 = al_wrap(((al_cdr(Lr) + Addend) - Delta)),
                    xa_obj_elf_chk_pic_addend(Ra_1, Sname),
                    [Off, al_car(Lr), 4, Ra_1]
            end;
            false -> case ((Kind =:= 'x64-pc32') orelse (Kind =:= "x64-pc32")) of
                true -> case ((Skind =:= ext) orelse (Skind =:= "ext")) of
                    true ->
                        Sidx_1 = xa_obj_elf_resolve_ext(Sname, ExtIdxM),
                        Ra_2 = al_wrap((Addend - Delta)),
                        xa_obj_elf_chk_pic_addend(Ra_2, Sname),
                        [Off, Sidx_1, 2, Ra_2];
                    false ->
                        Lr_1 = xa_obj_elf_resolve_local(Skind, Sname, LocalM),
                        Ra_3 = al_wrap(((al_cdr(Lr_1) + Addend) - Delta)),
                        xa_obj_elf_chk_pic_addend(Ra_3, Sname),
                        [Off, al_car(Lr_1), 2, Ra_3]
                end;
                false -> error(("xa-obj-elf-emit: unsupported x86-64 text reloc kind: " ++ al_str(Kind)))
            end
        end
    end.

%% Encode one x86-64 .text relocation record onto reversed .rela.text byte accumulator.
xa_obj_elf_emit_x64_treloc(R, TextSz, LocalM, ExtIdxM, Acc) ->
    D = xa_obj_elf_decode_x64_treloc(R, TextSz, LocalM, ExtIdxM),
    xa_obj_elf_push_rela(al_nth(0, D), al_nth(1, D), al_nth(2, D), al_nth(3, D), Acc).

%% Validate and resolve one AArch64 .text relocation record into (off sym-idx r-type r-addend).
xa_obj_elf_decode_a64_treloc(R, TextSz, LocalM, ExtIdxM) ->
    Off = xa_obj_tr_off(R),
    Kind = xa_obj_tr_kind(R),
    Skind = xa_obj_tr_skind(R),
    Sname = xa_obj_tr_sname(R),
    Addend = xa_obj_tr_addend(R),
    case ((Off < 0) orelse ((Off + 4) > TextSz) orelse (not ((Off band 3) =:= 0))) of
        true -> error(("xa-obj-elf-emit: AArch64 text reloc offset invalid/unaligned: " ++ al_str(Off)));
        false -> case ((Kind =:= 'a64-call26') orelse
            (Kind =:= "a64-call26") orelse
            (Kind =:= 'a64-jump26') orelse
            (Kind =:= "a64-jump26")) of
            true -> Rtype = case ((Kind =:= 'a64-call26') orelse (Kind =:= "a64-call26")) of
                true -> 283;
                false -> 282
            end,
            case ((Skind =:= ext) orelse (Skind =:= "ext")) of
                true ->
                    Sidx = xa_obj_elf_resolve_ext(Sname, ExtIdxM),
                    xa_obj_elf_chk_pic_addend(Addend, Sname),
                    [Off, Sidx, Rtype, Addend];
                false ->
                    Lr = xa_obj_elf_resolve_local(Skind, Sname, LocalM),
                    Ra = (al_cdr(Lr) + Addend),
                    xa_obj_elf_chk_pic_addend(Ra, Sname),
                    [Off, al_car(Lr), Rtype, Ra]
            end;
            false -> case ((Kind =:= 'a64-adrp') orelse
                (Kind =:= "a64-adrp") orelse
                (Kind =:= 'a64-add-lo12') orelse
                (Kind =:= "a64-add-lo12") orelse
                (Kind =:= 'a64-ldst64-lo12') orelse
                (Kind =:= "a64-ldst64-lo12") orelse
                (Kind =:= 'a64-ldst32-lo12') orelse
                (Kind =:= "a64-ldst32-lo12") orelse
                (Kind =:= 'a64-ldst16-lo12') orelse
                (Kind =:= "a64-ldst16-lo12") orelse
                (Kind =:= 'a64-ldst8-lo12') orelse
                (Kind =:= "a64-ldst8-lo12")) of
                true -> Lr_1 = xa_obj_elf_resolve_local(Skind, Sname, LocalM),
                Sidx_1 = al_car(Lr_1),
                Ra_1 = (al_cdr(Lr_1) + Addend),
                Rtype_1 = case ((Kind =:= 'a64-adrp') orelse (Kind =:= "a64-adrp")) of
                    true -> 275;
                    false -> case ((Kind =:= 'a64-add-lo12') orelse (Kind =:= "a64-add-lo12")) of
                        true -> 277;
                        false -> case ((Kind =:= 'a64-ldst64-lo12') orelse (Kind =:= "a64-ldst64-lo12")) of
                            true -> case (not ((Ra_1 band 7) =:= 0)) of
                                true -> error(("xa-obj-elf-emit: misaligned 8B target for a64-ldst64-lo12: " ++ Sname));
                                false -> 286
                            end;
                            false -> case ((Kind =:= 'a64-ldst32-lo12') orelse (Kind =:= "a64-ldst32-lo12")) of
                                true -> case (not ((Ra_1 band 3) =:= 0)) of
                                    true -> error(("xa-obj-elf-emit: misaligned 4B target for a64-ldst32-lo12: " ++ Sname));
                                    false -> 285
                                end;
                                false -> case ((Kind =:= 'a64-ldst16-lo12') orelse (Kind =:= "a64-ldst16-lo12")) of
                                    true -> case (not ((Ra_1 band 1) =:= 0)) of
                                        true -> error(("xa-obj-elf-emit: misaligned 2B target for a64-ldst16-lo12: " ++ Sname));
                                        false -> 284
                                    end;
                                    false -> 278
                                end
                            end
                        end
                    end
                end,
                xa_obj_elf_chk_pic_addend(Ra_1, Sname),
                [Off, Sidx_1, Rtype_1, Ra_1];
                false -> error(("xa-obj-elf-emit: unsupported AArch64 text reloc kind: " ++ al_str(Kind)))
            end
        end
    end.

%% Encode one AArch64 .text relocation record onto reversed .rela.text byte accumulator.
xa_obj_elf_emit_a64_treloc(R, TextSz, LocalM, ExtIdxM, Acc) ->
    D = xa_obj_elf_decode_a64_treloc(R, TextSz, LocalM, ExtIdxM),
    xa_obj_elf_push_rela(al_nth(0, D), al_nth(1, D), al_nth(2, D), al_nth(3, D), Acc).

%% Encode all .text relocations into reversed .rela.text byte list.
xa_obj_elf_emit_trelocs(Trelocs, IsX64, TextSz, LocalM, ExtIdxM, Acc) ->
    case (Trelocs =:= nil orelse Trelocs =:= []) of
        true -> Acc;
        false ->
            Nacc = case al_truthy(IsX64) of
                true -> xa_obj_elf_emit_x64_treloc(al_car(Trelocs), TextSz, LocalM, ExtIdxM, Acc);
                false -> xa_obj_elf_emit_a64_treloc(al_car(Trelocs), TextSz, LocalM, ExtIdxM, Acc)
            end,
            xa_obj_elf_emit_trelocs(al_cdr(Trelocs), IsX64, TextSz, LocalM, ExtIdxM, Nacc)
    end.

%% Stream all .text relocations into a flat .rela.text byte string in bounded 512-entry blocks.
xa_obj_elf_emit_trelocs_str(Trelocs, IsX64, TextSz, LocalM, ExtIdxM, RelaSt) ->
    case (Trelocs =:= nil orelse Trelocs =:= []) of
        true -> xa_obj_elf_blk_finish(RelaSt);
        false ->
            D = case al_truthy(IsX64) of
                true -> xa_obj_elf_decode_x64_treloc(al_car(Trelocs), TextSz, LocalM, ExtIdxM);
                false -> xa_obj_elf_decode_a64_treloc(al_car(Trelocs), TextSz, LocalM, ExtIdxM)
            end,
            Nst = xa_obj_elf_relablk_push(al_nth(0, D), al_nth(1, D), al_nth(2, D), al_nth(3, D), RelaSt),
            xa_obj_elf_emit_trelocs_str(al_cdr(Trelocs), IsX64, TextSz, LocalM, ExtIdxM, Nst)
    end.

%% Encode all .data 64-bit pointer relocations into reversed .rela.data byte list.
xa_obj_elf_emit_drelocs(Drelocs, Rtype, DataSz, LocalM, ExtIdxM, Acc) ->
    case (Drelocs =:= nil orelse Drelocs =:= []) of
        true -> Acc;
        false ->
            R = al_car(Drelocs),
            Off = xa_obj_dr_off(R),
            Skind = xa_obj_dr_skind(R),
            Sname = xa_obj_dr_sname(R),
            Addend = xa_obj_dr_addend(R),
            case ((Off < 0) orelse ((Off + 8) > DataSz)) of
                true -> error(("xa-obj-elf-emit: data reloc offset out of bounds: " ++ al_str(Off)));
                false ->
                    Nacc = case ((Skind =:= ext) orelse (Skind =:= "ext")) of
                        true -> xa_obj_elf_push_rela(Off, xa_obj_elf_resolve_ext(Sname, ExtIdxM), Rtype, Addend, Acc);
                        false ->
                            Lr = xa_obj_elf_resolve_local(Skind, Sname, LocalM),
                            xa_obj_elf_push_rela(Off, al_car(Lr), Rtype, (al_cdr(Lr) + Addend), Acc)
                    end,
                    xa_obj_elf_emit_drelocs(al_cdr(Drelocs), Rtype, DataSz, LocalM, ExtIdxM, Nacc)
            end
    end.

%% Stream all .data 64-bit pointer relocations into a flat .rela.data byte string in bounded 512-entry blocks.
xa_obj_elf_emit_drelocs_str(Drelocs, Rtype, DataSz, LocalM, ExtIdxM, RelaSt) ->
    case (Drelocs =:= nil orelse Drelocs =:= []) of
        true -> xa_obj_elf_blk_finish(RelaSt);
        false ->
            R = al_car(Drelocs),
            Off = xa_obj_dr_off(R),
            Skind = xa_obj_dr_skind(R),
            Sname = xa_obj_dr_sname(R),
            Addend = xa_obj_dr_addend(R),
            case ((Off < 0) orelse ((Off + 8) > DataSz)) of
                true -> error(("xa-obj-elf-emit: data reloc offset out of bounds: " ++ al_str(Off)));
                false ->
                    Nst = case ((Skind =:= ext) orelse (Skind =:= "ext")) of
                        true -> xa_obj_elf_relablk_push(Off, xa_obj_elf_resolve_ext(Sname, ExtIdxM), Rtype, Addend, RelaSt);
                        false ->
                            Lr = xa_obj_elf_resolve_local(Skind, Sname, LocalM),
                            xa_obj_elf_relablk_push(Off, al_car(Lr), Rtype, (al_cdr(Lr) + Addend), RelaSt)
                    end,
                    xa_obj_elf_emit_drelocs_str(al_cdr(Drelocs), Rtype, DataSz, LocalM, ExtIdxM, Nst)
            end
    end.

%% Encode the 64-byte Elf64_Ehdr for ET_REL onto reversed byte accumulator.
xa_obj_elf_push_ehdr(EMachine, Shoff, Shnum, Shstrndx, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(127, _Th1),
    _Th3 = al_cons(69, _Th2),
    _Th4 = al_cons(76, _Th3),
    _Th5 = al_cons(70, _Th4),
    _Th6 = al_cons(2, _Th5),
    _Th7 = al_cons(1, _Th6),
    _Th8 = al_cons(1, _Th7),
    _Th9 = al_cons(0, _Th8),
    _Th10 = xa_obj_elf_push_zeros(8, _Th9),
    _Th11 = xa_obj_elf_push_u16(1, _Th10),
    _Th12 = xa_obj_elf_push_u16(EMachine, _Th11),
    _Th13 = xa_obj_elf_push_u32(1, _Th12),
    _Th14 = xa_obj_elf_push_u64(0, _Th13),
    _Th15 = xa_obj_elf_push_u64(0, _Th14),
    _Th16 = xa_obj_elf_push_u64(Shoff, _Th15),
    _Th17 = xa_obj_elf_push_u32(0, _Th16),
    _Th18 = xa_obj_elf_push_u16(64, _Th17),
    _Th19 = xa_obj_elf_push_u16(0, _Th18),
    _Th20 = xa_obj_elf_push_u16(0, _Th19),
    _Th21 = xa_obj_elf_push_u16(64, _Th20),
    _Th22 = xa_obj_elf_push_u16(Shnum, _Th21),
    xa_obj_elf_push_u16(Shstrndx, _Th22).

%% Encode one 64-byte Elf64_Shdr entry onto reversed byte accumulator.
xa_obj_elf_push_shdr(ShName, ShType, ShFlags, ShAddr, ShOff, ShSize, ShLink, ShInfo, ShAlign, ShEntsz, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_elf_push_u32(ShName, _Th1),
    _Th3 = xa_obj_elf_push_u32(ShType, _Th2),
    _Th4 = xa_obj_elf_push_u64(ShFlags, _Th3),
    _Th5 = xa_obj_elf_push_u64(ShAddr, _Th4),
    _Th6 = xa_obj_elf_push_u64(ShOff, _Th5),
    _Th7 = xa_obj_elf_push_u64(ShSize, _Th6),
    _Th8 = xa_obj_elf_push_u32(ShLink, _Th7),
    _Th9 = xa_obj_elf_push_u32(ShInfo, _Th8),
    _Th10 = xa_obj_elf_push_u64(ShAlign, _Th9),
    xa_obj_elf_push_u64(ShEntsz, _Th10).

%% Return true if symbol name nm is a private assembler label (.L*) that should be omitted from .symtab
%% (keeping .Lxa_blk_* catch-return block symbols visible).
xa_obj_elf_private_lbl_p(Nm) ->
    ((al_len(Nm) >= 2) andalso
        (al_at(Nm, 0) =:= 46) andalso
        (al_at(Nm, 1) =:= 76) andalso
        (not ((al_len(Nm) >= 9) andalso (al_sub(Nm, 0, 9) =:= ".Lxa_blk_")))).

%% Filter out local-defs whose internal names are already exported in global-defs, plus private .L* labels,
%% so .symtab has no duplicate LOCAL+GLOBAL entries or trampoline label bloat.
xa_obj_elf_filter_locals(Defs, Gseen, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Defs),
            Nm = xa_obj_sym_name(D),
            xa_obj_elf_filter_locals(
                al_cdr(Defs),
                Gseen,
                case (maps:is_key(Nm, Gseen) orelse al_truthy(xa_obj_elf_private_lbl_p(Nm))) of
                    true -> Acc;
                    false -> al_cons(D, Acc)
                end
            )
    end.

%% True for a `func` symbol in .text that names a code entry (not a `.L*` block or private label).
xa_obj_elf_entry_func_p(D) ->
    Nm = xa_obj_sym_name(D),
    ((xa_obj_elf_sym_type(xa_obj_sym_kind(D)) =:= 2) andalso
        (xa_obj_elf_sec_shndx(xa_obj_sym_sec(D)) =:= 1) andalso
        is_list(Nm) andalso
        (not ((al_len(Nm) >= 1) andalso (al_at(Nm, 0) =:= 46)))).

%% Offsets of the code-entry `func` symbols of `defs`, prepended to `acc`.
xa_obj_elf_func_offs(Defs, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false -> case al_truthy(xa_obj_elf_entry_func_p(al_car(Defs))) of
            true -> xa_obj_elf_func_offs(al_cdr(Defs), al_cons(xa_obj_sym_off(al_car(Defs)), Acc));
            false -> xa_obj_elf_func_offs(al_cdr(Defs), Acc)
        end
    end.

%% Merge two ascending integer lists, dropping duplicates.
xa_obj_elf_merge_ints(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_rev_prepend(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_rev_prepend(Acc, A);
            false -> case (al_car(A) < al_car(B)) of
                true -> xa_obj_elf_merge_ints(al_cdr(A), B, al_cons(al_car(A), Acc));
                false -> case (al_car(A) > al_car(B)) of
                    true -> xa_obj_elf_merge_ints(A, al_cdr(B), al_cons(al_car(B), Acc));
                    false -> xa_obj_elf_merge_ints(al_cdr(A), al_cdr(B), al_cons(al_car(A), Acc))
                end
            end
        end
    end.

%% One pairwise merge pass over a list of ascending runs.
xa_obj_elf_merge_runs(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse(al_cons(al_car(Runs), Acc));
            false -> xa_obj_elf_merge_runs(
                al_cdr(al_cdr(Runs)),
                al_cons(xa_obj_elf_merge_ints(al_car(Runs), al_car(al_cdr(Runs)), nil), Acc)
            )
        end
    end.

%% Bottom-up merge sort of a run list down to one ascending run.
xa_obj_elf_sort_runs(Runs) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xa_obj_elf_sort_runs(xa_obj_elf_merge_runs(Runs, nil))
        end
    end.

%% Ascending, duplicate-free copy of the integer list `xs` (singleton runs merged bottom-up).
xa_obj_elf_sort_ints(Xs) ->
    xa_obj_elf_sort_runs(xa_obj_elf_singletons(Xs, nil)).

%% The singleton runs `((x) ...)` of list `xs`.
xa_obj_elf_singletons(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_obj_elf_singletons(al_cdr(Xs), al_cons([al_car(Xs)], Acc))
    end.

%% Map each offset of ascending list `starts` to the next one, the last to `end`.
xa_obj_elf_next_map(Starts, End, M) ->
    case (Starts =:= nil orelse Starts =:= []) of
        true -> M;
        false -> case al_null(al_cdr(Starts)) of
            true -> al_put(M, al_car(Starts), End);
            false -> xa_obj_elf_next_map(al_cdr(Starts), End, al_put(M, al_car(Starts), al_car(al_cdr(Starts))))
        end
    end.

%% `defs` with every zero-size code-entry `func` symbol sized up to the next code entry (or the end of .text), the
%% extent its DWARF `DW_AT_high_pc` covers; sized symbols, objects and block labels are kept as they are.
xa_obj_elf_size_funcs(Defs, Nxt, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Defs),
            Nx = case ((xa_obj_sym_size(D) =:= 0) andalso al_truthy(xa_obj_elf_entry_func_p(D))) of
                true -> maps:get(xa_obj_sym_off(D), Nxt, nil);
                false -> nil
            end,
            xa_obj_elf_size_funcs(
                al_cdr(Defs),
                Nxt,
                al_cons(case (is_number(Nx) andalso (Nx > xa_obj_sym_off(D))) of
                    true ->
                        xa_append_fast(
                            [al_nth(0, D), al_nth(1, D), al_nth(2, D), (Nx - xa_obj_sym_off(D)), al_nth(4, D)],
                            al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(D)))))
                        );
                    false -> D
                end, Acc)
            )
    end.

%% True when a symbol/reloc section tag denotes `.bss`.
% local
xa_obj_bss_sec_p(Sec) ->
    ((Sec =:= bss) orelse (Sec =:= "bss")).

%% True when `nm` is one of the standalone 16-byte-aligned runtime or static-quote `.bss` buffers moved by `xa-rt-bss-split`.
% local
xa_obj_rt_bss_prunable_p(Nm) ->
    (is_list(Nm) andalso
        ((Nm =:= "rt_actor_buckets") orelse
            (Nm =:= "rt_pool_l0_inline_job") orelse
            (Nm =:= "rt_pool_l1_inline_job") orelse
            (Nm =:= "rt_peer_buckets") orelse
            (Nm =:= "rt_conn_pend") orelse
            (Nm =:= "rt_hs_slots") orelse
            (Nm =:= "rt_unix_fd_tab") orelse
            (Nm =:= "rt_shm_tab") orelse
            (Nm =:= "rt_proc_tab") orelse
            (Nm =:= "rt_mmap_tab") orelse
            (Nm =:= "rt_uring_tab") orelse
            (Nm =:= "rt_pal_futex_table") orelse
            (Nm =:= "rt_lib_init_errbuf") orelse
            (Nm =:= "rt_lib_pool_thr") orelse
            (Nm =:= "xa_qs_cells"))).

%% Mark every target symbol referenced by `.text` relocations regardless of `skind` so no backend tagging quirk drops a `.bss` target.
% local
xa_obj_bss_treloc_refs(Trelocs, M) ->
    case (Trelocs =:= nil orelse Trelocs =:= []) of
        true -> M;
        false ->
            Nm = xa_obj_tr_sname(al_car(Trelocs)),
            xa_obj_bss_treloc_refs(
                al_cdr(Trelocs),
                case is_list(Nm) of
                    true -> al_put(M, Nm, true);
                    false -> M
                end
            )
    end.

%% Mark every target symbol referenced by `.data` relocations regardless of `skind` so no backend tagging quirk drops a `.bss` target.
% local
xa_obj_bss_dreloc_refs(Drelocs, M) ->
    case (Drelocs =:= nil orelse Drelocs =:= []) of
        true -> M;
        false ->
            Nm = xa_obj_dr_sname(al_car(Drelocs)),
            xa_obj_bss_dreloc_refs(
                al_cdr(Drelocs),
                case is_list(Nm) of
                    true -> al_put(M, Nm, true);
                    false -> M
                end
            )
    end.

%% True when any global symbol definition resides in `.bss`.
% local
xa_obj_has_bss_global_p(Gdefs) ->
    case (Gdefs =:= nil orelse Gdefs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_obj_bss_sec_p(xa_obj_sym_sec(al_car(Gdefs)))) of
            true -> true;
            false -> xa_obj_has_bss_global_p(al_cdr(Gdefs))
        end
    end.

%% Drop the first `n` elements of list `xs`.
% local
xa_obj_bss_drop(Xs, N) ->
    case ((N =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> Xs;
        false -> xa_obj_bss_drop(al_cdr(Xs), al_wrap((N - 1)))
    end.

%% Partition local-defs into `(non-bss base-sym bss-syms)`, or `nil` if any non-base `.bss` symbol is not prunable.
% local
xa_obj_split_bss_locals(Locals, NonBss, BaseSym, BssSyms) ->
    case (Locals =:= nil orelse Locals =:= []) of
        true -> [lists:reverse(NonBss), BaseSym, BssSyms];
        false ->
            S = al_car(Locals),
            case (not al_truthy(xa_obj_bss_sec_p(xa_obj_sym_sec(S)))) of
                true -> xa_obj_split_bss_locals(al_cdr(Locals), al_cons(S, NonBss), BaseSym, BssSyms);
                false ->
                    Nm = xa_obj_sym_name(S),
                    case ((Nm =:= "xa_bss_base") andalso (xa_obj_sym_off(S) =:= 0) andalso (xa_obj_sym_size(S) =:= 0)) of
                        true -> xa_obj_split_bss_locals(al_cdr(Locals), NonBss, S, BssSyms);
                        false -> case al_truthy(xa_obj_rt_bss_prunable_p(Nm)) of
                            true -> xa_obj_split_bss_locals(al_cdr(Locals), NonBss, BaseSym, al_cons(S, BssSyms));
                            false -> nil
                        end
                    end
            end
    end.

%% Tail-recursively insert `.bss` symbol `sym` into offset-ascending list `sorted`.
% local
xa_obj_bss_insert(Sym, Sorted, RevPfx) ->
    case ((Sorted =:= nil orelse Sorted =:= []) orelse
        (xa_obj_sym_off(Sym) =< xa_obj_sym_off(al_car(Sorted)))) of
        true -> xa_rev_prepend(RevPfx, al_cons(Sym, Sorted));
        false -> xa_obj_bss_insert(Sym, al_cdr(Sorted), al_cons(al_car(Sorted), RevPfx))
    end.

%% Sort prunable `.bss` symbols in ascending section-offset order.
% local
xa_obj_bss_sort(Syms, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false -> xa_obj_bss_sort(al_cdr(Syms), xa_obj_bss_insert(al_car(Syms), Acc, nil))
    end.

%% Compact contiguous 16-byte-aligned runtime `.bss` symbols, dropping unreferenced tables; returns `(new-bss-sz . kept)` or `nil`.
% local
xa_obj_compact_bss_syms(Sorted, BssSz, RefM, PrevEnd, NewOff, Acc) ->
    case (Sorted =:= nil orelse Sorted =:= []) of
        true ->
            case (PrevEnd =:= BssSz) of
                true -> al_cons(NewOff, lists:reverse(Acc));
                false -> nil
            end;
        false ->
            S = al_car(Sorted),
            Off = xa_obj_sym_off(S),
            NextOff = case al_pairp(al_cdr(Sorted)) of
                true -> xa_obj_sym_off(al_car(al_cdr(Sorted)));
                false -> BssSz
            end,
            Span = al_wrap((NextOff - Off)),
            OrigSz = xa_obj_sym_size(S),
            case ((not (Off =:= PrevEnd)) orelse
                (Span =< 0) orelse
                (not ((Span band 15) =:= 0)) orelse
                (OrigSz < 0) orelse
                (OrigSz > Span)) of
                true -> nil;
                false -> case maps:is_key(xa_obj_sym_name(S), RefM) of
                    true -> S1 = xa_append_fast([al_nth(0, S), al_nth(1, S), NewOff, OrigSz, al_nth(4, S)], xa_obj_bss_drop(S, 5)),
                    xa_obj_compact_bss_syms(
                        al_cdr(Sorted),
                        BssSz,
                        RefM,
                        NextOff,
                        al_wrap((NewOff + Span)),
                        al_cons(S1, Acc)
                    );
                    false -> xa_obj_compact_bss_syms(al_cdr(Sorted), BssSz, RefM, NextOff, NewOff, Acc)
                end
            end
    end.

%% Prune unreferenced standalone runtime `.bss` buffers from a `--lib` ObjBundle before ELF64, Mach-O, or PE/COFF
%% emission (other objects keep the full runtime `.bss`). Fails closed (returning `bundle` unchanged) if `xa_bss_base`
%% is referenced, any global lies in `.bss`, or any non-runtime `.bss` layout is present.
xa_obj_prune_bss_bundle(Bundle) ->
    BssSz = xa_obj_b_bss(Bundle),
    Trelocs = xa_obj_b_trelocs(Bundle),
    Drelocs = xa_obj_b_drelocs(Bundle),
    LocalDefs = xa_obj_b_locals(Bundle),
    GlobalDefs = xa_obj_b_globals(Bundle),
    case ((not al_truthy(xa_obj_b_lib_p(Bundle))) orelse
        (not is_number(BssSz)) orelse
        (BssSz =< 0) orelse
        al_truthy(xa_obj_has_bss_global_p(GlobalDefs))) of
        true -> Bundle;
        false ->
            RefM = xa_obj_bss_dreloc_refs(Drelocs, xa_obj_bss_treloc_refs(Trelocs, #{})),
            case maps:is_key("xa_bss_base", RefM) of
                true -> Bundle;
                false ->
                    Sp = xa_obj_split_bss_locals(LocalDefs, nil, nil, nil),
                    case ((Sp =:= nil orelse Sp =:= []) orelse al_null(al_nth(2, Sp))) of
                        true -> Bundle;
                        false ->
                            Res = xa_obj_compact_bss_syms(xa_obj_bss_sort(al_nth(2, Sp), nil), BssSz, RefM, 0, 0, nil),
                            case ((Res =:= nil orelse Res =:= []) orelse (al_car(Res) =:= BssSz)) of
                                true -> Bundle;
                                false ->
                                    BaseSym = al_nth(1, Sp),
                                    BssDefs = case (BaseSym =:= nil orelse BaseSym =:= []) of
                                        true -> al_cdr(Res);
                                        false -> al_cons(BaseSym, al_cdr(Res))
                                    end,
                                    NewLocals = xa_append_fast(al_nth(0, Sp), BssDefs),
                                    Tail = xa_obj_bss_drop(Bundle, 15),
                                    xa_append_fast(
                                        xa_obj_mk_bundle(
                                            xa_obj_b_arch(Bundle),
                                            xa_obj_b_os(Bundle),
                                            xa_obj_b_fmt(Bundle),
                                            xa_obj_b_lib_p(Bundle),
                                            xa_obj_b_lib_pfx(Bundle),
                                            xa_obj_b_minos(Bundle),
                                            xa_obj_b_sdk(Bundle),
                                            xa_obj_b_text(Bundle),
                                            xa_obj_b_data(Bundle),
                                            al_car(Res),
                                            Trelocs,
                                            Drelocs,
                                            NewLocals,
                                            GlobalDefs,
                                            xa_obj_b_exts(Bundle)
                                        ),
                                        Tail
                                    )
                            end
                    end
            end
    end.

%% Emit a standard ELF64 relocatable object (ET_REL) as one flat byte string from an ObjBundle (x86-64 or AArch64).
%% Sections, relocations, symbols, and strings stream into bounded string blocks to avoid per-byte cons OOM on large objects.
xa_obj_elf_emit(Bundle0) ->
    Bundle = xa_obj_prune_bss_bundle(Bundle0),
    Arch = xa_obj_b_arch(Bundle),
    TextP = xa_obj_b_text(Bundle),
    DataP = xa_obj_b_data(Bundle),
    BssSz = xa_obj_b_bss(Bundle),
    Trelocs = xa_obj_b_trelocs(Bundle),
    Drelocs = xa_obj_b_drelocs(Bundle),
    LocalDefs = xa_obj_b_locals(Bundle),
    GlobalDefs = xa_obj_b_globals(Bundle),
    RawExts = xa_obj_b_exts(Bundle),
    IsX64 = (Arch =:= "x86-64"),
    IsA64 = (Arch =:= "aarch64"),
    EMachine = case al_truthy(IsX64) of
        true -> 62;
        false -> case al_truthy(IsA64) of
            true -> 183;
            false -> error(("xa-obj-elf-emit: unsupported arch " ++ al_str(Arch)))
        end
    end,
    TextStr = xa_obj_elf_payload_str(TextP),
    DataStr = xa_obj_elf_payload_str(DataP),
    TextSz = al_len(TextStr),
    DataSz = al_len(DataStr),
    _ = case ((BssSz < 0) orelse
        (TextSz > 2147483647) orelse
        (DataSz > 2147483647) orelse
        (BssSz > 2147483647)) of
        true -> error("xa-obj-elf-emit: section size exceeds small-PIC 2 GiB limit");
        false -> true
    end,
    ExtSyms = xa_obj_elf_sort_unique_strs(RawExts, nil),
    LocalM = xa_obj_elf_index_locals(LocalDefs, TextSz, DataSz, BssSz, #{}),
    Gseen = xa_obj_elf_check_globals(GlobalDefs, TextSz, DataSz, BssSz, #{}),
    _ = xa_obj_elf_check_exts(ExtSyms, Gseen),
    Nxt = xa_obj_elf_next_map(
        xa_obj_elf_sort_ints(xa_obj_elf_func_offs(LocalDefs, xa_obj_elf_func_offs(GlobalDefs, nil))),
        TextSz,
        #{}
    ),
    EmitLocals = xa_obj_elf_size_funcs(xa_obj_elf_filter_locals(LocalDefs, Gseen, nil), Nxt, nil),
    StrSt0 = [#{}, 1, [bytes_byte(0)], 1, nil],
    Sym0 = begin
        _Th1 = [nil, 0, nil],
        _Th2 = xa_obj_elf_symblk_push(0, 0, 0, 0, 0, 0, _Th1),
        _Th3 = xa_obj_elf_symblk_push(0, 3, 0, 1, 0, 0, _Th2),
        _Th4 = xa_obj_elf_symblk_push(0, 3, 0, 2, 0, 0, _Th3),
        xa_obj_elf_symblk_push(0, 3, 0, 3, 0, 0, _Th4)
    end,
    LocR = xa_obj_elf_emit_def_syms_blk(EmitLocals, 0, Sym0, StrSt0),
    FirstGlobal = al_wrap((4 + xa_list_len(EmitLocals))),
    GlobR = xa_obj_elf_emit_def_syms_blk(
        xa_obj_elf_size_funcs(GlobalDefs, Nxt, nil),
        1,
        al_car(LocR),
        al_cdr(LocR)
    ),
    ExtStart = al_wrap((FirstGlobal + xa_list_len(GlobalDefs))),
    ExtR = xa_obj_elf_emit_ext_syms_blk(ExtSyms, ExtStart, #{}, al_car(GlobR), al_cdr(GlobR)),
    ExtIdxM = al_nth(0, ExtR),
    SymStr = xa_obj_elf_blk_finish(al_nth(1, ExtR)),
    StrStFinal = al_nth(2, ExtR),
    StrSz = al_nth(1, StrStFinal),
    StrStr = xa_obj_elf_strtab_finish(StrStFinal),
    SymSz = al_len(SymStr),
    RtStr = xa_obj_elf_emit_trelocs_str(Trelocs, IsX64, TextSz, LocalM, ExtIdxM, [nil, 0, nil]),
    RdStr = xa_obj_elf_emit_drelocs_str(
        Drelocs,
        case al_truthy(IsX64) of
            true -> 1;
            false -> 257
        end,
        DataSz,
        LocalM,
        ExtIdxM,
        [nil, 0, nil]
    ),
    RtSz = al_len(RtStr),
    RdSz = al_len(RdStr),
    ShstrRev = begin
        _Th1_1 = [0],
        _Th2_1 = xa_obj_elf_push_cstr(".text", _Th1_1),
        _Th3_1 = xa_obj_elf_push_cstr(".data", _Th2_1),
        _Th4_1 = xa_obj_elf_push_cstr(".bss", _Th3_1),
        _Th5 = xa_obj_elf_push_cstr(".rela.text", _Th4_1),
        _Th6 = xa_obj_elf_push_cstr(".rela.data", _Th5),
        _Th7 = xa_obj_elf_push_cstr(".symtab", _Th6),
        _Th8 = xa_obj_elf_push_cstr(".strtab", _Th7),
        _Th9 = xa_obj_elf_push_cstr(".shstrtab", _Th8),
        xa_obj_elf_push_cstr(".note.GNU-stack", _Th9)
    end,
    ShstrStr = xa_obj_elf_blist_str_loop(lists:reverse(ShstrRev), nil, 0, nil),
    ShstrSz = al_len(ShstrStr),
    TextOff = 64,
    DataOff = xa_obj_elf_align(al_wrap((TextOff + TextSz)), 16),
    PadText = al_wrap((DataOff - al_wrap((TextOff + TextSz)))),
    AfterData = al_wrap((DataOff + DataSz)),
    BssOff = xa_obj_elf_align(AfterData, 16),
    RtOff = xa_obj_elf_align(AfterData, 8),
    PadRt = al_wrap((RtOff - AfterData)),
    RdOff = al_wrap((RtOff + RtSz)),
    SymOff = al_wrap((RdOff + RdSz)),
    StrOff = al_wrap((SymOff + SymSz)),
    ShstrOff = al_wrap((StrOff + StrSz)),
    GnustackOff = al_wrap((ShstrOff + ShstrSz)),
    ShdrOff = xa_obj_elf_align(GnustackOff, 8),
    PadShdr = al_wrap((ShdrOff - GnustackOff)),
    EhdrStr = xa_obj_elf_blist_str_loop(
        lists:reverse(xa_obj_elf_push_ehdr(EMachine, ShdrOff, 10, 8, nil)),
        nil,
        0,
        nil
    ),
    ShdrRev = begin
        _Th1_2 = nil,
        _Th2_2 = xa_obj_elf_push_shdr(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, _Th1_2),
        _Th3_2 = xa_obj_elf_push_shdr(1, 1, 6, 0, TextOff, TextSz, 0, 0, 32, 0, _Th2_2),
        _Th4_2 = xa_obj_elf_push_shdr(7, 1, 3, 0, DataOff, DataSz, 0, 0, 16, 0, _Th3_2),
        _Th5_1 = xa_obj_elf_push_shdr(13, 8, 3, 0, BssOff, BssSz, 0, 0, 16, 0, _Th4_2),
        _Th6_1 = xa_obj_elf_push_shdr(18, 4, 64, 0, RtOff, RtSz, 6, 1, 8, 24, _Th5_1),
        _Th7_1 = xa_obj_elf_push_shdr(29, 4, 64, 0, RdOff, RdSz, 6, 2, 8, 24, _Th6_1),
        _Th8_1 = xa_obj_elf_push_shdr(40, 2, 0, 0, SymOff, SymSz, 7, FirstGlobal, 8, 24, _Th7_1),
        _Th9_1 = xa_obj_elf_push_shdr(48, 3, 0, 0, StrOff, StrSz, 0, 0, 1, 0, _Th8_1),
        _Th10 = xa_obj_elf_push_shdr(56, 3, 0, 0, ShstrOff, ShstrSz, 0, 0, 1, 0, _Th9_1),
        xa_obj_elf_push_shdr(66, 1, 0, 0, GnustackOff, 0, 0, 0, 1, 0, _Th10)
    end,
    ShdrStr = xa_obj_elf_blist_str_loop(lists:reverse(ShdrRev), nil, 0, nil),
    bytes_concat(
        [
            EhdrStr,
            TextStr,
            xa_obj_elf_zeros_str(PadText),
            DataStr,
            xa_obj_elf_zeros_str(PadRt),
            RtStr,
            RdStr,
            SymStr,
            StrStr,
            ShstrStr,
            xa_obj_elf_zeros_str(PadShdr),
            ShdrStr
        ]
    ).

%% Convert a list of byte integers (0..255) into a list of 1-byte strings for bytes-concat.
xa_obj_bytes_to_strs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_obj_bytes_to_strs(al_cdr(Xs), al_cons(bytes_byte(al_car(Xs)), Acc))
    end.

%% Write a raw object binary string (or byte list, streamed in bounded 4 KiB blocks) directly to disk at path.
% !caps: !fs-rw
xa_obj_write_file(Path, ByteList) ->
    Bin = case is_list(ByteList) of
        true -> ByteList;
        false -> xa_obj_elf_blist_str_loop(ByteList, nil, 0, nil)
    end,
    write_file(Path, Bin).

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

