// [Alien pure view (rust) | 26 fns, 0 structs | 0 effectful]

/// Compact Wave 2 parallel work-stealing pool routines (part 1).
// local
fn xa_air_rt_w2p_pool_g_1() -> Val {
    xa_std_parse_lisp("(routine\"rt_w2p_in_jit_call_p\"nil i64(let((node i64(load i64(i64->ptr(+(tc-load base)400))0)))(while(!= node 0)(if(!=(load i64(i64->ptr(+ node 33554352))0)2)(ret 1))(set! node(load i64(i64->ptr(+ node 33554424))0)))(ret 0)))(routine\"rt_w2p_run_fresh_arena\"((th val)(direct i64))->(val)($x9(d(tc-load arena-depth))($x13 d(ret($x12 direct(call\"rt_w2p_call_clo_barrier\"th 0 0)(call-rt\"rt_b_xa_try\"th))))($x8(tc(tc-load base)cd(if(u> d 64)64 d)nb(shl cd 5)sbuf(ptr->i64(alloca 2560))abase(tc-load arena-base)aep(tc-load arena-epoch)ep0(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt)))(memcpy(i64->ptr sbuf)(i64->ptr(+ tc 63424))nb)(if(> cd 1)(memcpy(i64->ptr(+ sbuf 2048))(i64->ptr(+ tc 72192))(shl cd 3)))(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store arena-epoch 0)(let((res val($x12 direct(call\"rt_w2p_call_clo_barrier\"th 0 0)(call-rt\"rt_b_xa_try\"th))))(memcpy(i64->ptr(+ tc 63424))(i64->ptr sbuf)nb)(if(> cd 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ sbuf 2048))(shl cd 3)))(tc-store arena-depth cd)(tc-store arena-epoch aep)(if(!=(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))ep0)($x9(ns(tc-load nursery-start)i 0)(while(< i cd)($x45(+(+ tc 63424)(shl i 5))0 ns)(set! i(+ i 1)))(tc-store arena-base ns))(tc-store arena-base abase))($x9(top(+(+ tc 63424)(shl(- cd 1)5)))($x45 top 16(or($x6 top 16)1)))(ret res)))))(routine\"rt_w2p_try_fresh_arena\"((th val))->(val)(tailcall\"rt_w2p_run_fresh_arena\"th 0))(routine\"rt_w2p_task_fresh_arena\"((th val))->(val)($x16(==(tc-load sandbox)0)\"rt_w2p_run_fresh_arena\"th 1)(let*((res val(call\"rt_w2p_run_fresh_arena\"th 0))(rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24)))($x14(!=(call\"rt_w2p_is_ok_sym\"tag)0)payload)(call-void\"rt_fatal_str\"payload)(ret(nil))))(routine\"rt_w2p_task_vec_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(av val(load val sp 48)))(ret(call-rt\"rt_call_clo_vec\"fn av))))(routine\"rt_w2p_task_fresh_p\"nil i64(if(==(tc-load arena-depth)0)(ret 0))(let((sb i64(tc-load sandbox)))(ret(if(or(== sb 0)(== sb 3))1 0))))(routine\"rt_call_clo_task\"((clo val)($x7 argc argv_i))->(val)($x16(and(== argc 0)(!=(call\"rt_w2p_task_fresh_p\")0))\"rt_w2p_task_fresh_arena\"clo)(tailcall\"rt_w2p_call_clo_barrier\"clo argc argv_i))(routine\"rt_w2p_call_clo_barrier\"((clo val)($x7 argc argv_i))->(val)(let((saved_ct i64(tc-load catch-top)))($x13 saved_ct(ret(call-rt\"rt_call_clo\"clo argc argv_i)))($x8(tc(tc-load base)rec(+ saved_ct 32))(if(== rec(+ tc 63392))(set! rec(+ tc 66624))($x11(u>= rec(+ tc 69632))(call-void\"rt_err_catch_depth\")(ret(nil))))(let((rp ptr(i64->ptr rec)))($x3 rp 0 saved_ct 8(fp-get)16(ptr->i64(alloca 8))24(sym-addr\"rt_bad_ret\"))(tc-store catch-top rec)(let((res val(call-rt\"rt_call_clo\"clo argc argv_i)))(tc-store catch-top saved_ct)(ret res))))))(routine\"rt_call_clo_task_vec\"((clo val)(args_vec val))->(val)(if(!=(call\"rt_w2p_task_fresh_p\")0)(let((th val(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_task_vec_entry\")0 2(nil))))($x50(-(val->i64 th)4)40 clo)($x50(-(val->i64 th)4)48 args_vec)(tailcall\"rt_w2p_task_fresh_arena\"th)))(let((saved_ct i64(tc-load catch-top)))($x13 saved_ct(ret(call-rt\"rt_call_clo_vec\"clo args_vec)))($x8(tc(tc-load base)rec(+ saved_ct 32))(if(== rec(+ tc 63392))(set! rec(+ tc 66624))($x11(u>= rec(+ tc 69632))(call-void\"rt_err_catch_depth\")(ret(nil))))(let((rp ptr(i64->ptr rec)))($x3 rp 0 saved_ct 8(fp-get)16(ptr->i64(alloca 8))24(sym-addr\"rt_bad_ret\"))(tc-store catch-top rec)(let((res val(call-rt\"rt_call_clo_vec\"clo args_vec)))(tc-store catch-top saved_ct)(ret res))))))(routine\"rt_w2p_apply1_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(arg val(load val sp 48)))(ret(call-clo fn arg))))")
}

/// Compact Wave 2 parallel work-stealing pool routines (part 2).
// local
fn xa_air_rt_w2p_pool_g_2() -> Val {
    xa_std_parse_lisp("(routine\"rt_w2p_actor_reclaim_heap\"((tc i64))-> nil(attrs noguard)(call-void\"rt_w2p_pool_reset_scratch\")(tc-store is-major 0)(if(==($x6(+ tc 69632)0)0)($x9(os(tc-load old-start)oe(tc-load old-end)alt_s(tc-load old-alt-start)alt_e(tc-load old-alt-end)rb(tc-load remset-buf)rc(tc-load remset-cap)ns(tc-load nursery-start)ne(tc-load nursery-end))(if(and(!= os 0)(u> oe os))(sys-void munmap os(- oe os)))(tc-store old-start 0)(tc-store old-end 0)(tc-store old-bump 0)(if(and(!= alt_s 0)(!= alt_s os)(!= alt_s ns)(u> alt_e alt_s))(sys-void munmap alt_s(- alt_e alt_s)))(tc-store old-alt-start 0)(tc-store old-alt-end 0)(if(and(!= rb 0)(> rc 0))(sys-void munmap rb(shl rc 3)))(tc-store remset-buf 0)(tc-store remset-count 0)(tc-store remset-cap 0)(if(and(!= ns 0)(u> ne ns)(u>(- ne ns)65536))($x9(nend(+ ns 65536))(sys-void munmap nend(- ne nend))(tc-store nursery-end nend)(tc-store nursery-size 65536)(hl-set nend)))(tc-store semi-size 65536))))")
}

/// Compact Wave 2 parallel work-stealing pool routines (part 3).
// local
fn xa_air_rt_w2p_pool_g_3() -> Val {
    xa_std_parse_lisp("(routine\"rt_w2p_actor_catch\"((msg val))-> nil(attrs noguard noreturn)(let*(($x2 tc(tc-load base)act(load i64(i64->ptr(+ tc 264))0)sv($x12 act($x6 act 96)0))(cur_msg val msg))($x45(+ tc 63392)0 0)($x45(+ tc 504)0 0)($x11(== sv 0)(call-void\"rt_write_cstr\"2(data\"rt_d_err_pfx\"))(call-void\"rt_write_cstr\"2 cur_msg)(call-void\"rt_write_cstr\"2(data\"rt_d_nl\"))(sys-void exit_group 1)(ret))($x45(+ tc 344)0(load i64(i64->ptr sv)0))($x45(+ tc 352)0(load i64(i64->ptr sv)8))($x45(+ tc 360)0(load i64(i64->ptr sv)16))($x45(+ tc 376)0(load i64(i64->ptr sv)24))($x45(+ tc 384)0(load i64(i64->ptr sv)32))($x45(+ tc 392)0(load i64(i64->ptr sv)40))(while(!=($x6(+ tc 69632)0)0)(call-void\"rt_sb_unlock_locks\"cur_msg)($x8(sb_ptr($x6(+ tc 69632)0)is_n($x6 sb_ptr 2376)in_sblim(tc-load sb-stack-limit)out_sblim($x6 sb_ptr 216)mw(val->i64 cur_msg)mobj(and mw -8)ns0(tc-load nursery-start)ne0(tc-load nursery-end)os0(tc-load old-start)oe0(tc-load old-end))($x11(and(!= in_sblim 0)(!= in_sblim out_sblim))(tc-store sb-stack-limit 0)(sys-void munmap(- in_sblim 131072)16777216))($x15(or(and(!= ns0 0)(u>= mobj ns0)(u< mobj ne0))(and(!= os0 0)(u>= mobj os0)(u< mobj oe0)))cur_msg(data\"rt_d_msg_user\"))($x13 is_n($x9(j0(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_job\"))0))($x12 j0(let(($x2 jn($x6 j0 8)nw(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0))(done_p ptr(i64->ptr(sym-addr\"rt_pool_l0_done\"))))(xchg i64(i64->ptr j0)16 jn)(while(== 1 1)($x9(d(load-acq i64 done_p 0))(if(u>= d nw)(break))(sys-void futex(sym-addr\"rt_pool_l0_done\")128 d 0 0 0)))($x48(sym-addr\"rt_pool_l0_job\")0 0)($x9(out_a($x6 j0 40)mbytes($x6 j0 48)k 0)($x12 out_a(while(< k jn)($x9(e(loadx i64(i64->ptr out_a)k 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8))))(set! k(+ k 1))))($x12 mbytes(sys-void munmap j0 mbytes))))))($x9(j1(xchg i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0 0))($x12 j1(xchg i64(i64->ptr j1)16($x6 j1 8)))(while(== 1 1)($x9(h(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0))(if(== h 0)(break))(sys-void futex(sym-addr\"rt_pool_l1_helpers\")128 h 0 0 0)))($x12 j1($x9(jn1($x6 j1 8)out_a($x6 j1 40)k 0)($x12 out_a(while(< k jn1)($x9(e(loadx i64(i64->ptr out_a)k 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8))))(set! k(+ k 1))))))))(call-void\"rt_w2p_pool_exit_steal\"sb_ptr)))(call-void\"rt_sb_unlock_locks\"cur_msg)(while(== 1 1)(let((node i64(load i64(i64->ptr(+ tc 400))0)))(if(== node 0)(break))($x45(+ tc 400)0(load i64(i64->ptr(+ node 33554424))0))(sys-void munmap node 33554432)))($x45(+ tc 280)0 0)($x45(+ tc 288)0 0)($x45(+ tc 296)0 0)($x45(+ tc 304)0 0)($x45(+ tc 480)0 0)($x45(+ tc 488)0 0)(let((sblim i64(tc-load sb-stack-limit)))(if(!= sblim 0)(progn(tc-store sb-stack-limit 0)(sys-void munmap(- sblim 131072)16777216))))(call-void\"rt_w2p_actor_reclaim_heap\"tc)(call-void\"rt_sb_longjmp\"(nil))(ret)))")
}

/// Compact Wave 2 parallel work-stealing pool routines (part 4).
// local
fn xa_air_rt_w2p_pool_g_4() -> Val {
    xa_std_parse_lisp("(routine\"rt_w2p_apply_list_entry\"nil ->(val)(let*(($x2 tc0(tc-load base)act(load i64(i64->ptr(+ tc0 264))0))(sv ptr(alloca 48)))($x3 sv 0($x6(+ tc0 344)0)8($x6(+ tc0 352)0)16($x6(+ tc0 360)0)24($x6(+ tc0 376)0)32($x6(+ tc0 384)0)40($x6(+ tc0 392)0))($x45 act 96(ptr->i64 sv))($x45(+ tc0 63392)0(sym-addr\"rt_w2p_actor_catch\"))(tc-store sandbox 0)(let*((fn val(load val(i64->ptr act)80))(amsg i64(load i64(i64->ptr act)88)))($x50 act 80(nil))(let((args val(nil)))(if(!= amsg 0)(let-mv((dec val)(ok i64))(call\"rt_wire_decode\"amsg)($x45 act 88 0)(call-void\"rt_w2p_msg_free\"amsg)(if(!= ok 0)(set! args dec))))(let((_ign val(call-rt\"rt_apply_list\"fn args)))($x8(tc1(tc-load base)act1($x6(+ tc1 264)0))($x45(+ tc1 63392)0 0)($x12 act1($x45 act1 96 0))(call-void\"rt_w2p_actor_reclaim_heap\"tc1))(ret(nil)))))))(routine\"rt_w2p_pmap_chunk_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(v val(load val sp 48))($x2 lo(sar(val->i64(load val sp 56))3)hi(sar(val->i64(load val sp 64))3)cnt(- hi lo))(out val(call\"rt_w2p_alloc_vec_nil\"cnt))(i i64 0))(while(< i cnt)(let*((el val(loadx val(i64->ptr(-(val->i64 v)5))(+ lo i)8 16))(res val(call-clo fn el))($x2 oobj(-(val->i64 out)5)ns(tc-load nursery-start)ne(tc-load nursery-end)))(if(and(u>= oobj ns)(u< oobj ne))(storex val(i64->ptr oobj)i 8 16 res)(call-void\"rt_rem_slot\"(+ oobj(+ 16(shl i 3)))(val->i64 res))))(set! i(+ i 1)))(ret out)))(routine\"rt_w2p_coll_elem\"((coll val)(idx i64))->(val)(let*(($x2 w(val->i64 coll)sub(and(load i64(i64->ptr(- w 5))0)248))(iv val(fix-word(shl idx 3))))($x14(== sub 104)(loadx val(i64->ptr(- w 5))idx 8 16))($x14(== sub 136)(call\"rt_b_i64_vec_ref\"coll iv))($x14(== sub 56)(call\"rt_b_f64_vec_ref\"coll iv))($x14(== sub 88)(call\"rt_b_f32_vec_ref\"coll iv))($x14(== sub 184)(call\"rt_b_i32_vec_ref\"coll iv))(ret(call\"rt_b_u8_vec_ref\"coll iv))))(routine\"rt_w2p_pfold_chunk_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(map_fn val(load val sp 40))(comb val(load val sp 48))(acc val(load val sp 56))(xs val(load val sp 64))($x2 lo(sar(val->i64(load val sp 72))3)hi(sar(val->i64(load val sp 80))3)sub($x42(val->i64 xs))i lo))($x11(and(== sub 104)(==($x6(-(val->i64 comb)4)8)(sym-addr\"rt_b_add\")))(while(< i hi)(let*((el val(loadx val(i64->ptr(-(val->i64 xs)5))i 8 16))(mv val(call-clo map_fn el))($x2 aw(val->i64 acc)mw(val->i64 mv)))($x13(and(or aw mw)7)(let-mv((sw i64)(ov b1))(add-ovf aw mw)(if ov($x10 acc(call-clo comb acc mv)acc(i64->val sw))))(set! acc(call-clo comb acc mv))))(set! i(+ i 1)))(ret acc))(if(== sub 104)(while(< i hi)(let*((el val(loadx val(i64->ptr(-(val->i64 xs)5))i 8 16))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 136)(while(< i hi)(let*((raw i64(loadx i64(i64->ptr(-(val->i64 xs)5))i 8 16))(el val(if(==(sar(shl raw 3)3)raw)(fix-word(shl raw 3))(call\"rt_i64_to_val\"raw)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 248)(while(< i hi)(let*((el val(fix-word(shl($x5(i64->ptr(+(-(val->i64 xs)5)16))i)3)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 184)(while(< i hi)(let*((el val(fix-word(shl(sext i64(loadx i32(i64->ptr(-(val->i64 xs)5))i 4 16))3)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(while(< i hi)(let*((el val(call\"rt_w2p_coll_elem\"xs i))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))))))(ret acc)))(routine\"rt_w2p_alloc_vec_nil\"((n i64))->(val)(if(or(< n 0)(> n 33554432))(progn(call-void\"rt_prim_oob\")(ret(nil))))(let*((totb i64(+ 16(* n 8)))(p i64(call\"rt_alloc\"totb))(pp ptr(i64->ptr p))(i i64 0))(store i64 pp 0(or(shl totb 8)104))(store i64 pp 8 n)(while(< i n)(storex val pp i 8 16(nil))(set! i(+ i 1)))(ret(i64->val(or p 5)))))")
}

/// Compact Wave 2 parallel work-stealing pool routines (part 5).
// local
fn xa_air_rt_w2p_pool_g_5() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_count_allowed_cpus",
            None,
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("fd"),
                    vec![
                        sym("sys"),
                        sym("openat"),
                        -100,
                        vec![sym("val->i64"), vec![sym("data"), "rt_d_w2p_thread_status"]],
                        0,
                        0
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 4096]],
                        vec![
                            sym("$x2"),
                            sym("nr"),
                            vec![sym("sys"), sym("read"), sym("fd"), vec![sym("ptr->i64"), sym("buf")], 4096],
                            sym("i"),
                            0
                        ]
                    ],
                    vec![sym("sys-void"), sym("close"), sym("fd")],
                    vec![
                        sym("while"),
                        vec![sym("<="), vec![sym("+"), sym("i"), 13], sym("nr")],
                        vec![
                            sym("let"),
                            vec![vec![sym("p"), sym("ptr"), vec![sym("ptr+"), sym("buf"), sym("i")]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("p"), 0], 7812726516167831619],
                                    vec![
                                        sym("=="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 8]],
                                        1684371311
                                    ],
                                    vec![sym("=="), vec![sym("$x5"), sym("p"), 12], 58]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("cnt"), sym("i64"), 0]],
                                    vec![sym("$x23"), sym("i"), 13],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("i"), sym("nr")],
                                        vec![
                                            sym("$x8"),
                                            vec![sym("c"), vec![sym("$x5"), sym("buf"), sym("i")], sym("lc"), vec![sym("or"), sym("c"), 32]],
                                            vec![sym("if"), vec![sym("=="), sym("c"), 10], vec![sym("ret"), sym("cnt")]],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym(">="), sym("c"), 48], vec![sym("<="), sym("c"), 57]],
                                                vec![sym("$x23"), sym("cnt"), vec![sym("popcnt"), vec![sym("-"), sym("c"), 48]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym(">="), sym("lc"), 97], vec![sym("<="), sym("lc"), 102]],
                                                    vec![sym("$x23"), sym("cnt"), vec![sym("popcnt"), vec![sym("-"), sym("lc"), 87]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("c"), 44],
                                                            vec![sym("!="), sym("c"), 9],
                                                            vec![sym("!="), sym("c"), 32]
                                                        ],
                                                        vec![sym("ret"), 0]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                        ]
                                    ],
                                    vec![sym("ret"), 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![
                                sym("and"),
                                vec![sym("<"), sym("i"), sym("nr")],
                                vec![sym("!="), vec![sym("$x5"), sym("buf"), sym("i")], 10]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_count_online_cpus",
            None,
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("fd"),
                    vec![
                        sym("sys"),
                        sym("openat"),
                        -100,
                        vec![sym("val->i64"), vec![sym("data"), "rt_d_w2p_cpu_online"]],
                        0,
                        0
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), 4]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 128]],
                        vec![
                            sym("nr"),
                            sym("i64"),
                            vec![sym("sys"), sym("read"), sym("fd"), vec![sym("ptr->i64"), sym("buf")], 127]
                        ]
                    ],
                    vec![sym("sys-void"), sym("close"), sym("fd")],
                    vec![sym("if"), vec![sym("<="), sym("nr"), 0], vec![sym("ret"), 4]],
                    vec![
                        sym("$x9"),
                        vec![sym("cnt"), 0, sym("i"), 0],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("nr")],
                            vec![
                                sym("$x9"),
                                vec![sym("c"), vec![sym("$x5"), sym("buf"), sym("i")]],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym(">="), sym("c"), 48], vec![sym("<="), sym("c"), 57]],
                                    vec![
                                        sym("$x9"),
                                        vec![sym("a"), 0],
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("and"),
                                                vec![sym("<"), sym("i"), sym("nr")],
                                                vec![sym(">="), vec![sym("$x5"), sym("buf"), sym("i")], 48],
                                                vec![sym("<="), vec![sym("$x5"), sym("buf"), sym("i")], 57]
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("a"),
                                                vec![sym("$x22"), sym("a"), 10, vec![sym("-"), vec![sym("$x5"), sym("buf"), sym("i")], 48]]
                                            ],
                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("<"), sym("i"), sym("nr")],
                                                vec![sym("=="), vec![sym("$x5"), sym("buf"), sym("i")], 45]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("b"), sym("i64"), 0]],
                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                                vec![
                                                    sym("while"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("<"), sym("i"), sym("nr")],
                                                        vec![sym(">="), vec![sym("$x5"), sym("buf"), sym("i")], 48],
                                                        vec![sym("<="), vec![sym("$x5"), sym("buf"), sym("i")], 57]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("b"),
                                                        vec![sym("$x22"), sym("b"), 10, vec![sym("-"), vec![sym("$x5"), sym("buf"), sym("i")], 48]]
                                                    ],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ],
                                                vec![
                                                    sym("$x15"),
                                                    vec![sym(">="), sym("b"), sym("a")],
                                                    sym("cnt"),
                                                    vec![sym("+"), sym("cnt"), vec![sym("+"), vec![sym("-"), sym("b"), sym("a")], 1]]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("if"), vec![sym(">"), sym("cnt"), 0], sym("cnt"), 4]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_env_max_workers",
            None,
            sym("i64"),
            vec![
                sym("let-mv"),
                vec![vec![sym("vp"), sym("i64")], vec![sym("vl"), sym("i64")]],
                vec![
                    sym("call"),
                    "rt_w2p_env_get",
                    vec![sym("val->i64"), vec![sym("data"), "rt_d_w2p_env_max_workers"]],
                    23
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("vp"), 0], vec![sym("=="), sym("vl"), 0]],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("acc"), 0, sym("i"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("vl")],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("ch"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("vp")], sym("i")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<"), sym("ch"), 48], vec![sym(">"), sym("ch"), 57]],
                                vec![sym("ret"), 1]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("d"), vec![sym("-"), sym("ch"), 48]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("u>"), sym("acc"), 922337203685477580],
                                        vec![sym("and"), vec![sym("=="), sym("acc"), 922337203685477580], vec![sym(">"), sym("d"), 7]]
                                    ],
                                    vec![sym("ret"), 1]
                                ],
                                vec![sym("set!"), sym("acc"), vec![sym("+"), vec![sym("*"), sym("acc"), 10], sym("d")]]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("acc"), 0], vec![sym("ret"), 1]],
                    vec![sym("ret"), vec![sym("if"), vec![sym(">"), sym("acc"), 1024], 1024, sym("acc")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_worker_count",
            None,
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("ncpu0"),
                    vec![sym("call"), "rt_w2p_count_allowed_cpus"],
                    sym("ncpu"),
                    vec![
                        sym("if"),
                        vec![sym("<="), sym("ncpu0"), 0],
                        vec![sym("call"), "rt_w2p_count_online_cpus"],
                        sym("ncpu0")
                    ],
                    sym("base"),
                    vec![sym("call"), "rt_w2p_pool_cap_of", sym("ncpu")],
                    sym("env_tot"),
                    vec![sym("call"), "rt_w2p_env_max_workers"]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("env_tot"), 1],
                    vec![
                        sym("$x9"),
                        vec![sym("ecap"), vec![sym("-"), sym("env_tot"), 1]],
                        vec![
                            sym("ret"),
                            vec![sym("if"), vec![sym("<"), sym("ecap"), sym("base")], sym("ecap"), sym("base")]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("base")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_nursery_sz",
            None,
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x8"),
                vec![
                    sym("semi"),
                    vec![sym("call"), "rt_w2p_semi_sz"],
                    sym("wsz"),
                    vec![sym("if"), vec![sym("u>"), sym("semi"), 16777216], 16777216, sym("semi")]
                ],
                vec![sym("if"), vec![sym("u<"), sym("semi"), 16777216], vec![sym("ret"), sym("wsz"), 34]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_opt_sbworker"]], 0],
                            0
                        ],
                        vec![sym("!="), vec![sym("call"), "rt_w1s_rlim_ge2", -1], 0]
                    ],
                    vec![sym("ret"), sym("wsz"), 16418]
                ],
                vec![sym("ret"), sym("wsz"), 34]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_alloc_scratch",
            None,
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("sc"), vec![sym("call"), "rt_perm_alloc", 2688]],
                vec![sym("if"), vec![sym("=="), sym("sc"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("ssz0"), sym("i64")], vec![sym("mfl0"), sym("i64")]],
                    vec![sym("call"), "rt_w2p_pool_nursery_sz"],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("ssz"),
                            sym("ssz0"),
                            sym("mfl"),
                            sym("mfl0"),
                            sym("ns"),
                            vec![sym("sys"), sym("mmap"), 0, sym("ssz"), 3, sym("mfl"), -1, 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![
                                sym("and"),
                                vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                                vec![sym("!="), sym("mfl"), 34]
                            ],
                            vec![
                                sym("$x10"),
                                sym("ssz"),
                                16777216,
                                sym("mfl"),
                                34,
                                sym("ns"),
                                vec![sym("sys"), sym("mmap"), 0, sym("ssz"), 3, 34, -1, 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("mfl"), 16418],
                            vec![sym("call-void"), "rt_w1s_thp_hint", sym("ns"), sym("ssz"), 0]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("os"), 0, sym("oe"), 0],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("mfl"), 16418],
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("osz"),
                                        vec![sym("shl"), sym("ssz"), 1],
                                        sym("om"),
                                        vec![sym("sys"), sym("mmap"), 0, sym("osz"), 3, 16418, -1, 0]
                                    ],
                                    vec![
                                        sym("$x11"),
                                        vec![sym("and"), vec![sym(">"), sym("om"), 0], vec![sym("u<="), sym("om"), -4096]],
                                        vec![sym("$x10"), sym("os"), sym("om"), sym("oe"), vec![sym("+"), sym("om"), sym("osz")]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("sc")]]],
                                vec![
                                    sym("$x3"),
                                    sym("sp"),
                                    0,
                                    sym("ns"),
                                    8,
                                    vec![sym("+"), sym("ns"), sym("ssz")],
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
                                    vec![sym("+"), sym("sc"), 80]
                                ],
                                vec![sym("$x45"), vec![sym("+"), sym("sc"), 2128], 0, 0],
                                vec![sym("$x45"), vec![sym("+"), sym("sc"), 2136], 0, 0],
                                vec![sym("$x45"), vec![sym("+"), sym("sc"), 2144], 0, 0],
                                vec![sym("$x45"), vec![sym("+"), sym("sc"), 2152], 0, 0],
                                vec![sym("$x45"), vec![sym("+"), sym("sc"), 2672], 0, 0],
                                vec![sym("$x45"), vec![sym("+"), sym("sc"), 2680], 0, 0],
                                vec![sym("ret"), sym("sc")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 6).
// local
fn xa_air_rt_w2p_pool_g_6() -> Val {
    xa_std_parse_lisp("(routine\"rt_w2p_pool_reset_scratch\"nil -> nil(attrs noguard)(let*((tc i64(tc-load base))(sc ptr(i64->ptr(+ tc 69648))))($x12(load i64 sc 0)(call-void\"rt_w2p_sbin_release_all\"0)(progn($x3 sc 56 0 64 0)($x45(+ tc 69992)0 0)))($x12(load i64 sc 72)(progn(call-void\"rt_w1s_fut_weak_release_all\"tc 0)(call-void\"rt_w2p_fut_drain_dead\"tc)))($x3 sc 104 0 112 0 120 0 128 0 136 0 144 0)($x45(+ tc 73768)0 0))($x9(ns(tc-load nursery-start)ne(tc-load nursery-end)os(tc-load old-start))(hp-set ns)(hl-set ne)(tc-store old-bump os)(tc-store gc-bytes-live 0)(tc-store remset-count 0)(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store mv-count 0)(tc-store mv-marker 0)(tc-store catch-top 0)(tc-store mv-roots 0(nil))(tc-store mv-roots 1(nil))(tc-store mv-roots 2(nil))(tc-store mv-roots 3(nil))(tc-store root-stash(nil))))")
}

/// Compact Wave 2 parallel work-stealing pool routines (sub-part 7.1).
// local
fn xa_air_rt_w2p_pool_g_7_s1() -> Val {
    xa_std_parse_lisp("let((sb ptr(i64->ptr save_buf)))($x3 sb 0(hp-get)8(hl-get)16(tc-load nursery-start)24(tc-load nursery-end)32(tc-load nursery-size)40(tc-load old-start)48(tc-load old-end)56(tc-load old-bump)64(tc-load old-alt-start)72(tc-load old-alt-end)80(tc-load semi-size)88(tc-load remset-buf)96(tc-load remset-count)104(tc-load remset-cap)112(tc-load arena-base)120(tc-load arena-depth)128(tc-load non-main))(store val sb 136(tc-load mv-roots 0))(store val sb 144(tc-load mv-roots 1))(store val sb 152(tc-load mv-roots 2))(store val sb 160(tc-load mv-roots 3))(store val sb 168(tc-load root-stash))($x3 sb 176(tc-load catch-top)184(tc-load mv-count)192(tc-load mv-marker)200 sc 208(tc-load sandbox)216(tc-load sb-stack-limit)224($x6(+ tc 69632)0)232(load i64(i64->ptr(+ tc 432))0)240(load i64(i64->ptr(+ tc 69648))0)248(load i64(i64->ptr(+ tc 69696))0)2304(load i64(i64->ptr(+ tc 69704))0)2312(load i64(i64->ptr(+ tc 69712))0)2320(load i64(i64->ptr(+ tc 69720))0)2328(load i64(i64->ptr(+ tc 69752))0)2336(load i64(i64->ptr(+ tc 69760))0)2344(load i64(i64->ptr(+ tc 69768))0)2352(load i64(i64->ptr(+ tc 69776))0)2360(load i64(i64->ptr(+ tc 69784))0)2368(load i64(i64->ptr(+ tc 69792))0)2376 is_nest 2384(tc-load arena-epoch)2904(load i64(i64->ptr(+ tc 73768))0))(progn($x3 sb 2936(tc-load gc-bytes-live)2944($x6(+ tc 69992)0)))(impl(apple($x3 sb 2912(load i64(i64->ptr(+ tc 73776))0)2920(load i64(i64->ptr(+ tc 73784))0)2928(load i64(i64->ptr(+ tc 73792))0))))(let((ad i64(tc-load arena-depth)))(if(> ad 0)($x9(cad(if(> ad 64)64 ad))(memcpy(i64->ptr(+ save_buf 256))(i64->ptr(+ tc 63424))(shl cad 5))(if(> cad 1)(memcpy(i64->ptr(+ save_buf 2392))(i64->ptr(+ tc 72192))(shl cad 3))))))(let((scp ptr(i64->ptr sc)))(hp-set(load i64 scp 0))(hl-set(load i64 scp 8))(tc-store nursery-start(load i64 scp 0))(tc-store nursery-end(load i64 scp 8))(tc-store nursery-size(load i64 scp 16))(tc-store old-start(load i64 scp 24))(tc-store old-end(load i64 scp 32))(tc-store old-bump(load i64 scp 40))(tc-store old-alt-start 0)(tc-store old-alt-end 0)(tc-store remset-buf(load i64 scp 48))(tc-store remset-count 0)(tc-store remset-cap(load i64 scp 56))(tc-store semi-size(load i64 scp 64))(tc-store arena-base 0)(tc-store arena-depth 0)(tc-store arena-epoch 0)(tc-store non-main 2)(tc-store sandbox 0)($x45(+ tc 69632)0 save_buf)($x45(+ tc 432)0 0)($x45(+ tc 69648)0 0)($x45(+ tc 69696)0 0)($x45(+ tc 69704)0 0)($x45(+ tc 69712)0 0)(progn($x45(+ tc 69992)0 0)(tc-store gc-bytes-live 0))($x45(+ tc 69720)0 0)($x45(+ tc 69752)0 0)($x45(+ tc 69760)0 0)($x45(+ tc 69768)0 0)($x45(+ tc 69776)0 0)($x45(+ tc 69784)0 0)($x45(+ tc 69792)0 0)($x45(+ tc 73768)0 0)(impl(apple($x45(+ tc 73776)0 0)($x45(+ tc 73784)0 0)($x45(+ tc 73792)0 0)))(tc-store catch-top 0)(tc-store mv-count 0)(tc-store mv-marker 0)(tc-store mv-roots 0(nil))(tc-store mv-roots 1(nil))(tc-store mv-roots 2(nil))(tc-store mv-roots 3(nil))(tc-store root-stash(nil)))")
}

/// Compact Wave 2 parallel work-stealing pool routines (part 7).
// local
fn xa_air_rt_w2p_pool_g_7() -> Val {
    vec![
        append(
            vec![
                sym("routine"),
                "rt_w2p_pool_enter_steal",
                vec![vec![sym("$x7"), sym("save_buf"), sym("is_nest")]],
                sym("->"),
                None
            ],
            vec![
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("$x9"),
                    vec![sym("sc"), 0, sym("tc"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("$x13"),
                        sym("is_nest"),
                        vec![
                            sym("$x9"),
                            vec![
                                sym("sc0"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]],
                                    0
                                ]
                            ],
                            vec![sym("set!"), sym("sc"), sym("sc0")],
                            vec![
                                sym("$x11"),
                                vec![sym("=="), sym("sc"), 0],
                                vec![sym("set!"), sym("sc"), vec![sym("call"), "rt_w2p_pool_alloc_scratch"]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sc"), 0],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]]
                                ],
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]],
                                    0,
                                    sym("sc")
                                ]
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("sc"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69640]], 0]
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("=="), sym("sc"), 0],
                                vec![sym("set!"), sym("sc"), vec![sym("call"), "rt_w2p_pool_alloc_scratch"]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sc"), 0],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69640]],
                                    0,
                                    sym("sc")
                                ]
                            ]
                        ]
                    ],
                    xa_air_rt_w2p_pool_g_7_s1()
                ]
            ]
        )
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 8).
// local
fn xa_air_rt_w2p_pool_g_8() -> Val {
    xa_std_parse_lisp("(routine\"rt_w2p_pool_exit_steal\"((save_buf i64))-> nil(attrs noguard)(let*((sb ptr(i64->ptr save_buf))(sc i64(load i64 sb 200))(scp ptr(i64->ptr sc))(tc i64(tc-load base)))(if(!=(load i64(i64->ptr(+ tc 69648))0)0)(call-void\"rt_w2p_sbin_release_all\"1)(progn($x45(+ tc 69704)0 0)($x45(+ tc 69712)0 0)($x45(+ tc 69992)0 0)))($x11(!=(load i64(i64->ptr(+ tc 69720))0)0)(call-void\"rt_w1s_fut_weak_release_all\"tc 0)(call-void\"rt_w2p_fut_drain_dead\"tc)(call-void\"rt_w1s_fut_weak_unmap_tab\"tc))($x3 scp 0(tc-load nursery-start)8(tc-load nursery-end)16(tc-load nursery-size)24(tc-load old-start)32(tc-load old-end)40(tc-load old-start)48(tc-load remset-buf)56(tc-load remset-cap)64(tc-load semi-size))($x9(sa(tc-load old-alt-start)se(tc-load old-alt-end))(if(and(!= sa 0)(u> se sa)(!= sa(tc-load nursery-start))(!= sa(tc-load old-start)))(sys-void munmap sa(- se sa))))(hp-set(load i64 sb 0))(hl-set(load i64 sb 8))(tc-store nursery-start(load i64 sb 16))(tc-store nursery-end(load i64 sb 24))(tc-store nursery-size(load i64 sb 32))(tc-store old-start(load i64 sb 40))(tc-store old-end(load i64 sb 48))(tc-store old-bump(load i64 sb 56))(tc-store old-alt-start(load i64 sb 64))(tc-store old-alt-end(load i64 sb 72))(tc-store semi-size(load i64 sb 80))(tc-store remset-buf(load i64 sb 88))(tc-store remset-count(load i64 sb 96))(tc-store remset-cap(load i64 sb 104))(tc-store arena-base(load i64 sb 112))(tc-store arena-epoch(load i64 sb 2384))($x9(ad(load i64 sb 120))(tc-store arena-depth ad)(if(> ad 0)($x9(cad(if(> ad 64)64 ad))(memcpy(i64->ptr(+ tc 63424))(i64->ptr(+ save_buf 256))(shl cad 5))(if(> cad 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ save_buf 2392))(shl cad 3))))))(tc-store non-main(load i64 sb 128))(tc-store mv-roots 0(load val sb 136))(tc-store mv-roots 1(load val sb 144))(tc-store mv-roots 2(load val sb 152))(tc-store mv-roots 3(load val sb 160))(tc-store root-stash(load val sb 168))(tc-store catch-top(load i64 sb 176))(tc-store mv-count(load i64 sb 184))(tc-store mv-marker(load i64 sb 192))(tc-store sandbox(load i64 sb 208))(tc-store sb-stack-limit(load i64 sb 216))($x45(+ tc 69632)0(load i64 sb 224))($x45(+ tc 432)0(load i64 sb 232))($x45(+ tc 69648)0(load i64 sb 240))($x45(+ tc 69696)0(load i64 sb 248))($x45(+ tc 69704)0(load i64 sb 2304))($x45(+ tc 69712)0(load i64 sb 2312))($x45(+ tc 69720)0(load i64 sb 2320))($x45(+ tc 69752)0(load i64 sb 2328))($x45(+ tc 69760)0(load i64 sb 2336))($x45(+ tc 69768)0(load i64 sb 2344))($x45(+ tc 69776)0(load i64 sb 2352))($x45(+ tc 69784)0(load i64 sb 2360))($x45(+ tc 69792)0(load i64 sb 2368))($x45(+ tc 73768)0(load i64 sb 2904))(progn(tc-store gc-bytes-live(load i64 sb 2936))($x45(+ tc 69992)0(load i64 sb 2944)))(impl(apple($x45(+ tc 73776)0(load i64 sb 2912))($x45(+ tc 73784)0(load i64 sb 2920))($x45(+ tc 73792)0(load i64 sb 2928))))))(routine\"rt_w2p_pool_enc_out\"((v val))->(i64)(let((w i64(val->i64 v)))(if(or(==(and w 7)0)(== w 7))(ret w))(let-mv((m i64)(st i64))(call\"rt_w2p_xfer_pack\"v)(if(== m 0)(call-void\"rt_w2p_xfer_raise\"st))(ret(or m 1)))))(routine\"rt_w2p_pool_dec_out\"(($x7 enc keep))->(val)($x14(or(==(and enc 7)0)(== enc 7))(i64->val enc))(let*((msg i64(and enc -8))(v val(call\"rt_w2p_xfer_unpack\"msg)))($x13 keep(call-void\"rt_w2p_msg_free\"msg))(ret v)))")
}

/// Compact Wave 2 parallel work-stealing pool routines (part 9).
// local
fn xa_air_rt_w2p_pool_g_9() -> Val {
    xa_std_parse_lisp("(routine\"rt_w2p_pool_check_traps\"(($x7 out_arr n free_job job lock_addr))-> nil($x9(i 0 found -1)(while(< i n)($x9(e(load-acq i64(i64->ptr(+ out_arr(shl i 3)))0))($x11(==(and e 7)3)(set! found i)(break)))(set! i(+ i 1)))(if(< found 0)(ret))($x9(err_enc(loadx i64(i64->ptr out_arr)found 8 0)j 0)(while(< j n)(if(!= j found)($x9(e(loadx i64(i64->ptr out_arr)j 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8)))))(set! j(+ j 1)))($x12 free_job(sys-void munmap job(load i64(i64->ptr job)48)))($x12 lock_addr(progn(call-void\"rt_w2p_tc_lock_clr\"12)(call-void\"rt_spin_unlock\"lock_addr)))($x9(one(ptr->i64(alloca 8))tcr(tc-load base))($x45 one 0 err_enc)($x45(+ tcr 69656)0 0)($x45(+ tcr 69664)0 0)($x45(+ tcr 69672)0 one)($x45(+ tcr 69680)0 1)($x45(+ tcr 69688)0 0))(let*((err_msg val(call\"rt_w2p_pool_dec_out\"err_enc 0))(_clr i64(call\"rt_w2p_pool_rec_clear\"))(emsg val(if(==(and(val->i64 err_msg)7)2)err_msg(call\"rt_b_format_sexp\"err_msg)))(av ptr(alloca 8)))(store val av 0 emsg)(call-void\"rt_b_error\"1 av)))))(routine\"rt_w2p_pfold_take_err\"(($x7 res_arr errj nchunks mbytes job))->(val)($x9(err_enc(loadx i64(i64->ptr res_arr)errj 8 0)j(+ errj 1))(storex i64(i64->ptr res_arr)errj 8 0 0)(while(< j nchunks)($x9(e(loadx i64(i64->ptr res_arr)j 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8)))(storex i64(i64->ptr res_arr)j 8 0 0))(set! j(+ j 1)))($x12 mbytes(sys-void munmap job mbytes))($x9(one(ptr->i64(alloca 8))tcr(tc-load base))($x45 one 0 err_enc)($x45(+ tcr 69656)0 0)($x45(+ tcr 69664)0 0)($x45(+ tcr 69672)0 one)($x45(+ tcr 69680)0 1)($x45(+ tcr 69688)0 0))(let*((err_msg val(call\"rt_w2p_pool_dec_out\"err_enc 0))(_clr i64(call\"rt_w2p_pool_rec_clear\")))(ret err_msg))))(routine\"rt_w2p_pool_rec_clear\"nil i64(let((tc i64(tc-load base)))($x45(+ tc 69656)0 0)($x45(+ tc 69664)0 0)($x45(+ tc 69672)0 0)($x45(+ tc 69680)0 0)($x45(+ tc 69688)0 0)(ret 0)))(routine\"rt_w2p_pool_prep_job\"(($x7 kind n lock_to_unlk))i64($x9(j 0 in_a 0 out_a 0 mbytes 0)(if(<= n 126)(progn($x10 j(sym-addr\"rt_pool_l0_inline_job\")in_a(+ j 64)out_a(+ j 1088)))(progn($x11(u> n 1048576)($x12 lock_to_unlk(progn(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"lock_to_unlk)))(call-void\"rt_prim_oob\")(ret 0))($x10 mbytes(and(+(shl n 4)4159)-4096)j(sys mmap 0 mbytes 3 34 -1 0))($x11(or(<= j 0)(u> j -4096))($x12 lock_to_unlk(progn(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"lock_to_unlk)))(call-void\"rt_fatal_str\"(data\"rt_d_w2p_msg_clone_err\"))(ret 0))($x10 in_a(+ j 64)out_a(+ in_a(shl n 3)))))(let((jp ptr(i64->ptr j)))($x3 jp 0 kind 8 n 16 0 24 0 32 in_a 40 out_a 48 mbytes)(store val jp 56(nil))(memset(i64->ptr out_a)(trunc i8 0)(shl n 3))(ret j))))(routine\"rt_w2p_pool_enc_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(payload val(load val sp 40))(is_err i64(sar(val->i64(load val sp 48))3))(enc_box val(load val sp 56))(enc i64 0))(if(== is_err 0)(set! enc(call\"rt_w2p_pool_enc_out\"payload))(let-mv((e i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload 1)(set! enc e)))($x45(-(val->i64 enc_box)5)16 enc)(ret(true))))(routine\"rt_w2p_is_ok_sym\"((x val))i64(let((w i64(val->i64 x)))(if(!=(and w 7)3)(ret 0))(let*((sn val(load val(i64->ptr(- w 3))8))(sw i64(val->i64 sn)))(if(!=(and sw 7)2)(ret 0))(let((sp ptr(i64->ptr(- sw 2))))(if(!=(load i64 sp 8)2)(ret 0))(ret(select(==(zext i64(load i16 sp 16))27503)1 0))))))(routine\"rt_w2p_pool_try_enc_opt\"((payload val)($x7 is_err allow_small))->(i64 i64)($x13 is_err($x9(pw(val->i64 payload))(if(or(==(and pw 7)0)(== pw 7))(ret pw 1))))(let-mv((msg i64)(st i64))(call\"rt_w2p_xfer_pack_opt\"payload allow_small)($x12 msg(ret(or msg(if(== is_err 0)1 3))1))(if(== st 2)(ret 3 0))(let((why val(call\"rt_w2p_xfer_fail_msg\"st)))(let-mv((fmsg i64)(fst i64))(call\"rt_w2p_xfer_pack_opt\"why allow_small)(ret(or fmsg 3)0)))))(routine\"rt_w2p_pool_try_enc\"((payload val)(is_err i64))->(i64 i64)(tailcall\"rt_w2p_pool_try_enc_opt\"payload is_err 0))")
}

/// Compact Wave 2 parallel work-stealing pool routines (part 10).
// local
fn xa_air_rt_w2p_pool_g_10() -> Val {
    xa_std_parse_lisp("(routine\"rt_pool_exec_task\"(($x7 job idx))-> nil(let*((jp ptr(i64->ptr job))($x2 kind(load i64 jp 0)in_a(load i64 jp 32))(wclo val(nil)))(if(== kind 5)($x9(msg(loadx i64(i64->ptr in_a)idx 8 0))($x12 msg($x9(dst(loadx i64(i64->ptr(load i64 jp 40))idx 8 0)n(load i64(i64->ptr msg)32))(memcpy(i64->ptr dst)(i64->ptr(+ msg 48))n)(call\"rt_w2p_xf_reloc_range\"dst n)))(ret)))($x13 kind(let((fn val(load val jp 56))(el val(loadx val(i64->ptr in_a)idx 8 0)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_apply1_entry\")0 2(nil)))($x50(-(val->i64 wclo)4)40 fn)($x50(-(val->i64 wclo)4)48 el))(if(== kind 1)(set! wclo(loadx val(i64->ptr in_a)idx 8 0))(if(== kind 3)(let*(($x2 bounds(loadx i64(i64->ptr in_a)idx 8 0)lo(shr bounds 32)hi(and bounds 4294967295))(fn val(load val jp 56))(vv val(load val jp 24)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_pmap_chunk_entry\")0 4(nil)))($x50(-(val->i64 wclo)4)40 fn)($x50(-(val->i64 wclo)4)48 vv)($x50(-(val->i64 wclo)4)56(fix-word(shl lo 3)))($x50(-(val->i64 wclo)4)64(fix-word(shl hi 3))))(let*(($x2 bounds(loadx i64(i64->ptr in_a)idx 8 0)lo(shr bounds 32)hi(and bounds 4294967295))(mfn val(load val jp 56))(ctxp ptr(i64->ptr(load i64 jp 24)))(xs val(load val ctxp 0))(comb val(load val ctxp 8))(init_v val(load val ctxp 16)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_pfold_chunk_entry\")0 6(nil)))($x50(-(val->i64 wclo)4)40 mfn)($x50(-(val->i64 wclo)4)48 comb)($x50(-(val->i64 wclo)4)56 init_v)($x50(-(val->i64 wclo)4)64 xs)($x50(-(val->i64 wclo)4)72(fix-word(shl lo 3)))($x50(-(val->i64 wclo)4)80(fix-word(shl hi 3)))))))(let*((res val(call-rt\"rt_b_xa_try\"wclo))(rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24))($x2 is_err(if(!=(call\"rt_w2p_is_ok_sym\"tag)0)0 1)pw(val->i64 payload)))(if(and(== is_err 0)(or(==(and pw 7)0)(== pw 7)))($x9(out_a(load i64(i64->ptr job)40))($x48(+ out_a(shl idx 3))0 pw)(call-void\"rt_w2p_pool_reset_scratch\"))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc_opt\"payload is_err 1)($x9(out_a(load i64(i64->ptr job)40))($x48(+ out_a(shl idx 3))0 enc))(call-void\"rt_w2p_pool_reset_scratch\"))))))(routine\"rt_w2p_fut_release_blk\"((blk i64))-> nil(attrs noguard)(if(<= blk 2)(ret))(let((old i64(xadd i64(i64->ptr(+ blk 56))0 -1)))(if(== old 1)(let((enc i64(load-acq i64(i64->ptr(+ blk 40))0)))(if(and(!=(and enc 7)0)(!= enc 7))(call-void\"rt_w2p_msg_free\"(and enc -8)))($x3(i64->ptr blk)8(if(==(arch-id)1)16384 4096)16 0)(call-void\"rt_w2p_msg_free\"blk)))))(routine\"rt_w2p_fut_build_clo\"(($x7 blk clear_env_first))->(val)(let*((bp ptr(i64->ptr blk))(env_msg i64($x12 clear_env_first(xchg i64 bp 32 0)(load i64 bp 32)))(env_lst val(nil)))($x12 env_msg(let((ev val(call\"rt_w2p_xfer_unpack\"env_msg)))($x13 clear_env_first($x45 blk 32 0))(call-void\"rt_w2p_msg_free\"env_msg)(set! env_lst ev)))(let*((bp2 ptr(i64->ptr blk))($x2 fn_p(load i64 bp2 8)ar(load i64 bp2 16)nenv(load i64 bp2 24))(sv val(if(==(and(val->i64 env_lst)7)1)(load val(i64->ptr(-(val->i64 env_lst)1))8)(nil)))(clo val(call\"rt_alloc_clo\"fn_p ar nenv sv))(cur val(if(==(and(val->i64 env_lst)7)1)(load val(i64->ptr(-(val->i64 env_lst)1))16)(nil)))(i i64 0))(while(< i nenv)(if(==(and(val->i64 cur)7)1)(let((ev val(load val(i64->ptr(-(val->i64 cur)1))8))(nx val(load val(i64->ptr(-(val->i64 cur)1))16)))(call-void\"rt_rem_slot\"(+(-(val->i64 clo)4)(+ 40(* i 8)))(val->i64 ev))(set! cur nx)))(set! i(+ i 1)))(ret clo))))(routine\"rt_w2p_fut_run_entry\"nil ->(val)(let*((self val(clo-self))(blk i64(val->i64(load val(i64->ptr(-(val->i64 self)4))40)))(clo val(call\"rt_w2p_fut_build_clo\"blk 0)))(ret(call-rt\"rt_call_clo\"clo 0 0))))(routine\"rt_pool_exec_future\"((blk i64))->(val)(let((wclo val(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_fut_run_entry\")0 1(nil))))($x50(-(val->i64 wclo)4)40(i64->val blk))(let*((res val(call\"rt_w2p_try_fresh_arena\"wclo))(left i64(xchg i64(i64->ptr blk)32 0)))(if(!= left 0)(call-void\"rt_w2p_msg_free\"left))(let*((rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24))(is_err i64(if(!=(call\"rt_w2p_is_ok_sym\"tag)0)0 1)))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload is_err)(if(and(== is_err 0)(!= eok 0))(progn($x48 blk 40 enc)($x48 blk 0 2)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))(progn($x48 blk 40 enc)($x48 blk 0 3)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))))))))")
}

/// Compact Wave 2 parallel work-stealing pool routines (part 11).
// local
fn xa_air_rt_w2p_pool_g_11() -> Val {
    xa_std_parse_lisp("(routine\"rt_w2p_exec_future_inline_try\"(($x7 blk prev_blk))->(val)(let*((clo val(call\"rt_w2p_fut_build_clo\"blk 0))(payload val(call\"rt_call_clo_task\"clo 0 0)))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload 0)($x45(+(tc-load base)69696)0 prev_blk)($x45 blk 72 0)(if(!= eok 0)(progn($x48 blk 40 enc)($x48 blk 0 2)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))(progn($x48 blk 40 enc)($x48 blk 0 3)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))))))(routine\"rt_pool_worker_entry\"((arg i64))-> nil(attrs noguard)($x9(l0_gen_seen 0 trim_gen(if(!=(tc-load old-start)0)0 -1))(while(== 1 1)(impl(static(progn))(linux($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break)))(android($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break)))(apple($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break))))($x9(l0_gen(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)did_work 0)(if(!= l0_gen l0_gen_seen)($x9(j0(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_job\"))0))(set! l0_gen_seen l0_gen)($x12 j0($x9(jn($x6 j0 8))(while(== 1 1)($x9(idx(xadd i64(i64->ptr j0)16 1))(if(u>= idx jn)(break))(call-void\"rt_pool_exec_task\"j0 idx)(set! did_work 1)))(let*((done_p ptr(i64->ptr(sym-addr\"rt_pool_l0_done\")))(prev i64(xadd i64 done_p 0 1)))(if(u>=(+ prev 1)(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0))(sys-void futex(sym-addr\"rt_pool_l0_done\")129 2147483647 0 0 0)))))))($x9(j1(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0))($x12 j1(progn(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0 1)($x9(j1b(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0))($x12 j1b($x9(jn1($x6 j1b 8))(while(== 1 1)($x9(idx(xadd i64(i64->ptr j1b)16 1))(if(u>= idx jn1)(break))(call-void\"rt_pool_exec_task\"j1b idx)(set! did_work 1)($x9(p1(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_done\"))0 1))(if(u>=(+ p1 1)jn1)(sys-void futex(sym-addr\"rt_pool_l1_done\")129 2147483647 0 0 0))))))))($x9(hp(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0 -1))(if(== hp 1)(sys-void futex(sym-addr\"rt_pool_l1_helpers\")129 2147483647 0 0 0))))))($x9(ring(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x12 ring($x9(hd(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)tl(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0))(if(!= hd tl)($x9(flk(sym-addr\"rt_pool_fut_lock\")blk 0)(call-void\"rt_spin_lock\"flk)(call-void\"rt_w2p_tc_lock_set\"32)($x9(hd2($x6(sym-addr\"rt_pool_fut_head\")0)tl2($x6(sym-addr\"rt_pool_fut_tail\")0))($x11(!= hd2 tl2)(set! blk(loadx i64(i64->ptr ring)(and hd2 255)8 0))($x48(sym-addr\"rt_pool_fut_head\")0(+ hd2 1))))(call-void\"rt_w2p_tc_lock_clr\"32)(call-void\"rt_spin_unlock\"flk)(if(!= blk 0)(let-mv((old i64)(ok b1))(cas i64(i64->ptr blk)0 0 1)(if ok(progn(call\"rt_pool_exec_future\"blk)(call-void\"rt_w2p_pool_reset_scratch\")(set! did_work 1))(call-void\"rt_w2p_fut_release_blk\"blk)))))))))($x13 did_work($x9(sp 0 got_w 0)(while(< sp 256)($x11(!=(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)l0_gen_seen)(set! got_w 1)(break))($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0)(progn(set! got_w 1)(break)))($x9(r2(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x11(and(!= r2 0)(!=(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0)))(set! got_w 1)(break)))(spin-hint)(set! sp(+ sp 1)))($x13 got_w($x9(ws2(load-acq i64(i64->ptr(sym-addr\"rt_pool_wake_seq\"))0))(if(and(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)l0_gen_seen)(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0)0))($x9(r3(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x15(or(== r3 0)(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0)))trim_gen(call\"rt_w2p_pool_park\"ws2 trim_gen l0_gen_seen))))))))))(call-void\"rt_w2p_poa_drop\"(+(tc-load base)69952))))")
}

/// Compact Wave 2 parallel work-stealing pool routines (part 12).
// local
fn xa_air_rt_w2p_pool_g_12() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_pool_park",
            vec![vec![sym("$x7"), sym("ws2"), sym("trim_gen"), sym("gen")]],
            sym("i64"),
            vec![
                sym("$x11"),
                vec![sym("and"), vec![sym(">="), sym("trim_gen"), 0], vec![sym("!="), sym("trim_gen"), sym("gen")]],
                vec![
                    sym("$x12"),
                    vec![sym("call"), "rt_w2p_pool_park_grace", sym("ws2")],
                    vec![sym("ret"), vec![sym("call"), "rt_w2p_pool_park_trim", sym("trim_gen"), sym("gen")]]
                ],
                vec![sym("ret"), sym("trim_gen")]
            ],
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("sys-void"),
                        sym("futex"),
                        vec![sym("sym-addr"), "rt_pool_wake_seq"],
                        128,
                        sym("ws2"),
                        0,
                        0,
                        0
                    ]
                ],
                vec![
                    sym("linux"),
                    vec![
                        sym("$x13"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]], 0],
                        vec![
                            sym("sys-void"),
                            sym("futex"),
                            vec![sym("sym-addr"), "rt_pool_wake_seq"],
                            128,
                            sym("ws2"),
                            0,
                            0,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("$x13"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]], 0],
                        vec![
                            sym("sys-void"),
                            sym("futex"),
                            vec![sym("sym-addr"), "rt_pool_wake_seq"],
                            128,
                            sym("ws2"),
                            0,
                            0,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("$x13"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]], 0],
                        vec![
                            sym("sys-void"),
                            sym("futex"),
                            vec![sym("sym-addr"), "rt_pool_wake_seq"],
                            128,
                            sym("ws2"),
                            0,
                            0,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("sys-void"),
                        sym("futex"),
                        vec![sym("sym-addr"), "rt_pool_wake_seq"],
                        128,
                        sym("ws2"),
                        0,
                        0,
                        0
                    ]
                ]
            ],
            vec![sym("ret"), sym("trim_gen")]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_park_grace",
            vec![vec![sym("ws"), sym("i64")]],
            sym("i64"),
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("let"),
                        vec![vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]]],
                        vec![sym("$x3"), sym("ts"), 0, 0, 8, 50000000],
                        vec![
                            sym("ret"),
                            vec![
                                sym("select"),
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("sys"),
                                        sym("futex"),
                                        vec![sym("sym-addr"), "rt_pool_wake_seq"],
                                        128,
                                        sym("ws"),
                                        vec![sym("ptr->i64"), sym("ts")],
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
                vec![sym("portable"), vec![sym("ret"), 1]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_init_abort",
            vec![vec![sym("$x7"), sym("spawned"), sym("plk")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_nworkers"], 0, sym("spawned")],
            vec![
                sym("if"),
                vec![sym(">"), sym("spawned"), 0],
                vec![
                    sym("$x48"),
                    vec![sym("sym-addr"), "rt_pool_inited"],
                    0,
                    vec![sym("$x20"), 1, sym("spawned"), 8]
                ]
            ],
            vec![sym("call-void"), "rt_spin_unlock", sym("plk")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]]
        ]
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 13).
// local
fn xa_air_rt_w2p_pool_g_13() -> Val {
    vec![vec![sym("routine"), "rt_pool_ensure_init", None, sym("->"), None, vec![
        sym("if"),
        vec![
            sym("!="),
            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
            0
        ],
        vec![sym("ret")]
    ], vec![sym("$x9"), vec![sym("plk"), vec![sym("sym-addr"), "rt_pool_lock"]], vec![sym("call-void"), "rt_spin_lock", sym("plk")], vec![
        sym("$x11"),
        vec![
            sym("!="),
            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
            0
        ],
        vec![sym("call-void"), "rt_spin_unlock", sym("plk")],
        vec![sym("ret")]
    ], vec![sym("let-mv"), vec![vec![sym("wsz0"), sym("i64")], vec![sym("mfl0"), sym("i64")]], vec![sym("call"), "rt_w2p_pool_nursery_sz"], vec![sym("$x8"), vec![
        sym("cap"),
        vec![sym("call"), "rt_w2p_pool_worker_count"],
        sym("nw"),
        vec![sym("if"), vec![sym(">"), sym("cap"), 7], 7, sym("cap")],
        sym("nid"),
        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0],
        sym("descs"),
        vec![sym("ptr->i64"), vec![sym("alloca"), 280]],
        sym("i"),
        0
    ], vec![
        sym("$x11"),
        vec![sym("<="), sym("cap"), 0],
        vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_nworkers"], 0, 0],
        vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_inited"], 0, 1],
        vec![sym("call-void"), "rt_spin_unlock", sym("plk")],
        vec![sym("ret")]
    ], vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_nworkers"], 0, sym("nw")], vec![sym("while"), vec![sym("<"), sym("i"), sym("nw")], vec![
        sym("$x9"),
        vec![sym("blk"), vec![sym("sys"), sym("mmap"), 0, 2228224, 3, 34, -1, 0]],
        vec![
            sym("if"),
            vec![sym("or"), vec![sym("<="), sym("blk"), 0], vec![sym("u>"), sym("blk"), -4096]],
            vec![
                sym("let"),
                vec![vec![sym("k"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("i")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("dp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                            ],
                            vec![
                                sym("$x2"),
                                sym("kb"),
                                vec![sym("load"), sym("i64"), sym("dp"), 0],
                                sym("kn"),
                                vec![sym("load"), sym("i64"), sym("dp"), 8],
                                sym("kw"),
                                vec![sym("load"), sym("i64"), sym("dp"), 16],
                                sym("ko"),
                                vec![sym("load"), sym("i64"), sym("dp"), 24],
                                sym("ke"),
                                vec![sym("load"), sym("i64"), sym("dp"), 32]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                            vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                        vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![sym("call-void"), "rt_w2p_pool_init_abort", 0, sym("plk")]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("<"), vec![sym("sys"), sym("mprotect"), sym("blk"), 4096, 0], 0],
            vec![
                sym("let"),
                vec![vec![sym("k"), sym("i64"), 0]],
                vec![sym("sys-void"), sym("munmap"), sym("blk"), 2228224],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("i")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("dp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                            ],
                            vec![
                                sym("$x2"),
                                sym("kb"),
                                vec![sym("load"), sym("i64"), sym("dp"), 0],
                                sym("kn"),
                                vec![sym("load"), sym("i64"), sym("dp"), 8],
                                sym("kw"),
                                vec![sym("load"), sym("i64"), sym("dp"), 16],
                                sym("ko"),
                                vec![sym("load"), sym("i64"), sym("dp"), 24],
                                sym("ke"),
                                vec![sym("load"), sym("i64"), sym("dp"), 32]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                            vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                        vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![sym("call-void"), "rt_w2p_pool_init_abort", 0, sym("plk")]
            ]
        ],
        vec![
            sym("$x8"),
            vec![
                sym("wsz"),
                sym("wsz0"),
                sym("mfl"),
                sym("mfl0"),
                sym("ns"),
                vec![sym("sys"), sym("mmap"), 0, sym("wsz"), 3, sym("mfl"), -1, 0]
            ],
            vec![
                sym("$x11"),
                vec![
                    sym("and"),
                    vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                    vec![sym("!="), sym("mfl"), 34]
                ],
                vec![
                    sym("$x10"),
                    sym("wsz"),
                    16777216,
                    sym("mfl"),
                    34,
                    sym("ns"),
                    vec![sym("sys"), sym("mmap"), 0, sym("wsz"), 3, 34, -1, 0]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                vec![
                    sym("let"),
                    vec![vec![sym("k"), sym("i64"), 0]],
                    vec![sym("sys-void"), sym("munmap"), sym("blk"), 2228224],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("i")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("dp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                                ],
                                vec![
                                    sym("$x2"),
                                    sym("kb"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 0],
                                    sym("kn"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 8],
                                    sym("kw"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 16],
                                    sym("ko"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 24],
                                    sym("ke"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 32]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                                vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                            ],
                            vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                            vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ],
                    vec![sym("call-void"), "rt_w2p_pool_init_abort", 0, sym("plk")]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("mfl"), 16418],
                vec![sym("call-void"), "rt_w1s_thp_hint", sym("ns"), sym("wsz"), 0]
            ],
            vec![
                sym("$x9"),
                vec![sym("os"), 0, sym("oe"), 0],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("mfl"), 16418],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("osz"),
                            vec![sym("shl"), sym("wsz"), 1],
                            sym("om"),
                            vec![sym("sys"), sym("mmap"), 0, sym("osz"), 3, 16418, -1, 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("and"), vec![sym(">"), sym("om"), 0], vec![sym("u<="), sym("om"), -4096]],
                            vec![sym("$x10"), sym("os"), sym("om"), sym("oe"), vec![sym("+"), sym("om"), sym("osz")]]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("lid"),
                            vec![sym("call"), "rt_w2p_alloc_local_id"],
                            sym("tc"),
                            vec![sym("+"), sym("blk"), 2097152]
                        ],
                        vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("tc")]],
                        vec![
                            sym("dp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("i"), 40]]]
                        ]
                    ],
                    vec![
                        sym("$x3"),
                        sym("tp"),
                        0,
                        sym("tc"),
                        8,
                        vec![sym("or"), vec![sym("shl"), sym("nid"), 32], vec![sym("and"), sym("lid"), 4294967295]],
                        16,
                        sym("ns"),
                        24,
                        vec![sym("+"), sym("ns"), sym("wsz")],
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
                    vec![sym("store"), sym("val"), sym("tp"), 232, vec![None]],
                    vec![sym("store"), sym("val"), sym("tp"), 240, vec![None]],
                    vec![sym("store"), sym("val"), sym("tp"), 248, vec![None]],
                    vec![sym("store"), sym("val"), sym("tp"), 256, vec![None]],
                    vec![sym("$x3"), sym("tp"), 272, 2, 504, vec![sym("+"), sym("blk"), 131072]],
                    vec![sym("store"), sym("val"), sym("tp"), 65480, vec![None]],
                    vec![sym("store"), sym("i64"), sym("tp"), 69648, 0],
                    vec![
                        sym("$x3"),
                        sym("dp"),
                        0,
                        sym("blk"),
                        8,
                        sym("ns"),
                        16,
                        sym("wsz"),
                        24,
                        sym("os"),
                        32,
                        sym("oe")
                    ]
                ]
            ]
        ]
    ], vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]], vec![sym("set!"), sym("i"), 0], vec![sym("while"), vec![sym("<"), sym("i"), sym("nw")], vec![
        sym("impl"),
        vec![
            sym("apple"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("dp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("i"), 40]]]
                    ],
                    vec![
                        sym("$x2"),
                        sym("blk"),
                        vec![sym("load"), sym("i64"), sym("dp"), 0],
                        sym("tc"),
                        vec![sym("+"), sym("blk"), 2097152],
                        sym("hout"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
                        sym("tid"),
                        vec![
                            sym("call"),
                            "rt_pal_thread_spawn_tc_lib",
                            vec![sym("sym-addr"), "rt_pool_worker_entry"],
                            0,
                            sym("tc"),
                            sym("hout"),
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">="), sym("tid"), 0],
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                0
                            ],
                            0
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ep"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), vec![sym("sym-addr"), "rt_lib_pool_thr"], vec![sym("shl"), sym("i"), 4]]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x3"),
                            sym("ep"),
                            0,
                            vec![sym("$x20"), vec![sym("$x6"), sym("hout"), 0], 1, 63],
                            8,
                            sym("tc")
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("tid"), 0],
                    vec![
                        sym("$x9"),
                        vec![sym("k"), sym("i")],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("nw")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("dp2"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                                    ],
                                    vec![
                                        sym("$x2"),
                                        sym("kb"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 0],
                                        sym("kn"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 8],
                                        sym("kw"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 16],
                                        sym("ko"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 24],
                                        sym("ke"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 32]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                                    vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                                ],
                                vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                                vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("call-void"), "rt_w2p_pool_init_abort", sym("i"), sym("plk")]
                    ]
                ]
            ]
        ],
        vec![
            sym("android"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("dp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("i"), 40]]]
                    ],
                    vec![
                        sym("$x2"),
                        sym("blk"),
                        vec![sym("load"), sym("i64"), sym("dp"), 0],
                        sym("tc"),
                        vec![sym("+"), sym("blk"), 2097152],
                        sym("hout"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
                        sym("tid"),
                        vec![
                            sym("call"),
                            "rt_pal_thread_spawn_tc",
                            vec![sym("sym-addr"), "rt_pool_worker_entry"],
                            0,
                            sym("tc"),
                            sym("hout")
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("tid"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ep"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), vec![sym("sym-addr"), "rt_lib_pool_thr"], vec![sym("shl"), sym("i"), 4]]
                                ]
                            ]
                        ],
                        vec![sym("$x3"), sym("ep"), 0, vec![sym("$x6"), sym("hout"), 0], 8, sym("tc")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("tid"), 0],
                    vec![
                        sym("$x9"),
                        vec![sym("k"), sym("i")],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("nw")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("dp2"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                                    ],
                                    vec![
                                        sym("$x2"),
                                        sym("kb"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 0],
                                        sym("kn"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 8],
                                        sym("kw"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 16],
                                        sym("ko"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 24],
                                        sym("ke"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 32]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                                    vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                                ],
                                vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                                vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_nworkers"], 0, sym("i")],
                        vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_inited"], 0, vec![sym("$x20"), 1, sym("i"), 8]],
                        vec![sym("call-void"), "rt_spin_unlock", sym("plk")],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("portable"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("dp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("i"), 40]]]
                    ],
                    vec![
                        sym("$x2"),
                        sym("blk"),
                        vec![sym("load"), sym("i64"), sym("dp"), 0],
                        sym("tc"),
                        vec![sym("+"), sym("blk"), 2097152],
                        sym("tid"),
                        vec![
                            sym("call"),
                            "rt_pal_spawn_thread",
                            vec![sym("sym-addr"), "rt_pool_worker_entry"],
                            0,
                            sym("blk"),
                            2097152,
                            sym("tc"),
                            0
                        ]
                    ]
                ],
                vec![
                    sym("impl"),
                    vec![sym("static"), vec![sym("progn")]],
                    vec![
                        sym("linux"),
                        vec![
                            sym("if"),
                            vec![sym("u<="), sym("tid"), -4096],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("ep"),
                                        sym("ptr"),
                                        vec![
                                            sym("i64->ptr"),
                                            vec![sym("+"), vec![sym("sym-addr"), "rt_lib_pool_thr"], vec![sym("shl"), sym("i"), 4]]
                                        ]
                                    ]
                                ],
                                vec![sym("$x3"), sym("ep"), 0, sym("tid"), 8, sym("tc")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("tid"), -4096],
                    vec![
                        sym("$x9"),
                        vec![sym("k"), sym("i")],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("nw")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("dp2"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                                    ],
                                    vec![
                                        sym("$x2"),
                                        sym("kb"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 0],
                                        sym("kn"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 8],
                                        sym("kw"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 16],
                                        sym("ko"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 24],
                                        sym("ke"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 32]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                                    vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                                ],
                                vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                                vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("call-void"), "rt_w2p_pool_init_abort", sym("i"), sym("plk")]
                    ]
                ]
            ]
        ]
    ], vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]], vec![
        sym("$x48"),
        vec![sym("sym-addr"), "rt_pool_inited"],
        0,
        vec![sym("$x20"), 1, vec![sym("if"), vec![sym("=="), sym("mfl0"), 16418], sym("cap"), sym("nw")], 8]
    ], vec![sym("call-void"), "rt_spin_unlock", sym("plk")]]]]]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 14).
// local
fn xa_air_rt_w2p_pool_g_14() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w2p_pool_run_l0",
        vec![vec![sym("job"), sym("i64")]],
        sym("->"),
        None,
        vec![
            sym("$x8"),
            vec![
                sym("save_buf"),
                vec![sym("ptr->i64"), vec![sym("alloca"), 3088]],
                sym("jn"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 8],
                sym("slim"),
                vec![sym("tc-load"), sym("stack-limit")],
                sym("can_steal"),
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("slim"), 0],
                        vec![
                            sym("and"),
                            vec![sym("u<="), sym("slim"), -8193],
                            vec![sym("u>"), vec![sym("fp-get")], vec![sym("+"), sym("slim"), 8192]]
                        ]
                    ],
                    1,
                    0
                ]
            ],
            vec![
                sym("$x12"),
                sym("can_steal"),
                vec![sym("call-void"), "rt_w2p_pool_enter_steal", sym("save_buf"), 0]
            ],
            vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_l0_done"], 0, 0],
            vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_l0_job"], 0, sym("job")],
            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_gen"]], 0, 1],
            vec![
                sym("xadd"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_wake_seq"]],
                0,
                1
            ],
            vec![
                sym("sys-void"),
                sym("futex"),
                vec![sym("sym-addr"), "rt_pool_wake_seq"],
                129,
                vec![
                    sym("load-acq"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                    0
                ],
                0,
                0,
                0
            ],
            vec![
                sym("$x12"),
                sym("can_steal"),
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_w2p_pool_grow", vec![sym("-"), sym("jn"), 1]],
                    vec![
                        sym("while"),
                        vec![sym("=="), 1, 1],
                        vec![
                            sym("$x9"),
                            vec![sym("idx"), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 1]],
                            vec![sym("if"), vec![sym("u>="), sym("idx"), sym("jn")], vec![sym("break")]],
                            vec![sym("call-void"), "rt_pool_exec_task", sym("job"), sym("idx")]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("nw"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                            0
                        ]
                    ],
                    vec![sym("done_p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_done"]]],
                    vec![sym("sp"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("sp"), 1024],
                    vec![
                        sym("if"),
                        vec![sym("u>="), vec![sym("load-acq"), sym("i64"), sym("done_p"), 0], sym("nw")],
                        vec![sym("break")]
                    ],
                    vec![sym("spin-hint")],
                    vec![sym("set!"), sym("sp"), vec![sym("+"), sym("sp"), 1]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![sym("d"), vec![sym("load-acq"), sym("i64"), sym("done_p"), 0]],
                        vec![sym("if"), vec![sym("u>="), sym("d"), sym("nw")], vec![sym("break")]],
                        vec![
                            sym("sys-void"),
                            sym("futex"),
                            vec![sym("sym-addr"), "rt_pool_l0_done"],
                            128,
                            sym("d"),
                            0,
                            0,
                            0
                        ]
                    ]
                ]
            ],
            vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_l0_job"], 0, 0],
            vec![
                sym("$x12"),
                sym("can_steal"),
                vec![sym("call-void"), "rt_w2p_pool_exit_steal", sym("save_buf")]
            ]
        ]
    ], vec![sym("routine"), "rt_b_pmap", vec![vec![sym("fn"), sym("val")], vec![sym("xs"), sym("val")]], sym("->"), vec![sym("val")], vec![
        sym("if"),
        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
        vec![sym("progn"), vec![sym("call-void"), "rt_sb_cap_err"], vec![sym("ret"), vec![None]]]
    ], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fn")], 7], 4],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
    ], vec![
        sym("impl"),
        vec![sym("wasm32"), vec![sym("progn")]],
        vec![
            sym("portable"),
            vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("fn")]],
            vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("xs")]]
        ]
    ], vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("xs")], 7], vec![sym("ret"), vec![None]]], vec![sym("let"), vec![vec![sym("cur"), sym("val"), sym("xs")], vec![sym("cnt"), sym("i64"), 0]], vec![
        sym("while"),
        vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
        ],
        vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
        vec![
            sym("set!"),
            sym("cur"),
            vec![
                sym("load"),
                sym("val"),
                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                16
            ]
        ]
    ], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let"),
            vec![vec![sym("racc"), sym("val"), vec![None]], vec![sym("c3"), sym("val"), sym("xs")]],
            vec![
                sym("while"),
                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("c3")], 7], 1],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("hd"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c3")], 1]],
                                8
                            ]
                        ],
                        vec![
                            sym("tl"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c3")], 1]],
                                16
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("c3"), sym("tl")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rv"),
                                sym("val"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                    vec![sym("call-clo"), sym("fn"), sym("hd")],
                                    vec![sym("call"), "rt_w2p_wasm_call1", sym("fn"), sym("hd")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("racc"), vec![sym("call"), "rt_b_cons", sym("rv"), sym("racc")]]
                    ]
                ]
            ],
            vec![sym("ret"), vec![sym("call"), "rt_b_reverse", sym("racc")]]
        ]
    ], vec![sym("portable"), vec![
        sym("if"),
        vec![sym("=="), sym("cnt"), 1],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("el"),
                    sym("val"),
                    vec![
                        sym("load"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("xs")], 1]],
                        8
                    ]
                ],
                vec![sym("av"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 1]]
            ],
            vec![
                sym("call-void"),
                "rt_rem_slot",
                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av")], 5], 16],
                vec![sym("val->i64"), sym("el")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("r"), sym("val"), vec![sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("r"), vec![None]]]
            ]
        ]
    ], vec![
        sym("$x9"),
        vec![sym("use_pool"), 0, sym("l0lk"), vec![sym("sym-addr"), "rt_pool_l0_lock"]],
        vec![
            sym("$x11"),
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 2],
                vec![sym("=="), vec![sym("call"), "rt_w2p_in_jit_call_p"], 0]
            ],
            vec![sym("call-void"), "rt_w2p_enter_multicore"],
            vec![sym("call-void"), "rt_pool_ensure_init"],
            vec![
                sym("if"),
                vec![
                    sym(">"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                        0
                    ],
                    0
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                    vec![
                        sym("$x11"),
                        sym("ok"),
                        vec![sym("call-void"), "rt_w2p_tc_lock_set", 4],
                        vec![sym("set!"), sym("use_pool"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            sym("use_pool"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("job"),
                        vec![sym("call"), "rt_w2p_pool_prep_job", 0, sym("cnt"), sym("l0lk")],
                        sym("in_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32]
                    ],
                    vec![sym("c2"), sym("val"), sym("xs")],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![sym("$x50"), sym("job"), 56, sym("fn")],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("cnt")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hd"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]],
                                    8
                                ]
                            ],
                            vec![
                                sym("tl"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]],
                                    16
                                ]
                            ]
                        ],
                        vec![sym("storex"), sym("val"), vec![sym("i64->ptr"), sym("in_a")], sym("i"), 8, 0, sym("hd")],
                        vec![sym("set!"), sym("c2"), sym("tl")],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                vec![
                    sym("$x8"),
                    vec![
                        sym("out_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40],
                        sym("mbytes"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48],
                        sym("local_out"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 1008]],
                        sym("res_arr"),
                        sym("out_a")
                    ],
                    vec![
                        sym("$x13"),
                        sym("mbytes"),
                        vec![
                            sym("progn"),
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), sym("local_out")],
                                vec![sym("i64->ptr"), sym("out_a")],
                                vec![sym("shl"), sym("cnt"), 3]
                            ],
                            vec![sym("set!"), sym("res_arr"), sym("local_out")]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                    vec![sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                    vec![
                        sym("call-void"),
                        "rt_w2p_pool_check_traps",
                        sym("res_arr"),
                        sym("cnt"),
                        vec![sym("$x12"), sym("mbytes"), 1, 0],
                        sym("job"),
                        0
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("tc0"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                        vec![
                            sym("$x45"),
                            vec![sym("+"), sym("tc0"), 69656],
                            0,
                            vec![sym("$x12"), sym("mbytes"), sym("job"), 0]
                        ],
                        vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69664], 0, sym("mbytes")],
                        vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69672], 0, sym("res_arr")],
                        vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69680], 0, sym("cnt")],
                        vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69688], 0, 0]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("acc"), sym("val"), vec![None]],
                            vec![sym("k"), sym("i64"), vec![sym("-"), sym("cnt"), 1]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym(">="), sym("k"), 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("enc"),
                                        sym("i64"),
                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("k"), 8, 0]
                                    ],
                                    vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 0]]
                                ],
                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("k"), 8, 0, 0],
                                vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("dv"), sym("acc")]]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ],
                        vec![sym("$x12"), sym("mbytes"), vec![sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]],
                        vec![
                            sym("let"),
                            vec![vec![sym("tc1"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                            vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69656], 0, 0],
                            vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69664], 0, 0],
                            vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69672], 0, 0],
                            vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69680], 0, 0],
                            vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69688], 0, 0]
                        ],
                        vec![sym("ret"), sym("acc")]
                    ]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("racc"), sym("val"), vec![None]],
                vec![sym("c3"), sym("val"), sym("xs")],
                vec![sym("av"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 1]]
            ],
            vec![
                sym("while"),
                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("c3")], 7], 1],
                vec![sym("call-void"), "rt_w1s_sb_tick"],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("hd"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c3")], 1]],
                                8
                            ]
                        ],
                        vec![
                            sym("tl"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c3")], 1]],
                                16
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("c3"), sym("tl")],
                    vec![
                        sym("call-void"),
                        "rt_rem_slot",
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av")], 5], 16],
                        vec![sym("val->i64"), sym("hd")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("rv"), sym("val"), vec![sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                        vec![sym("set!"), sym("racc"), vec![sym("call"), "rt_b_cons", sym("rv"), sym("racc")]]
                    ]
                ]
            ],
            vec![sym("ret"), vec![sym("call"), "rt_b_reverse", sym("racc")]]
        ]
    ]]]]]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 15).
// local
fn xa_air_rt_w2p_pool_g_15() -> Val {
    vec![vec![sym("routine"), "rt_b_pmap_vec", vec![vec![sym("fn"), sym("val")], vec![sym("v"), sym("val")]], sym("->"), vec![sym("val")], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fn")], 7], 4],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
    ], vec![sym("let"), vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]]], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 0],
                    248
                ],
                104
            ]
        ],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret"), vec![None]]]
    ], vec![
        sym("impl"),
        vec![sym("wasm32"), vec![sym("progn")]],
        vec![
            sym("portable"),
            vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("fn")]],
            vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", sym("wv")]
        ]
    ], vec![sym("let"), vec![
        vec![
            sym("n"),
            sym("i64"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 8]
        ]
    ], vec![
        sym("if"),
        vec![sym("=="), sym("n"), 0],
        vec![sym("ret"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 0]]
    ], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let"),
            vec![
                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                vec![sym("i"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("n")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("el"),
                            sym("val"),
                            vec![
                                sym("loadx"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                sym("i"),
                                8,
                                16
                            ]
                        ],
                        vec![
                            sym("rv"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("call-clo"), sym("fn"), sym("el")],
                                vec![sym("call"), "rt_w2p_wasm_call1", sym("fn"), sym("el")]
                            ]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_rem_slot",
                        vec![
                            sym("+"),
                            vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                            vec![sym("+"), 16, vec![sym("shl"), sym("i"), 3]]
                        ],
                        vec![sym("val->i64"), sym("rv")]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("ret"), sym("out")]
        ]
    ], vec![sym("portable"), vec![
        sym("$x9"),
        vec![sym("use_pool"), 0, sym("l0lk"), vec![sym("sym-addr"), "rt_pool_l0_lock"]],
        vec![
            sym("$x11"),
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 2],
                vec![sym(">="), sym("n"), 4],
                vec![sym("=="), vec![sym("call"), "rt_w2p_in_jit_call_p"], 0]
            ],
            vec![sym("call-void"), "rt_w2p_enter_multicore"],
            vec![sym("call-void"), "rt_pool_ensure_init"],
            vec![
                sym("if"),
                vec![
                    sym(">"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                        0
                    ],
                    0
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                    vec![
                        sym("$x11"),
                        sym("ok"),
                        vec![sym("call-void"), "rt_w2p_tc_lock_set", 4],
                        vec![sym("set!"), sym("use_pool"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            sym("use_pool"),
            vec![
                sym("if"),
                vec![sym("<="), sym("n"), 126],
                vec![
                    sym("$x8"),
                    vec![
                        sym("job"),
                        vec![sym("call"), "rt_w2p_pool_prep_job", 0, sym("n"), sym("l0lk")],
                        sym("in_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32],
                        sym("i"),
                        0
                    ],
                    vec![sym("$x50"), sym("job"), 56, sym("fn")],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("n")],
                        vec![
                            sym("storex"),
                            sym("val"),
                            vec![sym("i64->ptr"), sym("in_a")],
                            sym("i"),
                            8,
                            0,
                            vec![
                                sym("loadx"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                sym("i"),
                                8,
                                16
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("out_a"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40],
                            sym("local_out"),
                            vec![sym("ptr->i64"), vec![sym("alloca"), 1008]]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), sym("local_out")],
                            vec![sym("i64->ptr"), sym("out_a")],
                            vec![sym("shl"), sym("n"), 3]
                        ],
                        vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                        vec![sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                        vec![sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("n"), 0, 0, 0],
                        vec![sym("ret"), vec![sym("call"), "rt_w2p_pmap_vec_dec_direct", sym("local_out"), sym("n")]]
                    ]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("nw"),
                        vec![sym("call"), "rt_w2p_pool_chunk_workers"],
                        sym("nchunks"),
                        vec![sym("shl"), vec![sym("+"), sym("nw"), 1], 1],
                        sym("job"),
                        vec![sym("call"), "rt_w2p_pool_prep_job", 3, sym("nchunks"), sym("l0lk")],
                        sym("in_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32],
                        sym("c"),
                        0,
                        sym("prev"),
                        0
                    ],
                    vec![sym("$x50"), sym("job"), 56, sym("fn")],
                    vec![sym("$x50"), sym("job"), 24, sym("v")],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("c"), sym("nchunks")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("hi"),
                                    sym("i64"),
                                    vec![sym("udiv"), vec![sym("*"), vec![sym("+"), sym("c"), 1], sym("n")], sym("nchunks")]
                                ]
                            ],
                            vec![
                                sym("storex"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("in_a")],
                                sym("c"),
                                8,
                                0,
                                vec![sym("$x28"), sym("prev"), 32, sym("hi")]
                            ],
                            vec![sym("set!"), sym("prev"), sym("hi")]
                        ],
                        vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]]
                    ],
                    vec![sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("out_a"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40],
                            sym("local_out"),
                            vec![sym("ptr->i64"), vec![sym("alloca"), 256]]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), sym("local_out")],
                            vec![sym("i64->ptr"), sym("out_a")],
                            vec![sym("shl"), sym("nchunks"), 3]
                        ],
                        vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                        vec![sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                        vec![sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("nchunks"), 0, 0, 0],
                        vec![
                            sym("ret"),
                            vec![sym("call"), "rt_w2p_pmap_vec_dec_chunks", sym("local_out"), sym("nchunks"), sym("n")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                vec![sym("i"), sym("i64"), 0],
                vec![sym("av"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 1]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("n")],
                vec![sym("call-void"), "rt_w1s_sb_tick"],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("el"),
                            sym("val"),
                            vec![
                                sym("loadx"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                sym("i"),
                                8,
                                16
                            ]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_rem_slot",
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av")], 5], 16],
                        vec![sym("val->i64"), sym("el")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("rv"), sym("val"), vec![sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![
                                sym("+"),
                                vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                                vec![sym("+"), 16, vec![sym("*"), sym("i"), 8]]
                            ],
                            vec![sym("val->i64"), sym("rv")]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("ret"), sym("out")]
        ]
    ]]]]]], vec![
        sym("routine"),
        "rt_w2p_pool_rec_set",
        vec![vec![sym("$x7"), sym("arr"), sym("m")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
            vec![sym("$x45"), vec![sym("+"), sym("tc"), 69656], 0, 0],
            vec![sym("$x45"), vec![sym("+"), sym("tc"), 69664], 0, 0],
            vec![sym("$x45"), vec![sym("+"), sym("tc"), 69672], 0, sym("arr")],
            vec![sym("$x45"), vec![sym("+"), sym("tc"), 69680], 0, sym("m")],
            vec![sym("$x45"), vec![sym("+"), sym("tc"), 69688], 0, 0]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_pool_dec_par_p",
        vec![vec![sym("e"), sym("i64")]],
        sym("i64"),
        vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("e"), 7], 1], vec![sym("ret"), 0]],
        vec![
            sym("$x9"),
            vec![sym("msg"), vec![sym("and"), sym("e"), -8]],
            vec![sym("$x12"), vec![sym("$x6"), sym("msg"), 40], vec![sym("ret"), 0]],
            vec![
                sym("ret"),
                vec![
                    sym("select"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 32], 0],
                    1,
                    0
                ]
            ]
        ]
    ]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 16).
// local
fn xa_air_rt_w2p_pool_g_16() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_pool_decode_par",
            vec![vec![sym("$x7"), sym("arr"), sym("m")]],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("if"),
                vec![
                    sym("<"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                        0
                    ],
                    2
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("$x9"),
                vec![sym("total"), 0, sym("k"), 0, sym("l0lk"), vec![sym("sym-addr"), "rt_pool_l0_lock"]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("m")],
                    vec![
                        sym("$x9"),
                        vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                        vec![
                            sym("$x12"),
                            vec![sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                            vec![sym("$x23"), sym("total"), vec![sym("$x6"), vec![sym("and"), sym("e"), -8], 32]]
                        ]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("u<"), sym("total"), 65536], vec![sym("u>"), sym("total"), 536870912]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                    vec![sym("if"), vec![sym("not"), sym("ok")], vec![sym("ret"), 0]]
                ],
                vec![sym("call-void"), "rt_w2p_tc_lock_set", 4],
                vec![
                    sym("$x8"),
                    vec![
                        sym("base"),
                        vec![sym("call"), "rt_alloc", sym("total")],
                        sym("job"),
                        vec![sym("call"), "rt_w2p_pool_prep_job", 5, sym("m"), sym("l0lk")],
                        sym("in_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32],
                        sym("out_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40],
                        sym("off"),
                        sym("base")
                    ],
                    vec![sym("set!"), sym("k"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("m")],
                        vec![
                            sym("$x9"),
                            vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                            vec![
                                sym("$x12"),
                                vec![sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("storex"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("in_a")],
                                        sym("k"),
                                        8,
                                        0,
                                        vec![sym("and"), sym("e"), -8]
                                    ],
                                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("out_a")], sym("k"), 8, 0, sym("off")],
                                    vec![sym("$x23"), sym("off"), vec![sym("$x6"), vec![sym("and"), sym("e"), -8], 32]]
                                ],
                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("in_a")], sym("k"), 8, 0, 0]
                            ]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ],
                    vec![sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                    vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                    vec![sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                    vec![sym("ret"), sym("base")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_dec_at",
            vec![vec![sym("$x7"), sym("e"), sym("dst")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x8"),
                vec![sym("msg"), vec![sym("and"), sym("e"), -8], sym("root"), vec![sym("$x6"), sym("msg"), 24]],
                vec![sym("call-void"), "rt_w2p_msg_free", sym("msg")],
                vec![
                    sym("$x14"),
                    vec![
                        sym("and"),
                        vec![sym("<"), sym("root"), 0],
                        vec![sym("!="), vec![sym("and"), sym("root"), 7], 0]
                    ],
                    vec![
                        sym("i64->val"),
                        vec![sym("+"), sym("root"), vec![sym("xor"), sym("dst"), -9223372036854775808]]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), sym("root")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pmap_vec_dec_direct",
            vec![vec![sym("$x7"), sym("arr"), sym("n")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w2p_pool_rec_set", sym("arr"), sym("n")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                    vec![
                        sym("$x2"),
                        sym("off"),
                        vec![sym("call"), "rt_w2p_pool_decode_par", sym("arr"), sym("n")],
                        sym("k"),
                        0
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("off"),
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("n")],
                        vec![
                            sym("$x9"),
                            vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                            vec![
                                sym("$x12"),
                                vec![sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                                vec![
                                    sym("$x9"),
                                    vec![sym("sz"), vec![sym("$x6"), vec![sym("and"), sym("e"), -8], 32]],
                                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0, 5],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_at", sym("e"), sym("off")]]],
                                        vec![
                                            sym("call-void"),
                                            "rt_rem_slot",
                                            vec![
                                                sym("+"),
                                                vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                                                vec![sym("+"), 16, vec![sym("shl"), sym("k"), 3]]
                                            ],
                                            vec![sym("val->i64"), sym("dv")]
                                        ]
                                    ],
                                    vec![sym("$x23"), sym("off"), sym("sz")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ]
                ],
                vec![sym("set!"), sym("k"), 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("n")],
                    vec![
                        sym("$x9"),
                        vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("e"), 5],
                            vec![
                                sym("let"),
                                vec![vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("e"), 0]]],
                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0, 5],
                                vec![
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    vec![
                                        sym("+"),
                                        vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                                        vec![sym("+"), 16, vec![sym("shl"), sym("k"), 3]]
                                    ],
                                    vec![sym("val->i64"), sym("dv")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![sym("call"), "rt_w2p_pool_rec_clear"],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pmap_vec_put_chunk",
            vec![vec![sym("out"), sym("val")], vec![sym("subv"), sym("val")], vec![sym("lo"), sym("i64")]],
            sym("->"),
            None,
            vec![
                sym("$x9"),
                vec![
                    sym("sn"),
                    vec![
                        sym("load"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("subv")], 5]],
                        8
                    ],
                    sym("si"),
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("si"), sym("sn")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("el"),
                                sym("val"),
                                vec![
                                    sym("loadx"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("subv")], 5]],
                                    sym("si"),
                                    8,
                                    16
                                ]
                            ]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![
                                sym("+"),
                                vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                                vec![sym("+"), 16, vec![sym("shl"), vec![sym("+"), sym("lo"), sym("si")], 3]]
                            ],
                            vec![sym("val->i64"), sym("el")]
                        ]
                    ],
                    vec![sym("set!"), sym("si"), vec![sym("+"), sym("si"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pmap_vec_dec_chunks",
            vec![vec![sym("$x7"), sym("arr"), sym("nchunks"), sym("n")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w2p_pool_rec_set", sym("arr"), sym("nchunks")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                    vec![
                        sym("$x2"),
                        sym("off"),
                        vec![sym("call"), "rt_w2p_pool_decode_par", sym("arr"), sym("nchunks")],
                        sym("ci"),
                        0
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("off"),
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("ci"), sym("nchunks")],
                        vec![
                            sym("$x9"),
                            vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0]],
                            vec![
                                sym("$x12"),
                                vec![sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                                vec![
                                    sym("$x9"),
                                    vec![sym("sz"), vec![sym("$x6"), vec![sym("and"), sym("e"), -8], 32]],
                                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0, 5],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("subv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_at", sym("e"), sym("off")]]],
                                        vec![
                                            sym("call-void"),
                                            "rt_w2p_pmap_vec_put_chunk",
                                            sym("out"),
                                            sym("subv"),
                                            vec![sym("udiv"), vec![sym("*"), sym("ci"), sym("n")], sym("nchunks")]
                                        ]
                                    ],
                                    vec![sym("$x23"), sym("off"), sym("sz")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("ci"), vec![sym("+"), sym("ci"), 1]]
                    ]
                ],
                vec![sym("set!"), sym("ci"), 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("ci"), sym("nchunks")],
                    vec![
                        sym("$x9"),
                        vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("e"), 5],
                            vec![
                                sym("let"),
                                vec![vec![sym("subv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("e"), 0]]],
                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0, 5],
                                vec![
                                    sym("call-void"),
                                    "rt_w2p_pmap_vec_put_chunk",
                                    sym("out"),
                                    sym("subv"),
                                    vec![sym("udiv"), vec![sym("*"), sym("ci"), sym("n")], sym("nchunks")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("ci"), vec![sym("+"), sym("ci"), 1]]
                ],
                vec![sym("call"), "rt_w2p_pool_rec_clear"],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (sub-part 17.1).
// local
fn xa_air_rt_w2p_pool_g_17_s1() -> Val {
    xa_std_parse_lisp("$x9(is_list 0 n 0 wx(val->i64 xs))(if(==(and wx 7)1)(let((cur val xs))(set! is_list 1)(while(!=(val->i64 cur)7)(if(!=(and(val->i64 cur)7)1)(progn(call-void\"rt_err_pair\")(ret(nil))))(set! n(+ n 1))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16))))(if(==(and wx 7)5)($x9(sub(and(load i64(i64->ptr(- wx 5))0)248))(if(or(== sub 104)(== sub 136)(== sub 56)(== sub 88)(== sub 184)(== sub 248))(set! n(load i64(i64->ptr(- wx 5))8))(progn(call-void\"rt_err_type\")(ret(nil)))))(progn(call-void\"rt_err_type\")(ret(nil)))))(if(== n 0)(ret init))(impl(wasm32(let*(($x2 k0(shr n 5)nchunks(if(< k0 1)1(if(> k0 4096)4096 k0))c 0 idx 0)(cur val xs)(total val init))(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks))(cacc val init))(while(< idx hi)(let((el val(nil)))(if(!= is_list 0)(progn(set! el(load val(i64->ptr(-(val->i64 cur)1))8))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16)))(set! el(call\"rt_w2p_coll_elem\"xs idx)))(let((mv val(if(==(tc-load arena-depth)0)(call-clo map_fn el)(call\"rt_w2p_wasm_call1\"map_fn el))))(set! cacc(if(==(tc-load arena-depth)0)(call-clo combine cacc mv)(call\"rt_w2p_wasm_call2\"combine cacc mv)))))(set! idx(+ idx 1)))(if(== c 0)($x10 total cacc total(if(==(tc-load arena-depth)0)(call-clo combine total cacc)(call\"rt_w2p_wasm_call2\"combine total cacc)))))(set! c(+ c 1)))(ret total)))(portable($x8(k0(shr n 5)nchunks(if(< k0 1)1(if(> k0 4096)4096 k0))use_pool 0 l0lk(sym-addr\"rt_pool_l0_lock\"))($x11(and(!=(tc-load sandbox)2)(!=(tc-load non-main)2)(>= nchunks 2)(==(call\"rt_w2p_in_jit_call_p\")0))(call-void\"rt_w2p_enter_multicore\")(call-void\"rt_pool_ensure_init\")(if(>(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0)0)(let-mv((old i64)(ok b1))(cas i64(i64->ptr l0lk)0 0 1)($x11 ok(call-void\"rt_w2p_tc_lock_set\"4)(set! use_pool 1)))))($x12 use_pool(let((coll val xs))(if(!= is_list 0)(let((v val(call\"rt_w2p_alloc_vec_nil\"n))(c2 val xs)(i i64 0))(while(< i n)(let((hd val(load val(i64->ptr(-(val->i64 c2)1))8))(tl val(load val(i64->ptr(-(val->i64 c2)1))16)))(storex val(i64->ptr(-(val->i64 v)5))i 8 16 hd)(set! c2 tl))(set! i(+ i 1)))(set! coll v)))($x8(ctx(ptr->i64(alloca 24))job(call\"rt_w2p_pool_prep_job\"4 nchunks l0lk)in_a(load i64(i64->ptr job)32)c 0 prev 0)($x50 ctx 0 coll)($x50 ctx 8 combine)($x50 ctx 16 init)($x45 job 24 ctx)($x50 job 56 map_fn)(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks)))(storex i64(i64->ptr in_a)c 8 0($x28 prev 32 hi))(set! prev hi))(set! c(+ c 1)))(call-void\"rt_w2p_pool_run_l0\"job)($x8(out_a(load i64(i64->ptr job)40)mbytes(load i64(i64->ptr job)48)local_out(ptr->i64(alloca 1008))res_arr out_a)($x13 mbytes(progn(memcpy(i64->ptr local_out)(i64->ptr out_a)(shl nchunks 3))(set! res_arr local_out)))(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"l0lk)(let((tc0 i64(tc-load base)))($x45(+ tc0 69656)0($x12 mbytes job 0))($x45(+ tc0 69664)0 mbytes)($x45(+ tc0 69672)0 res_arr)($x45(+ tc0 69680)0 nchunks)($x45(+ tc0 69688)0 0))(let((cvec val(call\"rt_w2p_alloc_vec_nil\"nchunks))($x2 ci 0 errj -1)(err_msg val(nil)))(while(< ci nchunks)($x11(==(and(load-acq i64(i64->ptr(+ res_arr(shl ci 3)))0)7)3)(set! errj ci)(break))(let((dv val(call\"rt_w2p_pool_dec_out\"(loadx i64(i64->ptr res_arr)ci 8 0)0)))(storex i64(i64->ptr res_arr)ci 8 0 0)($x45(+(tc-load base)69688)0(+ ci 1))(call-void\"rt_rem_slot\"(+(-(val->i64 cvec)5)(+ 16(* ci 8)))(val->i64 dv)))(set! ci(+ ci 1)))(if(< errj 0)(progn($x12 mbytes(sys-void munmap job mbytes))(let((_clr i64(call\"rt_w2p_pool_rec_clear\")))(set! _clr 0)))(set! err_msg(call\"rt_w2p_pfold_take_err\"res_arr errj nchunks mbytes job)))(let((acc val(load val(i64->ptr(-(val->i64 cvec)5))16))(av2 val(call\"rt_w2p_alloc_vec_nil\"2))($x2 k 1 kend(if(< errj 0)nchunks errj)))(while(< k kend)(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 acc))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64(loadx val(i64->ptr(-(val->i64 cvec)5))k 8 16)))(set! acc(call\"rt_call_clo_task_vec\"combine av2))(set! k(+ k 1)))(if(>= errj 0)(let((emsg val(if(==(and(val->i64 err_msg)7)2)err_msg(call\"rt_b_format_sexp\"err_msg)))(av ptr(alloca 8)))(store val av 0 emsg)(call-void\"rt_b_error\"1 av)))(ret acc)))))))(let(($x2 c 0 idx 0)(cur val xs)(total val init)(av1 val(call\"rt_w2p_alloc_vec_nil\"1))(av2 val(call\"rt_w2p_alloc_vec_nil\"2)))(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks))(cacc val init))(while(< idx hi)(call-void\"rt_w1s_sb_tick\")(let((el val(nil)))(if(!= is_list 0)(progn(set! el(load val(i64->ptr(-(val->i64 cur)1))8))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16)))(set! el(call\"rt_w2p_coll_elem\"xs idx)))(call-void\"rt_rem_slot\"(+(-(val->i64 av1)5)16)(val->i64 el))(let((mv val(call\"rt_call_clo_task_vec\"map_fn av1)))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 cacc))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64 mv))(set! cacc(call\"rt_call_clo_task_vec\"combine av2))))(set! idx(+ idx 1)))(if(== c 0)(set! total cacc)(progn(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 total))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64 cacc))(set! total(call\"rt_call_clo_task_vec\"combine av2)))))(set! c(+ c 1)))(ret total)))))")
}

/// Compact Wave 2 parallel work-stealing pool routines (part 17).
// local
fn xa_air_rt_w2p_pool_g_17() -> Val {
    vec![
        append(
            vec![
                sym("routine"),
                "rt_b_pfold",
                vec![
                    vec![sym("map_fn"), sym("val")],
                    vec![sym("combine"), sym("val")],
                    vec![sym("init"), sym("val")],
                    vec![sym("xs"), sym("val")]
                ],
                sym("->"),
                vec![sym("val")]
            ],
            vec![
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("map_fn")], 7], 4],
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("combine")], 7], 4]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("impl"),
                    vec![sym("wasm32"), vec![sym("progn")]],
                    vec![
                        sym("portable"),
                        vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("map_fn")]],
                        vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("combine")]],
                        vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("init")]],
                        vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("xs")]]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("xs")], 7], vec![sym("ret"), sym("init")]],
                xa_air_rt_w2p_pool_g_17_s1()
            ]
        )
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 18).
// local
fn xa_air_rt_w2p_pool_g_18() -> Val {
    vec![vec![sym("routine"), "rt_b_par_run", vec![vec![sym("thunks"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("let"), vec![vec![sym("wt"), sym("i64"), vec![sym("val->i64"), sym("thunks")]]], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wt"), 7], 5],
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wt"), 5]], 0],
                    248
                ],
                104
            ]
        ],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret"), vec![None]]]
    ], vec![
        sym("impl"),
        vec![sym("wasm32"), vec![sym("progn")]],
        vec![sym("portable"), vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", sym("wt")]]
    ], vec![sym("$x9"), vec![
        sym("n"),
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wt"), 5]], 8],
        sym("i"),
        0
    ], vec![
        sym("while"),
        vec![sym("<"), sym("i"), sym("n")],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("th"),
                    sym("val"),
                    vec![
                        sym("loadx"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunks")], 5]],
                        sym("i"),
                        8,
                        16
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("th")], 7], 4],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
            ]
        ],
        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
    ], vec![
        sym("if"),
        vec![sym("=="), sym("n"), 0],
        vec![sym("ret"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 0]]
    ], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let"),
            vec![
                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                vec![sym("k"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("k"), sym("n")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("th"),
                            sym("val"),
                            vec![
                                sym("loadx"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunks")], 5]],
                                sym("k"),
                                8,
                                16
                            ]
                        ],
                        vec![
                            sym("rv"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("call-clo"), sym("th")],
                                vec![sym("call"), "rt_w2p_wasm_call0", sym("th")]
                            ]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_rem_slot",
                        vec![
                            sym("+"),
                            vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                            vec![sym("+"), 16, vec![sym("shl"), sym("k"), 3]]
                        ],
                        vec![sym("val->i64"), sym("rv")]
                    ]
                ],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
            ],
            vec![sym("ret"), sym("out")]
        ]
    ], vec![sym("portable"), vec![sym("if"), vec![
        sym("and"),
        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
        vec![sym(">"), sym("n"), 1],
        vec![sym("=="), vec![sym("call"), "rt_w2p_in_jit_call_p"], 0]
    ], vec![sym("if"), vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 2], vec![
        sym("$x9"),
        vec![sym("l0lk"), vec![sym("sym-addr"), "rt_pool_l0_lock"]],
        vec![sym("call-void"), "rt_w2p_enter_multicore"],
        vec![sym("call-void"), "rt_pool_ensure_init"],
        vec![
            sym("if"),
            vec![
                sym(">"),
                vec![
                    sym("load-acq"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                    0
                ],
                0
            ],
            vec![
                sym("let-mv"),
                vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                vec![
                    sym("$x11"),
                    sym("ok"),
                    vec![sym("call-void"), "rt_w2p_tc_lock_set", 4],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("job"),
                            vec![sym("call"), "rt_w2p_pool_prep_job", 1, sym("n"), sym("l0lk")],
                            sym("in_a"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32],
                            sym("k"),
                            0
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("n")],
                            vec![
                                sym("storex"),
                                sym("val"),
                                vec![sym("i64->ptr"), sym("in_a")],
                                sym("k"),
                                8,
                                0,
                                vec![
                                    sym("loadx"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunks")], 5]],
                                    sym("k"),
                                    8,
                                    16
                                ]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("out_a"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40],
                                sym("mbytes"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48],
                                sym("local_out"),
                                vec![sym("ptr->i64"), vec![sym("alloca"), 1008]],
                                sym("res_arr"),
                                sym("out_a")
                            ],
                            vec![
                                sym("$x13"),
                                sym("mbytes"),
                                vec![
                                    sym("progn"),
                                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("local_out")], vec![sym("i64->ptr"), sym("out_a")], vec![sym("shl"), sym("n"), 3]],
                                    vec![sym("set!"), sym("res_arr"), sym("local_out")]
                                ]
                            ],
                            vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                            vec![sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                            vec![
                                sym("call-void"),
                                "rt_w2p_pool_check_traps",
                                sym("res_arr"),
                                sym("n"),
                                vec![sym("$x12"), sym("mbytes"), 1, 0],
                                sym("job"),
                                0
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("tc0"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                                vec![
                                    sym("$x45"),
                                    vec![sym("+"), sym("tc0"), 69656],
                                    0,
                                    vec![sym("$x12"), sym("mbytes"), sym("job"), 0]
                                ],
                                vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69664], 0, sym("mbytes")],
                                vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69672], 0, sym("res_arr")],
                                vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69680], 0, sym("n")],
                                vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69688], 0, 0]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                                    vec![sym("m"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("m"), sym("n")],
                                    vec![sym("let"), vec![vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("m"), 8, 0], 0]]], vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("m"), 8, 0, 0], vec![sym("$x45"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69688], 0, vec![sym("+"), sym("m"), 1]], vec![sym("call-void"), "rt_rem_slot", vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 5], vec![sym("+"), 16, vec![sym("*"), sym("m"), 8]]], vec![sym("val->i64"), sym("dv")]]],
                                    vec![sym("set!"), sym("m"), vec![sym("+"), sym("m"), 1]]
                                ],
                                vec![sym("$x12"), sym("mbytes"), vec![sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("tc1"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                                    vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69656], 0, 0],
                                    vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69664], 0, 0],
                                    vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69672], 0, 0],
                                    vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69680], 0, 0],
                                    vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69688], 0, 0]
                                ],
                                vec![sym("ret"), sym("out")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![sym("if"), vec![
        sym("and"),
        vec![sym("=="), vec![sym("$x6"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69632], 0], 0],
        vec![sym("<="), sym("n"), 16]
    ], vec![sym("$x9"), vec![sym("l1lk"), vec![sym("sym-addr"), "rt_pool_l1_lock"]], vec![
        sym("let-mv"),
        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
        vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("l1lk")], 0, 0, 1],
        vec![
            sym("$x11"),
            sym("ok"),
            vec![sym("call-void"), "rt_w2p_tc_lock_set", 8],
            vec![
                sym("let*"),
                vec![
                    vec![sym("j1"), sym("i64"), vec![sym("sym-addr"), "rt_pool_l1_inline_job"]],
                    vec![sym("j1p"), sym("ptr"), vec![sym("i64->ptr"), sym("j1")]],
                    vec![
                        sym("$x2"),
                        sym("in_a"),
                        vec![sym("+"), sym("j1"), 64],
                        sym("out_a"),
                        vec![sym("+"), sym("j1"), 192],
                        sym("save_buf"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 3088]],
                        sym("local_out"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 128]],
                        sym("k"),
                        0
                    ]
                ],
                vec![
                    sym("$x3"),
                    sym("j1p"),
                    0,
                    1,
                    8,
                    sym("n"),
                    16,
                    0,
                    24,
                    0,
                    32,
                    sym("in_a"),
                    40,
                    sym("out_a"),
                    48,
                    0
                ],
                vec![sym("store"), sym("val"), sym("j1p"), 56, vec![None]],
                vec![
                    sym("memset"),
                    vec![sym("i64->ptr"), sym("out_a")],
                    vec![sym("trunc"), sym("i8"), 0],
                    vec![sym("shl"), sym("n"), 3]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("n")],
                    vec![
                        sym("storex"),
                        sym("val"),
                        vec![sym("i64->ptr"), sym("in_a")],
                        sym("k"),
                        8,
                        0,
                        vec![
                            sym("loadx"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunks")], 5]],
                            sym("k"),
                            8,
                            16
                        ]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![sym("call-void"), "rt_w2p_pool_enter_steal", sym("save_buf"), 1],
                vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_l1_done"], 0, 0],
                vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_l1_job"], 0, sym("j1")],
                vec![
                    sym("xadd"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_wake_seq"]],
                    0,
                    1
                ],
                vec![
                    sym("sys-void"),
                    sym("futex"),
                    vec![sym("sym-addr"), "rt_pool_wake_seq"],
                    129,
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                        0
                    ],
                    0,
                    0,
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![sym("idx"), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("j1")], 16, 1]],
                        vec![sym("if"), vec![sym("u>="), sym("idx"), sym("n")], vec![sym("break")]],
                        vec![sym("call-void"), "rt_pool_exec_task", sym("j1"), sym("idx")],
                        vec![
                            sym("$x9"),
                            vec![sym("p1"), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_done"]], 0, 1]],
                            vec![sym("if"), vec![sym("u>="), vec![sym("+"), sym("p1"), 1], sym("n")], vec![sym("sys-void"), sym("futex"), vec![sym("sym-addr"), "rt_pool_l1_done"], 129, 2147483647, 0, 0, 0]]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("d"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_done"]], 0]
                        ],
                        vec![sym("if"), vec![sym("u>="), sym("d"), sym("n")], vec![sym("break")]],
                        vec![
                            sym("sys-void"),
                            sym("futex"),
                            vec![sym("sym-addr"), "rt_pool_l1_done"],
                            128,
                            sym("d"),
                            0,
                            0,
                            0
                        ]
                    ]
                ],
                vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_job"]], 0, 0],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("h"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_helpers"]], 0]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("h"), 0], vec![sym("break")]],
                        vec![
                            sym("sys-void"),
                            sym("futex"),
                            vec![sym("sym-addr"), "rt_pool_l1_helpers"],
                            128,
                            sym("h"),
                            0,
                            0,
                            0
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_pool_exit_steal", sym("save_buf")],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), sym("local_out")],
                    vec![sym("i64->ptr"), sym("out_a")],
                    vec![sym("shl"), sym("n"), 3]
                ],
                vec![sym("call-void"), "rt_w2p_tc_lock_clr", 8],
                vec![sym("call-void"), "rt_spin_unlock", sym("l1lk")],
                vec![sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("n"), 0, 0, 0],
                vec![
                    sym("let"),
                    vec![vec![sym("tc0"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                    vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69656], 0, 0],
                    vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69664], 0, 0],
                    vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69672], 0, sym("local_out")],
                    vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69680], 0, sym("n")],
                    vec![sym("$x45"), vec![sym("+"), sym("tc0"), 69688], 0, 0]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                        vec![sym("m"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("m"), sym("n")],
                        vec![
                            sym("let"),
                            vec![vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("local_out")], sym("m"), 8, 0], 0]]],
                            vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("local_out")], sym("m"), 8, 0, 0],
                            vec![sym("$x45"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69688], 0, vec![sym("+"), sym("m"), 1]],
                            vec![sym("call-void"), "rt_rem_slot", vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 5], vec![sym("+"), 16, vec![sym("*"), sym("m"), 8]]], vec![sym("val->i64"), sym("dv")]]
                        ],
                        vec![sym("set!"), sym("m"), vec![sym("+"), sym("m"), 1]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("tc1"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                        vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69672], 0, 0],
                        vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69680], 0, 0],
                        vec![sym("$x45"), vec![sym("+"), sym("tc1"), 69688], 0, 0]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ]
    ]]]]], vec![
        sym("let"),
        vec![
            vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
            vec![sym("k"), sym("i64"), 0]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("k"), sym("n")],
            vec![sym("call-void"), "rt_w1s_sb_tick"],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("th"),
                        sym("val"),
                        vec![
                            sym("loadx"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunks")], 5]],
                            sym("k"),
                            8,
                            16
                        ]
                    ],
                    vec![sym("rv"), sym("val"), vec![sym("call"), "rt_call_clo_task", sym("th"), 0, 0]]
                ],
                vec![
                    sym("call-void"),
                    "rt_rem_slot",
                    vec![
                        sym("+"),
                        vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                        vec![sym("+"), 16, vec![sym("*"), sym("k"), 8]]
                    ],
                    vec![sym("val->i64"), sym("rv")]
                ]
            ],
            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
        ],
        vec![sym("ret"), sym("out")]
    ]]]]]]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 19).
// local
fn xa_air_rt_w2p_pool_g_19() -> Val {
    vec![vec![sym("routine"), "rt_b_future", vec![vec![sym("thunk"), sym("val")]], sym("->"), vec![sym("val")], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("thunk")], 7], 4],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
    ], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let"),
            vec![vec![sym("fp"), sym("i64"), vec![sym("call"), "rt_alloc", 24]]],
            vec![sym("$x45"), sym("fp"), 0, 6320],
            vec![sym("$x45"), sym("fp"), 16, 1],
            vec![
                sym("call-void"),
                "rt_rem_slot",
                vec![sym("+"), sym("fp"), 8],
                vec![sym("val->i64"), sym("thunk")]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("fp"), 5]]]
        ]
    ], vec![sym("portable"), vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("thunk")]], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("!="), vec![sym("call"), "rt_w2p_in_jit_call_p"], 0]
        ],
        vec![
            sym("let"),
            vec![vec![sym("fp"), sym("i64"), vec![sym("call"), "rt_alloc", 24]]],
            vec![sym("$x45"), sym("fp"), 0, 6320],
            vec![sym("$x45"), sym("fp"), 16, 1],
            vec![
                sym("call-void"),
                "rt_rem_slot",
                vec![sym("+"), sym("fp"), 8],
                vec![sym("val->i64"), sym("thunk")]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("fp"), 5]]]
        ]
    ], vec![sym("call-void"), "rt_w2p_enter_multicore"], vec![sym("call-void"), "rt_pool_ensure_init"], vec![
        sym("$x13"),
        vec![
            sym("load-acq"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
            0
        ],
        vec![
            sym("let"),
            vec![vec![sym("fp"), sym("i64"), vec![sym("call"), "rt_alloc", 24]]],
            vec![sym("$x45"), sym("fp"), 0, 6320],
            vec![sym("$x45"), sym("fp"), 16, 1],
            vec![
                sym("call-void"),
                "rt_rem_slot",
                vec![sym("+"), sym("fp"), 8],
                vec![sym("val->i64"), sym("thunk")]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("fp"), 5]]]
        ]
    ], vec![sym("call-void"), "rt_w2p_fut_gc_pressure"], vec![sym("let*"), vec![
        vec![sym("fp0"), sym("i64"), vec![sym("call"), "rt_alloc", 24]],
        vec![sym("fval"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("fp0"), 5]]]
    ], vec![sym("$x45"), sym("fp0"), 0, 6320], vec![sym("$x50"), sym("fp0"), 8, vec![None]], vec![sym("$x45"), sym("fp0"), 16, 1], vec![
        sym("let*"),
        vec![
            vec![
                sym("cp"),
                sym("ptr"),
                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunk")], 4]]
            ],
            vec![
                sym("$x2"),
                sym("fn_p"),
                vec![sym("load"), sym("i64"), sym("cp"), 8],
                sym("ar"),
                vec![sym("load"), sym("i64"), sym("cp"), 16],
                sym("nenv"),
                vec![sym("load"), sym("i64"), sym("cp"), 24]
            ],
            vec![sym("sv"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 32]],
            vec![sym("env_msg"), sym("i64"), 0]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym(">"), sym("nenv"), 0],
                vec![sym("!="), vec![sym("val->i64"), sym("sv")], 7]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("acc"), sym("val"), vec![None]],
                    vec![sym("i"), sym("i64"), vec![sym("-"), sym("nenv"), 1]]
                ],
                vec![
                    sym("while"),
                    vec![sym(">="), sym("i"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ev"),
                                sym("val"),
                                vec![
                                    sym("loadx"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunk")], 4]],
                                    sym("i"),
                                    8,
                                    40
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("ev"), sym("acc")]]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("-"), sym("i"), 1]]
                ],
                vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("sv"), sym("acc")]],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("em"), sym("i64")], vec![sym("es"), sym("i64")]],
                    vec![sym("call"), "rt_w2p_xfer_pack", sym("acc")],
                    vec![sym("$x13"), sym("em"), vec![sym("call-void"), "rt_w2p_xfer_raise", sym("es")]],
                    vec![sym("set!"), sym("env_msg"), sym("em")]
                ]
            ]
        ],
        vec![
            sym("$x9"),
            vec![sym("blk"), vec![sym("call"), "rt_w2p_msg_alloc", 0]],
            vec![
                sym("$x13"),
                sym("blk"),
                vec![
                    sym("progn"),
                    vec![sym("$x12"), sym("env_msg"), vec![sym("call-void"), "rt_w2p_msg_free", sym("env_msg")]],
                    vec![sym("call-void"), "rt_gc_oom"],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("blk")]]],
                vec![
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
                    vec![sym("tc-load"), sym("base")],
                    56,
                    2,
                    64,
                    0,
                    72,
                    0
                ]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("wreg"),
                    vec![
                        sym("call"),
                        "rt_w1s_fut_weak_reg",
                        vec![sym("-"), vec![sym("val->i64"), sym("fval")], 5],
                        sym("blk"),
                        0
                    ],
                    sym("flk"),
                    vec![sym("sym-addr"), "rt_pool_fut_lock"],
                    sym("pushed"),
                    0
                ],
                vec![
                    sym("$x12"),
                    sym("wreg"),
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_spin_lock", sym("flk")],
                        vec![sym("call-void"), "rt_w2p_tc_lock_set", 32],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("ring"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_ring"]], 0]
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("=="), sym("ring"), 0],
                                vec![sym("set!"), sym("ring"), vec![sym("call"), "rt_perm_alloc_try", 2048]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("ring"), 0],
                                    vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_fut_ring"], 0, sym("ring")]
                                ]
                            ],
                            vec![
                                sym("$x12"),
                                sym("ring"),
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("hd"),
                                        vec![sym("$x6"), vec![sym("sym-addr"), "rt_pool_fut_head"], 0],
                                        sym("tl"),
                                        vec![sym("$x6"), vec![sym("sym-addr"), "rt_pool_fut_tail"], 0]
                                    ],
                                    vec![
                                        sym("$x11"),
                                        vec![sym("<"), vec![sym("-"), sym("tl"), sym("hd")], 256],
                                        vec![
                                            sym("storex"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("ring")],
                                            vec![sym("and"), sym("tl"), 255],
                                            8,
                                            0,
                                            sym("blk")
                                        ],
                                        vec![sym("$x48"), vec![sym("sym-addr"), "rt_pool_fut_tail"], 0, vec![sym("+"), sym("tl"), 1]],
                                        vec![sym("set!"), sym("pushed"), 1]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                        vec![sym("call-void"), "rt_spin_unlock", sym("flk")]
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("pushed"),
                    vec![
                        sym("progn"),
                        vec![sym("$x48"), vec![sym("-"), vec![sym("val->i64"), sym("fval")], 5], 16, sym("blk")],
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_wake_seq"]],
                            0,
                            1
                        ],
                        vec![sym("sys-void"), sym("futex"), vec![sym("sym-addr"), "rt_pool_wake_seq"], 129, 1, 0, 0, 0],
                        vec![sym("ret"), sym("fval")]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("wreg"), 0],
                            vec![sym("call-void"), "rt_w1s_fut_weak_unreg", sym("blk")]
                        ],
                        vec![
                            sym("$x3"),
                            vec![sym("i64->ptr"), sym("blk")],
                            8,
                            vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096],
                            16,
                            0
                        ],
                        vec![sym("call-void"), "rt_w2p_msg_free", sym("blk")],
                        vec![sym("$x12"), sym("env_msg"), vec![sym("call-void"), "rt_w2p_msg_free", sym("env_msg")]],
                        vec![
                            sym("let"),
                            vec![vec![sym("fp"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("fval")], 5]]],
                            vec![
                                sym("call-void"),
                                "rt_rem_slot",
                                vec![sym("+"), sym("fp"), 8],
                                vec![sym("val->i64"), sym("thunk")]
                            ],
                            vec![sym("$x48"), sym("fp"), 16, 1],
                            vec![sym("ret"), sym("fval")]
                        ]
                    ]
                ]
            ]
        ]
    ]]]]], vec![
        sym("routine"),
        "rt_b_futurep",
        vec![vec![sym("x"), sym("val")]],
        sym("val"),
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 5], vec![sym("ret"), vec![None]]],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("and"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                        248
                    ],
                    176
                ],
                vec![sym("ret"), vec![sym("true")]]
            ],
            vec![sym("ret"), vec![None]]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_fut_gc_pressure",
        None,
        sym("->"),
        None,
        vec![
            sym("$x9"),
            vec![
                sym("tab"),
                vec![sym("$x6"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69720], 0],
                sym("sb"),
                vec![sym("tc-load"), sym("sandbox")]
            ],
            vec![sym("if"), vec![sym("=="), sym("tab"), 0], vec![sym("ret")]],
            vec![
                sym("$x9"),
                vec![
                    sym("flen"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8],
                    sym("fhd"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 24]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("sb"), 1],
                        vec![sym("!="), sym("sb"), 2],
                        vec![sym(">="), sym("flen"), 64],
                        vec![sym(">="), sym("flen"), vec![sym("shl"), vec![sym("shr"), sym("fhd"), 32], 1]]
                    ],
                    vec![sym("progn"), vec![sym("tc-store"), sym("is-major"), 1], vec![sym("call-void"), "rt_gc_entry"]]
                ]
            ]
        ],
        vec![sym("call-void"), "rt_w2p_fut_drain_dead", vec![sym("tc-load"), sym("base")]]
    ], vec![
        sym("routine"),
        "rt_w2p_hold_gc_pressure",
        None,
        sym("->"),
        None,
        vec![
            sym("let"),
            vec![vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("!="), sym("sb"), 1], vec![sym("!="), sym("sb"), 2]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("stats"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69704]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>="), vec![sym("load"), sym("i64"), sym("stats"), 0], 134217728],
                            vec![sym("u>="), vec![sym("load"), sym("i64"), sym("stats"), 8], 256]
                        ],
                        vec![sym("progn"), vec![sym("tc-store"), sym("is-major"), 1], vec![sym("call-void"), "rt_gc_entry"]]
                    ]
                ]
            ]
        ],
        vec![sym("tailcall"), "rt_w2p_fut_gc_pressure"]
    ], vec![
        sym("routine"),
        "rt_w2p_fut_can_cache",
        vec![vec![sym("$x7"), sym("fobj"), sym("blk")]],
        sym("i64"),
        vec![
            sym("let"),
            vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
            vec![sym("if"), vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0], vec![sym("ret"), 0]],
            vec![sym("$x12"), vec![sym("$x6"), vec![sym("+"), sym("tc"), 69632], 0], vec![sym("ret"), 0]],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("blk"), 0],
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 48], sym("tc")],
                        vec![
                            sym("!="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("blk"), 64]], 0],
                            0
                        ]
                    ]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                    vec![sym("oe"), sym("i64"), vec![sym("tc-load"), sym("old-end")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("ns"), 0],
                            vec![sym("u>="), sym("fobj"), sym("ns")],
                            vec![sym("u<"), sym("fobj"), sym("ne")]
                        ],
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("os"), 0],
                            vec![sym("u>="), sym("fobj"), sym("os")],
                            vec![sym("u<"), sym("fobj"), sym("oe")]
                        ]
                    ],
                    vec![sym("ret"), 1]
                ]
            ],
            vec![sym("ret"), 0]
        ]
    ]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 20).
// local
fn xa_air_rt_w2p_pool_g_20() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w2p_fut_cache_and_free",
        vec![
            vec![sym("fut"), sym("val")],
            vec![sym("res"), sym("val")],
            vec![sym("$x7"), sym("blk"), sym("is_err")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let"),
            vec![vec![sym("fobj0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("fut")], 5]]],
            vec![
                sym("$x13"),
                vec![sym("call"), "rt_w2p_fut_can_cache", sym("fobj0"), sym("blk")],
                vec![sym("ret"), sym("res")]
            ],
            vec![
                sym("$x9"),
                vec![sym("flk"), vec![sym("sym-addr"), "rt_pool_fut_lock"], sym("freed"), 0],
                vec![sym("call-void"), "rt_spin_lock", sym("flk")],
                vec![sym("call-void"), "rt_w2p_tc_lock_set", 32],
                vec![
                    sym("let"),
                    vec![vec![sym("fobj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("fut")], 5]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![
                                sym("=="),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("fobj")], 16],
                                sym("blk")
                            ],
                            vec![
                                sym("=="),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("blk"), 64]], 0],
                                0
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_rem_slot",
                                vec![sym("+"), sym("fobj"), 8],
                                vec![sym("val->i64"), sym("res")]
                            ],
                            vec![sym("$x48"), sym("fobj"), 16, vec![sym("if"), vec![sym("=="), sym("is_err"), 0], 0, 2]],
                            vec![sym("set!"), sym("freed"), 1]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                vec![sym("call-void"), "rt_spin_unlock", sym("flk")],
                vec![
                    sym("$x11"),
                    vec![sym("!="), sym("freed"), 0],
                    vec![sym("call-void"), "rt_w1s_fut_weak_unreg", sym("blk")],
                    vec![sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ]
    ], vec![sym("routine"), "rt_b_force", vec![vec![sym("fut"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("fut")]]],
            vec![
                sym("$x11"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                            248
                        ],
                        176
                    ]
                ],
                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_not_fut"]],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("st"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 16]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("st"), 0],
                    vec![
                        sym("ret"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("=="), sym("st"), 2],
                    vec![
                        sym("call-void"),
                        "rt_fatal_str",
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                    ],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("th"),
                            sym("val"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                        ],
                        vec![
                            sym("rv"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("call-clo"), sym("th")],
                                vec![sym("call"), "rt_w2p_wasm_call0", sym("th")]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("fobj"),
                            vec![sym("-"), vec![sym("val->i64"), sym("fut")], 5],
                            sym("ns"),
                            vec![sym("tc-load"), sym("nursery-start")],
                            sym("ne"),
                            vec![sym("tc-load"), sym("nursery-end")],
                            sym("os"),
                            vec![sym("tc-load"), sym("old-start")],
                            sym("oe"),
                            vec![sym("tc-load"), sym("old-end")]
                        ],
                        vec![
                            sym("$x11"),
                            vec![
                                sym("or"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("ns"), 0],
                                    vec![sym("u>="), sym("fobj"), sym("ns")],
                                    vec![sym("u<"), sym("fobj"), sym("ne")]
                                ],
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("os"), 0],
                                    vec![sym("u>="), sym("fobj"), sym("os")],
                                    vec![sym("u<"), sym("fobj"), sym("oe")]
                                ]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_rem_slot",
                                vec![sym("+"), sym("fobj"), 8],
                                vec![sym("val->i64"), sym("rv")]
                            ],
                            vec![sym("$x45"), sym("fobj"), 16, 0]
                        ]
                    ],
                    vec![sym("ret"), sym("rv")]
                ]
            ]
        ]
    ], vec![sym("portable"), vec![sym("call-void"), "rt_w2p_fut_drain_dead", vec![sym("tc-load"), sym("base")]], vec![sym("let"), vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("fut")]]], vec![
        sym("$x11"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                    248
                ],
                176
            ]
        ],
        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_not_fut"]],
        vec![sym("ret"), vec![None]]
    ], vec![
        sym("let"),
        vec![
            vec![
                sym("st"),
                sym("i64"),
                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 16]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("st"), 0],
            vec![
                sym("ret"),
                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("st"), 2],
            vec![
                sym("let"),
                vec![vec![sym("av"), sym("ptr"), vec![sym("alloca"), 8]]],
                vec![
                    sym("store"),
                    sym("val"),
                    sym("av"),
                    0,
                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                ],
                vec![sym("call-void"), "rt_b_error", 1, sym("av")],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("st"), 1],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("th"),
                        sym("val"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                    ],
                    vec![sym("rv"), sym("val"), vec![sym("call"), "rt_call_clo_task", sym("th"), 0, 0]],
                    vec![sym("fobj0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("fut")], 5]]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("call"), "rt_w2p_fut_can_cache", sym("fobj0"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("flk"), sym("i64"), vec![sym("sym-addr"), "rt_pool_fut_lock"]]],
                        vec![sym("call-void"), "rt_spin_lock", sym("flk")],
                        vec![sym("call-void"), "rt_w2p_tc_lock_set", 32],
                        vec![
                            sym("let"),
                            vec![vec![sym("fobj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("fut")], 5]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("fobj")], 16], 1],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("call-void"),
                                        "rt_rem_slot",
                                        vec![sym("+"), sym("fobj"), 8],
                                        vec![sym("val->i64"), sym("rv")]
                                    ],
                                    vec![sym("$x48"), sym("fobj"), 16, 0]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                        vec![sym("call-void"), "rt_spin_unlock", sym("flk")]
                    ]
                ],
                vec![sym("ret"), sym("rv")]
            ]
        ],
        vec![
            sym("$x8"),
            vec![
                sym("blk"),
                sym("st"),
                sym("bst"),
                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0]
            ],
            vec![
                sym("$x13"),
                sym("bst"),
                vec![
                    sym("progn"),
                    vec![
                        sym("$x11"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_sb_fut"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                        vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0, 0, 1],
                        vec![
                            sym("if"),
                            sym("ok"),
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("saved_sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                                    vec![sym("rv"), sym("val"), vec![None]]
                                ],
                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("blk"), 56]], 0, 1],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("saved_sb"), 3],
                                    vec![
                                        sym("$x8"),
                                        vec![
                                            sym("tc"),
                                            vec![sym("tc-load"), sym("base")],
                                            sym("prev_blk"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69696]], 0]
                                        ],
                                        vec![sym("$x45"), sym("blk"), 72, sym("prev_blk")],
                                        vec![sym("$x45"), vec![sym("+"), sym("tc"), 69696], 0, sym("blk")],
                                        vec![
                                            sym("set!"),
                                            sym("rv"),
                                            vec![sym("call"), "rt_w2p_exec_future_inline_try", sym("blk"), sym("prev_blk")]
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("tc-store"), sym("sandbox"), 0],
                                        vec![sym("set!"), sym("rv"), vec![sym("call"), "rt_pool_exec_future", sym("blk")]],
                                        vec![sym("tc-store"), sym("sandbox"), sym("saved_sb")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0], 3],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("err_v"),
                                                sym("val"),
                                                vec![sym("call"), "rt_w2p_pool_dec_out", vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40], 1]
                                            ],
                                            vec![
                                                sym("emsg"),
                                                sym("val"),
                                                vec![sym("if"), vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("err_v")], 7], 2], sym("err_v"), vec![sym("call"), "rt_b_format_sexp", sym("err_v")]]
                                            ]
                                        ],
                                        vec![sym("call"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("emsg"), sym("blk"), 1],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("av"), sym("ptr"), vec![sym("alloca"), 8]]],
                                            vec![sym("store"), sym("val"), sym("av"), 0, sym("emsg")],
                                            vec![sym("call-void"), "rt_b_error", 1, sym("av")],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("dv"),
                                            sym("val"),
                                            vec![
                                                sym("call"),
                                                "rt_w2p_pool_dec_out",
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40],
                                                1
                                            ]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("dv"), sym("blk"), 0]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("set!"),
                    sym("bst"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("bst"), 2], vec![sym("=="), sym("bst"), 3]],
                    vec![sym("break")]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_sb_fut"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![sym("sys-void"), sym("futex"), sym("blk"), 128, sym("bst"), 0, 0, 0]
            ],
            vec![
                sym("$x9"),
                vec![sym("enc"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("bst"), 2],
                    vec![
                        sym("let"),
                        vec![vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1]]],
                        vec![sym("tailcall"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("dv"), sym("blk"), 0]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("err_msg"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1]],
                        vec![
                            sym("emsg"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("err_msg")], 7], 2],
                                sym("err_msg"),
                                vec![sym("call"), "rt_b_format_sexp", sym("err_msg")]
                            ]
                        ]
                    ],
                    vec![sym("call"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("emsg"), sym("blk"), 1],
                    vec![
                        sym("let"),
                        vec![vec![sym("av"), sym("ptr"), vec![sym("alloca"), 8]]],
                        vec![sym("store"), sym("val"), sym("av"), 0, sym("emsg")],
                        vec![sym("call-void"), "rt_b_error", 1, sym("av")],
                        vec![sym("ret"), vec![None]]
                    ]
                ]
            ]
        ]
    ]]]]]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 21).
// local
fn xa_air_rt_w2p_pool_g_21() -> Val {
    xa_std_parse_lisp("(routine\"rt_w2p_wasm_arena_save\"((sbuf i64))-> nil(attrs noguard)(impl(wasm32($x11(== sbuf 0)(call-void\"rt_w2p_wasm_arena_unwind\"0)(ret))($x8(tc(tc-load base)d(tc-load arena-depth)cd(if(u> d 64)64 d))($x3(i64->ptr sbuf)0($x6(+ tc 70088)0)8 cd 16(tc-load arena-base)24(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))32(tc-load arena-epoch))(memcpy(i64->ptr(+ sbuf 40))(i64->ptr(+ tc 63424))(shl cd 5))(if(> cd 1)(memcpy(i64->ptr(+ sbuf 2088))(i64->ptr(+ tc 72192))(shl cd 3)))($x45(+ tc 70088)0 sbuf)(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store arena-epoch 0)(ret)))(portable(ret))))(routine\"rt_w2p_wasm_arena_restore\"((sbuf i64))-> nil(attrs noguard)(impl(wasm32($x8(tc(tc-load base)prev(load i64(i64->ptr sbuf)0)cd($x6 sbuf 8)abase($x6 sbuf 16)ep0($x6 sbuf 24)aep($x6 sbuf 32))($x45(+ tc 70088)0 prev)(memcpy(i64->ptr(+ tc 63424))(i64->ptr(+ sbuf 40))(shl cd 5))(if(> cd 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ sbuf 2088))(shl cd 3)))(tc-store arena-depth cd)(tc-store arena-epoch aep)($x13 cd(progn(tc-store arena-base 0)(ret)))(if(!=(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))ep0)($x9(ns(tc-load nursery-start)i 0)(while(< i cd)($x45(+(+ tc 63424)(shl i 5))0 ns)(set! i(+ i 1)))(tc-store arena-base ns))(tc-store arena-base abase))($x9(top(+(+ tc 63424)(shl(- cd 1)5)))($x45 top 16(or($x6 top 16)1)))(ret)))(portable(ret))))(routine\"rt_w2p_wasm_arena_unwind\"((limit_ssp i64))-> nil(attrs noguard)(impl(wasm32($x8(tc(tc-load base)node($x6(+ tc 70088)0))(while(and(!= node 0)(u< node limit_ssp))(call-void\"rt_w2p_wasm_arena_restore\"node)(set! node($x6(+ tc 70088)0)))(ret)))(portable(ret))))(routine\"rt_w2p_wasm_call0\"((th val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo th)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))(routine\"rt_w2p_wasm_call1\"((fn val)(a val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo fn a)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))(routine\"rt_w2p_wasm_call2\"((fn val)(a val)(b val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo fn a b)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))")
}

/// Raw compact work-stealing pool routine group for w2_par_pool.
// local
fn xa_air_rt_w2p_pool_raw() -> Val {
    append(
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
}

/// Public export returning Wave 2 parallel work-stealing pool Alien-S v2 routines (eagerly expanded).
pub fn xa_air_rt_w2p_pool_routines() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_pool_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Lazy work-stealing pool routines expanded on demand only when reachable.
pub fn xa_air_rt_w2p_pool_routines_lazy() -> Val {
    xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_pool_raw(), sym("w2p"), None, None)
}

