# [Alien pure view (python) | 26 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Compact Wave 2 parallel work-stealing pool routines (part 1).
# local
def xa_air_rt_w2p_pool_g_1():
    return xa_std_parse_lisp("(routine\"rt_w2p_in_jit_call_p\"nil i64(let((node i64(load i64(i64->ptr(+(tc-load base)400))0)))(while(!= node 0)(if(!=(load i64(i64->ptr(+ node 33554352))0)2)(ret 1))(set! node(load i64(i64->ptr(+ node 33554424))0)))(ret 0)))(routine\"rt_w2p_run_fresh_arena\"((th val)(direct i64))->(val)($x9(d(tc-load arena-depth))($x13 d(ret($x12 direct(call\"rt_w2p_call_clo_barrier\"th 0 0)(call-rt\"rt_b_xa_try\"th))))($x8(tc(tc-load base)cd(if(u> d 64)64 d)nb(shl cd 5)sbuf(ptr->i64(alloca 2560))abase(tc-load arena-base)aep(tc-load arena-epoch)ep0(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt)))(memcpy(i64->ptr sbuf)(i64->ptr(+ tc 63424))nb)(if(> cd 1)(memcpy(i64->ptr(+ sbuf 2048))(i64->ptr(+ tc 72192))(shl cd 3)))(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store arena-epoch 0)(let((res val($x12 direct(call\"rt_w2p_call_clo_barrier\"th 0 0)(call-rt\"rt_b_xa_try\"th))))(memcpy(i64->ptr(+ tc 63424))(i64->ptr sbuf)nb)(if(> cd 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ sbuf 2048))(shl cd 3)))(tc-store arena-depth cd)(tc-store arena-epoch aep)(if(!=(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))ep0)($x9(ns(tc-load nursery-start)i 0)(while(< i cd)($x45(+(+ tc 63424)(shl i 5))0 ns)(set! i(+ i 1)))(tc-store arena-base ns))(tc-store arena-base abase))($x9(top(+(+ tc 63424)(shl(- cd 1)5)))($x45 top 16(or($x6 top 16)1)))(ret res)))))(routine\"rt_w2p_try_fresh_arena\"((th val))->(val)(tailcall\"rt_w2p_run_fresh_arena\"th 0))(routine\"rt_w2p_task_fresh_arena\"((th val))->(val)($x16(==(tc-load sandbox)0)\"rt_w2p_run_fresh_arena\"th 1)(let*((res val(call\"rt_w2p_run_fresh_arena\"th 0))(rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24)))($x14(!=(call\"rt_w2p_is_ok_sym\"tag)0)payload)(call-void\"rt_fatal_str\"payload)(ret(nil))))(routine\"rt_w2p_task_vec_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(av val(load val sp 48)))(ret(call-rt\"rt_call_clo_vec\"fn av))))(routine\"rt_w2p_task_fresh_p\"nil i64(if(==(tc-load arena-depth)0)(ret 0))(let((sb i64(tc-load sandbox)))(ret(if(or(== sb 0)(== sb 3))1 0))))(routine\"rt_call_clo_task\"((clo val)($x7 argc argv_i))->(val)($x16(and(== argc 0)(!=(call\"rt_w2p_task_fresh_p\")0))\"rt_w2p_task_fresh_arena\"clo)(tailcall\"rt_w2p_call_clo_barrier\"clo argc argv_i))(routine\"rt_w2p_call_clo_barrier\"((clo val)($x7 argc argv_i))->(val)(let((saved_ct i64(tc-load catch-top)))($x13 saved_ct(ret(call-rt\"rt_call_clo\"clo argc argv_i)))($x8(tc(tc-load base)rec(+ saved_ct 32))(if(== rec(+ tc 63392))(set! rec(+ tc 66624))($x11(u>= rec(+ tc 69632))(call-void\"rt_err_catch_depth\")(ret(nil))))(let((rp ptr(i64->ptr rec)))($x3 rp 0 saved_ct 8(fp-get)16(ptr->i64(alloca 8))24(sym-addr\"rt_bad_ret\"))(tc-store catch-top rec)(let((res val(call-rt\"rt_call_clo\"clo argc argv_i)))(tc-store catch-top saved_ct)(ret res))))))(routine\"rt_call_clo_task_vec\"((clo val)(args_vec val))->(val)(if(!=(call\"rt_w2p_task_fresh_p\")0)(let((th val(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_task_vec_entry\")0 2(nil))))($x50(-(val->i64 th)4)40 clo)($x50(-(val->i64 th)4)48 args_vec)(tailcall\"rt_w2p_task_fresh_arena\"th)))(let((saved_ct i64(tc-load catch-top)))($x13 saved_ct(ret(call-rt\"rt_call_clo_vec\"clo args_vec)))($x8(tc(tc-load base)rec(+ saved_ct 32))(if(== rec(+ tc 63392))(set! rec(+ tc 66624))($x11(u>= rec(+ tc 69632))(call-void\"rt_err_catch_depth\")(ret(nil))))(let((rp ptr(i64->ptr rec)))($x3 rp 0 saved_ct 8(fp-get)16(ptr->i64(alloca 8))24(sym-addr\"rt_bad_ret\"))(tc-store catch-top rec)(let((res val(call-rt\"rt_call_clo_vec\"clo args_vec)))(tc-store catch-top saved_ct)(ret res))))))(routine\"rt_w2p_apply1_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(arg val(load val sp 48)))(ret(call-clo fn arg))))")

# Compact Wave 2 parallel work-stealing pool routines (part 2).
# local
def xa_air_rt_w2p_pool_g_2():
    return xa_std_parse_lisp("(routine\"rt_w2p_actor_reclaim_heap\"((tc i64))-> nil(attrs noguard)(call-void\"rt_w2p_pool_reset_scratch\")(tc-store is-major 0)(if(==($x6(+ tc 69632)0)0)($x9(os(tc-load old-start)oe(tc-load old-end)alt_s(tc-load old-alt-start)alt_e(tc-load old-alt-end)rb(tc-load remset-buf)rc(tc-load remset-cap)ns(tc-load nursery-start)ne(tc-load nursery-end))(if(and(!= os 0)(u> oe os))(sys-void munmap os(- oe os)))(tc-store old-start 0)(tc-store old-end 0)(tc-store old-bump 0)(if(and(!= alt_s 0)(!= alt_s os)(!= alt_s ns)(u> alt_e alt_s))(sys-void munmap alt_s(- alt_e alt_s)))(tc-store old-alt-start 0)(tc-store old-alt-end 0)(if(and(!= rb 0)(> rc 0))(sys-void munmap rb(shl rc 3)))(tc-store remset-buf 0)(tc-store remset-count 0)(tc-store remset-cap 0)(if(and(!= ns 0)(u> ne ns)(u>(- ne ns)65536))($x9(nend(+ ns 65536))(sys-void munmap nend(- ne nend))(tc-store nursery-end nend)(tc-store nursery-size 65536)(hl-set nend)))(tc-store semi-size 65536))))")

# Compact Wave 2 parallel work-stealing pool routines (part 3).
# local
def xa_air_rt_w2p_pool_g_3():
    return xa_std_parse_lisp("(routine\"rt_w2p_actor_catch\"((msg val))-> nil(attrs noguard noreturn)(let*(($x2 tc(tc-load base)act(load i64(i64->ptr(+ tc 264))0)sv($x12 act($x6 act 96)0))(cur_msg val msg))($x45(+ tc 63392)0 0)($x45(+ tc 504)0 0)($x11(== sv 0)(call-void\"rt_write_cstr\"2(data\"rt_d_err_pfx\"))(call-void\"rt_write_cstr\"2 cur_msg)(call-void\"rt_write_cstr\"2(data\"rt_d_nl\"))(sys-void exit_group 1)(ret))($x45(+ tc 344)0(load i64(i64->ptr sv)0))($x45(+ tc 352)0(load i64(i64->ptr sv)8))($x45(+ tc 360)0(load i64(i64->ptr sv)16))($x45(+ tc 376)0(load i64(i64->ptr sv)24))($x45(+ tc 384)0(load i64(i64->ptr sv)32))($x45(+ tc 392)0(load i64(i64->ptr sv)40))(while(!=($x6(+ tc 69632)0)0)(call-void\"rt_sb_unlock_locks\"cur_msg)($x8(sb_ptr($x6(+ tc 69632)0)is_n($x6 sb_ptr 2376)in_sblim(tc-load sb-stack-limit)out_sblim($x6 sb_ptr 216)mw(val->i64 cur_msg)mobj(and mw -8)ns0(tc-load nursery-start)ne0(tc-load nursery-end)os0(tc-load old-start)oe0(tc-load old-end))($x11(and(!= in_sblim 0)(!= in_sblim out_sblim))(tc-store sb-stack-limit 0)(sys-void munmap(- in_sblim 131072)16777216))($x15(or(and(!= ns0 0)(u>= mobj ns0)(u< mobj ne0))(and(!= os0 0)(u>= mobj os0)(u< mobj oe0)))cur_msg(data\"rt_d_msg_user\"))($x13 is_n($x9(j0(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_job\"))0))($x12 j0(let(($x2 jn($x6 j0 8)nw(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0))(done_p ptr(i64->ptr(sym-addr\"rt_pool_l0_done\"))))(xchg i64(i64->ptr j0)16 jn)(while(== 1 1)($x9(d(load-acq i64 done_p 0))(if(u>= d nw)(break))(sys-void futex(sym-addr\"rt_pool_l0_done\")128 d 0 0 0)))($x48(sym-addr\"rt_pool_l0_job\")0 0)($x9(out_a($x6 j0 40)mbytes($x6 j0 48)k 0)($x12 out_a(while(< k jn)($x9(e(loadx i64(i64->ptr out_a)k 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8))))(set! k(+ k 1))))($x12 mbytes(sys-void munmap j0 mbytes))))))($x9(j1(xchg i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0 0))($x12 j1(xchg i64(i64->ptr j1)16($x6 j1 8)))(while(== 1 1)($x9(h(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0))(if(== h 0)(break))(sys-void futex(sym-addr\"rt_pool_l1_helpers\")128 h 0 0 0)))($x12 j1($x9(jn1($x6 j1 8)out_a($x6 j1 40)k 0)($x12 out_a(while(< k jn1)($x9(e(loadx i64(i64->ptr out_a)k 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8))))(set! k(+ k 1))))))))(call-void\"rt_w2p_pool_exit_steal\"sb_ptr)))(call-void\"rt_sb_unlock_locks\"cur_msg)(while(== 1 1)(let((node i64(load i64(i64->ptr(+ tc 400))0)))(if(== node 0)(break))($x45(+ tc 400)0(load i64(i64->ptr(+ node 33554424))0))(sys-void munmap node 33554432)))($x45(+ tc 280)0 0)($x45(+ tc 288)0 0)($x45(+ tc 296)0 0)($x45(+ tc 304)0 0)($x45(+ tc 480)0 0)($x45(+ tc 488)0 0)(let((sblim i64(tc-load sb-stack-limit)))(if(!= sblim 0)(progn(tc-store sb-stack-limit 0)(sys-void munmap(- sblim 131072)16777216))))(call-void\"rt_w2p_actor_reclaim_heap\"tc)(call-void\"rt_sb_longjmp\"(nil))(ret)))")

# Compact Wave 2 parallel work-stealing pool routines (part 4).
# local
def xa_air_rt_w2p_pool_g_4():
    return xa_std_parse_lisp("(routine\"rt_w2p_apply_list_entry\"nil ->(val)(let*(($x2 tc0(tc-load base)act(load i64(i64->ptr(+ tc0 264))0))(sv ptr(alloca 48)))($x3 sv 0($x6(+ tc0 344)0)8($x6(+ tc0 352)0)16($x6(+ tc0 360)0)24($x6(+ tc0 376)0)32($x6(+ tc0 384)0)40($x6(+ tc0 392)0))($x45 act 96(ptr->i64 sv))($x45(+ tc0 63392)0(sym-addr\"rt_w2p_actor_catch\"))(tc-store sandbox 0)(let*((fn val(load val(i64->ptr act)80))(amsg i64(load i64(i64->ptr act)88)))($x50 act 80(nil))(let((args val(nil)))(if(!= amsg 0)(let-mv((dec val)(ok i64))(call\"rt_wire_decode\"amsg)($x45 act 88 0)(call-void\"rt_w2p_msg_free\"amsg)(if(!= ok 0)(set! args dec))))(let((_ign val(call-rt\"rt_apply_list\"fn args)))($x8(tc1(tc-load base)act1($x6(+ tc1 264)0))($x45(+ tc1 63392)0 0)($x12 act1($x45 act1 96 0))(call-void\"rt_w2p_actor_reclaim_heap\"tc1))(ret(nil)))))))(routine\"rt_w2p_pmap_chunk_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(v val(load val sp 48))($x2 lo(sar(val->i64(load val sp 56))3)hi(sar(val->i64(load val sp 64))3)cnt(- hi lo))(out val(call\"rt_w2p_alloc_vec_nil\"cnt))(i i64 0))(while(< i cnt)(let*((el val(loadx val(i64->ptr(-(val->i64 v)5))(+ lo i)8 16))(res val(call-clo fn el))($x2 oobj(-(val->i64 out)5)ns(tc-load nursery-start)ne(tc-load nursery-end)))(if(and(u>= oobj ns)(u< oobj ne))(storex val(i64->ptr oobj)i 8 16 res)(call-void\"rt_rem_slot\"(+ oobj(+ 16(shl i 3)))(val->i64 res))))(set! i(+ i 1)))(ret out)))(routine\"rt_w2p_coll_elem\"((coll val)(idx i64))->(val)(let*(($x2 w(val->i64 coll)sub(and(load i64(i64->ptr(- w 5))0)248))(iv val(fix-word(shl idx 3))))($x14(== sub 104)(loadx val(i64->ptr(- w 5))idx 8 16))($x14(== sub 136)(call\"rt_b_i64_vec_ref\"coll iv))($x14(== sub 56)(call\"rt_b_f64_vec_ref\"coll iv))($x14(== sub 88)(call\"rt_b_f32_vec_ref\"coll iv))($x14(== sub 184)(call\"rt_b_i32_vec_ref\"coll iv))(ret(call\"rt_b_u8_vec_ref\"coll iv))))(routine\"rt_w2p_pfold_chunk_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(map_fn val(load val sp 40))(comb val(load val sp 48))(acc val(load val sp 56))(xs val(load val sp 64))($x2 lo(sar(val->i64(load val sp 72))3)hi(sar(val->i64(load val sp 80))3)sub($x42(val->i64 xs))i lo))($x11(and(== sub 104)(==($x6(-(val->i64 comb)4)8)(sym-addr\"rt_b_add\")))(while(< i hi)(let*((el val(loadx val(i64->ptr(-(val->i64 xs)5))i 8 16))(mv val(call-clo map_fn el))($x2 aw(val->i64 acc)mw(val->i64 mv)))($x13(and(or aw mw)7)(let-mv((sw i64)(ov b1))(add-ovf aw mw)(if ov($x10 acc(call-clo comb acc mv)acc(i64->val sw))))(set! acc(call-clo comb acc mv))))(set! i(+ i 1)))(ret acc))(if(== sub 104)(while(< i hi)(let*((el val(loadx val(i64->ptr(-(val->i64 xs)5))i 8 16))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 136)(while(< i hi)(let*((raw i64(loadx i64(i64->ptr(-(val->i64 xs)5))i 8 16))(el val(if(==(sar(shl raw 3)3)raw)(fix-word(shl raw 3))(call\"rt_i64_to_val\"raw)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 248)(while(< i hi)(let*((el val(fix-word(shl($x5(i64->ptr(+(-(val->i64 xs)5)16))i)3)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 184)(while(< i hi)(let*((el val(fix-word(shl(sext i64(loadx i32(i64->ptr(-(val->i64 xs)5))i 4 16))3)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(while(< i hi)(let*((el val(call\"rt_w2p_coll_elem\"xs i))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))))))(ret acc)))(routine\"rt_w2p_alloc_vec_nil\"((n i64))->(val)(if(or(< n 0)(> n 33554432))(progn(call-void\"rt_prim_oob\")(ret(nil))))(let*((totb i64(+ 16(* n 8)))(p i64(call\"rt_alloc\"totb))(pp ptr(i64->ptr p))(i i64 0))(store i64 pp 0(or(shl totb 8)104))(store i64 pp 8 n)(while(< i n)(storex val pp i 8 16(nil))(set! i(+ i 1)))(ret(i64->val(or p 5)))))")

# Compact Wave 2 parallel work-stealing pool routines (part 5).
# local
def xa_air_rt_w2p_pool_g_5():
    return [
        [
            sym("routine"),
            "rt_w2p_count_allowed_cpus",
            None,
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("fd"),
                    [sym("sys"), sym("openat"), -100, [sym("val->i64"), [sym("data"), "rt_d_w2p_thread_status"]], 0, 0]
                ],
                [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("buf"), sym("ptr"), [sym("alloca"), 4096]],
                        [
                            sym("$x2"),
                            sym("nr"),
                            [sym("sys"), sym("read"), sym("fd"), [sym("ptr->i64"), sym("buf")], 4096],
                            sym("i"),
                            0
                        ]
                    ],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("i"), 13], sym("nr")],
                        [
                            sym("let"),
                            [[sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("i")]]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("p"), 0], 7812726516167831619],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 8]], 1684371311],
                                    [sym("=="), [sym("$x5"), sym("p"), 12], 58]
                                ],
                                [
                                    sym("let"),
                                    [[sym("cnt"), sym("i64"), 0]],
                                    [sym("$x23"), sym("i"), 13],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("i"), sym("nr")],
                                        [
                                            sym("$x8"),
                                            [sym("c"), [sym("$x5"), sym("buf"), sym("i")], sym("lc"), [sym("or"), sym("c"), 32]],
                                            [sym("if"), [sym("=="), sym("c"), 10], [sym("ret"), sym("cnt")]],
                                            [
                                                sym("if"),
                                                [sym("and"), [sym(">="), sym("c"), 48], [sym("<="), sym("c"), 57]],
                                                [sym("$x23"), sym("cnt"), [sym("popcnt"), [sym("-"), sym("c"), 48]]],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym(">="), sym("lc"), 97], [sym("<="), sym("lc"), 102]],
                                                    [sym("$x23"), sym("cnt"), [sym("popcnt"), [sym("-"), sym("lc"), 87]]],
                                                    [
                                                        sym("if"),
                                                        [sym("and"), [sym("!="), sym("c"), 44], [sym("!="), sym("c"), 9], [sym("!="), sym("c"), 32]],
                                                        [sym("ret"), 0]
                                                    ]
                                                ]
                                            ],
                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                        ]
                                    ],
                                    [sym("ret"), 0]
                                ]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("and"), [sym("<"), sym("i"), sym("nr")], [sym("!="), [sym("$x5"), sym("buf"), sym("i")], 10]],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_count_online_cpus",
            None,
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("fd"),
                    [sym("sys"), sym("openat"), -100, [sym("val->i64"), [sym("data"), "rt_d_w2p_cpu_online"]], 0, 0]
                ],
                [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), 4]],
                [
                    sym("let*"),
                    [
                        [sym("buf"), sym("ptr"), [sym("alloca"), 128]],
                        [sym("nr"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), [sym("ptr->i64"), sym("buf")], 127]]
                    ],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("if"), [sym("<="), sym("nr"), 0], [sym("ret"), 4]],
                    [
                        sym("$x9"),
                        [sym("cnt"), 0, sym("i"), 0],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("nr")],
                            [
                                sym("$x9"),
                                [sym("c"), [sym("$x5"), sym("buf"), sym("i")]],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("c"), 48], [sym("<="), sym("c"), 57]],
                                    [
                                        sym("$x9"),
                                        [sym("a"), 0],
                                        [
                                            sym("while"),
                                            [
                                                sym("and"),
                                                [sym("<"), sym("i"), sym("nr")],
                                                [sym(">="), [sym("$x5"), sym("buf"), sym("i")], 48],
                                                [sym("<="), [sym("$x5"), sym("buf"), sym("i")], 57]
                                            ],
                                            [
                                                sym("set!"),
                                                sym("a"),
                                                [sym("$x22"), sym("a"), 10, [sym("-"), [sym("$x5"), sym("buf"), sym("i")], 48]]
                                            ],
                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("<"), sym("i"), sym("nr")], [sym("=="), [sym("$x5"), sym("buf"), sym("i")], 45]],
                                            [
                                                sym("let"),
                                                [[sym("b"), sym("i64"), 0]],
                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                                [
                                                    sym("while"),
                                                    [
                                                        sym("and"),
                                                        [sym("<"), sym("i"), sym("nr")],
                                                        [sym(">="), [sym("$x5"), sym("buf"), sym("i")], 48],
                                                        [sym("<="), [sym("$x5"), sym("buf"), sym("i")], 57]
                                                    ],
                                                    [
                                                        sym("set!"),
                                                        sym("b"),
                                                        [sym("$x22"), sym("b"), 10, [sym("-"), [sym("$x5"), sym("buf"), sym("i")], 48]]
                                                    ],
                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                ],
                                                [
                                                    sym("$x15"),
                                                    [sym(">="), sym("b"), sym("a")],
                                                    sym("cnt"),
                                                    [sym("+"), sym("cnt"), [sym("+"), [sym("-"), sym("b"), sym("a")], 1]]
                                                ]
                                            ],
                                            [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]]
                                        ]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("if"), [sym(">"), sym("cnt"), 0], sym("cnt"), 4]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_env_max_workers",
            None,
            sym("i64"),
            [
                sym("let-mv"),
                [[sym("vp"), sym("i64")], [sym("vl"), sym("i64")]],
                [sym("call"), "rt_w2p_env_get", [sym("val->i64"), [sym("data"), "rt_d_w2p_env_max_workers"]], 23],
                [sym("if"), [sym("or"), [sym("=="), sym("vp"), 0], [sym("=="), sym("vl"), 0]], [sym("ret"), -1]],
                [
                    sym("$x9"),
                    [sym("acc"), 0, sym("i"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("vl")],
                        [
                            sym("$x9"),
                            [
                                sym("ch"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("vp")], sym("i")]]
                            ],
                            [sym("if"), [sym("or"), [sym("<"), sym("ch"), 48], [sym(">"), sym("ch"), 57]], [sym("ret"), 1]],
                            [
                                sym("$x9"),
                                [sym("d"), [sym("-"), sym("ch"), 48]],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("u>"), sym("acc"), 922337203685477580],
                                        [sym("and"), [sym("=="), sym("acc"), 922337203685477580], [sym(">"), sym("d"), 7]]
                                    ],
                                    [sym("ret"), 1]
                                ],
                                [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10], sym("d")]]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("if"), [sym("=="), sym("acc"), 0], [sym("ret"), 1]],
                    [sym("ret"), [sym("if"), [sym(">"), sym("acc"), 1024], 1024, sym("acc")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_worker_count",
            None,
            sym("i64"),
            [
                sym("$x8"),
                [
                    sym("ncpu0"),
                    [sym("call"), "rt_w2p_count_allowed_cpus"],
                    sym("ncpu"),
                    [sym("if"), [sym("<="), sym("ncpu0"), 0], [sym("call"), "rt_w2p_count_online_cpus"], sym("ncpu0")],
                    sym("base"),
                    [sym("call"), "rt_w2p_pool_cap_of", sym("ncpu")],
                    sym("env_tot"),
                    [sym("call"), "rt_w2p_env_max_workers"]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("env_tot"), 1],
                    [
                        sym("$x9"),
                        [sym("ecap"), [sym("-"), sym("env_tot"), 1]],
                        [sym("ret"), [sym("if"), [sym("<"), sym("ecap"), sym("base")], sym("ecap"), sym("base")]]
                    ]
                ],
                [sym("ret"), sym("base")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_nursery_sz",
            None,
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("$x8"),
                [
                    sym("semi"),
                    [sym("call"), "rt_w2p_semi_sz"],
                    sym("wsz"),
                    [sym("if"), [sym("u>"), sym("semi"), 16777216], 16777216, sym("semi")]
                ],
                [sym("if"), [sym("u<"), sym("semi"), 16777216], [sym("ret"), sym("wsz"), 34]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [
                            sym("=="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0],
                            0
                        ],
                        [sym("!="), [sym("call"), "rt_w1s_rlim_ge2", -1], 0]
                    ],
                    [sym("ret"), sym("wsz"), 16418]
                ],
                [sym("ret"), sym("wsz"), 34]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_alloc_scratch",
            None,
            sym("i64"),
            [
                sym("$x9"),
                [sym("sc"), [sym("call"), "rt_perm_alloc", 2688]],
                [sym("if"), [sym("=="), sym("sc"), 0], [sym("ret"), 0]],
                [
                    sym("let-mv"),
                    [[sym("ssz0"), sym("i64")], [sym("mfl0"), sym("i64")]],
                    [sym("call"), "rt_w2p_pool_nursery_sz"],
                    [
                        sym("$x8"),
                        [
                            sym("ssz"),
                            sym("ssz0"),
                            sym("mfl"),
                            sym("mfl0"),
                            sym("ns"),
                            [sym("sys"), sym("mmap"), 0, sym("ssz"), 3, sym("mfl"), -1, 0]
                        ],
                        [
                            sym("$x11"),
                            [
                                sym("and"),
                                [sym("or"), [sym("<="), sym("ns"), 0], [sym("u>"), sym("ns"), -4096]],
                                [sym("!="), sym("mfl"), 34]
                            ],
                            [
                                sym("$x10"),
                                sym("ssz"),
                                16777216,
                                sym("mfl"),
                                34,
                                sym("ns"),
                                [sym("sys"), sym("mmap"), 0, sym("ssz"), 3, 34, -1, 0]
                            ]
                        ],
                        [sym("if"), [sym("or"), [sym("<="), sym("ns"), 0], [sym("u>"), sym("ns"), -4096]], [sym("ret"), 0]],
                        [
                            sym("if"),
                            [sym("=="), sym("mfl"), 16418],
                            [sym("call-void"), "rt_w1s_thp_hint", sym("ns"), sym("ssz"), 0]
                        ],
                        [
                            sym("$x9"),
                            [sym("os"), 0, sym("oe"), 0],
                            [
                                sym("if"),
                                [sym("=="), sym("mfl"), 16418],
                                [
                                    sym("$x8"),
                                    [
                                        sym("osz"),
                                        [sym("shl"), sym("ssz"), 1],
                                        sym("om"),
                                        [sym("sys"), sym("mmap"), 0, sym("osz"), 3, 16418, -1, 0]
                                    ],
                                    [
                                        sym("$x11"),
                                        [sym("and"), [sym(">"), sym("om"), 0], [sym("u<="), sym("om"), -4096]],
                                        [sym("$x10"), sym("os"), sym("om"), sym("oe"), [sym("+"), sym("om"), sym("osz")]]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sc")]]],
                                [
                                    sym("$x3"),
                                    sym("sp"),
                                    0,
                                    sym("ns"),
                                    8,
                                    [sym("+"), sym("ns"), sym("ssz")],
                                    16,
                                    sym("ssz"),
                                    24,
                                    sym("os"),
                                    32,
                                    sym("oe"),
                                    40,
                                    sym("os"),
                                    48,
                                    0,
                                    56,
                                    0,
                                    64,
                                    sym("ssz"),
                                    72,
                                    [sym("+"), sym("sc"), 80]
                                ],
                                [sym("$x45"), [sym("+"), sym("sc"), 2128], 0, 0],
                                [sym("$x45"), [sym("+"), sym("sc"), 2136], 0, 0],
                                [sym("$x45"), [sym("+"), sym("sc"), 2144], 0, 0],
                                [sym("$x45"), [sym("+"), sym("sc"), 2152], 0, 0],
                                [sym("$x45"), [sym("+"), sym("sc"), 2672], 0, 0],
                                [sym("$x45"), [sym("+"), sym("sc"), 2680], 0, 0],
                                [sym("ret"), sym("sc")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Compact Wave 2 parallel work-stealing pool routines (part 6).
# local
def xa_air_rt_w2p_pool_g_6():
    return xa_std_parse_lisp("(routine\"rt_w2p_pool_reset_scratch\"nil -> nil(attrs noguard)(let*((tc i64(tc-load base))(sc ptr(i64->ptr(+ tc 69648))))($x12(load i64 sc 0)(call-void\"rt_w2p_sbin_release_all\"0)(progn($x3 sc 56 0 64 0)($x45(+ tc 69992)0 0)))($x12(load i64 sc 72)(progn(call-void\"rt_w1s_fut_weak_release_all\"tc 0)(call-void\"rt_w2p_fut_drain_dead\"tc)))($x3 sc 104 0 112 0 120 0 128 0 136 0 144 0)($x45(+ tc 73768)0 0))($x9(ns(tc-load nursery-start)ne(tc-load nursery-end)os(tc-load old-start))(hp-set ns)(hl-set ne)(tc-store old-bump os)(tc-store gc-bytes-live 0)(tc-store remset-count 0)(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store mv-count 0)(tc-store mv-marker 0)(tc-store catch-top 0)(tc-store mv-roots 0(nil))(tc-store mv-roots 1(nil))(tc-store mv-roots 2(nil))(tc-store mv-roots 3(nil))(tc-store root-stash(nil))))")

# Compact Wave 2 parallel work-stealing pool routines (sub-part 7.1).
# local
def xa_air_rt_w2p_pool_g_7_s1():
    return xa_std_parse_lisp("let((sb ptr(i64->ptr save_buf)))($x3 sb 0(hp-get)8(hl-get)16(tc-load nursery-start)24(tc-load nursery-end)32(tc-load nursery-size)40(tc-load old-start)48(tc-load old-end)56(tc-load old-bump)64(tc-load old-alt-start)72(tc-load old-alt-end)80(tc-load semi-size)88(tc-load remset-buf)96(tc-load remset-count)104(tc-load remset-cap)112(tc-load arena-base)120(tc-load arena-depth)128(tc-load non-main))(store val sb 136(tc-load mv-roots 0))(store val sb 144(tc-load mv-roots 1))(store val sb 152(tc-load mv-roots 2))(store val sb 160(tc-load mv-roots 3))(store val sb 168(tc-load root-stash))($x3 sb 176(tc-load catch-top)184(tc-load mv-count)192(tc-load mv-marker)200 sc 208(tc-load sandbox)216(tc-load sb-stack-limit)224($x6(+ tc 69632)0)232(load i64(i64->ptr(+ tc 432))0)240(load i64(i64->ptr(+ tc 69648))0)248(load i64(i64->ptr(+ tc 69696))0)2304(load i64(i64->ptr(+ tc 69704))0)2312(load i64(i64->ptr(+ tc 69712))0)2320(load i64(i64->ptr(+ tc 69720))0)2328(load i64(i64->ptr(+ tc 69752))0)2336(load i64(i64->ptr(+ tc 69760))0)2344(load i64(i64->ptr(+ tc 69768))0)2352(load i64(i64->ptr(+ tc 69776))0)2360(load i64(i64->ptr(+ tc 69784))0)2368(load i64(i64->ptr(+ tc 69792))0)2376 is_nest 2384(tc-load arena-epoch)2904(load i64(i64->ptr(+ tc 73768))0))(progn($x3 sb 2936(tc-load gc-bytes-live)2944($x6(+ tc 69992)0)))(impl(apple($x3 sb 2912(load i64(i64->ptr(+ tc 73776))0)2920(load i64(i64->ptr(+ tc 73784))0)2928(load i64(i64->ptr(+ tc 73792))0))))(let((ad i64(tc-load arena-depth)))(if(> ad 0)($x9(cad(if(> ad 64)64 ad))(memcpy(i64->ptr(+ save_buf 256))(i64->ptr(+ tc 63424))(shl cad 5))(if(> cad 1)(memcpy(i64->ptr(+ save_buf 2392))(i64->ptr(+ tc 72192))(shl cad 3))))))(let((scp ptr(i64->ptr sc)))(hp-set(load i64 scp 0))(hl-set(load i64 scp 8))(tc-store nursery-start(load i64 scp 0))(tc-store nursery-end(load i64 scp 8))(tc-store nursery-size(load i64 scp 16))(tc-store old-start(load i64 scp 24))(tc-store old-end(load i64 scp 32))(tc-store old-bump(load i64 scp 40))(tc-store old-alt-start 0)(tc-store old-alt-end 0)(tc-store remset-buf(load i64 scp 48))(tc-store remset-count 0)(tc-store remset-cap(load i64 scp 56))(tc-store semi-size(load i64 scp 64))(tc-store arena-base 0)(tc-store arena-depth 0)(tc-store arena-epoch 0)(tc-store non-main 2)(tc-store sandbox 0)($x45(+ tc 69632)0 save_buf)($x45(+ tc 432)0 0)($x45(+ tc 69648)0 0)($x45(+ tc 69696)0 0)($x45(+ tc 69704)0 0)($x45(+ tc 69712)0 0)(progn($x45(+ tc 69992)0 0)(tc-store gc-bytes-live 0))($x45(+ tc 69720)0 0)($x45(+ tc 69752)0 0)($x45(+ tc 69760)0 0)($x45(+ tc 69768)0 0)($x45(+ tc 69776)0 0)($x45(+ tc 69784)0 0)($x45(+ tc 69792)0 0)($x45(+ tc 73768)0 0)(impl(apple($x45(+ tc 73776)0 0)($x45(+ tc 73784)0 0)($x45(+ tc 73792)0 0)))(tc-store catch-top 0)(tc-store mv-count 0)(tc-store mv-marker 0)(tc-store mv-roots 0(nil))(tc-store mv-roots 1(nil))(tc-store mv-roots 2(nil))(tc-store mv-roots 3(nil))(tc-store root-stash(nil)))")

# Compact Wave 2 parallel work-stealing pool routines (part 7).
# local
def xa_air_rt_w2p_pool_g_7():
    return [
        append(
            [
                sym("routine"),
                "rt_w2p_pool_enter_steal",
                [[sym("$x7"), sym("save_buf"), sym("is_nest")]],
                sym("->"),
                None
            ],
            [
                [sym("attrs"), sym("noguard")],
                [
                    sym("$x9"),
                    [sym("sc"), 0, sym("tc"), [sym("tc-load"), sym("base")]],
                    [
                        sym("$x13"),
                        sym("is_nest"),
                        [
                            sym("$x9"),
                            [
                                sym("sc0"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ],
                            [sym("set!"), sym("sc"), sym("sc0")],
                            [
                                sym("$x11"),
                                [sym("=="), sym("sc"), 0],
                                [sym("set!"), sym("sc"), [sym("call"), "rt_w2p_pool_alloc_scratch"]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sc"), 0],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]]
                                ],
                                [
                                    sym("store-rel"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]],
                                    0,
                                    sym("sc")
                                ]
                            ]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("set!"),
                                sym("sc"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69640]], 0]
                            ],
                            [
                                sym("$x11"),
                                [sym("=="), sym("sc"), 0],
                                [sym("set!"), sym("sc"), [sym("call"), "rt_w2p_pool_alloc_scratch"]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sc"), 0],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69640]], 0, sym("sc")]
                            ]
                        ]
                    ],
                    xa_air_rt_w2p_pool_g_7_s1()
                ]
            ]
        )
    ]

# Compact Wave 2 parallel work-stealing pool routines (part 8).
# local
def xa_air_rt_w2p_pool_g_8():
    return xa_std_parse_lisp("(routine\"rt_w2p_pool_exit_steal\"((save_buf i64))-> nil(attrs noguard)(let*((sb ptr(i64->ptr save_buf))(sc i64(load i64 sb 200))(scp ptr(i64->ptr sc))(tc i64(tc-load base)))(if(!=(load i64(i64->ptr(+ tc 69648))0)0)(call-void\"rt_w2p_sbin_release_all\"1)(progn($x45(+ tc 69704)0 0)($x45(+ tc 69712)0 0)($x45(+ tc 69992)0 0)))($x11(!=(load i64(i64->ptr(+ tc 69720))0)0)(call-void\"rt_w1s_fut_weak_release_all\"tc 0)(call-void\"rt_w2p_fut_drain_dead\"tc)(call-void\"rt_w1s_fut_weak_unmap_tab\"tc))($x3 scp 0(tc-load nursery-start)8(tc-load nursery-end)16(tc-load nursery-size)24(tc-load old-start)32(tc-load old-end)40(tc-load old-start)48(tc-load remset-buf)56(tc-load remset-cap)64(tc-load semi-size))($x9(sa(tc-load old-alt-start)se(tc-load old-alt-end))(if(and(!= sa 0)(u> se sa)(!= sa(tc-load nursery-start))(!= sa(tc-load old-start)))(sys-void munmap sa(- se sa))))(hp-set(load i64 sb 0))(hl-set(load i64 sb 8))(tc-store nursery-start(load i64 sb 16))(tc-store nursery-end(load i64 sb 24))(tc-store nursery-size(load i64 sb 32))(tc-store old-start(load i64 sb 40))(tc-store old-end(load i64 sb 48))(tc-store old-bump(load i64 sb 56))(tc-store old-alt-start(load i64 sb 64))(tc-store old-alt-end(load i64 sb 72))(tc-store semi-size(load i64 sb 80))(tc-store remset-buf(load i64 sb 88))(tc-store remset-count(load i64 sb 96))(tc-store remset-cap(load i64 sb 104))(tc-store arena-base(load i64 sb 112))(tc-store arena-epoch(load i64 sb 2384))($x9(ad(load i64 sb 120))(tc-store arena-depth ad)(if(> ad 0)($x9(cad(if(> ad 64)64 ad))(memcpy(i64->ptr(+ tc 63424))(i64->ptr(+ save_buf 256))(shl cad 5))(if(> cad 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ save_buf 2392))(shl cad 3))))))(tc-store non-main(load i64 sb 128))(tc-store mv-roots 0(load val sb 136))(tc-store mv-roots 1(load val sb 144))(tc-store mv-roots 2(load val sb 152))(tc-store mv-roots 3(load val sb 160))(tc-store root-stash(load val sb 168))(tc-store catch-top(load i64 sb 176))(tc-store mv-count(load i64 sb 184))(tc-store mv-marker(load i64 sb 192))(tc-store sandbox(load i64 sb 208))(tc-store sb-stack-limit(load i64 sb 216))($x45(+ tc 69632)0(load i64 sb 224))($x45(+ tc 432)0(load i64 sb 232))($x45(+ tc 69648)0(load i64 sb 240))($x45(+ tc 69696)0(load i64 sb 248))($x45(+ tc 69704)0(load i64 sb 2304))($x45(+ tc 69712)0(load i64 sb 2312))($x45(+ tc 69720)0(load i64 sb 2320))($x45(+ tc 69752)0(load i64 sb 2328))($x45(+ tc 69760)0(load i64 sb 2336))($x45(+ tc 69768)0(load i64 sb 2344))($x45(+ tc 69776)0(load i64 sb 2352))($x45(+ tc 69784)0(load i64 sb 2360))($x45(+ tc 69792)0(load i64 sb 2368))($x45(+ tc 73768)0(load i64 sb 2904))(progn(tc-store gc-bytes-live(load i64 sb 2936))($x45(+ tc 69992)0(load i64 sb 2944)))(impl(apple($x45(+ tc 73776)0(load i64 sb 2912))($x45(+ tc 73784)0(load i64 sb 2920))($x45(+ tc 73792)0(load i64 sb 2928))))))(routine\"rt_w2p_pool_enc_out\"((v val))->(i64)(let((w i64(val->i64 v)))(if(or(==(and w 7)0)(== w 7))(ret w))(let-mv((m i64)(st i64))(call\"rt_w2p_xfer_pack\"v)(if(== m 0)(call-void\"rt_w2p_xfer_raise\"st))(ret(or m 1)))))(routine\"rt_w2p_pool_dec_out\"(($x7 enc keep))->(val)($x14(or(==(and enc 7)0)(== enc 7))(i64->val enc))(let*((msg i64(and enc -8))(v val(call\"rt_w2p_xfer_unpack\"msg)))($x13 keep(call-void\"rt_w2p_msg_free\"msg))(ret v)))")

# Compact Wave 2 parallel work-stealing pool routines (part 9).
# local
def xa_air_rt_w2p_pool_g_9():
    return xa_std_parse_lisp("(routine\"rt_w2p_pool_check_traps\"(($x7 out_arr n free_job job lock_addr))-> nil($x9(i 0 found -1)(while(< i n)($x9(e(load-acq i64(i64->ptr(+ out_arr(shl i 3)))0))($x11(==(and e 7)3)(set! found i)(break)))(set! i(+ i 1)))(if(< found 0)(ret))($x9(err_enc(loadx i64(i64->ptr out_arr)found 8 0)j 0)(while(< j n)(if(!= j found)($x9(e(loadx i64(i64->ptr out_arr)j 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8)))))(set! j(+ j 1)))($x12 free_job(sys-void munmap job(load i64(i64->ptr job)48)))($x12 lock_addr(progn(call-void\"rt_w2p_tc_lock_clr\"12)(call-void\"rt_spin_unlock\"lock_addr)))($x9(one(ptr->i64(alloca 8))tcr(tc-load base))($x45 one 0 err_enc)($x45(+ tcr 69656)0 0)($x45(+ tcr 69664)0 0)($x45(+ tcr 69672)0 one)($x45(+ tcr 69680)0 1)($x45(+ tcr 69688)0 0))(let*((err_msg val(call\"rt_w2p_pool_dec_out\"err_enc 0))(_clr i64(call\"rt_w2p_pool_rec_clear\"))(emsg val(if(==(and(val->i64 err_msg)7)2)err_msg(call\"rt_b_format_sexp\"err_msg)))(av ptr(alloca 8)))(store val av 0 emsg)(call-void\"rt_b_error\"1 av)))))(routine\"rt_w2p_pfold_take_err\"(($x7 res_arr errj nchunks mbytes job))->(val)($x9(err_enc(loadx i64(i64->ptr res_arr)errj 8 0)j(+ errj 1))(storex i64(i64->ptr res_arr)errj 8 0 0)(while(< j nchunks)($x9(e(loadx i64(i64->ptr res_arr)j 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8)))(storex i64(i64->ptr res_arr)j 8 0 0))(set! j(+ j 1)))($x12 mbytes(sys-void munmap job mbytes))($x9(one(ptr->i64(alloca 8))tcr(tc-load base))($x45 one 0 err_enc)($x45(+ tcr 69656)0 0)($x45(+ tcr 69664)0 0)($x45(+ tcr 69672)0 one)($x45(+ tcr 69680)0 1)($x45(+ tcr 69688)0 0))(let*((err_msg val(call\"rt_w2p_pool_dec_out\"err_enc 0))(_clr i64(call\"rt_w2p_pool_rec_clear\")))(ret err_msg))))(routine\"rt_w2p_pool_rec_clear\"nil i64(let((tc i64(tc-load base)))($x45(+ tc 69656)0 0)($x45(+ tc 69664)0 0)($x45(+ tc 69672)0 0)($x45(+ tc 69680)0 0)($x45(+ tc 69688)0 0)(ret 0)))(routine\"rt_w2p_pool_prep_job\"(($x7 kind n lock_to_unlk))i64($x9(j 0 in_a 0 out_a 0 mbytes 0)(if(<= n 126)(progn($x10 j(sym-addr\"rt_pool_l0_inline_job\")in_a(+ j 64)out_a(+ j 1088)))(progn($x11(u> n 1048576)($x12 lock_to_unlk(progn(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"lock_to_unlk)))(call-void\"rt_prim_oob\")(ret 0))($x10 mbytes(and(+(shl n 4)4159)-4096)j(sys mmap 0 mbytes 3 34 -1 0))($x11(or(<= j 0)(u> j -4096))($x12 lock_to_unlk(progn(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"lock_to_unlk)))(call-void\"rt_fatal_str\"(data\"rt_d_w2p_msg_clone_err\"))(ret 0))($x10 in_a(+ j 64)out_a(+ in_a(shl n 3)))))(let((jp ptr(i64->ptr j)))($x3 jp 0 kind 8 n 16 0 24 0 32 in_a 40 out_a 48 mbytes)(store val jp 56(nil))(memset(i64->ptr out_a)(trunc i8 0)(shl n 3))(ret j))))(routine\"rt_w2p_pool_enc_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(payload val(load val sp 40))(is_err i64(sar(val->i64(load val sp 48))3))(enc_box val(load val sp 56))(enc i64 0))(if(== is_err 0)(set! enc(call\"rt_w2p_pool_enc_out\"payload))(let-mv((e i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload 1)(set! enc e)))($x45(-(val->i64 enc_box)5)16 enc)(ret(true))))(routine\"rt_w2p_is_ok_sym\"((x val))i64(let((w i64(val->i64 x)))(if(!=(and w 7)3)(ret 0))(let*((sn val(load val(i64->ptr(- w 3))8))(sw i64(val->i64 sn)))(if(!=(and sw 7)2)(ret 0))(let((sp ptr(i64->ptr(- sw 2))))(if(!=(load i64 sp 8)2)(ret 0))(ret(select(==(zext i64(load i16 sp 16))27503)1 0))))))(routine\"rt_w2p_pool_try_enc_opt\"((payload val)($x7 is_err allow_small))->(i64 i64)($x13 is_err($x9(pw(val->i64 payload))(if(or(==(and pw 7)0)(== pw 7))(ret pw 1))))(let-mv((msg i64)(st i64))(call\"rt_w2p_xfer_pack_opt\"payload allow_small)($x12 msg(ret(or msg(if(== is_err 0)1 3))1))(if(== st 2)(ret 3 0))(let((why val(call\"rt_w2p_xfer_fail_msg\"st)))(let-mv((fmsg i64)(fst i64))(call\"rt_w2p_xfer_pack_opt\"why allow_small)(ret(or fmsg 3)0)))))(routine\"rt_w2p_pool_try_enc\"((payload val)(is_err i64))->(i64 i64)(tailcall\"rt_w2p_pool_try_enc_opt\"payload is_err 0))")

# Compact Wave 2 parallel work-stealing pool routines (part 10).
# local
def xa_air_rt_w2p_pool_g_10():
    return xa_std_parse_lisp("(routine\"rt_pool_exec_task\"(($x7 job idx))-> nil(let*((jp ptr(i64->ptr job))($x2 kind(load i64 jp 0)in_a(load i64 jp 32))(wclo val(nil)))(if(== kind 5)($x9(msg(loadx i64(i64->ptr in_a)idx 8 0))($x12 msg($x9(dst(loadx i64(i64->ptr(load i64 jp 40))idx 8 0)n(load i64(i64->ptr msg)32))(memcpy(i64->ptr dst)(i64->ptr(+ msg 48))n)(call\"rt_w2p_xf_reloc_range\"dst n)))(ret)))($x13 kind(let((fn val(load val jp 56))(el val(loadx val(i64->ptr in_a)idx 8 0)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_apply1_entry\")0 2(nil)))($x50(-(val->i64 wclo)4)40 fn)($x50(-(val->i64 wclo)4)48 el))(if(== kind 1)(set! wclo(loadx val(i64->ptr in_a)idx 8 0))(if(== kind 3)(let*(($x2 bounds(loadx i64(i64->ptr in_a)idx 8 0)lo(shr bounds 32)hi(and bounds 4294967295))(fn val(load val jp 56))(vv val(load val jp 24)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_pmap_chunk_entry\")0 4(nil)))($x50(-(val->i64 wclo)4)40 fn)($x50(-(val->i64 wclo)4)48 vv)($x50(-(val->i64 wclo)4)56(fix-word(shl lo 3)))($x50(-(val->i64 wclo)4)64(fix-word(shl hi 3))))(let*(($x2 bounds(loadx i64(i64->ptr in_a)idx 8 0)lo(shr bounds 32)hi(and bounds 4294967295))(mfn val(load val jp 56))(ctxp ptr(i64->ptr(load i64 jp 24)))(xs val(load val ctxp 0))(comb val(load val ctxp 8))(init_v val(load val ctxp 16)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_pfold_chunk_entry\")0 6(nil)))($x50(-(val->i64 wclo)4)40 mfn)($x50(-(val->i64 wclo)4)48 comb)($x50(-(val->i64 wclo)4)56 init_v)($x50(-(val->i64 wclo)4)64 xs)($x50(-(val->i64 wclo)4)72(fix-word(shl lo 3)))($x50(-(val->i64 wclo)4)80(fix-word(shl hi 3)))))))(let*((res val(call-rt\"rt_b_xa_try\"wclo))(rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24))($x2 is_err(if(!=(call\"rt_w2p_is_ok_sym\"tag)0)0 1)pw(val->i64 payload)))(if(and(== is_err 0)(or(==(and pw 7)0)(== pw 7)))($x9(out_a(load i64(i64->ptr job)40))($x48(+ out_a(shl idx 3))0 pw)(call-void\"rt_w2p_pool_reset_scratch\"))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc_opt\"payload is_err 1)($x9(out_a(load i64(i64->ptr job)40))($x48(+ out_a(shl idx 3))0 enc))(call-void\"rt_w2p_pool_reset_scratch\"))))))(routine\"rt_w2p_fut_release_blk\"((blk i64))-> nil(attrs noguard)(if(<= blk 2)(ret))(let((old i64(xadd i64(i64->ptr(+ blk 56))0 -1)))(if(== old 1)(let((enc i64(load-acq i64(i64->ptr(+ blk 40))0)))(if(and(!=(and enc 7)0)(!= enc 7))(call-void\"rt_w2p_msg_free\"(and enc -8)))($x3(i64->ptr blk)8(if(==(arch-id)1)16384 4096)16 0)(call-void\"rt_w2p_msg_free\"blk)))))(routine\"rt_w2p_fut_build_clo\"(($x7 blk clear_env_first))->(val)(let*((bp ptr(i64->ptr blk))(env_msg i64($x12 clear_env_first(xchg i64 bp 32 0)(load i64 bp 32)))(env_lst val(nil)))($x12 env_msg(let((ev val(call\"rt_w2p_xfer_unpack\"env_msg)))($x13 clear_env_first($x45 blk 32 0))(call-void\"rt_w2p_msg_free\"env_msg)(set! env_lst ev)))(let*((bp2 ptr(i64->ptr blk))($x2 fn_p(load i64 bp2 8)ar(load i64 bp2 16)nenv(load i64 bp2 24))(sv val(if(==(and(val->i64 env_lst)7)1)(load val(i64->ptr(-(val->i64 env_lst)1))8)(nil)))(clo val(call\"rt_alloc_clo\"fn_p ar nenv sv))(cur val(if(==(and(val->i64 env_lst)7)1)(load val(i64->ptr(-(val->i64 env_lst)1))16)(nil)))(i i64 0))(while(< i nenv)(if(==(and(val->i64 cur)7)1)(let((ev val(load val(i64->ptr(-(val->i64 cur)1))8))(nx val(load val(i64->ptr(-(val->i64 cur)1))16)))(call-void\"rt_rem_slot\"(+(-(val->i64 clo)4)(+ 40(* i 8)))(val->i64 ev))(set! cur nx)))(set! i(+ i 1)))(ret clo))))(routine\"rt_w2p_fut_run_entry\"nil ->(val)(let*((self val(clo-self))(blk i64(val->i64(load val(i64->ptr(-(val->i64 self)4))40)))(clo val(call\"rt_w2p_fut_build_clo\"blk 0)))(ret(call-rt\"rt_call_clo\"clo 0 0))))(routine\"rt_pool_exec_future\"((blk i64))->(val)(let((wclo val(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_fut_run_entry\")0 1(nil))))($x50(-(val->i64 wclo)4)40(i64->val blk))(let*((res val(call\"rt_w2p_try_fresh_arena\"wclo))(left i64(xchg i64(i64->ptr blk)32 0)))(if(!= left 0)(call-void\"rt_w2p_msg_free\"left))(let*((rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24))(is_err i64(if(!=(call\"rt_w2p_is_ok_sym\"tag)0)0 1)))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload is_err)(if(and(== is_err 0)(!= eok 0))(progn($x48 blk 40 enc)($x48 blk 0 2)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))(progn($x48 blk 40 enc)($x48 blk 0 3)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))))))))")

# Compact Wave 2 parallel work-stealing pool routines (part 11).
# local
def xa_air_rt_w2p_pool_g_11():
    return xa_std_parse_lisp("(routine\"rt_w2p_exec_future_inline_try\"(($x7 blk prev_blk))->(val)(let*((clo val(call\"rt_w2p_fut_build_clo\"blk 0))(payload val(call\"rt_call_clo_task\"clo 0 0)))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload 0)($x45(+(tc-load base)69696)0 prev_blk)($x45 blk 72 0)(if(!= eok 0)(progn($x48 blk 40 enc)($x48 blk 0 2)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))(progn($x48 blk 40 enc)($x48 blk 0 3)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))))))(routine\"rt_pool_worker_entry\"((arg i64))-> nil(attrs noguard)($x9(l0_gen_seen 0 trim_gen(if(!=(tc-load old-start)0)0 -1))(while(== 1 1)(impl(static(progn))(linux($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break)))(android($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break)))(apple($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break))))($x9(l0_gen(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)did_work 0)(if(!= l0_gen l0_gen_seen)($x9(j0(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_job\"))0))(set! l0_gen_seen l0_gen)($x12 j0($x9(jn($x6 j0 8))(while(== 1 1)($x9(idx(xadd i64(i64->ptr j0)16 1))(if(u>= idx jn)(break))(call-void\"rt_pool_exec_task\"j0 idx)(set! did_work 1)))(let*((done_p ptr(i64->ptr(sym-addr\"rt_pool_l0_done\")))(prev i64(xadd i64 done_p 0 1)))(if(u>=(+ prev 1)(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0))(sys-void futex(sym-addr\"rt_pool_l0_done\")129 2147483647 0 0 0)))))))($x9(j1(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0))($x12 j1(progn(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0 1)($x9(j1b(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0))($x12 j1b($x9(jn1($x6 j1b 8))(while(== 1 1)($x9(idx(xadd i64(i64->ptr j1b)16 1))(if(u>= idx jn1)(break))(call-void\"rt_pool_exec_task\"j1b idx)(set! did_work 1)($x9(p1(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_done\"))0 1))(if(u>=(+ p1 1)jn1)(sys-void futex(sym-addr\"rt_pool_l1_done\")129 2147483647 0 0 0))))))))($x9(hp(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0 -1))(if(== hp 1)(sys-void futex(sym-addr\"rt_pool_l1_helpers\")129 2147483647 0 0 0))))))($x9(ring(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x12 ring($x9(hd(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)tl(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0))(if(!= hd tl)($x9(flk(sym-addr\"rt_pool_fut_lock\")blk 0)(call-void\"rt_spin_lock\"flk)(call-void\"rt_w2p_tc_lock_set\"32)($x9(hd2($x6(sym-addr\"rt_pool_fut_head\")0)tl2($x6(sym-addr\"rt_pool_fut_tail\")0))($x11(!= hd2 tl2)(set! blk(loadx i64(i64->ptr ring)(and hd2 255)8 0))($x48(sym-addr\"rt_pool_fut_head\")0(+ hd2 1))))(call-void\"rt_w2p_tc_lock_clr\"32)(call-void\"rt_spin_unlock\"flk)(if(!= blk 0)(let-mv((old i64)(ok b1))(cas i64(i64->ptr blk)0 0 1)(if ok(progn(call\"rt_pool_exec_future\"blk)(call-void\"rt_w2p_pool_reset_scratch\")(set! did_work 1))(call-void\"rt_w2p_fut_release_blk\"blk)))))))))($x13 did_work($x9(sp 0 got_w 0)(while(< sp 256)($x11(!=(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)l0_gen_seen)(set! got_w 1)(break))($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0)(progn(set! got_w 1)(break)))($x9(r2(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x11(and(!= r2 0)(!=(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0)))(set! got_w 1)(break)))(spin-hint)(set! sp(+ sp 1)))($x13 got_w($x9(ws2(load-acq i64(i64->ptr(sym-addr\"rt_pool_wake_seq\"))0))(if(and(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)l0_gen_seen)(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0)0))($x9(r3(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x15(or(== r3 0)(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0)))trim_gen(call\"rt_w2p_pool_park\"ws2 trim_gen l0_gen_seen))))))))))(call-void\"rt_w2p_poa_drop\"(+(tc-load base)69952))))")

# Compact Wave 2 parallel work-stealing pool routines (part 12).
# local
def xa_air_rt_w2p_pool_g_12():
    return [
        [
            sym("routine"),
            "rt_w2p_pool_park",
            [[sym("$x7"), sym("ws2"), sym("trim_gen"), sym("gen")]],
            sym("i64"),
            [
                sym("$x11"),
                [sym("and"), [sym(">="), sym("trim_gen"), 0], [sym("!="), sym("trim_gen"), sym("gen")]],
                [
                    sym("$x12"),
                    [sym("call"), "rt_w2p_pool_park_grace", sym("ws2")],
                    [sym("ret"), [sym("call"), "rt_w2p_pool_park_trim", sym("trim_gen"), sym("gen")]]
                ],
                [sym("ret"), sym("trim_gen")]
            ],
            [
                sym("impl"),
                [
                    sym("static"),
                    [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 128, sym("ws2"), 0, 0, 0]
                ],
                [
                    sym("linux"),
                    [
                        sym("$x13"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0],
                        [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 128, sym("ws2"), 0, 0, 0]
                    ]
                ],
                [
                    sym("android"),
                    [
                        sym("$x13"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0],
                        [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 128, sym("ws2"), 0, 0, 0]
                    ]
                ],
                [
                    sym("apple"),
                    [
                        sym("$x13"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0],
                        [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 128, sym("ws2"), 0, 0, 0]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 128, sym("ws2"), 0, 0, 0]
                ]
            ],
            [sym("ret"), sym("trim_gen")]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_park_grace",
            [[sym("ws"), sym("i64")]],
            sym("i64"),
            [
                sym("impl"),
                [
                    sym("static"),
                    [
                        sym("let"),
                        [[sym("ts"), sym("ptr"), [sym("alloca"), 16]]],
                        [sym("$x3"), sym("ts"), 0, 0, 8, 50000000],
                        [
                            sym("ret"),
                            [
                                sym("select"),
                                [
                                    sym("=="),
                                    [
                                        sym("sys"),
                                        sym("futex"),
                                        [sym("sym-addr"), "rt_pool_wake_seq"],
                                        128,
                                        sym("ws"),
                                        [sym("ptr->i64"), sym("ts")],
                                        0,
                                        0
                                    ],
                                    -110
                                ],
                                1,
                                0
                            ]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret"), 1]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_init_abort",
            [[sym("$x7"), sym("spawned"), sym("plk")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("$x48"), [sym("sym-addr"), "rt_pool_nworkers"], 0, sym("spawned")],
            [
                sym("if"),
                [sym(">"), sym("spawned"), 0],
                [sym("$x48"), [sym("sym-addr"), "rt_pool_inited"], 0, [sym("$x20"), 1, sym("spawned"), 8]]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("plk")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]]
        ]
    ]

# Compact Wave 2 parallel work-stealing pool routines (part 13).
# local
def xa_air_rt_w2p_pool_g_13():
    return [[sym("routine"), "rt_pool_ensure_init", None, sym("->"), None, [
        sym("if"),
        [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
            0
        ],
        [sym("ret")]
    ], [sym("$x9"), [sym("plk"), [sym("sym-addr"), "rt_pool_lock"]], [sym("call-void"), "rt_spin_lock", sym("plk")], [
        sym("$x11"),
        [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
            0
        ],
        [sym("call-void"), "rt_spin_unlock", sym("plk")],
        [sym("ret")]
    ], [sym("let-mv"), [[sym("wsz0"), sym("i64")], [sym("mfl0"), sym("i64")]], [sym("call"), "rt_w2p_pool_nursery_sz"], [sym("$x8"), [
        sym("cap"),
        [sym("call"), "rt_w2p_pool_worker_count"],
        sym("nw"),
        [sym("if"), [sym(">"), sym("cap"), 7], 7, sym("cap")],
        sym("nid"),
        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0],
        sym("descs"),
        [sym("ptr->i64"), [sym("alloca"), 280]],
        sym("i"),
        0
    ], [
        sym("$x11"),
        [sym("<="), sym("cap"), 0],
        [sym("$x48"), [sym("sym-addr"), "rt_pool_nworkers"], 0, 0],
        [sym("$x48"), [sym("sym-addr"), "rt_pool_inited"], 0, 1],
        [sym("call-void"), "rt_spin_unlock", sym("plk")],
        [sym("ret")]
    ], [sym("$x48"), [sym("sym-addr"), "rt_pool_nworkers"], 0, sym("nw")], [sym("while"), [sym("<"), sym("i"), sym("nw")], [
        sym("$x9"),
        [sym("blk"), [sym("sys"), sym("mmap"), 0, 2228224, 3, 34, -1, 0]],
        [
            sym("if"),
            [sym("or"), [sym("<="), sym("blk"), 0], [sym("u>"), sym("blk"), -4096]],
            [
                sym("let"),
                [[sym("k"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("i")],
                    [
                        sym("let*"),
                        [
                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40]]]],
                            [
                                sym("$x2"),
                                sym("kb"),
                                [sym("load"), sym("i64"), sym("dp"), 0],
                                sym("kn"),
                                [sym("load"), sym("i64"), sym("dp"), 8],
                                sym("kw"),
                                [sym("load"), sym("i64"), sym("dp"), 16],
                                sym("ko"),
                                [sym("load"), sym("i64"), sym("dp"), 24],
                                sym("ke"),
                                [sym("load"), sym("i64"), sym("dp"), 32]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("ko"), 0], [sym("u>"), sym("ke"), sym("ko")]],
                            [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                        [sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                ],
                [sym("call-void"), "rt_w2p_pool_init_abort", 0, sym("plk")]
            ]
        ],
        [
            sym("if"),
            [sym("<"), [sym("sys"), sym("mprotect"), sym("blk"), 4096, 0], 0],
            [
                sym("let"),
                [[sym("k"), sym("i64"), 0]],
                [sym("sys-void"), sym("munmap"), sym("blk"), 2228224],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("i")],
                    [
                        sym("let*"),
                        [
                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40]]]],
                            [
                                sym("$x2"),
                                sym("kb"),
                                [sym("load"), sym("i64"), sym("dp"), 0],
                                sym("kn"),
                                [sym("load"), sym("i64"), sym("dp"), 8],
                                sym("kw"),
                                [sym("load"), sym("i64"), sym("dp"), 16],
                                sym("ko"),
                                [sym("load"), sym("i64"), sym("dp"), 24],
                                sym("ke"),
                                [sym("load"), sym("i64"), sym("dp"), 32]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("ko"), 0], [sym("u>"), sym("ke"), sym("ko")]],
                            [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                        [sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                ],
                [sym("call-void"), "rt_w2p_pool_init_abort", 0, sym("plk")]
            ]
        ],
        [
            sym("$x8"),
            [
                sym("wsz"),
                sym("wsz0"),
                sym("mfl"),
                sym("mfl0"),
                sym("ns"),
                [sym("sys"), sym("mmap"), 0, sym("wsz"), 3, sym("mfl"), -1, 0]
            ],
            [
                sym("$x11"),
                [
                    sym("and"),
                    [sym("or"), [sym("<="), sym("ns"), 0], [sym("u>"), sym("ns"), -4096]],
                    [sym("!="), sym("mfl"), 34]
                ],
                [
                    sym("$x10"),
                    sym("wsz"),
                    16777216,
                    sym("mfl"),
                    34,
                    sym("ns"),
                    [sym("sys"), sym("mmap"), 0, sym("wsz"), 3, 34, -1, 0]
                ]
            ],
            [
                sym("if"),
                [sym("or"), [sym("<="), sym("ns"), 0], [sym("u>"), sym("ns"), -4096]],
                [
                    sym("let"),
                    [[sym("k"), sym("i64"), 0]],
                    [sym("sys-void"), sym("munmap"), sym("blk"), 2228224],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), sym("i")],
                        [
                            sym("let*"),
                            [
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40]]]],
                                [
                                    sym("$x2"),
                                    sym("kb"),
                                    [sym("load"), sym("i64"), sym("dp"), 0],
                                    sym("kn"),
                                    [sym("load"), sym("i64"), sym("dp"), 8],
                                    sym("kw"),
                                    [sym("load"), sym("i64"), sym("dp"), 16],
                                    sym("ko"),
                                    [sym("load"), sym("i64"), sym("dp"), 24],
                                    sym("ke"),
                                    [sym("load"), sym("i64"), sym("dp"), 32]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("ko"), 0], [sym("u>"), sym("ke"), sym("ko")]],
                                [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                            [sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ],
                    [sym("call-void"), "rt_w2p_pool_init_abort", 0, sym("plk")]
                ]
            ],
            [
                sym("if"),
                [sym("=="), sym("mfl"), 16418],
                [sym("call-void"), "rt_w1s_thp_hint", sym("ns"), sym("wsz"), 0]
            ],
            [
                sym("$x9"),
                [sym("os"), 0, sym("oe"), 0],
                [
                    sym("if"),
                    [sym("=="), sym("mfl"), 16418],
                    [
                        sym("$x8"),
                        [
                            sym("osz"),
                            [sym("shl"), sym("wsz"), 1],
                            sym("om"),
                            [sym("sys"), sym("mmap"), 0, sym("osz"), 3, 16418, -1, 0]
                        ],
                        [
                            sym("$x11"),
                            [sym("and"), [sym(">"), sym("om"), 0], [sym("u<="), sym("om"), -4096]],
                            [sym("$x10"), sym("os"), sym("om"), sym("oe"), [sym("+"), sym("om"), sym("osz")]]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("lid"),
                            [sym("call"), "rt_w2p_alloc_local_id"],
                            sym("tc"),
                            [sym("+"), sym("blk"), 2097152]
                        ],
                        [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
                        [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("i"), 40]]]]
                    ],
                    [
                        sym("$x3"),
                        sym("tp"),
                        0,
                        sym("tc"),
                        8,
                        [sym("or"), [sym("shl"), sym("nid"), 32], [sym("and"), sym("lid"), 4294967295]],
                        16,
                        sym("ns"),
                        24,
                        [sym("+"), sym("ns"), sym("wsz")],
                        32,
                        sym("wsz"),
                        40,
                        sym("os"),
                        48,
                        sym("oe"),
                        56,
                        sym("os"),
                        64,
                        0,
                        72,
                        0,
                        80,
                        sym("wsz"),
                        120,
                        0,
                        136,
                        0
                    ],
                    [sym("store"), sym("val"), sym("tp"), 232, [None]],
                    [sym("store"), sym("val"), sym("tp"), 240, [None]],
                    [sym("store"), sym("val"), sym("tp"), 248, [None]],
                    [sym("store"), sym("val"), sym("tp"), 256, [None]],
                    [sym("$x3"), sym("tp"), 272, 2, 504, [sym("+"), sym("blk"), 131072]],
                    [sym("store"), sym("val"), sym("tp"), 65480, [None]],
                    [sym("store"), sym("i64"), sym("tp"), 69648, 0],
                    [sym("$x3"), sym("dp"), 0, sym("blk"), 8, sym("ns"), 16, sym("wsz"), 24, sym("os"), 32, sym("oe")]
                ]
            ]
        ]
    ], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]], [sym("set!"), sym("i"), 0], [sym("while"), [sym("<"), sym("i"), sym("nw")], [
        sym("impl"),
        [
            sym("apple"),
            [
                sym("let*"),
                [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("i"), 40]]]],
                    [
                        sym("$x2"),
                        sym("blk"),
                        [sym("load"), sym("i64"), sym("dp"), 0],
                        sym("tc"),
                        [sym("+"), sym("blk"), 2097152],
                        sym("hout"),
                        [sym("ptr->i64"), [sym("alloca"), 8]],
                        sym("tid"),
                        [
                            sym("call"),
                            "rt_pal_thread_spawn_tc_lib",
                            [sym("sym-addr"), "rt_pool_worker_entry"],
                            0,
                            sym("tc"),
                            sym("hout"),
                            0
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym(">="), sym("tid"), 0],
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                            0
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("ep"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("i"), 4]]]
                            ]
                        ],
                        [sym("$x3"), sym("ep"), 0, [sym("$x20"), [sym("$x6"), sym("hout"), 0], 1, 63], 8, sym("tc")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("tid"), 0],
                    [
                        sym("$x9"),
                        [sym("k"), sym("i")],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("nw")],
                            [
                                sym("let*"),
                                [
                                    [sym("dp2"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40]]]],
                                    [
                                        sym("$x2"),
                                        sym("kb"),
                                        [sym("load"), sym("i64"), sym("dp2"), 0],
                                        sym("kn"),
                                        [sym("load"), sym("i64"), sym("dp2"), 8],
                                        sym("kw"),
                                        [sym("load"), sym("i64"), sym("dp2"), 16],
                                        sym("ko"),
                                        [sym("load"), sym("i64"), sym("dp2"), 24],
                                        sym("ke"),
                                        [sym("load"), sym("i64"), sym("dp2"), 32]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("ko"), 0], [sym("u>"), sym("ke"), sym("ko")]],
                                    [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                                ],
                                [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                                [sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("call-void"), "rt_w2p_pool_init_abort", sym("i"), sym("plk")]
                    ]
                ]
            ]
        ],
        [
            sym("android"),
            [
                sym("let*"),
                [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("i"), 40]]]],
                    [
                        sym("$x2"),
                        sym("blk"),
                        [sym("load"), sym("i64"), sym("dp"), 0],
                        sym("tc"),
                        [sym("+"), sym("blk"), 2097152],
                        sym("hout"),
                        [sym("ptr->i64"), [sym("alloca"), 8]],
                        sym("tid"),
                        [
                            sym("call"),
                            "rt_pal_thread_spawn_tc",
                            [sym("sym-addr"), "rt_pool_worker_entry"],
                            0,
                            sym("tc"),
                            sym("hout")
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("tid"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("ep"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("i"), 4]]]
                            ]
                        ],
                        [sym("$x3"), sym("ep"), 0, [sym("$x6"), sym("hout"), 0], 8, sym("tc")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("tid"), 0],
                    [
                        sym("$x9"),
                        [sym("k"), sym("i")],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("nw")],
                            [
                                sym("let*"),
                                [
                                    [sym("dp2"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40]]]],
                                    [
                                        sym("$x2"),
                                        sym("kb"),
                                        [sym("load"), sym("i64"), sym("dp2"), 0],
                                        sym("kn"),
                                        [sym("load"), sym("i64"), sym("dp2"), 8],
                                        sym("kw"),
                                        [sym("load"), sym("i64"), sym("dp2"), 16],
                                        sym("ko"),
                                        [sym("load"), sym("i64"), sym("dp2"), 24],
                                        sym("ke"),
                                        [sym("load"), sym("i64"), sym("dp2"), 32]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("ko"), 0], [sym("u>"), sym("ke"), sym("ko")]],
                                    [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                                ],
                                [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                                [sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("$x48"), [sym("sym-addr"), "rt_pool_nworkers"], 0, sym("i")],
                        [sym("$x48"), [sym("sym-addr"), "rt_pool_inited"], 0, [sym("$x20"), 1, sym("i"), 8]],
                        [sym("call-void"), "rt_spin_unlock", sym("plk")],
                        [sym("ret")]
                    ]
                ]
            ]
        ],
        [
            sym("portable"),
            [
                sym("let*"),
                [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("i"), 40]]]],
                    [
                        sym("$x2"),
                        sym("blk"),
                        [sym("load"), sym("i64"), sym("dp"), 0],
                        sym("tc"),
                        [sym("+"), sym("blk"), 2097152],
                        sym("tid"),
                        [
                            sym("call"),
                            "rt_pal_spawn_thread",
                            [sym("sym-addr"), "rt_pool_worker_entry"],
                            0,
                            sym("blk"),
                            2097152,
                            sym("tc"),
                            0
                        ]
                    ]
                ],
                [
                    sym("impl"),
                    [sym("static"), [sym("progn")]],
                    [
                        sym("linux"),
                        [
                            sym("if"),
                            [sym("u<="), sym("tid"), -4096],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("ep"),
                                        sym("ptr"),
                                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("i"), 4]]]
                                    ]
                                ],
                                [sym("$x3"), sym("ep"), 0, sym("tid"), 8, sym("tc")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("tid"), -4096],
                    [
                        sym("$x9"),
                        [sym("k"), sym("i")],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("nw")],
                            [
                                sym("let*"),
                                [
                                    [sym("dp2"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40]]]],
                                    [
                                        sym("$x2"),
                                        sym("kb"),
                                        [sym("load"), sym("i64"), sym("dp2"), 0],
                                        sym("kn"),
                                        [sym("load"), sym("i64"), sym("dp2"), 8],
                                        sym("kw"),
                                        [sym("load"), sym("i64"), sym("dp2"), 16],
                                        sym("ko"),
                                        [sym("load"), sym("i64"), sym("dp2"), 24],
                                        sym("ke"),
                                        [sym("load"), sym("i64"), sym("dp2"), 32]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("ko"), 0], [sym("u>"), sym("ke"), sym("ko")]],
                                    [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                                ],
                                [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                                [sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("call-void"), "rt_w2p_pool_init_abort", sym("i"), sym("plk")]
                    ]
                ]
            ]
        ]
    ], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]], [
        sym("$x48"),
        [sym("sym-addr"), "rt_pool_inited"],
        0,
        [sym("$x20"), 1, [sym("if"), [sym("=="), sym("mfl0"), 16418], sym("cap"), sym("nw")], 8]
    ], [sym("call-void"), "rt_spin_unlock", sym("plk")]]]]]]

# Compact Wave 2 parallel work-stealing pool routines (part 14).
# local
def xa_air_rt_w2p_pool_g_14():
    return [[
        sym("routine"),
        "rt_w2p_pool_run_l0",
        [[sym("job"), sym("i64")]],
        sym("->"),
        None,
        [
            sym("$x8"),
            [
                sym("save_buf"),
                [sym("ptr->i64"), [sym("alloca"), 3088]],
                sym("jn"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8],
                sym("slim"),
                [sym("tc-load"), sym("stack-limit")],
                sym("can_steal"),
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("slim"), 0],
                        [
                            sym("and"),
                            [sym("u<="), sym("slim"), -8193],
                            [sym("u>"), [sym("fp-get")], [sym("+"), sym("slim"), 8192]]
                        ]
                    ],
                    1,
                    0
                ]
            ],
            [sym("$x12"), sym("can_steal"), [sym("call-void"), "rt_w2p_pool_enter_steal", sym("save_buf"), 0]],
            [sym("$x48"), [sym("sym-addr"), "rt_pool_l0_done"], 0, 0],
            [sym("$x48"), [sym("sym-addr"), "rt_pool_l0_job"], 0, sym("job")],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_gen"]], 0, 1],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
            [
                sym("sys-void"),
                sym("futex"),
                [sym("sym-addr"), "rt_pool_wake_seq"],
                129,
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0],
                0,
                0,
                0
            ],
            [
                sym("$x12"),
                sym("can_steal"),
                [
                    sym("progn"),
                    [sym("call-void"), "rt_w2p_pool_grow", [sym("-"), sym("jn"), 1]],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("$x9"),
                            [sym("idx"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 1]],
                            [sym("if"), [sym("u>="), sym("idx"), sym("jn")], [sym("break")]],
                            [sym("call-void"), "rt_pool_exec_task", sym("job"), sym("idx")]
                        ]
                    ]
                ]
            ],
            [
                sym("let"),
                [
                    [
                        sym("nw"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0]
                    ],
                    [sym("done_p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_done"]]],
                    [sym("sp"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("sp"), 1024],
                    [
                        sym("if"),
                        [sym("u>="), [sym("load-acq"), sym("i64"), sym("done_p"), 0], sym("nw")],
                        [sym("break")]
                    ],
                    [sym("spin-hint")],
                    [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 1]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("$x9"),
                        [sym("d"), [sym("load-acq"), sym("i64"), sym("done_p"), 0]],
                        [sym("if"), [sym("u>="), sym("d"), sym("nw")], [sym("break")]],
                        [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l0_done"], 128, sym("d"), 0, 0, 0]
                    ]
                ]
            ],
            [sym("$x48"), [sym("sym-addr"), "rt_pool_l0_job"], 0, 0],
            [sym("$x12"), sym("can_steal"), [sym("call-void"), "rt_w2p_pool_exit_steal", sym("save_buf")]]
        ]
    ], [sym("routine"), "rt_b_pmap", [[sym("fn"), sym("val")], [sym("xs"), sym("val")]], sym("->"), [sym("val")], [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
        [sym("progn"), [sym("call-void"), "rt_sb_cap_err"], [sym("ret"), [None]]]
    ], [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7], 4],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
    ], [
        sym("impl"),
        [sym("wasm32"), [sym("progn")]],
        [
            sym("portable"),
            [sym("call-void"), "rt_ext_bytes_prescan_no_host", [sym("val->i64"), sym("fn")]],
            [sym("call-void"), "rt_ext_bytes_prescan_no_host", [sym("val->i64"), sym("xs")]]
        ]
    ], [sym("if"), [sym("=="), [sym("val->i64"), sym("xs")], 7], [sym("ret"), [None]]], [sym("let"), [[sym("cur"), sym("val"), sym("xs")], [sym("cnt"), sym("i64"), 0]], [
        sym("while"),
        [sym("!="), [sym("val->i64"), sym("cur")], 7],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
            [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
        ],
        [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
        [
            sym("set!"),
            sym("cur"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
        ]
    ], [sym("impl"), [
        sym("wasm32"),
        [
            sym("let"),
            [[sym("racc"), sym("val"), [None]], [sym("c3"), sym("val"), sym("xs")]],
            [
                sym("while"),
                [sym("=="), [sym("and"), [sym("val->i64"), sym("c3")], 7], 1],
                [
                    sym("let"),
                    [
                        [
                            sym("hd"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c3")], 1]], 8]
                        ],
                        [
                            sym("tl"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c3")], 1]], 16]
                        ]
                    ],
                    [sym("set!"), sym("c3"), sym("tl")],
                    [
                        sym("let"),
                        [
                            [
                                sym("rv"),
                                sym("val"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                                    [sym("call-clo"), sym("fn"), sym("hd")],
                                    [sym("call"), "rt_w2p_wasm_call1", sym("fn"), sym("hd")]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("racc"), [sym("call"), "rt_b_cons", sym("rv"), sym("racc")]]
                    ]
                ]
            ],
            [sym("ret"), [sym("call"), "rt_b_reverse", sym("racc")]]
        ]
    ], [
        sym("portable"),
        [
            sym("if"),
            [sym("=="), sym("cnt"), 1],
            [
                sym("let*"),
                [
                    [
                        sym("el"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("xs")], 1]], 8]
                    ],
                    [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1]]
                ],
                [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5], 16],
                    [sym("val->i64"), sym("el")]
                ],
                [
                    sym("let"),
                    [[sym("r"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                    [sym("ret"), [sym("call"), "rt_b_cons", sym("r"), [None]]]
                ]
            ]
        ],
        [
            sym("$x9"),
            [sym("use_pool"), 0, sym("l0lk"), [sym("sym-addr"), "rt_pool_l0_lock"]],
            [
                sym("$x11"),
                [
                    sym("and"),
                    [sym("!="), [sym("tc-load"), sym("non-main")], 2],
                    [sym("=="), [sym("call"), "rt_w2p_in_jit_call_p"], 0]
                ],
                [sym("call-void"), "rt_w2p_enter_multicore"],
                [sym("call-void"), "rt_pool_ensure_init"],
                [
                    sym("if"),
                    [
                        sym(">"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0],
                        0
                    ],
                    [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                        [
                            sym("$x11"),
                            sym("ok"),
                            [sym("call-void"), "rt_w2p_tc_lock_set", 4],
                            [sym("set!"), sym("use_pool"), 1]
                        ]
                    ]
                ]
            ],
            [
                sym("$x12"),
                sym("use_pool"),
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("job"),
                            [sym("call"), "rt_w2p_pool_prep_job", 0, sym("cnt"), sym("l0lk")],
                            sym("in_a"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32]
                        ],
                        [sym("c2"), sym("val"), sym("xs")],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [sym("$x50"), sym("job"), 56, sym("fn")],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("cnt")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("hd"),
                                    sym("val"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]], 8]
                                ],
                                [
                                    sym("tl"),
                                    sym("val"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]], 16]
                                ]
                            ],
                            [sym("storex"), sym("val"), [sym("i64->ptr"), sym("in_a")], sym("i"), 8, 0, sym("hd")],
                            [sym("set!"), sym("c2"), sym("tl")],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                    [
                        sym("$x8"),
                        [
                            sym("out_a"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40],
                            sym("mbytes"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48],
                            sym("local_out"),
                            [sym("ptr->i64"), [sym("alloca"), 1008]],
                            sym("res_arr"),
                            sym("out_a")
                        ],
                        [
                            sym("$x13"),
                            sym("mbytes"),
                            [
                                sym("progn"),
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("local_out")],
                                    [sym("i64->ptr"), sym("out_a")],
                                    [sym("shl"), sym("cnt"), 3]
                                ],
                                [sym("set!"), sym("res_arr"), sym("local_out")]
                            ]
                        ],
                        [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                        [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                        [
                            sym("call-void"),
                            "rt_w2p_pool_check_traps",
                            sym("res_arr"),
                            sym("cnt"),
                            [sym("$x12"), sym("mbytes"), 1, 0],
                            sym("job"),
                            0
                        ],
                        [
                            sym("let"),
                            [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                            [sym("$x45"), [sym("+"), sym("tc0"), 69656], 0, [sym("$x12"), sym("mbytes"), sym("job"), 0]],
                            [sym("$x45"), [sym("+"), sym("tc0"), 69664], 0, sym("mbytes")],
                            [sym("$x45"), [sym("+"), sym("tc0"), 69672], 0, sym("res_arr")],
                            [sym("$x45"), [sym("+"), sym("tc0"), 69680], 0, sym("cnt")],
                            [sym("$x45"), [sym("+"), sym("tc0"), 69688], 0, 0]
                        ],
                        [
                            sym("let"),
                            [[sym("acc"), sym("val"), [None]], [sym("k"), sym("i64"), [sym("-"), sym("cnt"), 1]]],
                            [
                                sym("while"),
                                [sym(">="), sym("k"), 0],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("enc"),
                                            sym("i64"),
                                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("k"), 8, 0]
                                        ],
                                        [sym("dv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 0]]
                                    ],
                                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("k"), 8, 0, 0],
                                    [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("dv"), sym("acc")]]
                                ],
                                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]]
                            ],
                            [sym("$x12"), sym("mbytes"), [sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]],
                            [
                                sym("let"),
                                [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                [sym("$x45"), [sym("+"), sym("tc1"), 69656], 0, 0],
                                [sym("$x45"), [sym("+"), sym("tc1"), 69664], 0, 0],
                                [sym("$x45"), [sym("+"), sym("tc1"), 69672], 0, 0],
                                [sym("$x45"), [sym("+"), sym("tc1"), 69680], 0, 0],
                                [sym("$x45"), [sym("+"), sym("tc1"), 69688], 0, 0]
                            ],
                            [sym("ret"), sym("acc")]
                        ]
                    ]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("racc"), sym("val"), [None]],
                    [sym("c3"), sym("val"), sym("xs")],
                    [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1]]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("c3")], 7], 1],
                    [sym("call-void"), "rt_w1s_sb_tick"],
                    [
                        sym("let"),
                        [
                            [
                                sym("hd"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c3")], 1]], 8]
                            ],
                            [
                                sym("tl"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c3")], 1]], 16]
                            ]
                        ],
                        [sym("set!"), sym("c3"), sym("tl")],
                        [
                            sym("call-void"),
                            "rt_rem_slot",
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5], 16],
                            [sym("val->i64"), sym("hd")]
                        ],
                        [
                            sym("let"),
                            [[sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                            [sym("set!"), sym("racc"), [sym("call"), "rt_b_cons", sym("rv"), sym("racc")]]
                        ]
                    ]
                ],
                [sym("ret"), [sym("call"), "rt_b_reverse", sym("racc")]]
            ]
        ]
    ]]]]]

# Compact Wave 2 parallel work-stealing pool routines (part 15).
# local
def xa_air_rt_w2p_pool_g_15():
    return [[sym("routine"), "rt_b_pmap_vec", [[sym("fn"), sym("val")], [sym("v"), sym("val")]], sym("->"), [sym("val")], [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7], 4],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
    ], [sym("let"), [[sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]], [
        sym("if"),
        [
            sym("or"),
            [sym("!="), [sym("and"), sym("wv"), 7], 5],
            [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 0], 248],
                104
            ]
        ],
        [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
    ], [
        sym("impl"),
        [sym("wasm32"), [sym("progn")]],
        [
            sym("portable"),
            [sym("call-void"), "rt_ext_bytes_prescan_no_host", [sym("val->i64"), sym("fn")]],
            [sym("call-void"), "rt_ext_bytes_prescan_no_host", sym("wv")]
        ]
    ], [sym("let"), [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 8]]], [sym("if"), [sym("=="), sym("n"), 0], [sym("ret"), [sym("call"), "rt_w2p_alloc_vec_nil", 0]]], [sym("impl"), [
        sym("wasm32"),
        [
            sym("let"),
            [
                [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                [sym("i"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [
                    sym("let*"),
                    [
                        [
                            sym("el"),
                            sym("val"),
                            [
                                sym("loadx"),
                                sym("val"),
                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                sym("i"),
                                8,
                                16
                            ]
                        ],
                        [
                            sym("rv"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("call-clo"), sym("fn"), sym("el")],
                                [sym("call"), "rt_w2p_wasm_call1", sym("fn"), sym("el")]
                            ]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_rem_slot",
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("shl"), sym("i"), 3]]],
                        [sym("val->i64"), sym("rv")]
                    ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ],
            [sym("ret"), sym("out")]
        ]
    ], [
        sym("portable"),
        [
            sym("$x9"),
            [sym("use_pool"), 0, sym("l0lk"), [sym("sym-addr"), "rt_pool_l0_lock"]],
            [
                sym("$x11"),
                [
                    sym("and"),
                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("!="), [sym("tc-load"), sym("non-main")], 2],
                    [sym(">="), sym("n"), 4],
                    [sym("=="), [sym("call"), "rt_w2p_in_jit_call_p"], 0]
                ],
                [sym("call-void"), "rt_w2p_enter_multicore"],
                [sym("call-void"), "rt_pool_ensure_init"],
                [
                    sym("if"),
                    [
                        sym(">"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0],
                        0
                    ],
                    [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                        [
                            sym("$x11"),
                            sym("ok"),
                            [sym("call-void"), "rt_w2p_tc_lock_set", 4],
                            [sym("set!"), sym("use_pool"), 1]
                        ]
                    ]
                ]
            ],
            [
                sym("$x12"),
                sym("use_pool"),
                [
                    sym("if"),
                    [sym("<="), sym("n"), 126],
                    [
                        sym("$x8"),
                        [
                            sym("job"),
                            [sym("call"), "rt_w2p_pool_prep_job", 0, sym("n"), sym("l0lk")],
                            sym("in_a"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32],
                            sym("i"),
                            0
                        ],
                        [sym("$x50"), sym("job"), 56, sym("fn")],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("n")],
                            [
                                sym("storex"),
                                sym("val"),
                                [sym("i64->ptr"), sym("in_a")],
                                sym("i"),
                                8,
                                0,
                                [
                                    sym("loadx"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                    sym("i"),
                                    8,
                                    16
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                        [
                            sym("$x9"),
                            [
                                sym("out_a"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40],
                                sym("local_out"),
                                [sym("ptr->i64"), [sym("alloca"), 1008]]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), sym("local_out")],
                                [sym("i64->ptr"), sym("out_a")],
                                [sym("shl"), sym("n"), 3]
                            ],
                            [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                            [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                            [sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("n"), 0, 0, 0],
                            [sym("ret"), [sym("call"), "rt_w2p_pmap_vec_dec_direct", sym("local_out"), sym("n")]]
                        ]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("nw"),
                            [sym("call"), "rt_w2p_pool_chunk_workers"],
                            sym("nchunks"),
                            [sym("shl"), [sym("+"), sym("nw"), 1], 1],
                            sym("job"),
                            [sym("call"), "rt_w2p_pool_prep_job", 3, sym("nchunks"), sym("l0lk")],
                            sym("in_a"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32],
                            sym("c"),
                            0,
                            sym("prev"),
                            0
                        ],
                        [sym("$x50"), sym("job"), 56, sym("fn")],
                        [sym("$x50"), sym("job"), 24, sym("v")],
                        [
                            sym("while"),
                            [sym("<"), sym("c"), sym("nchunks")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("hi"),
                                        sym("i64"),
                                        [sym("udiv"), [sym("*"), [sym("+"), sym("c"), 1], sym("n")], sym("nchunks")]
                                    ]
                                ],
                                [
                                    sym("storex"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("in_a")],
                                    sym("c"),
                                    8,
                                    0,
                                    [sym("$x28"), sym("prev"), 32, sym("hi")]
                                ],
                                [sym("set!"), sym("prev"), sym("hi")]
                            ],
                            [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]]
                        ],
                        [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                        [
                            sym("$x9"),
                            [
                                sym("out_a"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40],
                                sym("local_out"),
                                [sym("ptr->i64"), [sym("alloca"), 256]]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), sym("local_out")],
                                [sym("i64->ptr"), sym("out_a")],
                                [sym("shl"), sym("nchunks"), 3]
                            ],
                            [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                            [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                            [sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("nchunks"), 0, 0, 0],
                            [
                                sym("ret"),
                                [sym("call"), "rt_w2p_pmap_vec_dec_chunks", sym("local_out"), sym("nchunks"), sym("n")]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                    [sym("i"), sym("i64"), 0],
                    [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [sym("call-void"), "rt_w1s_sb_tick"],
                    [
                        sym("let"),
                        [
                            [
                                sym("el"),
                                sym("val"),
                                [
                                    sym("loadx"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                    sym("i"),
                                    8,
                                    16
                                ]
                            ]
                        ],
                        [
                            sym("call-void"),
                            "rt_rem_slot",
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5], 16],
                            [sym("val->i64"), sym("el")]
                        ],
                        [
                            sym("let"),
                            [[sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                            [
                                sym("call-void"),
                                "rt_rem_slot",
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("*"), sym("i"), 8]]],
                                [sym("val->i64"), sym("rv")]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), sym("out")]
            ]
        ]
    ]]]]], [
        sym("routine"),
        "rt_w2p_pool_rec_set",
        [[sym("$x7"), sym("arr"), sym("m")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
            [sym("$x45"), [sym("+"), sym("tc"), 69656], 0, 0],
            [sym("$x45"), [sym("+"), sym("tc"), 69664], 0, 0],
            [sym("$x45"), [sym("+"), sym("tc"), 69672], 0, sym("arr")],
            [sym("$x45"), [sym("+"), sym("tc"), 69680], 0, sym("m")],
            [sym("$x45"), [sym("+"), sym("tc"), 69688], 0, 0]
        ]
    ], [
        sym("routine"),
        "rt_w2p_pool_dec_par_p",
        [[sym("e"), sym("i64")]],
        sym("i64"),
        [sym("if"), [sym("!="), [sym("and"), sym("e"), 7], 1], [sym("ret"), 0]],
        [
            sym("$x9"),
            [sym("msg"), [sym("and"), sym("e"), -8]],
            [sym("$x12"), [sym("$x6"), sym("msg"), 40], [sym("ret"), 0]],
            [
                sym("ret"),
                [sym("select"), [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("msg")], 32], 0], 1, 0]
            ]
        ]
    ]]

# Compact Wave 2 parallel work-stealing pool routines (part 16).
# local
def xa_air_rt_w2p_pool_g_16():
    return [
        [
            sym("routine"),
            "rt_w2p_pool_decode_par",
            [[sym("$x7"), sym("arr"), sym("m")]],
            sym("->"),
            [sym("i64")],
            [
                sym("if"),
                [
                    sym("<"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0],
                    2
                ],
                [sym("ret"), 0]
            ],
            [
                sym("$x9"),
                [sym("total"), 0, sym("k"), 0, sym("l0lk"), [sym("sym-addr"), "rt_pool_l0_lock"]],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("m")],
                    [
                        sym("$x9"),
                        [sym("e"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                        [
                            sym("$x12"),
                            [sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                            [sym("$x23"), sym("total"), [sym("$x6"), [sym("and"), sym("e"), -8], 32]]
                        ]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("u<"), sym("total"), 65536], [sym("u>"), sym("total"), 536870912]],
                    [sym("ret"), 0]
                ],
                [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                    [sym("if"), [sym("not"), sym("ok")], [sym("ret"), 0]]
                ],
                [sym("call-void"), "rt_w2p_tc_lock_set", 4],
                [
                    sym("$x8"),
                    [
                        sym("base"),
                        [sym("call"), "rt_alloc", sym("total")],
                        sym("job"),
                        [sym("call"), "rt_w2p_pool_prep_job", 5, sym("m"), sym("l0lk")],
                        sym("in_a"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32],
                        sym("out_a"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40],
                        sym("off"),
                        sym("base")
                    ],
                    [sym("set!"), sym("k"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), sym("m")],
                        [
                            sym("$x9"),
                            [sym("e"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                            [
                                sym("$x12"),
                                [sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                                [
                                    sym("progn"),
                                    [
                                        sym("storex"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("in_a")],
                                        sym("k"),
                                        8,
                                        0,
                                        [sym("and"), sym("e"), -8]
                                    ],
                                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("out_a")], sym("k"), 8, 0, sym("off")],
                                    [sym("$x23"), sym("off"), [sym("$x6"), [sym("and"), sym("e"), -8], 32]]
                                ],
                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("in_a")], sym("k"), 8, 0, 0]
                            ]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ],
                    [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                    [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                    [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                    [sym("ret"), sym("base")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_dec_at",
            [[sym("$x7"), sym("e"), sym("dst")]],
            sym("->"),
            [sym("val")],
            [
                sym("$x8"),
                [sym("msg"), [sym("and"), sym("e"), -8], sym("root"), [sym("$x6"), sym("msg"), 24]],
                [sym("call-void"), "rt_w2p_msg_free", sym("msg")],
                [
                    sym("$x14"),
                    [sym("and"), [sym("<"), sym("root"), 0], [sym("!="), [sym("and"), sym("root"), 7], 0]],
                    [sym("i64->val"), [sym("+"), sym("root"), [sym("xor"), sym("dst"), -9223372036854775808]]]
                ],
                [sym("ret"), [sym("i64->val"), sym("root")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pmap_vec_dec_direct",
            [[sym("$x7"), sym("arr"), sym("n")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w2p_pool_rec_set", sym("arr"), sym("n")],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                    [sym("$x2"), sym("off"), [sym("call"), "rt_w2p_pool_decode_par", sym("arr"), sym("n")], sym("k"), 0]
                ],
                [
                    sym("$x12"),
                    sym("off"),
                    [
                        sym("while"),
                        [sym("<"), sym("k"), sym("n")],
                        [
                            sym("$x9"),
                            [sym("e"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                            [
                                sym("$x12"),
                                [sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                                [
                                    sym("$x9"),
                                    [sym("sz"), [sym("$x6"), [sym("and"), sym("e"), -8], 32]],
                                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("arr")], sym("k"), 8, 0, 5],
                                    [
                                        sym("let"),
                                        [[sym("dv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_at", sym("e"), sym("off")]]],
                                        [
                                            sym("call-void"),
                                            "rt_rem_slot",
                                            [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("shl"), sym("k"), 3]]],
                                            [sym("val->i64"), sym("dv")]
                                        ]
                                    ],
                                    [sym("$x23"), sym("off"), sym("sz")]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ]
                ],
                [sym("set!"), sym("k"), 0],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("n")],
                    [
                        sym("$x9"),
                        [sym("e"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                        [
                            sym("if"),
                            [sym("!="), sym("e"), 5],
                            [
                                sym("let"),
                                [[sym("dv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("e"), 0]]],
                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("arr")], sym("k"), 8, 0, 5],
                                [
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("shl"), sym("k"), 3]]],
                                    [sym("val->i64"), sym("dv")]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                ],
                [sym("call"), "rt_w2p_pool_rec_clear"],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pmap_vec_put_chunk",
            [[sym("out"), sym("val")], [sym("subv"), sym("val")], [sym("lo"), sym("i64")]],
            sym("->"),
            None,
            [
                sym("$x9"),
                [
                    sym("sn"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subv")], 5]], 8],
                    sym("si"),
                    0
                ],
                [
                    sym("while"),
                    [sym("<"), sym("si"), sym("sn")],
                    [
                        sym("let"),
                        [
                            [
                                sym("el"),
                                sym("val"),
                                [
                                    sym("loadx"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subv")], 5]],
                                    sym("si"),
                                    8,
                                    16
                                ]
                            ]
                        ],
                        [
                            sym("call-void"),
                            "rt_rem_slot",
                            [
                                sym("+"),
                                [sym("-"), [sym("val->i64"), sym("out")], 5],
                                [sym("+"), 16, [sym("shl"), [sym("+"), sym("lo"), sym("si")], 3]]
                            ],
                            [sym("val->i64"), sym("el")]
                        ]
                    ],
                    [sym("set!"), sym("si"), [sym("+"), sym("si"), 1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pmap_vec_dec_chunks",
            [[sym("$x7"), sym("arr"), sym("nchunks"), sym("n")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w2p_pool_rec_set", sym("arr"), sym("nchunks")],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                    [
                        sym("$x2"),
                        sym("off"),
                        [sym("call"), "rt_w2p_pool_decode_par", sym("arr"), sym("nchunks")],
                        sym("ci"),
                        0
                    ]
                ],
                [
                    sym("$x12"),
                    sym("off"),
                    [
                        sym("while"),
                        [sym("<"), sym("ci"), sym("nchunks")],
                        [
                            sym("$x9"),
                            [sym("e"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0]],
                            [
                                sym("$x12"),
                                [sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                                [
                                    sym("$x9"),
                                    [sym("sz"), [sym("$x6"), [sym("and"), sym("e"), -8], 32]],
                                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0, 5],
                                    [
                                        sym("let"),
                                        [[sym("subv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_at", sym("e"), sym("off")]]],
                                        [
                                            sym("call-void"),
                                            "rt_w2p_pmap_vec_put_chunk",
                                            sym("out"),
                                            sym("subv"),
                                            [sym("udiv"), [sym("*"), sym("ci"), sym("n")], sym("nchunks")]
                                        ]
                                    ],
                                    [sym("$x23"), sym("off"), sym("sz")]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1]]
                    ]
                ],
                [sym("set!"), sym("ci"), 0],
                [
                    sym("while"),
                    [sym("<"), sym("ci"), sym("nchunks")],
                    [
                        sym("$x9"),
                        [sym("e"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0]],
                        [
                            sym("if"),
                            [sym("!="), sym("e"), 5],
                            [
                                sym("let"),
                                [[sym("subv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("e"), 0]]],
                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0, 5],
                                [
                                    sym("call-void"),
                                    "rt_w2p_pmap_vec_put_chunk",
                                    sym("out"),
                                    sym("subv"),
                                    [sym("udiv"), [sym("*"), sym("ci"), sym("n")], sym("nchunks")]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1]]
                ],
                [sym("call"), "rt_w2p_pool_rec_clear"],
                [sym("ret"), sym("out")]
            ]
        ]
    ]

# Compact Wave 2 parallel work-stealing pool routines (sub-part 17.1).
# local
def xa_air_rt_w2p_pool_g_17_s1():
    return xa_std_parse_lisp("$x9(is_list 0 n 0 wx(val->i64 xs))(if(==(and wx 7)1)(let((cur val xs))(set! is_list 1)(while(!=(val->i64 cur)7)(if(!=(and(val->i64 cur)7)1)(progn(call-void\"rt_err_pair\")(ret(nil))))(set! n(+ n 1))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16))))(if(==(and wx 7)5)($x9(sub(and(load i64(i64->ptr(- wx 5))0)248))(if(or(== sub 104)(== sub 136)(== sub 56)(== sub 88)(== sub 184)(== sub 248))(set! n(load i64(i64->ptr(- wx 5))8))(progn(call-void\"rt_err_type\")(ret(nil)))))(progn(call-void\"rt_err_type\")(ret(nil)))))(if(== n 0)(ret init))(impl(wasm32(let*(($x2 k0(shr n 5)nchunks(if(< k0 1)1(if(> k0 4096)4096 k0))c 0 idx 0)(cur val xs)(total val init))(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks))(cacc val init))(while(< idx hi)(let((el val(nil)))(if(!= is_list 0)(progn(set! el(load val(i64->ptr(-(val->i64 cur)1))8))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16)))(set! el(call\"rt_w2p_coll_elem\"xs idx)))(let((mv val(if(==(tc-load arena-depth)0)(call-clo map_fn el)(call\"rt_w2p_wasm_call1\"map_fn el))))(set! cacc(if(==(tc-load arena-depth)0)(call-clo combine cacc mv)(call\"rt_w2p_wasm_call2\"combine cacc mv)))))(set! idx(+ idx 1)))(if(== c 0)($x10 total cacc total(if(==(tc-load arena-depth)0)(call-clo combine total cacc)(call\"rt_w2p_wasm_call2\"combine total cacc)))))(set! c(+ c 1)))(ret total)))(portable($x8(k0(shr n 5)nchunks(if(< k0 1)1(if(> k0 4096)4096 k0))use_pool 0 l0lk(sym-addr\"rt_pool_l0_lock\"))($x11(and(!=(tc-load sandbox)2)(!=(tc-load non-main)2)(>= nchunks 2)(==(call\"rt_w2p_in_jit_call_p\")0))(call-void\"rt_w2p_enter_multicore\")(call-void\"rt_pool_ensure_init\")(if(>(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0)0)(let-mv((old i64)(ok b1))(cas i64(i64->ptr l0lk)0 0 1)($x11 ok(call-void\"rt_w2p_tc_lock_set\"4)(set! use_pool 1)))))($x12 use_pool(let((coll val xs))(if(!= is_list 0)(let((v val(call\"rt_w2p_alloc_vec_nil\"n))(c2 val xs)(i i64 0))(while(< i n)(let((hd val(load val(i64->ptr(-(val->i64 c2)1))8))(tl val(load val(i64->ptr(-(val->i64 c2)1))16)))(storex val(i64->ptr(-(val->i64 v)5))i 8 16 hd)(set! c2 tl))(set! i(+ i 1)))(set! coll v)))($x8(ctx(ptr->i64(alloca 24))job(call\"rt_w2p_pool_prep_job\"4 nchunks l0lk)in_a(load i64(i64->ptr job)32)c 0 prev 0)($x50 ctx 0 coll)($x50 ctx 8 combine)($x50 ctx 16 init)($x45 job 24 ctx)($x50 job 56 map_fn)(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks)))(storex i64(i64->ptr in_a)c 8 0($x28 prev 32 hi))(set! prev hi))(set! c(+ c 1)))(call-void\"rt_w2p_pool_run_l0\"job)($x8(out_a(load i64(i64->ptr job)40)mbytes(load i64(i64->ptr job)48)local_out(ptr->i64(alloca 1008))res_arr out_a)($x13 mbytes(progn(memcpy(i64->ptr local_out)(i64->ptr out_a)(shl nchunks 3))(set! res_arr local_out)))(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"l0lk)(let((tc0 i64(tc-load base)))($x45(+ tc0 69656)0($x12 mbytes job 0))($x45(+ tc0 69664)0 mbytes)($x45(+ tc0 69672)0 res_arr)($x45(+ tc0 69680)0 nchunks)($x45(+ tc0 69688)0 0))(let((cvec val(call\"rt_w2p_alloc_vec_nil\"nchunks))($x2 ci 0 errj -1)(err_msg val(nil)))(while(< ci nchunks)($x11(==(and(load-acq i64(i64->ptr(+ res_arr(shl ci 3)))0)7)3)(set! errj ci)(break))(let((dv val(call\"rt_w2p_pool_dec_out\"(loadx i64(i64->ptr res_arr)ci 8 0)0)))(storex i64(i64->ptr res_arr)ci 8 0 0)($x45(+(tc-load base)69688)0(+ ci 1))(call-void\"rt_rem_slot\"(+(-(val->i64 cvec)5)(+ 16(* ci 8)))(val->i64 dv)))(set! ci(+ ci 1)))(if(< errj 0)(progn($x12 mbytes(sys-void munmap job mbytes))(let((_clr i64(call\"rt_w2p_pool_rec_clear\")))(set! _clr 0)))(set! err_msg(call\"rt_w2p_pfold_take_err\"res_arr errj nchunks mbytes job)))(let((acc val(load val(i64->ptr(-(val->i64 cvec)5))16))(av2 val(call\"rt_w2p_alloc_vec_nil\"2))($x2 k 1 kend(if(< errj 0)nchunks errj)))(while(< k kend)(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 acc))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64(loadx val(i64->ptr(-(val->i64 cvec)5))k 8 16)))(set! acc(call\"rt_call_clo_task_vec\"combine av2))(set! k(+ k 1)))(if(>= errj 0)(let((emsg val(if(==(and(val->i64 err_msg)7)2)err_msg(call\"rt_b_format_sexp\"err_msg)))(av ptr(alloca 8)))(store val av 0 emsg)(call-void\"rt_b_error\"1 av)))(ret acc)))))))(let(($x2 c 0 idx 0)(cur val xs)(total val init)(av1 val(call\"rt_w2p_alloc_vec_nil\"1))(av2 val(call\"rt_w2p_alloc_vec_nil\"2)))(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks))(cacc val init))(while(< idx hi)(call-void\"rt_w1s_sb_tick\")(let((el val(nil)))(if(!= is_list 0)(progn(set! el(load val(i64->ptr(-(val->i64 cur)1))8))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16)))(set! el(call\"rt_w2p_coll_elem\"xs idx)))(call-void\"rt_rem_slot\"(+(-(val->i64 av1)5)16)(val->i64 el))(let((mv val(call\"rt_call_clo_task_vec\"map_fn av1)))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 cacc))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64 mv))(set! cacc(call\"rt_call_clo_task_vec\"combine av2))))(set! idx(+ idx 1)))(if(== c 0)(set! total cacc)(progn(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 total))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64 cacc))(set! total(call\"rt_call_clo_task_vec\"combine av2)))))(set! c(+ c 1)))(ret total)))))")

# Compact Wave 2 parallel work-stealing pool routines (part 17).
# local
def xa_air_rt_w2p_pool_g_17():
    return [
        append(
            [
                sym("routine"),
                "rt_b_pfold",
                [
                    [sym("map_fn"), sym("val")],
                    [sym("combine"), sym("val")],
                    [sym("init"), sym("val")],
                    [sym("xs"), sym("val")]
                ],
                sym("->"),
                [sym("val")]
            ],
            [
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("map_fn")], 7], 4],
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("combine")], 7], 4]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
                ],
                [
                    sym("impl"),
                    [sym("wasm32"), [sym("progn")]],
                    [
                        sym("portable"),
                        [sym("call-void"), "rt_ext_bytes_prescan_no_host", [sym("val->i64"), sym("map_fn")]],
                        [sym("call-void"), "rt_ext_bytes_prescan_no_host", [sym("val->i64"), sym("combine")]],
                        [sym("call-void"), "rt_ext_bytes_prescan_no_host", [sym("val->i64"), sym("init")]],
                        [sym("call-void"), "rt_ext_bytes_prescan_no_host", [sym("val->i64"), sym("xs")]]
                    ]
                ],
                [sym("if"), [sym("=="), [sym("val->i64"), sym("xs")], 7], [sym("ret"), sym("init")]],
                xa_air_rt_w2p_pool_g_17_s1()
            ]
        )
    ]

# Compact Wave 2 parallel work-stealing pool routines (part 18).
# local
def xa_air_rt_w2p_pool_g_18():
    return [[sym("routine"), "rt_b_par_run", [[sym("thunks"), sym("val")]], sym("->"), [sym("val")], [sym("let"), [[sym("wt"), sym("i64"), [sym("val->i64"), sym("thunks")]]], [
        sym("if"),
        [
            sym("or"),
            [sym("!="), [sym("and"), sym("wt"), 7], 5],
            [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wt"), 5]], 0], 248],
                104
            ]
        ],
        [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
    ], [
        sym("impl"),
        [sym("wasm32"), [sym("progn")]],
        [sym("portable"), [sym("call-void"), "rt_ext_bytes_prescan_no_host", sym("wt")]]
    ], [sym("$x9"), [sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wt"), 5]], 8], sym("i"), 0], [
        sym("while"),
        [sym("<"), sym("i"), sym("n")],
        [
            sym("let"),
            [
                [
                    sym("th"),
                    sym("val"),
                    [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5]],
                        sym("i"),
                        8,
                        16
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("th")], 7], 4],
                [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
            ]
        ],
        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
    ], [sym("if"), [sym("=="), sym("n"), 0], [sym("ret"), [sym("call"), "rt_w2p_alloc_vec_nil", 0]]], [sym("impl"), [
        sym("wasm32"),
        [
            sym("let"),
            [
                [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                [sym("k"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("<"), sym("k"), sym("n")],
                [
                    sym("let*"),
                    [
                        [
                            sym("th"),
                            sym("val"),
                            [
                                sym("loadx"),
                                sym("val"),
                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5]],
                                sym("k"),
                                8,
                                16
                            ]
                        ],
                        [
                            sym("rv"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("call-clo"), sym("th")],
                                [sym("call"), "rt_w2p_wasm_call0", sym("th")]
                            ]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_rem_slot",
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("shl"), sym("k"), 3]]],
                        [sym("val->i64"), sym("rv")]
                    ]
                ],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
            ],
            [sym("ret"), sym("out")]
        ]
    ], [sym("portable"), [sym("if"), [
        sym("and"),
        [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
        [sym(">"), sym("n"), 1],
        [sym("=="), [sym("call"), "rt_w2p_in_jit_call_p"], 0]
    ], [sym("if"), [sym("!="), [sym("tc-load"), sym("non-main")], 2], [
        sym("$x9"),
        [sym("l0lk"), [sym("sym-addr"), "rt_pool_l0_lock"]],
        [sym("call-void"), "rt_w2p_enter_multicore"],
        [sym("call-void"), "rt_pool_ensure_init"],
        [
            sym("if"),
            [
                sym(">"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0],
                0
            ],
            [
                sym("let-mv"),
                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                [
                    sym("$x11"),
                    sym("ok"),
                    [sym("call-void"), "rt_w2p_tc_lock_set", 4],
                    [
                        sym("$x8"),
                        [
                            sym("job"),
                            [sym("call"), "rt_w2p_pool_prep_job", 1, sym("n"), sym("l0lk")],
                            sym("in_a"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32],
                            sym("k"),
                            0
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("n")],
                            [
                                sym("storex"),
                                sym("val"),
                                [sym("i64->ptr"), sym("in_a")],
                                sym("k"),
                                8,
                                0,
                                [
                                    sym("loadx"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5]],
                                    sym("k"),
                                    8,
                                    16
                                ]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                        [
                            sym("$x8"),
                            [
                                sym("out_a"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40],
                                sym("mbytes"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48],
                                sym("local_out"),
                                [sym("ptr->i64"), [sym("alloca"), 1008]],
                                sym("res_arr"),
                                sym("out_a")
                            ],
                            [
                                sym("$x13"),
                                sym("mbytes"),
                                [
                                    sym("progn"),
                                    [sym("memcpy"), [sym("i64->ptr"), sym("local_out")], [sym("i64->ptr"), sym("out_a")], [sym("shl"), sym("n"), 3]],
                                    [sym("set!"), sym("res_arr"), sym("local_out")]
                                ]
                            ],
                            [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                            [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                            [
                                sym("call-void"),
                                "rt_w2p_pool_check_traps",
                                sym("res_arr"),
                                sym("n"),
                                [sym("$x12"), sym("mbytes"), 1, 0],
                                sym("job"),
                                0
                            ],
                            [
                                sym("let"),
                                [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                [sym("$x45"), [sym("+"), sym("tc0"), 69656], 0, [sym("$x12"), sym("mbytes"), sym("job"), 0]],
                                [sym("$x45"), [sym("+"), sym("tc0"), 69664], 0, sym("mbytes")],
                                [sym("$x45"), [sym("+"), sym("tc0"), 69672], 0, sym("res_arr")],
                                [sym("$x45"), [sym("+"), sym("tc0"), 69680], 0, sym("n")],
                                [sym("$x45"), [sym("+"), sym("tc0"), 69688], 0, 0]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                                    [sym("m"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("m"), sym("n")],
                                    [sym("let"), [[sym("dv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("m"), 8, 0], 0]]], [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("m"), 8, 0, 0], [sym("$x45"), [sym("+"), [sym("tc-load"), sym("base")], 69688], 0, [sym("+"), sym("m"), 1]], [sym("call-void"), "rt_rem_slot", [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("*"), sym("m"), 8]]], [sym("val->i64"), sym("dv")]]],
                                    [sym("set!"), sym("m"), [sym("+"), sym("m"), 1]]
                                ],
                                [sym("$x12"), sym("mbytes"), [sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]],
                                [
                                    sym("let"),
                                    [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                    [sym("$x45"), [sym("+"), sym("tc1"), 69656], 0, 0],
                                    [sym("$x45"), [sym("+"), sym("tc1"), 69664], 0, 0],
                                    [sym("$x45"), [sym("+"), sym("tc1"), 69672], 0, 0],
                                    [sym("$x45"), [sym("+"), sym("tc1"), 69680], 0, 0],
                                    [sym("$x45"), [sym("+"), sym("tc1"), 69688], 0, 0]
                                ],
                                [sym("ret"), sym("out")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], [
        sym("if"),
        [
            sym("and"),
            [sym("=="), [sym("$x6"), [sym("+"), [sym("tc-load"), sym("base")], 69632], 0], 0],
            [sym("<="), sym("n"), 16]
        ],
        [
            sym("$x9"),
            [sym("l1lk"), [sym("sym-addr"), "rt_pool_l1_lock"]],
            [
                sym("let-mv"),
                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l1lk")], 0, 0, 1],
                [
                    sym("$x11"),
                    sym("ok"),
                    [sym("call-void"), "rt_w2p_tc_lock_set", 8],
                    [
                        sym("let*"),
                        [
                            [sym("j1"), sym("i64"), [sym("sym-addr"), "rt_pool_l1_inline_job"]],
                            [sym("j1p"), sym("ptr"), [sym("i64->ptr"), sym("j1")]],
                            [
                                sym("$x2"),
                                sym("in_a"),
                                [sym("+"), sym("j1"), 64],
                                sym("out_a"),
                                [sym("+"), sym("j1"), 192],
                                sym("save_buf"),
                                [sym("ptr->i64"), [sym("alloca"), 3088]],
                                sym("local_out"),
                                [sym("ptr->i64"), [sym("alloca"), 128]],
                                sym("k"),
                                0
                            ]
                        ],
                        [sym("$x3"), sym("j1p"), 0, 1, 8, sym("n"), 16, 0, 24, 0, 32, sym("in_a"), 40, sym("out_a"), 48, 0],
                        [sym("store"), sym("val"), sym("j1p"), 56, [None]],
                        [
                            sym("memset"),
                            [sym("i64->ptr"), sym("out_a")],
                            [sym("trunc"), sym("i8"), 0],
                            [sym("shl"), sym("n"), 3]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("n")],
                            [
                                sym("storex"),
                                sym("val"),
                                [sym("i64->ptr"), sym("in_a")],
                                sym("k"),
                                8,
                                0,
                                [
                                    sym("loadx"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5]],
                                    sym("k"),
                                    8,
                                    16
                                ]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("call-void"), "rt_w2p_pool_enter_steal", sym("save_buf"), 1],
                        [sym("$x48"), [sym("sym-addr"), "rt_pool_l1_done"], 0, 0],
                        [sym("$x48"), [sym("sym-addr"), "rt_pool_l1_job"], 0, sym("j1")],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
                        [
                            sym("sys-void"),
                            sym("futex"),
                            [sym("sym-addr"), "rt_pool_wake_seq"],
                            129,
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0],
                            0,
                            0,
                            0
                        ],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("$x9"),
                                [sym("idx"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("j1")], 16, 1]],
                                [sym("if"), [sym("u>="), sym("idx"), sym("n")], [sym("break")]],
                                [sym("call-void"), "rt_pool_exec_task", sym("j1"), sym("idx")],
                                [
                                    sym("$x9"),
                                    [sym("p1"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_done"]], 0, 1]],
                                    [sym("if"), [sym("u>="), [sym("+"), sym("p1"), 1], sym("n")], [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_done"], 129, 2147483647, 0, 0, 0]]
                                ]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("$x9"),
                                [
                                    sym("d"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_done"]], 0]
                                ],
                                [sym("if"), [sym("u>="), sym("d"), sym("n")], [sym("break")]],
                                [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_done"], 128, sym("d"), 0, 0, 0]
                            ]
                        ],
                        [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0, 0],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("$x9"),
                                [
                                    sym("h"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_helpers"]], 0]
                                ],
                                [sym("if"), [sym("=="), sym("h"), 0], [sym("break")]],
                                [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_helpers"], 128, sym("h"), 0, 0, 0]
                            ]
                        ],
                        [sym("call-void"), "rt_w2p_pool_exit_steal", sym("save_buf")],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), sym("local_out")],
                            [sym("i64->ptr"), sym("out_a")],
                            [sym("shl"), sym("n"), 3]
                        ],
                        [sym("call-void"), "rt_w2p_tc_lock_clr", 8],
                        [sym("call-void"), "rt_spin_unlock", sym("l1lk")],
                        [sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("n"), 0, 0, 0],
                        [
                            sym("let"),
                            [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                            [sym("$x45"), [sym("+"), sym("tc0"), 69656], 0, 0],
                            [sym("$x45"), [sym("+"), sym("tc0"), 69664], 0, 0],
                            [sym("$x45"), [sym("+"), sym("tc0"), 69672], 0, sym("local_out")],
                            [sym("$x45"), [sym("+"), sym("tc0"), 69680], 0, sym("n")],
                            [sym("$x45"), [sym("+"), sym("tc0"), 69688], 0, 0]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                                [sym("m"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("m"), sym("n")],
                                [
                                    sym("let"),
                                    [[sym("dv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("m"), 8, 0], 0]]],
                                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("m"), 8, 0, 0],
                                    [sym("$x45"), [sym("+"), [sym("tc-load"), sym("base")], 69688], 0, [sym("+"), sym("m"), 1]],
                                    [sym("call-void"), "rt_rem_slot", [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("*"), sym("m"), 8]]], [sym("val->i64"), sym("dv")]]
                                ],
                                [sym("set!"), sym("m"), [sym("+"), sym("m"), 1]]
                            ],
                            [
                                sym("let"),
                                [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                [sym("$x45"), [sym("+"), sym("tc1"), 69672], 0, 0],
                                [sym("$x45"), [sym("+"), sym("tc1"), 69680], 0, 0],
                                [sym("$x45"), [sym("+"), sym("tc1"), 69688], 0, 0]
                            ],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ]
    ]]], [
        sym("let"),
        [
            [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
            [sym("k"), sym("i64"), 0]
        ],
        [
            sym("while"),
            [sym("<"), sym("k"), sym("n")],
            [sym("call-void"), "rt_w1s_sb_tick"],
            [
                sym("let*"),
                [
                    [
                        sym("th"),
                        sym("val"),
                        [
                            sym("loadx"),
                            sym("val"),
                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5]],
                            sym("k"),
                            8,
                            16
                        ]
                    ],
                    [sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task", sym("th"), 0, 0]]
                ],
                [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("*"), sym("k"), 8]]],
                    [sym("val->i64"), sym("rv")]
                ]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
        ],
        [sym("ret"), sym("out")]
    ]]]]]]]

# Compact Wave 2 parallel work-stealing pool routines (part 19).
# local
def xa_air_rt_w2p_pool_g_19():
    return [[sym("routine"), "rt_b_future", [[sym("thunk"), sym("val")]], sym("->"), [sym("val")], [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("thunk")], 7], 4],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
    ], [sym("impl"), [
        sym("wasm32"),
        [
            sym("let"),
            [[sym("fp"), sym("i64"), [sym("call"), "rt_alloc", 24]]],
            [sym("$x45"), sym("fp"), 0, 6320],
            [sym("$x45"), sym("fp"), 16, 1],
            [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fp"), 8], [sym("val->i64"), sym("thunk")]],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("fp"), 5]]]
        ]
    ], [sym("portable"), [sym("call-void"), "rt_ext_bytes_prescan_no_host", [sym("val->i64"), sym("thunk")]], [
        sym("if"),
        [
            sym("or"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
            [sym("!="), [sym("call"), "rt_w2p_in_jit_call_p"], 0]
        ],
        [
            sym("let"),
            [[sym("fp"), sym("i64"), [sym("call"), "rt_alloc", 24]]],
            [sym("$x45"), sym("fp"), 0, 6320],
            [sym("$x45"), sym("fp"), 16, 1],
            [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fp"), 8], [sym("val->i64"), sym("thunk")]],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("fp"), 5]]]
        ]
    ], [sym("call-void"), "rt_w2p_enter_multicore"], [sym("call-void"), "rt_pool_ensure_init"], [
        sym("$x13"),
        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0],
        [
            sym("let"),
            [[sym("fp"), sym("i64"), [sym("call"), "rt_alloc", 24]]],
            [sym("$x45"), sym("fp"), 0, 6320],
            [sym("$x45"), sym("fp"), 16, 1],
            [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fp"), 8], [sym("val->i64"), sym("thunk")]],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("fp"), 5]]]
        ]
    ], [sym("call-void"), "rt_w2p_fut_gc_pressure"], [
        sym("let*"),
        [
            [sym("fp0"), sym("i64"), [sym("call"), "rt_alloc", 24]],
            [sym("fval"), sym("val"), [sym("i64->val"), [sym("or"), sym("fp0"), 5]]]
        ],
        [sym("$x45"), sym("fp0"), 0, 6320],
        [sym("$x50"), sym("fp0"), 8, [None]],
        [sym("$x45"), sym("fp0"), 16, 1],
        [
            sym("let*"),
            [
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunk")], 4]]],
                [
                    sym("$x2"),
                    sym("fn_p"),
                    [sym("load"), sym("i64"), sym("cp"), 8],
                    sym("ar"),
                    [sym("load"), sym("i64"), sym("cp"), 16],
                    sym("nenv"),
                    [sym("load"), sym("i64"), sym("cp"), 24]
                ],
                [sym("sv"), sym("val"), [sym("load"), sym("val"), sym("cp"), 32]],
                [sym("env_msg"), sym("i64"), 0]
            ],
            [
                sym("if"),
                [sym("or"), [sym(">"), sym("nenv"), 0], [sym("!="), [sym("val->i64"), sym("sv")], 7]],
                [
                    sym("let"),
                    [[sym("acc"), sym("val"), [None]], [sym("i"), sym("i64"), [sym("-"), sym("nenv"), 1]]],
                    [
                        sym("while"),
                        [sym(">="), sym("i"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("ev"),
                                    sym("val"),
                                    [
                                        sym("loadx"),
                                        sym("val"),
                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunk")], 4]],
                                        sym("i"),
                                        8,
                                        40
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("ev"), sym("acc")]]
                        ],
                        [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]]
                    ],
                    [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("sv"), sym("acc")]],
                    [
                        sym("let-mv"),
                        [[sym("em"), sym("i64")], [sym("es"), sym("i64")]],
                        [sym("call"), "rt_w2p_xfer_pack", sym("acc")],
                        [sym("$x13"), sym("em"), [sym("call-void"), "rt_w2p_xfer_raise", sym("es")]],
                        [sym("set!"), sym("env_msg"), sym("em")]
                    ]
                ]
            ],
            [
                sym("$x9"),
                [sym("blk"), [sym("call"), "rt_w2p_msg_alloc", 0]],
                [
                    sym("$x13"),
                    sym("blk"),
                    [
                        sym("progn"),
                        [sym("$x12"), sym("env_msg"), [sym("call-void"), "rt_w2p_msg_free", sym("env_msg")]],
                        [sym("call-void"), "rt_gc_oom"],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]]],
                    [
                        sym("$x3"),
                        sym("bp"),
                        0,
                        0,
                        8,
                        sym("fn_p"),
                        16,
                        sym("ar"),
                        24,
                        sym("nenv"),
                        32,
                        sym("env_msg"),
                        40,
                        0,
                        48,
                        [sym("tc-load"), sym("base")],
                        56,
                        2,
                        64,
                        0,
                        72,
                        0
                    ]
                ],
                [
                    sym("$x9"),
                    [
                        sym("wreg"),
                        [sym("call"), "rt_w1s_fut_weak_reg", [sym("-"), [sym("val->i64"), sym("fval")], 5], sym("blk"), 0],
                        sym("flk"),
                        [sym("sym-addr"), "rt_pool_fut_lock"],
                        sym("pushed"),
                        0
                    ],
                    [
                        sym("$x12"),
                        sym("wreg"),
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_spin_lock", sym("flk")],
                            [sym("call-void"), "rt_w2p_tc_lock_set", 32],
                            [
                                sym("$x9"),
                                [
                                    sym("ring"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_ring"]], 0]
                                ],
                                [
                                    sym("$x11"),
                                    [sym("=="), sym("ring"), 0],
                                    [sym("set!"), sym("ring"), [sym("call"), "rt_perm_alloc_try", 2048]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("ring"), 0],
                                        [sym("$x48"), [sym("sym-addr"), "rt_pool_fut_ring"], 0, sym("ring")]
                                    ]
                                ],
                                [
                                    sym("$x12"),
                                    sym("ring"),
                                    [
                                        sym("$x8"),
                                        [
                                            sym("hd"),
                                            [sym("$x6"), [sym("sym-addr"), "rt_pool_fut_head"], 0],
                                            sym("tl"),
                                            [sym("$x6"), [sym("sym-addr"), "rt_pool_fut_tail"], 0]
                                        ],
                                        [
                                            sym("$x11"),
                                            [sym("<"), [sym("-"), sym("tl"), sym("hd")], 256],
                                            [
                                                sym("storex"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("ring")],
                                                [sym("and"), sym("tl"), 255],
                                                8,
                                                0,
                                                sym("blk")
                                            ],
                                            [sym("$x48"), [sym("sym-addr"), "rt_pool_fut_tail"], 0, [sym("+"), sym("tl"), 1]],
                                            [sym("set!"), sym("pushed"), 1]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                            [sym("call-void"), "rt_spin_unlock", sym("flk")]
                        ]
                    ],
                    [
                        sym("$x12"),
                        sym("pushed"),
                        [
                            sym("progn"),
                            [sym("$x48"), [sym("-"), [sym("val->i64"), sym("fval")], 5], 16, sym("blk")],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
                            [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 129, 1, 0, 0, 0],
                            [sym("ret"), sym("fval")]
                        ],
                        [
                            sym("progn"),
                            [sym("if"), [sym("!="), sym("wreg"), 0], [sym("call-void"), "rt_w1s_fut_weak_unreg", sym("blk")]],
                            [
                                sym("$x3"),
                                [sym("i64->ptr"), sym("blk")],
                                8,
                                [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096],
                                16,
                                0
                            ],
                            [sym("call-void"), "rt_w2p_msg_free", sym("blk")],
                            [sym("$x12"), sym("env_msg"), [sym("call-void"), "rt_w2p_msg_free", sym("env_msg")]],
                            [
                                sym("let"),
                                [[sym("fp"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fval")], 5]]],
                                [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fp"), 8], [sym("val->i64"), sym("thunk")]],
                                [sym("$x48"), sym("fp"), 16, 1],
                                [sym("ret"), sym("fval")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]]]], [
        sym("routine"),
        "rt_b_futurep",
        [[sym("x"), sym("val")]],
        sym("val"),
        [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
            [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 5], [sym("ret"), [None]]],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                    176
                ],
                [sym("ret"), [sym("true")]]
            ],
            [sym("ret"), [None]]
        ]
    ], [
        sym("routine"),
        "rt_w2p_fut_gc_pressure",
        None,
        sym("->"),
        None,
        [
            sym("$x9"),
            [
                sym("tab"),
                [sym("$x6"), [sym("+"), [sym("tc-load"), sym("base")], 69720], 0],
                sym("sb"),
                [sym("tc-load"), sym("sandbox")]
            ],
            [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
            [
                sym("$x9"),
                [
                    sym("flen"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8],
                    sym("fhd"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("sb"), 1],
                        [sym("!="), sym("sb"), 2],
                        [sym(">="), sym("flen"), 64],
                        [sym(">="), sym("flen"), [sym("shl"), [sym("shr"), sym("fhd"), 32], 1]]
                    ],
                    [sym("progn"), [sym("tc-store"), sym("is-major"), 1], [sym("call-void"), "rt_gc_entry"]]
                ]
            ]
        ],
        [sym("call-void"), "rt_w2p_fut_drain_dead", [sym("tc-load"), sym("base")]]
    ], [
        sym("routine"),
        "rt_w2p_hold_gc_pressure",
        None,
        sym("->"),
        None,
        [
            sym("let"),
            [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
            [
                sym("if"),
                [sym("and"), [sym("!="), sym("sb"), 1], [sym("!="), sym("sb"), 2]],
                [
                    sym("let"),
                    [[sym("stats"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69704]]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>="), [sym("load"), sym("i64"), sym("stats"), 0], 134217728],
                            [sym("u>="), [sym("load"), sym("i64"), sym("stats"), 8], 256]
                        ],
                        [sym("progn"), [sym("tc-store"), sym("is-major"), 1], [sym("call-void"), "rt_gc_entry"]]
                    ]
                ]
            ]
        ],
        [sym("tailcall"), "rt_w2p_fut_gc_pressure"]
    ], [
        sym("routine"),
        "rt_w2p_fut_can_cache",
        [[sym("$x7"), sym("fobj"), sym("blk")]],
        sym("i64"),
        [
            sym("let"),
            [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
            [sym("if"), [sym("!="), [sym("tc-load"), sym("arena-depth")], 0], [sym("ret"), 0]],
            [sym("$x12"), [sym("$x6"), [sym("+"), sym("tc"), 69632], 0], [sym("ret"), 0]],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), sym("blk"), 0],
                    [
                        sym("or"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 48], sym("tc")],
                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 64]], 0], 0]
                    ]
                ],
                [sym("ret"), 0]
            ],
            [
                sym("let"),
                [
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                    [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [
                            sym("and"),
                            [sym("!="), sym("ns"), 0],
                            [sym("u>="), sym("fobj"), sym("ns")],
                            [sym("u<"), sym("fobj"), sym("ne")]
                        ],
                        [
                            sym("and"),
                            [sym("!="), sym("os"), 0],
                            [sym("u>="), sym("fobj"), sym("os")],
                            [sym("u<"), sym("fobj"), sym("oe")]
                        ]
                    ],
                    [sym("ret"), 1]
                ]
            ],
            [sym("ret"), 0]
        ]
    ]]

# Compact Wave 2 parallel work-stealing pool routines (part 20).
# local
def xa_air_rt_w2p_pool_g_20():
    return [[
        sym("routine"),
        "rt_w2p_fut_cache_and_free",
        [[sym("fut"), sym("val")], [sym("res"), sym("val")], [sym("$x7"), sym("blk"), sym("is_err")]],
        sym("->"),
        [sym("val")],
        [
            sym("let"),
            [[sym("fobj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5]]],
            [
                sym("$x13"),
                [sym("call"), "rt_w2p_fut_can_cache", sym("fobj0"), sym("blk")],
                [sym("ret"), sym("res")]
            ],
            [
                sym("$x9"),
                [sym("flk"), [sym("sym-addr"), "rt_pool_fut_lock"], sym("freed"), 0],
                [sym("call-void"), "rt_spin_lock", sym("flk")],
                [sym("call-void"), "rt_w2p_tc_lock_set", 32],
                [
                    sym("let"),
                    [[sym("fobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5]]],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 16], sym("blk")],
                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 64]], 0], 0]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fobj"), 8], [sym("val->i64"), sym("res")]],
                            [sym("$x48"), sym("fobj"), 16, [sym("if"), [sym("=="), sym("is_err"), 0], 0, 2]],
                            [sym("set!"), sym("freed"), 1]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                [sym("call-void"), "rt_spin_unlock", sym("flk")],
                [
                    sym("$x11"),
                    [sym("!="), sym("freed"), 0],
                    [sym("call-void"), "rt_w1s_fut_weak_unreg", sym("blk")],
                    [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")]
                ],
                [sym("ret"), sym("res")]
            ]
        ]
    ], [sym("routine"), "rt_b_force", [[sym("fut"), sym("val")]], sym("->"), [sym("val")], [sym("impl"), [
        sym("wasm32"),
        [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("fut")]]],
            [
                sym("$x11"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [
                        sym("!="),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                        176
                    ]
                ],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_not_fut"]],
                [sym("ret"), [None]]
            ],
            [
                sym("$x9"),
                [sym("st"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 16]],
                [
                    sym("if"),
                    [sym("=="), sym("st"), 0],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]
                ],
                [
                    sym("$x11"),
                    [sym("=="), sym("st"), 2],
                    [
                        sym("call-void"),
                        "rt_fatal_str",
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]
                    ],
                    [sym("ret"), [None]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("th"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]],
                        [
                            sym("rv"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("call-clo"), sym("th")],
                                [sym("call"), "rt_w2p_wasm_call0", sym("th")]
                            ]
                        ]
                    ],
                    [
                        sym("$x9"),
                        [
                            sym("fobj"),
                            [sym("-"), [sym("val->i64"), sym("fut")], 5],
                            sym("ns"),
                            [sym("tc-load"), sym("nursery-start")],
                            sym("ne"),
                            [sym("tc-load"), sym("nursery-end")],
                            sym("os"),
                            [sym("tc-load"), sym("old-start")],
                            sym("oe"),
                            [sym("tc-load"), sym("old-end")]
                        ],
                        [
                            sym("$x11"),
                            [
                                sym("or"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("ns"), 0],
                                    [sym("u>="), sym("fobj"), sym("ns")],
                                    [sym("u<"), sym("fobj"), sym("ne")]
                                ],
                                [
                                    sym("and"),
                                    [sym("!="), sym("os"), 0],
                                    [sym("u>="), sym("fobj"), sym("os")],
                                    [sym("u<"), sym("fobj"), sym("oe")]
                                ]
                            ],
                            [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fobj"), 8], [sym("val->i64"), sym("rv")]],
                            [sym("$x45"), sym("fobj"), 16, 0]
                        ]
                    ],
                    [sym("ret"), sym("rv")]
                ]
            ]
        ]
    ], [sym("portable"), [sym("call-void"), "rt_w2p_fut_drain_dead", [sym("tc-load"), sym("base")]], [sym("let"), [[sym("w"), sym("i64"), [sym("val->i64"), sym("fut")]]], [
        sym("$x11"),
        [
            sym("or"),
            [sym("!="), [sym("and"), sym("w"), 7], 5],
            [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                176
            ]
        ],
        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_not_fut"]],
        [sym("ret"), [None]]
    ], [
        sym("let"),
        [
            [
                sym("st"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 16]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("st"), 0],
            [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]
        ],
        [
            sym("if"),
            [sym("=="), sym("st"), 2],
            [
                sym("let"),
                [[sym("av"), sym("ptr"), [sym("alloca"), 8]]],
                [
                    sym("store"),
                    sym("val"),
                    sym("av"),
                    0,
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]
                ],
                [sym("call-void"), "rt_b_error", 1, sym("av")],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("st"), 1],
            [
                sym("let*"),
                [
                    [sym("th"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]],
                    [sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task", sym("th"), 0, 0]],
                    [sym("fobj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5]]
                ],
                [
                    sym("$x12"),
                    [sym("call"), "rt_w2p_fut_can_cache", sym("fobj0"), 0],
                    [
                        sym("let"),
                        [[sym("flk"), sym("i64"), [sym("sym-addr"), "rt_pool_fut_lock"]]],
                        [sym("call-void"), "rt_spin_lock", sym("flk")],
                        [sym("call-void"), "rt_w2p_tc_lock_set", 32],
                        [
                            sym("let"),
                            [[sym("fobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 16], 1],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fobj"), 8], [sym("val->i64"), sym("rv")]],
                                    [sym("$x48"), sym("fobj"), 16, 0]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                        [sym("call-void"), "rt_spin_unlock", sym("flk")]
                    ]
                ],
                [sym("ret"), sym("rv")]
            ]
        ],
        [
            sym("$x8"),
            [sym("blk"), sym("st"), sym("bst"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0]],
            [
                sym("$x13"),
                sym("bst"),
                [
                    sym("progn"),
                    [
                        sym("$x11"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_sb_fut"]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0, 0, 1],
                        [
                            sym("if"),
                            sym("ok"),
                            [
                                sym("let"),
                                [[sym("saved_sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]], [sym("rv"), sym("val"), [None]]],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 56]], 0, 1],
                                [
                                    sym("if"),
                                    [sym("=="), sym("saved_sb"), 3],
                                    [
                                        sym("$x8"),
                                        [
                                            sym("tc"),
                                            [sym("tc-load"), sym("base")],
                                            sym("prev_blk"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696]], 0]
                                        ],
                                        [sym("$x45"), sym("blk"), 72, sym("prev_blk")],
                                        [sym("$x45"), [sym("+"), sym("tc"), 69696], 0, sym("blk")],
                                        [
                                            sym("set!"),
                                            sym("rv"),
                                            [sym("call"), "rt_w2p_exec_future_inline_try", sym("blk"), sym("prev_blk")]
                                        ]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("tc-store"), sym("sandbox"), 0],
                                        [sym("set!"), sym("rv"), [sym("call"), "rt_pool_exec_future", sym("blk")]],
                                        [sym("tc-store"), sym("sandbox"), sym("saved_sb")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0], 3],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("err_v"),
                                                sym("val"),
                                                [sym("call"), "rt_w2p_pool_dec_out", [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40], 1]
                                            ],
                                            [
                                                sym("emsg"),
                                                sym("val"),
                                                [sym("if"), [sym("=="), [sym("and"), [sym("val->i64"), sym("err_v")], 7], 2], sym("err_v"), [sym("call"), "rt_b_format_sexp", sym("err_v")]]
                                            ]
                                        ],
                                        [sym("call"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("emsg"), sym("blk"), 1],
                                        [
                                            sym("let"),
                                            [[sym("av"), sym("ptr"), [sym("alloca"), 8]]],
                                            [sym("store"), sym("val"), sym("av"), 0, sym("emsg")],
                                            [sym("call-void"), "rt_b_error", 1, sym("av")],
                                            [sym("ret"), [None]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("dv"),
                                            sym("val"),
                                            [
                                                sym("call"),
                                                "rt_w2p_pool_dec_out",
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40],
                                                1
                                            ]
                                        ]
                                    ],
                                    [sym("tailcall"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("dv"), sym("blk"), 0]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("while"),
                [sym("=="), 1, 1],
                [sym("set!"), sym("bst"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0]],
                [sym("if"), [sym("or"), [sym("=="), sym("bst"), 2], [sym("=="), sym("bst"), 3]], [sym("break")]],
                [
                    sym("$x11"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_sb_fut"]],
                    [sym("ret"), [None]]
                ],
                [sym("sys-void"), sym("futex"), sym("blk"), 128, sym("bst"), 0, 0, 0]
            ],
            [
                sym("$x9"),
                [sym("enc"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40]],
                [
                    sym("if"),
                    [sym("=="), sym("bst"), 2],
                    [
                        sym("let"),
                        [[sym("dv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1]]],
                        [sym("tailcall"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("dv"), sym("blk"), 0]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("err_msg"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1]],
                        [
                            sym("emsg"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), [sym("val->i64"), sym("err_msg")], 7], 2],
                                sym("err_msg"),
                                [sym("call"), "rt_b_format_sexp", sym("err_msg")]
                            ]
                        ]
                    ],
                    [sym("call"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("emsg"), sym("blk"), 1],
                    [
                        sym("let"),
                        [[sym("av"), sym("ptr"), [sym("alloca"), 8]]],
                        [sym("store"), sym("val"), sym("av"), 0, sym("emsg")],
                        [sym("call-void"), "rt_b_error", 1, sym("av")],
                        [sym("ret"), [None]]
                    ]
                ]
            ]
        ]
    ]]]]]]

# Compact Wave 2 parallel work-stealing pool routines (part 21).
# local
def xa_air_rt_w2p_pool_g_21():
    return xa_std_parse_lisp("(routine\"rt_w2p_wasm_arena_save\"((sbuf i64))-> nil(attrs noguard)(impl(wasm32($x11(== sbuf 0)(call-void\"rt_w2p_wasm_arena_unwind\"0)(ret))($x8(tc(tc-load base)d(tc-load arena-depth)cd(if(u> d 64)64 d))($x3(i64->ptr sbuf)0($x6(+ tc 70088)0)8 cd 16(tc-load arena-base)24(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))32(tc-load arena-epoch))(memcpy(i64->ptr(+ sbuf 40))(i64->ptr(+ tc 63424))(shl cd 5))(if(> cd 1)(memcpy(i64->ptr(+ sbuf 2088))(i64->ptr(+ tc 72192))(shl cd 3)))($x45(+ tc 70088)0 sbuf)(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store arena-epoch 0)(ret)))(portable(ret))))(routine\"rt_w2p_wasm_arena_restore\"((sbuf i64))-> nil(attrs noguard)(impl(wasm32($x8(tc(tc-load base)prev(load i64(i64->ptr sbuf)0)cd($x6 sbuf 8)abase($x6 sbuf 16)ep0($x6 sbuf 24)aep($x6 sbuf 32))($x45(+ tc 70088)0 prev)(memcpy(i64->ptr(+ tc 63424))(i64->ptr(+ sbuf 40))(shl cd 5))(if(> cd 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ sbuf 2088))(shl cd 3)))(tc-store arena-depth cd)(tc-store arena-epoch aep)($x13 cd(progn(tc-store arena-base 0)(ret)))(if(!=(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))ep0)($x9(ns(tc-load nursery-start)i 0)(while(< i cd)($x45(+(+ tc 63424)(shl i 5))0 ns)(set! i(+ i 1)))(tc-store arena-base ns))(tc-store arena-base abase))($x9(top(+(+ tc 63424)(shl(- cd 1)5)))($x45 top 16(or($x6 top 16)1)))(ret)))(portable(ret))))(routine\"rt_w2p_wasm_arena_unwind\"((limit_ssp i64))-> nil(attrs noguard)(impl(wasm32($x8(tc(tc-load base)node($x6(+ tc 70088)0))(while(and(!= node 0)(u< node limit_ssp))(call-void\"rt_w2p_wasm_arena_restore\"node)(set! node($x6(+ tc 70088)0)))(ret)))(portable(ret))))(routine\"rt_w2p_wasm_call0\"((th val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo th)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))(routine\"rt_w2p_wasm_call1\"((fn val)(a val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo fn a)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))(routine\"rt_w2p_wasm_call2\"((fn val)(a val)(b val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo fn a b)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))")

# Raw compact work-stealing pool routine group for w2_par_pool.
# local
def xa_air_rt_w2p_pool_raw():
    return append(
        xa_air_rt_w2p_pool_g_1(),
        append(
            xa_air_rt_w2p_pool_g_2(),
            append(
                xa_air_rt_w2p_pool_g_3(),
                append(
                    xa_air_rt_w2p_pool_g_4(),
                    append(
                        xa_air_rt_w2p_pool_g_5(),
                        append(
                            xa_air_rt_w2p_pool_g_6(),
                            append(
                                xa_air_rt_w2p_pool_g_7(),
                                append(
                                    xa_air_rt_w2p_pool_g_8(),
                                    append(
                                        xa_air_rt_w2p_pool_g_9(),
                                        append(
                                            xa_air_rt_w2p_pool_g_10(),
                                            append(
                                                xa_air_rt_w2p_pool_g_11(),
                                                append(
                                                    xa_air_rt_w2p_pool_g_12(),
                                                    append(
                                                        xa_air_rt_w2p_pool_g_13(),
                                                        append(
                                                            xa_air_rt_w2p_pool_g_14(),
                                                            append(
                                                                xa_air_rt_w2p_pool_g_15(),
                                                                append(
                                                                    xa_air_rt_w2p_pool_g_16(),
                                                                    append(
                                                                        xa_air_rt_w2p_pool_g_17(),
                                                                        append(
                                                                            xa_air_rt_w2p_pool_g_18(),
                                                                            append(xa_air_rt_w2p_pool_g_19(), append(xa_air_rt_w2p_pool_g_20(), xa_air_rt_w2p_pool_g_21()))
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Public export returning Wave 2 parallel work-stealing pool Alien-S v2 routines (eagerly expanded).
def xa_air_rt_w2p_pool_routines():
    return xa_air_rt_w1n_expand_list(xa_air_rt_w2p_pool_raw(), None, xa_air_rt_w1n_stmpl(), None)

# Lazy work-stealing pool routines expanded on demand only when reachable.
def xa_air_rt_w2p_pool_routines_lazy():
    return xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_pool_raw(), sym("w2p"), None, None)

