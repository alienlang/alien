// [Alien pure view (go) | 26 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }

// Compact Wave 2 parallel work-stealing pool routines (part 1).
// local
func xaAirRtW2pPoolG1() any {
	return xaStdParseLisp("(routine\"rt_w2p_in_jit_call_p\"nil i64(let((node i64(load i64(i64->ptr(+(tc-load base)400))0)))(while(!= node 0)(if(!=(load i64(i64->ptr(+ node 33554352))0)2)(ret 1))(set! node(load i64(i64->ptr(+ node 33554424))0)))(ret 0)))(routine\"rt_w2p_run_fresh_arena\"((th val)(direct i64))->(val)($x9(d(tc-load arena-depth))($x13 d(ret($x12 direct(call\"rt_w2p_call_clo_barrier\"th 0 0)(call-rt\"rt_b_xa_try\"th))))($x8(tc(tc-load base)cd(if(u> d 64)64 d)nb(shl cd 5)sbuf(ptr->i64(alloca 2560))abase(tc-load arena-base)aep(tc-load arena-epoch)ep0(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt)))(memcpy(i64->ptr sbuf)(i64->ptr(+ tc 63424))nb)(if(> cd 1)(memcpy(i64->ptr(+ sbuf 2048))(i64->ptr(+ tc 72192))(shl cd 3)))(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store arena-epoch 0)(let((res val($x12 direct(call\"rt_w2p_call_clo_barrier\"th 0 0)(call-rt\"rt_b_xa_try\"th))))(memcpy(i64->ptr(+ tc 63424))(i64->ptr sbuf)nb)(if(> cd 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ sbuf 2048))(shl cd 3)))(tc-store arena-depth cd)(tc-store arena-epoch aep)(if(!=(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))ep0)($x9(ns(tc-load nursery-start)i 0)(while(< i cd)($x45(+(+ tc 63424)(shl i 5))0 ns)(set! i(+ i 1)))(tc-store arena-base ns))(tc-store arena-base abase))($x9(top(+(+ tc 63424)(shl(- cd 1)5)))($x45 top 16(or($x6 top 16)1)))(ret res)))))(routine\"rt_w2p_try_fresh_arena\"((th val))->(val)(tailcall\"rt_w2p_run_fresh_arena\"th 0))(routine\"rt_w2p_task_fresh_arena\"((th val))->(val)($x16(==(tc-load sandbox)0)\"rt_w2p_run_fresh_arena\"th 1)(let*((res val(call\"rt_w2p_run_fresh_arena\"th 0))(rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24)))($x14(!=(call\"rt_w2p_is_ok_sym\"tag)0)payload)(call-void\"rt_fatal_str\"payload)(ret(nil))))(routine\"rt_w2p_task_vec_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(av val(load val sp 48)))(ret(call-rt\"rt_call_clo_vec\"fn av))))(routine\"rt_w2p_task_fresh_p\"nil i64(if(==(tc-load arena-depth)0)(ret 0))(let((sb i64(tc-load sandbox)))(ret(if(or(== sb 0)(== sb 3))1 0))))(routine\"rt_call_clo_task\"((clo val)($x7 argc argv_i))->(val)($x16(and(== argc 0)(!=(call\"rt_w2p_task_fresh_p\")0))\"rt_w2p_task_fresh_arena\"clo)(tailcall\"rt_w2p_call_clo_barrier\"clo argc argv_i))(routine\"rt_w2p_call_clo_barrier\"((clo val)($x7 argc argv_i))->(val)(let((saved_ct i64(tc-load catch-top)))($x13 saved_ct(ret(call-rt\"rt_call_clo\"clo argc argv_i)))($x8(tc(tc-load base)rec(+ saved_ct 32))(if(== rec(+ tc 63392))(set! rec(+ tc 66624))($x11(u>= rec(+ tc 69632))(call-void\"rt_err_catch_depth\")(ret(nil))))(let((rp ptr(i64->ptr rec)))($x3 rp 0 saved_ct 8(fp-get)16(ptr->i64(alloca 8))24(sym-addr\"rt_bad_ret\"))(tc-store catch-top rec)(let((res val(call-rt\"rt_call_clo\"clo argc argv_i)))(tc-store catch-top saved_ct)(ret res))))))(routine\"rt_call_clo_task_vec\"((clo val)(args_vec val))->(val)(if(!=(call\"rt_w2p_task_fresh_p\")0)(let((th val(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_task_vec_entry\")0 2(nil))))($x50(-(val->i64 th)4)40 clo)($x50(-(val->i64 th)4)48 args_vec)(tailcall\"rt_w2p_task_fresh_arena\"th)))(let((saved_ct i64(tc-load catch-top)))($x13 saved_ct(ret(call-rt\"rt_call_clo_vec\"clo args_vec)))($x8(tc(tc-load base)rec(+ saved_ct 32))(if(== rec(+ tc 63392))(set! rec(+ tc 66624))($x11(u>= rec(+ tc 69632))(call-void\"rt_err_catch_depth\")(ret(nil))))(let((rp ptr(i64->ptr rec)))($x3 rp 0 saved_ct 8(fp-get)16(ptr->i64(alloca 8))24(sym-addr\"rt_bad_ret\"))(tc-store catch-top rec)(let((res val(call-rt\"rt_call_clo_vec\"clo args_vec)))(tc-store catch-top saved_ct)(ret res))))))(routine\"rt_w2p_apply1_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(arg val(load val sp 48)))(ret(call-clo fn arg))))")
}

// Compact Wave 2 parallel work-stealing pool routines (part 2).
// local
func xaAirRtW2pPoolG2() any {
	return xaStdParseLisp("(routine\"rt_w2p_actor_reclaim_heap\"((tc i64))-> nil(attrs noguard)(call-void\"rt_w2p_pool_reset_scratch\")(tc-store is-major 0)(if(==($x6(+ tc 69632)0)0)($x9(os(tc-load old-start)oe(tc-load old-end)alt_s(tc-load old-alt-start)alt_e(tc-load old-alt-end)rb(tc-load remset-buf)rc(tc-load remset-cap)ns(tc-load nursery-start)ne(tc-load nursery-end))(if(and(!= os 0)(u> oe os))(sys-void munmap os(- oe os)))(tc-store old-start 0)(tc-store old-end 0)(tc-store old-bump 0)(if(and(!= alt_s 0)(!= alt_s os)(!= alt_s ns)(u> alt_e alt_s))(sys-void munmap alt_s(- alt_e alt_s)))(tc-store old-alt-start 0)(tc-store old-alt-end 0)(if(and(!= rb 0)(> rc 0))(sys-void munmap rb(shl rc 3)))(tc-store remset-buf 0)(tc-store remset-count 0)(tc-store remset-cap 0)(if(and(!= ns 0)(u> ne ns)(u>(- ne ns)65536))($x9(nend(+ ns 65536))(sys-void munmap nend(- ne nend))(tc-store nursery-end nend)(tc-store nursery-size 65536)(hl-set nend)))(tc-store semi-size 65536))))")
}

// Compact Wave 2 parallel work-stealing pool routines (part 3).
// local
func xaAirRtW2pPoolG3() any {
	return xaStdParseLisp("(routine\"rt_w2p_actor_catch\"((msg val))-> nil(attrs noguard noreturn)(let*(($x2 tc(tc-load base)act(load i64(i64->ptr(+ tc 264))0)sv($x12 act($x6 act 96)0))(cur_msg val msg))($x45(+ tc 63392)0 0)($x45(+ tc 504)0 0)($x11(== sv 0)(call-void\"rt_write_cstr\"2(data\"rt_d_err_pfx\"))(call-void\"rt_write_cstr\"2 cur_msg)(call-void\"rt_write_cstr\"2(data\"rt_d_nl\"))(sys-void exit_group 1)(ret))($x45(+ tc 344)0(load i64(i64->ptr sv)0))($x45(+ tc 352)0(load i64(i64->ptr sv)8))($x45(+ tc 360)0(load i64(i64->ptr sv)16))($x45(+ tc 376)0(load i64(i64->ptr sv)24))($x45(+ tc 384)0(load i64(i64->ptr sv)32))($x45(+ tc 392)0(load i64(i64->ptr sv)40))(while(!=($x6(+ tc 69632)0)0)(call-void\"rt_sb_unlock_locks\"cur_msg)($x8(sb_ptr($x6(+ tc 69632)0)is_n($x6 sb_ptr 2376)in_sblim(tc-load sb-stack-limit)out_sblim($x6 sb_ptr 216)mw(val->i64 cur_msg)mobj(and mw -8)ns0(tc-load nursery-start)ne0(tc-load nursery-end)os0(tc-load old-start)oe0(tc-load old-end))($x11(and(!= in_sblim 0)(!= in_sblim out_sblim))(tc-store sb-stack-limit 0)(sys-void munmap(- in_sblim 131072)16777216))($x15(or(and(!= ns0 0)(u>= mobj ns0)(u< mobj ne0))(and(!= os0 0)(u>= mobj os0)(u< mobj oe0)))cur_msg(data\"rt_d_msg_user\"))($x13 is_n($x9(j0(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_job\"))0))($x12 j0(let(($x2 jn($x6 j0 8)nw(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0))(done_p ptr(i64->ptr(sym-addr\"rt_pool_l0_done\"))))(xchg i64(i64->ptr j0)16 jn)(while(== 1 1)($x9(d(load-acq i64 done_p 0))(if(u>= d nw)(break))(sys-void futex(sym-addr\"rt_pool_l0_done\")128 d 0 0 0)))($x48(sym-addr\"rt_pool_l0_job\")0 0)($x9(out_a($x6 j0 40)mbytes($x6 j0 48)k 0)($x12 out_a(while(< k jn)($x9(e(loadx i64(i64->ptr out_a)k 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8))))(set! k(+ k 1))))($x12 mbytes(sys-void munmap j0 mbytes))))))($x9(j1(xchg i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0 0))($x12 j1(xchg i64(i64->ptr j1)16($x6 j1 8)))(while(== 1 1)($x9(h(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0))(if(== h 0)(break))(sys-void futex(sym-addr\"rt_pool_l1_helpers\")128 h 0 0 0)))($x12 j1($x9(jn1($x6 j1 8)out_a($x6 j1 40)k 0)($x12 out_a(while(< k jn1)($x9(e(loadx i64(i64->ptr out_a)k 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8))))(set! k(+ k 1))))))))(call-void\"rt_w2p_pool_exit_steal\"sb_ptr)))(call-void\"rt_sb_unlock_locks\"cur_msg)(while(== 1 1)(let((node i64(load i64(i64->ptr(+ tc 400))0)))(if(== node 0)(break))($x45(+ tc 400)0(load i64(i64->ptr(+ node 33554424))0))(sys-void munmap node 33554432)))($x45(+ tc 280)0 0)($x45(+ tc 288)0 0)($x45(+ tc 296)0 0)($x45(+ tc 304)0 0)($x45(+ tc 480)0 0)($x45(+ tc 488)0 0)(let((sblim i64(tc-load sb-stack-limit)))(if(!= sblim 0)(progn(tc-store sb-stack-limit 0)(sys-void munmap(- sblim 131072)16777216))))(call-void\"rt_w2p_actor_reclaim_heap\"tc)(call-void\"rt_sb_longjmp\"(nil))(ret)))")
}

// Compact Wave 2 parallel work-stealing pool routines (part 4).
// local
func xaAirRtW2pPoolG4() any {
	return xaStdParseLisp("(routine\"rt_w2p_apply_list_entry\"nil ->(val)(let*(($x2 tc0(tc-load base)act(load i64(i64->ptr(+ tc0 264))0))(sv ptr(alloca 48)))($x3 sv 0($x6(+ tc0 344)0)8($x6(+ tc0 352)0)16($x6(+ tc0 360)0)24($x6(+ tc0 376)0)32($x6(+ tc0 384)0)40($x6(+ tc0 392)0))($x45 act 96(ptr->i64 sv))($x45(+ tc0 63392)0(sym-addr\"rt_w2p_actor_catch\"))(tc-store sandbox 0)(let*((fn val(load val(i64->ptr act)80))(amsg i64(load i64(i64->ptr act)88)))($x50 act 80(nil))(let((args val(nil)))(if(!= amsg 0)(let-mv((dec val)(ok i64))(call\"rt_wire_decode\"amsg)($x45 act 88 0)(call-void\"rt_w2p_msg_free\"amsg)(if(!= ok 0)(set! args dec))))(let((_ign val(call-rt\"rt_apply_list\"fn args)))($x8(tc1(tc-load base)act1($x6(+ tc1 264)0))($x45(+ tc1 63392)0 0)($x12 act1($x45 act1 96 0))(call-void\"rt_w2p_actor_reclaim_heap\"tc1))(ret(nil)))))))(routine\"rt_w2p_pmap_chunk_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(v val(load val sp 48))($x2 lo(sar(val->i64(load val sp 56))3)hi(sar(val->i64(load val sp 64))3)cnt(- hi lo))(out val(call\"rt_w2p_alloc_vec_nil\"cnt))(i i64 0))(while(< i cnt)(let*((el val(loadx val(i64->ptr(-(val->i64 v)5))(+ lo i)8 16))(res val(call-clo fn el))($x2 oobj(-(val->i64 out)5)ns(tc-load nursery-start)ne(tc-load nursery-end)))(if(and(u>= oobj ns)(u< oobj ne))(storex val(i64->ptr oobj)i 8 16 res)(call-void\"rt_rem_slot\"(+ oobj(+ 16(shl i 3)))(val->i64 res))))(set! i(+ i 1)))(ret out)))(routine\"rt_w2p_coll_elem\"((coll val)(idx i64))->(val)(let*(($x2 w(val->i64 coll)sub(and(load i64(i64->ptr(- w 5))0)248))(iv val(fix-word(shl idx 3))))($x14(== sub 104)(loadx val(i64->ptr(- w 5))idx 8 16))($x14(== sub 136)(call\"rt_b_i64_vec_ref\"coll iv))($x14(== sub 56)(call\"rt_b_f64_vec_ref\"coll iv))($x14(== sub 88)(call\"rt_b_f32_vec_ref\"coll iv))($x14(== sub 184)(call\"rt_b_i32_vec_ref\"coll iv))(ret(call\"rt_b_u8_vec_ref\"coll iv))))(routine\"rt_w2p_pfold_chunk_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(map_fn val(load val sp 40))(comb val(load val sp 48))(acc val(load val sp 56))(xs val(load val sp 64))($x2 lo(sar(val->i64(load val sp 72))3)hi(sar(val->i64(load val sp 80))3)sub($x42(val->i64 xs))i lo))($x11(and(== sub 104)(==($x6(-(val->i64 comb)4)8)(sym-addr\"rt_b_add\")))(while(< i hi)(let*((el val(loadx val(i64->ptr(-(val->i64 xs)5))i 8 16))(mv val(call-clo map_fn el))($x2 aw(val->i64 acc)mw(val->i64 mv)))($x13(and(or aw mw)7)(let-mv((sw i64)(ov b1))(add-ovf aw mw)(if ov($x10 acc(call-clo comb acc mv)acc(i64->val sw))))(set! acc(call-clo comb acc mv))))(set! i(+ i 1)))(ret acc))(if(== sub 104)(while(< i hi)(let*((el val(loadx val(i64->ptr(-(val->i64 xs)5))i 8 16))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 136)(while(< i hi)(let*((raw i64(loadx i64(i64->ptr(-(val->i64 xs)5))i 8 16))(el val(if(==(sar(shl raw 3)3)raw)(fix-word(shl raw 3))(call\"rt_i64_to_val\"raw)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 248)(while(< i hi)(let*((el val(fix-word(shl($x5(i64->ptr(+(-(val->i64 xs)5)16))i)3)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 184)(while(< i hi)(let*((el val(fix-word(shl(sext i64(loadx i32(i64->ptr(-(val->i64 xs)5))i 4 16))3)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(while(< i hi)(let*((el val(call\"rt_w2p_coll_elem\"xs i))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))))))(ret acc)))(routine\"rt_w2p_alloc_vec_nil\"((n i64))->(val)(if(or(< n 0)(> n 33554432))(progn(call-void\"rt_prim_oob\")(ret(nil))))(let*((totb i64(+ 16(* n 8)))(p i64(call\"rt_alloc\"totb))(pp ptr(i64->ptr p))(i i64 0))(store i64 pp 0(or(shl totb 8)104))(store i64 pp 8 n)(while(< i n)(storex val pp i 8 16(nil))(set! i(+ i 1)))(ret(i64->val(or p 5)))))")
}

// Compact Wave 2 parallel work-stealing pool routines (part 5).
// local
func xaAirRtW2pPoolG5() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_count_allowed_cpus",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("fd"),
					[]any{
						alSym("sys"),
						alSym("openat"),
						-100,
						[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_thread_status"}},
						0,
						0,
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 4096}},
						[]any{
							alSym("$x2"),
							alSym("nr"),
							[]any{alSym("sys"), alSym("read"), alSym("fd"), []any{alSym("ptr->i64"), alSym("buf")}, 4096},
							alSym("i"),
							0,
						},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 13}, alSym("nr")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("p"), alSym("ptr"), []any{alSym("ptr+"), alSym("buf"), alSym("i")}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), []any{alSym("load"), alSym("i64"), alSym("p"), 0}, 7812726516167831619},
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("p"), 8}},
										1684371311,
									},
									[]any{alSym("=="), []any{alSym("$x5"), alSym("p"), 12}, 58},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("cnt"), alSym("i64"), 0}},
									[]any{alSym("$x23"), alSym("i"), 13},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("nr")},
										[]any{
											alSym("$x8"),
											[]any{
												alSym("c"),
												[]any{alSym("$x5"), alSym("buf"), alSym("i")},
												alSym("lc"),
												[]any{alSym("or"), alSym("c"), 32},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("c"), 10}, []any{alSym("ret"), alSym("cnt")}},
											[]any{
												alSym("if"),
												[]any{alSym("and"), []any{alSym(">="), alSym("c"), 48}, []any{alSym("<="), alSym("c"), 57}},
												[]any{alSym("$x23"), alSym("cnt"), []any{alSym("popcnt"), []any{alSym("-"), alSym("c"), 48}}},
												[]any{
													alSym("if"),
													[]any{alSym("and"), []any{alSym(">="), alSym("lc"), 97}, []any{alSym("<="), alSym("lc"), 102}},
													[]any{alSym("$x23"), alSym("cnt"), []any{alSym("popcnt"), []any{alSym("-"), alSym("lc"), 87}}},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("!="), alSym("c"), 44},
															[]any{alSym("!="), alSym("c"), 9},
															[]any{alSym("!="), alSym("c"), 32},
														},
														[]any{alSym("ret"), 0},
													},
												},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										},
									},
									[]any{alSym("ret"), 0},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("i"), alSym("nr")},
								[]any{alSym("!="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 10},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_count_online_cpus",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{
					alSym("fd"),
					[]any{
						alSym("sys"),
						alSym("openat"),
						-100,
						[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_cpu_online"}},
						0,
						0,
					},
				},
				[]any{alSym("if"), []any{alSym("<"), alSym("fd"), 0}, []any{alSym("ret"), 4}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 128}},
						[]any{
							alSym("nr"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("read"), alSym("fd"), []any{alSym("ptr->i64"), alSym("buf")}, 127},
						},
					},
					[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
					[]any{alSym("if"), []any{alSym("<="), alSym("nr"), 0}, []any{alSym("ret"), 4}},
					[]any{
						alSym("$x9"),
						[]any{alSym("cnt"), 0, alSym("i"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("nr")},
							[]any{
								alSym("$x9"),
								[]any{alSym("c"), []any{alSym("$x5"), alSym("buf"), alSym("i")}},
								[]any{
									alSym("if"),
									[]any{alSym("and"), []any{alSym(">="), alSym("c"), 48}, []any{alSym("<="), alSym("c"), 57}},
									[]any{
										alSym("$x9"),
										[]any{alSym("a"), 0},
										[]any{
											alSym("while"),
											[]any{
												alSym("and"),
												[]any{alSym("<"), alSym("i"), alSym("nr")},
												[]any{alSym(">="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 48},
												[]any{alSym("<="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 57},
											},
											[]any{
												alSym("set!"),
												alSym("a"),
												[]any{
													alSym("$x22"),
													alSym("a"),
													10,
													[]any{alSym("-"), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 48},
												},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{alSym("<"), alSym("i"), alSym("nr")},
												[]any{alSym("=="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 45},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("b"), alSym("i64"), 0}},
												[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
												[]any{
													alSym("while"),
													[]any{
														alSym("and"),
														[]any{alSym("<"), alSym("i"), alSym("nr")},
														[]any{alSym(">="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 48},
														[]any{alSym("<="), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 57},
													},
													[]any{
														alSym("set!"),
														alSym("b"),
														[]any{
															alSym("$x22"),
															alSym("b"),
															10,
															[]any{alSym("-"), []any{alSym("$x5"), alSym("buf"), alSym("i")}, 48},
														},
													},
													[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
												},
												[]any{
													alSym("$x15"),
													[]any{alSym(">="), alSym("b"), alSym("a")},
													alSym("cnt"),
													[]any{alSym("+"), alSym("cnt"), []any{alSym("+"), []any{alSym("-"), alSym("b"), alSym("a")}, 1}},
												},
											},
											[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
										},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("if"), []any{alSym(">"), alSym("cnt"), 0}, alSym("cnt"), 4}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_env_max_workers",
			nil,
			alSym("i64"),
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("vp"), alSym("i64")}, []any{alSym("vl"), alSym("i64")}},
				[]any{
					alSym("call"),
					"rt_w2p_env_get",
					[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_w2p_env_max_workers"}},
					23,
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("vp"), 0}, []any{alSym("=="), alSym("vl"), 0}},
					[]any{alSym("ret"), -1},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("acc"), 0, alSym("i"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("vl")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("ch"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("vp")}, alSym("i")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("<"), alSym("ch"), 48}, []any{alSym(">"), alSym("ch"), 57}},
								[]any{alSym("ret"), 1},
							},
							[]any{
								alSym("$x9"),
								[]any{alSym("d"), []any{alSym("-"), alSym("ch"), 48}},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("u>"), alSym("acc"), 922337203685477580},
										[]any{
											alSym("and"),
											[]any{alSym("=="), alSym("acc"), 922337203685477580},
											[]any{alSym(">"), alSym("d"), 7},
										},
									},
									[]any{alSym("ret"), 1},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("+"), []any{alSym("*"), alSym("acc"), 10}, alSym("d")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("acc"), 0}, []any{alSym("ret"), 1}},
					[]any{
						alSym("ret"),
						[]any{alSym("if"), []any{alSym(">"), alSym("acc"), 1024}, 1024, alSym("acc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_worker_count",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x8"),
				[]any{
					alSym("ncpu0"),
					[]any{alSym("call"), "rt_w2p_count_allowed_cpus"},
					alSym("ncpu"),
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("ncpu0"), 0},
						[]any{alSym("call"), "rt_w2p_count_online_cpus"},
						alSym("ncpu0"),
					},
					alSym("base"),
					[]any{alSym("call"), "rt_w2p_pool_cap_of", alSym("ncpu")},
					alSym("env_tot"),
					[]any{alSym("call"), "rt_w2p_env_max_workers"},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("env_tot"), 1},
					[]any{
						alSym("$x9"),
						[]any{alSym("ecap"), []any{alSym("-"), alSym("env_tot"), 1}},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("ecap"), alSym("base")},
								alSym("ecap"),
								alSym("base"),
							},
						},
					},
				},
				[]any{alSym("ret"), alSym("base")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_nursery_sz",
			nil,
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("semi"),
					[]any{alSym("call"), "rt_w2p_semi_sz"},
					alSym("wsz"),
					[]any{alSym("if"), []any{alSym("u>"), alSym("semi"), 16777216}, 16777216, alSym("semi")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u<"), alSym("semi"), 16777216},
					[]any{alSym("ret"), alSym("wsz"), 34},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_opt_sbworker"}},
								0,
							},
							0,
						},
						[]any{alSym("!="), []any{alSym("call"), "rt_w1s_rlim_ge2", -1}, 0},
					},
					[]any{alSym("ret"), alSym("wsz"), 16418},
				},
				[]any{alSym("ret"), alSym("wsz"), 34},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_alloc_scratch",
			nil,
			alSym("i64"),
			[]any{
				alSym("$x9"),
				[]any{alSym("sc"), []any{alSym("call"), "rt_perm_alloc", 2688}},
				[]any{alSym("if"), []any{alSym("=="), alSym("sc"), 0}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("ssz0"), alSym("i64")}, []any{alSym("mfl0"), alSym("i64")}},
					[]any{alSym("call"), "rt_w2p_pool_nursery_sz"},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("ssz"),
							alSym("ssz0"),
							alSym("mfl"),
							alSym("mfl0"),
							alSym("ns"),
							[]any{alSym("sys"), alSym("mmap"), 0, alSym("ssz"), 3, alSym("mfl"), -1, 0},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("and"),
								[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
								[]any{alSym("!="), alSym("mfl"), 34},
							},
							[]any{
								alSym("$x10"),
								alSym("ssz"),
								16777216,
								alSym("mfl"),
								34,
								alSym("ns"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("ssz"), 3, 34, -1, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("mfl"), 16418},
							[]any{alSym("call-void"), "rt_w1s_thp_hint", alSym("ns"), alSym("ssz"), 0},
						},
						[]any{
							alSym("$x9"),
							[]any{alSym("os"), 0, alSym("oe"), 0},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("mfl"), 16418},
								[]any{
									alSym("$x8"),
									[]any{
										alSym("osz"),
										[]any{alSym("shl"), alSym("ssz"), 1},
										alSym("om"),
										[]any{alSym("sys"), alSym("mmap"), 0, alSym("osz"), 3, 16418, -1, 0},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("and"), []any{alSym(">"), alSym("om"), 0}, []any{alSym("u<="), alSym("om"), -4096}},
										[]any{
											alSym("$x10"),
											alSym("os"),
											alSym("om"),
											alSym("oe"),
											[]any{alSym("+"), alSym("om"), alSym("osz")},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sc")}}},
								[]any{
									alSym("$x3"),
									alSym("sp"),
									0,
									alSym("ns"),
									8,
									[]any{alSym("+"), alSym("ns"), alSym("ssz")},
									16,
									alSym("ssz"),
									24,
									alSym("os"),
									32,
									alSym("oe"),
									40,
									alSym("os"),
									48,
									0,
									56,
									0,
									64,
									alSym("ssz"),
									72,
									[]any{alSym("+"), alSym("sc"), 80},
								},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("sc"), 2128}, 0, 0},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("sc"), 2136}, 0, 0},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("sc"), 2144}, 0, 0},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("sc"), 2152}, 0, 0},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("sc"), 2672}, 0, 0},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("sc"), 2680}, 0, 0},
								[]any{alSym("ret"), alSym("sc")},
							},
						},
					},
				},
			},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 6).
// local
func xaAirRtW2pPoolG6() any {
	return xaStdParseLisp("(routine\"rt_w2p_pool_reset_scratch\"nil -> nil(attrs noguard)(let*((tc i64(tc-load base))(sc ptr(i64->ptr(+ tc 69648))))($x12(load i64 sc 0)(call-void\"rt_w2p_sbin_release_all\"0)(progn($x3 sc 56 0 64 0)($x45(+ tc 69992)0 0)))($x12(load i64 sc 72)(progn(call-void\"rt_w1s_fut_weak_release_all\"tc 0)(call-void\"rt_w2p_fut_drain_dead\"tc)))($x3 sc 104 0 112 0 120 0 128 0 136 0 144 0)($x45(+ tc 73768)0 0))($x9(ns(tc-load nursery-start)ne(tc-load nursery-end)os(tc-load old-start))(hp-set ns)(hl-set ne)(tc-store old-bump os)(tc-store gc-bytes-live 0)(tc-store remset-count 0)(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store mv-count 0)(tc-store mv-marker 0)(tc-store catch-top 0)(tc-store mv-roots 0(nil))(tc-store mv-roots 1(nil))(tc-store mv-roots 2(nil))(tc-store mv-roots 3(nil))(tc-store root-stash(nil))))")
}

// Compact Wave 2 parallel work-stealing pool routines (sub-part 7.1).
// local
func xaAirRtW2pPoolG7S1() any {
	return xaStdParseLisp("let((sb ptr(i64->ptr save_buf)))($x3 sb 0(hp-get)8(hl-get)16(tc-load nursery-start)24(tc-load nursery-end)32(tc-load nursery-size)40(tc-load old-start)48(tc-load old-end)56(tc-load old-bump)64(tc-load old-alt-start)72(tc-load old-alt-end)80(tc-load semi-size)88(tc-load remset-buf)96(tc-load remset-count)104(tc-load remset-cap)112(tc-load arena-base)120(tc-load arena-depth)128(tc-load non-main))(store val sb 136(tc-load mv-roots 0))(store val sb 144(tc-load mv-roots 1))(store val sb 152(tc-load mv-roots 2))(store val sb 160(tc-load mv-roots 3))(store val sb 168(tc-load root-stash))($x3 sb 176(tc-load catch-top)184(tc-load mv-count)192(tc-load mv-marker)200 sc 208(tc-load sandbox)216(tc-load sb-stack-limit)224($x6(+ tc 69632)0)232(load i64(i64->ptr(+ tc 432))0)240(load i64(i64->ptr(+ tc 69648))0)248(load i64(i64->ptr(+ tc 69696))0)2304(load i64(i64->ptr(+ tc 69704))0)2312(load i64(i64->ptr(+ tc 69712))0)2320(load i64(i64->ptr(+ tc 69720))0)2328(load i64(i64->ptr(+ tc 69752))0)2336(load i64(i64->ptr(+ tc 69760))0)2344(load i64(i64->ptr(+ tc 69768))0)2352(load i64(i64->ptr(+ tc 69776))0)2360(load i64(i64->ptr(+ tc 69784))0)2368(load i64(i64->ptr(+ tc 69792))0)2376 is_nest 2384(tc-load arena-epoch)2904(load i64(i64->ptr(+ tc 73768))0))(progn($x3 sb 2936(tc-load gc-bytes-live)2944($x6(+ tc 69992)0)))(impl(apple($x3 sb 2912(load i64(i64->ptr(+ tc 73776))0)2920(load i64(i64->ptr(+ tc 73784))0)2928(load i64(i64->ptr(+ tc 73792))0))))(let((ad i64(tc-load arena-depth)))(if(> ad 0)($x9(cad(if(> ad 64)64 ad))(memcpy(i64->ptr(+ save_buf 256))(i64->ptr(+ tc 63424))(shl cad 5))(if(> cad 1)(memcpy(i64->ptr(+ save_buf 2392))(i64->ptr(+ tc 72192))(shl cad 3))))))(let((scp ptr(i64->ptr sc)))(hp-set(load i64 scp 0))(hl-set(load i64 scp 8))(tc-store nursery-start(load i64 scp 0))(tc-store nursery-end(load i64 scp 8))(tc-store nursery-size(load i64 scp 16))(tc-store old-start(load i64 scp 24))(tc-store old-end(load i64 scp 32))(tc-store old-bump(load i64 scp 40))(tc-store old-alt-start 0)(tc-store old-alt-end 0)(tc-store remset-buf(load i64 scp 48))(tc-store remset-count 0)(tc-store remset-cap(load i64 scp 56))(tc-store semi-size(load i64 scp 64))(tc-store arena-base 0)(tc-store arena-depth 0)(tc-store arena-epoch 0)(tc-store non-main 2)(tc-store sandbox 0)($x45(+ tc 69632)0 save_buf)($x45(+ tc 432)0 0)($x45(+ tc 69648)0 0)($x45(+ tc 69696)0 0)($x45(+ tc 69704)0 0)($x45(+ tc 69712)0 0)(progn($x45(+ tc 69992)0 0)(tc-store gc-bytes-live 0))($x45(+ tc 69720)0 0)($x45(+ tc 69752)0 0)($x45(+ tc 69760)0 0)($x45(+ tc 69768)0 0)($x45(+ tc 69776)0 0)($x45(+ tc 69784)0 0)($x45(+ tc 69792)0 0)($x45(+ tc 73768)0 0)(impl(apple($x45(+ tc 73776)0 0)($x45(+ tc 73784)0 0)($x45(+ tc 73792)0 0)))(tc-store catch-top 0)(tc-store mv-count 0)(tc-store mv-marker 0)(tc-store mv-roots 0(nil))(tc-store mv-roots 1(nil))(tc-store mv-roots 2(nil))(tc-store mv-roots 3(nil))(tc-store root-stash(nil)))")
}

// Compact Wave 2 parallel work-stealing pool routines (part 7).
// local
func xaAirRtW2pPoolG7() any {
	return []any{
		append(
			[]any{
				alSym("routine"),
				"rt_w2p_pool_enter_steal",
				[]any{[]any{alSym("$x7"), alSym("save_buf"), alSym("is_nest")}},
				alSym("->"),
				nil,
			},
			[]any{
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("$x9"),
					[]any{alSym("sc"), 0, alSym("tc"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("$x13"),
						alSym("is_nest"),
						[]any{
							alSym("$x9"),
							[]any{
								alSym("sc0"),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
									0,
								},
							},
							[]any{alSym("set!"), alSym("sc"), alSym("sc0")},
							[]any{
								alSym("$x11"),
								[]any{alSym("=="), alSym("sc"), 0},
								[]any{alSym("set!"), alSym("sc"), []any{alSym("call"), "rt_w2p_pool_alloc_scratch"}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sc"), 0},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
								},
								[]any{
									alSym("store-rel"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_scratch"}},
									0,
									alSym("sc"),
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("sc"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69640}},
									0,
								},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("=="), alSym("sc"), 0},
								[]any{alSym("set!"), alSym("sc"), []any{alSym("call"), "rt_w2p_pool_alloc_scratch"}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sc"), 0},
									[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
								},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69640}},
									0,
									alSym("sc"),
								},
							},
						},
					},
					xaAirRtW2pPoolG7S1(),
				},
			},
		),
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 8).
// local
func xaAirRtW2pPoolG8() any {
	return xaStdParseLisp("(routine\"rt_w2p_pool_exit_steal\"((save_buf i64))-> nil(attrs noguard)(let*((sb ptr(i64->ptr save_buf))(sc i64(load i64 sb 200))(scp ptr(i64->ptr sc))(tc i64(tc-load base)))(if(!=(load i64(i64->ptr(+ tc 69648))0)0)(call-void\"rt_w2p_sbin_release_all\"1)(progn($x45(+ tc 69704)0 0)($x45(+ tc 69712)0 0)($x45(+ tc 69992)0 0)))($x11(!=(load i64(i64->ptr(+ tc 69720))0)0)(call-void\"rt_w1s_fut_weak_release_all\"tc 0)(call-void\"rt_w2p_fut_drain_dead\"tc)(call-void\"rt_w1s_fut_weak_unmap_tab\"tc))($x3 scp 0(tc-load nursery-start)8(tc-load nursery-end)16(tc-load nursery-size)24(tc-load old-start)32(tc-load old-end)40(tc-load old-start)48(tc-load remset-buf)56(tc-load remset-cap)64(tc-load semi-size))($x9(sa(tc-load old-alt-start)se(tc-load old-alt-end))(if(and(!= sa 0)(u> se sa)(!= sa(tc-load nursery-start))(!= sa(tc-load old-start)))(sys-void munmap sa(- se sa))))(hp-set(load i64 sb 0))(hl-set(load i64 sb 8))(tc-store nursery-start(load i64 sb 16))(tc-store nursery-end(load i64 sb 24))(tc-store nursery-size(load i64 sb 32))(tc-store old-start(load i64 sb 40))(tc-store old-end(load i64 sb 48))(tc-store old-bump(load i64 sb 56))(tc-store old-alt-start(load i64 sb 64))(tc-store old-alt-end(load i64 sb 72))(tc-store semi-size(load i64 sb 80))(tc-store remset-buf(load i64 sb 88))(tc-store remset-count(load i64 sb 96))(tc-store remset-cap(load i64 sb 104))(tc-store arena-base(load i64 sb 112))(tc-store arena-epoch(load i64 sb 2384))($x9(ad(load i64 sb 120))(tc-store arena-depth ad)(if(> ad 0)($x9(cad(if(> ad 64)64 ad))(memcpy(i64->ptr(+ tc 63424))(i64->ptr(+ save_buf 256))(shl cad 5))(if(> cad 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ save_buf 2392))(shl cad 3))))))(tc-store non-main(load i64 sb 128))(tc-store mv-roots 0(load val sb 136))(tc-store mv-roots 1(load val sb 144))(tc-store mv-roots 2(load val sb 152))(tc-store mv-roots 3(load val sb 160))(tc-store root-stash(load val sb 168))(tc-store catch-top(load i64 sb 176))(tc-store mv-count(load i64 sb 184))(tc-store mv-marker(load i64 sb 192))(tc-store sandbox(load i64 sb 208))(tc-store sb-stack-limit(load i64 sb 216))($x45(+ tc 69632)0(load i64 sb 224))($x45(+ tc 432)0(load i64 sb 232))($x45(+ tc 69648)0(load i64 sb 240))($x45(+ tc 69696)0(load i64 sb 248))($x45(+ tc 69704)0(load i64 sb 2304))($x45(+ tc 69712)0(load i64 sb 2312))($x45(+ tc 69720)0(load i64 sb 2320))($x45(+ tc 69752)0(load i64 sb 2328))($x45(+ tc 69760)0(load i64 sb 2336))($x45(+ tc 69768)0(load i64 sb 2344))($x45(+ tc 69776)0(load i64 sb 2352))($x45(+ tc 69784)0(load i64 sb 2360))($x45(+ tc 69792)0(load i64 sb 2368))($x45(+ tc 73768)0(load i64 sb 2904))(progn(tc-store gc-bytes-live(load i64 sb 2936))($x45(+ tc 69992)0(load i64 sb 2944)))(impl(apple($x45(+ tc 73776)0(load i64 sb 2912))($x45(+ tc 73784)0(load i64 sb 2920))($x45(+ tc 73792)0(load i64 sb 2928))))))(routine\"rt_w2p_pool_enc_out\"((v val))->(i64)(let((w i64(val->i64 v)))(if(or(==(and w 7)0)(== w 7))(ret w))(let-mv((m i64)(st i64))(call\"rt_w2p_xfer_pack\"v)(if(== m 0)(call-void\"rt_w2p_xfer_raise\"st))(ret(or m 1)))))(routine\"rt_w2p_pool_dec_out\"(($x7 enc keep))->(val)($x14(or(==(and enc 7)0)(== enc 7))(i64->val enc))(let*((msg i64(and enc -8))(v val(call\"rt_w2p_xfer_unpack\"msg)))($x13 keep(call-void\"rt_w2p_msg_free\"msg))(ret v)))")
}

// Compact Wave 2 parallel work-stealing pool routines (part 9).
// local
func xaAirRtW2pPoolG9() any {
	return xaStdParseLisp("(routine\"rt_w2p_pool_check_traps\"(($x7 out_arr n free_job job lock_addr))-> nil($x9(i 0 found -1)(while(< i n)($x9(e(load-acq i64(i64->ptr(+ out_arr(shl i 3)))0))($x11(==(and e 7)3)(set! found i)(break)))(set! i(+ i 1)))(if(< found 0)(ret))($x9(err_enc(loadx i64(i64->ptr out_arr)found 8 0)j 0)(while(< j n)(if(!= j found)($x9(e(loadx i64(i64->ptr out_arr)j 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8)))))(set! j(+ j 1)))($x12 free_job(sys-void munmap job(load i64(i64->ptr job)48)))($x12 lock_addr(progn(call-void\"rt_w2p_tc_lock_clr\"12)(call-void\"rt_spin_unlock\"lock_addr)))($x9(one(ptr->i64(alloca 8))tcr(tc-load base))($x45 one 0 err_enc)($x45(+ tcr 69656)0 0)($x45(+ tcr 69664)0 0)($x45(+ tcr 69672)0 one)($x45(+ tcr 69680)0 1)($x45(+ tcr 69688)0 0))(let*((err_msg val(call\"rt_w2p_pool_dec_out\"err_enc 0))(_clr i64(call\"rt_w2p_pool_rec_clear\"))(emsg val(if(==(and(val->i64 err_msg)7)2)err_msg(call\"rt_b_format_sexp\"err_msg)))(av ptr(alloca 8)))(store val av 0 emsg)(call-void\"rt_b_error\"1 av)))))(routine\"rt_w2p_pfold_take_err\"(($x7 res_arr errj nchunks mbytes job))->(val)($x9(err_enc(loadx i64(i64->ptr res_arr)errj 8 0)j(+ errj 1))(storex i64(i64->ptr res_arr)errj 8 0 0)(while(< j nchunks)($x9(e(loadx i64(i64->ptr res_arr)j 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8)))(storex i64(i64->ptr res_arr)j 8 0 0))(set! j(+ j 1)))($x12 mbytes(sys-void munmap job mbytes))($x9(one(ptr->i64(alloca 8))tcr(tc-load base))($x45 one 0 err_enc)($x45(+ tcr 69656)0 0)($x45(+ tcr 69664)0 0)($x45(+ tcr 69672)0 one)($x45(+ tcr 69680)0 1)($x45(+ tcr 69688)0 0))(let*((err_msg val(call\"rt_w2p_pool_dec_out\"err_enc 0))(_clr i64(call\"rt_w2p_pool_rec_clear\")))(ret err_msg))))(routine\"rt_w2p_pool_rec_clear\"nil i64(let((tc i64(tc-load base)))($x45(+ tc 69656)0 0)($x45(+ tc 69664)0 0)($x45(+ tc 69672)0 0)($x45(+ tc 69680)0 0)($x45(+ tc 69688)0 0)(ret 0)))(routine\"rt_w2p_pool_prep_job\"(($x7 kind n lock_to_unlk))i64($x9(j 0 in_a 0 out_a 0 mbytes 0)(if(<= n 126)(progn($x10 j(sym-addr\"rt_pool_l0_inline_job\")in_a(+ j 64)out_a(+ j 1088)))(progn($x11(u> n 1048576)($x12 lock_to_unlk(progn(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"lock_to_unlk)))(call-void\"rt_prim_oob\")(ret 0))($x10 mbytes(and(+(shl n 4)4159)-4096)j(sys mmap 0 mbytes 3 34 -1 0))($x11(or(<= j 0)(u> j -4096))($x12 lock_to_unlk(progn(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"lock_to_unlk)))(call-void\"rt_fatal_str\"(data\"rt_d_w2p_msg_clone_err\"))(ret 0))($x10 in_a(+ j 64)out_a(+ in_a(shl n 3)))))(let((jp ptr(i64->ptr j)))($x3 jp 0 kind 8 n 16 0 24 0 32 in_a 40 out_a 48 mbytes)(store val jp 56(nil))(memset(i64->ptr out_a)(trunc i8 0)(shl n 3))(ret j))))(routine\"rt_w2p_pool_enc_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(payload val(load val sp 40))(is_err i64(sar(val->i64(load val sp 48))3))(enc_box val(load val sp 56))(enc i64 0))(if(== is_err 0)(set! enc(call\"rt_w2p_pool_enc_out\"payload))(let-mv((e i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload 1)(set! enc e)))($x45(-(val->i64 enc_box)5)16 enc)(ret(true))))(routine\"rt_w2p_is_ok_sym\"((x val))i64(let((w i64(val->i64 x)))(if(!=(and w 7)3)(ret 0))(let*((sn val(load val(i64->ptr(- w 3))8))(sw i64(val->i64 sn)))(if(!=(and sw 7)2)(ret 0))(let((sp ptr(i64->ptr(- sw 2))))(if(!=(load i64 sp 8)2)(ret 0))(ret(select(==(zext i64(load i16 sp 16))27503)1 0))))))(routine\"rt_w2p_pool_try_enc_opt\"((payload val)($x7 is_err allow_small))->(i64 i64)($x13 is_err($x9(pw(val->i64 payload))(if(or(==(and pw 7)0)(== pw 7))(ret pw 1))))(let-mv((msg i64)(st i64))(call\"rt_w2p_xfer_pack_opt\"payload allow_small)($x12 msg(ret(or msg(if(== is_err 0)1 3))1))(if(== st 2)(ret 3 0))(let((why val(call\"rt_w2p_xfer_fail_msg\"st)))(let-mv((fmsg i64)(fst i64))(call\"rt_w2p_xfer_pack_opt\"why allow_small)(ret(or fmsg 3)0)))))(routine\"rt_w2p_pool_try_enc\"((payload val)(is_err i64))->(i64 i64)(tailcall\"rt_w2p_pool_try_enc_opt\"payload is_err 0))")
}

// Compact Wave 2 parallel work-stealing pool routines (part 10).
// local
func xaAirRtW2pPoolG10() any {
	return xaStdParseLisp("(routine\"rt_pool_exec_task\"(($x7 job idx))-> nil(let*((jp ptr(i64->ptr job))($x2 kind(load i64 jp 0)in_a(load i64 jp 32))(wclo val(nil)))(if(== kind 5)($x9(msg(loadx i64(i64->ptr in_a)idx 8 0))($x12 msg($x9(dst(loadx i64(i64->ptr(load i64 jp 40))idx 8 0)n(load i64(i64->ptr msg)32))(memcpy(i64->ptr dst)(i64->ptr(+ msg 48))n)(call\"rt_w2p_xf_reloc_range\"dst n)))(ret)))($x13 kind(let((fn val(load val jp 56))(el val(loadx val(i64->ptr in_a)idx 8 0)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_apply1_entry\")0 2(nil)))($x50(-(val->i64 wclo)4)40 fn)($x50(-(val->i64 wclo)4)48 el))(if(== kind 1)(set! wclo(loadx val(i64->ptr in_a)idx 8 0))(if(== kind 3)(let*(($x2 bounds(loadx i64(i64->ptr in_a)idx 8 0)lo(shr bounds 32)hi(and bounds 4294967295))(fn val(load val jp 56))(vv val(load val jp 24)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_pmap_chunk_entry\")0 4(nil)))($x50(-(val->i64 wclo)4)40 fn)($x50(-(val->i64 wclo)4)48 vv)($x50(-(val->i64 wclo)4)56(fix-word(shl lo 3)))($x50(-(val->i64 wclo)4)64(fix-word(shl hi 3))))(let*(($x2 bounds(loadx i64(i64->ptr in_a)idx 8 0)lo(shr bounds 32)hi(and bounds 4294967295))(mfn val(load val jp 56))(ctxp ptr(i64->ptr(load i64 jp 24)))(xs val(load val ctxp 0))(comb val(load val ctxp 8))(init_v val(load val ctxp 16)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_pfold_chunk_entry\")0 6(nil)))($x50(-(val->i64 wclo)4)40 mfn)($x50(-(val->i64 wclo)4)48 comb)($x50(-(val->i64 wclo)4)56 init_v)($x50(-(val->i64 wclo)4)64 xs)($x50(-(val->i64 wclo)4)72(fix-word(shl lo 3)))($x50(-(val->i64 wclo)4)80(fix-word(shl hi 3)))))))(let*((res val(call-rt\"rt_b_xa_try\"wclo))(rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24))($x2 is_err(if(!=(call\"rt_w2p_is_ok_sym\"tag)0)0 1)pw(val->i64 payload)))(if(and(== is_err 0)(or(==(and pw 7)0)(== pw 7)))($x9(out_a(load i64(i64->ptr job)40))($x48(+ out_a(shl idx 3))0 pw)(call-void\"rt_w2p_pool_reset_scratch\"))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc_opt\"payload is_err 1)($x9(out_a(load i64(i64->ptr job)40))($x48(+ out_a(shl idx 3))0 enc))(call-void\"rt_w2p_pool_reset_scratch\"))))))(routine\"rt_w2p_fut_release_blk\"((blk i64))-> nil(attrs noguard)(if(<= blk 2)(ret))(let((old i64(xadd i64(i64->ptr(+ blk 56))0 -1)))(if(== old 1)(let((enc i64(load-acq i64(i64->ptr(+ blk 40))0)))(if(and(!=(and enc 7)0)(!= enc 7))(call-void\"rt_w2p_msg_free\"(and enc -8)))($x3(i64->ptr blk)8(if(==(arch-id)1)16384 4096)16 0)(call-void\"rt_w2p_msg_free\"blk)))))(routine\"rt_w2p_fut_build_clo\"(($x7 blk clear_env_first))->(val)(let*((bp ptr(i64->ptr blk))(env_msg i64($x12 clear_env_first(xchg i64 bp 32 0)(load i64 bp 32)))(env_lst val(nil)))($x12 env_msg(let((ev val(call\"rt_w2p_xfer_unpack\"env_msg)))($x13 clear_env_first($x45 blk 32 0))(call-void\"rt_w2p_msg_free\"env_msg)(set! env_lst ev)))(let*((bp2 ptr(i64->ptr blk))($x2 fn_p(load i64 bp2 8)ar(load i64 bp2 16)nenv(load i64 bp2 24))(sv val(if(==(and(val->i64 env_lst)7)1)(load val(i64->ptr(-(val->i64 env_lst)1))8)(nil)))(clo val(call\"rt_alloc_clo\"fn_p ar nenv sv))(cur val(if(==(and(val->i64 env_lst)7)1)(load val(i64->ptr(-(val->i64 env_lst)1))16)(nil)))(i i64 0))(while(< i nenv)(if(==(and(val->i64 cur)7)1)(let((ev val(load val(i64->ptr(-(val->i64 cur)1))8))(nx val(load val(i64->ptr(-(val->i64 cur)1))16)))(call-void\"rt_rem_slot\"(+(-(val->i64 clo)4)(+ 40(* i 8)))(val->i64 ev))(set! cur nx)))(set! i(+ i 1)))(ret clo))))(routine\"rt_w2p_fut_run_entry\"nil ->(val)(let*((self val(clo-self))(blk i64(val->i64(load val(i64->ptr(-(val->i64 self)4))40)))(clo val(call\"rt_w2p_fut_build_clo\"blk 0)))(ret(call-rt\"rt_call_clo\"clo 0 0))))(routine\"rt_pool_exec_future\"((blk i64))->(val)(let((wclo val(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_fut_run_entry\")0 1(nil))))($x50(-(val->i64 wclo)4)40(i64->val blk))(let*((res val(call\"rt_w2p_try_fresh_arena\"wclo))(left i64(xchg i64(i64->ptr blk)32 0)))(if(!= left 0)(call-void\"rt_w2p_msg_free\"left))(let*((rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24))(is_err i64(if(!=(call\"rt_w2p_is_ok_sym\"tag)0)0 1)))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload is_err)(if(and(== is_err 0)(!= eok 0))(progn($x48 blk 40 enc)($x48 blk 0 2)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))(progn($x48 blk 40 enc)($x48 blk 0 3)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))))))))")
}

// Compact Wave 2 parallel work-stealing pool routines (part 11).
// local
func xaAirRtW2pPoolG11() any {
	return xaStdParseLisp("(routine\"rt_w2p_exec_future_inline_try\"(($x7 blk prev_blk))->(val)(let*((clo val(call\"rt_w2p_fut_build_clo\"blk 0))(payload val(call\"rt_call_clo_task\"clo 0 0)))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload 0)($x45(+(tc-load base)69696)0 prev_blk)($x45 blk 72 0)(if(!= eok 0)(progn($x48 blk 40 enc)($x48 blk 0 2)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))(progn($x48 blk 40 enc)($x48 blk 0 3)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))))))(routine\"rt_pool_worker_entry\"((arg i64))-> nil(attrs noguard)($x9(l0_gen_seen 0 trim_gen(if(!=(tc-load old-start)0)0 -1))(while(== 1 1)(impl(static(progn))(linux($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break)))(android($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break)))(apple($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break))))($x9(l0_gen(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)did_work 0)(if(!= l0_gen l0_gen_seen)($x9(j0(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_job\"))0))(set! l0_gen_seen l0_gen)($x12 j0($x9(jn($x6 j0 8))(while(== 1 1)($x9(idx(xadd i64(i64->ptr j0)16 1))(if(u>= idx jn)(break))(call-void\"rt_pool_exec_task\"j0 idx)(set! did_work 1)))(let*((done_p ptr(i64->ptr(sym-addr\"rt_pool_l0_done\")))(prev i64(xadd i64 done_p 0 1)))(if(u>=(+ prev 1)(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0))(sys-void futex(sym-addr\"rt_pool_l0_done\")129 2147483647 0 0 0)))))))($x9(j1(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0))($x12 j1(progn(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0 1)($x9(j1b(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0))($x12 j1b($x9(jn1($x6 j1b 8))(while(== 1 1)($x9(idx(xadd i64(i64->ptr j1b)16 1))(if(u>= idx jn1)(break))(call-void\"rt_pool_exec_task\"j1b idx)(set! did_work 1)($x9(p1(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_done\"))0 1))(if(u>=(+ p1 1)jn1)(sys-void futex(sym-addr\"rt_pool_l1_done\")129 2147483647 0 0 0))))))))($x9(hp(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0 -1))(if(== hp 1)(sys-void futex(sym-addr\"rt_pool_l1_helpers\")129 2147483647 0 0 0))))))($x9(ring(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x12 ring($x9(hd(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)tl(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0))(if(!= hd tl)($x9(flk(sym-addr\"rt_pool_fut_lock\")blk 0)(call-void\"rt_spin_lock\"flk)(call-void\"rt_w2p_tc_lock_set\"32)($x9(hd2($x6(sym-addr\"rt_pool_fut_head\")0)tl2($x6(sym-addr\"rt_pool_fut_tail\")0))($x11(!= hd2 tl2)(set! blk(loadx i64(i64->ptr ring)(and hd2 255)8 0))($x48(sym-addr\"rt_pool_fut_head\")0(+ hd2 1))))(call-void\"rt_w2p_tc_lock_clr\"32)(call-void\"rt_spin_unlock\"flk)(if(!= blk 0)(let-mv((old i64)(ok b1))(cas i64(i64->ptr blk)0 0 1)(if ok(progn(call\"rt_pool_exec_future\"blk)(call-void\"rt_w2p_pool_reset_scratch\")(set! did_work 1))(call-void\"rt_w2p_fut_release_blk\"blk)))))))))($x13 did_work($x9(sp 0 got_w 0)(while(< sp 256)($x11(!=(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)l0_gen_seen)(set! got_w 1)(break))($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0)(progn(set! got_w 1)(break)))($x9(r2(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x11(and(!= r2 0)(!=(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0)))(set! got_w 1)(break)))(spin-hint)(set! sp(+ sp 1)))($x13 got_w($x9(ws2(load-acq i64(i64->ptr(sym-addr\"rt_pool_wake_seq\"))0))(if(and(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)l0_gen_seen)(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0)0))($x9(r3(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x15(or(== r3 0)(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0)))trim_gen(call\"rt_w2p_pool_park\"ws2 trim_gen l0_gen_seen))))))))))(call-void\"rt_w2p_poa_drop\"(+(tc-load base)69952))))")
}

// Compact Wave 2 parallel work-stealing pool routines (part 12).
// local
func xaAirRtW2pPoolG12() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_pool_park",
			[]any{[]any{alSym("$x7"), alSym("ws2"), alSym("trim_gen"), alSym("gen")}},
			alSym("i64"),
			[]any{
				alSym("$x11"),
				[]any{
					alSym("and"),
					[]any{alSym(">="), alSym("trim_gen"), 0},
					[]any{alSym("!="), alSym("trim_gen"), alSym("gen")},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("call"), "rt_w2p_pool_park_grace", alSym("ws2")},
					[]any{
						alSym("ret"),
						[]any{alSym("call"), "rt_w2p_pool_park_trim", alSym("trim_gen"), alSym("gen")},
					},
				},
				[]any{alSym("ret"), alSym("trim_gen")},
			},
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("sys-void"),
						alSym("futex"),
						[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
						128,
						alSym("ws2"),
						0,
						0,
						0,
					},
				},
				[]any{
					alSym("linux"),
					[]any{
						alSym("$x13"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
							0,
						},
						[]any{
							alSym("sys-void"),
							alSym("futex"),
							[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
							128,
							alSym("ws2"),
							0,
							0,
							0,
						},
					},
				},
				[]any{
					alSym("android"),
					[]any{
						alSym("$x13"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
							0,
						},
						[]any{
							alSym("sys-void"),
							alSym("futex"),
							[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
							128,
							alSym("ws2"),
							0,
							0,
							0,
						},
					},
				},
				[]any{
					alSym("apple"),
					[]any{
						alSym("$x13"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_stop"}},
							0,
						},
						[]any{
							alSym("sys-void"),
							alSym("futex"),
							[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
							128,
							alSym("ws2"),
							0,
							0,
							0,
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("sys-void"),
						alSym("futex"),
						[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
						128,
						alSym("ws2"),
						0,
						0,
						0,
					},
				},
			},
			[]any{alSym("ret"), alSym("trim_gen")},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_park_grace",
			[]any{[]any{alSym("ws"), alSym("i64")}},
			alSym("i64"),
			[]any{
				alSym("impl"),
				[]any{
					alSym("static"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("ts"), alSym("ptr"), []any{alSym("alloca"), 16}}},
						[]any{alSym("$x3"), alSym("ts"), 0, 0, 8, 50000000},
						[]any{
							alSym("ret"),
							[]any{
								alSym("select"),
								[]any{
									alSym("=="),
									[]any{
										alSym("sys"),
										alSym("futex"),
										[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
										128,
										alSym("ws"),
										[]any{alSym("ptr->i64"), alSym("ts")},
										0,
										0,
									},
									-110,
								},
								1,
								0,
							},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), 1}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_init_abort",
			[]any{[]any{alSym("$x7"), alSym("spawned"), alSym("plk")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("$x48"), []any{alSym("sym-addr"), "rt_pool_nworkers"}, 0, alSym("spawned")},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("spawned"), 0},
				[]any{
					alSym("$x48"),
					[]any{alSym("sym-addr"), "rt_pool_inited"},
					0,
					[]any{alSym("$x20"), 1, alSym("spawned"), 8},
				},
			},
			[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_clone_err"}},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 13).
// local
func xaAirRtW2pPoolG13() any {
	return []any{[]any{alSym("routine"), "rt_pool_ensure_init", nil, alSym("->"), nil, []any{
		alSym("if"),
		[]any{
			alSym("!="),
			[]any{
				alSym("load-acq"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
				0,
			},
			0,
		},
		[]any{alSym("ret")},
	}, []any{alSym("$x9"), []any{alSym("plk"), []any{alSym("sym-addr"), "rt_pool_lock"}}, []any{alSym("call-void"), "rt_spin_lock", alSym("plk")}, []any{
		alSym("$x11"),
		[]any{
			alSym("!="),
			[]any{
				alSym("load-acq"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_inited"}},
				0,
			},
			0,
		},
		[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
		[]any{alSym("ret")},
	}, []any{alSym("let-mv"), []any{[]any{alSym("wsz0"), alSym("i64")}, []any{alSym("mfl0"), alSym("i64")}}, []any{alSym("call"), "rt_w2p_pool_nursery_sz"}, []any{alSym("$x8"), []any{
		alSym("cap"),
		[]any{alSym("call"), "rt_w2p_pool_worker_count"},
		alSym("nw"),
		[]any{alSym("if"), []any{alSym(">"), alSym("cap"), 7}, 7, alSym("cap")},
		alSym("nid"),
		[]any{
			alSym("load-acq"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_node_id"}},
			0,
		},
		alSym("descs"),
		[]any{alSym("ptr->i64"), []any{alSym("alloca"), 280}},
		alSym("i"),
		0,
	}, []any{
		alSym("$x11"),
		[]any{alSym("<="), alSym("cap"), 0},
		[]any{alSym("$x48"), []any{alSym("sym-addr"), "rt_pool_nworkers"}, 0, 0},
		[]any{alSym("$x48"), []any{alSym("sym-addr"), "rt_pool_inited"}, 0, 1},
		[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
		[]any{alSym("ret")},
	}, []any{alSym("$x48"), []any{alSym("sym-addr"), "rt_pool_nworkers"}, 0, alSym("nw")}, []any{
		alSym("while"),
		[]any{alSym("<"), alSym("i"), alSym("nw")},
		[]any{
			alSym("$x9"),
			[]any{alSym("blk"), []any{alSym("sys"), alSym("mmap"), 0, 2228224, 3, 34, -1, 0}},
			[]any{
				alSym("if"),
				[]any{alSym("or"), []any{alSym("<="), alSym("blk"), 0}, []any{alSym("u>"), alSym("blk"), -4096}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("k"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("i")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("dp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
								},
								[]any{
									alSym("$x2"),
									alSym("kb"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
									alSym("kn"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 8},
									alSym("kw"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 16},
									alSym("ko"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 24},
									alSym("ke"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 32},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ko"), 0},
									[]any{alSym("u>"), alSym("ke"), alSym("ko")},
								},
								[]any{
									alSym("sys-void"),
									alSym("munmap"),
									alSym("ko"),
									[]any{alSym("-"), alSym("ke"), alSym("ko")},
								},
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{alSym("call-void"), "rt_w2p_pool_init_abort", 0, alSym("plk")},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), []any{alSym("sys"), alSym("mprotect"), alSym("blk"), 4096, 0}, 0},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("k"), alSym("i64"), 0}},
					[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("i")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("dp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
								},
								[]any{
									alSym("$x2"),
									alSym("kb"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
									alSym("kn"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 8},
									alSym("kw"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 16},
									alSym("ko"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 24},
									alSym("ke"),
									[]any{alSym("load"), alSym("i64"), alSym("dp"), 32},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ko"), 0},
									[]any{alSym("u>"), alSym("ke"), alSym("ko")},
								},
								[]any{
									alSym("sys-void"),
									alSym("munmap"),
									alSym("ko"),
									[]any{alSym("-"), alSym("ke"), alSym("ko")},
								},
							},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
							[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{alSym("call-void"), "rt_w2p_pool_init_abort", 0, alSym("plk")},
				},
			},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("wsz"),
					alSym("wsz0"),
					alSym("mfl"),
					alSym("mfl0"),
					alSym("ns"),
					[]any{alSym("sys"), alSym("mmap"), 0, alSym("wsz"), 3, alSym("mfl"), -1, 0},
				},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("and"),
						[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
						[]any{alSym("!="), alSym("mfl"), 34},
					},
					[]any{
						alSym("$x10"),
						alSym("wsz"),
						16777216,
						alSym("mfl"),
						34,
						alSym("ns"),
						[]any{alSym("sys"), alSym("mmap"), 0, alSym("wsz"), 3, 34, -1, 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("<="), alSym("ns"), 0}, []any{alSym("u>"), alSym("ns"), -4096}},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("k"), alSym("i64"), 0}},
						[]any{alSym("sys-void"), alSym("munmap"), alSym("blk"), 2228224},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("i")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("dp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
									},
									[]any{
										alSym("$x2"),
										alSym("kb"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
										alSym("kn"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 8},
										alSym("kw"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 16},
										alSym("ko"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 24},
										alSym("ke"),
										[]any{alSym("load"), alSym("i64"), alSym("dp"), 32},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ko"), 0},
										[]any{alSym("u>"), alSym("ke"), alSym("ko")},
									},
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("ko"),
										[]any{alSym("-"), alSym("ke"), alSym("ko")},
									},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("call-void"), "rt_w2p_pool_init_abort", 0, alSym("plk")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("mfl"), 16418},
					[]any{alSym("call-void"), "rt_w1s_thp_hint", alSym("ns"), alSym("wsz"), 0},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("os"), 0, alSym("oe"), 0},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("mfl"), 16418},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("osz"),
								[]any{alSym("shl"), alSym("wsz"), 1},
								alSym("om"),
								[]any{alSym("sys"), alSym("mmap"), 0, alSym("osz"), 3, 16418, -1, 0},
							},
							[]any{
								alSym("$x11"),
								[]any{alSym("and"), []any{alSym(">"), alSym("om"), 0}, []any{alSym("u<="), alSym("om"), -4096}},
								[]any{
									alSym("$x10"),
									alSym("os"),
									alSym("om"),
									alSym("oe"),
									[]any{alSym("+"), alSym("om"), alSym("osz")},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("$x2"),
								alSym("lid"),
								[]any{alSym("call"), "rt_w2p_alloc_local_id"},
								alSym("tc"),
								[]any{alSym("+"), alSym("blk"), 2097152},
							},
							[]any{alSym("tp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("tc")}},
							[]any{
								alSym("dp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
							},
						},
						[]any{
							alSym("$x3"),
							alSym("tp"),
							0,
							alSym("tc"),
							8,
							[]any{
								alSym("or"),
								[]any{alSym("shl"), alSym("nid"), 32},
								[]any{alSym("and"), alSym("lid"), 4294967295},
							},
							16,
							alSym("ns"),
							24,
							[]any{alSym("+"), alSym("ns"), alSym("wsz")},
							32,
							alSym("wsz"),
							40,
							alSym("os"),
							48,
							alSym("oe"),
							56,
							alSym("os"),
							64,
							0,
							72,
							0,
							80,
							alSym("wsz"),
							120,
							0,
							136,
							0,
						},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 232, []any{nil}},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 240, []any{nil}},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 248, []any{nil}},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 256, []any{nil}},
						[]any{alSym("$x3"), alSym("tp"), 272, 2, 504, []any{alSym("+"), alSym("blk"), 131072}},
						[]any{alSym("store"), alSym("val"), alSym("tp"), 65480, []any{nil}},
						[]any{alSym("store"), alSym("i64"), alSym("tp"), 69648, 0},
						[]any{
							alSym("$x3"),
							alSym("dp"),
							0,
							alSym("blk"),
							8,
							alSym("ns"),
							16,
							alSym("wsz"),
							24,
							alSym("os"),
							32,
							alSym("oe"),
						},
					},
				},
			},
		},
		[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
	}, []any{alSym("set!"), alSym("i"), 0}, []any{alSym("while"), []any{alSym("<"), alSym("i"), alSym("nw")}, []any{
		alSym("impl"),
		[]any{
			alSym("apple"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("dp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
					},
					[]any{
						alSym("$x2"),
						alSym("blk"),
						[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
						alSym("tc"),
						[]any{alSym("+"), alSym("blk"), 2097152},
						alSym("hout"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
						alSym("tid"),
						[]any{
							alSym("call"),
							"rt_pal_thread_spawn_tc_lib",
							[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
							0,
							alSym("tc"),
							alSym("hout"),
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">="), alSym("tid"), 0},
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_lib_init_state"}},
								0,
							},
							0,
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ep"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "rt_lib_pool_thr"},
										[]any{alSym("shl"), alSym("i"), 4},
									},
								},
							},
						},
						[]any{
							alSym("$x3"),
							alSym("ep"),
							0,
							[]any{alSym("$x20"), []any{alSym("$x6"), alSym("hout"), 0}, 1, 63},
							8,
							alSym("tc"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("tid"), 0},
					[]any{
						alSym("$x9"),
						[]any{alSym("k"), alSym("i")},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("nw")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("dp2"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
									},
									[]any{
										alSym("$x2"),
										alSym("kb"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 0},
										alSym("kn"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 8},
										alSym("kw"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 16},
										alSym("ko"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 24},
										alSym("ke"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 32},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ko"), 0},
										[]any{alSym("u>"), alSym("ke"), alSym("ko")},
									},
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("ko"),
										[]any{alSym("-"), alSym("ke"), alSym("ko")},
									},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("call-void"), "rt_w2p_pool_init_abort", alSym("i"), alSym("plk")},
					},
				},
			},
		},
		[]any{
			alSym("android"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("dp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
					},
					[]any{
						alSym("$x2"),
						alSym("blk"),
						[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
						alSym("tc"),
						[]any{alSym("+"), alSym("blk"), 2097152},
						alSym("hout"),
						[]any{alSym("ptr->i64"), []any{alSym("alloca"), 8}},
						alSym("tid"),
						[]any{
							alSym("call"),
							"rt_pal_thread_spawn_tc",
							[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
							0,
							alSym("tc"),
							alSym("hout"),
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("tid"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ep"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("sym-addr"), "rt_lib_pool_thr"},
										[]any{alSym("shl"), alSym("i"), 4},
									},
								},
							},
						},
						[]any{alSym("$x3"), alSym("ep"), 0, []any{alSym("$x6"), alSym("hout"), 0}, 8, alSym("tc")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("tid"), 0},
					[]any{
						alSym("$x9"),
						[]any{alSym("k"), alSym("i")},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("nw")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("dp2"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
									},
									[]any{
										alSym("$x2"),
										alSym("kb"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 0},
										alSym("kn"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 8},
										alSym("kw"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 16},
										alSym("ko"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 24},
										alSym("ke"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 32},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ko"), 0},
										[]any{alSym("u>"), alSym("ke"), alSym("ko")},
									},
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("ko"),
										[]any{alSym("-"), alSym("ke"), alSym("ko")},
									},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("$x48"), []any{alSym("sym-addr"), "rt_pool_nworkers"}, 0, alSym("i")},
						[]any{
							alSym("$x48"),
							[]any{alSym("sym-addr"), "rt_pool_inited"},
							0,
							[]any{alSym("$x20"), 1, alSym("i"), 8},
						},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("plk")},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("portable"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("dp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("i"), 40}}},
					},
					[]any{
						alSym("$x2"),
						alSym("blk"),
						[]any{alSym("load"), alSym("i64"), alSym("dp"), 0},
						alSym("tc"),
						[]any{alSym("+"), alSym("blk"), 2097152},
						alSym("tid"),
						[]any{
							alSym("call"),
							"rt_pal_spawn_thread",
							[]any{alSym("sym-addr"), "rt_pool_worker_entry"},
							0,
							alSym("blk"),
							2097152,
							alSym("tc"),
							0,
						},
					},
				},
				[]any{
					alSym("impl"),
					[]any{alSym("static"), []any{alSym("progn")}},
					[]any{
						alSym("linux"),
						[]any{
							alSym("if"),
							[]any{alSym("u<="), alSym("tid"), -4096},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ep"),
										alSym("ptr"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("sym-addr"), "rt_lib_pool_thr"}, []any{alSym("shl"), alSym("i"), 4}},
										},
									},
								},
								[]any{alSym("$x3"), alSym("ep"), 0, alSym("tid"), 8, alSym("tc")},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("u>"), alSym("tid"), -4096},
					[]any{
						alSym("$x9"),
						[]any{alSym("k"), alSym("i")},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("nw")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("dp2"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("descs"), []any{alSym("*"), alSym("k"), 40}}},
									},
									[]any{
										alSym("$x2"),
										alSym("kb"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 0},
										alSym("kn"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 8},
										alSym("kw"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 16},
										alSym("ko"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 24},
										alSym("ke"),
										[]any{alSym("load"), alSym("i64"), alSym("dp2"), 32},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("!="), alSym("ko"), 0},
										[]any{alSym("u>"), alSym("ke"), alSym("ko")},
									},
									[]any{
										alSym("sys-void"),
										alSym("munmap"),
										alSym("ko"),
										[]any{alSym("-"), alSym("ke"), alSym("ko")},
									},
								},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kn"), alSym("kw")},
								[]any{alSym("sys-void"), alSym("munmap"), alSym("kb"), 2228224},
							},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
						},
						[]any{alSym("call-void"), "rt_w2p_pool_init_abort", alSym("i"), alSym("plk")},
					},
				},
			},
		},
	}, []any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}}}, []any{
		alSym("$x48"),
		[]any{alSym("sym-addr"), "rt_pool_inited"},
		0,
		[]any{
			alSym("$x20"),
			1,
			[]any{alSym("if"), []any{alSym("=="), alSym("mfl0"), 16418}, alSym("cap"), alSym("nw")},
			8,
		},
	}, []any{alSym("call-void"), "rt_spin_unlock", alSym("plk")}}}}}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 14).
// local
func xaAirRtW2pPoolG14() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w2p_pool_run_l0",
		[]any{[]any{alSym("job"), alSym("i64")}},
		alSym("->"),
		nil,
		[]any{
			alSym("$x8"),
			[]any{
				alSym("save_buf"),
				[]any{alSym("ptr->i64"), []any{alSym("alloca"), 3088}},
				alSym("jn"),
				[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 8},
				alSym("slim"),
				[]any{alSym("tc-load"), alSym("stack-limit")},
				alSym("can_steal"),
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), alSym("slim"), 0},
						[]any{
							alSym("and"),
							[]any{alSym("u<="), alSym("slim"), -8193},
							[]any{alSym("u>"), []any{alSym("fp-get")}, []any{alSym("+"), alSym("slim"), 8192}},
						},
					},
					1,
					0,
				},
			},
			[]any{
				alSym("$x12"),
				alSym("can_steal"),
				[]any{alSym("call-void"), "rt_w2p_pool_enter_steal", alSym("save_buf"), 0},
			},
			[]any{alSym("$x48"), []any{alSym("sym-addr"), "rt_pool_l0_done"}, 0, 0},
			[]any{alSym("$x48"), []any{alSym("sym-addr"), "rt_pool_l0_job"}, 0, alSym("job")},
			[]any{
				alSym("xadd"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_gen"}},
				0,
				1,
			},
			[]any{
				alSym("xadd"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_wake_seq"}},
				0,
				1,
			},
			[]any{
				alSym("sys-void"),
				alSym("futex"),
				[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
				129,
				[]any{
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
					0,
				},
				0,
				0,
				0,
			},
			[]any{
				alSym("$x12"),
				alSym("can_steal"),
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_w2p_pool_grow", []any{alSym("-"), alSym("jn"), 1}},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("idx"),
								[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 16, 1},
							},
							[]any{alSym("if"), []any{alSym("u>="), alSym("idx"), alSym("jn")}, []any{alSym("break")}},
							[]any{alSym("call-void"), "rt_pool_exec_task", alSym("job"), alSym("idx")},
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("nw"),
						alSym("i64"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
							0,
						},
					},
					[]any{
						alSym("done_p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l0_done"}},
					},
					[]any{alSym("sp"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("sp"), 1024},
					[]any{
						alSym("if"),
						[]any{alSym("u>="), []any{alSym("load-acq"), alSym("i64"), alSym("done_p"), 0}, alSym("nw")},
						[]any{alSym("break")},
					},
					[]any{alSym("spin-hint")},
					[]any{alSym("set!"), alSym("sp"), []any{alSym("+"), alSym("sp"), 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("$x9"),
						[]any{alSym("d"), []any{alSym("load-acq"), alSym("i64"), alSym("done_p"), 0}},
						[]any{alSym("if"), []any{alSym("u>="), alSym("d"), alSym("nw")}, []any{alSym("break")}},
						[]any{
							alSym("sys-void"),
							alSym("futex"),
							[]any{alSym("sym-addr"), "rt_pool_l0_done"},
							128,
							alSym("d"),
							0,
							0,
							0,
						},
					},
				},
			},
			[]any{alSym("$x48"), []any{alSym("sym-addr"), "rt_pool_l0_job"}, 0, 0},
			[]any{
				alSym("$x12"),
				alSym("can_steal"),
				[]any{alSym("call-void"), "rt_w2p_pool_exit_steal", alSym("save_buf")},
			},
		},
	}, []any{alSym("routine"), "rt_b_pmap", []any{[]any{alSym("fn"), alSym("val")}, []any{alSym("xs"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{
		alSym("if"),
		[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_sb_cap_err"},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fn")}, 7}, 4},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_err_notfn"},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{
		alSym("impl"),
		[]any{alSym("wasm32"), []any{alSym("progn")}},
		[]any{
			alSym("portable"),
			[]any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", []any{alSym("val->i64"), alSym("fn")}},
			[]any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", []any{alSym("val->i64"), alSym("xs")}},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), []any{alSym("val->i64"), alSym("xs")}, 7},
		[]any{alSym("ret"), []any{nil}},
	}, []any{alSym("let"), []any{[]any{alSym("cur"), alSym("val"), alSym("xs")}, []any{alSym("cnt"), alSym("i64"), 0}}, []any{
		alSym("while"),
		[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
			[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
		},
		[]any{alSym("set!"), alSym("cnt"), []any{alSym("+"), alSym("cnt"), 1}},
		[]any{
			alSym("set!"),
			alSym("cur"),
			[]any{
				alSym("load"),
				alSym("val"),
				[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
				16,
			},
		},
	}, []any{alSym("impl"), []any{
		alSym("wasm32"),
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("racc"), alSym("val"), []any{nil}},
				[]any{alSym("c3"), alSym("val"), alSym("xs")},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("c3")}, 7}, 1},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("hd"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c3")}, 1}},
								8,
							},
						},
						[]any{
							alSym("tl"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c3")}, 1}},
								16,
							},
						},
					},
					[]any{alSym("set!"), alSym("c3"), alSym("tl")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rv"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{alSym("call-clo"), alSym("fn"), alSym("hd")},
									[]any{alSym("call"), "rt_w2p_wasm_call1", alSym("fn"), alSym("hd")},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("racc"),
							[]any{alSym("call"), "rt_b_cons", alSym("rv"), alSym("racc")},
						},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("call"), "rt_b_reverse", alSym("racc")}},
		},
	}, []any{
		alSym("portable"),
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("cnt"), 1},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("el"),
						alSym("val"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("xs")}, 1}},
							8,
						},
					},
					[]any{alSym("av"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 1}},
				},
				[]any{
					alSym("call-void"),
					"rt_rem_slot",
					[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av")}, 5}, 16},
					[]any{alSym("val->i64"), alSym("el")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("r"),
							alSym("val"),
							[]any{alSym("call"), "rt_call_clo_task_vec", alSym("fn"), alSym("av")},
						},
					},
					[]any{alSym("ret"), []any{alSym("call"), "rt_b_cons", alSym("r"), []any{nil}}},
				},
			},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("use_pool"), 0, alSym("l0lk"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}},
			[]any{
				alSym("$x11"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2},
					[]any{alSym("=="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
				},
				[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
				[]any{alSym("call-void"), "rt_pool_ensure_init"},
				[]any{
					alSym("if"),
					[]any{
						alSym(">"),
						[]any{
							alSym("load-acq"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
							0,
						},
						0,
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
						[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
						[]any{
							alSym("$x11"),
							alSym("ok"),
							[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
							[]any{alSym("set!"), alSym("use_pool"), 1},
						},
					},
				},
			},
			[]any{
				alSym("$x12"),
				alSym("use_pool"),
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("$x2"),
							alSym("job"),
							[]any{alSym("call"), "rt_w2p_pool_prep_job", 0, alSym("cnt"), alSym("l0lk")},
							alSym("in_a"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
						},
						[]any{alSym("c2"), alSym("val"), alSym("xs")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{alSym("$x50"), alSym("job"), 56, alSym("fn")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cnt")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("hd"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
										8,
									},
								},
								[]any{
									alSym("tl"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
										16,
									},
								},
							},
							[]any{
								alSym("storex"),
								alSym("val"),
								[]any{alSym("i64->ptr"), alSym("in_a")},
								alSym("i"),
								8,
								0,
								alSym("hd"),
							},
							[]any{alSym("set!"), alSym("c2"), alSym("tl")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
					[]any{
						alSym("$x8"),
						[]any{
							alSym("out_a"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
							alSym("mbytes"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48},
							alSym("local_out"),
							[]any{alSym("ptr->i64"), []any{alSym("alloca"), 1008}},
							alSym("res_arr"),
							alSym("out_a"),
						},
						[]any{
							alSym("$x13"),
							alSym("mbytes"),
							[]any{
								alSym("progn"),
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("local_out")},
									[]any{alSym("i64->ptr"), alSym("out_a")},
									[]any{alSym("shl"), alSym("cnt"), 3},
								},
								[]any{alSym("set!"), alSym("res_arr"), alSym("local_out")},
							},
						},
						[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
						[]any{
							alSym("call-void"),
							"rt_w2p_pool_check_traps",
							alSym("res_arr"),
							alSym("cnt"),
							[]any{alSym("$x12"), alSym("mbytes"), 1, 0},
							alSym("job"),
							0,
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
							[]any{
								alSym("$x45"),
								[]any{alSym("+"), alSym("tc0"), 69656},
								0,
								[]any{alSym("$x12"), alSym("mbytes"), alSym("job"), 0},
							},
							[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69664}, 0, alSym("mbytes")},
							[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69672}, 0, alSym("res_arr")},
							[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69680}, 0, alSym("cnt")},
							[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69688}, 0, 0},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("acc"), alSym("val"), []any{nil}},
								[]any{alSym("k"), alSym("i64"), []any{alSym("-"), alSym("cnt"), 1}},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">="), alSym("k"), 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("enc"),
											alSym("i64"),
											[]any{
												alSym("loadx"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("res_arr")},
												alSym("k"),
												8,
												0,
											},
										},
										[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", alSym("enc"), 0}},
									},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("res_arr")},
										alSym("k"),
										8,
										0,
										0,
									},
									[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("dv"), alSym("acc")}},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
							[]any{
								alSym("$x12"),
								alSym("mbytes"),
								[]any{alSym("sys-void"), alSym("munmap"), alSym("job"), alSym("mbytes")},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69656}, 0, 0},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69664}, 0, 0},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69672}, 0, 0},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69680}, 0, 0},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69688}, 0, 0},
							},
							[]any{alSym("ret"), alSym("acc")},
						},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("racc"), alSym("val"), []any{nil}},
					[]any{alSym("c3"), alSym("val"), alSym("xs")},
					[]any{alSym("av"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("c3")}, 7}, 1},
					[]any{alSym("call-void"), "rt_w1s_sb_tick"},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hd"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c3")}, 1}},
									8,
								},
							},
							[]any{
								alSym("tl"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c3")}, 1}},
									16,
								},
							},
						},
						[]any{alSym("set!"), alSym("c3"), alSym("tl")},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av")}, 5}, 16},
							[]any{alSym("val->i64"), alSym("hd")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("rv"),
									alSym("val"),
									[]any{alSym("call"), "rt_call_clo_task_vec", alSym("fn"), alSym("av")},
								},
							},
							[]any{
								alSym("set!"),
								alSym("racc"),
								[]any{alSym("call"), "rt_b_cons", alSym("rv"), alSym("racc")},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("call"), "rt_b_reverse", alSym("racc")}},
			},
		},
	}}}}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 15).
// local
func xaAirRtW2pPoolG15() any {
	return []any{[]any{alSym("routine"), "rt_b_pmap_vec", []any{[]any{alSym("fn"), alSym("val")}, []any{alSym("v"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("fn")}, 7}, 4},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_err_notfn"},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{alSym("let"), []any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
						0,
					},
					248,
				},
				104,
			},
		},
		[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
	}, []any{
		alSym("impl"),
		[]any{alSym("wasm32"), []any{alSym("progn")}},
		[]any{
			alSym("portable"),
			[]any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", []any{alSym("val->i64"), alSym("fn")}},
			[]any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", alSym("wv")},
		},
	}, []any{alSym("let"), []any{
		[]any{
			alSym("n"),
			alSym("i64"),
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
				8,
			},
		},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("n"), 0},
		[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 0}},
	}, []any{
		alSym("impl"),
		[]any{
			alSym("wasm32"),
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("el"),
								alSym("val"),
								[]any{
									alSym("loadx"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
									alSym("i"),
									8,
									16,
								},
							},
							[]any{
								alSym("rv"),
								alSym("val"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
									[]any{alSym("call-clo"), alSym("fn"), alSym("el")},
									[]any{alSym("call"), "rt_w2p_wasm_call1", alSym("fn"), alSym("el")},
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
								[]any{alSym("+"), 16, []any{alSym("shl"), alSym("i"), 3}},
							},
							[]any{alSym("val->i64"), alSym("rv")},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("portable"),
			[]any{
				alSym("$x9"),
				[]any{alSym("use_pool"), 0, alSym("l0lk"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}},
				[]any{
					alSym("$x11"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2},
						[]any{alSym(">="), alSym("n"), 4},
						[]any{alSym("=="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
					},
					[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
					[]any{alSym("call-void"), "rt_pool_ensure_init"},
					[]any{
						alSym("if"),
						[]any{
							alSym(">"),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
								0,
							},
							0,
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
							[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
							[]any{
								alSym("$x11"),
								alSym("ok"),
								[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
								[]any{alSym("set!"), alSym("use_pool"), 1},
							},
						},
					},
				},
				[]any{
					alSym("$x12"),
					alSym("use_pool"),
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("n"), 126},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("job"),
								[]any{alSym("call"), "rt_w2p_pool_prep_job", 0, alSym("n"), alSym("l0lk")},
								alSym("in_a"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
								alSym("i"),
								0,
							},
							[]any{alSym("$x50"), alSym("job"), 56, alSym("fn")},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("n")},
								[]any{
									alSym("storex"),
									alSym("val"),
									[]any{alSym("i64->ptr"), alSym("in_a")},
									alSym("i"),
									8,
									0,
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("out_a"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
									alSym("local_out"),
									[]any{alSym("ptr->i64"), []any{alSym("alloca"), 1008}},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("local_out")},
									[]any{alSym("i64->ptr"), alSym("out_a")},
									[]any{alSym("shl"), alSym("n"), 3},
								},
								[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
								[]any{alSym("call-void"), "rt_w2p_pool_check_traps", alSym("local_out"), alSym("n"), 0, 0, 0},
								[]any{
									alSym("ret"),
									[]any{alSym("call"), "rt_w2p_pmap_vec_dec_direct", alSym("local_out"), alSym("n")},
								},
							},
						},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("nw"),
								[]any{alSym("call"), "rt_w2p_pool_chunk_workers"},
								alSym("nchunks"),
								[]any{alSym("shl"), []any{alSym("+"), alSym("nw"), 1}, 1},
								alSym("job"),
								[]any{alSym("call"), "rt_w2p_pool_prep_job", 3, alSym("nchunks"), alSym("l0lk")},
								alSym("in_a"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
								alSym("c"),
								0,
								alSym("prev"),
								0,
							},
							[]any{alSym("$x50"), alSym("job"), 56, alSym("fn")},
							[]any{alSym("$x50"), alSym("job"), 24, alSym("v")},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("c"), alSym("nchunks")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hi"),
											alSym("i64"),
											[]any{
												alSym("udiv"),
												[]any{alSym("*"), []any{alSym("+"), alSym("c"), 1}, alSym("n")},
												alSym("nchunks"),
											},
										},
									},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("in_a")},
										alSym("c"),
										8,
										0,
										[]any{alSym("$x28"), alSym("prev"), 32, alSym("hi")},
									},
									[]any{alSym("set!"), alSym("prev"), alSym("hi")},
								},
								[]any{alSym("set!"), alSym("c"), []any{alSym("+"), alSym("c"), 1}},
							},
							[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
							[]any{
								alSym("$x9"),
								[]any{
									alSym("out_a"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
									alSym("local_out"),
									[]any{alSym("ptr->i64"), []any{alSym("alloca"), 256}},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), alSym("local_out")},
									[]any{alSym("i64->ptr"), alSym("out_a")},
									[]any{alSym("shl"), alSym("nchunks"), 3},
								},
								[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
								[]any{
									alSym("call-void"),
									"rt_w2p_pool_check_traps",
									alSym("local_out"),
									alSym("nchunks"),
									0,
									0,
									0,
								},
								[]any{
									alSym("ret"),
									[]any{
										alSym("call"),
										"rt_w2p_pmap_vec_dec_chunks",
										alSym("local_out"),
										alSym("nchunks"),
										alSym("n"),
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
						[]any{alSym("i"), alSym("i64"), 0},
						[]any{alSym("av"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 1}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{alSym("call-void"), "rt_w1s_sb_tick"},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("av")}, 5}, 16},
								[]any{alSym("val->i64"), alSym("el")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("rv"),
										alSym("val"),
										[]any{alSym("call"), "rt_call_clo_task_vec", alSym("fn"), alSym("av")},
									},
								},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
										[]any{alSym("+"), 16, []any{alSym("*"), alSym("i"), 8}},
									},
									[]any{alSym("val->i64"), alSym("rv")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}}}}, []any{
		alSym("routine"),
		"rt_w2p_pool_rec_set",
		[]any{[]any{alSym("$x7"), alSym("arr"), alSym("m")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
			[]any{alSym("$x45"), []any{alSym("+"), alSym("tc"), 69656}, 0, 0},
			[]any{alSym("$x45"), []any{alSym("+"), alSym("tc"), 69664}, 0, 0},
			[]any{alSym("$x45"), []any{alSym("+"), alSym("tc"), 69672}, 0, alSym("arr")},
			[]any{alSym("$x45"), []any{alSym("+"), alSym("tc"), 69680}, 0, alSym("m")},
			[]any{alSym("$x45"), []any{alSym("+"), alSym("tc"), 69688}, 0, 0},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_pool_dec_par_p",
		[]any{[]any{alSym("e"), alSym("i64")}},
		alSym("i64"),
		[]any{
			alSym("if"),
			[]any{alSym("!="), []any{alSym("and"), alSym("e"), 7}, 1},
			[]any{alSym("ret"), 0},
		},
		[]any{
			alSym("$x9"),
			[]any{alSym("msg"), []any{alSym("and"), alSym("e"), -8}},
			[]any{alSym("$x12"), []any{alSym("$x6"), alSym("msg"), 40}, []any{alSym("ret"), 0}},
			[]any{
				alSym("ret"),
				[]any{
					alSym("select"),
					[]any{
						alSym("!="),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("msg")}, 32},
						0,
					},
					1,
					0,
				},
			},
		},
	}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 16).
// local
func xaAirRtW2pPoolG16() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w2p_pool_decode_par",
			[]any{[]any{alSym("$x7"), alSym("arr"), alSym("m")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("if"),
				[]any{
					alSym("<"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
						0,
					},
					2,
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("total"),
					0,
					alSym("k"),
					0,
					alSym("l0lk"),
					[]any{alSym("sym-addr"), "rt_pool_l0_lock"},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("m")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("e"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("k"), 8, 0},
						},
						[]any{
							alSym("$x12"),
							[]any{alSym("call"), "rt_w2p_pool_dec_par_p", alSym("e")},
							[]any{
								alSym("$x23"),
								alSym("total"),
								[]any{alSym("$x6"), []any{alSym("and"), alSym("e"), -8}, 32},
							},
						},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("u<"), alSym("total"), 65536},
						[]any{alSym("u>"), alSym("total"), 536870912},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
					[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
					[]any{alSym("if"), []any{alSym("not"), alSym("ok")}, []any{alSym("ret"), 0}},
				},
				[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
				[]any{
					alSym("$x8"),
					[]any{
						alSym("base"),
						[]any{alSym("call"), "rt_alloc", alSym("total")},
						alSym("job"),
						[]any{alSym("call"), "rt_w2p_pool_prep_job", 5, alSym("m"), alSym("l0lk")},
						alSym("in_a"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
						alSym("out_a"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
						alSym("off"),
						alSym("base"),
					},
					[]any{alSym("set!"), alSym("k"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("m")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("e"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("k"), 8, 0},
							},
							[]any{
								alSym("$x12"),
								[]any{alSym("call"), "rt_w2p_pool_dec_par_p", alSym("e")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("in_a")},
										alSym("k"),
										8,
										0,
										[]any{alSym("and"), alSym("e"), -8},
									},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("out_a")},
										alSym("k"),
										8,
										0,
										alSym("off"),
									},
									[]any{alSym("$x23"), alSym("off"), []any{alSym("$x6"), []any{alSym("and"), alSym("e"), -8}, 32}},
								},
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("in_a")},
									alSym("k"),
									8,
									0,
									0,
								},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
					[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
					[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
					[]any{alSym("ret"), alSym("base")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pool_dec_at",
			[]any{[]any{alSym("$x7"), alSym("e"), alSym("dst")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("$x8"),
				[]any{
					alSym("msg"),
					[]any{alSym("and"), alSym("e"), -8},
					alSym("root"),
					[]any{alSym("$x6"), alSym("msg"), 24},
				},
				[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("msg")},
				[]any{
					alSym("$x14"),
					[]any{
						alSym("and"),
						[]any{alSym("<"), alSym("root"), 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("root"), 7}, 0},
					},
					[]any{
						alSym("i64->val"),
						[]any{alSym("+"), alSym("root"), []any{alSym("xor"), alSym("dst"), -9223372036854775808}},
					},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), alSym("root")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pmap_vec_dec_direct",
			[]any{[]any{alSym("$x7"), alSym("arr"), alSym("n")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w2p_pool_rec_set", alSym("arr"), alSym("n")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
					[]any{
						alSym("$x2"),
						alSym("off"),
						[]any{alSym("call"), "rt_w2p_pool_decode_par", alSym("arr"), alSym("n")},
						alSym("k"),
						0,
					},
				},
				[]any{
					alSym("$x12"),
					alSym("off"),
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("k"), alSym("n")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("e"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("k"), 8, 0},
							},
							[]any{
								alSym("$x12"),
								[]any{alSym("call"), "rt_w2p_pool_dec_par_p", alSym("e")},
								[]any{
									alSym("$x9"),
									[]any{alSym("sz"), []any{alSym("$x6"), []any{alSym("and"), alSym("e"), -8}, 32}},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("arr")},
										alSym("k"),
										8,
										0,
										5,
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("dv"),
												alSym("val"),
												[]any{alSym("call"), "rt_w2p_pool_dec_at", alSym("e"), alSym("off")},
											},
										},
										[]any{
											alSym("call-void"),
											"rt_rem_slot",
											[]any{
												alSym("+"),
												[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
												[]any{alSym("+"), 16, []any{alSym("shl"), alSym("k"), 3}},
											},
											[]any{alSym("val->i64"), alSym("dv")},
										},
									},
									[]any{alSym("$x23"), alSym("off"), alSym("sz")},
								},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
					},
				},
				[]any{alSym("set!"), alSym("k"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("n")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("e"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("k"), 8, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("e"), 5},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", alSym("e"), 0}}},
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("arr")},
									alSym("k"),
									8,
									0,
									5,
								},
								[]any{
									alSym("call-void"),
									"rt_rem_slot",
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
										[]any{alSym("+"), 16, []any{alSym("shl"), alSym("k"), 3}},
									},
									[]any{alSym("val->i64"), alSym("dv")},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{alSym("call"), "rt_w2p_pool_rec_clear"},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pmap_vec_put_chunk",
			[]any{
				[]any{alSym("out"), alSym("val")},
				[]any{alSym("subv"), alSym("val")},
				[]any{alSym("lo"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{
				alSym("$x9"),
				[]any{
					alSym("sn"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("subv")}, 5}},
						8,
					},
					alSym("si"),
					0,
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("si"), alSym("sn")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("el"),
								alSym("val"),
								[]any{
									alSym("loadx"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("subv")}, 5}},
									alSym("si"),
									8,
									16,
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_rem_slot",
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
								[]any{alSym("+"), 16, []any{alSym("shl"), []any{alSym("+"), alSym("lo"), alSym("si")}, 3}},
							},
							[]any{alSym("val->i64"), alSym("el")},
						},
					},
					[]any{alSym("set!"), alSym("si"), []any{alSym("+"), alSym("si"), 1}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w2p_pmap_vec_dec_chunks",
			[]any{[]any{alSym("$x7"), alSym("arr"), alSym("nchunks"), alSym("n")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_w2p_pool_rec_set", alSym("arr"), alSym("nchunks")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
					[]any{
						alSym("$x2"),
						alSym("off"),
						[]any{alSym("call"), "rt_w2p_pool_decode_par", alSym("arr"), alSym("nchunks")},
						alSym("ci"),
						0,
					},
				},
				[]any{
					alSym("$x12"),
					alSym("off"),
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("ci"), alSym("nchunks")},
						[]any{
							alSym("$x9"),
							[]any{
								alSym("e"),
								[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("ci"), 8, 0},
							},
							[]any{
								alSym("$x12"),
								[]any{alSym("call"), "rt_w2p_pool_dec_par_p", alSym("e")},
								[]any{
									alSym("$x9"),
									[]any{alSym("sz"), []any{alSym("$x6"), []any{alSym("and"), alSym("e"), -8}, 32}},
									[]any{
										alSym("storex"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("arr")},
										alSym("ci"),
										8,
										0,
										5,
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("subv"),
												alSym("val"),
												[]any{alSym("call"), "rt_w2p_pool_dec_at", alSym("e"), alSym("off")},
											},
										},
										[]any{
											alSym("call-void"),
											"rt_w2p_pmap_vec_put_chunk",
											alSym("out"),
											alSym("subv"),
											[]any{alSym("udiv"), []any{alSym("*"), alSym("ci"), alSym("n")}, alSym("nchunks")},
										},
									},
									[]any{alSym("$x23"), alSym("off"), alSym("sz")},
								},
							},
						},
						[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
					},
				},
				[]any{alSym("set!"), alSym("ci"), 0},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("ci"), alSym("nchunks")},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("e"),
							[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("arr")}, alSym("ci"), 8, 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("e"), 5},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("subv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", alSym("e"), 0}}},
								[]any{
									alSym("storex"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), alSym("arr")},
									alSym("ci"),
									8,
									0,
									5,
								},
								[]any{
									alSym("call-void"),
									"rt_w2p_pmap_vec_put_chunk",
									alSym("out"),
									alSym("subv"),
									[]any{alSym("udiv"), []any{alSym("*"), alSym("ci"), alSym("n")}, alSym("nchunks")},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("ci"), []any{alSym("+"), alSym("ci"), 1}},
				},
				[]any{alSym("call"), "rt_w2p_pool_rec_clear"},
				[]any{alSym("ret"), alSym("out")},
			},
		},
	}
}

// Compact Wave 2 parallel work-stealing pool routines (sub-part 17.1).
// local
func xaAirRtW2pPoolG17S1() any {
	return xaStdParseLisp("$x9(is_list 0 n 0 wx(val->i64 xs))(if(==(and wx 7)1)(let((cur val xs))(set! is_list 1)(while(!=(val->i64 cur)7)(if(!=(and(val->i64 cur)7)1)(progn(call-void\"rt_err_pair\")(ret(nil))))(set! n(+ n 1))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16))))(if(==(and wx 7)5)($x9(sub(and(load i64(i64->ptr(- wx 5))0)248))(if(or(== sub 104)(== sub 136)(== sub 56)(== sub 88)(== sub 184)(== sub 248))(set! n(load i64(i64->ptr(- wx 5))8))(progn(call-void\"rt_err_type\")(ret(nil)))))(progn(call-void\"rt_err_type\")(ret(nil)))))(if(== n 0)(ret init))(impl(wasm32(let*(($x2 k0(shr n 5)nchunks(if(< k0 1)1(if(> k0 4096)4096 k0))c 0 idx 0)(cur val xs)(total val init))(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks))(cacc val init))(while(< idx hi)(let((el val(nil)))(if(!= is_list 0)(progn(set! el(load val(i64->ptr(-(val->i64 cur)1))8))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16)))(set! el(call\"rt_w2p_coll_elem\"xs idx)))(let((mv val(if(==(tc-load arena-depth)0)(call-clo map_fn el)(call\"rt_w2p_wasm_call1\"map_fn el))))(set! cacc(if(==(tc-load arena-depth)0)(call-clo combine cacc mv)(call\"rt_w2p_wasm_call2\"combine cacc mv)))))(set! idx(+ idx 1)))(if(== c 0)($x10 total cacc total(if(==(tc-load arena-depth)0)(call-clo combine total cacc)(call\"rt_w2p_wasm_call2\"combine total cacc)))))(set! c(+ c 1)))(ret total)))(portable($x8(k0(shr n 5)nchunks(if(< k0 1)1(if(> k0 4096)4096 k0))use_pool 0 l0lk(sym-addr\"rt_pool_l0_lock\"))($x11(and(!=(tc-load sandbox)2)(!=(tc-load non-main)2)(>= nchunks 2)(==(call\"rt_w2p_in_jit_call_p\")0))(call-void\"rt_w2p_enter_multicore\")(call-void\"rt_pool_ensure_init\")(if(>(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0)0)(let-mv((old i64)(ok b1))(cas i64(i64->ptr l0lk)0 0 1)($x11 ok(call-void\"rt_w2p_tc_lock_set\"4)(set! use_pool 1)))))($x12 use_pool(let((coll val xs))(if(!= is_list 0)(let((v val(call\"rt_w2p_alloc_vec_nil\"n))(c2 val xs)(i i64 0))(while(< i n)(let((hd val(load val(i64->ptr(-(val->i64 c2)1))8))(tl val(load val(i64->ptr(-(val->i64 c2)1))16)))(storex val(i64->ptr(-(val->i64 v)5))i 8 16 hd)(set! c2 tl))(set! i(+ i 1)))(set! coll v)))($x8(ctx(ptr->i64(alloca 24))job(call\"rt_w2p_pool_prep_job\"4 nchunks l0lk)in_a(load i64(i64->ptr job)32)c 0 prev 0)($x50 ctx 0 coll)($x50 ctx 8 combine)($x50 ctx 16 init)($x45 job 24 ctx)($x50 job 56 map_fn)(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks)))(storex i64(i64->ptr in_a)c 8 0($x28 prev 32 hi))(set! prev hi))(set! c(+ c 1)))(call-void\"rt_w2p_pool_run_l0\"job)($x8(out_a(load i64(i64->ptr job)40)mbytes(load i64(i64->ptr job)48)local_out(ptr->i64(alloca 1008))res_arr out_a)($x13 mbytes(progn(memcpy(i64->ptr local_out)(i64->ptr out_a)(shl nchunks 3))(set! res_arr local_out)))(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"l0lk)(let((tc0 i64(tc-load base)))($x45(+ tc0 69656)0($x12 mbytes job 0))($x45(+ tc0 69664)0 mbytes)($x45(+ tc0 69672)0 res_arr)($x45(+ tc0 69680)0 nchunks)($x45(+ tc0 69688)0 0))(let((cvec val(call\"rt_w2p_alloc_vec_nil\"nchunks))($x2 ci 0 errj -1)(err_msg val(nil)))(while(< ci nchunks)($x11(==(and(load-acq i64(i64->ptr(+ res_arr(shl ci 3)))0)7)3)(set! errj ci)(break))(let((dv val(call\"rt_w2p_pool_dec_out\"(loadx i64(i64->ptr res_arr)ci 8 0)0)))(storex i64(i64->ptr res_arr)ci 8 0 0)($x45(+(tc-load base)69688)0(+ ci 1))(call-void\"rt_rem_slot\"(+(-(val->i64 cvec)5)(+ 16(* ci 8)))(val->i64 dv)))(set! ci(+ ci 1)))(if(< errj 0)(progn($x12 mbytes(sys-void munmap job mbytes))(let((_clr i64(call\"rt_w2p_pool_rec_clear\")))(set! _clr 0)))(set! err_msg(call\"rt_w2p_pfold_take_err\"res_arr errj nchunks mbytes job)))(let((acc val(load val(i64->ptr(-(val->i64 cvec)5))16))(av2 val(call\"rt_w2p_alloc_vec_nil\"2))($x2 k 1 kend(if(< errj 0)nchunks errj)))(while(< k kend)(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 acc))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64(loadx val(i64->ptr(-(val->i64 cvec)5))k 8 16)))(set! acc(call\"rt_call_clo_task_vec\"combine av2))(set! k(+ k 1)))(if(>= errj 0)(let((emsg val(if(==(and(val->i64 err_msg)7)2)err_msg(call\"rt_b_format_sexp\"err_msg)))(av ptr(alloca 8)))(store val av 0 emsg)(call-void\"rt_b_error\"1 av)))(ret acc)))))))(let(($x2 c 0 idx 0)(cur val xs)(total val init)(av1 val(call\"rt_w2p_alloc_vec_nil\"1))(av2 val(call\"rt_w2p_alloc_vec_nil\"2)))(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks))(cacc val init))(while(< idx hi)(call-void\"rt_w1s_sb_tick\")(let((el val(nil)))(if(!= is_list 0)(progn(set! el(load val(i64->ptr(-(val->i64 cur)1))8))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16)))(set! el(call\"rt_w2p_coll_elem\"xs idx)))(call-void\"rt_rem_slot\"(+(-(val->i64 av1)5)16)(val->i64 el))(let((mv val(call\"rt_call_clo_task_vec\"map_fn av1)))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 cacc))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64 mv))(set! cacc(call\"rt_call_clo_task_vec\"combine av2))))(set! idx(+ idx 1)))(if(== c 0)(set! total cacc)(progn(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 total))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64 cacc))(set! total(call\"rt_call_clo_task_vec\"combine av2)))))(set! c(+ c 1)))(ret total)))))")
}

// Compact Wave 2 parallel work-stealing pool routines (part 17).
// local
func xaAirRtW2pPoolG17() any {
	return []any{
		append(
			[]any{
				alSym("routine"),
				"rt_b_pfold",
				[]any{
					[]any{alSym("map_fn"), alSym("val")},
					[]any{alSym("combine"), alSym("val")},
					[]any{alSym("init"), alSym("val")},
					[]any{alSym("xs"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
			},
			[]any{
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("map_fn")}, 7}, 4},
						[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("combine")}, 7}, 4},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_notfn"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("impl"),
					[]any{alSym("wasm32"), []any{alSym("progn")}},
					[]any{
						alSym("portable"),
						[]any{
							alSym("call-void"),
							"rt_ext_bytes_prescan_no_host",
							[]any{alSym("val->i64"), alSym("map_fn")},
						},
						[]any{
							alSym("call-void"),
							"rt_ext_bytes_prescan_no_host",
							[]any{alSym("val->i64"), alSym("combine")},
						},
						[]any{
							alSym("call-void"),
							"rt_ext_bytes_prescan_no_host",
							[]any{alSym("val->i64"), alSym("init")},
						},
						[]any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", []any{alSym("val->i64"), alSym("xs")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("val->i64"), alSym("xs")}, 7},
					[]any{alSym("ret"), alSym("init")},
				},
				xaAirRtW2pPoolG17S1(),
			},
		),
	}
}

// Compact Wave 2 parallel work-stealing pool routines (part 18).
// local
func xaAirRtW2pPoolG18() any {
	return []any{[]any{alSym("routine"), "rt_b_par_run", []any{[]any{alSym("thunks"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{alSym("let"), []any{[]any{alSym("wt"), alSym("i64"), []any{alSym("val->i64"), alSym("thunks")}}}, []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("wt"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wt"), 5}},
						0,
					},
					248,
				},
				104,
			},
		},
		[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_type"}, []any{alSym("ret"), []any{nil}}},
	}, []any{
		alSym("impl"),
		[]any{alSym("wasm32"), []any{alSym("progn")}},
		[]any{alSym("portable"), []any{alSym("call-void"), "rt_ext_bytes_prescan_no_host", alSym("wt")}},
	}, []any{alSym("$x9"), []any{
		alSym("n"),
		[]any{
			alSym("load"),
			alSym("i64"),
			[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wt"), 5}},
			8,
		},
		alSym("i"),
		0,
	}, []any{
		alSym("while"),
		[]any{alSym("<"), alSym("i"), alSym("n")},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("th"),
					alSym("val"),
					[]any{
						alSym("loadx"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
						alSym("i"),
						8,
						16,
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("th")}, 7}, 4},
				[]any{
					alSym("progn"),
					[]any{alSym("call-void"), "rt_err_notfn"},
					[]any{alSym("ret"), []any{nil}},
				},
			},
		},
		[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
	}, []any{
		alSym("if"),
		[]any{alSym("=="), alSym("n"), 0},
		[]any{alSym("ret"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", 0}},
	}, []any{alSym("impl"), []any{
		alSym("wasm32"),
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
				[]any{alSym("k"), alSym("i64"), 0},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("k"), alSym("n")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("th"),
							alSym("val"),
							[]any{
								alSym("loadx"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
								alSym("k"),
								8,
								16,
							},
						},
						[]any{
							alSym("rv"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("call-clo"), alSym("th")},
								[]any{alSym("call"), "rt_w2p_wasm_call0", alSym("th")},
							},
						},
					},
					[]any{
						alSym("call-void"),
						"rt_rem_slot",
						[]any{
							alSym("+"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
							[]any{alSym("+"), 16, []any{alSym("shl"), alSym("k"), 3}},
						},
						[]any{alSym("val->i64"), alSym("rv")},
					},
				},
				[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
			},
			[]any{alSym("ret"), alSym("out")},
		},
	}, []any{alSym("portable"), []any{alSym("if"), []any{
		alSym("and"),
		[]any{alSym("!="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
		[]any{alSym(">"), alSym("n"), 1},
		[]any{alSym("=="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
	}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("tc-load"), alSym("non-main")}, 2},
		[]any{
			alSym("$x9"),
			[]any{alSym("l0lk"), []any{alSym("sym-addr"), "rt_pool_l0_lock"}},
			[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
			[]any{alSym("call-void"), "rt_pool_ensure_init"},
			[]any{
				alSym("if"),
				[]any{
					alSym(">"),
					[]any{
						alSym("load-acq"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
						0,
					},
					0,
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
					[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l0lk")}, 0, 0, 1},
					[]any{
						alSym("$x11"),
						alSym("ok"),
						[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 4},
						[]any{
							alSym("$x8"),
							[]any{
								alSym("job"),
								[]any{alSym("call"), "rt_w2p_pool_prep_job", 1, alSym("n"), alSym("l0lk")},
								alSym("in_a"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 32},
								alSym("k"),
								0,
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("n")},
								[]any{
									alSym("storex"),
									alSym("val"),
									[]any{alSym("i64->ptr"), alSym("in_a")},
									alSym("k"),
									8,
									0,
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
										alSym("k"),
										8,
										16,
									},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
							[]any{alSym("call-void"), "rt_w2p_pool_run_l0", alSym("job")},
							[]any{
								alSym("$x8"),
								[]any{
									alSym("out_a"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 40},
									alSym("mbytes"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("job")}, 48},
									alSym("local_out"),
									[]any{alSym("ptr->i64"), []any{alSym("alloca"), 1008}},
									alSym("res_arr"),
									alSym("out_a"),
								},
								[]any{
									alSym("$x13"),
									alSym("mbytes"),
									[]any{
										alSym("progn"),
										[]any{alSym("memcpy"), []any{alSym("i64->ptr"), alSym("local_out")}, []any{alSym("i64->ptr"), alSym("out_a")}, []any{alSym("shl"), alSym("n"), 3}},
										[]any{alSym("set!"), alSym("res_arr"), alSym("local_out")},
									},
								},
								[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 4},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("l0lk")},
								[]any{
									alSym("call-void"),
									"rt_w2p_pool_check_traps",
									alSym("res_arr"),
									alSym("n"),
									[]any{alSym("$x12"), alSym("mbytes"), 1, 0},
									alSym("job"),
									0,
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
									[]any{
										alSym("$x45"),
										[]any{alSym("+"), alSym("tc0"), 69656},
										0,
										[]any{alSym("$x12"), alSym("mbytes"), alSym("job"), 0},
									},
									[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69664}, 0, alSym("mbytes")},
									[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69672}, 0, alSym("res_arr")},
									[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69680}, 0, alSym("n")},
									[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69688}, 0, 0},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
										[]any{alSym("m"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("m"), alSym("n")},
										[]any{alSym("let"), []any{[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", []any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("res_arr")}, alSym("m"), 8, 0}, 0}}}, []any{alSym("storex"), alSym("i64"), []any{alSym("i64->ptr"), alSym("res_arr")}, alSym("m"), 8, 0, 0}, []any{alSym("$x45"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69688}, 0, []any{alSym("+"), alSym("m"), 1}}, []any{alSym("call-void"), "rt_rem_slot", []any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5}, []any{alSym("+"), 16, []any{alSym("*"), alSym("m"), 8}}}, []any{alSym("val->i64"), alSym("dv")}}},
										[]any{alSym("set!"), alSym("m"), []any{alSym("+"), alSym("m"), 1}},
									},
									[]any{
										alSym("$x12"),
										alSym("mbytes"),
										[]any{alSym("sys-void"), alSym("munmap"), alSym("job"), alSym("mbytes")},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
										[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69656}, 0, 0},
										[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69664}, 0, 0},
										[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69672}, 0, 0},
										[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69680}, 0, 0},
										[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69688}, 0, 0},
									},
									[]any{alSym("ret"), alSym("out")},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("and"),
				[]any{
					alSym("=="),
					[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69632}, 0},
					0,
				},
				[]any{alSym("<="), alSym("n"), 16},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("l1lk"), []any{alSym("sym-addr"), "rt_pool_l1_lock"}},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
					[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("l1lk")}, 0, 0, 1},
					[]any{
						alSym("$x11"),
						alSym("ok"),
						[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 8},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("j1"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_l1_inline_job"}},
								[]any{alSym("j1p"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("j1")}},
								[]any{
									alSym("$x2"),
									alSym("in_a"),
									[]any{alSym("+"), alSym("j1"), 64},
									alSym("out_a"),
									[]any{alSym("+"), alSym("j1"), 192},
									alSym("save_buf"),
									[]any{alSym("ptr->i64"), []any{alSym("alloca"), 3088}},
									alSym("local_out"),
									[]any{alSym("ptr->i64"), []any{alSym("alloca"), 128}},
									alSym("k"),
									0,
								},
							},
							[]any{
								alSym("$x3"),
								alSym("j1p"),
								0,
								1,
								8,
								alSym("n"),
								16,
								0,
								24,
								0,
								32,
								alSym("in_a"),
								40,
								alSym("out_a"),
								48,
								0,
							},
							[]any{alSym("store"), alSym("val"), alSym("j1p"), 56, []any{nil}},
							[]any{
								alSym("memset"),
								[]any{alSym("i64->ptr"), alSym("out_a")},
								[]any{alSym("trunc"), alSym("i8"), 0},
								[]any{alSym("shl"), alSym("n"), 3},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("n")},
								[]any{
									alSym("storex"),
									alSym("val"),
									[]any{alSym("i64->ptr"), alSym("in_a")},
									alSym("k"),
									8,
									0,
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
										alSym("k"),
										8,
										16,
									},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
							[]any{alSym("call-void"), "rt_w2p_pool_enter_steal", alSym("save_buf"), 1},
							[]any{alSym("$x48"), []any{alSym("sym-addr"), "rt_pool_l1_done"}, 0, 0},
							[]any{alSym("$x48"), []any{alSym("sym-addr"), "rt_pool_l1_job"}, 0, alSym("j1")},
							[]any{
								alSym("xadd"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_wake_seq"}},
								0,
								1,
							},
							[]any{
								alSym("sys-void"),
								alSym("futex"),
								[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
								129,
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
									0,
								},
								0,
								0,
								0,
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("idx"),
										[]any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), alSym("j1")}, 16, 1},
									},
									[]any{alSym("if"), []any{alSym("u>="), alSym("idx"), alSym("n")}, []any{alSym("break")}},
									[]any{alSym("call-void"), "rt_pool_exec_task", alSym("j1"), alSym("idx")},
									[]any{
										alSym("$x9"),
										[]any{alSym("p1"), []any{alSym("xadd"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_done"}}, 0, 1}},
										[]any{alSym("if"), []any{alSym("u>="), []any{alSym("+"), alSym("p1"), 1}, alSym("n")}, []any{alSym("sys-void"), alSym("futex"), []any{alSym("sym-addr"), "rt_pool_l1_done"}, 129, 2147483647, 0, 0, 0}},
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("d"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_done"}}, 0},
									},
									[]any{alSym("if"), []any{alSym("u>="), alSym("d"), alSym("n")}, []any{alSym("break")}},
									[]any{
										alSym("sys-void"),
										alSym("futex"),
										[]any{alSym("sym-addr"), "rt_pool_l1_done"},
										128,
										alSym("d"),
										0,
										0,
										0,
									},
								},
							},
							[]any{
								alSym("xchg"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_job"}},
								0,
								0,
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("h"),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_l1_helpers"}}, 0},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("h"), 0}, []any{alSym("break")}},
									[]any{
										alSym("sys-void"),
										alSym("futex"),
										[]any{alSym("sym-addr"), "rt_pool_l1_helpers"},
										128,
										alSym("h"),
										0,
										0,
										0,
									},
								},
							},
							[]any{alSym("call-void"), "rt_w2p_pool_exit_steal", alSym("save_buf")},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), alSym("local_out")},
								[]any{alSym("i64->ptr"), alSym("out_a")},
								[]any{alSym("shl"), alSym("n"), 3},
							},
							[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 8},
							[]any{alSym("call-void"), "rt_spin_unlock", alSym("l1lk")},
							[]any{alSym("call-void"), "rt_w2p_pool_check_traps", alSym("local_out"), alSym("n"), 0, 0, 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("tc0"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69656}, 0, 0},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69664}, 0, 0},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69672}, 0, alSym("local_out")},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69680}, 0, alSym("n")},
								[]any{alSym("$x45"), []any{alSym("+"), alSym("tc0"), 69688}, 0, 0},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
									[]any{alSym("m"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("m"), alSym("n")},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", []any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("local_out")}, alSym("m"), 8, 0}, 0}}},
										[]any{alSym("storex"), alSym("i64"), []any{alSym("i64->ptr"), alSym("local_out")}, alSym("m"), 8, 0, 0},
										[]any{alSym("$x45"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69688}, 0, []any{alSym("+"), alSym("m"), 1}},
										[]any{alSym("call-void"), "rt_rem_slot", []any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5}, []any{alSym("+"), 16, []any{alSym("*"), alSym("m"), 8}}}, []any{alSym("val->i64"), alSym("dv")}},
									},
									[]any{alSym("set!"), alSym("m"), []any{alSym("+"), alSym("m"), 1}},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("tc1"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
									[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69672}, 0, 0},
									[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69680}, 0, 0},
									[]any{alSym("$x45"), []any{alSym("+"), alSym("tc1"), 69688}, 0, 0},
								},
								[]any{alSym("ret"), alSym("out")},
							},
						},
					},
				},
			},
		},
	}}, []any{
		alSym("let"),
		[]any{
			[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_w2p_alloc_vec_nil", alSym("n")}},
			[]any{alSym("k"), alSym("i64"), 0},
		},
		[]any{
			alSym("while"),
			[]any{alSym("<"), alSym("k"), alSym("n")},
			[]any{alSym("call-void"), "rt_w1s_sb_tick"},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("th"),
						alSym("val"),
						[]any{
							alSym("loadx"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunks")}, 5}},
							alSym("k"),
							8,
							16,
						},
					},
					[]any{alSym("rv"), alSym("val"), []any{alSym("call"), "rt_call_clo_task", alSym("th"), 0, 0}},
				},
				[]any{
					alSym("call-void"),
					"rt_rem_slot",
					[]any{
						alSym("+"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 5},
						[]any{alSym("+"), 16, []any{alSym("*"), alSym("k"), 8}},
					},
					[]any{alSym("val->i64"), alSym("rv")},
				},
			},
			[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
		},
		[]any{alSym("ret"), alSym("out")},
	}}}}}}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 19).
// local
func xaAirRtW2pPoolG19() any {
	return []any{[]any{alSym("routine"), "rt_b_future", []any{[]any{alSym("thunk"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{
		alSym("if"),
		[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("thunk")}, 7}, 4},
		[]any{
			alSym("progn"),
			[]any{alSym("call-void"), "rt_err_notfn"},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{alSym("impl"), []any{
		alSym("wasm32"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}}},
			[]any{alSym("$x45"), alSym("fp"), 0, 6320},
			[]any{alSym("$x45"), alSym("fp"), 16, 1},
			[]any{
				alSym("call-void"),
				"rt_rem_slot",
				[]any{alSym("+"), alSym("fp"), 8},
				[]any{alSym("val->i64"), alSym("thunk")},
			},
			[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("fp"), 5}}},
		},
	}, []any{
		alSym("portable"),
		[]any{
			alSym("call-void"),
			"rt_ext_bytes_prescan_no_host",
			[]any{alSym("val->i64"), alSym("thunk")},
		},
		[]any{
			alSym("if"),
			[]any{
				alSym("or"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("!="), []any{alSym("call"), "rt_w2p_in_jit_call_p"}, 0},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}}},
				[]any{alSym("$x45"), alSym("fp"), 0, 6320},
				[]any{alSym("$x45"), alSym("fp"), 16, 1},
				[]any{
					alSym("call-void"),
					"rt_rem_slot",
					[]any{alSym("+"), alSym("fp"), 8},
					[]any{alSym("val->i64"), alSym("thunk")},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("fp"), 5}}},
			},
		},
		[]any{alSym("call-void"), "rt_w2p_enter_multicore"},
		[]any{alSym("call-void"), "rt_pool_ensure_init"},
		[]any{
			alSym("$x13"),
			[]any{
				alSym("load-acq"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_nworkers"}},
				0,
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}}},
				[]any{alSym("$x45"), alSym("fp"), 0, 6320},
				[]any{alSym("$x45"), alSym("fp"), 16, 1},
				[]any{
					alSym("call-void"),
					"rt_rem_slot",
					[]any{alSym("+"), alSym("fp"), 8},
					[]any{alSym("val->i64"), alSym("thunk")},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("fp"), 5}}},
			},
		},
		[]any{alSym("call-void"), "rt_w2p_fut_gc_pressure"},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("fp0"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}},
				[]any{
					alSym("fval"),
					alSym("val"),
					[]any{alSym("i64->val"), []any{alSym("or"), alSym("fp0"), 5}},
				},
			},
			[]any{alSym("$x45"), alSym("fp0"), 0, 6320},
			[]any{alSym("$x50"), alSym("fp0"), 8, []any{nil}},
			[]any{alSym("$x45"), alSym("fp0"), 16, 1},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("cp"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunk")}, 4}},
					},
					[]any{
						alSym("$x2"),
						alSym("fn_p"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 8},
						alSym("ar"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 16},
						alSym("nenv"),
						[]any{alSym("load"), alSym("i64"), alSym("cp"), 24},
					},
					[]any{alSym("sv"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 32}},
					[]any{alSym("env_msg"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym(">"), alSym("nenv"), 0},
						[]any{alSym("!="), []any{alSym("val->i64"), alSym("sv")}, 7},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("acc"), alSym("val"), []any{nil}},
							[]any{alSym("i"), alSym("i64"), []any{alSym("-"), alSym("nenv"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">="), alSym("i"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ev"),
										alSym("val"),
										[]any{
											alSym("loadx"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("thunk")}, 4}},
											alSym("i"),
											8,
											40,
										},
									},
								},
								[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("ev"), alSym("acc")}},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
						},
						[]any{alSym("set!"), alSym("acc"), []any{alSym("call"), "rt_b_cons", alSym("sv"), alSym("acc")}},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("em"), alSym("i64")}, []any{alSym("es"), alSym("i64")}},
							[]any{alSym("call"), "rt_w2p_xfer_pack", alSym("acc")},
							[]any{alSym("$x13"), alSym("em"), []any{alSym("call-void"), "rt_w2p_xfer_raise", alSym("es")}},
							[]any{alSym("set!"), alSym("env_msg"), alSym("em")},
						},
					},
				},
				[]any{
					alSym("$x9"),
					[]any{alSym("blk"), []any{alSym("call"), "rt_w2p_msg_alloc", 0}},
					[]any{
						alSym("$x13"),
						alSym("blk"),
						[]any{
							alSym("progn"),
							[]any{
								alSym("$x12"),
								alSym("env_msg"),
								[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("env_msg")},
							},
							[]any{alSym("call-void"), "rt_gc_oom"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("blk")}}},
						[]any{
							alSym("$x3"),
							alSym("bp"),
							0,
							0,
							8,
							alSym("fn_p"),
							16,
							alSym("ar"),
							24,
							alSym("nenv"),
							32,
							alSym("env_msg"),
							40,
							0,
							48,
							[]any{alSym("tc-load"), alSym("base")},
							56,
							2,
							64,
							0,
							72,
							0,
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("wreg"),
							[]any{
								alSym("call"),
								"rt_w1s_fut_weak_reg",
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("fval")}, 5},
								alSym("blk"),
								0,
							},
							alSym("flk"),
							[]any{alSym("sym-addr"), "rt_pool_fut_lock"},
							alSym("pushed"),
							0,
						},
						[]any{
							alSym("$x12"),
							alSym("wreg"),
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_spin_lock", alSym("flk")},
								[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 32},
								[]any{
									alSym("$x9"),
									[]any{
										alSym("ring"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}},
											0,
										},
									},
									[]any{
										alSym("$x11"),
										[]any{alSym("=="), alSym("ring"), 0},
										[]any{alSym("set!"), alSym("ring"), []any{alSym("call"), "rt_perm_alloc_try", 2048}},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("ring"), 0},
											[]any{alSym("$x48"), []any{alSym("sym-addr"), "rt_pool_fut_ring"}, 0, alSym("ring")},
										},
									},
									[]any{
										alSym("$x12"),
										alSym("ring"),
										[]any{
											alSym("$x8"),
											[]any{
												alSym("hd"),
												[]any{alSym("$x6"), []any{alSym("sym-addr"), "rt_pool_fut_head"}, 0},
												alSym("tl"),
												[]any{alSym("$x6"), []any{alSym("sym-addr"), "rt_pool_fut_tail"}, 0},
											},
											[]any{
												alSym("$x11"),
												[]any{alSym("<"), []any{alSym("-"), alSym("tl"), alSym("hd")}, 256},
												[]any{
													alSym("storex"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), alSym("ring")},
													[]any{alSym("and"), alSym("tl"), 255},
													8,
													0,
													alSym("blk"),
												},
												[]any{
													alSym("$x48"),
													[]any{alSym("sym-addr"), "rt_pool_fut_tail"},
													0,
													[]any{alSym("+"), alSym("tl"), 1},
												},
												[]any{alSym("set!"), alSym("pushed"), 1},
											},
										},
									},
								},
								[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 32},
								[]any{alSym("call-void"), "rt_spin_unlock", alSym("flk")},
							},
						},
						[]any{
							alSym("$x12"),
							alSym("pushed"),
							[]any{
								alSym("progn"),
								[]any{
									alSym("$x48"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("fval")}, 5},
									16,
									alSym("blk"),
								},
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_pool_wake_seq"}},
									0,
									1,
								},
								[]any{
									alSym("sys-void"),
									alSym("futex"),
									[]any{alSym("sym-addr"), "rt_pool_wake_seq"},
									129,
									1,
									0,
									0,
									0,
								},
								[]any{alSym("ret"), alSym("fval")},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("wreg"), 0},
									[]any{alSym("call-void"), "rt_w1s_fut_weak_unreg", alSym("blk")},
								},
								[]any{
									alSym("$x3"),
									[]any{alSym("i64->ptr"), alSym("blk")},
									8,
									[]any{alSym("if"), []any{alSym("=="), []any{alSym("arch-id")}, 1}, 16384, 4096},
									16,
									0,
								},
								[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("blk")},
								[]any{
									alSym("$x12"),
									alSym("env_msg"),
									[]any{alSym("call-void"), "rt_w2p_msg_free", alSym("env_msg")},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("fp"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fval")}, 5}}},
									[]any{
										alSym("call-void"),
										"rt_rem_slot",
										[]any{alSym("+"), alSym("fp"), 8},
										[]any{alSym("val->i64"), alSym("thunk")},
									},
									[]any{alSym("$x48"), alSym("fp"), 16, 1},
									[]any{alSym("ret"), alSym("fval")},
								},
							},
						},
					},
				},
			},
		},
	}}}, []any{
		alSym("routine"),
		"rt_b_futurep",
		[]any{[]any{alSym("x"), alSym("val")}},
		alSym("val"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("=="),
					[]any{
						alSym("and"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
							0,
						},
						248,
					},
					176,
				},
				[]any{alSym("ret"), []any{alSym("true")}},
			},
			[]any{alSym("ret"), []any{nil}},
		},
	}, []any{
		alSym("routine"),
		"rt_w2p_fut_gc_pressure",
		nil,
		alSym("->"),
		nil,
		[]any{
			alSym("$x9"),
			[]any{
				alSym("tab"),
				[]any{alSym("$x6"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69720}, 0},
				alSym("sb"),
				[]any{alSym("tc-load"), alSym("sandbox")},
			},
			[]any{alSym("if"), []any{alSym("=="), alSym("tab"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("flen"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 8},
					alSym("fhd"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("tab")}, 24},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("sb"), 1},
						[]any{alSym("!="), alSym("sb"), 2},
						[]any{alSym(">="), alSym("flen"), 64},
						[]any{alSym(">="), alSym("flen"), []any{alSym("shl"), []any{alSym("shr"), alSym("fhd"), 32}, 1}},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("tc-store"), alSym("is-major"), 1},
						[]any{alSym("call-void"), "rt_gc_entry"},
					},
				},
			},
		},
		[]any{alSym("call-void"), "rt_w2p_fut_drain_dead", []any{alSym("tc-load"), alSym("base")}},
	}, []any{
		alSym("routine"),
		"rt_w2p_hold_gc_pressure",
		nil,
		alSym("->"),
		nil,
		[]any{
			alSym("let"),
			[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
			[]any{
				alSym("if"),
				[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 1}, []any{alSym("!="), alSym("sb"), 2}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("stats"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("tc-load"), alSym("base")}, 69704}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("u>="), []any{alSym("load"), alSym("i64"), alSym("stats"), 0}, 134217728},
							[]any{alSym("u>="), []any{alSym("load"), alSym("i64"), alSym("stats"), 8}, 256},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("tc-store"), alSym("is-major"), 1},
							[]any{alSym("call-void"), "rt_gc_entry"},
						},
					},
				},
			},
		},
		[]any{alSym("tailcall"), "rt_w2p_fut_gc_pressure"},
	}, []any{
		alSym("routine"),
		"rt_w2p_fut_can_cache",
		[]any{[]any{alSym("$x7"), alSym("fobj"), alSym("blk")}},
		alSym("i64"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
			[]any{
				alSym("if"),
				[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("$x12"),
				[]any{alSym("$x6"), []any{alSym("+"), alSym("tc"), 69632}, 0},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("!="), alSym("blk"), 0},
					[]any{
						alSym("or"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 48},
							alSym("tc"),
						},
						[]any{
							alSym("!="),
							[]any{
								alSym("load-acq"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 64}},
								0,
							},
							0,
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
					[]any{alSym("os"), alSym("i64"), []any{alSym("tc-load"), alSym("old-start")}},
					[]any{alSym("oe"), alSym("i64"), []any{alSym("tc-load"), alSym("old-end")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("ns"), 0},
							[]any{alSym("u>="), alSym("fobj"), alSym("ns")},
							[]any{alSym("u<"), alSym("fobj"), alSym("ne")},
						},
						[]any{
							alSym("and"),
							[]any{alSym("!="), alSym("os"), 0},
							[]any{alSym("u>="), alSym("fobj"), alSym("os")},
							[]any{alSym("u<"), alSym("fobj"), alSym("oe")},
						},
					},
					[]any{alSym("ret"), 1},
				},
			},
			[]any{alSym("ret"), 0},
		},
	}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 20).
// local
func xaAirRtW2pPoolG20() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w2p_fut_cache_and_free",
		[]any{
			[]any{alSym("fut"), alSym("val")},
			[]any{alSym("res"), alSym("val")},
			[]any{alSym("$x7"), alSym("blk"), alSym("is_err")},
		},
		alSym("->"),
		[]any{alSym("val")},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("fobj0"),
					alSym("i64"),
					[]any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5},
				},
			},
			[]any{
				alSym("$x13"),
				[]any{alSym("call"), "rt_w2p_fut_can_cache", alSym("fobj0"), alSym("blk")},
				[]any{alSym("ret"), alSym("res")},
			},
			[]any{
				alSym("$x9"),
				[]any{alSym("flk"), []any{alSym("sym-addr"), "rt_pool_fut_lock"}, alSym("freed"), 0},
				[]any{alSym("call-void"), "rt_spin_lock", alSym("flk")},
				[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 32},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("fobj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{
								alSym("=="),
								[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fobj")}, 16},
								alSym("blk"),
							},
							[]any{
								alSym("=="),
								[]any{
									alSym("load-acq"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 64}},
									0,
								},
								0,
							},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), alSym("fobj"), 8},
								[]any{alSym("val->i64"), alSym("res")},
							},
							[]any{
								alSym("$x48"),
								alSym("fobj"),
								16,
								[]any{alSym("if"), []any{alSym("=="), alSym("is_err"), 0}, 0, 2},
							},
							[]any{alSym("set!"), alSym("freed"), 1},
						},
					},
				},
				[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 32},
				[]any{alSym("call-void"), "rt_spin_unlock", alSym("flk")},
				[]any{
					alSym("$x11"),
					[]any{alSym("!="), alSym("freed"), 0},
					[]any{alSym("call-void"), "rt_w1s_fut_weak_unreg", alSym("blk")},
					[]any{alSym("call-void"), "rt_w2p_fut_release_blk", alSym("blk")},
				},
				[]any{alSym("ret"), alSym("res")},
			},
		},
	}, []any{alSym("routine"), "rt_b_force", []any{[]any{alSym("fut"), alSym("val")}}, alSym("->"), []any{alSym("val")}, []any{alSym("impl"), []any{
		alSym("wasm32"),
		[]any{
			alSym("let"),
			[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("fut")}}},
			[]any{
				alSym("$x11"),
				[]any{
					alSym("or"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						176,
					},
				},
				[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_not_fut"}},
				[]any{alSym("ret"), []any{nil}},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("st"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
						16,
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("st"), 0},
					[]any{
						alSym("ret"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
							8,
						},
					},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("=="), alSym("st"), 2},
					[]any{
						alSym("call-void"),
						"rt_fatal_str",
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
							8,
						},
					},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("th"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("rv"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
								[]any{alSym("call-clo"), alSym("th")},
								[]any{alSym("call"), "rt_w2p_wasm_call0", alSym("th")},
							},
						},
					},
					[]any{
						alSym("$x9"),
						[]any{
							alSym("fobj"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5},
							alSym("ns"),
							[]any{alSym("tc-load"), alSym("nursery-start")},
							alSym("ne"),
							[]any{alSym("tc-load"), alSym("nursery-end")},
							alSym("os"),
							[]any{alSym("tc-load"), alSym("old-start")},
							alSym("oe"),
							[]any{alSym("tc-load"), alSym("old-end")},
						},
						[]any{
							alSym("$x11"),
							[]any{
								alSym("or"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("ns"), 0},
									[]any{alSym("u>="), alSym("fobj"), alSym("ns")},
									[]any{alSym("u<"), alSym("fobj"), alSym("ne")},
								},
								[]any{
									alSym("and"),
									[]any{alSym("!="), alSym("os"), 0},
									[]any{alSym("u>="), alSym("fobj"), alSym("os")},
									[]any{alSym("u<"), alSym("fobj"), alSym("oe")},
								},
							},
							[]any{
								alSym("call-void"),
								"rt_rem_slot",
								[]any{alSym("+"), alSym("fobj"), 8},
								[]any{alSym("val->i64"), alSym("rv")},
							},
							[]any{alSym("$x45"), alSym("fobj"), 16, 0},
						},
					},
					[]any{alSym("ret"), alSym("rv")},
				},
			},
		},
	}, []any{alSym("portable"), []any{alSym("call-void"), "rt_w2p_fut_drain_dead", []any{alSym("tc-load"), alSym("base")}}, []any{alSym("let"), []any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("fut")}}}, []any{
		alSym("$x11"),
		[]any{
			alSym("or"),
			[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
			[]any{
				alSym("!="),
				[]any{
					alSym("and"),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
						0,
					},
					248,
				},
				176,
			},
		},
		[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_not_fut"}},
		[]any{alSym("ret"), []any{nil}},
	}, []any{
		alSym("let"),
		[]any{
			[]any{
				alSym("st"),
				alSym("i64"),
				[]any{
					alSym("load-acq"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
					16,
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("st"), 0},
			[]any{
				alSym("ret"),
				[]any{
					alSym("load"),
					alSym("val"),
					[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
					8,
				},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("st"), 2},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
				[]any{
					alSym("store"),
					alSym("val"),
					alSym("av"),
					0,
					[]any{
						alSym("load"),
						alSym("val"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
						8,
					},
				},
				[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("if"),
			[]any{alSym("=="), alSym("st"), 1},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("th"),
						alSym("val"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
							8,
						},
					},
					[]any{alSym("rv"), alSym("val"), []any{alSym("call"), "rt_call_clo_task", alSym("th"), 0, 0}},
					[]any{
						alSym("fobj0"),
						alSym("i64"),
						[]any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5},
					},
				},
				[]any{
					alSym("$x12"),
					[]any{alSym("call"), "rt_w2p_fut_can_cache", alSym("fobj0"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("flk"), alSym("i64"), []any{alSym("sym-addr"), "rt_pool_fut_lock"}}},
						[]any{alSym("call-void"), "rt_spin_lock", alSym("flk")},
						[]any{alSym("call-void"), "rt_w2p_tc_lock_set", 32},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fobj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("fut")}, 5}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("fobj")}, 16},
									1,
								},
								[]any{
									alSym("progn"),
									[]any{
										alSym("call-void"),
										"rt_rem_slot",
										[]any{alSym("+"), alSym("fobj"), 8},
										[]any{alSym("val->i64"), alSym("rv")},
									},
									[]any{alSym("$x48"), alSym("fobj"), 16, 0},
								},
							},
						},
						[]any{alSym("call-void"), "rt_w2p_tc_lock_clr", 32},
						[]any{alSym("call-void"), "rt_spin_unlock", alSym("flk")},
					},
				},
				[]any{alSym("ret"), alSym("rv")},
			},
		},
		[]any{
			alSym("$x8"),
			[]any{
				alSym("blk"),
				alSym("st"),
				alSym("bst"),
				[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0},
			},
			[]any{
				alSym("$x13"),
				alSym("bst"),
				[]any{
					alSym("progn"),
					[]any{
						alSym("$x11"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_sb_fut"}},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("let-mv"),
						[]any{[]any{alSym("old"), alSym("i64")}, []any{alSym("ok"), alSym("b1")}},
						[]any{alSym("cas"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0, 0, 1},
						[]any{
							alSym("if"),
							alSym("ok"),
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("saved_sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
									[]any{alSym("rv"), alSym("val"), []any{nil}},
								},
								[]any{
									alSym("xadd"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("blk"), 56}},
									0,
									1,
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("saved_sb"), 3},
									[]any{
										alSym("$x8"),
										[]any{
											alSym("tc"),
											[]any{alSym("tc-load"), alSym("base")},
											alSym("prev_blk"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 69696}},
												0,
											},
										},
										[]any{alSym("$x45"), alSym("blk"), 72, alSym("prev_blk")},
										[]any{alSym("$x45"), []any{alSym("+"), alSym("tc"), 69696}, 0, alSym("blk")},
										[]any{
											alSym("set!"),
											alSym("rv"),
											[]any{alSym("call"), "rt_w2p_exec_future_inline_try", alSym("blk"), alSym("prev_blk")},
										},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("tc-store"), alSym("sandbox"), 0},
										[]any{alSym("set!"), alSym("rv"), []any{alSym("call"), "rt_pool_exec_future", alSym("blk")}},
										[]any{alSym("tc-store"), alSym("sandbox"), alSym("saved_sb")},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0},
										3,
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("err_v"),
												alSym("val"),
												[]any{alSym("call"), "rt_w2p_pool_dec_out", []any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40}, 1},
											},
											[]any{
												alSym("emsg"),
												alSym("val"),
												[]any{alSym("if"), []any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("err_v")}, 7}, 2}, alSym("err_v"), []any{alSym("call"), "rt_b_format_sexp", alSym("err_v")}},
											},
										},
										[]any{alSym("call"), "rt_w2p_fut_cache_and_free", alSym("fut"), alSym("emsg"), alSym("blk"), 1},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
											[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("emsg")},
											[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
											[]any{alSym("ret"), []any{nil}},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("dv"),
											alSym("val"),
											[]any{
												alSym("call"),
												"rt_w2p_pool_dec_out",
												[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40},
												1,
											},
										},
									},
									[]any{
										alSym("tailcall"),
										"rt_w2p_fut_cache_and_free",
										alSym("fut"),
										alSym("dv"),
										alSym("blk"),
										0,
									},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("=="), 1, 1},
				[]any{
					alSym("set!"),
					alSym("bst"),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("bst"), 2}, []any{alSym("=="), alSym("bst"), 3}},
					[]any{alSym("break")},
				},
				[]any{
					alSym("$x11"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("call-void"), "rt_fatal_str", []any{alSym("data"), "rt_d_w2p_msg_sb_fut"}},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{alSym("sys-void"), alSym("futex"), alSym("blk"), 128, alSym("bst"), 0, 0, 0},
			},
			[]any{
				alSym("$x9"),
				[]any{
					alSym("enc"),
					[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("blk")}, 40},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("bst"), 2},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("dv"), alSym("val"), []any{alSym("call"), "rt_w2p_pool_dec_out", alSym("enc"), 1}}},
						[]any{
							alSym("tailcall"),
							"rt_w2p_fut_cache_and_free",
							alSym("fut"),
							alSym("dv"),
							alSym("blk"),
							0,
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("err_msg"),
							alSym("val"),
							[]any{alSym("call"), "rt_w2p_pool_dec_out", alSym("enc"), 1},
						},
						[]any{
							alSym("emsg"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("err_msg")}, 7}, 2},
								alSym("err_msg"),
								[]any{alSym("call"), "rt_b_format_sexp", alSym("err_msg")},
							},
						},
					},
					[]any{alSym("call"), "rt_w2p_fut_cache_and_free", alSym("fut"), alSym("emsg"), alSym("blk"), 1},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("av"), alSym("ptr"), []any{alSym("alloca"), 8}}},
						[]any{alSym("store"), alSym("val"), alSym("av"), 0, alSym("emsg")},
						[]any{alSym("call-void"), "rt_b_error", 1, alSym("av")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
			},
		},
	}}}}}}
}

// Compact Wave 2 parallel work-stealing pool routines (part 21).
// local
func xaAirRtW2pPoolG21() any {
	return xaStdParseLisp("(routine\"rt_w2p_wasm_arena_save\"((sbuf i64))-> nil(attrs noguard)(impl(wasm32($x11(== sbuf 0)(call-void\"rt_w2p_wasm_arena_unwind\"0)(ret))($x8(tc(tc-load base)d(tc-load arena-depth)cd(if(u> d 64)64 d))($x3(i64->ptr sbuf)0($x6(+ tc 70088)0)8 cd 16(tc-load arena-base)24(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))32(tc-load arena-epoch))(memcpy(i64->ptr(+ sbuf 40))(i64->ptr(+ tc 63424))(shl cd 5))(if(> cd 1)(memcpy(i64->ptr(+ sbuf 2088))(i64->ptr(+ tc 72192))(shl cd 3)))($x45(+ tc 70088)0 sbuf)(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store arena-epoch 0)(ret)))(portable(ret))))(routine\"rt_w2p_wasm_arena_restore\"((sbuf i64))-> nil(attrs noguard)(impl(wasm32($x8(tc(tc-load base)prev(load i64(i64->ptr sbuf)0)cd($x6 sbuf 8)abase($x6 sbuf 16)ep0($x6 sbuf 24)aep($x6 sbuf 32))($x45(+ tc 70088)0 prev)(memcpy(i64->ptr(+ tc 63424))(i64->ptr(+ sbuf 40))(shl cd 5))(if(> cd 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ sbuf 2088))(shl cd 3)))(tc-store arena-depth cd)(tc-store arena-epoch aep)($x13 cd(progn(tc-store arena-base 0)(ret)))(if(!=(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))ep0)($x9(ns(tc-load nursery-start)i 0)(while(< i cd)($x45(+(+ tc 63424)(shl i 5))0 ns)(set! i(+ i 1)))(tc-store arena-base ns))(tc-store arena-base abase))($x9(top(+(+ tc 63424)(shl(- cd 1)5)))($x45 top 16(or($x6 top 16)1)))(ret)))(portable(ret))))(routine\"rt_w2p_wasm_arena_unwind\"((limit_ssp i64))-> nil(attrs noguard)(impl(wasm32($x8(tc(tc-load base)node($x6(+ tc 70088)0))(while(and(!= node 0)(u< node limit_ssp))(call-void\"rt_w2p_wasm_arena_restore\"node)(set! node($x6(+ tc 70088)0)))(ret)))(portable(ret))))(routine\"rt_w2p_wasm_call0\"((th val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo th)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))(routine\"rt_w2p_wasm_call1\"((fn val)(a val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo fn a)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))(routine\"rt_w2p_wasm_call2\"((fn val)(a val)(b val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo fn a b)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))")
}

// Raw compact work-stealing pool routine group for w2_par_pool.
// local
func xaAirRtW2pPoolRaw() any {
	return append(
		xaAirRtW2pPoolG1(),
		append(
			xaAirRtW2pPoolG2(),
			append(
				xaAirRtW2pPoolG3(),
				append(
					xaAirRtW2pPoolG4(),
					append(
						xaAirRtW2pPoolG5(),
						append(
							xaAirRtW2pPoolG6(),
							append(
								xaAirRtW2pPoolG7(),
								append(
									xaAirRtW2pPoolG8(),
									append(
										xaAirRtW2pPoolG9(),
										append(
											xaAirRtW2pPoolG10(),
											append(
												xaAirRtW2pPoolG11(),
												append(
													xaAirRtW2pPoolG12(),
													append(
														xaAirRtW2pPoolG13(),
														append(
															xaAirRtW2pPoolG14(),
															append(
																xaAirRtW2pPoolG15(),
																append(
																	xaAirRtW2pPoolG16(),
																	append(
																		xaAirRtW2pPoolG17(),
																		append(
																			xaAirRtW2pPoolG18(),
																			append(xaAirRtW2pPoolG19(), append(xaAirRtW2pPoolG20(), xaAirRtW2pPoolG21())),
																		),
																	),
																),
															),
														),
													),
												),
											),
										),
									),
								),
							),
						),
					),
				),
			),
		),
	)
}

// Public export returning Wave 2 parallel work-stealing pool Alien-S v2 routines (eagerly expanded).
func xaAirRtW2pPoolRoutines() any {
	return xaAirRtW1nExpandList(xaAirRtW2pPoolRaw(), nil, xaAirRtW1nStmpl(), nil)
}

// Lazy work-stealing pool routines expanded on demand only when reachable.
func xaAirRtW2pPoolRoutinesLazy() any {
	return xaAirRtW1nLazyList(xaAirRtW2pPoolRaw(), alSym("w2p"), nil, nil)
}

