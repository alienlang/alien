% [Alien pure view (erlang) | 46 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xa_be_a64_ir_has_op_p/2, xa_be_a64_ir_has_exact_op_p/2, xa_be_a64_ir_index_exact/3, xa_be_a64_ir_index_op/3, xa_be_a64_ir_count_op_loop/3, xa_be_a64_ir_has_lbl_def_p/2, xa_be_a64_ir_has_lbl_ref_p/2, xa_be_a64_selftest_src/0, xa_be_a64_selftest_priv_src/0, xa_be_a64_far_unconditional_selftest/0, xa_be_a64_packed_far_unconditional_selftest/0, xa_be_a64_neon_enc_table/0, xa_be_a64_neon_bad_forms/0, xa_be_a64_neon_enc_loop/2, xa_be_a64_neon_bad_loop/2, xa_be_a64_ins_match_p/2, xa_be_a64_ir_match_p/2, xa_be_a64_neon_cat_irs/2, xa_be_a64_neon_missing_loop/3, xa_be_a64_neon_selftest_src/0, xa_be_a64_neon_lower_pats/0, xa_be_a64_neon_lower_check/1, xa_be_a64_neon_selftest/0, xa_be_a64_jtbl_arms_text/4, xa_be_a64_ir_has_cmp_i_p/2, xa_be_a64_p4_codegen_selftest/0, xa_be_a64_r2_codegen_selftest/0, xa_be_a64_r3_codegen_selftest/0, xa_be_a64_r5_local_peep_selftest/0, xa_be_a64_csp_own_peep_selftest/0, xa_be_a64_td_x1617_selftest/0, xa_be_a64_pcmix_seed/4, xa_be_a64_pcmix_init/4, xa_be_a64_pcmix_sim/3, xa_be_a64_pcmix_check/4, xa_be_a64_pcmix_run/2, xa_be_a64_air_elf_cli/0]).

%% Selftest helper: check whether an AArch64 IR list contains any instruction with mnemonic `op`.
xa_be_a64_ir_has_op_p(Ir, Op) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso (al_car(al_car(Ir)) =:= Op)) of
            true -> true;
            false -> xa_be_a64_ir_has_op_p(al_cdr(Ir), Op)
        end
    end.

%% Selftest helper: check whether an AArch64 IR list contains an instruction matching an exact tuple.
xa_be_a64_ir_has_exact_op_p(Ir, Pat) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_car(Ir) =:= Pat) of
            true -> true;
            false -> xa_be_a64_ir_has_exact_op_p(al_cdr(Ir), Pat)
        end
    end.

%% Selftest helper: return the 0-based index of the first AArch64 IR instruction matching `pat`, or -1 if absent.
xa_be_a64_ir_index_exact(Ir, Pat, Idx) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> -1;
        false -> case (al_car(Ir) =:= Pat) of
            true -> Idx;
            false -> xa_be_a64_ir_index_exact(al_cdr(Ir), Pat, al_wrap((Idx + 1)))
        end
    end.

%% Selftest helper: return the 0-based index of the first AArch64 IR instruction with mnemonic `op`, or -1 if absent.
xa_be_a64_ir_index_op(Ir, Op, Idx) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> -1;
        false -> case (al_pairp(al_car(Ir)) andalso (al_car(al_car(Ir)) =:= Op)) of
            true -> Idx;
            false -> xa_be_a64_ir_index_op(al_cdr(Ir), Op, al_wrap((Idx + 1)))
        end
    end.

%% Selftest helper: count occurrences of a given mnemonic in an AArch64 IR list.
xa_be_a64_ir_count_op_loop(Ir, Op, Acc) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> Acc;
        false -> case (al_pairp(al_car(Ir)) andalso (al_car(al_car(Ir)) =:= Op)) of
            true -> xa_be_a64_ir_count_op_loop(al_cdr(Ir), Op, al_wrap((Acc + 1)));
            false -> xa_be_a64_ir_count_op_loop(al_cdr(Ir), Op, Acc)
        end
    end.

%% Selftest helper: check whether an AArch64 IR list defines `(lbl <lbl>)`.
xa_be_a64_ir_has_lbl_def_p(Ir, Lbl) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_car(Ir) =:= [lbl, Lbl]) of
            true -> true;
            false -> xa_be_a64_ir_has_lbl_def_p(al_cdr(Ir), Lbl)
        end
    end.

%% Selftest helper: check whether an AArch64 IR list branches to or calls `lbl`.
xa_be_a64_ir_has_lbl_ref_p(Ir, Lbl) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso
            al_truthy(begin
                Op = al_car(al_car(Ir)),
                ((((Op =:= b) orelse (Op =:= bl)) andalso (al_nth(1, al_car(Ir)) =:= Lbl)) orelse
                    (((Op =:= bcond) orelse (Op =:= cbz) orelse (Op =:= cbnz)) andalso
                        (al_nth(2, al_car(Ir)) =:= Lbl)) orelse
                    (((Op =:= tbz) orelse (Op =:= tbnz)) andalso (al_nth(3, al_car(Ir)) =:= Lbl)))
            end)) of
            true -> true;
            false -> xa_be_a64_ir_has_lbl_ref_p(al_cdr(Ir), Lbl)
        end
    end.

%% Return the multi-function AIR selftest module exercising arithmetic, FP/f32, SIMD, atomics, arenas, catches, and batch alloc.
xa_be_a64_selftest_src() ->
    "(air-module be_a64_test\n    (data d_str string \"hello\")\n    (data d_big bigint 123456789012345678901234567890)\n    (data d_f64 f64 3.5)\n    (data d_pair pair (1 . 2))\n    (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n      (attrs (effects read write alloc move hp) (caps))\n      (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) a)\n        (l.store (type val) p (i 16) g)\n        (= (pv val) (l.tag p (i 1)))\n        (l.store.wb (type val) pv (i 7) b)\n        (ret pv g)))\n    (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n      (attrs (effects div trap) (caps))\n      (block entry ((x i64) (y i64) (fx f64) (fy f64))\n        (= ((s i64) (ovf b1)) (l.add.ovf x y))\n        (= ((mp i64) (mov b1)) (l.mul.ovf x y))\n        (= (q i64) (l.sdiv s y))\n        (= (r i64) (l.srem mp y))\n        (= (sh i64) (l.shl q r))\n        (= (rt i32) (l.trunc q))\n        (= (r32 i32) (l.trunc r))\n        (= (rr i32) (l.rotr32 rt r32))\n        (= (pc i64) (l.popcnt sh))\n        (= (lz i64) (l.clz pc))\n        (= (tz i64) (l.ctz lz))\n        (= (has_neon b1) (l.cpu.has (sym neon)))\n        (= (fz f64) (l.fadd fx fy))\n        (= (fm f64) (l.fma fx fy fz))\n        (= (fs f64) (l.fsqrt fm))\n        (= (fc b1) (l.fcmp (sym ult) fx fs))\n        (= (f32a f32) (l.cvt.f32.f64 fx))\n        (= (f32b f32) (l.cvt.f32.f64 fy))\n        (= (f32m f32) (l.fma f32a f32b f32a))\n        (= (f32s f32) (l.fsqrt f32m))\n        (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n        (= (fc64 i64) (l.zext fc))\n        (= (f32c64 i64) (l.zext f32c))\n        (= (cboth i64) (l.or fc64 f32c64))\n        (= (tzc i64) (l.add tz cboth))\n        (= (rri i64) (l.zext rr))\n        (= (tzi i64) (l.add tzc rri))\n        (= (fi i64) (l.cvt.i64.f64 fm))\n        (= (mov64 i64) (l.zext mov))\n        (= (sel0 i64) (l.select ovf fi tzi))\n        (= (sel i64) (l.add sel0 mov64))\n        (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n      (block b0 ((v0 i64))\n        (= (b0v i64) (l.add v0 (i 10)))\n        (ret b0v))\n      (block b1 ((v1 i64))\n        (= (b1v i64) (l.sub v1 (i 1)))\n        (ret b1v))\n      (block bdef ((vd i64))\n        (ret vd)))\n    (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n      (attrs (effects) (caps))\n      (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n        (= (s89 f64) (l.fadd a8 a9))\n        (= (s f64) (l.fadd a0 s89))\n        (= (cinf val) (h.const (f inf)))\n        (ret cinf s)))\n    (func simd_mem ((p ptr) (n i64)) -> (i64)\n      (attrs (effects read write alloc move hp sync) (caps))\n      (block entry ((p ptr) (n i64))\n        (l.storex (type i64) p n (i 8) (i 0) (i 42))\n        (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n        (= (c1 i32) (l.trunc (i 1)))\n        (= (c2 i32) (l.trunc (i 2)))\n        (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n        (= (cnil val) (h.const nil))\n        (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n        (= (dynt val) (l.tag dynp (i 1)))\n        (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n        (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n        (= (vc (vec f64 2)) (v.fma va vb va))\n        (v.store (type (vec f64 2)) dynp (i 0) vc)\n        (= (rsum f64) (v.reduce vc))\n        (= (c7 i32) (l.trunc (i 7)))\n        (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n        (= (vj (vec i32 4)) (v.add vi vi))\n        (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n        (= (msk i64) (v.movemask vceq))\n        (= (ri i64) (l.cvt.i64.f64 rsum))\n        (= (s1 i64) (l.add msk ri))\n        (= (s2 i64) (l.add lv s1))\n        (ret s2)))\n    (func arena_catch_mv ((x val) (n i64)) -> (val)\n      (attrs (effects read write alloc move hp trap div) (caps dyn))\n      (block entry ((x val) (n i64))\n        (= cnil (h.const nil))\n        (= ct (h.const t))\n        (= csym (h.const (sym foo)))\n        (= cstr (h.const \"hi\"))\n        (= cs (h.const (data d_str)))\n        (= cb (h.const (data d_big)))\n        (= cf (h.const (data d_f64)))\n        (= cp (h.const (data d_pair)))\n        (= clo0 (h.clo.new (sym helper)))\n        (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n        (h.arena.enter)\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) r0)\n        (l.store (type val) p (i 16) r1)\n        (= (av val) (l.tag p (i 1)))\n        (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n        (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n        (h.catch.enter (blk hblk))\n        (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n        (h.catch.exit)\n        (ret cv))\n      (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n        (ret hv0)))\n    (func tail_fp_target ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (= (s f64) (l.fadd a b))\n        (ret s)))\n    (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (tailcall tail_fp_target b a)))\n    (func m3_features ((x val) (y i64)) -> (val)\n      (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n      (block entry ((x val) (y i64))\n        (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n        (l.store (type val) p1 (i 8) x)\n        (l.store (type val) p1 (i 16) x)\n        (= (t1 val) (l.tag p1 (i 1)))\n        (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n        (l.store (type val) p2 (i 8) t1)\n        (l.store (type val) p2 (i 16) t1)\n        (= (t2 val) (l.tag p2 (i 1)))\n        (ret t2)))\n    (func reg_fixes ((p ptr) (idx i64) (a f32)) -> (f32)\n      (attrs (effects read write) (caps))\n      (block entry ((p ptr) (idx i64) (a f32))\n        (l.store (type f64) p idx (f #x3ff0000000000001))\n        (= (fa f32) (l.fadd a a))\n        (ret fa))))".

%% Return the privileged AIR selftest module testing `l.sys`, `l.hp.get/set`, `noguard`, and `(entry ...)` aliases.
xa_be_a64_selftest_priv_src() ->
    "(air-module be_a64_priv (attrs privileged)\n    (func sys_demo ((fd i64) (buf ptr) (n i64)) -> (i64)\n      (attrs (effects read write move hp trap div sync) (caps io) noguard (entry \"my_sys_alias\"))\n      (block entry ((fd i64) (buf ptr) (n i64))\n        (= (r i64) (l.sys (sym write) fd buf n))\n        (= (hp i64) (l.hp.get))\n        (l.hp.set hp)\n        (ret r))))".

%% Verify that far-branch widening encodes unconditional `AL`/`NV` (cond 14/15) as `B target; NOP` in ELF and XAO1.
xa_be_a64_far_unconditional_selftest() ->
    Tbl = al_put(#{}, "far", al_cons(1048584, true)),
    Expected = al_cons(335806466, 3573751839),
    Local = xa_be_a64_enc_text_xao_bcond_far("nv", "far", 0, Tbl, nil, nil),
    External = xa_be_a64_enc_text_xao_bcond_far(15, "external", 0, Tbl, nil, nil),
    case ((Expected =:= xa_be_a64_bcond_far_words("al", "far", 0, Tbl)) andalso
        (Expected =:= xa_be_a64_bcond_far_words(15, "far", 0, Tbl)) andalso
        (Local =:= [[xa_pk_u32(3573751839), xa_pk_u32(335806466)], nil]) andalso
        (External =:= [[xa_pk_u32(3573751839), xa_pk_u32(335544320)], [["TEXT_REL_A64_JUMP26", 0, "external"]]])) of
        true -> true;
        false -> error("AArch64 far AL/NV branch encoding failed")
    end.

%% Verify that streaming packed assembly encodes local and external `bcond-far` with `AL`/`NV` correctly.
xa_be_a64_packed_far_unconditional_selftest() ->
    Ltbl = al_put(#{}, 1, al_cons(1048584, true)),
    Local = xa_be_a64_fn_encode_loop([['bcond-far', "nv", 1]], 0, 0, Ltbl, #{}, nil, nil, 0),
    External = xa_be_a64_fn_encode_loop([['bcond-far', 15, "external"]], 0, 0, Ltbl, #{}, nil, nil, 0),
    case ((Local =:= [[xa_pk_u32(3573751839), xa_pk_u32(335806466)], nil, 2]) andalso
        (External =:= [[xa_pk_u32(3573751839), xa_pk_u32(0)], [[b26, 0, "external", 335544320]], 2])) of
        true -> true;
        false -> error("AArch64 packed far NV branch encoding failed")
    end.

%% LLVM-sourced (clang --target=aarch64-linux-gnu, objdump) words for the NEON forms of xa-be-a64-inst-word, covering
%% every mnemonic, arrangement class, shift/lane limit and register extreme the lowering emits (the FDIV / FSQRT
%% vector words come from the Arm ARM field layout, each checked against GNU objdump -m aarch64).
xa_be_a64_neon_enc_table() ->
    [
        [['v-add', b8, 0, 1, 2], 237143072],
        [['v-add', b16, 3, 4, 5], 1311081603],
        [['v-add', h4, 6, 7, 8], 241730790],
        [['v-add', h8, 9, 10, 11], 1315669321],
        [['v-add', s2, 12, 13, 14], 246318508],
        [['v-add', s4, 15, 16, 17], 1320257039],
        [['v-add', d2, 29, 30, 31], 1325369309],
        [['v-mul', b16, 0, 1, 2], 1310891040],
        [['v-mul', h8, 3, 4, 5], 1315282051],
        [['v-mul', s2, 6, 7, 8], 245931238],
        [['v-mul', s4, 30, 31, 0], 1319149566],
        [['v-mla', h4, 1, 2, 3], 241407041],
        [['v-mla', s4, 31, 30, 29], 1321048031],
        [['v-smin', b8, 0, 1, 2], 237136928],
        [['v-smin', b16, 3, 4, 5], 1311075459],
        [['v-smin', h8, 9, 10, 11], 1315663177],
        [['v-smin', s4, 15, 16, 17], 1320250895],
        [['v-smax', b8, 0, 1, 2], 237134880],
        [['v-smax', b16, 31, 30, 29], 1312647135],
        [['v-smax', h8, 4, 5, 6], 1315333284],
        [['v-smax', s4, 10, 11, 12], 1319921002],
        [['v-bsl', b8, 0, 1, 2], 778181664],
        [['v-bsl', b16, 31, 30, 29], 1853693919],
        [['v-cmeq', b16, 0, 1, 2], 1847757856],
        [['v-cmeq', s2, 3, 4, 5], 782601347],
        [['v-cmeq', d2, 6, 7, 8], 1860734182],
        [['v-cmgt', b16, 0, 1, 2], 1310864416],
        [['v-cmgt', d2, 6, 7, 8], 1323840742],
        [['v-fadd', s2, 0, 1, 2], 237163552],
        [['v-fadd', s4, 3, 4, 5], 1311102083],
        [['v-fadd', d2, 30, 31, 29], 1316870142],
        [['v-fmul', s4, 6, 7, 8], 1848171750],
        [['v-fmul', d2, 9, 10, 11], 1852562761],
        [['v-fdiv', d2, 9, 10, 11], 1852570953],
        [['v-fdiv', d2, 31, 30, 29], 1853751263],
        [['v-fdiv', d2, 0, 0, 0], 1851849728],
        [['v-fdiv', s4, 3, 4, 5], 1847983235],
        [['v-fdiv', s2, 12, 13, 14], 774831532],
        [['v-fsqrt', d2, 9, 10], 1860303177],
        [['v-fsqrt', d2, 31, 30], 1860303839],
        [['v-fsqrt', d2, 0, 31], 1860303840],
        [['v-fsqrt', s4, 15, 16], 1856109071],
        [['v-fsqrt', s2, 1, 2], 782366785],
        [['v-fmla', s2, 12, 13, 14], 237948332],
        [['v-fmla', s4, 15, 16, 17], 1311886863],
        [['v-fmla', d2, 31, 30, 0], 1314967519],
        [['v-fmls', s4, 15, 16, 17], 1320275471],
        [['v-fmls', d2, 31, 30, 0], 1323356127],
        [['v-fcmeq', s4, 1, 2, 3], 1310975041],
        [['v-fcmeq', d2, 4, 5, 6], 1315366052],
        [['v-fcmgt', s4, 1, 2, 3], 1856234561],
        [['v-fcmgt', d2, 4, 5, 6], 1860625572],
        [[crc32cb, 0, 1, 3], 449007648],
        [[crc32ch, 0, 1, 3], 449008672],
        [[crc32cw, 0, 1, 3], 449009696],
        [[crc32cx, 0, 1, 3], 2596494368],
        [['v-rev32', 4, 5], 1847593124],
        [['v-sha1c', 0, 1, 2], 1577189408],
        [['v-sha1p', 0, 1, 2], 1577193504],
        [['v-sha1m', 0, 1, 2], 1577197600],
        [['v-sha1su0', 4, 5, 6], 1577463972],
        [['v-sha1h', 2, 0], 1579681794],
        [['v-sha1su1', 4, 7], 1579686116],
        [['v-sha256h', 0, 1, 16], 1578123296],
        [['v-sha256h2', 1, 17, 16], 1578127905],
        [['v-sha256su0', 4, 5], 1579690148],
        [['v-sha256su1', 4, 6, 7], 1577541828],
        [['v-orr', b8, 7, 8, 9], 245964039],
        [['v-orr', b16, 10, 11, 12], 1319902570],
        [['v-mov', 30, 7], 1319574782],
        [['v-mov', 0, 31], 1321148384],
        [['v-fcvtl', 1, 2], 241268801],
        [['v-fcvtl2', 30, 31], 1315011582],
        [['v-sxtl', 3, 4], 253797507],
        [['v-smull-s4', 0, 1, 2], 241352736],
        [['v-smull2-s4', 0, 1, 2], 1315094560],
        [['v-smull-h8', 0, 1, 2], 237158432],
        [['v-smull2-h8', 0, 1, 2], 1310900256],
        [['v-saddlp-s4', 0, 1], 1314924576],
        [['v-addp-s4', 0, 1, 2], 1319287840],
        [['v-sdot-s4', 0, 1, 2], 1317180448],
        [['v-ushr', b8, 0, 1, 1], 789513248],
        [['v-ushr', b16, 31, 30, 7], 1862862815],
        [['v-ushr', h4, 2, 3, 15], 789644386],
        [['v-ushr', h8, 4, 5, 16], 1863320740],
        [['v-ushr', s2, 6, 7, 31], 790693094],
        [['v-ushr', s4, 8, 9, 32], 1864369448],
        [['v-ushr', d2, 10, 11, 63], 1866532202],
        [['v-ushr', d2, 12, 13, 64], 1866466732],
        [['v-usra', h4, 31, 31, 7], 790173695],
        [['v-usra', h8, 31, 31, 7], 1863915519],
        [['v-usra', s2, 31, 31, 14], 791812095],
        [['v-usra', s4, 31, 31, 14], 1865553919],
        [['v-usra', s4, 31, 31, 15], 1865488383],
        [['v-usra', d2, 31, 31, 28], 1868830719],
        [['v-usra', d2, 31, 31, 31], 1868634111],
        [['v-addv', b8, 0, 1], 238139424],
        [['v-addv', b16, 2, 3], 1311881314],
        [['v-addv', h4, 4, 5], 242333860],
        [['v-addv', h8, 6, 7], 1316075750],
        [['v-addv', s4, 31, 30], 1320270815],
        [['v-sminv', b16, 0, 1], 1311877152],
        [['v-sminv', h8, 2, 3], 1316071522],
        [['v-sminv', s4, 4, 5], 1320265892],
        [['v-sminv', b8, 6, 7], 238135526],
        [['v-smaxv', b16, 31, 30], 1311812575],
        [['v-smaxv', h4, 8, 9], 242264360],
        [['v-smaxv', s4, 10, 11], 1320200554],
        [['v-addp-d', 31, 30], 1592900575],
        [['v-faddp-d', 1, 2], 2121324609],
        [['v-dup-gpr', b8, 0, 16], 234950144],
        [['v-dup-gpr', b16, 1, 17], 1308692001],
        [['v-dup-gpr', h4, 2, 3], 235015266],
        [['v-dup-gpr', h8, 4, 5], 1308757156],
        [['v-dup-gpr', s2, 6, 7], 235146470],
        [['v-dup-gpr', s4, 30, 0], 1308888094],
        [['v-dup-gpr', d2, 31, 16], 1309150751],
        [['v-dup-elt', d2, 0, 31, 0], 1309149152],
        [['v-dup-elt', d2, 1, 2, 1], 1310196801],
        [['v-dup-elt', s4, 3, 4, 3], 1310459011],
        [['v-dup-elt', s2, 5, 6, 0], 235144389],
        [['v-dup-s', 0, 1, 3], 1578894368],
        [['v-dup-s', 30, 31, 0], 1577322494],
        [['v-dup-d', 2, 3, 1], 1578632290],
        [['v-dup-d', 31, 30, 0], 1577584607],
        [['v-umov-b', 0, 1, 15], 236928032],
        [['v-umov-b', 16, 31, 0], 234962928],
        [['v-umov-b', 17, 31, 8], 236011505],
        [['v-umov-h', 2, 3, 7], 236862562],
        [['v-umov-s', 4, 5, 3], 236731556],
        [['v-umov-d', 6, 7, 1], 1310211302],
        [['v-umov-d', 16, 31, 0], 1309163504],
        [['v-smov-b', 0, 1, 15], 1310665760],
        [['v-smov-b', 16, 31, 0], 1308700656],
        [['v-smov-h', 2, 3, 7], 1310600290],
        [['v-smov-s', 4, 5, 3], 1310469284],
        [['v-movi0', 31], 1862329375],
        [['v-movi0', 0], 1862329344],
        [['ldr-rq', 0, 1, 2, 0], 1021470752],
        [['ldr-rq', 3, 4, 5, 1], 1021671555],
        [['str-rq', 6, 7, 8, 0], 1017669862],
        [['str-rq', 30, 16, 17, 1], 1018264094]
    ].

%% NEON forms the A64 IR checker must reject: reserved or unknown arrangements, registers past 31, shifts outside
%% 1..esize, lane indices past the 128-bit register (including ones whose product with the lane width would wrap a
%% fixnum) and register-offset scales other than 0/1.
xa_be_a64_neon_bad_forms() ->
    [
        ['v-mul', d2, 0, 1, 2],
        ['v-mla', d2, 0, 1, 2],
        ['v-smin', d2, 0, 1, 2],
        ['v-smax', d2, 0, 1, 2],
        ['v-bsl', s4, 0, 1, 2],
        ['v-addv', s2, 0, 1],
        ['v-addv', d2, 0, 1],
        ['v-sminv', d2, 0, 1],
        ['v-orr', s4, 0, 1, 2],
        ['v-fadd', b16, 0, 1, 2],
        ['v-fmla', h8, 0, 1, 2],
        ['v-add', q4, 0, 1, 2],
        ['v-add', s4, 32, 0, 0],
        ['v-ushr', b16, 0, 1, 0],
        ['v-ushr', b16, 0, 1, 9],
        ['v-usra', d2, 0, 1, 65],
        ['v-dup-elt', d2, 0, 1, 2],
        ['v-dup-elt', b16, 0, 1, 16],
        ['v-umov-b', 0, 1, 16],
        ['v-smov-s', 0, 1, 4],
        ['v-dup-d', 0, 1, 2],
        ['v-movi0', 32],
        ['ldr-rq', 0, 1, 2, 2],
        ['v-dup-gpr', x2, 0, 1],
        ['v-mov', 0, 32],
        ['v-umov-d', 0, 1, 18014398509481984],
        ['v-umov-b', 0, 1, 144115188075855872],
        ['v-dup-elt', d2, 0, 1, 1152921504606846975]
    ].

%% Collect the table entries whose encoding differs from LLVM or which the checker rejects.
xa_be_a64_neon_enc_loop(Tbl, Acc) ->
    case (Tbl =:= nil orelse Tbl =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(al_car(Tbl)),
            Want = al_nth(1, al_car(Tbl)),
            Got = xa_be_a64_inst_word(Ins, 0, #{}),
            Errs = xa_be_a64_chk_one_inst(Ins, 0, nil),
            xa_be_a64_neon_enc_loop(
                al_cdr(Tbl),
                case ((Got =:= Want) andalso (Errs =:= nil orelse Errs =:= [])) of
                    true -> Acc;
                    false -> al_cons([Ins, Want, Got, Errs], Acc)
                end
            )
    end.

%% Collect the forms of `forms` that the checker wrongly accepts.
xa_be_a64_neon_bad_loop(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_a64_neon_bad_loop(
                al_cdr(Forms),
                case al_null(xa_be_a64_chk_one_inst(al_car(Forms), 0, nil)) of
                    true -> al_cons(al_car(Forms), Acc);
                    false -> Acc
                end
            )
    end.

%% Whether instruction `ins` matches `pat` element-wise, the symbol `_` matching any element.
xa_be_a64_ins_match_p(Ins, Pat) ->
    case (Pat =:= nil orelse Pat =:= []) of
        true -> (Ins =:= nil orelse Ins =:= []);
        false -> case (not (is_list(Ins) andalso Ins =/= [])) of
            true -> nil;
            false -> case ((al_car(Pat) =:= '_') orelse (al_car(Pat) =:= al_car(Ins))) of
                true -> xa_be_a64_ins_match_p(al_cdr(Ins), al_cdr(Pat));
                false -> nil
            end
        end
    end.

%% Whether some instruction of `ir` matches `pat` (see xa-be-a64-ins-match-p).
xa_be_a64_ir_match_p(Ir, Pat) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_a64_ins_match_p(al_car(Ir), Pat)) of
            true -> true;
            false -> xa_be_a64_ir_match_p(al_cdr(Ir), Pat)
        end
    end.

%% Concatenate a module's per-function IR lists.
xa_be_a64_neon_cat_irs(Irs, Acc) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> Acc;
        false -> xa_be_a64_neon_cat_irs(al_cdr(Irs), xa_append_fast(Acc, al_car(Irs)))
    end.

%% Collect the patterns no instruction of `ir` matches.
xa_be_a64_neon_missing_loop(Ir, Pats, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_a64_neon_missing_loop(
                Ir,
                al_cdr(Pats),
                case al_truthy(xa_be_a64_ir_match_p(Ir, al_car(Pats))) of
                    true -> Acc;
                    false -> al_cons(al_car(Pats), Acc)
                end
            )
    end.

%% AIR module whose f64x2/f32x4/i32x4/u8x16 `v.*` ops must take their NEON forms (i64x2 multiply and multiply-add keep
%% the lane emulation); its execution counterpart is the NEON step of tests/run_air_m5a_selftest.aln.
xa_be_a64_neon_selftest_src() ->
    "(air-module a64_neon (attrs privileged)\n     (func n_f64 ((p ptr)) -> (f64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n         (= (b (vec f64 2)) (v.load (type (vec f64 2)) p (i 16)))\n         (= (c (vec f64 2)) (v.fma a b a))\n         (= (d (vec f64 2)) (v.mul c b))\n         (= (e (vec f64 2)) (v.add d a))\n         (= (z (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 0.0)))\n         (= (q (vec f64 2)) (v.cmpeq e z))\n         (v.store (type (vec f64 2)) p (i 32) q)\n         (= (k (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n         (v.store (type (vec f64 2)) p (i 48) k)\n         (= (h f64) (v.extract (type f64) e (i 1)))\n         (= (s f64) (v.reduce (sym add) (type (vec f64 2)) e))\n         (= (dv (vec f64 2)) (v.div e b))\n         (= (sq (vec f64 2)) (v.sqrt dv))\n         (v.store (type (vec f64 2)) p (i 64) sq)\n         (= (r f64) (l.fadd s h))\n         (ret r)))\n     (func n_f32 ((p ptr)) -> (f32)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f32 4)) (v.load (type (vec f32 4)) p (i 0)))\n         (= (b (vec f32 4)) (v.fma a a a))\n         (= (w (vec f64 2)) (v.widen (type (vec f64 2)) b))\n         (v.store (type (vec f64 2)) p (i 16) w)\n         (= (s f32) (v.reduce (sym add) (type (vec f32 4)) b))\n         (ret s)))\n     (func n_i32 ((p ptr) (k i64)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr) (k i64))\n         (= (a (vec i32 4)) (v.load (type (vec i32 4)) p k))\n         (= (b (vec i32 4)) (v.mul a a))\n         (= (c (vec i32 4)) (v.fma a b a))\n         (= (d (vec i32 4)) (v.add c b))\n         (= (w (vec i64 2)) (v.widen (type (vec i64 2)) d))\n         (v.store (type (vec i64 2)) p k w)\n         (= (e i32) (v.extract (type i32) d (i 2)))\n         (= (s i32) (v.reduce (sym add) (type (vec i32 4)) d))\n         (= (s64 i64) (l.sext (type i64) s))\n         (= (e64 i64) (l.sext (type i64) e))\n         (= (r i64) (l.add s64 e64))\n         (ret r)))\n     (func n_u8 ((p ptr) (tg i64)) -> (i64)\n       (attrs (effects read) noguard)\n       (block b0 ((p ptr) (tg i64))\n         (= (tv (vec i8 16)) (v.broadcast (type (vec i8 16)) tg))\n         (= (a (vec i8 16)) (v.load (type (vec i8 16)) p (i 0)))\n         (= (e (vec i8 16)) (v.cmpeq a tv))\n         (= (g (vec i8 16)) (v.cmpgt tv a))\n         (= (o (vec i8 16)) (v.or e g))\n         (= (m i64) (v.movemask (type (vec i8 16)) o))\n         (= (lo i8) (v.reduce (sym min) (type (vec i8 16)) e))\n         (= (hi i8) (v.reduce (sym max) (type (vec i8 16)) e))\n         (= (lo64 i64) (l.sext (type i64) lo))\n         (= (hi64 i64) (l.sext (type i64) hi))\n         (= (r1 i64) (l.add m lo64))\n         (= (r i64) (l.add r1 hi64))\n         (ret r)))\n     (func n_i64 ((p ptr)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n         (= (b (vec i64 2)) (v.mul a a))\n         (v.store (type (vec i64 2)) p (i 16) b)\n         (= (c (vec i64 2)) (v.fma a b a))\n         (v.store (type (vec i64 2)) p (i 32) c)\n         (= (x i64) (v.extract (type i64) b (i 1)))\n         (= (s i64) (v.reduce (sym add) (type (vec i64 2)) a))\n         (= (r i64) (l.add s x))\n         (ret r))))".

%% NEON instruction shapes the lowering of xa-be-a64-neon-selftest-src must produce (`_` = any operand).
xa_be_a64_neon_lower_pats() ->
    [
        ['v-fmla', d2, '_', '_', '_'],
        ['v-fmul', d2, '_', '_', '_'],
        ['v-fadd', d2, '_', '_', '_'],
        ['v-fcmeq', d2, '_', '_', '_'],
        ['v-movi0', '_'],
        ['v-dup-d', '_', '_', 1],
        ['v-dup-elt', d2, '_', 31, 0],
        ['v-faddp-d', '_', '_'],
        ['v-fmla', s4, '_', '_', '_'],
        ['v-fcvtl', '_', '_'],
        ['v-fcvtl2', 30, '_'],
        ['fcvt-sd', '_', 31],
        ['v-mul', s4, '_', '_', '_'],
        ['v-mla', s4, '_', '_', '_'],
        ['v-add', s4, '_', '_', '_'],
        ['v-sxtl', '_', '_'],
        ['v-smov-s', '_', '_', 2],
        ['v-addv', s4, 31, '_'],
        ['v-smov-s', '_', 31, 0],
        ['v-dup-gpr', b16, '_', '_'],
        ['v-cmeq', b16, '_', '_', '_'],
        ['v-cmgt', b16, '_', '_', '_'],
        ['v-orr', b16, '_', '_', '_'],
        ['v-ushr', b16, 31, '_', 7],
        ['v-usra', h8, 31, 31, 7],
        ['v-usra', s4, 31, 31, 14],
        ['v-usra', d2, 31, 31, 28],
        ['v-umov-b', '_', 31, 0],
        ['v-umov-b', 17, 31, 8],
        ['add-r-lsl', '_', '_', 17, 8],
        ['v-sminv', b16, 31, '_'],
        ['v-smaxv', b16, 31, '_'],
        ['v-smov-b', '_', 31, 0],
        ['v-addp-d', 31, '_'],
        ['v-umov-d', '_', 31, 0],
        ['v-umov-d', '_', '_', 1],
        ['v-fdiv', d2, '_', '_', '_'],
        ['v-fsqrt', d2, '_', '_']
    ].

%% Compile the NEON self-test module (full or fast RA) and return the problems: a compile error, the lowering shapes
%% it lacks, or an i64x2 multiply / multiply-add that left the lane emulation.
xa_be_a64_neon_lower_check(FastP) ->
    Pr = xa_air_parse_str(xa_be_a64_neon_selftest_src()),
    Cr = case al_truthy(al_car(Pr)) of
        true -> xa_be_a64_compile_mod_opts(al_cdr(Pr), #{}, xa_cmod_new(), FastP, true);
        false -> xa_air_err(("parse: " ++ al_str(al_cdr(Pr))))
    end,
    Ir = case al_truthy(xa_air_err_p(Cr)) of
        true -> nil;
        false -> xa_be_a64_neon_cat_irs(al_nth(0, al_cdr(Cr)), nil)
    end,
    case al_truthy(xa_air_err_p(Cr)) of
        true -> [compile, al_cdr(Cr)];
        false -> case (al_truthy(xa_be_a64_ir_match_p(Ir, ['v-mul', d2, '_', '_', '_'])) orelse
            al_truthy(xa_be_a64_ir_match_p(Ir, ['v-mla', d2, '_', '_', '_']))) of
            true -> ['i64-mul-not-emulated'];
            false -> xa_be_a64_neon_missing_loop(
                Ir,
                case al_truthy(FastP) of
                    true -> xa_be_a64_neon_lower_pats();
                    false -> [['ldr-rq', '_', '_', '_', 0] | al_cons(['str-rq', '_', '_', '_', 0], xa_be_a64_neon_lower_pats())]
                end,
                nil
            )
        end
    end.

%% AArch64 NEON self-test: LLVM-checked encodings, checker rejections, and the NEON shapes of the v.* lowering under
%% both register allocators (i64x2 multiply stays emulated). Returns t or raises with the failures.
xa_be_a64_neon_selftest() ->
    EncBad = xa_be_a64_neon_enc_loop(xa_be_a64_neon_enc_table(), nil),
    ChkBad = xa_be_a64_neon_bad_loop(xa_be_a64_neon_bad_forms(), nil),
    FullBad = xa_be_a64_neon_lower_check(nil),
    FastBad = xa_be_a64_neon_lower_check(true),
    case ((EncBad =:= nil orelse EncBad =:= []) andalso
        (ChkBad =:= nil orelse ChkBad =:= []) andalso
        (FullBad =:= nil orelse FullBad =:= []) andalso
        (FastBad =:= nil orelse FastBad =:= [])) of
        true -> true;
        false -> error(("a64 NEON selftest failed: " ++ format_sexp([enc, EncBad, chk, ChkBad, full, FullBad, fast, FastBad])))
    end.

%% Selftest helper: generate dense AIR switch arm text `(k (blk))` for keys lo..hi-1.
xa_be_a64_jtbl_arms_text(K, Hi, Blk, Acc) ->
    case (K >= Hi) of
        true -> string_join(lists:reverse(Acc), " ");
        false ->
            xa_be_a64_jtbl_arms_text(
                al_wrap((K + 1)),
                Hi,
                Blk,
                al_cons(("(" ++ (al_str(K) ++ (" (" ++ (Blk ++ "))")))), Acc)
            )
    end.

%% Selftest helper: true when an AArch64 IR list contains `(cmp-i _ imm)`.
xa_be_a64_ir_has_cmp_i_p(Ir, Imm) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso
            (al_car(al_car(Ir)) =:= 'cmp-i') andalso
            (al_nth(2, al_car(Ir)) =:= Imm)) of
            true -> true;
            false -> xa_be_a64_ir_has_cmp_i_p(al_cdr(Ir), Imm)
        end
    end.

%% Self-test for AArch64 cold-safepoint l.alloc, direct jump-tables (incl. i8 mask safety),
%% shifted-reg/madd/cmp-select isel fusions, new D/Q pair + shifted-ALU encodings, and peephole wins.
xa_be_a64_p4_codegen_selftest() ->
    _ExactArmv8WordEncodingsVals = xa_be_a64_p4_codegen_selftest_exact_armv8_word_encodings(),
    EncOk = al_car(_ExactArmv8WordEncodingsVals),
    CspOk = al_nth(1, _ExactArmv8WordEncodingsVals),
    JtOk = al_nth(2, _ExactArmv8WordEncodingsVals),
    FusOk = al_nth(3, _ExactArmv8WordEncodingsVals),
    _PeepholeUnitChecksJumpVals = xa_be_a64_p4_codegen_selftest_peephole_unit_checks_jump(),
    POut = al_car(_PeepholeUnitChecksJumpVals),
    PeepOk = al_nth(1, _PeepholeUnitChecksJumpVals),
    PeepSndOk = al_nth(2, _PeepholeUnitChecksJumpVals),
    BadLdp = al_nth(3, _PeepholeUnitChecksJumpVals),
    case (al_truthy(EncOk) andalso
        al_truthy(CspOk) andalso
        al_truthy(JtOk) andalso
        al_truthy(FusOk) andalso
        al_truthy(PeepOk) andalso
        al_truthy(PeepSndOk) andalso
        al_null(al_car(BadLdp))) of
        true -> true;
        false ->
            error(("a64 p4 codegen selftest failed: " ++ format_sexp(
    [
        enc,
        EncOk,
        csp,
        CspOk,
        jt,
        JtOk,
        fus,
        FusOk,
        peep,
        PeepOk,
        'peep-snd',
        PeepSndOk,
        'bad-ldp',
        al_car(BadLdp),
        'p-out',
        POut
    ]
)))
    end.

%% Check segment of `xa-be-a64-p4-codegen-selftest`: Exact ARMv8 word encodings verified against objdump
%% Evaluates bindings `enc-ok` through `fus-ok` in order and returns the list (enc-ok csp-ok jt-ok fus-ok) consumed by later checks.
% local
xa_be_a64_p4_codegen_selftest_exact_armv8_word_encodings() ->
    EncOk = ((xa_be_a64_inst_word(['stp-d-off', 8, 9, 29, -2], 0, nil) == 1832855464) andalso
        (xa_be_a64_inst_word(['ldp-d-off', 8, 9, 29, -2], 0, nil) == 1837049768) andalso
        (xa_be_a64_inst_word(['stp-q-off', 0, 1, 0, 2], 0, nil) == 2902524928) andalso
        (xa_be_a64_inst_word(['ldp-q-off', 0, 1, 1, -2], 0, nil) == 2910782496) andalso
        (xa_be_a64_inst_word(['add-r-lsr', 0, 1, 2, 5], 0, nil) == 2336363552) andalso
        (xa_be_a64_inst_word(['add-r-asr', 0, 1, 2, 5], 0, nil) == 2340557856) andalso
        (xa_be_a64_inst_word(['sub-r-lsr', 0, 1, 2, 5], 0, nil) == 3410105376) andalso
        (xa_be_a64_inst_word(['sub-r-asr', 0, 1, 2, 5], 0, nil) == 3414299680) andalso
        (xa_be_a64_inst_word(['and-r-lsl', 0, 1, 2, 5], 0, nil) == 2315392032) andalso
        (xa_be_a64_inst_word(['and-r-lsr', 0, 1, 2, 5], 0, nil) == 2319586336) andalso
        (xa_be_a64_inst_word(['and-r-asr', 0, 1, 2, 5], 0, nil) == 2323780640) andalso
        (xa_be_a64_inst_word(['orr-r-lsl', 0, 1, 2, 5], 0, nil) == 2852262944) andalso
        (xa_be_a64_inst_word(['orr-r-lsr', 0, 1, 2, 5], 0, nil) == 2856457248) andalso
        (xa_be_a64_inst_word(['orr-r-asr', 0, 1, 2, 5], 0, nil) == 2860651552) andalso
        (xa_be_a64_inst_word(['eor-r-lsl', 0, 1, 2, 5], 0, nil) == 3389133856) andalso
        (xa_be_a64_inst_word(['eor-r-lsr', 0, 1, 2, 5], 0, nil) == 3393328160) andalso
        (xa_be_a64_inst_word(['eor-r-asr', 0, 1, 2, 5], 0, nil) == 3397522464)),
    CspSrc = "(air-module a64_csp_test\n              (func cons5 ((a val) (b val) (c val) (d val) (e val) (f f64)) -> (val f64)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((a val) (b val) (c val) (d val) (e val) (f f64))\n                  (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p1 (i 8) a)\n                  (l.store (type val) p1 (i 16) b)\n                  (= (v1 val) (l.tag p1 (i 1)))\n                  (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p2 (i 8) c)\n                  (l.store (type val) p2 (i 16) d)\n                  (= (v2 val) (l.tag p2 (i 1)))\n                  (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p3 (i 8) v1)\n                  (l.store (type val) p3 (i 16) e)\n                  (= (v3 val) (l.tag p3 (i 1)))\n                  (= (p4 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p4 (i 8) v2)\n                  (l.store (type val) p4 (i 16) v3)\n                  (= (v4 val) (l.tag p4 (i 1)))\n                  (ret v4 f))))",
    CspPr = xa_air_parse_str(CspSrc),
    CspMod = case al_truthy(al_car(CspPr)) of
        true -> al_cdr(CspPr);
        false -> error(("a64 csp parse: " ++ al_cdr(CspPr)))
    end,
    CspTgt = xa_air_ra_target_a64(),
    CspMir = xa_be_a64_build_mir(al_car(xa_air_mod_funcs(CspMod)), CspTgt),
    CspRa = xa_air_ra_allocate_opts(al_nth(0, CspMir), CspTgt, true),
    CspCr = xa_be_a64_compile_mod_opts(CspMod, #{}, xa_cmod_new(), nil, true),
    CspIr = case al_truthy(xa_air_err_p(CspCr)) of
        true -> nil;
        false -> al_nth(0, al_nth(0, al_cdr(CspCr)))
    end,
    CspOk = case (not al_truthy(xa_air_err_p(CspCr))) of
        true ->
            case al_pairp(xa_air_ra_res_save_plan(CspRa)) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_op_p(CspIr, bl)) of
                        true ->
                            xa_be_a64_ir_has_op_p(CspIr, 'stp-off');
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    JtblSrc = string_join(
        [
            "(air-module a64_jtbl_mask",
            "(func sw_i8 ((a i8)) -> (i64) (block entry ((a i8))",
            "(= (x i8) (l.and a (i 128))) (switch x",
            xa_be_a64_jtbl_arms_text(0, 64, "b0", nil),
            "(128 (b1)) (default (bd)))) (block b0 () (ret (i 10))) (block b1 () (ret (i 128)))",
            "(block bd () (ret (i 42))))",
            "(func sw_i64 ((a i64)) -> (i64) (block entry ((a i64))",
            "(= (x i64) (l.and a (i 7))) (switch x",
            xa_be_a64_jtbl_arms_text(0, 8, "b0", nil),
            "(default (bd)))) (block b0 () (ret (i 1))) (block bd () (ret (i 2)))))"
        ],
        " "
    ),
    JtPr = xa_air_parse_str(JtblSrc),
    JtCr = case al_truthy(al_car(JtPr)) of
        true -> xa_be_a64_compile_mod_opts(al_cdr(JtPr), #{}, xa_cmod_new(), nil, true);
        false -> xa_air_err("jt parse")
    end,
    JtIrs = case al_truthy(xa_air_err_p(JtCr)) of
        true -> nil;
        false -> al_nth(0, al_cdr(JtCr))
    end,
    JtOk = case (is_list(JtIrs) andalso JtIrs =/= []) of
        true ->
            case al_pairp(al_cdr(JtIrs)) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_op_p(al_nth(0, JtIrs), 'ldr-rx')) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_cmp_i_p(al_nth(0, JtIrs), 129)) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_op_p(al_nth(1, JtIrs), 'ldr-rx')) of
                                        true ->
                                            (not al_truthy(xa_be_a64_ir_has_cmp_i_p(al_nth(1, JtIrs), 8)));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    FusSrc = "(air-module a64_fus_test\n              (func fus_all ((a i64) (b i64) (c i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((a i64) (b i64) (c i64))\n                  (= (lt b1) (l.ult a (i 4)))\n                  (= (cl i64) (l.select lt a (i 4)))\n                  (= (sh i64) (l.shl b (i 5)))\n                  (= (xr i64) (l.xor cl sh))\n                  (= (sh2 i64) (l.shr xr (i 16)))\n                  (= (bf i64) (l.and sh2 (i 127)))\n                  (= (p1 i64) (l.mul a b))\n                  (= (m1 i64) (l.add p1 bf))\n                  (= (p2 i64) (l.mul b c))\n                  (= (m2 i64) (l.sub m1 p2))\n                  (= (ng i64) (l.sub (i 0) m2))\n                  (ret ng))))",
    FusPr = xa_air_parse_str(FusSrc),
    FusCr = case al_truthy(al_car(FusPr)) of
        true -> xa_be_a64_compile_mod_opts(al_cdr(FusPr), #{}, xa_cmod_new(), nil, true);
        false -> xa_air_err("fus parse")
    end,
    FusIr = case al_truthy(xa_air_err_p(FusCr)) of
        true -> nil;
        false -> al_nth(0, al_nth(0, al_cdr(FusCr)))
    end,
    FusOk = case (not al_truthy(xa_air_err_p(FusCr))) of
        true ->
            case (not al_truthy(xa_be_a64_ir_has_op_p(FusIr, cset))) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_op_p(FusIr, csel)) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_op_p(FusIr, 'eor-r-lsl')) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_op_p(FusIr, ubfm)) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_op_p(FusIr, madd)) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_op_p(FusIr, msub)) of
                                                        true ->
                                                            xa_be_a64_ir_has_op_p(FusIr, 'neg-r');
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
    end,
    [EncOk, CspOk, JtOk, FusOk].

%% Check segment of `xa-be-a64-p4-codegen-selftest`: Peephole unit checks (jump-thread, mov-op/mem fwd, retarget, ubfx, ext-m, tst->tbz, mov...
%% Evaluates bindings `p-out` through `bad-ldp` in order and returns the list (p-out peep-ok peep-snd-ok bad-ldp) consumed by later checks.
% local
xa_be_a64_p4_codegen_selftest_peephole_unit_checks_jump() ->
    POut = xa_be_a64_peephole(
        [
            [lbl, "p4_fn"],
            ['mov-rr', 1, 0],
            ['and-bm', 1, 1, 0, 2],
            ['add-i', 2, 0, 14],
            ['add-i', 2, 0, 14],
            [movz, 16, 6152, 0],
            [movz, 16, 6152, 0],
            [ubfm, 3, 0, 16, 63],
            ['and-bm', 3, 3, 0, 6],
            ['v-smov-b', 4, 0, 0],
            [sbfm, 4, 4, 0, 7],
            ['add-i', 5, 0, 1],
            ['mov-rr', 6, 5],
            ['mov-rr', 5, 1],
            ['str-x', 16, 2, 24],
            ['str-x', 4, 2, 40],
            ['str-x', 6, 2, 56],
            ['str-x', 5, 2, 72],
            ['tst-bm', 0, 61, 0],
            [bcond, "eq", 101],
            [lbl, 100],
            [b, 102],
            [lbl, 101],
            ['stur-q', 30, 29, -32],
            ['ldur-q', 30, 29, -32],
            ['ldur-q', 1, 0, 0],
            ['ldur-q', 2, 0, 16],
            ['ldur-x', 0, 0, 0],
            ['ldur-x', 1, 0, 8],
            ['stur-x', 1, 2, 8],
            ['stur-x', 3, 2, 16],
            ['add-r', 7, 0, 1],
            ['ldur-x', 7, 7, 0],
            ['add-r-lsl', 8, 0, 1, 3],
            ['ldur-x', 8, 8, 0],
            ['mov-rr', 2, 1],
            ['cmp-i', 2, 7],
            [bcond, "eq", 102],
            ['and-bm', 2, 2, 0, 2],
            ['mov-rr', 16, 2],
            ['stur-x', 16, 29, -48],
            [lbl, 102],
            [movz, 0, 7, 0],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    Ld65k = lists:reverse(xa_be_a64_emit_load_off_onto(x, 16, 28, 65496, 17, nil)),
    PeepOk = case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['and-bm', 1, 0, 0, 2])) of
        true ->
            case (xa_be_a64_ir_count_op_loop(POut, 'add-i', 0) =:= 2) of
                true ->
                    case (xa_be_a64_ir_count_op_loop(POut, movz, 0) =:= 2) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, [ubfm, 3, 0, 16, 22])) of
                                true ->
                                    case (not al_truthy(xa_be_a64_ir_has_op_p(POut, sbfm))) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['add-i', 6, 0, 1])) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, [tbnz, 0, 3, 102])) of
                                                        true ->
                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(POut, 'tst-bm'))) of
                                                                true ->
                                                                    case (not al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['ldur-q', 30, 29, -32]))) of
                                                                        true ->
                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['ldp-q-off', 1, 2, 0, 0])) of
                                                                                true ->
                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['ldur-x', 0, 0, 0])) of
                                                                                        true ->
                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['ldur-x', 1, 0, 8])) of
                                                                                                true ->
                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['stp-off', 1, 3, 2, 1])) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['stur-x', 2, 29, -48])) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['ldr-rx', 7, 0, 1, 0])) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['ldr-rx', 8, 0, 1, 1])) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['cmp-i', 1, 7])) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(POut, ['and-bm', 2, 1, 0, 2])) of
                                                                                                                                                true ->
                                                                                                                                                    case (xa_list_len(Ld65k) =:= 2) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(Ld65k, ['add-i12', 16, 28, 15])) of
                                                                                                                                                                true ->
                                                                                                                                                                    xa_be_a64_ir_has_exact_op_p(Ld65k, ['ldr-x', 16, 16, 4056]);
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
    end,
    PBX16 = xa_be_a64_peephole(
        [
            [lbl, "f_bx16"],
            ['mov-rr', 16, 1],
            ['stur-x', 2, 16, 0],
            [b, 10],
            [lbl, 20],
            [ret],
            [lbl, 10],
            ['mov-rr', 0, 16],
            [ret]
        ]
    ),
    PBRx17 = xa_be_a64_peephole(
        [
            [lbl, "f_brx17"],
            ['add-r-lsl', 17, 20, 3, 3],
            ['stur-x', 16, 17, 0],
            [b, 12],
            [lbl, 22],
            [ret],
            [lbl, 12],
            ['add-i', 0, 17, 16],
            [ret]
        ]
    ),
    POvlQ = xa_be_a64_peephole([[lbl, "f_ovlq"], ['stur-q', 0, 29, -64], ['stur-q', 1, 29, -72], ['ldur-q', 0, 29, -64], [ret]]),
    POvlX = xa_be_a64_peephole([[lbl, "f_ovlx"], ['stur-x', 0, 29, -16], ['stur-x', 1, 29, -20], ['ldur-x', 0, 29, -16], [ret]]),
    PeepSndOk = case al_truthy(xa_be_a64_ir_has_exact_op_p(PBX16, ['mov-rr', 16, 1])) of
        true ->
            case al_truthy(xa_be_a64_ir_has_exact_op_p(PBRx17, ['add-r-lsl', 17, 20, 3, 3])) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(POvlQ, ['ldur-q', 0, 29, -64])) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(POvlX, ['ldur-x', 0, 29, -16])) of
                                true ->
                                    case al_truthy(xa_be_a64_ins_fp_below_p(['add-r', 1, 2, 29], -8)) of
                                        true ->
                                            xa_be_a64_ins_fp_below_p(['ldr-rx', 1, 2, 29, 0], -8);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    BadLdp = xa_be_a64_check_ir_opts([[lbl, "f"], ['ldp-off', 1, 1, 29, -2], [ret]], nil, 0, true),
    [POut, PeepOk, PeepSndOk, BadLdp].

%% Self-test for Round 2 AArch64 encodings, fast bitmask encoder, peephole/liveness DCE/retarget/fusions,
%% 1-apart LDP/STP + xzr STP pairing, isel (`csinc`/`csinv`/`cmp-i12`/`adds-i12`), shared epilogue, and MV clamp fix.
xa_be_a64_r2_codegen_selftest() ->
    _ExactArmv8WordEncodingsVals = xa_be_a64_r2_codegen_selftest_exact_armv8_word_encodings(),
    EncOk = al_car(_ExactArmv8WordEncodingsVals),
    AdrOk = al_nth(1, _ExactArmv8WordEncodingsVals),
    BmOk = al_nth(2, _ExactArmv8WordEncodingsVals),
    R2P = al_nth(3, _ExactArmv8WordEncodingsVals),
    Peep2Ok = al_nth(4, _ExactArmv8WordEncodingsVals),
    _FullAirLCompilationVals = xa_be_a64_r2_codegen_selftest_full_air_l_compilation(),
    IrIsel = al_car(_FullAirLCompilationVals),
    IrEpi = al_nth(1, _FullAirLCompilationVals),
    IselOk = al_nth(2, _FullAirLCompilationVals),
    BadAadd = al_nth(3, _FullAirLCompilationVals),
    BadAstr = al_nth(4, _FullAirLCompilationVals),
    BadCmps = al_nth(5, _FullAirLCompilationVals),
    RevHp = al_nth(6, _FullAirLCompilationVals),
    RevFl = al_nth(7, _FullAirLCompilationVals),
    RevAl = al_nth(8, _FullAirLCompilationVals),
    RevTr = al_nth(9, _FullAirLCompilationVals),
    RevGcBl = al_nth(10, _FullAirLCompilationVals),
    RevGcTr = al_nth(11, _FullAirLCompilationVals),
    RevFpMv = al_nth(12, _FullAirLCompilationVals),
    _GX29DerivedRegistersVals = xa_be_a64_r2_codegen_selftest_x29_derived(),
    RevFpSub = al_car(_GX29DerivedRegistersVals),
    RevXzr = al_nth(1, _GX29DerivedRegistersVals),
    RevFpAlias = al_nth(2, _GX29DerivedRegistersVals),
    RevFpOff = al_nth(3, _GX29DerivedRegistersVals),
    RevFpLoop = al_nth(4, _GX29DerivedRegistersVals),
    RevOk = xa_be_a64_r2_codegen_selftest_rev_ok(
        RevHp,
        RevFl,
        RevAl,
        RevTr,
        RevGcBl,
        RevGcTr,
        RevFpMv,
        RevFpSub,
        RevXzr,
        RevFpAlias,
        RevFpOff,
        RevFpLoop
    ),
    case (al_truthy(EncOk) andalso
        al_truthy(AdrOk) andalso
        al_truthy(BmOk) andalso
        al_truthy(Peep2Ok) andalso
        al_truthy(IselOk) andalso
        al_truthy(RevOk) andalso
        al_null(al_car(BadAadd)) andalso
        al_null(al_car(BadAstr)) andalso
        al_null(al_car(BadCmps))) of
        true -> true;
        false ->
            error(("a64 r2 codegen selftest failed: " ++ format_sexp(
    [
        enc,
        EncOk,
        adr,
        AdrOk,
        bm,
        BmOk,
        peep2,
        Peep2Ok,
        isel,
        IselOk,
        rev,
        RevOk,
        baadd,
        al_car(BadAadd),
        bastr,
        al_car(BadAstr),
        bcmps,
        al_car(BadCmps),
        'r2-p',
        R2P,
        'rev-hp',
        RevHp,
        'rev-fl',
        RevFl,
        'rev-al',
        RevAl,
        'rev-tr',
        RevTr,
        'ir-isel',
        IrIsel,
        'ir-epi',
        IrEpi
    ]
)))
    end.

%% Check segment of `xa-be-a64-r2-codegen-selftest`: Exact ARMv8 word encodings verified against GNU objdump -D -b binary -m aarch64
%% Evaluates bindings `enc-ok` through `peep2-ok` in order and returns the list (enc-ok adr-ok bm-ok r2-p peep2-ok) consumed by later checks.
% local
xa_be_a64_r2_codegen_selftest_exact_armv8_word_encodings() ->
    EncOk = ((xa_be_a64_inst_word([csinc, 0, 1, 2, "eq"], 0, nil) == 2592212000) andalso
        (xa_be_a64_inst_word([csinv, 0, 1, 2, "ne"], 0, nil) == 3665956896) andalso
        (xa_be_a64_inst_word([csneg, 0, 1, 1, "ge"], 0, nil) == 3665929248) andalso
        (xa_be_a64_inst_word(['cmp-i12', 0, 1], 0, nil) == 4047504415) andalso
        (xa_be_a64_inst_word(['cmn-i12', 0, 1], 0, nil) == 2973762591) andalso
        (xa_be_a64_inst_word(['adds-i12', 0, 1, 1], 0, nil) == 2973762592) andalso
        (xa_be_a64_inst_word(['subs-i12', 0, 1, 1], 0, nil) == 4047504416) andalso
        (xa_be_a64_inst_word(['cmp-r-lsl', 0, 1, 3], 0, nil) == 3942714399) andalso
        (xa_be_a64_inst_word(['cmp-r-lsr', 0, 1, 3], 0, nil) == 3946908703) andalso
        (xa_be_a64_inst_word(['cmp-r-asr', 0, 1, 3], 0, nil) == 3951103007) andalso
        (xa_be_a64_inst_word(['tst-r-lsl', 0, 1, 3], 0, nil) == 3925937183) andalso
        (xa_be_a64_inst_word(['tst-r-lsr', 0, 1, 3], 0, nil) == 3930131487) andalso
        (xa_be_a64_inst_word(['tst-r-asr', 0, 1, 3], 0, nil) == 3934325791) andalso
        (xa_be_a64_inst_word(['bic-r', 0, 1, 2], 0, nil) == 2317484064)),
    LblsA = al_put(#{}, "rt_val_t", [4259856]),
    WAldr = xa_be_a64_adrp_ldr_words(0, "rt_val_t", 4194480, LblsA),
    WAadd = xa_be_a64_adrp_add_words(0, "rt_val_t", 5, 4194480, LblsA),
    WAstr = xa_be_a64_adrp_str_words(1, 2, "rt_val_t", 4194480, LblsA),
    XaoExp = xa_be_a64_xao_widen_ext_bcond(
        [['adr-ldr-x', 0, "rt_val_t"], ['adr-lbl-add', 1, "xstr_0", 2], ['adr-str-x', 3, 4, "rt_val_t"]],
        #{},
        nil
    ),
    AdrOk = case (al_car(WAldr) == 2415919232) of
        true ->
            case (al_cdr(WAldr) == 4181723136) of
                true ->
                    case (al_car(WAadd) == 2415919232) of
                        true ->
                            case (al_cdr(WAadd) == 2432717824) of
                                true ->
                                    case (al_car(WAstr) == 2415919234) of
                                        true ->
                                            case (al_cdr(WAstr) == 4177528897) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(XaoExp, ['adr-lbl', 0, "rt_val_t"])) of
                                                        true ->
                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(XaoExp, ['ldr-x', 0, 0, 0])) of
                                                                true ->
                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(XaoExp, ['add-i', 1, 1, 2])) of
                                                                        true ->
                                                                            xa_be_a64_ir_has_exact_op_p(XaoExp, ['str-x', 3, 4, 0]);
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
    end,
    BmOk = ((xa_be_a64_encode_bitmask(7) =:= [1, 0, 2]) andalso
        (xa_be_a64_encode_bitmask(-8) =:= [1, 61, 60]) andalso
        (xa_be_a64_encode_bitmask(15) =:= [1, 0, 3]) andalso
        (xa_be_a64_encode_bitmask(-16) =:= [1, 60, 59]) andalso
        (xa_be_a64_encode_bitmask(255) =:= [1, 0, 7]) andalso
        (xa_be_a64_encode_bitmask(65535) =:= [1, 0, 15]) andalso
        (xa_be_a64_encode_bitmask(4294967295) =:= [1, 0, 31]) andalso
        (xa_be_a64_encode_bitmask(248) =:= [1, 61, 4]) andalso
        (xa_be_a64_encode_bitmask(-2) =:= [1, 63, 62]) andalso
        (xa_be_a64_encode_bitmask(-65536) =:= [1, 48, 47]) andalso
        al_null(xa_be_a64_encode_bitmask(0)) andalso
        al_null(xa_be_a64_encode_bitmask(-1)) andalso
        al_null(xa_be_a64_encode_bitmask(5))),
    R2P = xa_be_a64_peephole(
        [
            [lbl, "r2_fn"],
            ['add-i', 9, 0, 99],
            ['cmp-i', 1, 0],
            [cset, 10, "lt"],
            ['neg-r', 11, 1],
            ['cmp-i', 10, 0],
            [csel, 1, 11, 1, "ne"],
            ['cmp-i', 2, 0],
            [cset, 12, "gt"],
            ['add-r', 2, 2, 12],
            ['mvn-r', 13, 3],
            ['and-r', 3, 2, 13],
            [ubfm, 4, 1, 61, 60],
            ['and-bm', 4, 4, 61, 60],
            [ubfm, 6, 3, 8, 7],
            [sbfm, 6, 6, 56, 63],
            [ubfm, 7, 4, 61, 60],
            ['cmp-r', 6, 7],
            [bcond, "eq", 20],
            [movz, 16, 0, 0],
            ['stur-x', 16, 29, -16],
            ['stur-x', 6, 29, -8],
            ['ldur-x', 14, 29, -32],
            ['add-i', 0, 4, 1],
            ['ldur-x', 15, 29, -24],
            ['adr-lbl', 16, "rt_val_t"],
            ['ldr-x', 16, 16, 0],
            ['add-r', 0, 0, 14],
            ['add-r', 0, 0, 15],
            ['add-r', 0, 0, 16],
            ['add-r', 0, 0, 1],
            ['add-r', 0, 0, 2],
            ['add-r', 0, 0, 3],
            ['add-i', 5, 0, 8],
            ['stur-x', 2, 29, -48],
            ['mov-rr', 0, 5],
            [lbl, 20],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    R2Haz = xa_be_a64_peep_pair_ldst([['stur-x', 16, 29, -8], [movz, 16, 7, 0], ['stur-x', 16, 29, -16]], nil),
    Peep2Ok = case (not al_truthy(xa_be_a64_ir_has_exact_op_p(R2P, ['add-i', 9, 0, 99]))) of
        true ->
            case al_truthy(xa_be_a64_ir_has_exact_op_p(R2P, ['add-i', 0, 0, 8])) of
                true ->
                    case (not al_truthy(xa_be_a64_ir_has_exact_op_p(R2P, ['mov-rr', 0, 5]))) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(R2P, [csneg, 1, 1, 1, "ge"])) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(R2P, [csinc, 2, 2, 2, "le"])) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(R2P, ['bic-r', 3, 2, 3])) of
                                                true ->
                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(R2P, 'and-bm'))) of
                                                        true ->
                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(R2P, [sbfm, 6, 3, 0, 7])) of
                                                                true ->
                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(R2P, ['cmp-r-lsl', 6, 4, 3])) of
                                                                        true ->
                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(R2P, ['stp-off', 31, 6, 29, -2])) of
                                                                                true ->
                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(R2P, ['ldp-off', 14, 15, 29, -4])) of
                                                                                        true ->
                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(R2P, ['adr-ldr-x', 16, "rt_val_t"])) of
                                                                                                true ->
                                                                                                    (not al_truthy(xa_be_a64_ir_has_op_p(R2Haz, 'stp-off')));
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
            end;
        false -> nil
    end,
    [EncOk, AdrOk, BmOk, R2P, Peep2Ok].

%% Check segment of `xa-be-a64-r2-codegen-selftest`: Full AIR-L compilation checks: cmp-i12/cmn-i12/adds-i12, select->csinc/csinv, shared ep...
%% Evaluates bindings `r2-src` through `rev-fp-mv` in order and returns the list (ir-isel ir-epi isel-ok bad-aadd bad-astr bad-cmps rev-hp rev-fl rev-al rev-tr rev-gc-bl rev-gc-tr rev-fp-mv) consumed by later checks.
% local
xa_be_a64_r2_codegen_selftest_full_air_l_compilation() ->
    R2Src = "(air-module a64_r2_isel\n              (func callee ((x val)) -> (val val)\n                (attrs (effects) (caps))\n                (block entry ((x val)) (ret x x)))\n              (func r2_isel ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c1 b1) (l.eq x (i 4096)))\n                  (= (s1 i64) (l.select c1 y (i 1)))\n                  (= (c2 b1) (l.eq s1 (i -4096)))\n                  (= (s2 i64) (l.select c2 (i -1) s1))\n                  (= ((s3 i64) (ov b1)) (l.add.ovf s2 (i 4096)))\n                  (ret s3)))\n              (func r2_epi ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap) (caps))\n                (block entry ((x val) (n i64))\n                  (= ((r0 val) (r1 val)) (call (sym callee) x))\n                  (= (c1 b1) (l.eq n (i 1)))\n                  (br c1 (b1) (b2)))\n                (block b1 () (ret r0))\n                (block b2 ()\n                  (= (c2 b1) (l.eq n (i 2)))\n                  (br c2 (b3) (b4)))\n                (block b3 () (attrs cold) (ret r1))\n                (block b4 () (attrs cold) (ret x))))",
    R2Pr = xa_air_parse_str(R2Src),
    R2Mod = case al_truthy(al_car(R2Pr)) of
        true -> al_cdr(R2Pr);
        false -> error(("r2 parse: " ++ al_cdr(R2Pr)))
    end,
    R2Fmap = al_put(al_put(al_put(#{}, "callee", ["xfn_callee", "xclo_callee", 1]), "r2_isel", ["xfn_r2_isel", "xclo_r2_isel", 2]), "r2_epi", ["xfn_r2_epi", "xclo_r2_epi", 2]),
    R2Cr = xa_be_a64_compile_mod_opts(R2Mod, R2Fmap, xa_cmod_new(), nil, true),
    R2Irs = case al_truthy(xa_air_err_p(R2Cr)) of
        true -> nil;
        false -> al_nth(0, al_cdr(R2Cr))
    end,
    IrIsel = case (is_list(R2Irs) andalso R2Irs =/= []) of
        true -> al_nth(1, R2Irs);
        false -> nil
    end,
    IrEpi = case (is_list(R2Irs) andalso R2Irs =/= []) of
        true -> al_nth(2, R2Irs);
        false -> nil
    end,
    IselOk = case (not al_truthy(xa_air_err_p(R2Cr))) of
        true ->
            case al_truthy(xa_be_a64_ir_has_op_p(IrIsel, 'cmp-i12')) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_op_p(IrIsel, 'cmn-i12')) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_op_p(IrIsel, 'adds-i12')) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_op_p(IrIsel, csinc)) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_op_p(IrIsel, csinv)) of
                                                true ->
                                                    ((xa_be_a64_ir_count_op_loop(IrEpi, ret, 0) =:= 1) andalso
                                                        (xa_be_a64_ir_count_op_loop(IrEpi, csel, 0) =:= 1));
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
    end,
    BadAadd = xa_be_a64_check_ir_opts([[lbl, "f"], ['adr-lbl-add', 0, "xstr_0", 8], [ret]], nil, 0, true),
    BadAstr = xa_be_a64_check_ir_opts([[lbl, "f"], ['adr-str-x', 1, 1, "rt_val_t"], [ret]], nil, 0, true),
    BadCmps = xa_be_a64_check_ir_opts([[lbl, "f"], ['cmp-r-lsl', 0, 1, 64], [ret]], nil, 0, true),
    RevHp = xa_be_a64_peephole(
        [
            [lbl, "rev_hp"],
            ['add-i', 27, 27, 24],
            ['mov-rr', 0, 27],
            ['add-i', 26, 26, 16],
            ['ldr-x', 1, 26, 0],
            [bl, "rt_gc_run"],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevFl = xa_be_a64_peephole(
        [
            [lbl, "rev_fl"],
            ['cmp-i', 0, 1],
            [cset, 2, "eq"],
            ['cmp-i', 2, 0],
            [csel, 1, 3, 4, "ne"],
            [lbl, 10],
            [bcond, "eq", 10],
            ['mov-rr', 0, 1],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevAl = xa_be_a64_peephole([[lbl, "rev_al"], ['adr-lbl', 0, "rt_gc_run"], ['ldr-x', 0, 0, 0], ['str-x', 31, 28, 224], [ret]]),
    RevTr = xa_be_a64_peephole(
        [
            [lbl, "rev_tr"],
            ['adr-lbl', 16, 10],
            ['str-x', 16, 28, 208],
            ['add-i', 19, 0, 5],
            [b, "rt_err_type"],
            [lbl, 10],
            ['mov-rr', 0, 19],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevGcBl = xa_be_a64_peephole(
        [
            [lbl, "rev_gc_bl"],
            [movz, 19, 7, 0],
            [movz, 20, 7, 0],
            [bl, "rt_arena_exit"],
            ['ldp-off', 19, 20, 29, -4],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevGcTr = xa_be_a64_peephole([[lbl, "rev_gc_tr"], [movz, 21, 7, 0], [b, "rt_err_type"]]),
    RevFpMv = xa_be_a64_peephole(
        [
            [lbl, "rev_fp_mv"],
            [movz, 1, 11, 0],
            ['stur-x', 1, 29, -16],
            ['mov-rr', 2, 29],
            [movz, 3, 22, 0],
            ['stur-x', 3, 2, -16],
            ['ldur-x', 0, 29, -16],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    [
        IrIsel,
        IrEpi,
        IselOk,
        BadAadd,
        BadAstr,
        BadCmps,
        RevHp,
        RevFl,
        RevAl,
        RevTr,
        RevGcBl,
        RevGcTr,
        RevFpMv
    ].

%% Check segment of `xa-be-a64-r2-codegen-selftest`: (g) x29-derived registers (rev-4 R10 LOW-1): a store through a copy/offset of x29 made...
%% Evaluates bindings `rev-fp-sub` through `rev-fp-loop` in order and returns the list (rev-fp-sub rev-xzr rev-fp-alias rev-fp-off rev-fp-loop) consumed by later checks.
% local
xa_be_a64_r2_codegen_selftest_x29_derived() ->
    RevFpSub = xa_be_a64_peephole(
        [
            [lbl, "rev_fp_sub"],
            [movz, 1, 11, 0],
            ['stur-x', 1, 29, -16],
            ['subs-i', 2, 29, 16],
            [movz, 3, 22, 0],
            ['stur-x', 3, 2, 0],
            ['ldur-x', 0, 29, -16],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevXzr = xa_be_a64_peephole(
        [
            [lbl, "rev_xzr"],
            [ubfm, 1, 0, 61, 60],
            ['and-bm', 31, 1, 61, 60],
            ['mov-rr', 0, 1],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevFpAlias = xa_be_a64_peephole(
        [
            [lbl, "rev_fp_alias"],
            ['mov-rr', 2, 29],
            [movz, 1, 11, 0],
            ['stur-x', 1, 29, -16],
            [movz, 3, 22, 0],
            ['stur-x', 3, 2, -16],
            ['ldur-x', 0, 29, -16],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevFpOff = xa_be_a64_peephole(
        [
            [lbl, "rev_fp_off"],
            ['sub-i', 2, 29, 16],
            [movz, 1, 11, 0],
            ['stur-x', 1, 29, -16],
            [movz, 3, 22, 0],
            ['stur-x', 3, 2, 0],
            ['ldur-x', 0, 29, -16],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevFpLoop = xa_be_a64_peephole(
        [
            [lbl, "rev_fp_loop"],
            [movz, 19, 0, 0],
            [lbl, 13],
            [movz, 1, 11, 0],
            ['stur-x', 1, 29, -16],
            [movz, 3, 22, 0],
            ['stur-x', 3, 19, -16],
            ['ldur-x', 0, 29, -16],
            ['mov-rr', 19, 29],
            [cbnz, 0, 13],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    [RevFpSub, RevXzr, RevFpAlias, RevFpOff, RevFpLoop].

%% Check segment of `xa-be-a64-r2-codegen-selftest`: indirect entries: a `br` target (non-local label) and an address-taken catch handler en...
%% Evaluates bindings `rev-fp-esc` through `rev-ok` in order and returns `rev-ok`.
% local
xa_be_a64_r2_codegen_selftest_rev_ok(RevHp, RevFl, RevAl, RevTr, RevGcBl, RevGcTr, RevFpMv, RevFpSub, RevXzr, RevFpAlias, RevFpOff, RevFpLoop) ->
    RevFpEsc = xa_be_a64_peephole(
        [
            [lbl, "rev_fp_esc"],
            ['sub-i', 2, 29, 16],
            ['str-x', 2, 5, 0],
            [movz, 1, 11, 0],
            ['stur-x', 1, 29, -16],
            ['ldr-x', 4, 5, 0],
            [movz, 3, 22, 0],
            ['stur-x', 3, 4, 0],
            ['ldur-x', 0, 29, -16],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevFpCs = xa_be_a64_peephole(
        [
            [lbl, "rev_fp_cs"],
            ['mov-rr', 19, 29],
            [bl, "rt_fp_any"],
            [movz, 1, 11, 0],
            ['stur-x', 1, 29, -16],
            [movz, 3, 22, 0],
            ['stur-x', 3, 19, -16],
            ['ldur-x', 0, 29, -16],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevFpBr = xa_be_a64_peephole(
        [
            [lbl, "rev_fp_br"],
            ['mov-rr', 19, 29],
            ['ldr-x', 16, 28, 8],
            [br, 16],
            [lbl, "rev_fp_br_t"],
            [movz, 1, 11, 0],
            ['stur-x', 1, 29, -16],
            [movz, 3, 22, 0],
            ['stur-x', 3, 19, -16],
            ['ldur-x', 0, 29, -16],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevFpCatch = xa_be_a64_peephole(
        [
            [lbl, "rev_fp_catch"],
            ['mov-rr', 19, 29],
            ['adr-lbl', 0, ".Lrev_fp_h"],
            [bl, "rt_fp_try"],
            [b, ".Lrev_fp_out"],
            [lbl, ".Lrev_fp_h"],
            [movz, 1, 11, 0],
            ['stur-x', 1, 29, -16],
            [movz, 3, 22, 0],
            ['stur-x', 3, 19, -16],
            ['ldur-x', 0, 29, -16],
            [lbl, ".Lrev_fp_out"],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevFpAlloca = xa_be_a64_peephole_ex(
        [
            [lbl, "rev_fp_alloca"],
            ['sub-i', 2, 29, 128],
            ['sub-i', 4, 29, 16],
            [movz, 1, 11, 0],
            ['stur-x', 1, 29, -16],
            [movz, 3, 22, 0],
            ['str-x', 3, 2, 0],
            ['ldur-x', 0, 29, -16],
            ['stur-x', 3, 4, -8],
            ['ldur-x', 5, 29, -16],
            ['add-r', 0, 0, 5],
            ['str-x', 31, 28, 224],
            [ret]
        ],
        -64,
        true
    ),
    RevFpHeap = xa_be_a64_peephole(
        [
            [lbl, "rev_fp_heap"],
            ['sub-i12', 17, 29, 1],
            ['stur-x', 6, 17, -16],
            ['add-i', 17, 5, 8],
            [movz, 1, 11, 0],
            ['stur-x', 1, 29, -16],
            [movz, 3, 22, 0],
            ['str-x', 3, 17, 0],
            ['str-x', 3, 7, 8],
            ['ldur-x', 0, 29, -16],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    RevOk = case al_truthy(xa_be_a64_ir_has_exact_op_p(RevHp, ['add-i', 27, 27, 24])) of
        true ->
            case al_truthy(xa_be_a64_ir_has_exact_op_p(RevHp, ['mov-rr', 0, 27])) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RevHp, ['add-i', 26, 26, 16])) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFl, ['cmp-i', 2, 0])) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFl, [cset, 2, "eq"])) of
                                        true ->
                                            case (not al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_gc_run"))) of
                                                true ->
                                                    case (not al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_gc_entry"))) of
                                                        true ->
                                                            case (not al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_cli_file_arg"))) of
                                                                true ->
                                                                    case (not al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_val_to_i64"))) of
                                                                        true ->
                                                                            case al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_val_t")) of
                                                                                true ->
                                                                                    case al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_val_empty_str")) of
                                                                                        true ->
                                                                                            case al_truthy(xa_be_a64_peep_aligned8_lbl_p("rt_cli_argc")) of
                                                                                                true ->
                                                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(RevAl, 'adr-ldr-x'))) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RevAl, ['adr-lbl', 0, "rt_gc_run"])) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RevTr, ['add-i', 19, 0, 5])) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RevGcBl, [movz, 19, 7, 0])) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RevGcBl, [movz, 20, 7, 0])) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RevGcTr, [movz, 21, 7, 0])) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpMv, ['ldur-x', 0, 29, -16])) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpSub, ['ldur-x', 0, 29, -16])) of
                                                                                                                                                                true ->
                                                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_exact_op_p(RevXzr, ['mov-rr', 31, 1]))) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpAlias, ['ldur-x', 0, 29, -16])) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpOff, ['ldur-x', 0, 29, -16])) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpLoop, ['ldur-x', 0, 29, -16])) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpEsc, ['ldur-x', 0, 29, -16])) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpCs, ['ldur-x', 0, 29, -16])) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpBr, ['ldur-x', 0, 29, -16])) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpCatch, ['ldur-x', 0, 29, -16])) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpAlloca, ['ldur-x', 0, 29, -16]))) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpAlloca, ['ldur-x', 5, 29, -16])) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    (not al_truthy(xa_be_a64_ir_has_exact_op_p(RevFpHeap, ['ldur-x', 0, 29, -16])));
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
    end,
    RevOk.

%% Unit & adversarial regression tests for Round 3 AArch64 codegen: callee-saved remapping + frameless leaf recovery,
%% early-exit shrink-wrapping (with BTBL trap framing & swap hazard rejection), tbz/tbnz #63, ubfx/sbfx, LHS shift-cmp,
%% narrow-load boxed char cmp, spilled-base ldr-rx/str-rx, trap DCE, rt_tail_guard_chk x11 liveness, and dup mvclr removal.
xa_be_a64_r3_codegen_selftest() ->
    _PeepholeRound3CmpVals = xa_be_a64_r3_codegen_selftest_peephole_round_3_cmp(),
    R3P = al_car(_PeepholeRound3CmpVals),
    Peep3Ok = al_nth(1, _PeepholeRound3CmpVals),
    FrUnc = al_nth(2, _PeepholeRound3CmpVals),
    RcsLeaf = al_nth(3, _PeepholeRound3CmpVals),
    RcsOk = al_nth(4, _PeepholeRound3CmpVals),
    FrCnt = al_nth(5, _PeepholeRound3CmpVals),
    SwOut = al_nth(6, _PeepholeRound3CmpVals),
    SwHaz = al_nth(7, _PeepholeRound3CmpVals),
    SwOk = xa_be_a64_r3_codegen_selftest_sw_ok(FrUnc, FrCnt, SwOut, SwHaz),
    _FullAirLCompilationVals = xa_be_a64_r3_codegen_selftest_full_air_l_compilation(FrCnt),
    IrR3 = al_car(_FullAirLCompilationVals),
    Isel3Ok = al_nth(1, _FullAirLCompilationVals),
    Mv3Ok = al_nth(2, _FullAirLCompilationVals),
    case (al_truthy(Peep3Ok) andalso
        al_truthy(RcsOk) andalso
        al_truthy(SwOk) andalso
        al_truthy(Isel3Ok) andalso
        al_truthy(Mv3Ok)) of
        true -> true;
        false ->
            error(("a64 r3 codegen selftest failed: " ++ format_sexp(
    [
        peep3,
        Peep3Ok,
        rcs,
        RcsOk,
        sw,
        SwOk,
        isel3,
        Isel3Ok,
        mv3,
        Mv3Ok,
        'r3-p',
        R3P,
        'rcs-leaf',
        RcsLeaf,
        'sw-out',
        SwOut,
        'sw-haz',
        SwHaz,
        'ir-r3',
        IrR3
    ]
)))
    end.

%% Check segment of `xa-be-a64-r3-codegen-selftest`: Peephole Round 3: cmp-i 0 + b.lt/b.ge -> tbnz/tbz #63, 1-bit and-bm+cbz -> tbz,
%% Evaluates bindings `r3-p` through `sw-haz` in order and returns the list (r3-p peep3-ok fr-unc rcs-leaf rcs-ok fr-cnt sw-out sw-haz) consumed by later checks.
% local
xa_be_a64_r3_codegen_selftest_peephole_round_3_cmp() ->
    R3P = xa_be_a64_peephole(
        [
            [lbl, "r3_fn"],
            ['cmp-i', 0, 0],
            [bcond, "lt", 10],
            ['and-bm', 4, 1, 62, 0],
            [cbz, 4, 10],
            ['and-bm', 5, 2, 0, 10],
            [ubfm, 2, 5, 10, 63],
            [ubfm, 6, 3, 48, 47],
            [sbfm, 3, 6, 24, 63],
            [ubfm, 7, 1, 61, 60],
            ['cmp-r', 7, 2],
            [bcond, "lt", 10],
            ['ldr-rb', 8, 1, 2, 0],
            [ubfm, 8, 8, 61, 60],
            ['cmp-i', 8, 736],
            [bcond, "eq", 20],
            ['mov-rr', 9, 0],
            [bl, "rt_err_pair"],
            [brk, 0],
            [lbl, 10],
            ['str-x', 31, 28, 224],
            ['add-r', 0, 2, 3],
            ['str-x', 31, 28, 224],
            [ret],
            [lbl, 20],
            [movz, 11, 5, 0],
            [bl, "rt_tail_guard_chk"],
            ['str-x', 31, 28, 224],
            [ret]
        ]
    ),
    Peep3Ok = case al_truthy(xa_be_a64_ir_has_exact_op_p(R3P, [tbnz, 0, 63, 10])) of
        true ->
            case al_truthy(xa_be_a64_ir_has_exact_op_p(R3P, [tbz, 1, 2, 10])) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(R3P, [ubfm, 2, 2, 10, 10])) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(R3P, [sbfm, 3, 3, 8, 47])) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(R3P, ['cmp-r-lsl', 2, 1, 3])) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(R3P, [bcond, "gt", 10])) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(R3P, ['cmp-i', 8, 92])) of
                                                        true ->
                                                            case (not al_truthy(xa_be_a64_ir_has_exact_op_p(R3P, ['mov-rr', 9, 0]))) of
                                                                true ->
                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(R3P, [movz, 11, 5, 0])) of
                                                                        true ->
                                                                            (xa_be_a64_ir_count_op_loop(R3P, 'str-x', 0) =:= 2);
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
    end,
    FrUnc = al_vec([
        'a64-frame',
        nil,
        nil,
        0,
        0,
        0,
        0,
        ["x19"],
        [["x19" | -16]],
        [["x23" | -24]],
        nil,
        #{},
        -48,
        -64,
        -80,
        -96,
        96,
        #{},
        nil,
        #{},
        nil,
        0,
        0,
        #{},
        32,
        #{}
    ]),
    IrLeafCs = [
        [lbl, "r3_leaf"],
        ['ldr-x', 16, 28, 504],
        ['cmp-sp', 31, 16],
        [bcond, "ls", "rt_sb_stack_err"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 32],
        ['stur-x', 31, 29, -8],
        ['stp-off', 23, 19, 29, -3],
        ['mov-rr', 19, 0],
        ['add-i', 23, 1, 5],
        [cbz, 19, 10],
        ['add-r', 0, 19, 23],
        ['str-x', 31, 28, 224],
        ['ldp-off', 23, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 10],
        [bl, "rt_err_type"],
        [brk, 0]
    ],
    RcsLeaf = xa_be_a64_remap_callee_saved(IrLeafCs, FrUnc, nil, nil, #{}),
    IrCatchCs = [
        [lbl, "r3_catch"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 32],
        ['stur-x', 31, 29, -8],
        ['stp-off', 23, 19, 29, -3],
        ['adr-lbl', 16, 10],
        ['str-x', 16, 28, 208],
        ['mov-rr', 19, 0],
        ['add-i', 23, 1, 5],
        ['add-r', 0, 19, 23],
        [lbl, 10],
        ['str-x', 31, 28, 224],
        ['ldp-off', 23, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    RcsCatch = xa_be_a64_remap_callee_saved(IrCatchCs, FrUnc, nil, nil, #{}),
    RcsOk = case (not al_truthy(xa_be_a64_ir_has_op_p(RcsLeaf, 'stp-off'))) of
        true ->
            case (not al_truthy(xa_be_a64_ir_has_op_p(RcsLeaf, 'ldp-off'))) of
                true ->
                    case (not al_truthy(xa_be_a64_ir_has_op_p(RcsLeaf, 'ldp-post'))) of
                        true ->
                            case (not al_truthy(xa_be_a64_ir_uses_neg_fp_p(RcsLeaf))) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RcsLeaf, ['stp-pre', 29, 30, 31, -2])) of
                                        true ->
                                            case al_truthy(al_car(xa_be_a64_check_ir_opts(RcsLeaf, nil, 0, nil))) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_op_p(RcsCatch, 'stp-off')) of
                                                        true ->
                                                            xa_be_a64_ir_has_op_p(RcsCatch, 'ldp-off');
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
    end,
    FrCnt = al_vec([
        'a64-frame',
        true,
        nil,
        2,
        0,
        3,
        2,
        ["x19", "x20"],
        nil,
        nil,
        nil,
        #{},
        -48,
        -64,
        -80,
        -96,
        96,
        #{},
        nil,
        #{},
        nil,
        0,
        0,
        #{},
        32,
        #{}
    ]),
    IrSwIn = [
        [lbl, "r3_sw"],
        ['ldr-x', 16, 28, 504],
        ['cmp-sp', 31, 16],
        [bcond, "ls", "rt_sb_stack_err"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 48],
        [movz, 16, 3, 0],
        ['stur-x', 16, 29, -8],
        ['stp-off', 20, 19, 29, -3],
        [movz, 16, 7, 0],
        ['stur-x', 16, 29, -32],
        ['tst-bm', 0, 0, 2],
        [bcond, "ne", 10],
        ['mov-rr', 19, 0],
        ['mov-rr', 20, 1],
        [cbz, 19, 20],
        [bl, "rt_alloc"],
        ['add-r', 0, 0, 20],
        ['str-x', 31, 28, 224],
        ['ldp-off', 20, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 20],
        ['mov-rr', 0, 20],
        ['str-x', 31, 28, 224],
        ['ldp-off', 20, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 10],
        [bl, "rt_err_type"],
        [brk, 0]
    ],
    SwOut = al_car(xa_be_a64_shrink_wrap(IrSwIn, FrCnt, nil, nil, xa_cmod_new())),
    IrSwHaz = [
        [lbl, "r3_swhaz"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 32],
        ['stur-x', 31, 29, -8],
        ['stp-off', 20, 19, 29, -3],
        ['mov-rr', 19, 0],
        ['mov-rr', 20, 1],
        [cbz, 2, 20],
        [bl, "rt_alloc"],
        ['str-x', 31, 28, 224],
        ['ldp-off', 20, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 20],
        ['mov-rr', 0, 20],
        ['add-r', 0, 0, 19],
        ['str-x', 31, 28, 224],
        ['ldp-off', 20, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    SwHaz = al_car(xa_be_a64_shrink_wrap(IrSwHaz, FrUnc, true, nil, xa_cmod_new())),
    [R3P, Peep3Ok, FrUnc, RcsLeaf, RcsOk, FrCnt, SwOut, SwHaz].

%% Check segment of `xa-be-a64-r3-codegen-selftest`: Regression #1: multi-insn movz/movk x16 entry constant MUST NOT split across prologue
%% Evaluates bindings `ir-sw-x16a` through `sw-ok` in order and returns `sw-ok`.
% local
xa_be_a64_r3_codegen_selftest_sw_ok(FrUnc, FrCnt, SwOut, SwHaz) ->
    IrSwX16a = [
        [lbl, "r3_sw_x16a"],
        ['ldr-x', 16, 28, 504],
        ['cmp-sp', 31, 16],
        [bcond, "ls", "rt_sb_stack_err"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 32],
        ['stur-x', 31, 29, -8],
        ['stp-off', 20, 19, 29, -3],
        [movz, 16, 46080, 0],
        [movk, 16, 37282, 1],
        ['cmp-r', 0, 16],
        [bcond, "eq", 20],
        [movz, 16, 1, 0],
        [bl, "rt_alloc"],
        ['str-x', 31, 28, 224],
        ['ldp-off', 20, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 20],
        [movz, 0, 6216, 0],
        ['str-x', 31, 28, 224],
        ['ldp-off', 20, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    SwX16a = al_car(xa_be_a64_shrink_wrap(IrSwX16a, FrUnc, nil, nil, xa_cmod_new())),
    IrSwX16b = [
        [lbl, "r3_sw_x16b"],
        ['ldr-x', 16, 28, 504],
        ['cmp-sp', 31, 16],
        [bcond, "ls", "rt_sb_stack_err"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 48],
        [movz, 16, 3, 0],
        ['stur-x', 16, 29, -8],
        ['stp-off', 20, 19, 29, -3],
        [movz, 16, 7, 0],
        ['stur-x', 16, 29, -32],
        [mul, 3, 0, 16],
        ['cmp-i', 3, 168],
        [bcond, "eq", 20],
        [bl, "rt_alloc"],
        ['str-x', 31, 28, 224],
        ['ldp-off', 20, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 20],
        [movz, 0, 7992, 0],
        ['str-x', 31, 28, 224],
        ['ldp-off', 20, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    SwX16b = al_car(xa_be_a64_shrink_wrap(IrSwX16b, FrCnt, nil, nil, xa_cmod_new())),
    IrSwX16c = [
        [lbl, "r3_sw_x16c"],
        ['ldr-x', 16, 28, 504],
        ['cmp-sp', 31, 16],
        [bcond, "ls", "rt_sb_stack_err"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 48],
        [movz, 16, 3, 0],
        ['stur-x', 16, 29, -8],
        ['stp-off', 20, 19, 29, -3],
        [movz, 16, 7, 0],
        ['stur-x', 16, 29, -32],
        [cbz, 0, 20],
        [bl, "rt_alloc"],
        ['str-x', 31, 28, 224],
        ['ldp-off', 20, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 20],
        ['mov-rr', 0, 16],
        ['str-x', 31, 28, 224],
        ['ldp-off', 20, 19, 29, -3],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    SwX16c = al_car(xa_be_a64_shrink_wrap(IrSwX16c, FrCnt, nil, nil, xa_cmod_new())),
    IrSwX17a = [
        [lbl, "r15_sw_x17a"],
        ['ldr-x', 16, 28, 504],
        ['cmp-sp', 31, 16],
        [bcond, "ls", "rt_sb_stack_err"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 32],
        [movz, 16, 3, 0],
        [movz, 17, 7, 0],
        ['stp-off', 17, 16, 29, -2],
        ['stp-off', 17, 17, 29, -4],
        ['cmp-i', 0, 0],
        [csel, 0, 2, 17, "gt"],
        [cbz, 1, 20],
        [bl, "rt_alloc"],
        ['str-x', 31, 28, 224],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 20],
        ['str-x', 31, 28, 224],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    SwX17a = al_car(xa_be_a64_shrink_wrap(IrSwX17a, FrCnt, nil, nil, xa_cmod_new())),
    IrSwX17b = [
        [lbl, "r15_sw_x17b"],
        ['ldr-x', 16, 28, 504],
        ['cmp-sp', 31, 16],
        [bcond, "ls", "rt_sb_stack_err"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 32],
        [movz, 16, 3, 0],
        [movz, 17, 7, 0],
        ['stp-off', 17, 16, 29, -2],
        ['stp-off', 17, 17, 29, -4],
        [cbz, 0, 20],
        [bl, "rt_alloc"],
        ['str-x', 31, 28, 224],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 20],
        ['mov-rr', 0, 17],
        ['str-x', 31, 28, 224],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    SwX17b = al_car(xa_be_a64_shrink_wrap(IrSwX17b, FrCnt, nil, nil, xa_cmod_new())),
    ScmAdjIr = [
        [lbl, "f"],
        [cbz, 0, 100],
        ['mov-rr', 5, 3],
        [cbnz, 1, 200],
        [movz, 5, 0, 0],
        ['add-r', 0, 5, 5],
        [ret],
        [lbl, 100],
        [lbl, 200],
        ['add-r', 0, 5, 0],
        [ret]
    ],
    ScmAdjOut = xa_be_a64_peep_sink_cold_mov(ScmAdjIr),
    ScmOkIr = [
        [lbl, "f"],
        ['mov-rr', 5, 3],
        [cbnz, 1, 200],
        [movz, 5, 0, 0],
        ['add-r', 0, 5, 5],
        [ret],
        [lbl, 200],
        ['add-r', 0, 5, 0],
        [ret]
    ],
    ScmOkOut = xa_be_a64_peep_sink_cold_mov(ScmOkIr),
    SwOk = case (xa_be_a64_ir_index_exact(SwOut, ['tst-bm', 0, 0, 2], 0) < xa_be_a64_ir_index_exact(SwOut, ['stp-pre', 29, 30, 31, -2], 0)) of
        true ->
            case (xa_be_a64_ir_index_exact(SwOut, [cbz, 0, al_nth(2, al_nth(5, SwOut))], 0) < xa_be_a64_ir_index_exact(SwOut, ['stp-pre', 29, 30, 31, -2], 0)) of
                true ->
                    case al_truthy(al_car(xa_be_a64_check_ir_opts(SwOut, true, 3, nil))) of
                        true ->
                            case (xa_be_a64_ir_index_exact(SwHaz, [cbz, 2, 20], 0) > xa_be_a64_ir_index_exact(SwHaz, ['stp-pre', 29, 30, 31, -2], 0)) of
                                true ->
                                    case (xa_be_a64_ir_index_exact(SwX16a, [movz, 16, 46080, 0], 0) < xa_be_a64_ir_index_exact(SwX16a, [movk, 16, 37282, 1], 0)) of
                                        true ->
                                            case al_truthy(al_car(xa_be_a64_check_ir_opts(SwX16a, nil, 0, nil))) of
                                                true ->
                                                    ((xa_be_a64_ir_index_exact(SwX16b, [mul, 3, 0, 16], 0) > xa_be_a64_ir_index_exact(SwX16b, ['stp-pre', 29, 30, 31, -2], 0)) andalso
                                                        (xa_be_a64_ir_index_exact(SwX16c, [cbz, 0, 20], 0) > xa_be_a64_ir_index_exact(SwX16c, ['stp-pre', 29, 30, 31, -2], 0)) andalso
                                                        (xa_be_a64_ir_index_exact(SwX17a, [csel, 0, 2, 17, "gt"], 0) > xa_be_a64_ir_index_exact(SwX17a, ['stp-pre', 29, 30, 31, -2], 0)) andalso
                                                        (xa_be_a64_ir_index_exact(SwX17b, [cbz, 0, 20], 0) > xa_be_a64_ir_index_exact(SwX17b, ['stp-pre', 29, 30, 31, -2], 0)) andalso
                                                        (ScmAdjOut =:= ScmAdjIr) andalso
                                                        (ScmOkOut =:= [
                                                            [lbl, "f"],
                                                            [cbnz, 1, 200],
                                                            [movz, 5, 0, 0],
                                                            ['add-r', 0, 5, 5],
                                                            [ret],
                                                            [lbl, 200],
                                                            ['mov-rr', 5, 3],
                                                            ['add-r', 0, 5, 0],
                                                            [ret]
                                                        ]));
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
    end,
    SwOk.

%% Check segment of `xa-be-a64-r3-codegen-selftest`: Full AIR-L compilation checks: sign-bit tbnz #63, and+shr -> ubfx, shl+sar -> sbfx, shi...
%% Evaluates bindings `r3-src` through `mv3-ok` in order and returns the list (ir-r3 isel3-ok mv3-ok) consumed by later checks.
% local
xa_be_a64_r3_codegen_selftest_full_air_l_compilation(FrCnt) ->
    R3Src = "(air-module a64_r3_isel\n              (func r3_sign ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c b1) (l.lt x (i 0)))\n                  (br c (neg) (pos)))\n                (block neg () (ret y))\n                (block pos ()\n                  (= (a i64) (l.and x (i 2047)))\n                  (= (u i64) (l.shr a (i 10)))\n                  (= (s1 i64) (l.shl y (i 16)))\n                  (= (s2 i64) (l.sar s1 (i 24)))\n                  (= (r i64) (l.add u s2))\n                  (= (sh i64) (l.shl r (i 3)))\n                  (= (c2 b1) (l.lt sh x))\n                  (br c2 (lo) (hi)))\n                (block lo () (ret r))\n                (block hi () (ret x))))",
    R3Pr = xa_air_parse_str(R3Src),
    R3Mod = case al_truthy(al_car(R3Pr)) of
        true -> al_cdr(R3Pr);
        false -> error(("r3 parse: " ++ al_cdr(R3Pr)))
    end,
    R3Fmap = al_put(#{}, "r3_sign", ["xfn_r3_sign", "xclo_r3_sign", 2]),
    R3Cr = xa_be_a64_compile_mod_opts(R3Mod, R3Fmap, xa_cmod_new(), nil, true),
    IrR3 = case al_truthy(xa_air_err_p(R3Cr)) of
        true -> nil;
        false -> al_nth(0, al_nth(0, al_cdr(R3Cr)))
    end,
    Isel3Ok = case (not al_truthy(xa_air_err_p(R3Cr))) of
        true ->
            case (al_truthy(xa_be_a64_ir_has_op_p(IrR3, tbnz)) orelse
                al_truthy(xa_be_a64_ir_has_op_p(IrR3, tbz))) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(IrR3, [ubfm, 2, 0, 10, 10])) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_op_p(IrR3, sbfm)) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_op_p(IrR3, 'cmp-r-lsl')) of
                                        true ->
                                            ((xa_be_a64_rt_fixed_arity_1("rt_b_cons") == 2) andalso
                                                (xa_be_a64_rt_fixed_arity_1("rt_b_self") == 0) andalso
                                                (xa_be_a64_rt_fixed_arity_1("rt_jit_invoke_tramp") == 7) andalso
                                                (xa_be_a64_rt_fixed_arity_1("rt_unknown_xyz") == -1));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    MvDeadIr = lists:reverse(al_nth(0, xa_be_a64_emit_mv_gpr_recv_core(
    ["x0", "x1", "x2"],
    [al_cons(gpr, 0), al_cons(gpr, 1), al_cons(gpr, 2)],
    [true, nil, nil],
    FrCnt,
    nil,
    [nil, nil, xa_cmod_new()]
))),
    MvLiveIr = lists:reverse(al_nth(0, xa_be_a64_emit_mv_gpr_recv_core(
    ["x0", "x1", "x2"],
    [al_cons(gpr, 0), al_cons(gpr, 1), al_cons(gpr, 2)],
    [true, true, nil],
    FrCnt,
    nil,
    [nil, nil, xa_cmod_new()]
))),
    Mv3Ok = case (not al_truthy(xa_be_a64_ir_has_op_p(MvDeadIr, 'ldp-off'))) of
        true ->
            case (not al_truthy(xa_be_a64_ir_has_exact_op_p(MvDeadIr, ['ldr-x', 16, 28, 224]))) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(MvDeadIr, ['str-x', 31, 28, 224])) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(MvLiveIr, ['ldp-off', 17, 16, 28, 27])) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(MvLiveIr, ['ccmp-i', 17, 1, 4, "eq"])) of
                                        true ->
                                            (not al_truthy(xa_be_a64_ir_has_op_p(MvLiveIr, bcond)));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    [IrR3, Isel3Ok, Mv3Ok].

%% Exercise late branch, addressing, and frame peepholes and their rejection cases.
xa_be_a64_r5_local_peep_selftest() ->
    LoopIr = [
        [lbl, "fn"],
        [movz, 0, 0, 0],
        [lbl, 10],
        ['cmp-i', 0, 3],
        [bcond, "ge", 12],
        [lbl, 11],
        ['add-i', 0, 0, 1],
        [b, 10],
        [lbl, 12],
        [ret]
    ],
    LoopOut = [
        [lbl, "fn"],
        [movz, 0, 0, 0],
        [b, 10],
        [lbl, 11],
        ['add-i', 0, 0, 1],
        [lbl, 10],
        ['cmp-i', 0, 3],
        [bcond, "lt", 11],
        [lbl, 12],
        [ret]
    ],
    NoRotate = [[lbl, "fn"], [lbl, 10], [cbz, 3, 12], [lbl, 11], [align8], [b, 10], [lbl, 12], [ret]],
    Adr = ['add-r-lsl', 13, 8, 12, 3],
    Mid = ['ldr-rx', 14, 9, 12, 0],
    Mem = ['stur-x', 14, 13, 0],
    StoreIr = [
        ['stur-x', 0, 29, -16],
        ['ldur-x', 0, 29, -16],
        ['stp-off', 1, 2, 29, -4],
        ['ldur-x', 2, 29, -24],
        [lbl, 1],
        ['ldur-x', 1, 29, -32],
        [ret]
    ],
    StoreOut = [['stur-x', 0, 29, -16], ['stp-off', 1, 2, 29, -4], [lbl, 1], ['ldur-x', 1, 29, -32], [ret]],
    Wide = lists:reverse(al_nth(0, xa_be_a64_init_nil_slots(0, 10, [nil, nil, nil]))),
    WideEdge = lists:reverse(al_nth(0, xa_be_a64_init_nil_slots(119, 127, [nil, nil, nil]))),
    case (xa_be_a64_peep_rotate_loops(LoopIr, nil) =:= LoopOut) of
        true ->
            case (xa_be_a64_peep_rotate_loops(NoRotate, nil) =:= NoRotate) of
                true ->
                    case (xa_be_a64_peep_branch_select([bcond, "eq", 12], [['add-i', 0, 1, 1], [lbl, 12]], 12) =:= [csinc, 0, 0, 1, "eq"]) of
                        true ->
                            case (xa_be_a64_peep_branch_select([bcond, "ne", 12], [[movn, 2, 0, 0], [lbl, 12]], 12) =:= [csinv, 2, 2, 31, "ne"]) of
                                true ->
                                    case al_null(xa_be_a64_peep_branch_select([bcond, "eq", 12], [['mov-rr', 0, 31], [lbl, 12]], 12)) of
                                        true ->
                                            case al_null(xa_be_a64_peep_branch_select([bcond, "eq", 12], [[lbl, 11], ['mov-rr', 0, 1], [lbl, 12]], 12)) of
                                                true ->
                                                    case (xa_be_a64_peep_bwd_fold_addr_middle(Adr, Mid, Mem, 0) =:= ['str-rx', 14, 8, 12, 1]) of
                                                        true ->
                                                            case al_null(xa_be_a64_peep_bwd_fold_addr_middle(Adr, ['ldr-rx', 8, 9, 12, 0], Mem, 0)) of
                                                                true ->
                                                                    case al_null(xa_be_a64_peep_bwd_fold_addr_middle(Adr, ['ldr-rx', 14, 9, 13, 0], Mem, 0)) of
                                                                        true ->
                                                                            case al_null(xa_be_a64_peep_bwd_fold_addr_middle(Adr, Mid, Mem, xa_be_a64_peep_gbit(13))) of
                                                                                true ->
                                                                                    case (xa_be_a64_peep_final_reloads(StoreIr, -64, nil) =:= StoreOut) of
                                                                                        true ->
                                                                                            case (xa_be_a64_peep_final_reloads(StoreIr, -8, nil) =:= StoreIr) of
                                                                                                true ->
                                                                                                    case (Wide =:= [
                                                                                                        ['stur-x', 16, 29, -16],
                                                                                                        ['v-dup-gpr', d2, 31, 16],
                                                                                                        ['stp-q-off', 31, 31, 29, -3],
                                                                                                        ['stp-q-off', 31, 31, 29, -5],
                                                                                                        ['stur-x', 16, 29, -88]
                                                                                                    ]) of
                                                                                                        true ->
                                                                                                            case (WideEdge =:= [['v-dup-gpr', d2, 31, 16], ['stp-q-off', 31, 31, 29, -62], ['stp-q-off', 31, 31, 29, -64]]) of
                                                                                                                true ->
                                                                                                                    xa_be_a64_csp_own_peep_selftest();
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
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Verify csp-v1 owner tracking across diamond csel/csneg and fused tbnz, plus fpd/x17 cold-safepoint save preservation.
xa_be_a64_csp_own_peep_selftest() ->
    O7 = al_vec([7, 1, nil]),
    O8 = al_vec([8, 0, nil]),
    O9 = al_vec([9, 0, nil]),
    O12a = al_vec([12, 0, nil]),
    O12b = al_vec([12, 3, nil]),
    O12c = al_vec([12, 4, nil]),
    O16 = al_vec([16, 0, nil]),
    IMovz = [movz, 21, 8192, 1],
    ILdur = ['ldur-x', 0, 19, 6],
    CselIn = [[bcond, "gt", 10], ['mov-rr', 21, 1], [b, 11], [lbl, 10], IMovz, [lbl, 11], ILdur],
    CselOin = [O7, O7, O7, O8, O8, O9, O9],
    CselOut = [IMovz, [csel, 21, 21, 1, "gt"], ILdur],
    CselOout = xa_be_a64_own_step(CselIn, CselOin, CselOut),
    CsnegOout = xa_be_a64_own_step(CselIn, CselOin, [IMovz, [csneg, 21, 21, 21, "le"], ILdur]),
    IBl = [bl, "xfn_1"],
    ILbl16 = [lbl, 20],
    BrIn = [IBl, ['tst-bm', 0, 54, 0], [bcond, "ne", 21], ILbl16],
    BrOin = [O12a, O12b, O12c, O16],
    BrOout = xa_be_a64_own_step(BrIn, BrOin, [IBl, [tbnz, 0, 10, 21], ILbl16]),
    SwOout = xa_be_a64_own_step(BrIn, BrOin, [IBl, ['cmp-i', 0, 7], [cbnz, 0, 21], ILbl16]),
    Cm = [[10 | 3], [12 | 3]],
    Fpd8 = xa_be_a64_peep_gbit(8),
    case (al_nth(1, CselOout) =:= O8) of
        true ->
            case (al_nth(1, CsnegOout) =:= O8) of
                true ->
                    case (al_nth(1, BrOout) =:= O12c) of
                        true ->
                            case al_null(al_nth(2, SwOout)) of
                                true ->
                                    case (xa_be_a64_peep_copy_prop_fpd(['str-x', 10, 17, 0], Cm, 0) =:= ['str-x', 10, 17, 0]) of
                                        true ->
                                            case (xa_be_a64_peep_copy_prop_fpd(['str-x', 10, 8, 0], Cm, Fpd8) =:= ['str-x', 10, 8, 0]) of
                                                true ->
                                                    case (xa_be_a64_peep_copy_prop_fpd(['stp-off', 10, 12, 8, -2], Cm, Fpd8) =:= ['stp-off', 10, 12, 8, -2]) of
                                                        true ->
                                                            case (xa_be_a64_peep_copy_prop_fpd(['str-x', 10, 5, 0], Cm, Fpd8) =:= ['str-x', 3, 5, 0]) of
                                                                true ->
                                                                    xa_be_a64_td_x1617_selftest();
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

%% Verify `xa-be-a64-peep-fold-tail-diamond` rejects upward-exposed `x16`/`x17`/`movk` reads in `seq-s` while allowing
%% internal `x16` definitions and non-scratch `seq-s`, plus `xa-be-a64-own-step` dst-retarget same-tail ownership.
xa_be_a64_td_x1617_selftest() ->
    Ref = al_put(#{}, 10, 1),
    Bm = #{},
    Br = [bcond, "gt", 10],
    TdX16 = [['mov-rr', 0, 16], [b, 11], [lbl, 10], ['ldur-x', 16, 29, -64], ['mov-rr', 0, 16], [lbl, 11]],
    TdX17 = [['mov-rr', 0, 17], [b, 11], [lbl, 10], ['ldur-x', 17, 29, -64], ['mov-rr', 0, 17], [lbl, 11]],
    TdMovk = [[movk, 16, 1, 1], [b, 11], [lbl, 10], ['ldur-x', 16, 29, -64], [movk, 16, 1, 1], [lbl, 11]],
    TdDef16 = [
        [movz, 16, 42, 0],
        ['mov-rr', 0, 16],
        [b, 11],
        [lbl, 10],
        ['neg-r', 2, 2],
        [movz, 16, 42, 0],
        ['mov-rr', 0, 16],
        [lbl, 11]
    ],
    TdDef16k = [
        [movz, 16, 42, 0],
        [movk, 16, 1, 1],
        ['mov-rr', 0, 16],
        [b, 11],
        [lbl, 10],
        ['neg-r', 2, 2],
        [movz, 16, 42, 0],
        [movk, 16, 1, 1],
        ['mov-rr', 0, 16],
        [lbl, 11]
    ],
    TdOk = [['mov-rr', 0, 1], [b, 11], [lbl, 10], ['neg-r', 1, 1], ['mov-rr', 0, 1], [lbl, 11]],
    ISt = ['stur-x', 1, 0, 24],
    IB = [b, 3],
    O4 = al_vec([6, 4, nil]),
    O5 = al_vec([6, 5, nil]),
    O6 = al_vec([6, 6, nil]),
    O8 = al_vec([6, 8, nil]),
    O10 = al_vec([6, 10, nil]),
    OwnIn = [
        ISt,
        ['add-i', 1, 0, 5],
        ['ldur-x', 19, 1, 19],
        ['mov-rr', 2, 20],
        ['add-i', 2, 2, 8],
        ['mov-rr', 20, 2],
        IB
    ],
    OwnOin = [O4, O5, O6, al_vec([6, 7, nil]), O8, O10, O10],
    OwnOut = [ISt, ['ldr-x', 19, 0, 24], ['add-i', 20, 20, 8], IB],
    OwnRes = xa_be_a64_own_step(OwnIn, OwnOin, OwnOut),
    (al_null(xa_be_a64_peep_fold_tail_diamond(Br, TdX16, 10, Ref, Bm)) andalso
        al_null(xa_be_a64_peep_fold_tail_diamond(Br, TdX17, 10, Ref, Bm)) andalso
        al_null(xa_be_a64_peep_fold_tail_diamond(Br, TdMovk, 10, Ref, Bm)) andalso
        al_pairp(xa_be_a64_peep_fold_tail_diamond(Br, TdDef16, 10, Ref, Bm)) andalso
        al_pairp(xa_be_a64_peep_fold_tail_diamond(Br, TdDef16k, 10, Ref, Bm)) andalso
        al_pairp(xa_be_a64_peep_fold_tail_diamond(Br, TdOk, 10, Ref, Bm)) andalso
        (al_nth(1, OwnRes) =:= O6) andalso
        (al_nth(2, OwnRes) =:= O8)).

%% Seed parcopy simulator state `(cons regs mem)`: register location `"xN"`/`"dN"` or `(raw-slot k)` (via frame `fr`)
%% initially holds the location itself as a unique token.
xa_be_a64_pcmix_seed(Loc, Regs, Mem, Fr) ->
    case is_list(Loc) of
        true -> al_cons(al_put(Regs, Loc, Loc), Mem);
        false -> al_cons(Regs, al_put(Mem, maps:get(al_nth(1, Loc), xa_be_a64_fr_raw_map(Fr), nil), Loc))
    end.

%% Seed every destination and source location of a parallel copy `copies` (`(dst . src)` pairs) with its own token.
xa_be_a64_pcmix_init(Copies, Regs, Mem, Fr) ->
    case (Copies =:= nil orelse Copies =:= []) of
        true -> al_cons(Regs, Mem);
        false ->
            S1 = xa_be_a64_pcmix_seed(al_car(al_car(Copies)), Regs, Mem, Fr),
            S2 = xa_be_a64_pcmix_seed(al_cdr(al_car(Copies)), al_car(S1), al_cdr(S1), Fr),
            xa_be_a64_pcmix_init(al_cdr(Copies), al_car(S2), al_cdr(S2), Fr)
    end.

%% Execute the `x29`-relative move subset a lowered parallel copy may contain over register map `regs` and 8-byte slot
%% map `mem` (a 16-byte `q` store also writes `hi` into the upper lane); returns `(cons regs mem)`, or nil on other ops.
xa_be_a64_pcmix_sim(Xs, Regs, Mem) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Regs, Mem);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            A = al_nth(1, Ins),
            B = al_nth(2, Ins),
            Off = case al_pairp(al_cdr(al_cdr(al_cdr(Ins)))) of
                true -> al_nth(3, Ins);
                false -> 0
            end,
            MemP = (B =:= 29),
            case Op of
                'mov-rr' -> xa_be_a64_pcmix_sim(
                    al_cdr(Xs),
                    al_put(Regs, ("x" ++ al_str(A)), maps:get(("x" ++ al_str(B)), Regs, nil)),
                    Mem
                );
                AlCase_1 when AlCase_1 =:= 'fmov-dd'; AlCase_1 =:= 'v-mov' -> xa_be_a64_pcmix_sim(
                    al_cdr(Xs),
                    al_put(Regs, ("d" ++ al_str(A)), maps:get(("d" ++ al_str(B)), Regs, nil)),
                    Mem
                );
                'fmov-xd' -> xa_be_a64_pcmix_sim(
                    al_cdr(Xs),
                    al_put(Regs, ("x" ++ al_str(A)), maps:get(("d" ++ al_str(B)), Regs, nil)),
                    Mem
                );
                'fmov-dx' -> xa_be_a64_pcmix_sim(
                    al_cdr(Xs),
                    al_put(Regs, ("d" ++ al_str(A)), maps:get(("x" ++ al_str(B)), Regs, nil)),
                    Mem
                );
                AlCase_2 when AlCase_2 =:= 'ldur-x'; AlCase_2 =:= 'ldr-x' -> case al_truthy(MemP) of
                    true -> xa_be_a64_pcmix_sim(al_cdr(Xs), al_put(Regs, ("x" ++ al_str(A)), maps:get(Off, Mem, nil)), Mem);
                    false -> nil
                end;
                AlCase_3 when AlCase_3 =:= 'stur-x'; AlCase_3 =:= 'str-x' -> case al_truthy(MemP) of
                    true -> xa_be_a64_pcmix_sim(al_cdr(Xs), Regs, al_put(Mem, Off, maps:get(("x" ++ al_str(A)), Regs, nil)));
                    false -> nil
                end;
                AlCase_4 when AlCase_4 =:= 'ldur-d'; AlCase_4 =:= 'ldr-d'; AlCase_4 =:= 'ldur-q'; AlCase_4 =:= 'ldr-q' -> case al_truthy(MemP) of
                    true -> xa_be_a64_pcmix_sim(al_cdr(Xs), al_put(Regs, ("d" ++ al_str(A)), maps:get(Off, Mem, nil)), Mem);
                    false -> nil
                end;
                AlCase_5 when AlCase_5 =:= 'stur-d'; AlCase_5 =:= 'str-d' -> case al_truthy(MemP) of
                    true -> xa_be_a64_pcmix_sim(al_cdr(Xs), Regs, al_put(Mem, Off, maps:get(("d" ++ al_str(A)), Regs, nil)));
                    false -> nil
                end;
                AlCase_6 when AlCase_6 =:= 'stur-q'; AlCase_6 =:= 'str-q' -> case al_truthy(MemP) of
                    true ->
                        xa_be_a64_pcmix_sim(
                            al_cdr(Xs),
                            Regs,
                            al_put(al_put(Mem, Off, maps:get(("d" ++ al_str(A)), Regs, nil)), al_wrap((Off + 8)), hi)
                        );
                    false -> nil
                end;
                _ -> nil
            end
    end.

%% True when every `(dst . src)` copy in `rem` finds `src`'s initial token at `dst` in the final simulator state.
xa_be_a64_pcmix_check(Rem, Regs, Mem, Fr) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true -> true;
        false -> case al_truthy(begin
            D = al_car(al_car(Rem)),
            (case is_list(D) of
            true -> maps:get(D, Regs, nil);
            false -> maps:get(maps:get(al_nth(1, D), xa_be_a64_fr_raw_map(Fr), nil), Mem, nil)
        end =:= al_cdr(al_car(Rem)))
        end) of
            true -> xa_be_a64_pcmix_check(al_cdr(Rem), Regs, Mem, Fr);
            false -> nil
        end
    end.

%% Resolve, lower and simulate one AArch64 parallel copy, returning true when it delivers every source to its destination.
xa_be_a64_pcmix_run(Copies, Fr) ->
    Movs = xa_air_ra_resolve_parcopy(Copies, "x16"),
    Ins = lists:reverse(al_car(xa_be_a64_emit_parcopy_movs(Movs, Fr, [nil, nil, nil]))),
    Init = xa_be_a64_pcmix_init(Copies, #{}, #{}, Fr),
    Fin = xa_be_a64_pcmix_sim(Ins, al_car(Init), al_cdr(Init)),
    case (not (Fin =:= nil orelse Fin =:= [])) of
        true ->
            xa_be_a64_pcmix_check(Copies, al_car(Fin), al_cdr(Fin), Fr);
        false -> nil
    end.

%% Compile a standalone privileged AIR-L module with `main () -> (i64)` to a Linux AArch64 ELF64 executable
%% whose `_start` calls `xfn_main` and exits with its return code (for multi-target qemu-aarch64 regression tests).
% !caps: (!io !fs-rw)
xa_be_a64_air_elf_cli() ->
    Args = xa_obj_cli_after_dd(sys_argv()),
    InPath = al_nth(0, Args),
    OutPath = al_nth(1, Args),
    Pr = xa_air_parse_str(read_file(InPath)),
    M = case al_truthy(al_car(Pr)) of
        true -> al_cdr(Pr);
        false -> error(("A64 AIR-L parse failed: " ++ al_str(al_cdr(Pr))))
    end,
    Cmod = case ((xa_list_len(Args) >= 3) andalso (al_nth(2, Args) =:= "--a64-dotprod")) of
        true -> xa_be_a64_cmod_with_dotprod(xa_cmod_new(), on);
        false -> xa_cmod_new()
    end,
    Res = xa_be_a64_compile_mod_opts(M, #{}, Cmod, nil, true),
    Irs = case al_truthy(xa_air_err_p(Res)) of
        true -> error(al_str(al_cdr(Res)));
        false -> al_nth(1, Res)
    end,
    FnIr = xa_obj_flatten_irs_rev(Irs, nil),
    StartIr = [[lbl, "_start"], ['adr-lbl', 28, "tc_stub"], [bl, "xfn_main"], [movz, 8, 94, 0], [svc, 0]],
    Elf = xa_be_a64_emit_elf(xa_append_fast(StartIr, FnIr), [[align16], [lbl, "tc_stub"], [zeros, 4096]], 0),
    xa_obj_write_file(OutPath, xa_chunks_to_bytes(al_cdr(Elf))),
    0.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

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

