// [Alien pure view (rust) | 107 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Whether an AIR type is a vector wider than 16 bytes (a 256-bit AVX value).
pub fn xa_be_x64_wide_ty_p(ty: Val) -> Val {
    (xa_be_x64_v_bytes(ty) > 16)
}

/// Whether any operand is a 256-bit vector: an `imm-type` payload, or a variable whose declared type is one.
pub fn xa_be_x64_wide_ops_p(ops: Val, valtbl: Val) -> Val {
    if (!pairp(ops)) {
        None
    } else if al_truthy(&({
        let op = head(ops);
        if pairp(op) {
            al_or(
                if al_eq(xa_air_v_op_tag(op), sym("imm-type")) {
                    xa_be_x64_wide_ty_p(xa_air_v_op_arg1(op))
                } else {
                    None
                },
                || if al_eq(xa_air_v_op_tag(op), sym("var")) {
                    xa_be_x64_wide_ty_p(xa_air_v_op_type(op, valtbl))
                } else {
                    None
                }
            )
        } else {
            None
        }
    })) {
        true
    } else {
        xa_be_x64_wide_ops_p(tail(ops), valtbl)
    }
}

/// Whether any parameter entry has a 256-bit vector type.
pub fn xa_be_x64_wide_params_p(ps: Val) -> Val {
    if (!pairp(ps)) {
        None
    } else if al_truthy(&(xa_be_x64_wide_ty_p(xa_air_v_param_type(head(ps))))) {
        true
    } else {
        xa_be_x64_wide_params_p(tail(ps))
    }
}

/// Whether any type of a list is a 256-bit vector.
pub fn xa_be_x64_wide_tys_p(ts: Val) -> Val {
    if (!pairp(ts)) {
        None
    } else if al_truthy(&(xa_be_x64_wide_ty_p(head(ts)))) {
        true
    } else {
        xa_be_x64_wide_tys_p(tail(ts))
    }
}

/// Whether an AIR-L instruction op transfers values through the call ABI (arguments in registers or gs:[512..]).
pub fn xa_be_x64_call_op_p(opstr: Val) -> Val {
    (
        (opstr == "call") ||
        (
            (opstr == "call.u") ||
            (
                (opstr == "call.rt") ||
                (
                    (opstr == "call.clo") ||
                    ((opstr == "call.ext") || ((opstr == "call.ext.raw") || (opstr == "h.mv.call")))
                )
            )
        )
    )
}

/// Names the first place where air-fn would pass a 256-bit vector across a function boundary (a parameter, a return
/// type, a call argument or result, a tail-call or return operand), or returns nil. The SysV parameter, return and
/// overflow-slot lowering moves at most 128 bits per SIMD value, so such code fails closed (256-bit values are
/// leaf-local: register-resident inside one function, crossing only block edges).
pub fn xa_be_x64_wide_abi_site(air_fn: Val) -> Val {
    let valtbl = xa_air_fn_valtbl(air_fn);
    let blks = xa_air_fn_blocks(air_fn);
    if al_truthy(&(xa_be_x64_wide_params_p(xa_air_fn_params(air_fn)))) {
        "a parameter"
    } else if al_truthy(&(xa_be_x64_wide_tys_p(xa_air_fn_rets(air_fn)))) {
        "a return value"
    } else {
        xa_be_x64_wide_abi_blks(blks, 0, xa_air_v_nblks(blks), valtbl)
    }
}

/// Scans blocks b..nb-1 for a call, tail-call or return that would carry a 256-bit vector; returns its description.
pub fn xa_be_x64_wide_abi_blks(blks: Val, b: Val, nb: Val, valtbl: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = xa_air_v_blk_at(blks, b);
        let insts = xa_air_blk_insts(blk);
        let hit = xa_be_x64_wide_abi_insts(insts, 0, xa_air_v_ninsts(insts), valtbl);
        let tm = xa_air_blk_term(blk);
        let top = (if (!tm.is_none()) { xa_air_term_op(tm).to_string() } else { "" });
        if (!hit.is_none()) {
            hit
        } else if (((top == "ret") || al_truthy(&(xa_air_v_tailcall_op_p(top)))) &&
            al_truthy(&(xa_be_x64_wide_ops_p(xa_air_term_args(tm), valtbl)))) {
            concat("a ", concat(top, " operand"))
        } else {
            xa_be_x64_wide_abi_blks(blks, al_wrap((b + 1)), nb, valtbl)
        }
    }
}

/// Scans instructions i..n-1 for a call whose argument or result is a 256-bit vector; returns its description.
pub fn xa_be_x64_wide_abi_insts(insts: Val, i: Val, n: Val, valtbl: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let opstr = xa_air_inst_op(ins).to_string();
        if (al_truthy(&(xa_be_x64_call_op_p(opstr))) &&
            (al_truthy(&(xa_be_x64_wide_params_p(xa_air_inst_dsts(ins)))) ||
                al_truthy(&(xa_be_x64_wide_ops_p(xa_air_inst_args(ins), valtbl))))) {
            concat("a ", concat(opstr, " argument or result"))
        } else {
            xa_be_x64_wide_abi_insts(insts, al_wrap((i + 1)), n, valtbl)
        }
    }
}

/// Check whether an `l.cas` AIR-L instruction operates on a full 64-bit word (not sub-64-bit).
pub fn xa_be_x64_cas64_p(ins: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)).to_string() } else { (if pairp(dsts) { xa_air_v_param_type(head(dsts)).to_string() } else { "i64" }) });
    (!((mty == "b1") || (mty == "i8") || (mty == "i16") || (mty == "i32") || (mty == "f32")))
}

/// Emit a 64-bit `lock cmpxchg` and store the previous value to `d0-xloc`, leaving ZF=1 on success.
/// Uses direct `[base+off]` addressing and avoids `tmp0` temp-save spills when `base`/`new` are in non-RAX GPRs.
pub fn xa_be_x64_emit_cas64_core(d0_xloc: Val, op_base: Val, op_off: Val, op_old: Val, op_new: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let bg = if al_eq(xa_air_v_op_tag(op_base), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
    } else {
        -1
    };
    let off_imm = if (al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) &&
            al_truthy(&(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))))) {
        xa_air_v_op_arg1(op_off)
    } else {
        None
    };
    let ng = if al_eq(xa_air_v_op_tag(op_new), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_new), loc_map, vmap, fr))
    } else {
        -1
    };
    let direct_base_p = (
        (bg >= 0) &&
        (
            (!(bg == 0)) &&
            (
                (!(bg == 4)) &&
                ((!(bg == 5)) && ((!(bg == 11)) && ((!(bg == 12)) && ((!(bg == 13)) && (!off_imm.is_none())))))
            )
        )
    );
    let direct_new_p = ((ng >= 0) && ((!(ng == 0)) && (!(ng == 11))));
    if (al_truthy(&(direct_base_p)) && al_truthy(&(direct_new_p))) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![74, bg, off_imm, ng], __th_2);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_3)
    } else if al_truthy(&(direct_base_p)) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_new, 11, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![74, bg, off_imm, 11], __th_3);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    } else if al_truthy(&(direct_new_p)) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![74, 11, 0, ng], __th_3);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    } else {
        let og = if al_eq(xa_air_v_op_tag(op_old), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_old), loc_map, vmap, fr))
        } else {
            -1
        };
        let t0 = xa_be_x64_pick_gpr_temp((if (og >= 0) { vec![0, og] } else { vec![0] }));
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
        let __th_3 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_x64_load_op_gpr(op_new, t0, loc_map, vmap, fr, None, data_map, __th_3);
        let __th_5 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_4);
        let __th_6 = xa_be_x64_emit(vec![74, 11, 0, t0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_6);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_7)
    }
}

/// Dispatch on the first opcode byte without re-reading the AIR instruction in the block hot loop.
pub fn xa_be_x64_lower_inst_op(ins: Val, ipos: Val, air_fn: Val, ctx: Vec<Val>, st: Val, opstr: Val, c0: Val, c2: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    let data_map = ctx[1];
    let loc_map = ctx[2];
    let vmap = ctx[3];
    let fr = ctx[4];
    let valtbl = xa_air_fn_valtbl(air_fn);
    let has_d0 = pairp(dsts);
    let d0 = (if al_truthy(&(has_d0)) { head(dsts) } else { None });
    let d0_ty = (if al_truthy(&(has_d0)) { xa_air_v_param_type(d0) } else { "val" });
    let d0_xloc = if al_truthy(&(has_d0)) {
        xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr)
    } else {
        None
    };
    if (c0 == 99) {
        xa_be_x64_lower_inst_op_c(
            ins,
            ipos,
            air_fn,
            ctx,
            st,
            opstr,
            c0,
            c2,
            args,
            dsts,
            data_map,
            loc_map,
            vmap,
            fr,
            valtbl,
            has_d0,
            d0,
            d0_ty,
            d0_xloc
        )
    } else if (c0 == 104) {
        xa_be_x64_lower_inst_op_h(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
    } else if (c0 == 118) {
        xa_be_x64_lower_inst_op_v(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
    } else if (c0 == 108) {
        match c2 {
            108 => {
                xa_be_x64_lower_inst_op_ll(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            97 => {
                xa_be_x64_lower_inst_op_la(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            115 => {
                xa_be_x64_lower_inst_op_ls(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            118 => {
                if ((opstr == "l.val.bits") || (opstr == "l.val.from.i64")) {
                    xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            116 => {
                xa_be_x64_lower_inst_op_lt(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            101 => {
                if (opstr == "l.eq") {
                    xa_be_x64_emit_cmp_b1("e", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            110 => {
                xa_be_x64_lower_inst_op_ln(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            112 => {
                xa_be_x64_lower_inst_op_lp(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            103 => {
                if (opstr == "l.gt") {
                    xa_be_x64_emit_cmp_b1("g", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
                } else if (opstr == "l.ge") {
                    xa_be_x64_emit_cmp_b1("ge", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            117 => {
                xa_be_x64_lower_inst_op_lu(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            122 => {
                xa_be_x64_lower_inst_op_lz(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            111 => {
                if (opstr == "l.or") {
                    xa_be_x64_emit_alu_gpr(
                        25,
                        32,
                        d0_xloc,
                        nth(0, args),
                        nth(1, args),
                        d0_ty.to_string(),
                        loc_map,
                        vmap,
                        fr,
                        data_map,
                        st
                    )
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            120 => {
                xa_be_x64_lower_inst_op_lx(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            109 => {
                xa_be_x64_lower_inst_op_lm(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            102 => {
                xa_be_x64_lower_inst_op_lf(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            99 => {
                xa_be_x64_lower_inst_op_lc(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            104 => {
                if (opstr == "l.hp.get") {
                    xa_be_x64_store_gpr(d0_xloc, 12, st)
                } else if (opstr == "l.hp.set") {
                    xa_be_x64_load_op_gpr(head(args), 12, loc_map, vmap, fr, None, data_map, st)
                } else if (opstr == "l.hl.get") {
                    xa_be_x64_store_gpr(d0_xloc, 13, st)
                } else if (opstr == "l.hl.set") {
                    xa_be_x64_load_op_gpr(head(args), 13, loc_map, vmap, fr, None, data_map, st)
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            105 => {
                if (opstr == "l.i64.to.ptr") {
                    xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
                } else if (opstr == "l.icache.flush") {
                    st
                } else if (opstr == "l.isa") {
                    xa_be_x64_lower_isa(ins, dsts, args, loc_map, vmap, fr, data_map, st)
                } else {
                    panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
                }
            }
            98 => {
                xa_be_x64_lower_inst_op_lb(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            114 => {
                xa_be_x64_lower_inst_op_lr(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
            }
            _ => {
                panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
            }
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number.
pub fn xa_be_x64_sys_num(sname: Val) -> Val {
    let n = xa_kv_uint(
        sname,
        " read:0 write:1 open:2 close:3 stat:4 fstat:5 lstat:6 poll:7 lseek:8 mmap:9 mprotect:10 munmap:11 madvise:28 mlock:149 brk:12 rt_sigaction:13 ioctl:16 pread64:17 pwrite64:18 pipe:22 sched_yield:24 dup:32 dup2:33 nanosleep:35 getpid:39 socket:41 connect:42 accept:43 sendto:44 recvfrom:45 shutdown:48 bind:49 listen:50 setsockopt:54 getsockopt:55 clone:56 fork:57 execve:59 exit:60 wait4:61 kill:62 fcntl:72 flock:73 fsync:74 fdatasync:75 io_uring_setup:425 io_uring_enter:426 ftruncate:77 fallocate:285 getcwd:79 chdir:80 rename:82 mkdir:83 rmdir:84 unlink:87 readlink:89 chmod:90 fchmod:91 umask:95 getrlimit:97 getuid:102 getgid:104 geteuid:107 getegid:108 setpgid:109 waitid:247 getppid:110 prctl:157 arch_prctl:158 gettid:186 futex:202 getdents64:217 clock_gettime:228 exit_group:231 openat:257 mkdirat:258 newfstatat:262 unlinkat:263 renameat:264 readlinkat:267 fchmodat:268 ppoll:271 accept4:288 dup3:292 pipe2:293 prlimit64:302 renameat2:316 seccomp:317 getrandom:318 statx:332 close_range:436 "
    );
    if (n < 0) {
        None
    } else {
        n
    }
}

/// `l.r*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lr(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.rotr32") {
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if ((dg >= 0) && (!(dg == 1))) { dg } else { 11 });
        let dty = d0_ty.to_string();
        let wrap_ty = (if (dty == "i32") { "i32" } else { "i64" });
        if al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) {
            let ri = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(nth(0, args), ri, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![137, ri, al_mod(xa_air_v_op_arg1(nth(1, args)), 32)], __th_2);
            let __th_4 = xa_be_x64_wrap_reg_width(ri, wrap_ty, true, __th_3);
            xa_be_x64_store_gpr(d0_xloc, ri, __th_4)
        } else {
            let a_xloc = if al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) {
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(0, args)), loc_map, vmap, fr)
            } else {
                None
            };
            let b_xloc = if al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) {
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(1, args)), loc_map, vmap, fr)
            } else {
                None
            };
            let ag = (if a_xloc.is_none() { -1 } else { xa_be_x64_op_gpr_id(a_xloc) });
            let bg = (if b_xloc.is_none() { -1 } else { xa_be_x64_op_gpr_id(b_xloc) });
            let f0 = (if (bg >= 0) { vec![r_d, 1, bg] } else { vec![r_d, 1] });
            let forb = (if (ag >= 0) { cons(ag, f0) } else { f0 });
            let t0 = xa_be_x64_pick_gpr_temp(forb);
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let need_save_rcx = (!(dg == 1));
            let s0 = xa_be_x64_emit(vec![3, 5, tmp0, t0], st);
            let s1 = (if al_truthy(&(need_save_rcx)) { xa_be_x64_emit(vec![3, 5, tmp1, 1], s0) } else { s0 });
            let s2 = {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_load_op_gpr(nth(0, args), t0, loc_map, vmap, fr, None, data_map, __th_1);
                let __th_3 = xa_be_x64_emit(vec![56, t0, t0], __th_2);
                let __th_4 = xa_be_x64_load_op_gpr(nth(1, args), 1, loc_map, vmap, fr, None, data_map, __th_3);
                let __th_5 = xa_be_x64_emit(vec![31, 1, 31], __th_4);
                let __th_6 = xa_be_x64_emit(vec![1, r_d, t0], __th_5);
                let __th_7 = xa_be_x64_emit(vec![58, r_d], __th_6);
                let __th_8 = xa_be_x64_emit(vec![61, 1], __th_7);
                let __th_9 = xa_be_x64_emit(vec![11, 1, 32], __th_8);
                let __th_10 = xa_be_x64_emit(vec![31, 1, 31], __th_9);
                let __th_11 = xa_be_x64_emit(vec![57, t0], __th_10);
                let __th_12 = xa_be_x64_emit(vec![56, t0, t0], __th_11);
                let __th_13 = xa_be_x64_emit(vec![25, r_d, t0], __th_12);
                xa_be_x64_wrap_reg_width(r_d, wrap_ty, true, __th_13)
            };
            let s3 = (if al_truthy(&(need_save_rcx)) { xa_be_x64_emit(vec![2, 1, 5, tmp1], s2) } else { s2 });
            let __th_1 = s3;
            let __th_2 = xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.b*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lb(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.bitcast") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        let dty = d0_ty.to_string();
        if ((dty == "f64") &&
            (xa_be_x64_op_xmm_id(d0_xloc) >= 0) &&
            (al_eq(xa_air_v_op_tag(src_op), sym("imm-i")) || al_eq(xa_air_v_op_tag(src_op), sym("imm-f")))) {
            let a1 = xa_air_v_op_arg1(src_op);
            let bits = (if al_eq(xa_air_v_op_tag(src_op), sym("imm-f")) { xa_be_a64_imm_f_bits(a1) } else { a1 });
            let dx = xa_be_x64_op_xmm_id(d0_xloc);
            if ((!(bits == 0)) && mapp(data_map) && data_map.contains_key(sym("xa-leaf-clone-ctx"))) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![4, 11, bits], __th_1);
                xa_be_x64_emit(vec![79, dx, 11], __th_2)
            } else {
                xa_be_x64_emit_f64_bits_xmm(bits, dx, st)
            }
        } else if ((dty == "f32") && al_eq(xa_air_v_op_tag(src_op), sym("imm-f"))) {
            let dx = xa_be_x64_op_xmm_id(d0_xloc);
            let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(fr, None) });
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let s0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) } else { st });
            let s1 = {
                let __th_1 = s0;
                let __th_2 = xa_be_x64_load_op_xmm_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_1);
                xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_2)
            };
            if (dx < 0) {
                xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
            } else {
                s1
            }
        } else if (dty == "i32") {
            let s1 = xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st);
            let dg = xa_be_x64_op_gpr_id(d0_xloc);
            if (dg >= 0) {
                xa_be_x64_wrap_reg_width(dg, "i32", true, s1)
            } else {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_load_gpr(d0_xloc, 11, __th_1);
                let __th_3 = xa_be_x64_wrap_reg_width(11, "i32", true, __th_2);
                xa_be_x64_store_gpr(d0_xloc, 11, __th_3)
            }
        } else {
            xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
        }
    } else if (opstr == "l.bswap") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let dty = d0_ty.to_string();
        if (dty == "i8") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(r_d, "i8", true, __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        } else if (dty == "i16") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![138, r_d], __th_2);
            let __th_4 = xa_be_x64_emit(vec![35, r_d, 16], __th_3);
            let __th_5 = xa_be_x64_wrap_reg_width(r_d, "i16", true, __th_4);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_5)
        } else if (dty == "i32") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![138, r_d], __th_2);
            let __th_4 = xa_be_x64_wrap_reg_width(r_d, "i32", true, __th_3);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![207, r_d], __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.c*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lc(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.clo.self") {
        st
    } else if (opstr == "l.ctz") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let op_a = head(args);
        let ag = if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
        } else {
            -1
        };
        let src_r = (if (ag >= 0) { ag } else { 11 });
        let lzero_r = xa_be_x64_new_lbl(".Lctz0_", st);
        let lzero = head(lzero_r);
        let ldn_r = xa_be_x64_new_lbl(".Lctzd_", tail(lzero_r));
        let ldn = head(ldn_r);
        let st0 = if (src_r == ag) {
            tail(ldn_r)
        } else {
            xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, tail(ldn_r))
        };
        if al_truthy(&(xa_be_x64_nz_ctz_p(ctx, d0))) {
            let __th_1 = (if (r_d == src_r) { st0 } else { xa_be_x64_emit(vec![163, r_d, r_d], st0) });
            let __th_2 = xa_be_x64_emit(vec![189, r_d, src_r], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        } else if ((!(r_d == 11)) && (!(src_r == 11))) {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![4, 11, 64], __th_1);
            let __th_3 = xa_be_x64_emit(vec![78, r_d, src_r], __th_2);
            let __th_4 = xa_be_x64_emit(vec![76, "e", r_d, 11], __th_3);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        } else if (!(r_d == 11)) {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![4, r_d, 64], __th_1);
            let __th_3 = xa_be_x64_emit(vec![78, 11, 11], __th_2);
            let __th_4 = xa_be_x64_emit(vec![76, "ne", r_d, 11], __th_3);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        } else {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![28, src_r, src_r], __th_1);
            let __th_3 = xa_be_x64_emit(vec![5, "e", lzero], __th_2);
            let __th_4 = xa_be_x64_emit(vec![78, r_d, src_r], __th_3);
            let __th_5 = xa_be_x64_emit(vec![7, ldn], __th_4);
            let __th_6 = xa_be_x64_emit(vec![0, lzero], __th_5);
            let __th_7 = xa_be_x64_emit(vec![4, r_d, 64], __th_6);
            let __th_8 = xa_be_x64_emit(vec![0, ldn], __th_7);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_8)
        }
    } else if (opstr == "l.clz") {
        xa_be_x64_emit_clz_clean(d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.cvt.i64.f64") {
        let dx = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dx >= 0) { dx } else { 11 });
        let sx = xa_be_x64_v_op_xid(head(args), loc_map, vmap, fr);
        let tx = xa_be_x64_pick_xmm_temp(fr, None);
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = if (sx >= 0) {
            xa_be_x64_emit(vec![93, r_d, sx], st)
        } else {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, __th_1);
                let __th_3 = xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_2);
                let __th_4 = xa_be_x64_emit(vec![93, r_d, tx], __th_3);
                xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, __th_4)
            }
        };
        xa_be_x64_store_gpr(d0_xloc, r_d, s0)
    } else if (opstr == "l.cvt.f64.i64") {
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(fr, None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![92, tx, 11], __th_2);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
        };
        if (dx < 0) {
            xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
        } else {
            s1
        }
    } else if (opstr == "l.cvt.f32.f64") {
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(fr, None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![117, tx, tx], __th_2);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
        };
        if (dx < 0) {
            xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
        } else {
            s1
        }
    } else if (opstr == "l.cvt.f64.f32") {
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(fr, None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![116, tx, tx], __th_2);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
        };
        if (dx < 0) {
            xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
        } else {
            s1
        }
    } else if (opstr == "l.cas") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = if al_truthy(&(has_ty)) {
            xa_air_v_op_arg1(head(args)).to_string()
        } else {
            d0_ty.to_string()
        };
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        if ((mty == "b1") || (mty == "i8") || (mty == "i16") || (mty == "i32") || (mty == "f32")) {
            xa_be_x64_emit_sub64_atomic("cas", mty, dsts, rem, loc_map, vmap, fr, data_map, st)
        } else {
            let s1 = xa_be_x64_emit_cas64_core(d0_xloc, nth(0, rem), nth(1, rem), nth(2, rem), nth(3, rem), loc_map, vmap, fr, data_map, st);
            if (xa_list_len(dsts) >= 2) {
                let d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr);
                let d1g = xa_be_x64_op_gpr_id(d1_xloc);
                if (d1g >= 0) {
                    let __th_1 = s1;
                    let __th_2 = xa_be_x64_emit(vec![140, "e", d1g], __th_1);
                    xa_be_x64_emit(vec![141, d1g], __th_2)
                } else {
                    let t0 = xa_be_x64_pick_gpr_temp(vec![0]);
                    let tmp0 = xa_be_x64_fr_tmp0(fr);
                    let __th_1 = s1;
                    let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
                    let __th_3 = xa_be_x64_emit(vec![140, "e", t0], __th_2);
                    let __th_4 = xa_be_x64_emit(vec![141, t0], __th_3);
                    let __th_5 = xa_be_x64_store_gpr(d1_xloc, t0, __th_4);
                    xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_5)
                }
            } else {
                s1
            }
        }
    } else if (opstr == "l.cycles") {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![68], __th_1);
        let __th_3 = xa_be_x64_emit(vec![34, 2, 32], __th_2);
        let __th_4 = xa_be_x64_emit(vec![25, 0, 2], __th_3);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    } else if (opstr == "l.cpu.has") {
        xa_be_x64_emit_cpu_has(d0_xloc, args, fr, st)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.f*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lf(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.fix.word") {
        if (al_truthy(&(xa_be_x64_attr_flag_p(xa_air_inst_attrs(ins), "tag0"))) ||
            al_truthy(&(xa_be_x64_op_shl3_p(head(args), air_fn)))) {
            xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        } else {
            let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![31, r_d, -8], __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else if (opstr == "l.fp.get") {
        xa_be_x64_store_gpr(d0_xloc, 5, st)
    } else if (opstr == "l.fadd") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex(
            (if al_truthy(&(f32_p)) { 118 } else { 86 }),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st,
            (if al_truthy(&(f32_p)) { "f32" } else { "f64" }),
            None,
            None
        )
    } else if (opstr == "l.fsub") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex(
            87,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st,
            (if al_truthy(&(f32_p)) { "f32" } else { "f64" }),
            f32_p,
            None
        )
    } else if (opstr == "l.fmul") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex(
            (if al_truthy(&(f32_p)) { 119 } else { 88 }),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st,
            (if al_truthy(&(f32_p)) { "f32" } else { "f64" }),
            None,
            None
        )
    } else if (opstr == "l.fdiv") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex(
            89,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st,
            (if al_truthy(&(f32_p)) { "f32" } else { "f64" }),
            f32_p,
            None
        )
    } else if (opstr == "l.fsqrt") {
        let f32_p = (d0_ty.to_string() == "f32");
        let ety = (if al_truthy(&(f32_p)) { "f32" } else { "f64" });
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(fr, None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) } else { st });
        let s1 = xa_be_x64_load_op_xmm_typed(head(args), ety, tx, loc_map, vmap, fr, data_map, s0);
        let s2 = (if al_truthy(&(f32_p)) { xa_be_x64_emit(vec![116, tx, tx], s1) } else { s1 });
        let s3 = xa_be_x64_emit(vec![90, tx, tx], s2);
        let s4 = (if al_truthy(&(f32_p)) { xa_be_x64_emit(vec![117, tx, tx], s3) } else { s3 });
        let s5 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s4);
        if (dx < 0) {
            xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s5)
        } else {
            s5
        }
    } else if ((opstr == "l.ffloor") || (opstr == "l.fceil") || (opstr == "l.ftrunc")) {
        let _req = xa_be_x64_fpx_require(ins, "sse41");
        let imm = (if (opstr == "l.ffloor") { 9 } else { (if (opstr == "l.fceil") { 10 } else { 11 }) });
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(fr, None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) } else { st });
        let s1 = xa_be_x64_load_op_xmm_typed(head(args), "f64", tx, loc_map, vmap, fr, data_map, s0);
        let s2 = xa_be_x64_emit(vec![262, tx, tx, imm], s1);
        let s3 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s2);
        if (dx < 0) {
            xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s3)
        } else {
            s3
        }
    } else if ((opstr == "l.fma") || (opstr == "l.fmsub")) {
        xa_be_x64_lower_fma_op(ins, opstr, ctx, st)
    } else if ((opstr == "l.f16.widen") || (opstr == "l.f16.narrow")) {
        xa_be_x64_emit_f16(ins, d0_xloc, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.fcmp") {
        xa_be_x64_emit_fcmp(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.fmin") || (opstr == "l.fmax")) {
        xa_be_x64_emit_fminmax(opstr, d0_xloc, args, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.fence") {
        xa_be_x64_emit_fence(ins, args, fr, st)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.m*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lm(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.mul") {
        xa_be_x64_emit_alu_gpr(
            37,
            77,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            d0_ty.to_string(),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.mul.ovf") {
        let d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr);
        xa_be_x64_emit_alu_ovf(
            37,
            "o",
            d0_xloc,
            d1_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.mulh") {
        xa_be_x64_emit_mul_wide(
            64,
            nth(0, args),
            nth(1, args),
            None,
            d0_xloc,
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.memcpy") {
        let len_op = nth(2, args);
        let imm_len_p = al_eq(xa_air_v_op_tag(len_op), sym("imm-i"));
        let imm_n = (if al_truthy(&(imm_len_p)) { xa_air_v_op_arg1(len_op) } else { 0 });
        if (al_truthy(&(imm_len_p)) && (imm_n <= 0)) {
            st
        } else if (al_truthy(&(imm_len_p)) && (imm_n <= 64)) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit_fixed_args_setup(
                vec![nth(0, args), nth(1, args)],
                None,
                valtbl,
                loc_map,
                vmap,
                fr,
                data_map,
                __th_1
            );
            xa_be_x64_emit_memcpy_imm(0, imm_n, __th_2)
        } else {
            let lq_r = xa_be_x64_new_lbl(".Lmcpq_", st);
            let lq = head(lq_r);
            let lb_r = xa_be_x64_new_lbl(".Lmcpb_", tail(lq_r));
            let lb = head(lb_r);
            let lbt_r = xa_be_x64_new_lbl(".Lmcpt_", tail(lb_r));
            let lbt = head(lbt_r);
            let lrep_r = xa_be_x64_new_lbl(".Lmcpr_", tail(lbt_r));
            let lrep = head(lrep_r);
            let ldn_r = xa_be_x64_new_lbl(".Lmcdn_", tail(lrep_r));
            let ldn = head(ldn_r);
            let __th_1 = tail(ldn_r);
            let __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![28, 2, 2], __th_2);
            let __th_4 = xa_be_x64_emit(vec![5, "le", ldn], __th_3);
            let __th_5 = xa_be_x64_emit(vec![1, 1, 2], __th_4);
            let __th_6 = xa_be_x64_emit(vec![10, 1, 64], __th_5);
            let __th_7 = xa_be_x64_emit(vec![5, "ae", lrep], __th_6);
            let __th_8 = xa_be_x64_emit(vec![35, 1, 3], __th_7);
            let __th_9 = xa_be_x64_emit(vec![5, "e", lbt], __th_8);
            let __th_10 = xa_be_x64_emit(vec![0, lq], __th_9);
            let __th_11 = xa_be_x64_emit(vec![2, 11, 6, 0], __th_10);
            let __th_12 = xa_be_x64_emit(vec![3, 7, 0, 11], __th_11);
            let __th_13 = xa_be_x64_emit(vec![11, 6, 8], __th_12);
            let __th_14 = xa_be_x64_emit(vec![11, 7, 8], __th_13);
            let __th_15 = xa_be_x64_emit(vec![12, 1, 1], __th_14);
            let __th_16 = xa_be_x64_emit(vec![5, "ne", lq], __th_15);
            let __th_17 = xa_be_x64_emit(vec![0, lbt], __th_16);
            let __th_18 = xa_be_x64_emit(vec![31, 2, 7], __th_17);
            let __th_19 = xa_be_x64_emit(vec![5, "e", ldn], __th_18);
            let __th_20 = xa_be_x64_emit(vec![0, lb], __th_19);
            let __th_21 = xa_be_x64_emit(vec![38, 11, 6, 0], __th_20);
            let __th_22 = xa_be_x64_emit(vec![39, 7, 0, 11], __th_21);
            let __th_23 = xa_be_x64_emit(vec![11, 6, 1], __th_22);
            let __th_24 = xa_be_x64_emit(vec![11, 7, 1], __th_23);
            let __th_25 = xa_be_x64_emit(vec![12, 2, 1], __th_24);
            let __th_26 = xa_be_x64_emit(vec![5, "ne", lb], __th_25);
            let __th_27 = xa_be_x64_emit(vec![7, ldn], __th_26);
            let __th_28 = xa_be_x64_emit(vec![0, lrep], __th_27);
            let __th_29 = xa_be_x64_emit(vec![35, 1, 3], __th_28);
            let __th_30 = xa_be_x64_emit(vec![55], __th_29);
            let __th_31 = xa_be_x64_emit(vec![31, 2, 7], __th_30);
            let __th_32 = xa_be_x64_emit(vec![5, "e", ldn], __th_31);
            let __th_33 = xa_be_x64_emit(vec![1, 1, 2], __th_32);
            let __th_34 = xa_be_x64_emit(vec![54], __th_33);
            xa_be_x64_emit(vec![0, ldn], __th_34)
        }
    } else if (opstr == "l.memset") {
        let lqw_r = xa_be_x64_new_lbl(".Lmsqw_", st);
        let lqw = head(lqw_r);
        let ltl_r = xa_be_x64_new_lbl(".Lmstl_", tail(lqw_r));
        let ltl = head(ltl_r);
        let lb_r = xa_be_x64_new_lbl(".Lmset_", tail(ltl_r));
        let lb = head(lb_r);
        let lrep_r = xa_be_x64_new_lbl(".Lmsr_", tail(lb_r));
        let lrep = head(lrep_r);
        let ldn_r = xa_be_x64_new_lbl(".Lmsdn_", tail(lrep_r));
        let ldn = head(ldn_r);
        let __th_1 = tail(ldn_r);
        let __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![28, 2, 2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![5, "le", ldn], __th_3);
        let __th_5 = xa_be_x64_emit(vec![10, 2, 8], __th_4);
        let __th_6 = xa_be_x64_emit(vec![5, "l", ltl], __th_5);
        let __th_7 = xa_be_x64_emit(vec![31, 6, 255], __th_6);
        let __th_8 = xa_be_x64_emit(vec![4, 0, 72340172838076673], __th_7);
        let __th_9 = xa_be_x64_emit(vec![37, 0, 6], __th_8);
        let __th_10 = xa_be_x64_emit(vec![10, 2, 64], __th_9);
        let __th_11 = xa_be_x64_emit(vec![5, "ae", lrep], __th_10);
        let __th_12 = xa_be_x64_emit(vec![0, lqw], __th_11);
        let __th_13 = xa_be_x64_emit(vec![3, 7, 0, 0], __th_12);
        let __th_14 = xa_be_x64_emit(vec![11, 7, 8], __th_13);
        let __th_15 = xa_be_x64_emit(vec![12, 2, 8], __th_14);
        let __th_16 = xa_be_x64_emit(vec![10, 2, 8], __th_15);
        let __th_17 = xa_be_x64_emit(vec![5, "ge", lqw], __th_16);
        let __th_18 = xa_be_x64_emit(vec![0, ltl], __th_17);
        let __th_19 = xa_be_x64_emit(vec![28, 2, 2], __th_18);
        let __th_20 = xa_be_x64_emit(vec![5, "e", ldn], __th_19);
        let __th_21 = xa_be_x64_emit(vec![0, lb], __th_20);
        let __th_22 = xa_be_x64_emit(vec![39, 7, 0, 6], __th_21);
        let __th_23 = xa_be_x64_emit(vec![11, 7, 1], __th_22);
        let __th_24 = xa_be_x64_emit(vec![12, 2, 1], __th_23);
        let __th_25 = xa_be_x64_emit(vec![5, "ne", lb], __th_24);
        let __th_26 = xa_be_x64_emit(vec![7, ldn], __th_25);
        let __th_27 = xa_be_x64_emit(vec![0, lrep], __th_26);
        let __th_28 = xa_be_x64_emit(vec![1, 1, 2], __th_27);
        let __th_29 = xa_be_x64_emit(vec![35, 1, 3], __th_28);
        let __th_30 = xa_be_x64_emit(vec![244], __th_29);
        let __th_31 = xa_be_x64_emit(vec![31, 2, 7], __th_30);
        let __th_32 = xa_be_x64_emit(vec![5, "e", ldn], __th_31);
        let __th_33 = xa_be_x64_emit(vec![1, 1, 2], __th_32);
        let __th_34 = xa_be_x64_emit(vec![243], __th_33);
        xa_be_x64_emit(vec![0, ldn], __th_34)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.x*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lx(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.xor") {
        xa_be_x64_emit_alu_gpr(
            27,
            33,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            d0_ty.to_string(),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if ((opstr == "l.xchg") || (opstr == "l.xadd")) {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = if al_truthy(&(has_ty)) {
            xa_air_v_op_arg1(head(args)).to_string()
        } else {
            d0_ty.to_string()
        };
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        if ((mty == "b1") || (mty == "i8") || (mty == "i16") || (mty == "i32") || (mty == "f32")) {
            xa_be_x64_emit_sub64_atomic(
                (if (opstr == "l.xchg") { "xchg" } else { "xadd" }),
                mty,
                dsts,
                rem,
                loc_map,
                vmap,
                fr,
                data_map,
                st
            )
        } else {
            let op_base = nth(0, rem);
            let op_off = nth(1, rem);
            let op_val = nth(2, rem);
            let dg = xa_be_x64_op_gpr_id(d0_xloc);
            let t0 = (if (dg >= 0) { dg } else { xa_be_x64_pick_gpr_temp(None) });
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let lck_op = (if (opstr == "l.xchg") { 73 } else { 72 });
            let s0 = (if (dg < 0) { xa_be_x64_emit(vec![3, 5, tmp0, t0], st) } else { st });
            let s1 = {
                let __th_1 = s0;
                let __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
                let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
                let __th_4 = xa_be_x64_emit(vec![lck_op, 11, 0, t0], __th_3);
                xa_be_x64_store_gpr(d0_xloc, t0, __th_4)
            };
            if (dg < 0) {
                xa_be_x64_emit(vec![2, t0, 5, tmp0], s1)
            } else {
                s1
            }
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.z*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lz(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.zext") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        let sty = (xa_air_v_op_type(src_op, valtbl)).to_string();
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let st1 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, st);
        let __th_1 = (if (!(sty == "b1")) { xa_be_x64_wrap_reg_width(r_d, sty, None, st1) } else { (if al_truthy(&(xa_air_opt_l_cmp_result_p(src_op, valtbl))) { st1 } else { xa_be_x64_emit(vec![31, r_d, 1], st1) }) });
        let __th_2 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_1);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.u*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lu(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.ult") {
        xa_be_x64_emit_cmp_b1("b", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.ule") {
        xa_be_x64_emit_cmp_b1("be", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.ugt") {
        xa_be_x64_emit_cmp_b1("a", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.uge") {
        xa_be_x64_emit_cmp_b1("ae", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.udiv") || (opstr == "l.urem")) {
        xa_be_x64_leaf_tag_div(
            data_map,
            d0,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            st,
            xa_be_x64_emit_divrem(
                opstr,
                d0_ty,
                d0_xloc,
                nth(0, args),
                nth(1, args),
                xa_air_inst_attrs(ins),
                loc_map,
                vmap,
                fr,
                data_map,
                st
            )
        )
    } else if (opstr == "l.umulh") {
        xa_be_x64_emit_mul_wide(
            63,
            nth(0, args),
            nth(1, args),
            None,
            d0_xloc,
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// Signed x86-64 idiv body with INT64_MIN/-1 guard (skipped only for i64 with a non-INT64_MIN normalized immediate).
pub fn xa_be_x64_emit_divrem_signed(rem_p: Val, wty: Val, dst_xloc: Val, op_a: Val, st1: Val) -> Val {
    let res_r = (if al_truthy(&(rem_p)) { 2 } else { 0 });
    let no_min_ovf = (
        (wty == "i64") &&
        (
            al_eq(xa_air_v_op_tag(op_a), sym("imm-i")) &&
            (
                numberp(xa_air_v_op_arg1(op_a)) &&
                (
                    (!f64p(xa_air_v_op_arg1(op_a))) &&
                    (!(xa_air_opt_kb_wrap(xa_air_v_op_arg1(op_a)) == -9223372036854775808))
                )
            )
        )
    );
    let st2 = if al_truthy(&(no_min_ovf)) {
        {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![52], __th_1);
            let __th_3 = xa_be_x64_emit(vec![66, 11], __th_2);
            xa_be_x64_wrap_reg_width(res_r, wty, true, __th_3)
        }
    } else {
        {
            let l1 = xa_be_x64_new_lbl(".Ldivok_", st1);
            let lok = head(l1);
            let l2 = xa_be_x64_new_lbl(".Ldivdn_", tail(l1));
            let ldn = head(l2);
            let __th_1 = tail(l2);
            let __th_2 = xa_be_x64_emit(vec![10, 11, -1], __th_1);
            let __th_3 = xa_be_x64_emit(vec![5, "ne", lok], __th_2);
            let __th_4 = xa_be_x64_emit(vec![4, 2, -9223372036854775808], __th_3);
            let __th_5 = xa_be_x64_emit(vec![22, 0, 2], __th_4);
            let __th_6 = xa_be_x64_emit(vec![5, "ne", lok], __th_5);
            let __th_7 = xa_be_x64_emit(vec![4, res_r, (if al_truthy(&(rem_p)) { 0 } else { -9223372036854775808 })], __th_6);
            let __th_8 = xa_be_x64_emit(vec![7, ldn], __th_7);
            let __th_9 = xa_be_x64_emit(vec![0, lok], __th_8);
            let __th_10 = xa_be_x64_emit(vec![52], __th_9);
            let __th_11 = xa_be_x64_emit(vec![66, 11], __th_10);
            let __th_12 = xa_be_x64_emit(vec![0, ldn], __th_11);
            xa_be_x64_wrap_reg_width(res_r, wty, true, __th_12)
        }
    };
    xa_be_x64_store_gpr(dst_xloc, res_r, st2)
}

/// `l.p*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lp(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.ptr.add") {
        xa_be_x64_emit_alu_gpr(
            23,
            11,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            "i64",
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.ptr.to.i64") {
        xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
    } else if (opstr == "l.popcnt") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let dty = d0_ty.to_string();
        let op_a = head(args);
        let ag = if (al_truthy(&(xa_be_x64_w64_p(dty))) && al_eq(xa_air_v_op_tag(op_a), sym("var"))) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
        } else {
            -1
        };
        if (ag >= 0) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![69, r_d, ag], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        } else {
            let s0 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, st);
            let s1 = (if (dty == "i8") { xa_be_x64_emit(vec![31, 11, 255], s0) } else { (if (dty == "i16") { xa_be_x64_emit(vec![31, 11, 65535], s0) } else { (if (dty == "i32") { xa_be_x64_emit(vec![56, 11, 11], s0) } else { s0 }) }) });
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(vec![69, r_d, 11], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.n*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_ln(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.ne") {
        xa_be_x64_emit_cmp_b1("ne", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.not") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![62, r_d], __th_2);
        let __th_4 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_3);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    } else if (opstr == "l.neg") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![61, r_d], __th_2);
        let __th_4 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_3);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.t*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_lt(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.tag") {
        let op_a = nth(0, args);
        let tg = xa_air_v_op_arg1(nth(1, args));
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let ag = if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
        } else {
            -1
        };
        if (tg == 0) {
            xa_be_x64_move_op_to_xloc(d0_xloc, op_a, loc_map, vmap, fr, None, data_map, st)
        } else if ((ag >= 0) && (!(r_d == ag)) && al_truthy(&(xa_be_x64_i32_fits(tg)))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![14, r_d, ag, tg], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![11, r_d, tg], __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else if (opstr == "l.tc.load") {
        xa_be_x64_emit_tc_load(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.tc.store") {
        xa_be_x64_emit_tc_store(args, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.trunc") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        if al_eq(xa_air_v_op_tag(src_op), sym("imm-i")) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(
                vec![4, r_d, xa_be_x64_fold_trunc_imm(xa_air_v_op_arg1(src_op), d0_ty.to_string())],
                __th_1
            );
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.s*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_ls(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if ((opstr == "l.store") || (opstr == "l.store.vol")) {
        xa_be_x64_emit_store(args, None, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.sub") {
        xa_be_x64_emit_alu_gpr(
            24,
            12,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            d0_ty.to_string(),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.shl") {
        xa_be_x64_emit_shift(
            34,
            57,
            "shl",
            d0_ty.to_string(),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.shr") {
        xa_be_x64_emit_shift(
            35,
            58,
            "shr",
            d0_ty.to_string(),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.sar") {
        xa_be_x64_emit_shift(
            36,
            67,
            "sar",
            d0_ty.to_string(),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.storex") {
        xa_be_x64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.store.wb") {
        xa_be_x64_emit_store_wb(args, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.select") {
        xa_be_x64_emit_select(
            d0_xloc,
            nth(0, args),
            nth(1, args),
            nth(2, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.sym.addr") {
        let lbl = (xa_air_v_op_arg1(nth(0, args))).to_string();
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![15, r_d, lbl], __th_1);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    } else if (opstr == "l.sext") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        let sty = (xa_air_v_op_type(src_op, valtbl)).to_string();
        let w = (if (sty == "i8") { 8 } else { (if (sty == "i16") { 16 } else { (if (sty == "i32") { 32 } else { 0 }) }) });
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let sg = if al_eq(xa_air_v_op_tag(src_op), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr))
        } else {
            -1
        };
        if (w > 0) {
            if (sg >= 0) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![145, w, r_d, sg], __th_1);
                xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1);
                let __th_3 = xa_be_x64_emit(vec![145, w, r_d, r_d], __th_2);
                xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
            }
        } else {
            xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
        }
    } else if ((opstr == "l.sub.ovf") || (opstr == "l.sub.c")) {
        let d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr);
        xa_be_x64_emit_alu_ovf(
            24,
            (if (opstr == "l.sub.c") { "b" } else { "o" }),
            d0_xloc,
            d1_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if ((opstr == "l.sdiv") || (opstr == "l.srem")) {
        xa_be_x64_leaf_tag_div(
            data_map,
            d0,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            st,
            xa_be_x64_emit_divrem(
                opstr,
                d0_ty,
                d0_xloc,
                nth(0, args),
                nth(1, args),
                xa_air_inst_attrs(ins),
                loc_map,
                vmap,
                fr,
                data_map,
                st
            )
        )
    } else if ((opstr == "l.store.rel") || (opstr == "l.store.sc")) {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)).to_string() } else { "i64" });
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        if (mty == "i16") {
            xa_be_x64_emit_sub64_atomic("store", "i16", None, rem, loc_map, vmap, fr, data_map, st)
        } else {
            xa_be_x64_emit_store(args, (opstr == "l.store.sc"), loc_map, vmap, fr, data_map, st)
        }
    } else if (opstr == "l.sys") {
        let sys_regs = vec!["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"];
        let a0 = head(args);
        let sys_args = if al_eq(xa_air_v_op_tag(a0), sym("imm-sym")) {
            {
                let sname = string_downcase(xa_air_v_op_arg1(a0));
                let snum = xa_be_x64_sys_num(sname);
                if snum.is_none() {
                    panic!("{}", concat("Unknown Linux x86-64 syscall name in l.sys: ", sname));
                } else {
                    cons(vec![sym("imm-i"), snum], tail(args))
                }
            }
        } else {
            args
        };
        let sp = xa_be_x64_mv_reg_pairs_typed(sys_args, sys_regs, None, loc_map, vmap, None, None);
        let movs = (if head(sp).is_none() { None } else { xa_air_ra_resolve_parcopy(head(sp), "r11") });
        let __th_1 = if (pairp(movs) && al_eq(head(movs), sym("err"))) {
            panic!("{}", concat("Syscall parcopy error: ", nth(1, movs)))
        } else {
            xa_be_x64_emit_parcopy_movs(movs, fr, st)
        };
        let __th_2 = xa_be_x64_load_imm_typed_args(tail(sp), loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![53], __th_2);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_3)
    } else if (opstr == "l.spin-hint") {
        xa_be_x64_emit(vec![75], st)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.a*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_la(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "l.add") {
        xa_be_x64_emit_alu_gpr(
            23,
            11,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            d0_ty.to_string(),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.and") {
        xa_be_x64_emit_alu_gpr(
            26,
            31,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            d0_ty.to_string(),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.alloc") {
        xa_be_x64_emit_alloc(
            d0_xloc,
            args,
            xa_air_inst_attrs(ins),
            None,
            valtbl,
            loc_map,
            vmap,
            fr,
            data_map,
            xa_be_x64_csp_saves(ctx, ipos),
            st
        )
    } else if (opstr == "l.addr") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![31, r_d, -8], __th_2);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    } else if ((opstr == "l.add.ovf") || (opstr == "l.add.c")) {
        let d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr);
        xa_be_x64_emit_alu_ovf(
            23,
            (if (opstr == "l.add.c") { "b" } else { "o" }),
            d0_xloc,
            d1_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else if (opstr == "l.alloc.fill") {
        xa_be_x64_emit_alloc(
            d0_xloc,
            args,
            xa_air_inst_attrs(ins),
            true,
            valtbl,
            loc_map,
            vmap,
            fr,
            data_map,
            None,
            st
        )
    } else if (opstr == "l.alloca") {
        let dname = xa_air_v_dst_name(d0).to_string();
        let aoff = xa_be_x64_fr_alloca_map(fr).get(dname);
        if aoff.is_none() {
            panic!("{}", concat("Missing alloca frame slot for: ", dname));
        } else {
            let eff_off = (xa_be_x64_fr_alloca_base(fr) + aoff);
            let dg = xa_be_x64_op_gpr_id(d0_xloc);
            let r_d = (if (dg >= 0) { dg } else { 11 });
            let st1 = if al_truthy(&(xa_be_x64_i32_fits(eff_off))) {
                xa_be_x64_emit(vec![14, r_d, 5, eff_off], st)
            } else {
                {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_emit(vec![4, r_d, eff_off], __th_1);
                    xa_be_x64_emit(vec![23, r_d, 5], __th_2)
                }
            };
            xa_be_x64_store_gpr(d0_xloc, r_d, st1)
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `l.l*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_ll(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if ((opstr == "l.load") || (opstr == "l.load.imm")) {
        xa_be_x64_emit_load(d0_xloc, args, d0_ty, None, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.loadx") {
        xa_be_x64_emit_loadx(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.lt") {
        xa_be_x64_emit_cmp_b1("l", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.le") {
        xa_be_x64_emit_cmp_b1("le", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.load.vol") || (opstr == "l.load.acq") || (opstr == "l.load.sc")) {
        xa_be_x64_emit_load(
            d0_xloc,
            args,
            d0_ty,
            ((opstr == "l.load.acq") || (opstr == "l.load.sc")),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `v` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_v(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    let fast = xa_be_x64_emit_v_fast(opstr, args, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st);
    if (!fast.is_none()) {
        fast
    } else if ((opstr == "v.pack") && al_truthy(&(xa_be_x64_wide_ty_p(d0_ty)))) {
        let rem = if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) {
            tail(args)
        } else {
            args
        };
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let ax = (if pairp(rem) { xa_be_x64_v_op_xid(nth(0, rem), loc_map, vmap, fr) } else { -1 });
        let bx = if (pairp(rem) && pairp(tail(rem))) {
            xa_be_x64_v_op_xid(nth(1, rem), loc_map, vmap, fr)
        } else {
            -1
        };
        if ((dx >= 0) && (ax >= 0) && (bx >= 0)) {
            xa_be_x64_emit(vec![257, dx, ax, bx, 1], st)
        } else {
            panic!("{}", concat("x64 SIMD: 256-bit v.pack requires register-resident vectors: dst ", format_sexp(d0_xloc)));
        }
    } else if ((opstr == "v.extract") &&
        al_truthy(&(xa_be_x64_v_wide_inst_p(opstr, args, d0_ty, valtbl))) &&
        pairp(d0_ty) &&
        al_eq(head(d0_ty), sym("vec")) &&
        (xa_be_x64_v_bytes(d0_ty) == 16) &&
        al_truthy(&({
            let rem = if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) {
                tail(args)
            } else {
                args
            };
            let sx = (if pairp(rem) { xa_be_x64_v_op_xid(nth(0, rem), loc_map, vmap, fr) } else { -1 });
            let k = (if (pairp(rem) && pairp(tail(rem))) { xa_air_v_op_arg1(nth(1, rem)) } else { -1 });
            ((sx >= 0) && ((k == 0) || (k == 1)))
        }))) {
        let rem = if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) {
            tail(args)
        } else {
            args
        };
        let sx = xa_be_x64_v_op_xid(nth(0, rem), loc_map, vmap, fr);
        let k = xa_air_v_op_arg1(nth(1, rem));
        if (k == 0) {
            xa_be_x64_store_xmm(d0_xloc, sx, fr, st)
        } else {
            let tx = xa_be_x64_pick_xmm_temp(fr, vec![sx]);
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, __th_1);
            let __th_3 = xa_be_x64_emit(vec![112, tx, sx, 1], __th_2);
            let __th_4 = xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3);
            xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, __th_4)
        }
    } else if al_truthy(&(xa_be_x64_v_wide_inst_p(opstr, args, d0_ty, valtbl))) {
        panic!("{}", concat("x64 SIMD: 256-bit ", concat(opstr, concat(" has no lowering for these operands (it needs register-resident vectors and a supported op and lane type): dst ", concat(format_sexp(d0_xloc), concat(" args ", format_sexp(args)))))));
    } else if (opstr == "v.load") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        xa_be_x64_emit_v_load(d0_xloc, d0_ty, rem, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.store") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let vty = if al_truthy(&(has_ty)) {
            xa_air_v_op_arg1(head(args))
        } else {
            xa_air_v_op_type(nth(2, rem), valtbl)
        };
        xa_be_x64_emit_v_store(vty, rem, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "v.add") ||
        (opstr == "v.sub") ||
        (opstr == "v.mul") ||
        (opstr == "v.min") ||
        (opstr == "v.max") ||
        (opstr == "v.cmpeq") ||
        (opstr == "v.cmpgt") ||
        (opstr == "v.div")) {
        xa_be_x64_emit_v_binop(opstr, d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.sqrt") {
        xa_be_x64_emit_v_sqrt_mem(d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.sdot") {
        xa_be_x64_emit_vsdot(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "v.f16.widen") || (opstr == "v.f16.narrow")) {
        xa_be_x64_emit_f16(ins, d0_xloc, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.fma") {
        xa_be_x64_emit_v_fma(ins, d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "v.umulhs") || (opstr == "v.shr") || (opstr == "v.shl")) {
        xa_be_x64_emit_v_i32_ext(opstr, d0_xloc, d0_ty, args, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.movemask") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        xa_be_x64_emit_v_movemask(d0_xloc, src_op, valtbl, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "v.pack") || (opstr == "v.packh")) {
        let rem = if (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) {
            tail(args)
        } else {
            args
        };
        xa_be_x64_emit_xmm_binop_ex(
            (if (opstr == "v.packh") { 102 } else { 101 }),
            d0_xloc,
            nth(0, rem),
            nth(1, rem),
            loc_map,
            vmap,
            fr,
            data_map,
            st,
            "f64",
            None,
            true
        )
    } else if (opstr == "v.broadcast") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        xa_be_x64_emit_v_broadcast(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.reduce") {
        xa_be_x64_emit_v_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "v.or") || (opstr == "v.and") || (opstr == "v.xor")) {
        xa_be_x64_emit_xmm_binop_ex(
            (if (opstr == "v.or") { 83 } else { (if (opstr == "v.and") { 195 } else { 168 }) }),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st,
            "i64",
            None,
            true
        )
    } else if (opstr == "v.widen") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(&(has_ty)) { nth(1, args) } else { head(args) });
        xa_be_x64_emit_v_widen_mem(src_op, d0_xloc, d0_ty, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "v.extract") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
        let src_op = nth(0, rem);
        let k = xa_air_v_op_arg1(nth(1, rem));
        let s_xloc = if al_eq(xa_air_v_op_tag(src_op), sym("var")) {
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr)
        } else {
            None
        };
        let sx = (if s_xloc.is_none() { -1 } else { xa_be_x64_op_xmm_id(s_xloc) });
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let f64_p = ((d0_ty.to_string() == "f64") && ((k == 0) || (k == 1)));
        if (al_truthy(&(f64_p)) && (k == 0) && (sx >= 0)) {
            xa_be_x64_store_xmm(d0_xloc, sx, fr, st)
        } else if (al_truthy(&(f64_p)) &&
            pairp(s_xloc) &&
            (al_eq(head(s_xloc), sym("mem")) || al_eq(head(s_xloc), sym("mem-simd"))) &&
            numberp(tail(s_xloc)) &&
            (dx >= 0)) {
            xa_be_x64_emit(vec![95, dx, 5, al_wrap((tail(s_xloc) + al_wrap((k * 8))))], st)
        } else if (al_truthy(&(f64_p)) &&
            pairp(s_xloc) &&
            (al_eq(head(s_xloc), sym("mem")) || al_eq(head(s_xloc), sym("mem-simd"))) &&
            numberp(tail(s_xloc)) &&
            al_truthy(&(xa_be_x64_xmm_free_p(fr, 15)))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![95, 15, 5, al_wrap((tail(s_xloc) + al_wrap((k * 8))))], __th_1);
            xa_be_x64_store_xmm(d0_xloc, 15, fr, __th_2)
        } else if (al_truthy(&(f64_p)) &&
            (k == 1) &&
            (sx >= 0) &&
            (dx < 0) &&
            al_truthy(&(xa_be_x64_xmm_free_p(fr, 15)))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![152, 15, sx], __th_1);
            let __th_3 = xa_be_x64_emit(vec![102, 15, 15], __th_2);
            xa_be_x64_store_xmm(d0_xloc, 15, fr, __th_3)
        } else {
            xa_be_x64_emit_v_extract_mem(src_op, k, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, data_map, st)
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// `h` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap.
pub fn xa_be_x64_lower_inst_op_h(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    if (opstr == "h.const") {
        xa_be_x64_store_const_xloc(d0_xloc, head(args), true, data_map, st)
    } else if (opstr == "h.refine") {
        xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
    } else if (opstr == "h.clo.new") {
        xa_be_x64_emit_clo_new(d0_xloc, args, ctx[0], loc_map, vmap, fr, data_map, st)
    } else if (opstr == "h.mv.call") {
        xa_be_x64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
    } else if (opstr == "h.arena.enter") {
        xa_be_x64_emit(vec![9, "rt_arena_enter"], st)
    } else if (opstr == "h.arena.exit") {
        xa_be_x64_emit_arena_exit(dsts, args, ipos, ctx[5], loc_map, vmap, fr, data_map, st)
    } else if (opstr == "h.catch.enter") {
        xa_be_x64_emit_catch_enter(args, ctx[6], ctx[7], st)
    } else if (opstr == "h.catch.exit") {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![70, 11, 208], __th_1);
        let __th_3 = xa_be_x64_emit(vec![2, 11, 11, 0], __th_2);
        let __th_4 = xa_be_x64_emit(vec![71, 208, 11], __th_3);
        xa_be_x64_emit(vec![163, 11, 11], __th_4)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// Emit zero-scrubs for caller-saved MV regs rcx(1)/rdx(2)/r8(8) not holding any live handler param in `xlocs`.
pub fn xa_be_x64_scrub_unused_mv_regs(xlocs: Val, lives: Val, mask: Val, st: Val) -> Val {
    if xlocs.is_none() {
        let st1 = (if ((mask & 2) == 0) { xa_be_x64_emit(vec![163, 1, 1], st) } else { st });
        let st2 = (if ((mask & 4) == 0) { xa_be_x64_emit(vec![163, 2, 2], st1) } else { st1 });
        if ((mask & 256) == 0) {
            xa_be_x64_emit(vec![163, 8, 8], st2)
        } else {
            st2
        }
    } else {
        let g = (if al_truthy(&(head(lives))) { xa_be_x64_op_gpr_id(head(xlocs)) } else { -1 });
        xa_be_x64_scrub_unused_mv_regs(tail(xlocs), tail(lives), (if (g >= 0) { (mask | al_wrap((1 << (g & 63)))) } else { mask }), st)
    }
}

/// `c` dispatch arm extracted from `xa-be-x64-lower-inst-op` (argument setup, call, results; see
/// `xa-be-x64-lower-inst-op-c` for the cold-block save plan around it).
pub fn xa_be_x64_lower_call_op(ins: Val, ctx: Val, st: Val, opstr: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val) -> Val {
    let rdsts = xa_be_x64_mv_live_dsts(dsts, ctx[8]);
    if ((opstr == "call") || (opstr == "call.u")) {
        let cname = xa_air_v_callee_name(args);
        let flbl = xa_be_x64_fn_lbl(cname, ctx[0]);
        let exact_p = (
            (xa_list_len(rdsts) > 1) &&
            (!((xa_air_v_get_attr(xa_air_inst_attrs(ins), "mv-exact")).is_none()))
        );
        let st0 = if ((xa_list_len(rdsts) > 1) && (!al_truthy(&(exact_p)))) {
            xa_be_x64_emit(vec![150, 224, 0], st)
        } else {
            st
        };
        let st1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1);
            xa_be_x64_emit(vec![9, flbl], __th_2)
        };
        if al_truthy(&(exact_p)) {
            xa_be_x64_emit_recv_exact(rdsts, loc_map, vmap, fr, st1)
        } else {
            xa_be_x64_mv_post_clear(dsts, rdsts, xa_be_x64_emit_recv_results(rdsts, loc_map, vmap, fr, st1))
        }
    } else if (opstr == "call.rt") {
        let td = (if (ctx.len() > 13) { ctx[13] } else { None });
        let flm = ctx[0];
        let acr_mode = al_or(
            xa_cmod_acr_preempt_p(nth(2, st)),
            || (mapp(flm) && (flm.contains_key("__acr_b_self") || flm.contains_key("rt_acr_gc_run")))
        );
        let a1 = if (td.is_none() &&
                (!al_truthy(&(acr_mode))) &&
                (xa_air_v_callee_name(args) == "rt_b_sys_time_ns")) {
            cons(vec![sym("imm-sym"), "rt_x64_sys_time_ns"], tail(args))
        } else {
            args
        };
        xa_be_x64_mv_post_clear(
            dsts,
            rdsts,
            xa_be_x64_emit_call_rt(rdsts, a1, loc_map, vmap, fr, valtbl, data_map, st)
        )
    } else if (opstr == "call.ext") {
        let td = (if (ctx.len() > 13) { ctx[13] } else { None });
        xa_be_x64_emit_call_ext_td(dsts, args, loc_map, vmap, fr, valtbl, data_map, td, st)
    } else if (opstr == "call.ext.raw") {
        let td = (if (ctx.len() > 13) { ctx[13] } else { None });
        xa_be_x64_emit_call_ext_raw_td(dsts, args, loc_map, vmap, fr, valtbl, data_map, td, st)
    } else if (opstr == "call.clo") {
        xa_be_x64_mv_post_clear(
            dsts,
            rdsts,
            if al_truthy(&(xa_air_v_has_attr_p(xa_air_inst_attrs(ins), "raw-direct"))) {
                xa_be_x64_emit_call_clo_raw(rdsts, args, loc_map, vmap, fr, valtbl, data_map, st)
            } else {
                xa_be_x64_emit_call_clo(rdsts, args, loc_map, vmap, fr, valtbl, data_map, st)
            }
        )
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// Count 64-bit integer multiply nodes in Mode-4 prep DAG `tdag` (`0..n-1`).
pub fn xa_be_x64_lf_prep_mul_cnt(tdag: Val, i: i64, n: i64, acc: i64) -> i64 {
    if (i >= n) {
        acc
    } else {
        let nd = al_vec_ref(tdag, i);
        xa_be_x64_lf_prep_mul_cnt(tdag, al_wrap((i + 1)), n, if (al_eq(head(nd), sym("bin")) && al_eq(nth(1, nd), sym("mul"))) {
            al_wrap((acc + 1))
        } else {
            acc
        })
    }
}

/// Prepend 4 forward scalar lanes loading `[base + u-idx + disp + 8*j]` followed by `lane0` onto reversed `acc`.
// local
fn xa_be_x64_lf_sc32_lanes(dst: Val, base: Val, u_idx: Val, disp: Val, lane0: Val, j: i64, acc: Val) -> Val {
    if (j >= 4) {
        acc
    } else {
        xa_be_x64_lf_sc32_lanes(dst, base, u_idx, disp, lane0, al_wrap((j + 1)), xa_rev_prepend(lane0, cons(vec![187, dst, base, u_idx, (disp + al_wrap((8 * j)))], acc)))
    }
}

/// Build a 4x-unrolled scalar untagged byte-index IV loop for Mode-4 serial-mul folds whose prep DAG has <= 2 muls.
/// Runs at the exact serial fold latency floor without 256-bit cross-domain extract or per-lane `sar` overhead.
pub fn xa_be_x64_lf_build_sc32(lh: Val, lf: Val, u_idx: Val, exit_live: Val, orig_rev: Val, cmod: Val) -> Val {
    let kind = nth(0, lf);
    let cnt = nth(1, lf);
    let lim = nth(2, lf);
    let idx_r = nth(3, lf);
    let step = nth(4, lf);
    let base = nth(5, lf);
    let disp = nth(6, lf);
    let dst = nth(15, lf);
    let lane0 = nth(16, lf);
    let jlr_p = al_eq(kind, sym("jl-r"));
    let al = xa_be_x64_avx_alloc_lbls((if al_truthy(&(jlr_p)) { 3 } else { 1 }), cmod, None);
    let ls = head(al);
    let cm1 = tail(al);
    let l_lp = nth(0, ls);
    let l_orig = (if al_truthy(&(jlr_p)) { nth(1, ls) } else { None });
    let l_done = (if al_truthy(&(jlr_p)) { nth(2, ls) } else { None });
    let p0 = vec![vec![0, lh]];
    let p1 = if al_truthy(&(jlr_p)) {
        cons(vec![5, "o", l_orig], cons(vec![11, u_idx, step], cons(vec![1, u_idx, lim], p0)))
    } else {
        p0
    };
    let p2 = if (step == 256) {
        cons(vec![36, u_idx, 3], cons(vec![1, u_idx, cnt], p1))
    } else {
        cons(vec![1, u_idx, cnt], p1)
    };
    let b0 = cons(vec![0, l_lp], cons(vec![191], p2));
    let b1 = xa_be_x64_lf_sc32_lanes(dst, base, u_idx, disp, lane0, 0, b0);
    let b2 = cons(
        vec![5, "l", l_lp],
        cons(
            (if al_truthy(&(jlr_p)) { vec![22, cnt, lim] } else { vec![10, cnt, lim] }),
            cons(vec![11, cnt, step], cons(vec![11, u_idx, 32], b1))
        )
    );
    let e1 = if ((idx_r >= 0) && (step == 256) && (!((exit_live & al_wrap((1 << (idx_r & 63)))) == 0))) {
        cons(vec![36, idx_r, 3], cons(vec![1, idx_r, cnt], b2))
    } else {
        b2
    };
    if (!al_truthy(&(jlr_p))) {
        cons(reverse(e1), cm1)
    } else {
        let sc = cons(
            vec![0, l_orig],
            xa_append_fast(xa_be_x64_avx_retarget_sc(orig_rev, l_orig), vec![vec![0, l_done]])
        );
        cons(xa_rev_prepend(cons(vec![7, l_done], e1), sc), cm1)
    }
}

/// Collect extra invariant operands and mask flags (`oy` for `not`, `zy` for `neg`) needed by Mode-5 `fops`.
/// Returns `(list extra-invs need-oy need-zy)` or nil if any op in `fops` is unsupported by 256-bit AVX-512VL+DQ.
// local
fn xa_be_x64_st_512_scan_fops(fops: Val, ex: Val, oy: Val, zy: Val) -> Val {
    if fops.is_none() {
        vec![reverse(ex), oy, zy]
    } else {
        let f = head(fops);
        let op = nth(0, f);
        let arg = nth(1, f);
        if al_eq(op, sym("not")) {
            xa_be_x64_st_512_scan_fops(tail(fops), ex, true, zy)
        } else if al_eq(op, sym("neg")) {
            xa_be_x64_st_512_scan_fops(tail(fops), ex, oy, true)
        } else if (al_eq(op, sym("shl")) || al_eq(op, sym("shr")) || al_eq(op, sym("ror"))) {
            if (numberp(arg) && (!f64p(arg)) && (arg >= 0) && (arg <= 63)) {
                xa_be_x64_st_512_scan_fops(tail(fops), ex, oy, zy)
            } else {
                None
            }
        } else if (al_eq(op, sym("add")) ||
            al_eq(op, sym("sub")) ||
            al_eq(op, sym("xor")) ||
            al_eq(op, sym("and")) ||
            al_eq(op, sym("or")) ||
            al_eq(op, sym("mul"))) {
            if al_eq(arg, sym("k")) {
                xa_be_x64_st_512_scan_fops(tail(fops), ex, oy, zy)
            } else if (pairp(arg) && (al_eq(head(arg), sym("reg")) || al_eq(head(arg), sym("imm")))) {
                xa_be_x64_st_512_scan_fops(tail(fops), (if al_truthy(&(member(arg, ex))) { ex } else { cons(arg, ex) }), oy, zy)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Emit a single 256-bit AVX-512VL+DQ binary op (`add/sub/xor/and/or` or `mul` via `op 264 vpmullq`).
// local
fn xa_be_x64_st_512_bin(op: Val, d: Val, s1: Val, s2: Val) -> Val {
    if al_eq(op, sym("mul")) {
        vec![264, d, s1, s2]
    } else {
        xa_be_x64_avx_v256_bin(op, d, s1, s2)
    }
}

/// Decrement remaining use count of `cid` in Mode-5 AVX-512VL+DQ DAG emission, returning `(cons rem1 free1)`.
// local
fn xa_be_x64_st_512_dec(cid: Val, keep_y: Val, tdag: Val, rem: Val, loc: Val, free: Val) -> Val {
    let r1 = al_wrap((al_vec_ref(rem, cid) - 1));
    let rem1 = i64_vec_set(rem, cid, r1);
    let tag = head(al_vec_ref(tdag, cid));
    if ((!(al_eq(tag, sym("inv")))) &&
        (!(al_eq(tag, sym("iv")))) &&
        (!(al_eq(tag, sym("acc")))) &&
        (r1 == 0) &&
        (!(al_vec_ref(loc, cid) == keep_y))) {
        cons(rem1, cons(al_vec_ref(loc, cid), free))
    } else {
        cons(rem1, free)
    }
}

/// True when DAG node `cid` is a non-pinned temp whose last remaining use is the current op.
// local
fn xa_be_x64_st_512_dies_p(cid: Val, tdag: Val, rem: Val) -> Val {
    let tag = head(al_vec_ref(tdag, cid));
    (
        (!(al_eq(tag, sym("inv")))) &&
        ((!(al_eq(tag, sym("iv")))) && ((!(al_eq(tag, sym("acc")))) && (al_vec_ref(rem, cid) == 1)))
    )
}

/// Emit 256-bit AVX-512VL+DQ prep DAG nodes `i..n-1` (`vpmullq` for `mul`, `vprolq` for `ror`), or nil on exhaustion.
// local
fn xa_be_x64_st_512_dag(i: i64, n: i64, tdag: Val, rem: Val, loc: Val, inv_ys: Val, oy: i64, zy: i64, free: Val, acc: Val) -> Val {
    if (i >= n) {
        vec![loc, free, acc]
    } else {
        let nd = al_vec_ref(tdag, i);
        let tag = head(nd);
        if al_eq(tag, sym("inv")) {
            xa_be_x64_st_512_dag(al_wrap((i + 1)), n, tdag, rem, i64_vec_set(loc, i, al_vec_ref(inv_ys, nth(1, nd))), inv_ys, oy, zy, free, acc)
        } else if al_eq(tag, sym("un")) {
            let op = nth(1, nd);
            let a = nth(2, nd);
            let ra = al_vec_ref(loc, a);
            let ru = xa_be_x64_st_512_dies_p(a, tdag, rem);
            if ((!al_truthy(&(ru))) && free.is_none()) {
                None
            } else {
                let d = (if al_truthy(&(ru)) { ra } else { head(free) });
                let f1 = (if al_truthy(&(ru)) { free } else { tail(free) });
                let ins = (if al_eq(op, sym("not")) { vec![113, d, ra, oy] } else { vec![249, d, zy, ra] });
                let dr = xa_be_x64_st_512_dec(a, d, tdag, rem, loc, f1);
                xa_be_x64_st_512_dag(al_wrap((i + 1)), n, tdag, head(dr), i64_vec_set(loc, i, d), inv_ys, oy, zy, tail(dr), cons(ins, acc))
            }
        } else if al_eq(tag, sym("sh")) {
            let op = nth(1, nd);
            let a = nth(2, nd);
            let k = nth(3, nd);
            let ra = al_vec_ref(loc, a);
            let ru = xa_be_x64_st_512_dies_p(a, tdag, rem);
            if ((k < 0) || (k > 63) || ((!al_truthy(&(ru))) && free.is_none())) {
                None
            } else {
                let d = (if al_truthy(&(ru)) { ra } else { head(free) });
                let f1 = (if al_truthy(&(ru)) { free } else { tail(free) });
                let a1 = (if (al_eq(op, sym("ror")) && (k == 0)) { (if (d == ra) { acc } else { cons(vec![174, d, ra, ra], acc) }) } else { (if al_eq(op, sym("ror")) { cons(vec![265, d, ra, al_wrap((64 - k))], acc) } else { (if al_eq(op, sym("shr")) { cons(vec![253, d, ra, k], acc) } else { cons(vec![254, d, ra, k], acc) }) }) });
                let dr = xa_be_x64_st_512_dec(a, d, tdag, rem, loc, f1);
                xa_be_x64_st_512_dag(al_wrap((i + 1)), n, tdag, head(dr), i64_vec_set(loc, i, d), inv_ys, oy, zy, tail(dr), a1)
            }
        } else if al_eq(tag, sym("bin")) {
            let op = nth(1, nd);
            let a = nth(2, nd);
            let b = nth(3, nd);
            let ra = al_vec_ref(loc, a);
            let rb = al_vec_ref(loc, b);
            let ra_ok = xa_be_x64_st_512_dies_p(a, tdag, rem);
            let rb_ok = (if (!al_truthy(&(ra_ok))) { xa_be_x64_st_512_dies_p(b, tdag, rem) } else { None });
            let ru = (if al_truthy(&(ra_ok)) { ra_ok } else { rb_ok });
            if ((!al_truthy(&(ru))) && free.is_none()) {
                None
            } else {
                let d = (if al_truthy(&(ra_ok)) { ra } else { (if al_truthy(&(rb_ok)) { rb } else { head(free) }) });
                let f1 = (if al_truthy(&(ru)) { free } else { tail(free) });
                let a1 = cons(xa_be_x64_st_512_bin(op, d, ra, rb), acc);
                let d1 = xa_be_x64_st_512_dec(a, d, tdag, rem, loc, f1);
                let d2 = xa_be_x64_st_512_dec(b, d, tdag, head(d1), loc, tail(d1));
                xa_be_x64_st_512_dag(al_wrap((i + 1)), n, tdag, head(d2), i64_vec_set(loc, i, d), inv_ys, oy, zy, tail(d2), a1)
            }
        } else {
            None
        }
    }
}

/// Emit 256-bit AVX-512VL+DQ fold ops `fops` updating 4-lane accumulator `ymm-v` from `res-y`, onto reversed `acc`.
// local
fn xa_be_x64_st_512_fops(fops: Val, ymm_v: i64, res_y: i64, oy: i64, zy: i64, fm: Val, acc: Val) -> Val {
    if fops.is_none() {
        acc
    } else {
        let f = head(fops);
        let op = nth(0, f);
        let arg = nth(1, f);
        let a1 = (if al_eq(op, sym("not")) { cons(vec![113, ymm_v, ymm_v, oy], acc) } else { (if al_eq(op, sym("neg")) { cons(vec![249, ymm_v, zy, ymm_v], acc) } else { (if al_eq(op, sym("shl")) { cons(vec![254, ymm_v, ymm_v, arg], acc) } else { (if al_eq(op, sym("shr")) { cons(vec![253, ymm_v, ymm_v, arg], acc) } else { (if al_eq(op, sym("ror")) { (if (arg == 0) { acc } else { cons(vec![265, ymm_v, ymm_v, al_wrap((64 - arg))], acc) }) } else { (if al_eq(arg, sym("k")) { cons(xa_be_x64_st_512_bin(op, ymm_v, ymm_v, res_y), acc) } else { cons(xa_be_x64_st_512_bin(op, ymm_v, ymm_v, fm.get(arg)), acc) }) }) }) }) }) });
        xa_be_x64_st_512_fops(tail(fops), ymm_v, res_y, oy, zy, fm, a1)
    }
}

/// Assign sequential YMM registers starting at `y` to `ex` invariants, returning `(list fm-map emit-acc next-y)`.
// local
fn xa_be_x64_st_512_bcast_ex(ex: Val, y: i64, tmp: Val, fm: Val, acc: Val) -> Val {
    if ex.is_none() {
        vec![fm, acc, y]
    } else {
        let ic = head(ex);
        let a1 = if al_eq(head(ic), sym("reg")) {
            cons(vec![256, y, y], cons(vec![259, y, tail(ic)], acc))
        } else {
            cons(vec![256, y, y], cons(vec![259, y, tmp], cons(vec![4, tmp, tail(ic)], acc)))
        };
        xa_be_x64_st_512_bcast_ex(tail(ex), al_wrap((y + 1)), tmp, map_put(fm, ic, y), a1)
    }
}

/// Emit `ns` 32-byte stripes of pure 256-bit AVX-512VL+DQ prep + fold onto reversed `acc`.
// local
fn xa_be_x64_st_512_stripes(base: Val, u_idx: Val, disp: Val, ns: i64, dag_rev: Val, ymm_v: i64, res_y: i64, oy: i64, zy: i64, fm: Val, fops: Val, acc: Val) -> Val {
    let a0 = xa_append_fast(dag_rev, cons(vec![210, 0, base, u_idx, disp, 0, 3], acc));
    let a1 = xa_be_x64_st_512_fops(fops, ymm_v, res_y, oy, zy, fm, a0);
    if (ns <= 1) {
        a1
    } else {
        xa_be_x64_st_512_stripes(base, u_idx, (disp + 32), al_wrap((ns - 1)), dag_rev, ymm_v, res_y, oy, zy, fm, fops, a1)
    }
}

/// Wrap an AVX2 Mode-5H result `pp` with an outer `rt_has_avx512vl_dq`-guarded pure 256-bit EVEX 4-lane stripe arm
/// using `op 264` (`vpmullq`) and `op 265` (`vprolq`), keeping `pp` intact as the AVX2/scalar fallback.
pub fn xa_be_x64_st_try_avx512(lh: Val, st: Val, exit_live: Val, pp: Val, g_tmp: Val, u_idx: Val, tdag: Val, invs: Val, rtid: Val, u1: Val, need_oy0: Val, need_zy0: Val, fops: Val) -> Val {
    let sf = xa_be_x64_st_512_scan_fops(fops, None, need_oy0, need_zy0);
    if (sf.is_none() || pp.is_none()) {
        pp
    } else {
        let ex = nth(0, sf);
        let need_oy = nth(1, sf);
        let need_zy = nth(2, sf);
        let kind = nth(0, st);
        let cnt = nth(1, st);
        let lim = nth(2, st);
        let idx_r = nth(3, st);
        let copy_r = nth(4, st);
        let step = nth(5, st);
        let tgd = nth(6, st);
        let ns = nth(7, st);
        let base = nth(8, st);
        let disp = nth(9, st);
        let vs = nth(10, st);
        let lim_r = (if al_eq(kind, sym("jl-r")) { lim } else { (if al_eq(kind, sym("jl-m")) { tail(lim) } else { -1 }) });
        let ninv = xa_list_len(invs);
        let nex = xa_list_len(ex);
        let y_ex = al_wrap((2 + ninv));
        let y_oy = al_wrap((y_ex + nex));
        let oy = (if al_truthy(&(need_oy)) { y_oy } else { -1 });
        let y_zy = (if al_truthy(&(need_oy)) { al_wrap((y_oy + 1)) } else { y_oy });
        let zy = (if al_truthy(&(need_zy)) { y_zy } else { -1 });
        let ymm_v = (if al_truthy(&(need_zy)) { al_wrap((y_zy + 1)) } else { y_zy });
        if ((ymm_v > 13) ||
            (!(al_truthy(&(xa_be_x64_i32_fits((disp + al_wrap((32 * al_wrap((ns - 1))))))))))) {
            pp
        } else {
            let inv_ys = xa_air_list_to_vec(xa_be_x64_st_512_seq(2, ninv, None));
            let fys = tail(xa_be_x64_avx_free_list(al_wrap((ymm_v + 1)), None));
            let loc0 = i64_vec_set(vec![-1; (tdag.len()) as usize], 0, 0);
            let dr = xa_be_x64_st_512_dag(1, tdag.len(), tdag, u1, loc0, inv_ys, oy, zy, fys, None);
            if dr.is_none() {
                pp
            } else {
                let res_y = al_vec_ref(nth(0, dr), rtid);
                let dag_rev = nth(2, dr);
                let al = xa_be_x64_avx_alloc_lbls(3, tail(pp), None);
                let ls = head(al);
                let cm1 = tail(al);
                let l_512 = nth(0, ls);
                let l_avx2 = nth(1, ls);
                let l_done = nth(2, ls);
                let a0 = vec![vec![0, lh]];
                let a1 = (if al_eq(kind, sym("jl-m")) { cons(
                    vec![5, "o", l_avx2],
                    cons(
                        vec![11, g_tmp, step],
                        cons(vec![5, "ge", l_avx2], cons(vec![22, cnt, g_tmp], cons(vec![2, g_tmp, 5, head(lim)], a0)))
                    )
                ) } else { (if al_eq(kind, sym("jl-r")) { cons(
                    vec![5, "o", l_avx2],
                    cons(
                        vec![11, g_tmp, step],
                        cons(vec![1, g_tmp, lim], cons(vec![5, "ge", l_avx2], cons(vec![22, cnt, lim], a0)))
                    )
                ) } else { cons(vec![5, "ge", l_avx2], cons(vec![10, cnt, lim], a0)) }) });
                let a2 = cons(
                    vec![5, "l", l_avx2],
                    cons(
                        vec![10, g_tmp, al_wrap((4 * step))],
                        cons(
                            vec![5, "o", l_avx2],
                            cons(
                                vec![24, g_tmp, cnt],
                                cons(
                                    (if al_eq(kind, sym("jl-m")) { vec![2, g_tmp, 5, head(lim)] } else { (if al_eq(kind, sym("jl-r")) { vec![1, g_tmp, lim] } else { vec![4, g_tmp, lim] }) }),
                                    a1
                                )
                            )
                        )
                    )
                );
                let p0 = cons(
                    vec![5, "e", l_avx2],
                    cons(vec![28, g_tmp, g_tmp], cons(vec![16, g_tmp, "rt_has_avx512vl_dq"], a2))
                );
                let p1 = xa_be_x64_avx_emit_consts(invs, 0, inv_ys, HashMap::new(), u_idx, p0);
                let exr = xa_be_x64_st_512_bcast_ex(ex, y_ex, u_idx, HashMap::new(), p1);
                let fm = nth(0, exr);
                let p2 = xa_be_x64_avx_emit_v256_masks(
                    vec![None, None, oy, zy, None, None, None, None, None, None],
                    nth(1, exr)
                );
                let p3 = cons(
                    vec![257, ymm_v, ymm_v, 0, 1],
                    cons(
                        vec![252, 0, 0, 1],
                        cons(
                            vec![259, 1, nth(3, vs)],
                            cons(
                                vec![259, 0, nth(2, vs)],
                                cons(
                                    vec![252, ymm_v, ymm_v, 0],
                                    cons(vec![259, 0, nth(1, vs)], cons(vec![259, ymm_v, nth(0, vs)], p2))
                                )
                            )
                        )
                    )
                );
                let p4 = (if al_eq(kind, sym("jl-m")) { cons(vec![2, lim_r, 5, head(lim)], p3) } else { p3 });
                let p5 = if al_truthy(&(tgd)) {
                    cons(vec![36, u_idx, 3], cons(vec![1, u_idx, cnt], p4))
                } else {
                    cons(vec![1, u_idx, cnt], p4)
                };
                let b0 = cons(vec![0, l_512], cons(vec![191], p5));
                let b1 = xa_be_x64_st_512_stripes(base, u_idx, disp, ns, dag_rev, ymm_v, res_y, oy, zy, fm, fops, b0);
                let b2 = cons(
                    vec![5, "l", l_512],
                    cons(
                        (if al_eq(kind, sym("jl-i")) { vec![10, cnt, lim] } else { vec![22, cnt, lim_r] }),
                        cons(vec![11, cnt, step], cons(vec![11, u_idx, al_wrap((32 * ns))], b1))
                    )
                );
                let e0 = cons(
                    vec![260, nth(3, vs), 1],
                    cons(
                        vec![255, 1, 0, 238],
                        cons(
                            vec![260, nth(2, vs), 0],
                            cons(
                                vec![260, nth(1, vs), 1],
                                cons(vec![255, 1, ymm_v, 238], cons(vec![260, nth(0, vs), ymm_v], cons(vec![258, 0, ymm_v, 1], b2)))
                            )
                        )
                    )
                );
                let e1 = cons(vec![105], e0);
                let e2 = if ((copy_r >= 0) && (!((exit_live & al_wrap((1 << (copy_r & 63)))) == 0))) {
                    cons(vec![1, copy_r, cnt], e1)
                } else {
                    e1
                };
                let e3 = if ((idx_r >= 0) && (!((exit_live & al_wrap((1 << (idx_r & 63)))) == 0))) {
                    cons(vec![36, idx_r, 3], cons(vec![1, idx_r, cnt], e2))
                } else {
                    e2
                };
                let fb = cons(vec![0, l_avx2], xa_append_fast(tail(head(pp)), vec![vec![0, l_done]]));
                cons(xa_rev_prepend(cons(vec![7, l_done], e3), fb), cm1)
            }
        }
    }
}

/// Build sequential integer list `[start, start + cnt)` in forward order.
// local
fn xa_be_x64_st_512_seq(start: i64, cnt: i64, acc: Val) -> Val {
    if (cnt <= 0) {
        reverse(acc)
    } else {
        xa_be_x64_st_512_seq(al_wrap((start + 1)), al_wrap((cnt - 1)), cons(start, acc))
    }
}

/// Match 3-instruction 64-bit bit-test `(l.shr M idx) + (l.and _ 1) + (l.eq/ne _ 0)` or
/// `(l.shl 1 idx) + (l.and M _) + (l.eq/ne _ 0)` into `(list cc mask-op idx-op)` for `bt r64, r64`, or nil.
pub fn xa_be_x64_bt_test_info(prev2: Val, prev1: Val, last_ins: Val, use_cnt_m: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    let lop = xa_air_inst_op(last_ins).to_string();
    let p1op = xa_air_inst_op(prev1).to_string();
    let p2op = xa_air_inst_op(prev2).to_string();
    if (!(((lop == "l.eq") || (lop == "l.ne")) &&
        (p1op == "l.and") &&
        ((p2op == "l.shr") || (p2op == "l.shl")) &&
        (!fr.is_none()))) {
        None
    } else {
        let la = xa_air_inst_args(last_ins);
        let tname = (if (al_eq(xa_air_v_op_tag(nth(0, la)), sym("var")) && (nth(1, la) == vec![sym("imm-i"), 0])) { xa_air_v_op_arg1(nth(0, la)) } else { (if (al_eq(xa_air_v_op_tag(nth(1, la)), sym("var")) && (nth(0, la) == vec![sym("imm-i"), 0])) { xa_air_v_op_arg1(nth(1, la)) } else { None }) });
        let p1d = xa_air_inst_dsts(prev1);
        let p2d = xa_air_inst_dsts(prev2);
        if (tname.is_none() ||
            (!(xa_be_x64_use_cnt(use_cnt_m, tname) == 1)) ||
            (!(pairp(p1d) &&
                tail(p1d).is_none() &&
                (xa_air_v_dst_name(head(p1d)) == tname) &&
                al_truthy(&(xa_be_x64_w64_p(xa_air_v_param_type(head(p1d)).to_string()))))) ||
            (!(pairp(p2d) &&
                tail(p2d).is_none() &&
                al_truthy(&(xa_be_x64_w64_p(xa_air_v_param_type(head(p2d)).to_string())))))) {
            None
        } else {
            let sn = xa_air_v_dst_name(head(p2d));
            let p1a = xa_air_inst_args(prev1);
            let p2a = xa_air_inst_args(prev2);
            let mi = (if (!(xa_be_x64_use_cnt(use_cnt_m, sn) == 1)) { None } else { (if ((p2op == "l.shr") &&
                ((al_eq(xa_air_v_op_tag(nth(0, p1a)), sym("var")) &&
                        (xa_air_v_op_arg1(nth(0, p1a)) == sn) &&
                        (nth(1, p1a) == vec![sym("imm-i"), 1])) ||
                    (al_eq(xa_air_v_op_tag(nth(1, p1a)), sym("var")) &&
                        (xa_air_v_op_arg1(nth(1, p1a)) == sn) &&
                        (nth(0, p1a) == vec![sym("imm-i"), 1])))) { cons(nth(0, p2a), nth(1, p2a)) } else { (if ((p2op == "l.shl") &&
                (nth(0, p2a) == vec![sym("imm-i"), 1]) &&
                al_eq(xa_air_v_op_tag(nth(0, p1a)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, p1a)) == sn)) { cons(nth(1, p1a), nth(1, p2a)) } else { (if ((p2op == "l.shl") &&
                (nth(0, p2a) == vec![sym("imm-i"), 1]) &&
                al_eq(xa_air_v_op_tag(nth(1, p1a)), sym("var")) &&
                (xa_air_v_op_arg1(nth(1, p1a)) == sn)) { cons(nth(0, p1a), nth(1, p2a)) } else { None }) }) }) });
            if (mi.is_none() || (!(al_eq(xa_air_v_op_tag(tail(mi)), sym("var"))))) {
                None
            } else {
                let mop = head(mi);
                let iop = tail(mi);
                let mg = if al_eq(xa_air_v_op_tag(mop), sym("var")) {
                    xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(mop), loc_map, vmap, fr))
                } else {
                    -1
                };
                let ig = xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(iop), loc_map, vmap, fr));
                let mok = ((mg >= 0) && ((!(mg == 4)) && ((!(mg == 5)) && (!(mg == 11)))));
                let iok = ((ig >= 0) && ((!(ig == 4)) && ((!(ig == 5)) && (!(ig == 11)))));
                if (al_truthy(&(mok)) || al_truthy(&(iok))) {
                    vec![
                        (if (lop == "l.eq") { "ae" } else { "b" }),
                        mop,
                        iop,
                        (if al_truthy(&(mok)) { mg } else { -1 }),
                        (if al_truthy(&(iok)) { ig } else { -1 })
                    ]
                } else {
                    None
                }
            }
        }
    }
}

/// Scan final x86-64 IR for dead callee-saved `push`/`pop` pairs in call-free, `rsp`/`rbp`-free compact leaves.
/// Returns `(cons push-mask used-body-mask)` or nil when the function has calls, frame setup, or `rsp` references.
// local
fn xa_be_x64_dead_pp_scan(xs: Val, pmask: Val, umask: Val) -> Val {
    if xs.is_none() {
        cons(pmask, umask)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 9) || (op == 59) || (op == 20) || (op == 53) || (op == 60)) {
            None
        } else if ((op == 18) && (nth(1, ins) == 5)) {
            None
        } else if ((op == 18) || (op == 19)) {
            let r = nth(1, ins);
            if ((r == 3) || ((r >= 12) && (r <= 15))) {
                xa_be_x64_dead_pp_scan(tail(xs), (if (op == 18) { (pmask | al_wrap((1 << (r & 63)))) } else { pmask }), umask)
            } else {
                None
            }
        } else {
            let rm = xa_be_x64_dead_pp_regs(ins);
            if ((rm < 0) || (!((rm & 16) == 0))) {
                None
            } else {
                xa_be_x64_dead_pp_scan(tail(xs), pmask, (umask | rm))
            }
        }
    }
}

/// Conservative bitmask of all GPRs (0..15) touched by non-push/pop instruction `ins` (`-1` if unsafe/unknown).
/// Delegates to audited `xa-be-x64-lv-straight-rw-mask` plus pure control-flow, XMM-only, and CL-shift opcodes.
// local
fn xa_be_x64_dead_pp_regs(ins: Val) -> Val {
    let op = head(ins);
    let sm = xa_be_x64_lv_straight_rw_mask(ins);
    if (sm >= 0) {
        sm
    } else {
        match op {
            0 | 5 | 6 | 7 | 21 | 50 | 51 | 75 | 105 | 186 | 191 | 267 => {
                0
            }
            17 => {
                if (pairp(tail(tail(ins))) && numberp(nth(2, ins))) {
                    al_wrap((1 << (nth(2, ins) & 63)))
                } else {
                    -1
                }
            }
            57 | 58 | 67 => {
                if (pairp(tail(ins)) && numberp(nth(1, ins))) {
                    (2 | al_wrap((1 << (nth(1, ins) & 63))))
                } else {
                    -1
                }
            }
            82 | 83 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 94 | 99 | 100 | 101 | 102 | 108 | 109 | 110 | 112 | 113 | 116 | 117 | 118 | 119 | 123 | 124 | 125 | 129 | 130 | 131 | 133 | 152 | 153 | 154 | 155 | 156 | 157 | 161 | 162 | 164 | 165 | 166 | 167 | 168 | 169 | 170 | 172 | 173 | 174 | 175 | 176 | 179 | 180 | 181 | 184 | 185 | 192 | 193 | 194 | 195 | 198 | 199 | 200 | 201 | 202 | 203 | 204 | 205 | 206 | 212 | 213 | 214 | 215 | 216 | 249 | 250 | 251 | 252 | 253 | 254 | 255 | 256 | 257 | 258 | 264 | 265 => {
                0
            }
            _ => {
                -1
            }
        }
    }
}

/// Filter out `(18 r)` and `(19 r)` instructions whose register bit is set in `dead-mask`.
// local
fn xa_be_x64_dead_pp_drop(xs: Val, dead_mask: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (((op == 18) || (op == 19)) && (!((dead_mask & al_wrap((1 << (nth(1, ins) & 63)))) == 0))) {
            xa_be_x64_dead_pp_drop(tail(xs), dead_mask, acc)
        } else {
            xa_be_x64_dead_pp_drop(tail(xs), dead_mask, cons(ins, acc))
        }
    }
}

/// Scan IR recording positions of all local labels `(0 L)` and collecting targets of compact conditional backward jumps (`<= 32` insts).
// local
fn xa_be_x64_bk_tgt_scan(xs: Val, pos: i64, lpos: Val, bk_m: Val) -> Val {
    if xs.is_none() {
        bk_m
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (op == 0) {
            xa_be_x64_bk_tgt_scan(tail(xs), al_wrap((pos + 1)), map_put(lpos, nth(1, ins), pos), bk_m)
        } else if ((op == 5) || (op == 6)) {
            let tgt = nth(2, ins);
            let tp = (if lpos.contains_key(tgt) { lpos.get(tgt) } else { -1 });
            xa_be_x64_bk_tgt_scan(tail(xs), al_wrap((pos + 1)), lpos, (if ((tp >= 0) && (al_wrap((pos - tp)) <= 32)) { map_put(bk_m, tgt, true) } else { bk_m }))
        } else {
            xa_be_x64_bk_tgt_scan(tail(xs), al_wrap((pos + 1)), lpos, bk_m)
        }
    }
}

/// Collect single-mov trampoline stubs `(0 L_stub) (1 d s) (7|8 L_join)` preceded by a non-fallthrough terminator
/// (`7|8|21`, never `75` `pause` which falls through) and not self-looping (`L_stub != L_join`).
// local
fn xa_be_x64_tm_scan(xs: Val, prev_term: Val, m: Val) -> Val {
    if (xs.is_none() || tail(xs).is_none() || tail(tail(xs)).is_none()) {
        m
    } else if (al_truthy(&(prev_term)) &&
        (head(nth(0, xs)) == 0) &&
        numberp(nth(1, nth(0, xs))) &&
        (head(nth(1, xs)) == 1) &&
        ((head(nth(2, xs)) == 7) || (head(nth(2, xs)) == 8)) &&
        numberp(nth(1, nth(2, xs))) &&
        (!(nth(1, nth(0, xs)) == nth(1, nth(2, xs)))) &&
        (!(m.contains_key(nth(1, nth(2, xs)))))) {
        xa_be_x64_tm_scan(tail(tail(tail(xs))), true, map_put(m, nth(1, nth(2, xs)), vec![nth(1, nth(0, xs)), nth(1, nth(1, xs)), nth(2, nth(1, xs))]))
    } else {
        let op = head(head(xs));
        xa_be_x64_tm_scan(tail(xs), ((op == 7) || ((op == 8) || (op == 21))), m)
    }
}

/// Find all `(L_stub -> t)` entries in `tm-m` whose target `L_join` is immediately preceded by identical `(1 d s)`,
/// and hoist `(0 L_stub)` right before that `(1 d s)` while dropping the dead stub `(0 L_stub) (1 d s) (7|8 L_join)`.
// local
fn xa_be_x64_tm_find_hits(xs: Val, tm_m: Val, hits: Val) -> Val {
    if (xs.is_none() || tail(xs).is_none()) {
        hits
    } else if ((head(nth(0, xs)) == 1) && (head(nth(1, xs)) == 0) && tm_m.contains_key(nth(1, nth(1, xs)))) {
        let e = tm_m.get(nth(1, nth(1, xs)));
        if ((nth(1, nth(0, xs)) == nth(1, e)) && (nth(2, nth(0, xs)) == nth(2, e))) {
            xa_be_x64_tm_find_hits(tail(xs), tm_m, map_put(hits, nth(1, nth(1, xs)), nth(0, e)))
        } else {
            xa_be_x64_tm_find_hits(tail(xs), tm_m, hits)
        }
    } else {
        xa_be_x64_tm_find_hits(tail(xs), tm_m, hits)
    }
}

/// Rewrite IR applying `hits` (`{L_join -> L_stub}`): hoist `(0 L_stub)` before `(1 d s) (0 L_join)` and drop the stub.
// local
fn xa_be_x64_tm_apply(xs: Val, hits: Val, drop_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if ((head(head(xs)) == 0) &&
        drop_m.contains_key(nth(1, head(xs))) &&
        pairp(tail(xs)) &&
        pairp(tail(tail(xs)))) {
        xa_be_x64_tm_apply(tail(tail(tail(xs))), hits, drop_m, acc)
    } else if ((head(head(xs)) == 1) &&
        pairp(tail(xs)) &&
        (head(head(tail(xs))) == 0) &&
        hits.contains_key(nth(1, head(tail(xs))))) {
        xa_be_x64_tm_apply(tail(xs), hits, drop_m, cons(head(xs), cons(vec![0, hits.get(nth(1, head(tail(xs))))], acc)))
    } else {
        xa_be_x64_tm_apply(tail(xs), hits, drop_m, cons(head(xs), acc))
    }
}

/// Invert `{L_join -> L_stub}` into `{L_stub -> t}` set for stub dropping.
// local
fn xa_be_x64_tm_drop_set(ks: Val, hits: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        xa_be_x64_tm_drop_set(tail(ks), hits, map_put(m, hits.get(head(ks)), true))
    }
}

/// Tail-merge single-copy trampolines `(0 L_stub) (1 d s) (7 L_join)` into identical `(1 d s) (0 L_join)` fallthroughs.
pub fn xa_be_x64_tail_merge_mov_tramp(ir: Val) -> Val {
    let tm_m = xa_be_x64_tm_scan(ir, None, HashMap::new());
    if (tm_m.len() == 0) {
        ir
    } else {
        let hits = xa_be_x64_tm_find_hits(ir, tm_m, HashMap::new());
        if (hits.len() == 0) {
            ir
        } else {
            xa_be_x64_tm_apply(ir, hits, xa_be_x64_tm_drop_set(map_keys(hits), hits, HashMap::new()), None)
        }
    }
}

/// Insert `(51)` (`align16`) right before any unaligned compact backward-jump target label in `bk-m`.
// local
fn xa_be_x64_align_bk_loop(xs: Val, bk_m: Val, prev_al: Val, acc: Val, chg: Val) -> Val {
    if xs.is_none() {
        if al_truthy(&(chg)) {
            reverse(acc)
        } else {
            None
        }
    } else {
        let ins = head(xs);
        let op = head(ins);
        let is_al = ((op == 50) || ((op == 51) || ((op == 191) || (op == 267))));
        if ((op == 0) && (!al_truthy(&(prev_al))) && bk_m.contains_key(nth(1, ins))) {
            xa_be_x64_align_bk_loop(tail(xs), bk_m, true, cons(ins, cons(vec![51], acc)), true)
        } else {
            xa_be_x64_align_bk_loop(tail(xs), bk_m, is_al, cons(ins, acc), chg)
        }
    }
}

/// Extract a compact loop-latch body (`<= 6` non-call insts ending in `(5|6 cc L1) (7|8 L2)`) from `xs`, skipping
/// intermediate local labels `(0 L)` (never copied into duplicated sites), or nil.
// local
fn xa_be_x64_tdl_body(xs: Val, cnt: i64, acc: Val) -> Val {
    if (xs.is_none() || (cnt > 6)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 0) && numberp(nth(1, ins))) {
            xa_be_x64_tdl_body(tail(xs), cnt, acc)
        } else if ((op == 0) ||
            (op == 20) ||
            (op == 50) ||
            (op == 51) ||
            (op == 191) ||
            (op == 267) ||
            (op == 75) ||
            (op == 21)) {
            None
        } else if ((op == 5) || (op == 6)) {
            if (pairp(tail(xs)) && ((head(head(tail(xs))) == 7) || (head(head(tail(xs))) == 8))) {
                reverse(cons(head(tail(xs)), cons(ins, acc)))
            } else {
                None
            }
        } else if ((op == 7) || (op == 8)) {
            None
        } else {
            xa_be_x64_tdl_body(tail(xs), al_wrap((cnt + 1)), cons(ins, acc))
        }
    }
}

/// Collect map `{L_latch -> body-list}` for compact loop latches whose backedge targets an earlier label in `lpos`.
// local
fn xa_be_x64_tdl_scan(xs: Val, pos: i64, lpos: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 0) && numberp(nth(1, ins))) {
            let lbl = nth(1, ins);
            let lpos1 = map_put(lpos, lbl, pos);
            let bd = xa_be_x64_tdl_body(tail(xs), 0, None);
            let ok = if (!bd.is_none()) {
                {
                    let rev = reverse(bd);
                    let jcc = head(tail(rev));
                    let tgt = nth(2, jcc);
                    (lpos1.contains_key(tgt) && (lpos1.get(tgt) <= pos))
                }
            } else {
                None
            };
            xa_be_x64_tdl_scan(tail(xs), al_wrap((pos + 1)), lpos1, (if al_truthy(&(ok)) { map_put(m, lbl, bd) } else { m }))
        } else {
            xa_be_x64_tdl_scan(tail(xs), al_wrap((pos + 1)), lpos, m)
        }
    }
}

/// Count unconditional jumps `(7|8 L)` targeting each latch in `tdl-m`.
// local
fn xa_be_x64_tdl_jcnt(xs: Val, tdl_m: Val, cm: Val) -> Val {
    if xs.is_none() {
        cm
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (((op == 7) || (op == 8)) && tdl_m.contains_key(nth(1, ins))) {
            let l = nth(1, ins);
            xa_be_x64_tdl_jcnt(tail(xs), tdl_m, map_put(cm, l, al_wrap(((if cm.contains_key(l) { cm.get(l) } else { 0 }) + 1))))
        } else {
            xa_be_x64_tdl_jcnt(tail(xs), tdl_m, cm)
        }
    }
}

/// Replace `(7|8 L)` with the compact latch body whenever `L` has `<= 4` unconditional jump sites.
// local
fn xa_be_x64_tdl_apply(xs: Val, tdl_m: Val, cm: Val, acc: Val, chg: Val) -> Val {
    if xs.is_none() {
        if al_truthy(&(chg)) {
            reverse(acc)
        } else {
            None
        }
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (((op == 7) || (op == 8)) && tdl_m.contains_key(nth(1, ins)) && (cm.get(nth(1, ins)) <= 4)) {
            xa_be_x64_tdl_apply(tail(xs), tdl_m, cm, xa_rev_prepend(tdl_m.get(nth(1, ins)), acc), true)
        } else {
            xa_be_x64_tdl_apply(tail(xs), tdl_m, cm, cons(ins, acc), chg)
        }
    }
}

/// Tail-duplicate compact loop latches (`<= 6` insts) into unconditional `jmp L_latch` sites (`<= 4` copies per latch).
// local
fn xa_be_x64_tail_dup_latch(ir: Val) -> Val {
    let tdl_m = xa_be_x64_tdl_scan(ir, 0, HashMap::new(), HashMap::new());
    if (tdl_m.len() == 0) {
        ir
    } else {
        let cm = xa_be_x64_tdl_jcnt(ir, tdl_m, HashMap::new());
        let out = xa_be_x64_tdl_apply(ir, tdl_m, cm, None, None);
        if out.is_none() {
            ir
        } else {
            out
        }
    }
}

/// Align compact conditional backward-jump loop headers (`<= 32` insts) to 16B and tail-dup compact latches in noguard leaves.
pub fn xa_be_x64_align_backedge_loops(ir0: Val) -> Val {
    let ir = xa_be_x64_tail_dup_latch(ir0);
    let bk_m = xa_be_x64_bk_tgt_scan(ir, 0, HashMap::new(), HashMap::new());
    if (bk_m.len() == 0) {
        ir
    } else {
        let out = xa_be_x64_align_bk_loop(ir, bk_m, true, None, None);
        if out.is_none() {
            ir
        } else {
            out
        }
    }
}

/// True when no block in `blks[i..n)` is a `loop-header`, `handler`, or ends in `switch`.
// local
fn xa_be_x64_dag_ok_p(blks: Val, i: i64, n: i64) -> Val {
    if (i >= n) {
        true
    } else {
        let b = xa_air_v_blk_at(blks, i);
        let at = xa_air_blk_attrs(b);
        let tm = xa_air_blk_term(b);
        if (al_truthy(&(xa_air_v_has_attr_p(at, "loop-header"))) ||
            al_truthy(&(xa_air_v_has_attr_p(at, "handler"))) ||
            ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "switch"))) {
            None
        } else {
            xa_be_x64_dag_ok_p(blks, al_wrap((i + 1)), n)
        }
    }
}

/// Push immediate CFG successor block IDs of `targs` onto BFS queue `q` with distance `d1`.
// local
fn xa_be_x64_bfs_push(targs: Val, bidx: Val, d1: i64, dist_m: Val, q: Val) -> Val {
    if targs.is_none() {
        cons(dist_m, q)
    } else {
        let a = head(targs);
        if (pairp(a) && al_eq(xa_air_v_op_tag(a), sym("blk-ref"))) {
            let sid = bidx.get(xa_air_v_op_arg1(a));
            if ((!sid.is_none()) && (!dist_m.contains_key(sid))) {
                xa_be_x64_bfs_push(tail(targs), bidx, d1, map_put(dist_m, sid, d1), cons(sid, q))
            } else {
                xa_be_x64_bfs_push(tail(targs), bidx, d1, dist_m, q)
            }
        } else {
            xa_be_x64_bfs_push(tail(targs), bidx, d1, dist_m, q)
        }
    }
}

/// Compute shortest hop distance from entry block 0 for every reachable block in `blks` (two-stack BFS queue).
// local
fn xa_be_x64_bfs_dist(blks: Val, bidx: Val, front: Val, back: Val, dist_m: Val) -> Val {
    if front.is_none() {
        if back.is_none() {
            dist_m
        } else {
            xa_be_x64_bfs_dist(blks, bidx, reverse(back), None, dist_m)
        }
    } else {
        let bid = head(front);
        let d = dist_m.get(bid);
        let tm = xa_air_blk_term(xa_air_v_blk_at(blks, bid));
        let r = if tm.is_none() {
            cons(dist_m, back)
        } else {
            xa_be_x64_bfs_push(xa_air_term_args(tm), bidx, al_wrap((d + 1)), dist_m, back)
        };
        xa_be_x64_bfs_dist(blks, bidx, tail(front), tail(r), head(r))
    }
}

/// Partition `ord` into shallow (`dist <= 4`), deep (`dist > 4`), and cold blocks for large loop-free classifiers.
// local
fn xa_be_x64_dag_part(ord: Val, blks: Val, dist_m: Val, sh: Val, dp: Val, cd: Val) -> Val {
    if ord.is_none() {
        xa_append_fast(reverse(sh), xa_append_fast(reverse(dp), reverse(cd)))
    } else {
        let bid = head(ord);
        let b = xa_air_v_blk_at(blks, bid);
        let d = (if dist_m.contains_key(bid) { dist_m.get(bid) } else { 99 });
        if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "cold"))) {
            xa_be_x64_dag_part(tail(ord), blks, dist_m, sh, dp, cons(bid, cd))
        } else if (d <= 4) {
            xa_be_x64_dag_part(tail(ord), blks, dist_m, cons(bid, sh), dp, cd)
        } else {
            xa_be_x64_dag_part(tail(ord), blks, dist_m, sh, cons(bid, dp), cd)
        }
    }
}

/// Reorder large loop-free `noguard` DAGs (`nb >= 80`) so shallow fast-path blocks (`dist <= 4`) sit contiguously near entry.
pub fn xa_be_x64_order_shallow_dag(ord: Val, blks: Val, air_fn: Val) -> Val {
    let nb = xa_air_v_nblks(blks);
    if ((nb < 80) ||
        xa_air_fn_blkidx(air_fn).is_none() ||
        (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(air_fn), "noguard"))))) ||
        (!(al_truthy(&(xa_be_x64_dag_ok_p(blks, 0, nb)))))) {
        ord
    } else {
        let dm = xa_be_x64_bfs_dist(blks, xa_air_fn_blkidx(air_fn), vec![0], None, map_put(HashMap::new(), 0, 0));
        xa_be_x64_dag_part(ord, blks, dm, None, None, None)
    }
}

/// True when any instruction in `insts[i..n)` is a volatile memory op (`l.load.vol`, `l.store.vol`, or `"volatile"` attr).
// local
fn xa_be_x64_blk_has_vol_p(insts: Val, i: i64, n: i64) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        if ((op == "l.load.vol") ||
            (op == "l.store.vol") ||
            al_truthy(&(xa_air_v_has_attr_p(xa_air_inst_attrs(ins), "volatile")))) {
            true
        } else {
            xa_be_x64_blk_has_vol_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// True when any block in `blks[i..n)` contains a volatile MMIO load or store (disables MIR store-to-load forwarding).
pub fn xa_be_x64_fn_has_vol_p(blks: Val, i: i64, n: i64) -> Val {
    if (i >= n) {
        None
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i));
        if al_truthy(&(xa_be_x64_blk_has_vol_p(insts, 0, xa_air_v_ninsts(insts)))) {
            true
        } else {
            xa_be_x64_fn_has_vol_p(blks, al_wrap((i + 1)), n)
        }
    }
}

/// Strip dead callee-saved `push`/`pop` pairs left behind after post-compact peephole optimization in call-free leaves.
pub fn xa_be_x64_strip_dead_push_pop(ir: Val) -> Val {
    let sc = xa_be_x64_dead_pp_scan(ir, 0, 0);
    if sc.is_none() {
        ir
    } else {
        let dead = (head(sc) & (tail(sc) ^ -1));
        if (dead == 0) {
            ir
        } else {
            xa_be_x64_dead_pp_drop(ir, dead, None)
        }
    }
}

/// Lower a fused 3-instruction 64-bit bit-test + `br` directly into x86-64 `bt r64, r64` + `jb`/`jae`.
pub fn xa_be_x64_lower_fused_bt_br(bid: Val, prev2: Val, prev1: Val, last_ins: Val, term: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let targs = xa_air_term_args(term);
    let cname = xa_air_v_op_arg1(head(targs));
    let tbref = xa_be_x64_bref_subst(cname, 1, nth(1, targs));
    let fbref = xa_be_x64_bref_subst(cname, 0, nth(2, targs));
    let data_map = al_at(ctx, 1);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let fr = al_at(ctx, 4);
    let info = xa_be_x64_bt_test_info(prev2, prev1, last_ins, al_at(ctx, 8), loc_map, vmap, fr);
    let cc = nth(0, info);
    let mop = nth(1, info);
    let iop = nth(2, info);
    let mg = nth(3, info);
    let ig = nth(4, info);
    let st1 = (if ((mg >= 0) && (ig >= 0)) { xa_be_x64_emit(vec![263, mg, ig], st) } else { (if (mg >= 0) { {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(iop, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![263, mg, 11], __th_2)
    } } else { {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(mop, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![263, 11, ig], __th_2)
    } }) });
    xa_be_x64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
}

/// Lower `(trap (sym user) arg...)`: 1-arg calls register-passing `rt_err_val(rdi=v)`, others stage argv for `rt_b_error`.
pub fn xa_be_x64_lower_term_trap_user(targs: Val, air_fn: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let argc = xa_list_len(targs);
    let nil_gc_p = if (argc > 0) {
        if al_truthy(&(xa_be_x64_fr_counted_p(fr))) {
            if al_truthy(&(xa_cmod_o2_p(nth(2, st)))) {
                if (xa_be_x64_fr_n_tot(fr) <= 50) {
                    {
                        let fblks = xa_air_fn_blocks(air_fn);
                        (!(al_truthy(&(xa_air_ra_blocks_have_handler_p(fblks, 0, xa_air_v_nblks(fblks))))))
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    if (argc == 1) {
        let st1 = xa_be_x64_load_op_gpr(head(targs), 7, loc_map, vmap, fr, true, data_map, st);
        let st2 = if al_truthy(&(nil_gc_p)) {
            xa_be_x64_emit_nil_gc_range(xa_list_len(xa_be_x64_fr_saved_roots(fr)), xa_be_x64_fr_n_tot(fr), st1)
        } else {
            st1
        };
        xa_be_x64_emit_trap_call("rt_err_val", fr, st2)
    } else {
        let st1 = xa_be_x64_stage_argv_loop(targs, 0, argc, fr, loc_map, vmap, data_map, st);
        let st2 = if al_truthy(&(nil_gc_p)) {
            xa_be_x64_emit_nil_gc_range(
                xa_list_len(xa_be_x64_fr_saved_roots(fr)),
                xa_be_x64_fr_stage_start(fr),
                st1
            )
        } else {
            st1
        };
        let __th_1 = st2;
        let __th_2 = xa_be_x64_emit(vec![4, 7, argc], __th_1);
        let __th_3 = xa_be_x64_emit(
            (if (argc == 0) { vec![4, 6, 0] } else { vec![14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)] }),
            __th_2
        );
        xa_be_x64_emit_trap_call("rt_b_error", fr, __th_3)
    }
}

/// Build static Alien string object IR `(align8; label lbl; quad-data hdr; quad-data n; ascii s; zero-bytes pad)` for JIT stubs.
// local
fn xa_be_x64_jit_boot_str_ir(lbl: Val, s: Val) -> Val {
    let n = s.len();
    let raw = (17 + n);
    let p8 = xa_align8_pad(raw);
    let hdr = (((raw + p8) * 256) + 16);
    xa_norm_insts(
        vec![
            vec![sym("align8")],
            vec![sym("label"), lbl],
            vec![sym("quad-data"), hdr],
            vec![sym("quad-data"), n],
            vec![sym("ascii"), s],
            vec![sym("zero-bytes"), (1 + p8)]
        ]
    )
}

/// Provide local fallback stubs for Wave S7 trap symbols missing from an older Stage-0 host's `rt_jit_symtab`.
/// Returns `(list top-n udata-n local-lbls ext-tbl)` untouched when the host already exports all needed traps.
pub fn xa_be_x64_jit_boot_trap_patch(top_n: Val, udata_n: Val, local_lbls: Val, need: Val, ext_tbl: Val, symalist: Val) -> Val {
    let m_val = (need.contains_key("rt_err_val") && (!ext_tbl.contains_key("rt_err_val")));
    let m_ma = (need.contains_key("rt_err_match_arity") && (!ext_tbl.contains_key("rt_err_match_arity")));
    let m_mf = (need.contains_key("rt_err_match_fail") && (!ext_tbl.contains_key("rt_err_match_fail")));
    if (!(al_truthy(&(m_val)) || al_truthy(&(m_ma)) || al_truthy(&(m_mf)))) {
        vec![top_n, udata_n, local_lbls, ext_tbl]
    } else {
        let ex_need = {
            let m0 = (if al_truthy(&(m_val)) { map_put(HashMap::new(), "rt_b_error", true) } else { HashMap::new() });
            if (al_truthy(&(m_ma)) || al_truthy(&(m_mf))) {
                map_put(m0, "rt_fatal_str", true)
            } else {
                m0
            }
        };
        let ext1 = xa_be_x64_jit_ext_need(symalist, ex_need, ext_tbl);
        let s_val = if al_truthy(&(m_val)) {
            vec![
                vec![0, "rt_err_val"],
                vec![18, 7],
                vec![1, 6, 4],
                vec![4, 7, 1],
                vec![9, "rt_b_error"],
                vec![75]
            ]
        } else {
            None
        };
        let s_ma = if al_truthy(&(m_ma)) {
            vec![vec![0, "rt_err_match_arity"], vec![15, 7, ".Ljb_ma"], vec![11, 7, 2], vec![7, "rt_fatal_str"]]
        } else {
            None
        };
        let s_mf = if al_truthy(&(m_mf)) {
            vec![vec![0, "rt_err_match_fail"], vec![15, 7, ".Ljb_mf"], vec![11, 7, 2], vec![7, "rt_fatal_str"]]
        } else {
            None
        };
        let d_ma = if al_truthy(&(m_ma)) {
            xa_be_x64_jit_boot_str_ir(".Ljb_ma", "Match error: corrupted ADT arity")
        } else {
            None
        };
        let d_mf = (if al_truthy(&(m_mf)) { xa_be_x64_jit_boot_str_ir(".Ljb_mf", "Match failure") } else { None });
        let t1 = (if al_truthy(&(m_val)) { cons(s_val, top_n) } else { top_n });
        let t2 = (if al_truthy(&(m_ma)) { cons(s_ma, t1) } else { t1 });
        let t3 = (if al_truthy(&(m_mf)) { cons(s_mf, t2) } else { t2 });
        let ud1 = xa_append_fast(udata_n, xa_append_fast(d_ma, d_mf));
        let ll1 = (if al_truthy(&(m_val)) { map_put(local_lbls, "rt_err_val", true) } else { local_lbls });
        let ll2 = if al_truthy(&(m_ma)) {
            map_put(map_put(ll1, "rt_err_match_arity", true), ".Ljb_ma", true)
        } else {
            ll1
        };
        let ll3 = if al_truthy(&(m_mf)) {
            map_put(map_put(ll2, "rt_err_match_fail", true), ".Ljb_mf", true)
        } else {
            ll2
        };
        vec![t3, ud1, ll3, ext1]
    }
}

/// Insert caller `flbl` onto reverse-edge lists of its tail-callees `cs`; return `(cons rev-m bad-p)` where `bad-p` is
/// true if any callee is already absent from `sv-m`.
// local
fn xa_be_x64_sv_add_rev(flbl: Val, cs: Val, sv_m: Val, rev_m: Val) -> Val {
    if cs.is_none() {
        cons(rev_m, None)
    } else {
        let c = head(cs);
        if (!sv_m.contains_key(c)) {
            cons(rev_m, true)
        } else {
            let prev = rev_m.get(c);
            xa_be_x64_sv_add_rev(flbl, tail(cs), sv_m, map_put(rev_m, c, cons(flbl, prev)))
        }
    }
}

/// Build reverse tail-call graph `rev-m` and initial disqualification worklist `q` in one O(V+E) pass over `deps`.
// local
fn xa_be_x64_sv_build_rev(deps: Val, sv_m: Val, rev_m: Val, q: Val) -> Val {
    if deps.is_none() {
        vec![sv_m, rev_m, q]
    } else {
        let ent = head(deps);
        let flbl = head(ent);
        if (!sv_m.contains_key(flbl)) {
            xa_be_x64_sv_build_rev(tail(deps), sv_m, rev_m, q)
        } else {
            let r = xa_be_x64_sv_add_rev(flbl, tail(ent), sv_m, rev_m);
            if al_truthy(&(tail(r))) {
                xa_be_x64_sv_build_rev(tail(deps), map_del(sv_m, flbl), head(r), cons(flbl, q))
            } else {
                xa_be_x64_sv_build_rev(tail(deps), sv_m, head(r), q)
            }
        }
    }
}

/// Enqueue all surviving callers `us` of a disqualified callee and remove them from `sv-m`.
// local
fn xa_be_x64_sv_wl_step(us: Val, sv_m: Val, q: Val) -> Val {
    if us.is_none() {
        cons(sv_m, q)
    } else {
        let u = head(us);
        if sv_m.contains_key(u) {
            xa_be_x64_sv_wl_step(tail(us), map_del(sv_m, u), cons(u, q))
        } else {
            xa_be_x64_sv_wl_step(tail(us), sv_m, q)
        }
    }
}

/// Propagate single-value disqualifications backwards over `rev-m` in strict O(V+E) time.
// local
fn xa_be_x64_sv_wl(q: Val, rev_m: Val, sv_m: Val) -> Val {
    if q.is_none() {
        sv_m
    } else {
        let bad = head(q);
        let us = rev_m.get(bad);
        if us.is_none() {
            xa_be_x64_sv_wl(tail(q), rev_m, sv_m)
        } else {
            let r = xa_be_x64_sv_wl_step(us, sv_m, tail(q));
            xa_be_x64_sv_wl(tail(r), rev_m, head(r))
        }
    }
}

/// O(V+E) greatest-fixpoint worklist driver for single-value tail-call analysis.
pub fn xa_be_x64_sv_worklist(deps: Val, sv_m: Val) -> Val {
    let br = xa_be_x64_sv_build_rev(deps, sv_m, HashMap::new(), None);
    xa_be_x64_sv_wl(nth(2, br), nth(1, br), nth(0, br))
}

/// True when direct call target `tgt` is guaranteed to return with `gs:[224] == 0`.
// local
fn xa_be_x64_mv_fwd_sv_p(tgt: Val, sv_m: Val) -> Val {
    if stringp(tgt) {
        al_or(
            xa_be_x64_peep_rt_sv_p(tgt),
            || ((!sv_m.is_none()) && ((!(al_eq(sv_m, true))) && sv_m.contains_key(tgt)))
        )
    } else {
        None
    }
}

/// Zero-alloc prescan for forward MV-known-zero elimination: rejects catch-enter `(71 208 _)` and TC-base loads
/// `(70 _ 0)`, and requires at least one `(150 224 0)` clear plus either an SV call or a second clear.
pub fn xa_be_x64_mv_fwd_prescan(xs: Val, sv_m: Val, nclr: Val, has_sv: Val) -> Val {
    if xs.is_none() {
        (if (nclr >= 1) { (if al_truthy(&(has_sv)) { has_sv } else { (nclr >= 2) }) } else { None })
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (((op == 71) && (nth(1, ins) == 208)) || ((op == 70) && (nth(2, ins) == 0))) {
            None
        } else if ((op == 150) && (nth(1, ins) == 224) && (nth(2, ins) == 0)) {
            xa_be_x64_mv_fwd_prescan(tail(xs), sv_m, al_wrap((nclr + 1)), has_sv)
        } else if ((op == 9) && (!al_truthy(&(has_sv))) && al_truthy(&(xa_be_x64_mv_fwd_sv_p(nth(1, ins), sv_m)))) {
            xa_be_x64_mv_fwd_prescan(tail(xs), sv_m, nclr, true)
        } else {
            xa_be_x64_mv_fwd_prescan(tail(xs), sv_m, nclr, has_sv)
        }
    }
}

/// Single-pass CFG split for forward MV-known-zero analysis: `(list rev-blks lbl-m bad-m)` with each block
/// `(list bid rev-insns succ-lbl ft-p)`. Non-local labels, `ref0` jump-table labels, and address-taken labels enter `bad-m`.
// local
fn xa_be_x64_mv_fwd_split(xs: Val, bid: Val, cur_rev: Val, nonlbl: Val, lbl_m: Val, bad_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        let acc1 = (if cur_rev.is_none() { acc } else { cons(vec![bid, cur_rev, None, None], acc) });
        vec![acc1, lbl_m, bad_m]
    } else {
        let ins = head(xs);
        let r1 = tail(xs);
        let op = head(ins);
        match op {
            0 => {
                let l = nth(1, ins);
                let bm1 = (if al_truthy(&(xa_be_x64_peep_local_lbl_p(l))) { bad_m } else { map_put(bad_m, l, true) });
                if al_truthy(&(nonlbl)) {
                    let nbid = al_wrap((bid + 1));
                    xa_be_x64_mv_fwd_split(r1, nbid, vec![ins], None, map_put(lbl_m, l, nbid), bm1, cons(vec![bid, cur_rev, None, true], acc))
                } else {
                    xa_be_x64_mv_fwd_split(r1, bid, cons(ins, cur_rev), None, map_put(lbl_m, l, bid), bm1, acc)
                }
            }
            7 | 8 => {
                xa_be_x64_mv_fwd_split(r1, al_wrap((bid + 1)), None, None, lbl_m, bad_m, cons(vec![bid, cons(ins, cur_rev), nth(1, ins), None], acc))
            }
            5 | 6 => {
                xa_be_x64_mv_fwd_split(r1, al_wrap((bid + 1)), None, None, lbl_m, bad_m, cons(vec![bid, cons(ins, cur_rev), nth(2, ins), true], acc))
            }
            21 | 60 => {
                xa_be_x64_mv_fwd_split(r1, al_wrap((bid + 1)), None, None, lbl_m, bad_m, cons(vec![bid, cons(ins, cur_rev), None, None], acc))
            }
            15 | 16 | 180 => {
                xa_be_x64_mv_fwd_split(r1, bid, cons(ins, cur_rev), true, lbl_m, map_put(bad_m, nth(2, ins), true), acc)
            }
            17 | 47 => {
                xa_be_x64_mv_fwd_split(r1, bid, cons(ins, cur_rev), true, lbl_m, map_put(bad_m, nth(1, ins), true), acc)
            }
            9 => {
                let tgt = nth(1, ins);
                let bm1 = (if al_truthy(&(xa_be_x64_peep_local_lbl_p(tgt))) { map_put(bad_m, tgt, true) } else { bad_m });
                xa_be_x64_mv_fwd_split(r1, bid, cons(ins, cur_rev), true, lbl_m, bm1, acc)
            }
            _ => {
                xa_be_x64_mv_fwd_split(r1, bid, cons(ins, cur_rev), true, lbl_m, bad_m, acc)
            }
        }
    }
}

/// Summarize one reversed block's forward effect on `gs:[224]`: `(list bad-lbl-p eff has-clr)` where `eff` is
/// `2` (always zero at exit), `0` (unknown/clobbered at exit), or `1` (identity: preserves entry `mv-zero`).
// local
fn xa_be_x64_mv_fwd_rev_sum(rins: Val, bad_m: Val, sv_m: Val, eff: Val, has_clr: Val) -> Val {
    if rins.is_none() {
        vec![None, eff, has_clr]
    } else {
        let ins = head(rins);
        let op = head(ins);
        if (op == 0) {
            if bad_m.contains_key(nth(1, ins)) {
                vec![true, eff, has_clr]
            } else {
                xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, eff, has_clr)
            }
        } else if ((op == 150) && (nth(1, ins) == 224)) {
            let is0 = (nth(2, ins) == 0);
            xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, (if (eff == 1) { (if al_truthy(&(is0)) { 2 } else { 0 }) } else { eff }), (if al_truthy(&(has_clr)) { has_clr } else { is0 }))
        } else if (!(eff == 1)) {
            xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, eff, has_clr)
        } else if ((op == 71) && (nth(1, ins) == 224)) {
            xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, 0, has_clr)
        } else if (op == 9) {
            xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, (if al_truthy(&(xa_be_x64_mv_fwd_sv_p(nth(1, ins), sv_m))) { 2 } else { 0 }), has_clr)
        } else if ((op == 59) || (op == 53) || (op == 54) || (op == 178)) {
            xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, 0, has_clr)
        } else {
            xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, eff, has_clr)
        }
    }
}

/// Populate dense `eff-v`, `in-v`, `has-pred-v` (length `nb + 1`, slot `nb` is a discard sink), `succs-acc`
/// (ascending because `cur` is descending `nb-1..0`), and `clr-m` in one pass over `rev-blks`, then hand
/// ownership of `in-v` directly to the O(B+E) downward worklist solver.
// local
// !unique: eff_v: !i64-vec, in_v: !i64-vec, hp_v: !i64-vec
fn xa_be_x64_mv_fwd_prep(cur: Val, rev_blks: Val, nb: Val, lbl_m: Val, bad_m: Val, sv_m: Val, eff_v: Vec<i64>, in_v: Vec<i64>, hp_v: Vec<i64>, succs_acc: Val, clr_m: Val) -> Val {
    if cur.is_none() {
        xa_be_x64_mv_fwd_seed(0, nb, rev_blks, eff_v, in_v, hp_v, xa_air_list_to_vec(succs_acc), clr_m, sv_m, None)
    } else {
        let blk = head(cur);
        let bid = nth(0, blk);
        let rins = nth(1, blk);
        let slbl = nth(2, blk);
        let ft_p = nth(3, blk);
        let sum_2 = xa_be_x64_mv_fwd_rev_sum(rins, bad_m, sv_m, 1, None);
        let eff = nth(1, sum_2);
        let in0 = (if ((bid == 0) || al_truthy(&(nth(0, sum_2)))) { 0 } else { 1 });
        let cm1 = (if al_truthy(&(nth(2, sum_2))) { map_put(clr_m, bid, true) } else { clr_m });
        let ft_bid = (if (al_truthy(&(ft_p)) && (al_wrap((bid + 1)) < nb)) { al_wrap((bid + 1)) } else { -1 });
        let tb0 = (if slbl.is_none() { None } else { lbl_m.get(slbl) });
        let tbid = (if tb0.is_none() { -1 } else { tb0 });
        let s0 = (if (ft_bid >= 0) { vec![ft_bid] } else { None });
        let s1 = (if ((tbid >= 0) && (!(tbid == ft_bid))) { cons(tbid, s0) } else { s0 });
        xa_be_x64_mv_fwd_prep(tail(cur), rev_blks, nb, lbl_m, bad_m, sv_m, i64_vec_set(eff_v, bid, eff), i64_vec_set(in_v, bid, in0), i64_vec_set(
            i64_vec_set(hp_v, (if (ft_bid >= 0) { ft_bid } else { nb }), 1),
            (if (tbid >= 0) { tbid } else { nb }),
            1
        ), cons(s1, succs_acc), cm1)
    }
}

/// Seed initial O(B+E) downward worklist with every block whose initial `out[bid] == 0`, forcing `in[bid] = 0`
/// on predecessorless blocks, then run the worklist and emit.
// local
// !unique: in_v: !i64-vec
fn xa_be_x64_mv_fwd_seed(i: Val, nb: Val, rev_blks: Val, eff_v: Val, in_v: Vec<i64>, hp_v: Val, succs_v: Val, clr_m: Val, sv_m: Val, wl: Val) -> Val {
    if (i >= nb) {
        let in_fin = xa_be_x64_mv_fwd_wl(wl, eff_v, in_v, succs_v);
        xa_be_x64_mv_fwd_emit(rev_blks, in_fin, clr_m, sv_m, None, None)
    } else {
        let in0 = (if (al_vec_ref(hp_v, i) == 0) { 0 } else { al_vec_ref(in_v, i) });
        let eff = al_vec_ref(eff_v, i);
        let out0 = ((eff == 0) || ((eff == 1) && (in0 == 0)));
        xa_be_x64_mv_fwd_seed(al_wrap((i + 1)), nb, rev_blks, eff_v, i64_vec_set(in_v, i, in0), hp_v, succs_v, clr_m, sv_m, (if al_truthy(&(out0)) { cons(i, wl) } else { wl }))
    }
}

/// Strict O(B+E) monotone downward worklist computing exact GFP `in-v[bid] == 1` iff `gs:[224] == 0` on every path to `bid`.
// local
// !unique: in_v: !i64-vec
fn xa_be_x64_mv_fwd_wl(wl: Val, eff_v: Val, in_v: Vec<i64>, succs_v: Val) -> Val {
    if wl.is_none() {
        in_v
    } else {
        xa_be_x64_mv_fwd_prop(al_vec_ref(succs_v, head(wl)), tail(wl), eff_v, in_v, succs_v)
    }
}

/// Propagate `out[u] == 0` along edges `(u -> v)` in `succs`, tail-continuing into `xa-be-x64-mv-fwd-wl`.
// local
// !unique: in_v: !i64-vec
fn xa_be_x64_mv_fwd_prop(succs: Val, wl: Val, eff_v: Val, in_v: Vec<i64>, succs_v: Val) -> Val {
    if succs.is_none() {
        xa_be_x64_mv_fwd_wl(wl, eff_v, in_v, succs_v)
    } else {
        let v = head(succs);
        if (al_vec_ref(in_v, v) == 0) {
            xa_be_x64_mv_fwd_prop(tail(succs), wl, eff_v, in_v, succs_v)
        } else {
            xa_be_x64_mv_fwd_prop(tail(succs), (if (al_vec_ref(eff_v, v) == 1) { cons(v, wl) } else { wl }), eff_v, i64_vec_set(in_v, v, 0), succs_v)
        }
    }
}

/// Forward rewrite of one block's forward instructions dropping redundant `(150 224 0)` when `mv` is already true;
/// returns `(cons chg rev-insns)`.
// local
fn xa_be_x64_mv_fwd_rw_blk(insns: Val, mv: Val, sv_m: Val, chg: Val, acc: Val) -> Val {
    if insns.is_none() {
        cons(chg, acc)
    } else {
        let ins = head(insns);
        let op = head(ins);
        if ((op == 150) && (nth(1, ins) == 224)) {
            if (nth(2, ins) == 0) {
                if al_truthy(&(mv)) {
                    xa_be_x64_mv_fwd_rw_blk(tail(insns), true, sv_m, true, acc)
                } else {
                    xa_be_x64_mv_fwd_rw_blk(tail(insns), true, sv_m, chg, cons(ins, acc))
                }
            } else {
                xa_be_x64_mv_fwd_rw_blk(tail(insns), None, sv_m, chg, cons(ins, acc))
            }
        } else if ((op == 71) && (nth(1, ins) == 224)) {
            xa_be_x64_mv_fwd_rw_blk(tail(insns), None, sv_m, chg, cons(ins, acc))
        } else if (op == 9) {
            xa_be_x64_mv_fwd_rw_blk(tail(insns), xa_be_x64_mv_fwd_sv_p(nth(1, ins), sv_m), sv_m, chg, cons(ins, acc))
        } else if ((op == 59) || (op == 53) || (op == 54) || (op == 178)) {
            xa_be_x64_mv_fwd_rw_blk(tail(insns), None, sv_m, chg, cons(ins, acc))
        } else {
            xa_be_x64_mv_fwd_rw_blk(tail(insns), mv, sv_m, chg, cons(ins, acc))
        }
    }
}

/// Rewrite all blocks in `rev-blks` directly onto forward accumulator `out`, returning `(cons chg out)`.
// local
fn xa_be_x64_mv_fwd_emit(rev_blks: Val, in_v: Val, clr_m: Val, sv_m: Val, chg: Val, out: Val) -> Val {
    if rev_blks.is_none() {
        cons(chg, out)
    } else {
        let blk = head(rev_blks);
        let bid = nth(0, blk);
        let rins = nth(1, blk);
        if (!clr_m.contains_key(bid)) {
            xa_be_x64_mv_fwd_emit(tail(rev_blks), in_v, clr_m, sv_m, chg, xa_rev_prepend(rins, out))
        } else {
            let rw = xa_be_x64_mv_fwd_rw_blk(reverse(rins), (!(al_vec_ref(in_v, bid) == 0)), sv_m, None, None);
            xa_be_x64_mv_fwd_emit(tail(rev_blks), in_v, clr_m, sv_m, (if al_truthy(&(chg)) { chg } else { head(rw) }), xa_rev_prepend(tail(rw), out))
        }
    }
}

/// Core O(B+E) forward MV-known-zero elimination driver (returns `ir` eq if no clear was dropped).
pub fn xa_be_x64_mv_fwd_run(ir: Val, ref0: Val, sv_m: Val) -> Val {
    let sp = xa_be_x64_mv_fwd_split(ir, 0, None, None, HashMap::new(), ref0, None);
    let rev_blks = nth(0, sp);
    let lbl_m = nth(1, sp);
    let bad_m = nth(2, sp);
    if rev_blks.is_none() {
        ir
    } else {
        let nb = al_wrap((nth(0, head(rev_blks)) + 1));
        let em = xa_be_x64_mv_fwd_prep(rev_blks, rev_blks, nb, lbl_m, bad_m, sv_m, vec![1; (nb) as usize], vec![1; (nb) as usize], vec![0; (al_wrap((nb + 1))) as usize], None, HashMap::new());
        if al_truthy(&(head(em))) {
            tail(em)
        } else {
            ir
        }
    }
}

/// True when `ins` is a pure x86-64 frame-teardown/callee-saved-restore instruction safe to commute before `(150 224 0)`.
// local
fn xa_be_x64_mvclr_epi_ins_p(ins: Val, tc_r15_p: Val) -> Val {
    let op = head(ins);
    match op {
        1 => {
            ((nth(1, ins) == 4) && (nth(2, ins) == 5))
        }
        11 => {
            (nth(1, ins) == 4)
        }
        19 => {
            let r = nth(1, ins);
            ((!(r == 4)) && (!(al_truthy(&(tc_r15_p)) && (r == 15))))
        }
        2 => {
            let r = nth(1, ins);
            (
                (nth(2, ins) == 5) &&
                (
                    ((r == 3) || ((r == 5) || ((r == 12) || ((r == 13) || ((r == 14) || (r == 15)))))) &&
                    (!(al_truthy(&(tc_r15_p)) && (r == 15)))
                )
            )
        }
        106 | 114 => {
            (nth(2, ins) == 5)
        }
        _ => {
            None
        }
    }
}

/// Match `[0..12 pure epilogue insns]; (21)` right after `(150 224 0)`, returning `(cons epi-rev rest-after-ret)` or nil.
// local
fn xa_be_x64_mvclr_match_tail(xs: Val, tc_r15_p: Val, k: Val, acc: Val) -> Val {
    if (xs.is_none() || (k > 12)) {
        None
    } else if (head(xs) == vec![21]) {
        cons(acc, tail(xs))
    } else if al_truthy(&(xa_be_x64_mvclr_epi_ins_p(head(xs), tc_r15_p))) {
        xa_be_x64_mvclr_match_tail(tail(xs), tc_r15_p, al_wrap((k + 1)), cons(head(xs), acc))
    } else {
        None
    }
}

/// Fold `(150 224 0); [epilogue]; (21)` -> `[epilogue]; (7 "__xa_x64_mvclr_ret")` in one IR list; returns `(cons cnt ir2)`.
// local
fn xa_be_x64_mvclr_fold_ir(xs: Val, tc_r15_p: Val, cnt: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(cnt, (if (cnt > 0) { reverse(acc) } else { None }))
    } else {
        let ins = head(xs);
        let r1 = tail(xs);
        if (ins == vec![150, 224, 0]) {
            let mt = xa_be_x64_mvclr_match_tail(r1, tc_r15_p, 0, None);
            if mt.is_none() {
                xa_be_x64_mvclr_fold_ir(r1, tc_r15_p, cnt, cons(ins, acc))
            } else {
                xa_be_x64_mvclr_fold_ir(tail(mt), tc_r15_p, al_wrap((cnt + 1)), cons(vec![7, "__xa_x64_mvclr_ret"], xa_append_fast(head(mt), acc)))
            }
        } else {
            xa_be_x64_mvclr_fold_ir(r1, tc_r15_p, cnt, cons(ins, acc))
        }
    }
}

/// Fold `(150 224 0); [epilogue]; (21)` across non-ISR `irs`, returning `(cons total-cnt new-irs)`.
// local
fn xa_be_x64_mvclr_fold_irs(irs: Val, skip_m: Val, tc_r15_p: Val, tot: Val, acc: Val) -> Val {
    if irs.is_none() {
        cons(tot, reverse(acc))
    } else {
        let ir = head(irs);
        let lbl = if (pairp(ir) && (head(head(ir)) == 0) && stringp(nth(1, head(ir)))) {
            nth(1, head(ir))
        } else {
            ""
        };
        if ((!skip_m.is_none()) && skip_m.contains_key(lbl)) {
            xa_be_x64_mvclr_fold_irs(tail(irs), skip_m, tc_r15_p, tot, cons(ir, acc))
        } else {
            let r = xa_be_x64_mvclr_fold_ir(ir, tc_r15_p, 0, None);
            xa_be_x64_mvclr_fold_irs(tail(irs), skip_m, tc_r15_p, al_wrap((tot + head(r))), cons((if tail(r).is_none() { ir } else { tail(r) }), acc))
        }
    }
}

/// Under `-Os --lib` (non-`-g`), fold remaining `movq $0, %gs:0xe0; [epilogue]; ret` tails across `(rt-irs, u-irs)`
/// into `jmp __xa_x64_mvclr_ret` when `>= 2` sites qualify; returns `(list rt-irs2 u-irs2 stub-ir)`.
pub fn xa_be_x64_outline_mvclr_ret_skip(rt_irs: Val, u_irs: Val, skip_m: Val, tc_r15_p: Val) -> Val {
    let r1 = xa_be_x64_mvclr_fold_irs(rt_irs, skip_m, tc_r15_p, 0, None);
    let r2 = xa_be_x64_mvclr_fold_irs(u_irs, skip_m, tc_r15_p, head(r1), None);
    if (head(r2) < 2) {
        vec![rt_irs, u_irs, None]
    } else {
        vec![tail(r1), tail(r2), vec![vec![0, "__xa_x64_mvclr_ret"], vec![150, 224, 0], vec![21]]]
    }
}

/// Collect label map of x86-64 `"isr"` functions so `-Os --lib` tail-outlining never rewrites ISR exits.
pub fn xa_be_x64_isr_lbls(funcs: Val, fn_lbl_map: Val, m: Val) -> Val {
    if funcs.is_none() {
        m
    } else {
        let fn_ = head(funcs);
        xa_be_x64_isr_lbls(tail(funcs), fn_lbl_map, if al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "isr"))) {
            map_put(m, xa_be_x64_fn_lbl(xa_air_fn_name(fn_), fn_lbl_map), true)
        } else {
            m
        })
    }
}

/// Emit VEX lane-loader for `rt_r4_macc_u8_hw` AVX2 path: loads 16 u8s from `[r11]` with stride `r10` into `xmm2`,
/// using masks in `xmm6` (even), `xmm7` (dup-even), `xmm8` (stride-4), `xmm11..13` (stride-3), clobbering `rax, xmm3..5`.
// local
fn xa_r4x_macc_load_avx(acc: Val) -> Val {
    let a0 = xa_asm(
        acc,
        cmp_ri(10, 1),
        jcc("e", 11),
        cmp_ri(10, -4),
        jcc("e", 12),
        cmp_ri(10, -2),
        jcc("e", 13),
        cmp_ri(10, 0),
        jcc("e", 14),
        cmp_ri(10, 2),
        jcc("e", 15),
        cmp_ri(10, 4),
        jcc("e", 16),
        jmp(17)
    );
    let a1 = xa_asm(xa_r4x_vxmm_mem(xa_asm(a0, label(11)), None, 2, 11, 0), add_ri(11, 16), jmp(18));
    let a2 = xa_asm(
        xa_r4x_vex(xa_r4x_vxmm_mem(xa_asm(a1, label(12)), None, 2, 11, 0), 2, 0, 0, 2, 0, 2, 7, -1),
        add_ri(11, 16),
        jmp(18)
    );
    let a3 = xa_asm(
        xa_r4x_vex(xa_r4x_vmovq_xm(xa_asm(a2, label(13)), 2, 11), 1, 0, 0, 2, 96, 2, 2, -1),
        add_ri(11, 8),
        jmp(18)
    );
    let a4 = xa_asm(
        xa_r4x_vex(
            xa_r4x_vmovq_xr(xa_asm(a3, label(14), movzx_rm8(0, 11, 0)), 2, 0),
            2,
            0,
            0,
            0,
            120,
            2,
            2,
            -1
        ),
        jmp(18)
    );
    let a5 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_asm(a4, label(15)), None, 2, 11, 0), None, 3, 11, 16),
            2,
            0,
            0,
            2,
            0,
            2,
            6,
            -1
        ),
        2,
        0,
        0,
        3,
        0,
        3,
        6,
        -1
    );
    let a6 = xa_asm(xa_r4x_vex(a5, 1, 0, 0, 2, 108, 2, 3, -1), add_ri(11, 32), jmp(18));
    let a7 = xa_r4x_vxmm_mem(
        xa_r4x_vxmm_mem(
            xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_asm(a6, label(16)), None, 2, 11, 0), None, 3, 11, 16),
            None,
            4,
            11,
            32
        ),
        None,
        5,
        11,
        48
    );
    let a8 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(a7, 2, 0, 0, 2, 0, 2, 8, -1), 2, 0, 0, 3, 0, 3, 8, -1),
            2,
            0,
            0,
            4,
            0,
            4,
            8,
            -1
        ),
        2,
        0,
        0,
        5,
        0,
        5,
        8,
        -1
    );
    let a9 = xa_asm(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(a8, 1, 0, 0, 2, 98, 2, 3, -1), 1, 0, 0, 4, 98, 4, 5, -1),
            1,
            0,
            0,
            2,
            108,
            2,
            4,
            -1
        ),
        add_ri(11, 64),
        jmp(18)
    );
    let aa = xa_r4x_vxmm_mem(
        xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_asm(a9, label(17)), None, 2, 11, 0), None, 3, 11, 16),
        None,
        4,
        11,
        32
    );
    let ab = xa_r4x_vex(
        xa_r4x_vex(xa_r4x_vex(aa, 2, 0, 0, 2, 0, 2, 11, -1), 2, 0, 0, 3, 0, 3, 12, -1),
        2,
        0,
        0,
        4,
        0,
        4,
        13,
        -1
    );
    xa_asm(
        xa_r4x_vex(xa_r4x_vex(ab, 1, 0, 0, 2, 235, 2, 3, -1), 1, 0, 0, 2, 235, 2, 4, -1),
        add_ri(11, 48),
        label(18)
    )
}

/// Emit one contiguous stride-1 lane accumulation for `rt_r4_macc_u8_hw` AVX2 fast path (16 u8s from [preg] * cymm).
// local
fn xa_r4x_macc_st1_lane(acc: Val, preg: Val, cymm: Val) -> Val {
    let a0 = xa_asm(xa_r4x_vxmm_mem(acc, None, 2, preg, 0), add_ri(preg, 16));
    let a1 = xa_r4x_vex(
        xa_r4x_vex(xa_r4x_vex(a0, 2, 0, 1, 0, 49, 3, 2, -1), 2, 0, 1, 3, 64, 3, cymm, -1),
        1,
        0,
        1,
        0,
        254,
        0,
        3,
        -1
    );
    xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(a1, 1, 0, 0, 4, 115, 3, 2, 8), 2, 0, 1, 0, 49, 4, 4, -1),
            2,
            0,
            1,
            4,
            64,
            4,
            cymm,
            -1
        ),
        1,
        0,
        1,
        1,
        254,
        1,
        4,
        -1
    )
}

/// Emit register-resident all-stride-1 AVX2 fast path for `rt_r4_macc_u8_hw` (nl in 2..4, zero stack/branch loop).
// local
fn xa_r4x_macc_avx_st1(acc: Val) -> Val {
    let a0 = xa_asm(
        acc,
        mov_rm(3, 2, 0),
        cmp_ri(3, 2),
        jcc("b", 34),
        cmp_ri(3, 4),
        jcc("a", 34),
        mov_rm(0, 2, 48),
        cmp_ri(0, 1),
        jcc("ne", 34),
        mov_rm(0, 2, 56),
        cmp_ri(0, 1),
        jcc("ne", 34),
        cmp_ri(3, 3),
        jcc("b", 35),
        mov_rm(0, 2, 64),
        cmp_ri(0, 1),
        jcc("ne", 34),
        cmp_ri(3, 4),
        jcc("b", 35),
        mov_rm(0, 2, 72),
        cmp_ri(0, 1),
        jcc("ne", 34),
        label(35),
        mov_rm(8, 6, 0),
        mov_rm(9, 6, 8)
    );
    let a1 = xa_r4x_vex(xa_r4x_vmovq_xr(xa_asm(a0, mov_rm(0, 2, 16)), 11, 0), 2, 0, 1, 0, 88, 11, 11, -1);
    let a2 = xa_r4x_vex(xa_r4x_vmovq_xr(xa_asm(a1, mov_rm(0, 2, 24)), 12, 0), 2, 0, 1, 0, 88, 12, 12, -1);
    let a3 = xa_r4x_vex(
        xa_r4x_vmovq_xr(xa_asm(a2, cmp_ri(3, 3), jcc("b", 31), mov_rm(10, 6, 16), mov_rm(0, 2, 32)), 13, 0),
        2,
        0,
        1,
        0,
        88,
        13,
        13,
        -1
    );
    let a4 = xa_r4x_vex(
        xa_r4x_vmovq_xr(xa_asm(a3, cmp_ri(3, 4), jcc("b", 31), mov_rm(11, 6, 24), mov_rm(0, 2, 40)), 14, 0),
        2,
        0,
        1,
        0,
        88,
        14,
        14,
        -1
    );
    let a5 = xa_r4x_vex(xa_r4x_vex(xa_asm(a4, label(31)), 1, 0, 1, 0, 111, 0, 9, -1), 1, 0, 1, 0, 111, 1, 9, -1);
    let a6 = xa_r4x_macc_st1_lane(xa_r4x_macc_st1_lane(a5, 8, 11), 9, 12);
    let a7 = xa_r4x_macc_st1_lane(xa_asm(a6, cmp_ri(3, 2), jcc("e", 33)), 10, 13);
    let a8 = xa_r4x_macc_st1_lane(xa_asm(a7, cmp_ri(3, 3), jcc("e", 33)), 11, 14);
    let a9 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(
                xa_r4x_vex(
                    xa_r4x_vex(
                        xa_r4x_vex(xa_asm(a8, label(33)), 1, 0, 1, 0, 226, 0, 10, -1),
                        1,
                        0,
                        1,
                        1,
                        226,
                        1,
                        10,
                        -1
                    ),
                    1,
                    0,
                    1,
                    0,
                    107,
                    0,
                    1,
                    -1
                ),
                3,
                1,
                1,
                0,
                0,
                0,
                0,
                216
            ),
            1,
            0,
            1,
            0,
            103,
            0,
            0,
            -1
        ),
        3,
        1,
        1,
        0,
        0,
        0,
        0,
        216
    );
    xa_asm(
        xa_r4x_vxmm_mem(a9, true, 0, 7, 0),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 31),
        vzeroupper(),
        jmp(29),
        label(34)
    )
}

/// Emit 16-pixel AVX2 `vpshufb` + `vpmaddwd` + shift/pack/store body for packed RGB24/RGBA (`ymm2`=px0..7, `ymm3`=px8..15).
// local
fn xa_r4x_macc_rgb_avx_step(acc: Val, mrg0: Val, mb0: Val, mrg1: Val, mb1: Val) -> Val {
    let a0 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(acc, 2, 0, 1, 2, 0, 0, mrg0, -1), 2, 0, 1, 2, 0, 2, mb0, -1),
            2,
            0,
            1,
            3,
            0,
            1,
            mrg1,
            -1
        ),
        2,
        0,
        1,
        3,
        0,
        3,
        mb1,
        -1
    );
    let a1 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(a0, 1, 0, 1, 0, 245, 0, 6, -1), 1, 0, 1, 2, 245, 2, 7, -1),
            1,
            0,
            1,
            1,
            245,
            1,
            6,
            -1
        ),
        1,
        0,
        1,
        3,
        245,
        3,
        7,
        -1
    );
    let a2 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(a1, 1, 0, 1, 0, 254, 0, 2, -1), 1, 0, 1, 1, 254, 1, 3, -1),
            1,
            0,
            1,
            0,
            254,
            0,
            9,
            -1
        ),
        1,
        0,
        1,
        1,
        254,
        1,
        9,
        -1
    );
    let a3 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(
                xa_r4x_vex(
                    xa_r4x_vex(xa_r4x_vex(a2, 1, 0, 1, 0, 226, 0, 10, -1), 1, 0, 1, 1, 226, 1, 10, -1),
                    1,
                    0,
                    1,
                    0,
                    107,
                    0,
                    1,
                    -1
                ),
                3,
                1,
                1,
                0,
                0,
                0,
                0,
                216
            ),
            1,
            0,
            1,
            0,
            103,
            0,
            0,
            -1
        ),
        3,
        1,
        1,
        0,
        0,
        0,
        0,
        216
    );
    xa_r4x_vxmm_mem(a3, true, 0, 7, 0)
}

/// Emit shared packed RGB24/BGR24 (st==3) & RGBA/BGRA (st==4) narrow-coeff header check (|c_k| <= 32767);
/// leaves base in r8, stride in r10, packed `(c0 | c1<<16)` in r0, `c2&65535` in r11; else jumps to `lfb`.
// local
fn xa_r4x_macc_rgb_hdr(acc: Val, l0: Val, l1: Val, l2: Val, lfb: Val) -> Val {
    xa_asm(
        acc,
        mov_rm(3, 2, 0),
        cmp_ri(3, 3),
        jcc("ne", lfb),
        mov_rm(10, 2, 48),
        mov_rm(0, 2, 56),
        cmp_rr(10, 0),
        jcc("ne", lfb),
        mov_rm(0, 2, 64),
        cmp_rr(10, 0),
        jcc("ne", lfb),
        cmp_ri(10, 3),
        jcc("e", l0),
        cmp_ri(10, 4),
        jcc("ne", lfb),
        label(l0),
        mov_rm(8, 6, 0),
        mov_rm(9, 6, 8),
        mov_rm(11, 6, 16),
        mov_rr(0, 8),
        add_ri(0, 1),
        cmp_rr(9, 0),
        jcc("ne", l1),
        add_ri(0, 1),
        cmp_rr(11, 0),
        jcc("ne", lfb),
        mov_rm(3, 2, 16),
        mov_rm(0, 2, 24),
        mov_rm(11, 2, 32),
        jmp(l2),
        label(l1),
        mov_rr(0, 11),
        add_ri(0, 1),
        cmp_rr(9, 0),
        jcc("ne", lfb),
        add_ri(0, 1),
        cmp_rr(8, 0),
        jcc("ne", lfb),
        mov_rr(8, 11),
        mov_rm(3, 2, 32),
        mov_rm(0, 2, 24),
        mov_rm(11, 2, 16),
        label(l2),
        mov_rr(9, 3),
        add_ri(9, 32767),
        cmp_ri(9, 65534),
        jcc("a", lfb),
        mov_rr(9, 0),
        add_ri(9, 32767),
        cmp_ri(9, 65534),
        jcc("a", lfb),
        mov_rr(9, 11),
        add_ri(9, 32767),
        cmp_ri(9, 65534),
        jcc("a", lfb),
        and_ri(0, 65535),
        shl_ri(0, 16),
        and_ri(3, 65535),
        add_rr(0, 3),
        and_ri(11, 65535)
    )
}

/// Store RGB24 (st==3, 64 B) or RGBA (st==4, 32 B) deinterleave `pshufb` masks onto `[rsp+0..]`.
// local
fn xa_r4x_macc_rgb_masks(acc: Val, st4_p: Val) -> Val {
    if al_truthy(&(st4_p)) {
        xa_r4x_st32s(
            xa_r4x_st32s(acc, 0, 0, vec![-2147385344, -2147123196, -2146861048, -2146598900]),
            0,
            16,
            vec![-2139062270, -2139062266, -2139062262, -2139062258]
        )
    } else {
        xa_r4x_st32s(
            xa_r4x_st32s(
                xa_r4x_st32s(
                    xa_r4x_st32s(acc, 0, 0, vec![-2147385344, -2147188733, -2146992122, -2146795511]),
                    0,
                    16,
                    vec![-2139062270, -2139062267, -2139062264, -2139062261]
                ),
                0,
                32,
                vec![-2147123196, -2146926585, -2146729974, -2146533363]
            ),
            0,
            48,
            vec![-2139062266, -2139062263, -2139062260, -2139062257]
        )
    }
}

/// Emit single-pass packed RGB24 (st==3) & RGBA (st==4) 3-lane narrow-coeff AVX2 fast path (16 px/iter via vpmaddwd).
// local
fn xa_r4x_macc_avx_rgb(acc: Val) -> Val {
    let a0 = xa_r4x_macc_rgb_hdr(acc, 40, 47, 41, 59);
    let a1 = xa_r4x_vex(
        xa_r4x_vmovq_xr(xa_r4x_vex(xa_r4x_vmovq_xr(a0, 6, 0), 2, 0, 1, 0, 88, 6, 6, -1), 7, 11),
        2,
        0,
        1,
        0,
        88,
        7,
        7,
        -1
    );
    let a2 = xa_r4x_macc_rgb_masks(xa_asm(a1, cmp_ri(10, 4), jcc("e", 44)), None);
    let a3 = xa_r4x_vxmm_mem(
        xa_r4x_vxmm_mem(
            xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(a2, None, 11, 4, 0), None, 12, 4, 16),
            None,
            13,
            4,
            32
        ),
        None,
        14,
        4,
        48
    );
    let a4 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(a3, 3, 0, 1, 11, 56, 11, 11, 1), 3, 0, 1, 12, 56, 12, 12, 1),
            3,
            0,
            1,
            11,
            56,
            13,
            13,
            1
        ),
        3,
        0,
        1,
        12,
        56,
        14,
        14,
        1
    );
    let a5 = xa_r4x_vex(
        xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_asm(a4, label(42)), None, 2, 8, 0), None, 4, 8, 12),
        3,
        0,
        1,
        2,
        56,
        2,
        4,
        1
    );
    let a6 = xa_r4x_vex(
        xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(a5, None, 3, 8, 24), None, 5, 8, 32),
        3,
        0,
        1,
        3,
        56,
        3,
        5,
        1
    );
    let a7 = xa_r4x_macc_rgb_masks(xa_asm(
        xa_r4x_macc_rgb_avx_step(a6, 11, 12, 13, 14),
        add_ri(8, 48),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 42),
        vzeroupper(),
        jmp(29),
        label(44)
    ), true);
    let a8 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(a7, None, 11, 4, 0), None, 12, 4, 16),
            3,
            0,
            1,
            11,
            56,
            11,
            11,
            1
        ),
        3,
        0,
        1,
        12,
        56,
        12,
        12,
        1
    );
    let a9 = xa_r4x_macc_rgb_avx_step(xa_asm(a8, label(45), vmovdqu_ym(2, 8, 0), vmovdqu_ym(3, 8, 32)), 11, 12, 11, 12);
    xa_asm(
        a9,
        add_ri(8, 64),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 45),
        vzeroupper(),
        jmp(29),
        label(59)
    )
}

/// Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0` AVX2 body (mode==2).
// local
fn xa_r4x_macc_avx_body(acc: Val) -> Val {
    let a3 = xa_r4x_vmovq_xr(
        xa_asm(
            xa_r4x_vex(xa_r4x_vmovq_xr(xa_asm(acc, mov_rm(0, 2, 80)), 9, 0), 2, 0, 1, 0, 88, 9, 9, -1),
            mov_rm(0, 2, 88)
        ),
        10,
        0
    );
    let as_ = xa_r4x_macc_avx_rgb(xa_r4x_macc_avx_st1(a3));
    let a0 = xa_r4x_st32s(
        xa_r4x_st32s(
            xa_r4x_st32s(
                xa_r4x_st32s(
                    xa_r4x_st32s(
                        xa_r4x_st32s(as_, 0, 0, vec![100925952, 235670024, -2139062144, -2139062144]),
                        0,
                        16,
                        vec![33685504, 101057540, 168429576, 235801612]
                    ),
                    0,
                    32,
                    vec![201851904, -2139062144, -2139062144, -2139062144]
                ),
                0,
                48,
                vec![151388928, -2139091188, -2139062144, -2139062144]
            ),
            0,
            64,
            vec![-2139062144, 84050048, -2146563320, -2139062144]
        ),
        0,
        80,
        vec![-2139062144, -2139062144, 25198720, 218760964]
    );
    let a1 = xa_r4x_vxmm_mem(
        xa_r4x_vxmm_mem(
            xa_r4x_vxmm_mem(
                xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(a0, None, 6, 4, 0), None, 7, 4, 16), None, 8, 4, 32),
                None,
                11,
                4,
                48
            ),
            None,
            12,
            4,
            64
        ),
        None,
        13,
        4,
        80
    );
    let a4 = xa_asm(
        xa_r4x_vex(
            xa_r4x_vex(
                xa_asm(
                    a1,
                    mov_rm(0, 6, 0),
                    mov_mr(4, 96, 0),
                    mov_rm(0, 6, 8),
                    mov_mr(4, 104, 0),
                    mov_rm(0, 6, 16),
                    mov_mr(4, 112, 0),
                    mov_rm(0, 6, 24),
                    mov_mr(4, 120, 0),
                    label(1)
                ),
                1,
                0,
                1,
                0,
                111,
                0,
                9,
                -1
            ),
            1,
            0,
            1,
            0,
            111,
            1,
            9,
            -1
        ),
        xor_rr(9, 9),
        label(2),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 4),
        mov_rm(11, 0, 96),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 2),
        mov_rm(10, 0, 48)
    );
    let a5 = xa_r4x_macc_load_avx(a4);
    let a6 = xa_asm(
        a5,
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 4),
        mov_mr(0, 96, 11),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 2),
        mov_rm(0, 0, 16)
    );
    let a7 = xa_r4x_vex(xa_r4x_vmovq_xr(a6, 5, 0), 2, 0, 1, 0, 88, 5, 5, -1);
    let a8 = xa_r4x_vex(
        xa_r4x_vex(xa_r4x_vex(a7, 2, 0, 1, 0, 49, 3, 2, -1), 2, 0, 1, 3, 64, 3, 5, -1),
        1,
        0,
        1,
        0,
        254,
        0,
        3,
        -1
    );
    let a9 = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(xa_r4x_vex(a8, 1, 0, 0, 4, 115, 3, 2, 8), 2, 0, 1, 0, 49, 4, 4, -1),
            2,
            0,
            1,
            4,
            64,
            4,
            5,
            -1
        ),
        1,
        0,
        1,
        1,
        254,
        1,
        4,
        -1
    );
    let aa = xa_asm(a9, add_ri(9, 1), mov_rm(0, 2, 0), cmp_rr(9, 0), jcc("b", 2));
    let ab = xa_r4x_vex(
        xa_r4x_vex(
            xa_r4x_vex(
                xa_r4x_vex(
                    xa_r4x_vex(xa_r4x_vex(aa, 1, 0, 1, 0, 226, 0, 10, -1), 1, 0, 1, 1, 226, 1, 10, -1),
                    1,
                    0,
                    1,
                    0,
                    107,
                    0,
                    1,
                    -1
                ),
                3,
                1,
                1,
                0,
                0,
                0,
                0,
                216
            ),
            1,
            0,
            1,
            0,
            103,
            0,
            0,
            -1
        ),
        3,
        1,
        1,
        0,
        0,
        0,
        0,
        216
    );
    xa_asm(
        xa_r4x_vxmm_mem(ab, true, 0, 7, 0),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 1),
        vzeroupper(),
        jmp(29)
    )
}

/// Emit one 4-pixel SSSE3 `pshufb` + `pmaddwd` + shift chunk from `[r8 + off]` into `dst-xmm`.
// local
fn xa_r4x_macc_sse_q(acc: Val, dst_xmm: Val, off: Val, mrg: Val, mb: Val) -> Val {
    let a0 = xa_asm(acc, movdqu_xm(dst_xmm, 8, off), movdqa_xx(3, dst_xmm));
    let a1 = xa_r4x_sse38(xa_r4x_sse38(a0, 0, dst_xmm, mrg), 0, 3, mb);
    let a2 = xa_r4x_sse2(xa_r4x_sse2(a1, 245, dst_xmm, 6), 245, 3, 7);
    xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(a2, 254, dst_xmm, 3), 254, dst_xmm, 9), 226, dst_xmm, 10)
}

/// Emit single-pass packed RGB24 (st==3) & RGBA (st==4) SSSE3 fast path (16 px/iter, mode==1 so |c_k| <= 32767).
// local
fn xa_r4x_macc_sse_rgb(acc: Val) -> Val {
    let a0 = xa_asm(
        xa_r4x_macc_rgb_hdr(acc, 60, 67, 61, 69),
        movq_xr(6, 0),
        pshufd_xxi(6, 6, 0),
        movq_xr(7, 11),
        pshufd_xxi(7, 7, 0),
        mov_rm(0, 2, 80),
        movq_xr(9, 0),
        pshufd_xxi(9, 9, 0),
        mov_rm(0, 2, 88),
        movq_xr(10, 0),
        cmp_ri(10, 4),
        jcc("e", 64)
    );
    let a1 = xa_asm(
        xa_r4x_macc_rgb_masks(a0, None),
        movdqu_xm(11, 4, 0),
        movdqu_xm(12, 4, 16),
        movdqu_xm(13, 4, 32),
        movdqu_xm(14, 4, 48),
        label(62)
    );
    let a2 = xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(a1, 0, 0, 11, 12), 1, 12, 11, 12), 4, 24, 11, 12), 5, 32, 13, 14);
    let a3 = xa_asm(
        xa_r4x_macc_rgb_masks(xa_asm(
            xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(a2, 107, 0, 1), 107, 4, 5), 103, 0, 4),
            movdqu_mx(7, 0, 0),
            add_ri(8, 48),
            add_ri(7, 16),
            sub_ri(1, 16),
            jcc("ne", 62),
            jmp(29),
            label(64)
        ), true),
        movdqu_xm(11, 4, 0),
        movdqu_xm(12, 4, 16),
        label(65)
    );
    let a4 = xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(a3, 0, 0, 11, 12), 1, 16, 11, 12), 4, 32, 11, 12), 5, 48, 11, 12);
    xa_asm(
        xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(a4, 107, 0, 1), 107, 4, 5), 103, 0, 4),
        movdqu_mx(7, 0, 0),
        add_ri(8, 64),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 65),
        jmp(29),
        label(69)
    )
}

/// Emit SSSE3 narrow-coeff body for `rt_r4_macc_u8_hw` (mode==1, |c_k| <= 32767, 16 B/iter RGB24/RGBA + 8 B/iter generic).
// local
fn xa_r4x_macc_sse_body(acc: Val) -> Val {
    let a0 = xa_asm(
        xa_r4x_macc_sse_rgb(xa_asm(acc, label(20))),
        mov_rm(0, 6, 0),
        mov_mr(4, 96, 0),
        mov_rm(0, 6, 8),
        mov_mr(4, 104, 0),
        mov_rm(0, 6, 16),
        mov_mr(4, 112, 0),
        mov_rm(0, 6, 24),
        mov_mr(4, 120, 0),
        mov_rm(0, 2, 80),
        movq_xr(9, 0),
        pshufd_xxi(9, 9, 0),
        mov_rm(0, 2, 88),
        movq_xr(10, 0),
        pxor_xx(11, 11),
        label(21),
        movdqa_xx(0, 9),
        movdqa_xx(1, 9),
        xor_rr(9, 9),
        label(22),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 4),
        mov_rm(11, 0, 96),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 2),
        mov_rm(10, 0, 48),
        xor_rr(0, 0),
        label(23),
        cmp_ri(10, 0),
        jcc("e", 24),
        cmp_ri(10, 0),
        jcc("g", 25),
        mov_rr(3, 0),
        shr_ri(3, 1),
        cmp_ri(10, -4),
        jcc("ne", 26),
        add_rr(3, 3),
        jmp(26),
        label(24),
        xor_rr(3, 3),
        jmp(26),
        label(25),
        mov_rr(3, 0),
        imul_rr(3, 10),
        label(26),
        add_rr(3, 11),
        movzx_rm8(3, 3, 0),
        mov_mr8(4, 64, 3),
        add_ri(4, 1),
        add_ri(0, 1),
        cmp_ri(0, 8),
        jcc("b", 23),
        sub_ri(4, 8),
        cmp_ri(10, 0),
        jcc("e", 27),
        cmp_ri(10, 0),
        jcc("g", 28),
        mov_ri(3, 4),
        cmp_ri(10, -4),
        jcc("ne", 30),
        mov_ri(3, 8),
        label(30),
        add_rr(11, 3),
        jmp(27),
        label(28),
        mov_rr(3, 10),
        shl_ri(3, 3),
        add_rr(11, 3),
        label(27),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 4),
        mov_mr(0, 96, 11),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 2),
        mov_rm(0, 0, 16),
        and_ri(0, 65535),
        movq_xr(5, 0),
        pshufd_xxi(5, 5, 0)
    );
    let a2 = xa_r4x_sse2(xa_asm(a0, movdqu_xm(2, 4, 64)), 96, 2, 11);
    let a3 = xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(xa_asm(a2, movdqa_xx(3, 2)), 97, 3, 11), 245, 3, 5), 254, 0, 3);
    let a4 = xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(a3, 105, 2, 11), 245, 2, 5), 254, 1, 2);
    let a5 = xa_asm(a4, add_ri(9, 1), mov_rm(0, 2, 0), cmp_rr(9, 0), jcc("b", 22));
    let a6 = xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(a5, 226, 0, 10), 226, 1, 10), 107, 0, 1), 103, 0, 0);
    xa_asm(xa_r4x_movq_mx(a6, 7, 0), add_ri(7, 8), sub_ri(1, 8), jcc("ne", 21))
}

/// Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`.
pub fn xa_r4x_macc_u8_ir() -> Val {
    let a0 = xa_asm(None, label("rt_r4_macc_u8_hw"), push(3), sub_ri(4, 128), cmp_ri(8, 2), jcc("ne", 20));
    let a1 = xa_r4x_macc_sse_body(xa_r4x_macc_avx_body(a0));
    reverse(xa_asm(a1, label(29), xor_rr(0, 0), add_ri(4, 128), pop(3), ret()))
}

