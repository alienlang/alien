% [Alien pure view (erlang) | 83 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xa_obj_mk_bundle/15, xa_obj_b_arch/1, xa_obj_b_os/1, xa_obj_b_fmt/1, xa_obj_b_lib_p/1, xa_obj_b_lib_pfx/1, xa_obj_b_minos/1, xa_obj_b_sdk/1, xa_obj_b_text/1, xa_obj_b_data/1, xa_obj_b_bss/1, xa_obj_b_trelocs/1, xa_obj_b_drelocs/1, xa_obj_b_locals/1, xa_obj_b_globals/1, xa_obj_b_exts/1, xa_obj_mk_treloc/6, xa_obj_tr_off/1, xa_obj_tr_kind/1, xa_obj_tr_skind/1, xa_obj_tr_sname/1, xa_obj_tr_addend/1, xa_obj_tr_nextoff/1, xa_obj_mk_dreloc/4, xa_obj_dr_off/1, xa_obj_dr_skind/1, xa_obj_dr_sname/1, xa_obj_dr_addend/1, xa_obj_mk_sym/5, xa_obj_sym_name/1, xa_obj_sym_sec/1, xa_obj_sym_off/1, xa_obj_sym_size/1, xa_obj_sym_kind/1, xa_obj_sym_display_name/1, xa_obj_lbl_name/1, xa_obj_lbl_off/2, xa_obj_num_lbl_def/5, xa_obj_map_num_trelocs/6, xa_obj_map_num_drelocs/6, xa_obj_elf_stream/0, xa_obj_elf_close_block/2, xa_obj_elf_push/2, xa_obj_elf_finish/1, xa_obj_elf_push_u8/2, xa_obj_elf_push_u16/2, xa_obj_elf_push_u32/2, xa_obj_elf_push_u64/2, xa_obj_elf_zeros/1, xa_obj_elf_push_cstr/2, xa_obj_elf_pack4/4, xa_obj_elf_list_stream/2, xa_obj_elf_vec_stream/4, xa_obj_elf_payload_len/1, xa_obj_elf_payload_str/1, xa_obj_elf_align/2, xa_obj_elf_sec_shndx/1, xa_obj_elf_sec_size/4, xa_obj_elf_sym_type/1, xa_obj_elf_insert_sorted/3, xa_obj_elf_sort_unique_strs/2, xa_obj_elf_index_locals/5, xa_obj_elf_check_globals/5, xa_obj_elf_check_exts/2, xa_obj_elf_strtab_add/2, xa_obj_elf_push_sym/7, xa_obj_elf_emit_def_syms/4, xa_obj_elf_emit_ext_syms/5, xa_obj_elf_push_rela/5, xa_obj_elf_chk_pic_addend/2, xa_obj_elf_resolve_local/3, xa_obj_elf_resolve_ext/2, xa_obj_elf_emit_x64_treloc/5, xa_obj_elf_emit_a64_treloc/5, xa_obj_elf_emit_trelocs/6, xa_obj_elf_emit_drelocs/6, xa_obj_elf_push_ehdr/5, xa_obj_elf_push_shdr/11, xa_obj_elf_private_lbl_p/1, xa_obj_elf_filter_locals/3, xa_obj_elf_emit/1, xa_obj_bytes_to_strs/2, xa_obj_write_file/2]).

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

%% Start a stream of packed strings as (pending byte count, reversed chunks, reversed flat blocks).
xa_obj_elf_stream() ->
    [0, nil, nil].

%% Close the pending block so only flat strings survive beyond the 4 KiB window.
xa_obj_elf_close_block(Chunks, Blocks) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> Blocks;
        false -> al_cons(bytes_concat(lists:reverse(Chunks)), Blocks)
    end.

%% Append a packed field, keeping strings of at least 4 KiB as standalone blocks without copying.
xa_obj_elf_push(S, Acc) ->
    N = al_len(S),
    Used = al_car(Acc),
    Chunks = al_car(al_cdr(Acc)),
    Blocks = al_nth(2, Acc),
    case (N >= 4096) of
        true -> [0, nil, al_cons(S, xa_obj_elf_close_block(Chunks, Blocks))];
        false -> case (al_wrap((Used + N)) > 4096) of
            true -> [N, [S], xa_obj_elf_close_block(Chunks, Blocks)];
            false -> [al_wrap((Used + N)), al_cons(S, Chunks), Blocks]
        end
    end.

%% Flatten a completed stream in file order, including the partial last block.
xa_obj_elf_finish(Acc) ->
    bytes_concat(lists:reverse(xa_obj_elf_close_block(al_car(al_cdr(Acc)), al_nth(2, Acc)))).

%% Append an unsigned 8-bit field to the stream.
xa_obj_elf_push_u8(V, Acc) ->
    xa_obj_elf_push(bytes_byte((V band 255)), Acc).

%% Append a little-endian 16-bit field to the stream.
xa_obj_elf_push_u16(V, Acc) ->
    xa_obj_elf_push(al_sub(bytes_u32((V band 65535)), 0, 2), Acc).

%% Append a little-endian 32-bit field to the stream.
xa_obj_elf_push_u32(V, Acc) ->
    xa_obj_elf_push(bytes_u32((V band 4294967295)), Acc).

%% Append a little-endian 64-bit field, including two's-complement relocation addends.
xa_obj_elf_push_u64(V, Acc) ->
    U = case ((V >= -1152921504606846976) andalso (V =< 1152921504606846975)) of
        true -> V;
        false -> al_mod(V, 18446744073709551616)
    end,
    xa_obj_elf_push(bytes_u64(U), Acc).

%% Return zero padding for an ELF alignment of at most 16 bytes.
xa_obj_elf_zeros(N) ->
    al_sub(bytes_concat([bytes_u64(0), bytes_u64(0)]), 0, N).

%% Append string bytes with their ELF string-table terminator.
xa_obj_elf_push_cstr(S, Acc) ->
    xa_obj_elf_push_u8(0, xa_obj_elf_push(S, Acc)).

%% Pack four payload byte integers per chunk, matching the Mach-O block emitter.
xa_obj_elf_pack4(A, B, C, D) ->
    bytes_u32(((A band 255) bor (al_wrap(((B band 255) bsl 8)) bor (al_wrap(((C band 255) bsl 16)) bor al_wrap(((D band 255) bsl 24)))))).

%% Pack a list directly into flat blocks without copying the source list.
xa_obj_elf_list_stream(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_obj_elf_finish(Acc);
        false -> case ((not al_null(al_cdr(Xs))) andalso
            (not al_null(al_cdr(al_cdr(Xs)))) andalso
            (not al_null(al_cdr(al_cdr(al_cdr(Xs)))))) of
            true -> xa_obj_elf_list_stream(
                al_cdr(al_cdr(al_cdr(al_cdr(Xs)))),
                xa_obj_elf_push(
                    xa_obj_elf_pack4(
                        al_car(Xs),
                        al_car(al_cdr(Xs)),
                        al_car(al_cdr(al_cdr(Xs))),
                        al_car(al_cdr(al_cdr(al_cdr(Xs))))
                    ),
                    Acc
                )
            );
            false -> xa_obj_elf_list_stream(al_cdr(Xs), xa_obj_elf_push_u8(al_car(Xs), Acc))
        end
    end.

%% Pack vector bytes directly, without first building a byte list.
xa_obj_elf_vec_stream(V, I, N, Acc) ->
    case (I >= N) of
        true -> xa_obj_elf_finish(Acc);
        false -> case (al_wrap((I + 4)) =< N) of
            true -> xa_obj_elf_vec_stream(
                V,
                al_wrap((I + 4)),
                N,
                xa_obj_elf_push(
                    xa_obj_elf_pack4(
                        al_at(V, I),
                        al_at(V, al_wrap((I + 1))),
                        al_at(V, al_wrap((I + 2))),
                        al_at(V, al_wrap((I + 3)))
                    ),
                    Acc
                )
            );
            false -> xa_obj_elf_vec_stream(V, al_wrap((I + 1)), N, xa_obj_elf_push_u8(al_at(V, I), Acc))
        end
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

%% Reuse binary strings and flatten list or vector payloads in bounded blocks.
xa_obj_elf_payload_str(P) ->
    case (P =:= nil orelse P =:= []) of
        true -> "";
        false -> case is_list(P) of
            true -> P;
            false -> case (is_list(P) andalso P =/= []) of
                true -> xa_obj_elf_list_stream(P, xa_obj_elf_stream());
                false -> case (is_tuple(P) andalso element(1, P) =:= al_vec) of
                    true -> xa_obj_elf_vec_stream(P, 0, al_len(P), xa_obj_elf_stream());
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

%% Intern a symbol name into the .strtab builder state (off-map next-off stream).
xa_obj_elf_strtab_add(S, St) ->
    Om = al_car(St),
    Hit = maps:get(S, Om, nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, St);
        false ->
            Off = al_car(al_cdr(St)),
            Stream = xa_obj_elf_push_cstr(S, al_nth(2, St)),
            Noff = al_wrap((Off + al_wrap((al_len(S) + 1)))),
            [Off | [al_put(Om, S, Off), Noff, Stream]]
    end.

%% Encode one 24-byte Elf64_Sym entry into the symbol stream.
xa_obj_elf_push_sym(StName, StInfo, StOther, StShndx, StValue, StSize, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_elf_push_u32(StName, _Th1),
    _Th3 = xa_obj_elf_push_u8(StInfo, _Th2),
    _Th4 = xa_obj_elf_push_u8(StOther, _Th3),
    _Th5 = xa_obj_elf_push_u16(StShndx, _Th4),
    _Th6 = xa_obj_elf_push_u64(StValue, _Th5),
    xa_obj_elf_push_u64(StSize, _Th6).

%% Append defined symbols to .symtab and .strtab, returning the symbol stream followed by the string-table state.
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

%% Encode one 24-byte Elf64_Rela entry into the relocation stream.
xa_obj_elf_push_rela(ROff, SymIdx, RType, RAddend, Acc) ->
    RInfo = ((SymIdx * 4294967296) + RType),
    _Th1 = Acc,
    _Th2 = xa_obj_elf_push_u64(ROff, _Th1),
    _Th3 = xa_obj_elf_push_u64(RInfo, _Th2),
    xa_obj_elf_push_u64(RAddend, _Th3).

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

%% Validate and append one x86-64 .text relocation to the .rela.text stream.
xa_obj_elf_emit_x64_treloc(R, TextSz, LocalM, ExtIdxM, Acc) ->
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
                    xa_obj_elf_push_rela(Off, Sidx, 4, Ra, Acc);
                false ->
                    Lr = xa_obj_elf_resolve_local(Skind, Sname, LocalM),
                    Ra_1 = al_wrap(((al_cdr(Lr) + Addend) - Delta)),
                    xa_obj_elf_chk_pic_addend(Ra_1, Sname),
                    xa_obj_elf_push_rela(Off, al_car(Lr), 4, Ra_1, Acc)
            end;
            false -> case ((Kind =:= 'x64-pc32') orelse (Kind =:= "x64-pc32")) of
                true -> case ((Skind =:= ext) orelse (Skind =:= "ext")) of
                    true ->
                        Sidx_1 = xa_obj_elf_resolve_ext(Sname, ExtIdxM),
                        Ra_2 = al_wrap((Addend - Delta)),
                        xa_obj_elf_chk_pic_addend(Ra_2, Sname),
                        xa_obj_elf_push_rela(Off, Sidx_1, 2, Ra_2, Acc);
                    false ->
                        Lr_1 = xa_obj_elf_resolve_local(Skind, Sname, LocalM),
                        Ra_3 = al_wrap(((al_cdr(Lr_1) + Addend) - Delta)),
                        xa_obj_elf_chk_pic_addend(Ra_3, Sname),
                        xa_obj_elf_push_rela(Off, al_car(Lr_1), 2, Ra_3, Acc)
                end;
                false -> error(("xa-obj-elf-emit: unsupported x86-64 text reloc kind: " ++ al_str(Kind)))
            end
        end
    end.

%% Validate and append one AArch64 .text relocation to the .rela.text stream.
xa_obj_elf_emit_a64_treloc(R, TextSz, LocalM, ExtIdxM, Acc) ->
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
            Sidx = case ((Skind =:= ext) orelse (Skind =:= "ext")) of
                true -> xa_obj_elf_resolve_ext(Sname, ExtIdxM);
                false -> al_car(xa_obj_elf_resolve_local(Skind, Sname, LocalM))
            end,
            Ra = case ((Skind =:= ext) orelse (Skind =:= "ext")) of
                true -> Addend;
                false -> (al_cdr(xa_obj_elf_resolve_local(Skind, Sname, LocalM)) + Addend)
            end,
            xa_obj_elf_chk_pic_addend(Ra, Sname),
            xa_obj_elf_push_rela(Off, Sidx, Rtype, Ra, Acc);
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
                true -> Lr = xa_obj_elf_resolve_local(Skind, Sname, LocalM),
                Sidx_1 = al_car(Lr),
                Ra_1 = (al_cdr(Lr) + Addend),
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
                xa_obj_elf_push_rela(Off, Sidx_1, Rtype_1, Ra_1, Acc);
                false -> error(("xa-obj-elf-emit: unsupported AArch64 text reloc kind: " ++ al_str(Kind)))
            end
        end
    end.

%% Stream all .text relocations in input order.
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

%% Stream all .data pointer relocations in input order.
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

%% Encode the 64-byte ET_REL header, including the ELF64 little-endian identification.
xa_obj_elf_push_ehdr(EMachine, Shoff, Shnum, Shstrndx, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_elf_push_u32(1179403647, _Th1),
    _Th3 = xa_obj_elf_push_u32(65794, _Th2),
    _Th4 = xa_obj_elf_push(xa_obj_elf_zeros(8), _Th3),
    _Th5 = xa_obj_elf_push_u16(1, _Th4),
    _Th6 = xa_obj_elf_push_u16(EMachine, _Th5),
    _Th7 = xa_obj_elf_push_u32(1, _Th6),
    _Th8 = xa_obj_elf_push_u64(0, _Th7),
    _Th9 = xa_obj_elf_push_u64(0, _Th8),
    _Th10 = xa_obj_elf_push_u64(Shoff, _Th9),
    _Th11 = xa_obj_elf_push_u32(0, _Th10),
    _Th12 = xa_obj_elf_push_u16(64, _Th11),
    _Th13 = xa_obj_elf_push_u16(0, _Th12),
    _Th14 = xa_obj_elf_push_u16(0, _Th13),
    _Th15 = xa_obj_elf_push_u16(64, _Th14),
    _Th16 = xa_obj_elf_push_u16(Shnum, _Th15),
    xa_obj_elf_push_u16(Shstrndx, _Th16).

%% Encode one 64-byte Elf64_Shdr entry into the section header stream.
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

%% Emit a flat ELF64 relocatable object string from an x86-64 or AArch64 ObjBundle.
xa_obj_elf_emit(Bundle) ->
    Arch = xa_obj_b_arch(Bundle),
    IsX64 = (Arch =:= "x86-64"),
    IsA64 = (Arch =:= "aarch64"),
    EMachine = case al_truthy(IsX64) of
        true -> 62;
        false -> case al_truthy(IsA64) of
            true -> 183;
            false -> error(("xa-obj-elf-emit: unsupported arch " ++ al_str(Arch)))
        end
    end,
    TextP = xa_obj_b_text(Bundle),
    DataP = xa_obj_b_data(Bundle),
    TextSz = xa_obj_elf_payload_len(TextP),
    DataSz = xa_obj_elf_payload_len(DataP),
    BssSz = xa_obj_b_bss(Bundle),
    _ = case ((BssSz < 0) orelse
        (TextSz > 2147483647) orelse
        (DataSz > 2147483647) orelse
        (BssSz > 2147483647)) of
        true -> error("xa-obj-elf-emit: section size exceeds small-PIC 2 GiB limit");
        false -> true
    end,
    LocalDefs = xa_obj_b_locals(Bundle),
    GlobalDefs = xa_obj_b_globals(Bundle),
    ExtSyms = xa_obj_elf_sort_unique_strs(xa_obj_b_exts(Bundle), nil),
    LocalM = xa_obj_elf_index_locals(LocalDefs, TextSz, DataSz, BssSz, #{}),
    Gseen = xa_obj_elf_check_globals(GlobalDefs, TextSz, DataSz, BssSz, #{}),
    _ = xa_obj_elf_check_exts(ExtSyms, Gseen),
    EmitLocals = xa_obj_elf_filter_locals(LocalDefs, Gseen, nil),
    StrSt0 = [#{}, 1, xa_obj_elf_push_u8(0, xa_obj_elf_stream())],
    Sym0 = begin
        _Th1 = xa_obj_elf_stream(),
        _Th2 = xa_obj_elf_push_sym(0, 0, 0, 0, 0, 0, _Th1),
        _Th3 = xa_obj_elf_push_sym(0, 3, 0, 1, 0, 0, _Th2),
        _Th4 = xa_obj_elf_push_sym(0, 3, 0, 2, 0, 0, _Th3),
        xa_obj_elf_push_sym(0, 3, 0, 3, 0, 0, _Th4)
    end,
    LocR = xa_obj_elf_emit_def_syms(EmitLocals, 0, Sym0, StrSt0),
    FirstGlobal = al_wrap((4 + xa_list_len(EmitLocals))),
    GlobR = xa_obj_elf_emit_def_syms(GlobalDefs, 1, al_car(LocR), al_cdr(LocR)),
    ExtStart = al_wrap((FirstGlobal + xa_list_len(GlobalDefs))),
    ExtR = xa_obj_elf_emit_ext_syms(ExtSyms, ExtStart, #{}, al_car(GlobR), al_cdr(GlobR)),
    ExtIdxM = al_nth(0, ExtR),
    SymBytes = xa_obj_elf_finish(al_nth(1, ExtR)),
    StrStFinal = al_nth(2, ExtR),
    StrBytes = xa_obj_elf_finish(al_nth(2, StrStFinal)),
    StrSz = al_len(StrBytes),
    SymSz = al_len(SymBytes),
    RtBytes = xa_obj_elf_finish(
        xa_obj_elf_emit_trelocs(
            xa_obj_b_trelocs(Bundle),
            IsX64,
            TextSz,
            LocalM,
            ExtIdxM,
            xa_obj_elf_stream()
        )
    ),
    RdBytes = xa_obj_elf_finish(
        xa_obj_elf_emit_drelocs(
            xa_obj_b_drelocs(Bundle),
            case al_truthy(IsX64) of
                true -> 1;
                false -> 257
            end,
            DataSz,
            LocalM,
            ExtIdxM,
            xa_obj_elf_stream()
        )
    ),
    RtSz = al_len(RtBytes),
    RdSz = al_len(RdBytes),
    ShstrBytes = begin
        _Th1_1 = xa_obj_elf_stream(),
        _Th2_1 = xa_obj_elf_push_u8(0, _Th1_1),
        _Th3_1 = xa_obj_elf_push_cstr(".text", _Th2_1),
        _Th4_1 = xa_obj_elf_push_cstr(".data", _Th3_1),
        _Th5 = xa_obj_elf_push_cstr(".bss", _Th4_1),
        _Th6 = xa_obj_elf_push_cstr(".rela.text", _Th5),
        _Th7 = xa_obj_elf_push_cstr(".rela.data", _Th6),
        _Th8 = xa_obj_elf_push_cstr(".symtab", _Th7),
        _Th9 = xa_obj_elf_push_cstr(".strtab", _Th8),
        _Th10 = xa_obj_elf_push_cstr(".shstrtab", _Th9),
        _Th11 = xa_obj_elf_push_cstr(".note.GNU-stack", _Th10),
        xa_obj_elf_finish(_Th11)
    end,
    ShstrSz = al_len(ShstrBytes),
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
    Ehdr = xa_obj_elf_finish(xa_obj_elf_push_ehdr(EMachine, ShdrOff, 10, 8, xa_obj_elf_stream())),
    Shdr = begin
        _Th1_2 = xa_obj_elf_stream(),
        _Th2_2 = xa_obj_elf_push_shdr(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, _Th1_2),
        _Th3_2 = xa_obj_elf_push_shdr(1, 1, 6, 0, TextOff, TextSz, 0, 0, 16, 0, _Th2_2),
        _Th4_2 = xa_obj_elf_push_shdr(7, 1, 3, 0, DataOff, DataSz, 0, 0, 16, 0, _Th3_2),
        _Th5_1 = xa_obj_elf_push_shdr(13, 8, 3, 0, BssOff, BssSz, 0, 0, 16, 0, _Th4_2),
        _Th6_1 = xa_obj_elf_push_shdr(18, 4, 64, 0, RtOff, RtSz, 6, 1, 8, 24, _Th5_1),
        _Th7_1 = xa_obj_elf_push_shdr(29, 4, 64, 0, RdOff, RdSz, 6, 2, 8, 24, _Th6_1),
        _Th8_1 = xa_obj_elf_push_shdr(40, 2, 0, 0, SymOff, SymSz, 7, FirstGlobal, 8, 24, _Th7_1),
        _Th9_1 = xa_obj_elf_push_shdr(48, 3, 0, 0, StrOff, StrSz, 0, 0, 1, 0, _Th8_1),
        _Th10_1 = xa_obj_elf_push_shdr(56, 3, 0, 0, ShstrOff, ShstrSz, 0, 0, 1, 0, _Th9_1),
        xa_obj_elf_push_shdr(66, 1, 0, 0, GnustackOff, 0, 0, 0, 1, 0, _Th10_1)
    end,
    bytes_concat(
        [
            Ehdr,
            xa_obj_elf_payload_str(TextP),
            xa_obj_elf_zeros(PadText),
            xa_obj_elf_payload_str(DataP),
            xa_obj_elf_zeros(PadRt),
            RtBytes,
            RdBytes,
            SymBytes,
            StrBytes,
            ShstrBytes,
            xa_obj_elf_zeros(PadShdr),
            xa_obj_elf_finish(Shdr)
        ]
    ).

%% Convert a list of byte integers (0..255) into a list of 1-byte strings for bytes-concat.
xa_obj_bytes_to_strs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_obj_bytes_to_strs(al_cdr(Xs), al_cons(bytes_byte(al_car(Xs)), Acc))
    end.

%% Write a raw object byte list (or binary string) directly to disk at path.
% !caps: !fs-rw
xa_obj_write_file(Path, ByteList) ->
    Bin = case is_list(ByteList) of
        true -> ByteList;
        false -> bytes_concat(xa_obj_bytes_to_strs(ByteList, nil))
    end,
    write_file(Path, Bin).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

