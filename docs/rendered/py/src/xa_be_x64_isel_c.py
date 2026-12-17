# [Alien pure view (python) | 107 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Whether an AIR type is a vector wider than 16 bytes (a 256-bit AVX value).
def xa_be_x64_wide_ty_p(ty):
    return al_bool((xa_be_x64_v_bytes(ty) > 16))

# Whether any operand is a 256-bit vector: an `imm-type` payload, or a variable whose declared type is one.
def xa_be_x64_wide_ops_p(ops, valtbl):
    if (not pairp(ops)):
        return None
    elif al_truthy((
        lambda op:
            (
                al_or(
                    (
                        xa_be_x64_wide_ty_p(xa_air_v_op_arg1(op))
                        if al_eq(xa_air_v_op_tag(op), sym("imm-type"))
                        else None
                    ),
                    lambda: (
                        xa_be_x64_wide_ty_p(xa_air_v_op_type(op, valtbl))
                        if al_eq(xa_air_v_op_tag(op), sym("var"))
                        else None
                    )
                )
                if pairp(op)
                else None
            )
    )(head(ops))):
        return True
    else:
        return xa_be_x64_wide_ops_p(tail(ops), valtbl)

# Whether any parameter entry has a 256-bit vector type.
def xa_be_x64_wide_params_p(ps):
    if (not pairp(ps)):
        return None
    elif al_truthy(xa_be_x64_wide_ty_p(xa_air_v_param_type(head(ps)))):
        return True
    else:
        return xa_be_x64_wide_params_p(tail(ps))

# Whether any type of a list is a 256-bit vector.
def xa_be_x64_wide_tys_p(ts):
    if (not pairp(ts)):
        return None
    elif al_truthy(xa_be_x64_wide_ty_p(head(ts))):
        return True
    else:
        return xa_be_x64_wide_tys_p(tail(ts))

# Whether an AIR-L instruction op transfers values through the call ABI (arguments in registers or gs:[512..]).
def xa_be_x64_call_op_p(opstr):
    return (
        al_equal(opstr, "call") or
        (
            al_equal(opstr, "call.u") or
            (
                al_equal(opstr, "call.rt") or
                (
                    al_equal(opstr, "call.clo") or
                    (
                        al_equal(opstr, "call.ext") or
                        (al_equal(opstr, "call.ext.raw") or al_equal(opstr, "h.mv.call"))
                    )
                )
            )
        )
    )

# Names the first place where air-fn would pass a 256-bit vector across a function boundary (a parameter, a return
# type, a call argument or result, a tail-call or return operand), or returns nil. The SysV parameter, return and
# overflow-slot lowering moves at most 128 bits per SIMD value, so such code fails closed (256-bit values are
# leaf-local: register-resident inside one function, crossing only block edges).
def xa_be_x64_wide_abi_site(air_fn):
    valtbl = xa_air_fn_valtbl(air_fn)
    blks = xa_air_fn_blocks(air_fn)
    if al_truthy(xa_be_x64_wide_params_p(xa_air_fn_params(air_fn))):
        return "a parameter"
    elif al_truthy(xa_be_x64_wide_tys_p(xa_air_fn_rets(air_fn))):
        return "a return value"
    else:
        return xa_be_x64_wide_abi_blks(blks, 0, xa_air_v_nblks(blks), valtbl)

# Scans blocks b..nb-1 for a call, tail-call or return that would carry a 256-bit vector; returns its description.
def xa_be_x64_wide_abi_blks(blks, b, nb, valtbl):
    if (b >= nb):
        return None
    else:
        blk = xa_air_v_blk_at(blks, b)
        insts = xa_air_blk_insts(blk)
        hit = xa_be_x64_wide_abi_insts(insts, 0, xa_air_v_ninsts(insts), valtbl)
        tm = xa_air_blk_term(blk)
        top = (str(xa_air_term_op(tm)) if (not (tm is None)) else "")
        if (not (hit is None)):
            return hit
        elif ((al_equal(top, "ret") or al_truthy(xa_air_v_tailcall_op_p(top))) and
            al_truthy(xa_be_x64_wide_ops_p(xa_air_term_args(tm), valtbl))):
            return ("a " + (top + " operand"))
        else:
            return xa_be_x64_wide_abi_blks(blks, al_wrap((b + 1)), nb, valtbl)

# Scans instructions i..n-1 for a call whose argument or result is a 256-bit vector; returns its description.
def xa_be_x64_wide_abi_insts(insts, i, n, valtbl):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        opstr = str(xa_air_inst_op(ins))
        if (al_truthy(xa_be_x64_call_op_p(opstr)) and
            (al_truthy(xa_be_x64_wide_params_p(xa_air_inst_dsts(ins))) or
                al_truthy(xa_be_x64_wide_ops_p(xa_air_inst_args(ins), valtbl)))):
            return ("a " + (opstr + " argument or result"))
        else:
            return xa_be_x64_wide_abi_insts(insts, al_wrap((i + 1)), n, valtbl)

# Check whether an `l.cas` AIR-L instruction operates on a full 64-bit word (not sub-64-bit).
def xa_be_x64_cas64_p(ins):
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else (str(xa_air_v_param_type(head(dsts))) if pairp(dsts) else "i64"))
    return al_bool((not (al_equal(mty, "b1") or
        al_equal(mty, "i8") or
        al_equal(mty, "i16") or
        al_equal(mty, "i32") or
        al_equal(mty, "f32"))))

# Emit a 64-bit `lock cmpxchg` and store the previous value to `d0-xloc`, leaving ZF=1 on success.
# Uses direct `[base+off]` addressing and avoids `tmp0` temp-save spills when `base`/`new` are in non-RAX GPRs.
def xa_be_x64_emit_cas64_core(d0_xloc, op_base, op_off, op_old, op_new, loc_map, vmap, fr, data_map, st):
    bg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_base), sym("var"))
        else -1
    )
    off_imm = (
        xa_air_v_op_arg1(op_off)
        if (al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) and
            al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))))
        else None
    )
    ng = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_new), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_new), sym("var"))
        else -1
    )
    direct_base_p = (
        al_bool((bg >= 0)) and
        (
            al_bool((not al_num_eq(bg, 0))) and
            (
                al_bool((not al_num_eq(bg, 4))) and
                (
                    al_bool((not al_num_eq(bg, 5))) and
                    (
                        al_bool((not al_num_eq(bg, 11))) and
                        (
                            al_bool((not al_num_eq(bg, 12))) and
                            (al_bool((not al_num_eq(bg, 13))) and al_bool((not (off_imm is None))))
                        )
                    )
                )
            )
        )
    )
    direct_new_p = (al_bool((ng >= 0)) and (al_bool((not al_num_eq(ng, 0))) and al_bool((not al_num_eq(ng, 11)))))
    if (al_truthy(direct_base_p) and al_truthy(direct_new_p)):
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([74, bg, off_imm, ng], __th_2)
        return xa_be_x64_store_gpr(d0_xloc, 0, __th_3)
    elif al_truthy(direct_base_p):
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(op_new, 11, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_2)
        __th_4 = xa_be_x64_emit([74, bg, off_imm, 11], __th_3)
        return xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    elif al_truthy(direct_new_p):
        __th_1 = st
        __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_2)
        __th_4 = xa_be_x64_emit([74, 11, 0, ng], __th_3)
        return xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    else:
        og = (
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_old), loc_map, vmap, fr))
            if al_eq(xa_air_v_op_tag(op_old), sym("var"))
            else -1
        )
        t0 = xa_be_x64_pick_gpr_temp(([0, og] if (og >= 0) else [0]))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp0, t0], __th_1)
        __th_3 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_2)
        __th_4 = xa_be_x64_load_op_gpr(op_new, t0, loc_map, vmap, fr, None, data_map, __th_3)
        __th_5 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_4)
        __th_6 = xa_be_x64_emit([74, 11, 0, t0], __th_5)
        __th_7 = xa_be_x64_emit([2, t0, 5, tmp0], __th_6)
        return xa_be_x64_store_gpr(d0_xloc, 0, __th_7)

# Dispatch on the first opcode byte without re-reading the AIR instruction in the block hot loop.
def xa_be_x64_lower_inst_op(ins, ipos, air_fn, ctx: list[Any], st, opstr, c0, c2):
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    data_map = ctx[1]
    loc_map = ctx[2]
    vmap = ctx[3]
    fr = ctx[4]
    valtbl = xa_air_fn_valtbl(air_fn)
    has_d0 = pairp(dsts)
    d0 = (head(dsts) if al_truthy(has_d0) else None)
    d0_ty = (xa_air_v_param_type(d0) if al_truthy(has_d0) else "val")
    d0_xloc = (xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr) if al_truthy(has_d0) else None)
    if al_num_eq(c0, 99):
        return xa_be_x64_lower_inst_op_c(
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
    elif al_num_eq(c0, 104):
        return xa_be_x64_lower_inst_op_h(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
    elif al_num_eq(c0, 118):
        return xa_be_x64_lower_inst_op_v(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
    elif al_num_eq(c0, 108):
        __xar_case_k = c2
        if al_equal(__xar_case_k, 108):
            return xa_be_x64_lower_inst_op_ll(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 97):
            return xa_be_x64_lower_inst_op_la(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 115):
            return xa_be_x64_lower_inst_op_ls(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 118):
            if (al_equal(opstr, "l.val.bits") or al_equal(opstr, "l.val.from.i64")):
                return xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
            else:
                raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
        elif al_equal(__xar_case_k, 116):
            return xa_be_x64_lower_inst_op_lt(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 101):
            if al_equal(opstr, "l.eq"):
                return xa_be_x64_emit_cmp_b1("e", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
            else:
                raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
        elif al_equal(__xar_case_k, 110):
            return xa_be_x64_lower_inst_op_ln(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 112):
            return xa_be_x64_lower_inst_op_lp(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 103):
            if al_equal(opstr, "l.gt"):
                return xa_be_x64_emit_cmp_b1("g", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
            elif al_equal(opstr, "l.ge"):
                return xa_be_x64_emit_cmp_b1("ge", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
            else:
                raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
        elif al_equal(__xar_case_k, 117):
            return xa_be_x64_lower_inst_op_lu(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 122):
            return xa_be_x64_lower_inst_op_lz(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 111):
            if al_equal(opstr, "l.or"):
                return xa_be_x64_emit_alu_gpr(
                    25,
                    32,
                    d0_xloc,
                    nth(0, args),
                    nth(1, args),
                    str(d0_ty),
                    loc_map,
                    vmap,
                    fr,
                    data_map,
                    st
                )
            else:
                raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
        elif al_equal(__xar_case_k, 120):
            return xa_be_x64_lower_inst_op_lx(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 109):
            return xa_be_x64_lower_inst_op_lm(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 102):
            return xa_be_x64_lower_inst_op_lf(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 99):
            return xa_be_x64_lower_inst_op_lc(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 104):
            if al_equal(opstr, "l.hp.get"):
                return xa_be_x64_store_gpr(d0_xloc, 12, st)
            elif al_equal(opstr, "l.hp.set"):
                return xa_be_x64_load_op_gpr(head(args), 12, loc_map, vmap, fr, None, data_map, st)
            elif al_equal(opstr, "l.hl.get"):
                return xa_be_x64_store_gpr(d0_xloc, 13, st)
            elif al_equal(opstr, "l.hl.set"):
                return xa_be_x64_load_op_gpr(head(args), 13, loc_map, vmap, fr, None, data_map, st)
            else:
                raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
        elif al_equal(__xar_case_k, 105):
            if al_equal(opstr, "l.i64.to.ptr"):
                return xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
            elif al_equal(opstr, "l.icache.flush"):
                return st
            elif al_equal(opstr, "l.isa"):
                return xa_be_x64_lower_isa(ins, dsts, args, loc_map, vmap, fr, data_map, st)
            else:
                raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
        elif al_equal(__xar_case_k, 98):
            return xa_be_x64_lower_inst_op_lb(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        elif al_equal(__xar_case_k, 114):
            return xa_be_x64_lower_inst_op_lr(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc)
        else:
            raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number.
def xa_be_x64_sys_num(sname):
    n = xa_kv_uint(
        sname,
        " read:0 write:1 open:2 close:3 stat:4 fstat:5 lstat:6 poll:7 lseek:8 mmap:9 mprotect:10 munmap:11 madvise:28 mlock:149 brk:12 rt_sigaction:13 ioctl:16 pread64:17 pwrite64:18 pipe:22 sched_yield:24 dup:32 dup2:33 nanosleep:35 getpid:39 socket:41 connect:42 accept:43 sendto:44 recvfrom:45 shutdown:48 bind:49 listen:50 setsockopt:54 getsockopt:55 clone:56 fork:57 execve:59 exit:60 wait4:61 kill:62 fcntl:72 flock:73 fsync:74 fdatasync:75 io_uring_setup:425 io_uring_enter:426 ftruncate:77 fallocate:285 getcwd:79 chdir:80 rename:82 mkdir:83 rmdir:84 unlink:87 readlink:89 chmod:90 fchmod:91 umask:95 getrlimit:97 getuid:102 getgid:104 geteuid:107 getegid:108 setpgid:109 waitid:247 getppid:110 prctl:157 arch_prctl:158 gettid:186 futex:202 getdents64:217 clock_gettime:228 exit_group:231 openat:257 mkdirat:258 newfstatat:262 unlinkat:263 renameat:264 readlinkat:267 fchmodat:268 ppoll:271 accept4:288 dup3:292 pipe2:293 prlimit64:302 renameat2:316 seccomp:317 getrandom:318 statx:332 close_range:436 "
    )
    if (n < 0):
        return None
    else:
        return n

# `l.r*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_lr(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.rotr32"):
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if ((dg >= 0) and (not al_num_eq(dg, 1))) else 11)
        dty = str(d0_ty)
        wrap_ty = ("i32" if al_equal(dty, "i32") else "i64")
        if al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")):
            ri = (dg if (dg >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(nth(0, args), ri, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([137, ri, (xa_air_v_op_arg1(nth(1, args)) % 32)], __th_2)
            __th_4 = xa_be_x64_wrap_reg_width(ri, wrap_ty, True, __th_3)
            return xa_be_x64_store_gpr(d0_xloc, ri, __th_4)
        else:
            a_xloc = (
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(0, args)), loc_map, vmap, fr)
                if al_eq(xa_air_v_op_tag(nth(0, args)), sym("var"))
                else None
            )
            b_xloc = (
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(1, args)), loc_map, vmap, fr)
                if al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))
                else None
            )
            ag = (-1 if (a_xloc is None) else xa_be_x64_op_gpr_id(a_xloc))
            bg = (-1 if (b_xloc is None) else xa_be_x64_op_gpr_id(b_xloc))
            f0 = ([r_d, 1, bg] if (bg >= 0) else [r_d, 1])
            forb = (cons(ag, f0) if (ag >= 0) else f0)
            t0 = xa_be_x64_pick_gpr_temp(forb)
            tmp0 = xa_be_x64_fr_tmp0(fr)
            tmp1 = xa_be_x64_fr_tmp1(fr)
            need_save_rcx = al_bool((not al_num_eq(dg, 1)))
            s0 = xa_be_x64_emit([3, 5, tmp0, t0], st)
            s1 = (xa_be_x64_emit([3, 5, tmp1, 1], s0) if al_truthy(need_save_rcx) else s0)
            s2 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    (
                                                                        lambda __th_8:
                                                                            (
                                                                                lambda __th_9:
                                                                                    (
                                                                                        lambda __th_10:
                                                                                            (
                                                                                                lambda __th_11:
                                                                                                    (
                                                                                                        lambda __th_12:
                                                                                                            (
                                                                                                                lambda __th_13:
                                                                                                                    xa_be_x64_wrap_reg_width(r_d, wrap_ty, True, __th_13)
                                                                                                            )(xa_be_x64_emit([25, r_d, t0], __th_12))
                                                                                                    )(xa_be_x64_emit([56, t0, t0], __th_11))
                                                                                            )(xa_be_x64_emit([57, t0], __th_10))
                                                                                    )(xa_be_x64_emit([31, 1, 31], __th_9))
                                                                            )(xa_be_x64_emit([11, 1, 32], __th_8))
                                                                    )(xa_be_x64_emit([61, 1], __th_7))
                                                            )(xa_be_x64_emit([58, r_d], __th_6))
                                                    )(xa_be_x64_emit([1, r_d, t0], __th_5))
                                            )(xa_be_x64_emit([31, 1, 31], __th_4))
                                    )(xa_be_x64_load_op_gpr(nth(1, args), 1, loc_map, vmap, fr, None, data_map, __th_3))
                            )(xa_be_x64_emit([56, t0, t0], __th_2))
                    )(xa_be_x64_load_op_gpr(nth(0, args), t0, loc_map, vmap, fr, None, data_map, __th_1))
            )(s1)
            s3 = (xa_be_x64_emit([2, 1, 5, tmp1], s2) if al_truthy(need_save_rcx) else s2)
            __th_1 = s3
            __th_2 = xa_be_x64_emit([2, t0, 5, tmp0], __th_1)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.b*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_lb(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.bitcast"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        dty = str(d0_ty)
        if (al_equal(dty, "f64") and
            (xa_be_x64_op_xmm_id(d0_xloc) >= 0) and
            (al_eq(xa_air_v_op_tag(src_op), sym("imm-i")) or al_eq(xa_air_v_op_tag(src_op), sym("imm-f")))):
            a1 = xa_air_v_op_arg1(src_op)
            bits = (xa_be_a64_imm_f_bits(a1) if al_eq(xa_air_v_op_tag(src_op), sym("imm-f")) else a1)
            dx = xa_be_x64_op_xmm_id(d0_xloc)
            if ((not al_equal(bits, 0)) and mapp(data_map) and (sym("xa-leaf-clone-ctx") in data_map)):
                __th_1 = st
                __th_2 = xa_be_x64_emit([4, 11, bits], __th_1)
                return xa_be_x64_emit([79, dx, 11], __th_2)
            else:
                return xa_be_x64_emit_f64_bits_xmm(bits, dx, st)
        elif (al_equal(dty, "f32") and al_eq(xa_air_v_op_tag(src_op), sym("imm-f"))):
            dx = xa_be_x64_op_xmm_id(d0_xloc)
            tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(fr, None))
            tmp0 = xa_be_x64_fr_tmp0(fr)
            s0 = (xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) if (dx < 0) else st)
            s1 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_2)
                    )(xa_be_x64_load_op_xmm_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_1))
            )(s0)
            if (dx < 0):
                return xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
            else:
                return s1
        elif al_equal(dty, "i32"):
            s1 = xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
            dg = xa_be_x64_op_gpr_id(d0_xloc)
            if (dg >= 0):
                return xa_be_x64_wrap_reg_width(dg, "i32", True, s1)
            else:
                __th_1 = s1
                __th_2 = xa_be_x64_load_gpr(d0_xloc, 11, __th_1)
                __th_3 = xa_be_x64_wrap_reg_width(11, "i32", True, __th_2)
                return xa_be_x64_store_gpr(d0_xloc, 11, __th_3)
        else:
            return xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "l.bswap"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        dty = str(d0_ty)
        if al_equal(dty, "i8"):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(r_d, "i8", True, __th_2)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        elif al_equal(dty, "i16"):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([138, r_d], __th_2)
            __th_4 = xa_be_x64_emit([35, r_d, 16], __th_3)
            __th_5 = xa_be_x64_wrap_reg_width(r_d, "i16", True, __th_4)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_5)
        elif al_equal(dty, "i32"):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([138, r_d], __th_2)
            __th_4 = xa_be_x64_wrap_reg_width(r_d, "i32", True, __th_3)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([207, r_d], __th_2)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.c*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_lc(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.clo.self"):
        return st
    elif al_equal(opstr, "l.ctz"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        op_a = head(args)
        ag = (
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
            if al_eq(xa_air_v_op_tag(op_a), sym("var"))
            else -1
        )
        src_r = (ag if (ag >= 0) else 11)
        lzero_r = xa_be_x64_new_lbl(".Lctz0_", st)
        lzero = head(lzero_r)
        ldn_r = xa_be_x64_new_lbl(".Lctzd_", tail(lzero_r))
        ldn = head(ldn_r)
        st0 = (
            tail(ldn_r)
            if al_num_eq(src_r, ag)
            else xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, tail(ldn_r))
        )
        if al_truthy(xa_be_x64_nz_ctz_p(ctx, d0)):
            __th_1 = (st0 if al_num_eq(r_d, src_r) else xa_be_x64_emit([163, r_d, r_d], st0))
            __th_2 = xa_be_x64_emit([189, r_d, src_r], __th_1)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        elif ((not al_num_eq(r_d, 11)) and (not al_num_eq(src_r, 11))):
            __th_1 = st0
            __th_2 = xa_be_x64_emit([4, 11, 64], __th_1)
            __th_3 = xa_be_x64_emit([78, r_d, src_r], __th_2)
            __th_4 = xa_be_x64_emit([76, "e", r_d, 11], __th_3)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        elif (not al_num_eq(r_d, 11)):
            __th_1 = st0
            __th_2 = xa_be_x64_emit([4, r_d, 64], __th_1)
            __th_3 = xa_be_x64_emit([78, 11, 11], __th_2)
            __th_4 = xa_be_x64_emit([76, "ne", r_d, 11], __th_3)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        else:
            __th_1 = st0
            __th_2 = xa_be_x64_emit([28, src_r, src_r], __th_1)
            __th_3 = xa_be_x64_emit([5, "e", lzero], __th_2)
            __th_4 = xa_be_x64_emit([78, r_d, src_r], __th_3)
            __th_5 = xa_be_x64_emit([7, ldn], __th_4)
            __th_6 = xa_be_x64_emit([0, lzero], __th_5)
            __th_7 = xa_be_x64_emit([4, r_d, 64], __th_6)
            __th_8 = xa_be_x64_emit([0, ldn], __th_7)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_8)
    elif al_equal(opstr, "l.clz"):
        return xa_be_x64_emit_clz_clean(d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.cvt.i64.f64"):
        dx = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dx if (dx >= 0) else 11)
        sx = xa_be_x64_v_op_xid(head(args), loc_map, vmap, fr)
        tx = xa_be_x64_pick_xmm_temp(fr, None)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (
            xa_be_x64_emit([93, r_d, sx], st)
            if (sx >= 0)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, __th_4)
                                    )(xa_be_x64_emit([93, r_d, tx], __th_3))
                            )(xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_2))
                    )(xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, __th_1))
            )(st)
        )
        return xa_be_x64_store_gpr(d0_xloc, r_d, s0)
    elif al_equal(opstr, "l.cvt.f64.i64"):
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(fr, None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) if (dx < 0) else st)
        s1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
                        )(xa_be_x64_emit([92, tx, 11], __th_2))
                )(xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(s0)
        if (dx < 0):
            return xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
        else:
            return s1
    elif al_equal(opstr, "l.cvt.f32.f64"):
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(fr, None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) if (dx < 0) else st)
        s1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
                        )(xa_be_x64_emit([117, tx, tx], __th_2))
                )(xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1))
        )(s0)
        if (dx < 0):
            return xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
        else:
            return s1
    elif al_equal(opstr, "l.cvt.f64.f32"):
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(fr, None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) if (dx < 0) else st)
        s1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
                        )(xa_be_x64_emit([116, tx, tx], __th_2))
                )(xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1))
        )(s0)
        if (dx < 0):
            return xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s1)
        else:
            return s1
    elif al_equal(opstr, "l.cas"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else str(d0_ty))
        rem = (tail(args) if al_truthy(has_ty) else args)
        if (al_equal(mty, "b1") or
            al_equal(mty, "i8") or
            al_equal(mty, "i16") or
            al_equal(mty, "i32") or
            al_equal(mty, "f32")):
            return xa_be_x64_emit_sub64_atomic("cas", mty, dsts, rem, loc_map, vmap, fr, data_map, st)
        else:
            s1 = xa_be_x64_emit_cas64_core(d0_xloc, nth(0, rem), nth(1, rem), nth(2, rem), nth(3, rem), loc_map, vmap, fr, data_map, st)
            if (xa_list_len(dsts) >= 2):
                d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
                d1g = xa_be_x64_op_gpr_id(d1_xloc)
                if (d1g >= 0):
                    __th_1 = s1
                    __th_2 = xa_be_x64_emit([140, "e", d1g], __th_1)
                    return xa_be_x64_emit([141, d1g], __th_2)
                else:
                    t0 = xa_be_x64_pick_gpr_temp([0])
                    tmp0 = xa_be_x64_fr_tmp0(fr)
                    __th_1 = s1
                    __th_2 = xa_be_x64_emit([3, 5, tmp0, t0], __th_1)
                    __th_3 = xa_be_x64_emit([140, "e", t0], __th_2)
                    __th_4 = xa_be_x64_emit([141, t0], __th_3)
                    __th_5 = xa_be_x64_store_gpr(d1_xloc, t0, __th_4)
                    return xa_be_x64_emit([2, t0, 5, tmp0], __th_5)
            else:
                return s1
    elif al_equal(opstr, "l.cycles"):
        __th_1 = st
        __th_2 = xa_be_x64_emit([68], __th_1)
        __th_3 = xa_be_x64_emit([34, 2, 32], __th_2)
        __th_4 = xa_be_x64_emit([25, 0, 2], __th_3)
        return xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    elif al_equal(opstr, "l.cpu.has"):
        return xa_be_x64_emit_cpu_has(d0_xloc, args, fr, st)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.f*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_lf(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.fix.word"):
        if (al_truthy(xa_be_x64_attr_flag_p(xa_air_inst_attrs(ins), "tag0")) or
            al_truthy(xa_be_x64_op_shl3_p(head(args), air_fn))):
            return xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        else:
            r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([31, r_d, -8], __th_2)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    elif al_equal(opstr, "l.fp.get"):
        return xa_be_x64_store_gpr(d0_xloc, 5, st)
    elif al_equal(opstr, "l.fadd"):
        f32_p = al_equal(str(d0_ty), "f32")
        return xa_be_x64_emit_xmm_binop_ex(
            (118 if al_truthy(f32_p) else 86),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st,
            ("f32" if al_truthy(f32_p) else "f64"),
            None,
            None
        )
    elif al_equal(opstr, "l.fsub"):
        f32_p = al_equal(str(d0_ty), "f32")
        return xa_be_x64_emit_xmm_binop_ex(
            87,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st,
            ("f32" if al_truthy(f32_p) else "f64"),
            f32_p,
            None
        )
    elif al_equal(opstr, "l.fmul"):
        f32_p = al_equal(str(d0_ty), "f32")
        return xa_be_x64_emit_xmm_binop_ex(
            (119 if al_truthy(f32_p) else 88),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st,
            ("f32" if al_truthy(f32_p) else "f64"),
            None,
            None
        )
    elif al_equal(opstr, "l.fdiv"):
        f32_p = al_equal(str(d0_ty), "f32")
        return xa_be_x64_emit_xmm_binop_ex(
            89,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st,
            ("f32" if al_truthy(f32_p) else "f64"),
            f32_p,
            None
        )
    elif al_equal(opstr, "l.fsqrt"):
        f32_p = al_equal(str(d0_ty), "f32")
        ety = ("f32" if al_truthy(f32_p) else "f64")
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(fr, None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) if (dx < 0) else st)
        s1 = xa_be_x64_load_op_xmm_typed(head(args), ety, tx, loc_map, vmap, fr, data_map, s0)
        s2 = (xa_be_x64_emit([116, tx, tx], s1) if al_truthy(f32_p) else s1)
        s3 = xa_be_x64_emit([90, tx, tx], s2)
        s4 = (xa_be_x64_emit([117, tx, tx], s3) if al_truthy(f32_p) else s3)
        s5 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s4)
        if (dx < 0):
            return xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s5)
        else:
            return s5
    elif (al_equal(opstr, "l.ffloor") or al_equal(opstr, "l.fceil") or al_equal(opstr, "l.ftrunc")):
        _req = xa_be_x64_fpx_require(ins, "sse41")
        imm = (9 if al_equal(opstr, "l.ffloor") else (10 if al_equal(opstr, "l.fceil") else 11))
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(fr, None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, st) if (dx < 0) else st)
        s1 = xa_be_x64_load_op_xmm_typed(head(args), "f64", tx, loc_map, vmap, fr, data_map, s0)
        s2 = xa_be_x64_emit([262, tx, tx, imm], s1)
        s3 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s2)
        if (dx < 0):
            return xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, s3)
        else:
            return s3
    elif (al_equal(opstr, "l.fma") or al_equal(opstr, "l.fmsub")):
        return xa_be_x64_lower_fma_op(ins, opstr, ctx, st)
    elif (al_equal(opstr, "l.f16.widen") or al_equal(opstr, "l.f16.narrow")):
        return xa_be_x64_emit_f16(ins, d0_xloc, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.fcmp"):
        return xa_be_x64_emit_fcmp(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "l.fmin") or al_equal(opstr, "l.fmax")):
        return xa_be_x64_emit_fminmax(opstr, d0_xloc, args, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.fence"):
        return xa_be_x64_emit_fence(ins, args, fr, st)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.m*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_lm(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.mul"):
        return xa_be_x64_emit_alu_gpr(
            37,
            77,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            str(d0_ty),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    elif al_equal(opstr, "l.mul.ovf"):
        d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
        return xa_be_x64_emit_alu_ovf(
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
    elif al_equal(opstr, "l.mulh"):
        return xa_be_x64_emit_mul_wide(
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
    elif al_equal(opstr, "l.memcpy"):
        len_op = nth(2, args)
        imm_len_p = al_eq(xa_air_v_op_tag(len_op), sym("imm-i"))
        imm_n = (xa_air_v_op_arg1(len_op) if al_truthy(imm_len_p) else 0)
        if (al_truthy(imm_len_p) and (imm_n <= 0)):
            return st
        elif (al_truthy(imm_len_p) and (imm_n <= 64)):
            __th_1 = st
            __th_2 = xa_be_x64_emit_fixed_args_setup(
                [nth(0, args), nth(1, args)],
                None,
                valtbl,
                loc_map,
                vmap,
                fr,
                data_map,
                __th_1
            )
            return xa_be_x64_emit_memcpy_imm(0, imm_n, __th_2)
        else:
            lq_r = xa_be_x64_new_lbl(".Lmcpq_", st)
            lq = head(lq_r)
            lb_r = xa_be_x64_new_lbl(".Lmcpb_", tail(lq_r))
            lb = head(lb_r)
            lbt_r = xa_be_x64_new_lbl(".Lmcpt_", tail(lb_r))
            lbt = head(lbt_r)
            lrep_r = xa_be_x64_new_lbl(".Lmcpr_", tail(lbt_r))
            lrep = head(lrep_r)
            ldn_r = xa_be_x64_new_lbl(".Lmcdn_", tail(lrep_r))
            ldn = head(ldn_r)
            __th_1 = tail(ldn_r)
            __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1)
            __th_3 = xa_be_x64_emit([28, 2, 2], __th_2)
            __th_4 = xa_be_x64_emit([5, "le", ldn], __th_3)
            __th_5 = xa_be_x64_emit([1, 1, 2], __th_4)
            __th_6 = xa_be_x64_emit([10, 1, 64], __th_5)
            __th_7 = xa_be_x64_emit([5, "ae", lrep], __th_6)
            __th_8 = xa_be_x64_emit([35, 1, 3], __th_7)
            __th_9 = xa_be_x64_emit([5, "e", lbt], __th_8)
            __th_10 = xa_be_x64_emit([0, lq], __th_9)
            __th_11 = xa_be_x64_emit([2, 11, 6, 0], __th_10)
            __th_12 = xa_be_x64_emit([3, 7, 0, 11], __th_11)
            __th_13 = xa_be_x64_emit([11, 6, 8], __th_12)
            __th_14 = xa_be_x64_emit([11, 7, 8], __th_13)
            __th_15 = xa_be_x64_emit([12, 1, 1], __th_14)
            __th_16 = xa_be_x64_emit([5, "ne", lq], __th_15)
            __th_17 = xa_be_x64_emit([0, lbt], __th_16)
            __th_18 = xa_be_x64_emit([31, 2, 7], __th_17)
            __th_19 = xa_be_x64_emit([5, "e", ldn], __th_18)
            __th_20 = xa_be_x64_emit([0, lb], __th_19)
            __th_21 = xa_be_x64_emit([38, 11, 6, 0], __th_20)
            __th_22 = xa_be_x64_emit([39, 7, 0, 11], __th_21)
            __th_23 = xa_be_x64_emit([11, 6, 1], __th_22)
            __th_24 = xa_be_x64_emit([11, 7, 1], __th_23)
            __th_25 = xa_be_x64_emit([12, 2, 1], __th_24)
            __th_26 = xa_be_x64_emit([5, "ne", lb], __th_25)
            __th_27 = xa_be_x64_emit([7, ldn], __th_26)
            __th_28 = xa_be_x64_emit([0, lrep], __th_27)
            __th_29 = xa_be_x64_emit([35, 1, 3], __th_28)
            __th_30 = xa_be_x64_emit([55], __th_29)
            __th_31 = xa_be_x64_emit([31, 2, 7], __th_30)
            __th_32 = xa_be_x64_emit([5, "e", ldn], __th_31)
            __th_33 = xa_be_x64_emit([1, 1, 2], __th_32)
            __th_34 = xa_be_x64_emit([54], __th_33)
            return xa_be_x64_emit([0, ldn], __th_34)
    elif al_equal(opstr, "l.memset"):
        lqw_r = xa_be_x64_new_lbl(".Lmsqw_", st)
        lqw = head(lqw_r)
        ltl_r = xa_be_x64_new_lbl(".Lmstl_", tail(lqw_r))
        ltl = head(ltl_r)
        lb_r = xa_be_x64_new_lbl(".Lmset_", tail(ltl_r))
        lb = head(lb_r)
        lrep_r = xa_be_x64_new_lbl(".Lmsr_", tail(lb_r))
        lrep = head(lrep_r)
        ldn_r = xa_be_x64_new_lbl(".Lmsdn_", tail(lrep_r))
        ldn = head(ldn_r)
        __th_1 = tail(ldn_r)
        __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_x64_emit([28, 2, 2], __th_2)
        __th_4 = xa_be_x64_emit([5, "le", ldn], __th_3)
        __th_5 = xa_be_x64_emit([10, 2, 8], __th_4)
        __th_6 = xa_be_x64_emit([5, "l", ltl], __th_5)
        __th_7 = xa_be_x64_emit([31, 6, 255], __th_6)
        __th_8 = xa_be_x64_emit([4, 0, 72340172838076673], __th_7)
        __th_9 = xa_be_x64_emit([37, 0, 6], __th_8)
        __th_10 = xa_be_x64_emit([10, 2, 64], __th_9)
        __th_11 = xa_be_x64_emit([5, "ae", lrep], __th_10)
        __th_12 = xa_be_x64_emit([0, lqw], __th_11)
        __th_13 = xa_be_x64_emit([3, 7, 0, 0], __th_12)
        __th_14 = xa_be_x64_emit([11, 7, 8], __th_13)
        __th_15 = xa_be_x64_emit([12, 2, 8], __th_14)
        __th_16 = xa_be_x64_emit([10, 2, 8], __th_15)
        __th_17 = xa_be_x64_emit([5, "ge", lqw], __th_16)
        __th_18 = xa_be_x64_emit([0, ltl], __th_17)
        __th_19 = xa_be_x64_emit([28, 2, 2], __th_18)
        __th_20 = xa_be_x64_emit([5, "e", ldn], __th_19)
        __th_21 = xa_be_x64_emit([0, lb], __th_20)
        __th_22 = xa_be_x64_emit([39, 7, 0, 6], __th_21)
        __th_23 = xa_be_x64_emit([11, 7, 1], __th_22)
        __th_24 = xa_be_x64_emit([12, 2, 1], __th_23)
        __th_25 = xa_be_x64_emit([5, "ne", lb], __th_24)
        __th_26 = xa_be_x64_emit([7, ldn], __th_25)
        __th_27 = xa_be_x64_emit([0, lrep], __th_26)
        __th_28 = xa_be_x64_emit([1, 1, 2], __th_27)
        __th_29 = xa_be_x64_emit([35, 1, 3], __th_28)
        __th_30 = xa_be_x64_emit([244], __th_29)
        __th_31 = xa_be_x64_emit([31, 2, 7], __th_30)
        __th_32 = xa_be_x64_emit([5, "e", ldn], __th_31)
        __th_33 = xa_be_x64_emit([1, 1, 2], __th_32)
        __th_34 = xa_be_x64_emit([243], __th_33)
        return xa_be_x64_emit([0, ldn], __th_34)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.x*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_lx(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.xor"):
        return xa_be_x64_emit_alu_gpr(
            27,
            33,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            str(d0_ty),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    elif (al_equal(opstr, "l.xchg") or al_equal(opstr, "l.xadd")):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else str(d0_ty))
        rem = (tail(args) if al_truthy(has_ty) else args)
        if (al_equal(mty, "b1") or
            al_equal(mty, "i8") or
            al_equal(mty, "i16") or
            al_equal(mty, "i32") or
            al_equal(mty, "f32")):
            return xa_be_x64_emit_sub64_atomic(
                ("xchg" if al_equal(opstr, "l.xchg") else "xadd"),
                mty,
                dsts,
                rem,
                loc_map,
                vmap,
                fr,
                data_map,
                st
            )
        else:
            op_base = nth(0, rem)
            op_off = nth(1, rem)
            op_val = nth(2, rem)
            dg = xa_be_x64_op_gpr_id(d0_xloc)
            t0 = (dg if (dg >= 0) else xa_be_x64_pick_gpr_temp(None))
            tmp0 = xa_be_x64_fr_tmp0(fr)
            lck_op = (73 if al_equal(opstr, "l.xchg") else 72)
            s0 = (xa_be_x64_emit([3, 5, tmp0, t0], st) if (dg < 0) else st)
            s1 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_x64_store_gpr(d0_xloc, t0, __th_4)
                                    )(xa_be_x64_emit([lck_op, 11, 0, t0], __th_3))
                            )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1))
            )(s0)
            if (dg < 0):
                return xa_be_x64_emit([2, t0, 5, tmp0], s1)
            else:
                return s1
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.z*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_lz(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.zext"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        sty = str(xa_air_v_op_type(src_op, valtbl))
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        st1 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, st)
        __th_1 = (xa_be_x64_wrap_reg_width(r_d, sty, None, st1) if (not al_equal(sty, "b1")) else (st1 if al_truthy(xa_air_opt_l_cmp_result_p(src_op, valtbl)) else xa_be_x64_emit([31, r_d, 1], st1)))
        __th_2 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_1)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.u*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_lu(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.ult"):
        return xa_be_x64_emit_cmp_b1("b", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.ule"):
        return xa_be_x64_emit_cmp_b1("be", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.ugt"):
        return xa_be_x64_emit_cmp_b1("a", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.uge"):
        return xa_be_x64_emit_cmp_b1("ae", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "l.udiv") or al_equal(opstr, "l.urem")):
        return xa_be_x64_leaf_tag_div(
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
    elif al_equal(opstr, "l.umulh"):
        return xa_be_x64_emit_mul_wide(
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
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# Signed x86-64 idiv body with INT64_MIN/-1 guard (skipped only for i64 with a non-INT64_MIN normalized immediate).
def xa_be_x64_emit_divrem_signed(rem_p, wty, dst_xloc, op_a, st1):
    res_r = (2 if al_truthy(rem_p) else 0)
    no_min_ovf = (
        al_equal(wty, "i64") and
        (
            al_eq(xa_air_v_op_tag(op_a), sym("imm-i")) and
            (
                numberp(xa_air_v_op_arg1(op_a)) and
                (
                    al_bool((not f64p(xa_air_v_op_arg1(op_a)))) and
                    al_bool((not al_num_eq(xa_air_opt_kb_wrap(xa_air_v_op_arg1(op_a)), -9223372036854775808)))
                )
            )
        )
    )
    st2 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_wrap_reg_width(res_r, wty, True, __th_3)
                        )(xa_be_x64_emit([66, 11], __th_2))
                )(xa_be_x64_emit([52], __th_1))
        )(st1)
        if al_truthy(no_min_ovf)
        else (
            lambda l1:
                (
                    lambda lok:
                        (
                            lambda l2:
                                (
                                    lambda ldn:
                                        (
                                            lambda __th_1:
                                                (
                                                    lambda __th_2:
                                                        (
                                                            lambda __th_3:
                                                                (
                                                                    lambda __th_4:
                                                                        (
                                                                            lambda __th_5:
                                                                                (
                                                                                    lambda __th_6:
                                                                                        (
                                                                                            lambda __th_7:
                                                                                                (
                                                                                                    lambda __th_8:
                                                                                                        (
                                                                                                            lambda __th_9:
                                                                                                                (
                                                                                                                    lambda __th_10:
                                                                                                                        (
                                                                                                                            lambda __th_11:
                                                                                                                                (
                                                                                                                                    lambda __th_12:
                                                                                                                                        xa_be_x64_wrap_reg_width(res_r, wty, True, __th_12)
                                                                                                                                )(xa_be_x64_emit([0, ldn], __th_11))
                                                                                                                        )(xa_be_x64_emit([66, 11], __th_10))
                                                                                                                )(xa_be_x64_emit([52], __th_9))
                                                                                                        )(xa_be_x64_emit([0, lok], __th_8))
                                                                                                )(xa_be_x64_emit([7, ldn], __th_7))
                                                                                        )(xa_be_x64_emit([4, res_r, (0 if al_truthy(rem_p) else -9223372036854775808)], __th_6))
                                                                                )(xa_be_x64_emit([5, "ne", lok], __th_5))
                                                                        )(xa_be_x64_emit([22, 0, 2], __th_4))
                                                                )(xa_be_x64_emit([4, 2, -9223372036854775808], __th_3))
                                                        )(xa_be_x64_emit([5, "ne", lok], __th_2))
                                                )(xa_be_x64_emit([10, 11, -1], __th_1))
                                        )(tail(l2))
                                )(head(l2))
                        )(xa_be_x64_new_lbl(".Ldivdn_", tail(l1)))
                )(head(l1))
        )(xa_be_x64_new_lbl(".Ldivok_", st1))
    )
    return xa_be_x64_store_gpr(dst_xloc, res_r, st2)

# `l.p*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_lp(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.ptr.add"):
        return xa_be_x64_emit_alu_gpr(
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
    elif al_equal(opstr, "l.ptr.to.i64"):
        return xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "l.popcnt"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        dty = str(d0_ty)
        op_a = head(args)
        ag = (
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
            if (al_truthy(xa_be_x64_w64_p(dty)) and al_eq(xa_air_v_op_tag(op_a), sym("var")))
            else -1
        )
        if (ag >= 0):
            __th_1 = st
            __th_2 = xa_be_x64_emit([69, r_d, ag], __th_1)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        else:
            s0 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, st)
            s1 = (xa_be_x64_emit([31, 11, 255], s0) if al_equal(dty, "i8") else (xa_be_x64_emit([31, 11, 65535], s0) if al_equal(dty, "i16") else (xa_be_x64_emit([56, 11, 11], s0) if al_equal(dty, "i32") else s0)))
            __th_1 = s1
            __th_2 = xa_be_x64_emit([69, r_d, 11], __th_1)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.n*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_ln(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.ne"):
        return xa_be_x64_emit_cmp_b1("ne", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.not"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([62, r_d], __th_2)
        __th_4 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_3)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    elif al_equal(opstr, "l.neg"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([61, r_d], __th_2)
        __th_4 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_3)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.t*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_lt(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.tag"):
        op_a = nth(0, args)
        tg = xa_air_v_op_arg1(nth(1, args))
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 11)
        ag = (
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
            if al_eq(xa_air_v_op_tag(op_a), sym("var"))
            else -1
        )
        if al_num_eq(tg, 0):
            return xa_be_x64_move_op_to_xloc(d0_xloc, op_a, loc_map, vmap, fr, None, data_map, st)
        elif ((ag >= 0) and (not al_num_eq(r_d, ag)) and al_truthy(xa_be_x64_i32_fits(tg))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([14, r_d, ag, tg], __th_1)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([11, r_d, tg], __th_2)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    elif al_equal(opstr, "l.tc.load"):
        return xa_be_x64_emit_tc_load(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.tc.store"):
        return xa_be_x64_emit_tc_store(args, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.trunc"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        if al_eq(xa_air_v_op_tag(src_op), sym("imm-i")):
            __th_1 = st
            __th_2 = xa_be_x64_emit([4, r_d, xa_be_x64_fold_trunc_imm(xa_air_v_op_arg1(src_op), str(d0_ty))], __th_1)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_2)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.s*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_ls(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if (al_equal(opstr, "l.store") or al_equal(opstr, "l.store.vol")):
        return xa_be_x64_emit_store(args, None, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.sub"):
        return xa_be_x64_emit_alu_gpr(
            24,
            12,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            str(d0_ty),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    elif al_equal(opstr, "l.shl"):
        return xa_be_x64_emit_shift(
            34,
            57,
            "shl",
            str(d0_ty),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    elif al_equal(opstr, "l.shr"):
        return xa_be_x64_emit_shift(
            35,
            58,
            "shr",
            str(d0_ty),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    elif al_equal(opstr, "l.sar"):
        return xa_be_x64_emit_shift(
            36,
            67,
            "sar",
            str(d0_ty),
            d0_xloc,
            nth(0, args),
            nth(1, args),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    elif al_equal(opstr, "l.storex"):
        return xa_be_x64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.store.wb"):
        return xa_be_x64_emit_store_wb(args, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.select"):
        return xa_be_x64_emit_select(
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
    elif al_equal(opstr, "l.sym.addr"):
        lbl = str(xa_air_v_op_arg1(nth(0, args)))
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_emit([15, r_d, lbl], __th_1)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    elif al_equal(opstr, "l.sext"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        sty = str(xa_air_v_op_type(src_op, valtbl))
        w = (8 if al_equal(sty, "i8") else (16 if al_equal(sty, "i16") else (32 if al_equal(sty, "i32") else 0)))
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 11)
        sg = (
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr))
            if al_eq(xa_air_v_op_tag(src_op), sym("var"))
            else -1
        )
        if (w > 0):
            if (sg >= 0):
                __th_1 = st
                __th_2 = xa_be_x64_emit([145, w, r_d, sg], __th_1)
                return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
            else:
                __th_1 = st
                __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1)
                __th_3 = xa_be_x64_emit([145, w, r_d, r_d], __th_2)
                return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        else:
            return xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
    elif (al_equal(opstr, "l.sub.ovf") or al_equal(opstr, "l.sub.c")):
        d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
        return xa_be_x64_emit_alu_ovf(
            24,
            ("b" if al_equal(opstr, "l.sub.c") else "o"),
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
    elif (al_equal(opstr, "l.sdiv") or al_equal(opstr, "l.srem")):
        return xa_be_x64_leaf_tag_div(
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
    elif (al_equal(opstr, "l.store.rel") or al_equal(opstr, "l.store.sc")):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else "i64")
        rem = (tail(args) if al_truthy(has_ty) else args)
        if al_equal(mty, "i16"):
            return xa_be_x64_emit_sub64_atomic("store", "i16", None, rem, loc_map, vmap, fr, data_map, st)
        else:
            return xa_be_x64_emit_store(args, al_equal(opstr, "l.store.sc"), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.sys"):
        sys_regs = ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"]
        a0 = head(args)
        sys_args = (
            (
                lambda sname:
                    (
                        lambda snum:
                            (
                                raise_err(("Unknown Linux x86-64 syscall name in l.sys: " + sname))
                                if (snum is None)
                                else cons([sym("imm-i"), snum], tail(args))
                            )
                    )(xa_be_x64_sys_num(sname))
            )(string_downcase(xa_air_v_op_arg1(a0)))
            if al_eq(xa_air_v_op_tag(a0), sym("imm-sym"))
            else args
        )
        sp = xa_be_x64_mv_reg_pairs_typed(sys_args, sys_regs, None, loc_map, vmap, None, None)
        movs = (None if (head(sp) is None) else xa_air_ra_resolve_parcopy(head(sp), "r11"))
        __th_1 = (
            raise_err(("Syscall parcopy error: " + nth(1, movs)))
            if (pairp(movs) and al_eq(head(movs), sym("err")))
            else xa_be_x64_emit_parcopy_movs(movs, fr, st)
        )
        __th_2 = xa_be_x64_load_imm_typed_args(tail(sp), loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_x64_emit([53], __th_2)
        return xa_be_x64_store_gpr(d0_xloc, 0, __th_3)
    elif al_equal(opstr, "l.spin-hint"):
        return xa_be_x64_emit([75], st)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.a*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_la(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "l.add"):
        return xa_be_x64_emit_alu_gpr(
            23,
            11,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            str(d0_ty),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    elif al_equal(opstr, "l.and"):
        return xa_be_x64_emit_alu_gpr(
            26,
            31,
            d0_xloc,
            nth(0, args),
            nth(1, args),
            str(d0_ty),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    elif al_equal(opstr, "l.alloc"):
        return xa_be_x64_emit_alloc(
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
    elif al_equal(opstr, "l.addr"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([31, r_d, -8], __th_2)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    elif (al_equal(opstr, "l.add.ovf") or al_equal(opstr, "l.add.c")):
        d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
        return xa_be_x64_emit_alu_ovf(
            23,
            ("b" if al_equal(opstr, "l.add.c") else "o"),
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
    elif al_equal(opstr, "l.alloc.fill"):
        return xa_be_x64_emit_alloc(
            d0_xloc,
            args,
            xa_air_inst_attrs(ins),
            True,
            valtbl,
            loc_map,
            vmap,
            fr,
            data_map,
            None,
            st
        )
    elif al_equal(opstr, "l.alloca"):
        dname = str(xa_air_v_dst_name(d0))
        aoff = xa_be_x64_fr_alloca_map(fr).get(dname)
        if (aoff is None):
            raise RuntimeError(("Missing alloca frame slot for: " + dname))
        else:
            eff_off = (xa_be_x64_fr_alloca_base(fr) + aoff)
            dg = xa_be_x64_op_gpr_id(d0_xloc)
            r_d = (dg if (dg >= 0) else 11)
            st1 = (
                xa_be_x64_emit([14, r_d, 5, eff_off], st)
                if al_truthy(xa_be_x64_i32_fits(eff_off))
                else (
                    lambda __th_1:
                        (lambda __th_2: xa_be_x64_emit([23, r_d, 5], __th_2))(xa_be_x64_emit([4, r_d, eff_off], __th_1))
                )(st)
            )
            return xa_be_x64_store_gpr(d0_xloc, r_d, st1)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `l.l*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_ll(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if (al_equal(opstr, "l.load") or al_equal(opstr, "l.load.imm")):
        return xa_be_x64_emit_load(d0_xloc, args, d0_ty, None, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.loadx"):
        return xa_be_x64_emit_loadx(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.lt"):
        return xa_be_x64_emit_cmp_b1("l", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.le"):
        return xa_be_x64_emit_cmp_b1("le", d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "l.load.vol") or al_equal(opstr, "l.load.acq") or al_equal(opstr, "l.load.sc")):
        return xa_be_x64_emit_load(
            d0_xloc,
            args,
            d0_ty,
            (al_equal(opstr, "l.load.acq") or al_equal(opstr, "l.load.sc")),
            loc_map,
            vmap,
            fr,
            data_map,
            st
        )
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `v` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_v(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    fast = xa_be_x64_emit_v_fast(opstr, args, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st)
    if (not (fast is None)):
        return fast
    elif (al_equal(opstr, "v.pack") and al_truthy(xa_be_x64_wide_ty_p(d0_ty))):
        rem = (tail(args) if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) else args)
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        ax = (xa_be_x64_v_op_xid(nth(0, rem), loc_map, vmap, fr) if pairp(rem) else -1)
        bx = (
            xa_be_x64_v_op_xid(nth(1, rem), loc_map, vmap, fr)
            if (pairp(rem) and pairp(tail(rem)))
            else -1
        )
        if ((dx >= 0) and (ax >= 0) and (bx >= 0)):
            return xa_be_x64_emit([257, dx, ax, bx, 1], st)
        else:
            raise RuntimeError(("x64 SIMD: 256-bit v.pack requires register-resident vectors: dst " + format_sexp(d0_xloc)))
    elif (al_equal(opstr, "v.extract") and
        al_truthy(xa_be_x64_v_wide_inst_p(opstr, args, d0_ty, valtbl)) and
        pairp(d0_ty) and
        al_eq(head(d0_ty), sym("vec")) and
        al_num_eq(xa_be_x64_v_bytes(d0_ty), 16) and
        al_truthy((
            lambda rem:
                (
                    lambda sx:
                        (
                            lambda k:
                                (al_bool((sx >= 0)) and (al_bool(al_num_eq(k, 0)) or al_bool(al_num_eq(k, 1))))
                        )((xa_air_v_op_arg1(nth(1, rem)) if (pairp(rem) and pairp(tail(rem))) else -1))
                )((xa_be_x64_v_op_xid(nth(0, rem), loc_map, vmap, fr) if pairp(rem) else -1))
        )((tail(args) if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) else args)))):
        rem = (tail(args) if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) else args)
        sx = xa_be_x64_v_op_xid(nth(0, rem), loc_map, vmap, fr)
        k = xa_air_v_op_arg1(nth(1, rem))
        if al_num_eq(k, 0):
            return xa_be_x64_store_xmm(d0_xloc, sx, fr, st)
        else:
            tx = xa_be_x64_pick_xmm_temp(fr, [sx])
            tmp0 = xa_be_x64_fr_tmp0(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp0, tx, __th_1)
            __th_3 = xa_be_x64_emit([112, tx, sx, 1], __th_2)
            __th_4 = xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
            return xa_be_x64_emit_xmm_tmp_rest(fr, tx, 5, tmp0, __th_4)
    elif al_truthy(xa_be_x64_v_wide_inst_p(opstr, args, d0_ty, valtbl)):
        raise RuntimeError(("x64 SIMD: 256-bit " + (opstr + (" has no lowering for these operands (it needs register-resident vectors and a supported op and lane type): dst " + (format_sexp(d0_xloc) + (" args " + format_sexp(args)))))))
    elif al_equal(opstr, "v.load"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        rem = (tail(args) if al_truthy(has_ty) else args)
        return xa_be_x64_emit_v_load(d0_xloc, d0_ty, rem, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "v.store"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        rem = (tail(args) if al_truthy(has_ty) else args)
        vty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else xa_air_v_op_type(nth(2, rem), valtbl))
        return xa_be_x64_emit_v_store(vty, rem, loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "v.add") or
        al_equal(opstr, "v.sub") or
        al_equal(opstr, "v.mul") or
        al_equal(opstr, "v.min") or
        al_equal(opstr, "v.max") or
        al_equal(opstr, "v.cmpeq") or
        al_equal(opstr, "v.cmpgt") or
        al_equal(opstr, "v.div")):
        return xa_be_x64_emit_v_binop(opstr, d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "v.sqrt"):
        return xa_be_x64_emit_v_sqrt_mem(d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "v.sdot"):
        return xa_be_x64_emit_vsdot(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "v.f16.widen") or al_equal(opstr, "v.f16.narrow")):
        return xa_be_x64_emit_f16(ins, d0_xloc, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "v.fma"):
        return xa_be_x64_emit_v_fma(ins, d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "v.umulhs") or al_equal(opstr, "v.shr") or al_equal(opstr, "v.shl")):
        return xa_be_x64_emit_v_i32_ext(opstr, d0_xloc, d0_ty, args, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "v.movemask"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        return xa_be_x64_emit_v_movemask(d0_xloc, src_op, valtbl, loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "v.pack") or al_equal(opstr, "v.packh")):
        rem = (tail(args) if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) else args)
        return xa_be_x64_emit_xmm_binop_ex(
            (102 if al_equal(opstr, "v.packh") else 101),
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
            True
        )
    elif al_equal(opstr, "v.broadcast"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        return xa_be_x64_emit_v_broadcast(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "v.reduce"):
        return xa_be_x64_emit_v_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "v.or") or al_equal(opstr, "v.and") or al_equal(opstr, "v.xor")):
        return xa_be_x64_emit_xmm_binop_ex(
            (83 if al_equal(opstr, "v.or") else (195 if al_equal(opstr, "v.and") else 168)),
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
            True
        )
    elif al_equal(opstr, "v.widen"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        return xa_be_x64_emit_v_widen_mem(src_op, d0_xloc, d0_ty, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "v.extract"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        rem = (tail(args) if al_truthy(has_ty) else args)
        src_op = nth(0, rem)
        k = xa_air_v_op_arg1(nth(1, rem))
        s_xloc = (
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr)
            if al_eq(xa_air_v_op_tag(src_op), sym("var"))
            else None
        )
        sx = (-1 if (s_xloc is None) else xa_be_x64_op_xmm_id(s_xloc))
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        f64_p = (al_equal(str(d0_ty), "f64") and (al_bool(al_num_eq(k, 0)) or al_bool(al_num_eq(k, 1))))
        if (al_truthy(f64_p) and al_num_eq(k, 0) and (sx >= 0)):
            return xa_be_x64_store_xmm(d0_xloc, sx, fr, st)
        elif (al_truthy(f64_p) and
            pairp(s_xloc) and
            (al_eq(head(s_xloc), sym("mem")) or al_eq(head(s_xloc), sym("mem-simd"))) and
            numberp(tail(s_xloc)) and
            (dx >= 0)):
            return xa_be_x64_emit([95, dx, 5, al_wrap((tail(s_xloc) + al_wrap((k * 8))))], st)
        elif (al_truthy(f64_p) and
            pairp(s_xloc) and
            (al_eq(head(s_xloc), sym("mem")) or al_eq(head(s_xloc), sym("mem-simd"))) and
            numberp(tail(s_xloc)) and
            al_truthy(xa_be_x64_xmm_free_p(fr, 15))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([95, 15, 5, al_wrap((tail(s_xloc) + al_wrap((k * 8))))], __th_1)
            return xa_be_x64_store_xmm(d0_xloc, 15, fr, __th_2)
        elif (al_truthy(f64_p) and
            al_num_eq(k, 1) and
            (sx >= 0) and
            (dx < 0) and
            al_truthy(xa_be_x64_xmm_free_p(fr, 15))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([152, 15, sx], __th_1)
            __th_3 = xa_be_x64_emit([102, 15, 15], __th_2)
            return xa_be_x64_store_xmm(d0_xloc, 15, fr, __th_3)
        else:
            return xa_be_x64_emit_v_extract_mem(src_op, k, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, data_map, st)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# `h` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap.
def xa_be_x64_lower_inst_op_h(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    if al_equal(opstr, "h.const"):
        return xa_be_x64_store_const_xloc(d0_xloc, head(args), True, data_map, st)
    elif al_equal(opstr, "h.refine"):
        return xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "h.clo.new"):
        return xa_be_x64_emit_clo_new(d0_xloc, args, ctx[0], loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "h.mv.call"):
        return xa_be_x64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
    elif al_equal(opstr, "h.arena.enter"):
        return xa_be_x64_emit([9, "rt_arena_enter"], st)
    elif al_equal(opstr, "h.arena.exit"):
        return xa_be_x64_emit_arena_exit(dsts, args, ipos, ctx[5], loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "h.catch.enter"):
        return xa_be_x64_emit_catch_enter(args, ctx[6], ctx[7], st)
    elif al_equal(opstr, "h.catch.exit"):
        __th_1 = st
        __th_2 = xa_be_x64_emit([70, 11, 208], __th_1)
        __th_3 = xa_be_x64_emit([2, 11, 11, 0], __th_2)
        __th_4 = xa_be_x64_emit([71, 208, 11], __th_3)
        return xa_be_x64_emit([163, 11, 11], __th_4)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# Emit zero-scrubs for caller-saved MV regs rcx(1)/rdx(2)/r8(8) not holding any live handler param in `xlocs`.
def xa_be_x64_scrub_unused_mv_regs(xlocs, lives, mask, st):
    if (xlocs is None):
        st1 = (xa_be_x64_emit([163, 1, 1], st) if al_num_eq((mask & 2), 0) else st)
        st2 = (xa_be_x64_emit([163, 2, 2], st1) if al_num_eq((mask & 4), 0) else st1)
        if al_num_eq((mask & 256), 0):
            return xa_be_x64_emit([163, 8, 8], st2)
        else:
            return st2
    else:
        g = (xa_be_x64_op_gpr_id(head(xlocs)) if al_truthy(head(lives)) else -1)
        return xa_be_x64_scrub_unused_mv_regs(tail(xlocs), tail(lives), ((mask | al_wrap((1 << (g & 63)))) if (g >= 0) else mask), st)

# `c` dispatch arm extracted from `xa-be-x64-lower-inst-op` (argument setup, call, results; see
# `xa-be-x64-lower-inst-op-c` for the cold-block save plan around it).
def xa_be_x64_lower_call_op(ins, ctx, st, opstr, args, dsts, data_map, loc_map, vmap, fr, valtbl):
    rdsts = xa_be_x64_mv_live_dsts(dsts, ctx[8])
    if (al_equal(opstr, "call") or al_equal(opstr, "call.u")):
        cname = xa_air_v_callee_name(args)
        flbl = xa_be_x64_fn_lbl(cname, ctx[0])
        exact_p = (
            al_bool((xa_list_len(rdsts) > 1)) and
            al_bool((not (xa_air_v_get_attr(xa_air_inst_attrs(ins), "mv-exact") is None)))
        )
        st0 = (
            xa_be_x64_emit([150, 224, 0], st)
            if ((xa_list_len(rdsts) > 1) and (not al_truthy(exact_p)))
            else st
        )
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([9, flbl], __th_2)
                )(xa_be_x64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1))
        )(st0)
        if al_truthy(exact_p):
            return xa_be_x64_emit_recv_exact(rdsts, loc_map, vmap, fr, st1)
        else:
            return xa_be_x64_mv_post_clear(dsts, rdsts, xa_be_x64_emit_recv_results(rdsts, loc_map, vmap, fr, st1))
    elif al_equal(opstr, "call.rt"):
        td = (ctx[13] if (al_len(ctx) > 13) else None)
        flm = ctx[0]
        acr_mode = al_or(
            xa_cmod_acr_preempt_p(nth(2, st)),
            lambda: (mapp(flm) and (al_bool(("__acr_b_self" in flm)) or al_bool(("rt_acr_gc_run" in flm))))
        )
        a1 = (
            cons([sym("imm-sym"), "rt_x64_sys_time_ns"], tail(args))
            if ((td is None) and
                (not al_truthy(acr_mode)) and
                al_equal(xa_air_v_callee_name(args), "rt_b_sys_time_ns"))
            else args
        )
        return xa_be_x64_mv_post_clear(
            dsts,
            rdsts,
            xa_be_x64_emit_call_rt(rdsts, a1, loc_map, vmap, fr, valtbl, data_map, st)
        )
    elif al_equal(opstr, "call.ext"):
        td = (ctx[13] if (al_len(ctx) > 13) else None)
        return xa_be_x64_emit_call_ext_td(dsts, args, loc_map, vmap, fr, valtbl, data_map, td, st)
    elif al_equal(opstr, "call.ext.raw"):
        td = (ctx[13] if (al_len(ctx) > 13) else None)
        return xa_be_x64_emit_call_ext_raw_td(dsts, args, loc_map, vmap, fr, valtbl, data_map, td, st)
    elif al_equal(opstr, "call.clo"):
        return xa_be_x64_mv_post_clear(
            dsts,
            rdsts,
            (
                xa_be_x64_emit_call_clo_raw(rdsts, args, loc_map, vmap, fr, valtbl, data_map, st)
                if al_truthy(xa_air_v_has_attr_p(xa_air_inst_attrs(ins), "raw-direct"))
                else xa_be_x64_emit_call_clo(rdsts, args, loc_map, vmap, fr, valtbl, data_map, st)
            )
        )
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# Count 64-bit integer multiply nodes in Mode-4 prep DAG `tdag` (`0..n-1`).
def xa_be_x64_lf_prep_mul_cnt(tdag, i: int, n: int, acc: int) -> int:
    if (i >= n):
        return acc
    else:
        nd = al_vec_ref(tdag, i)
        return xa_be_x64_lf_prep_mul_cnt(tdag, al_wrap((i + 1)), n, (al_wrap((acc + 1)) if (al_eq(head(nd), sym("bin")) and al_eq(nth(1, nd), sym("mul"))) else acc))

# Prepend 4 forward scalar lanes loading `[base + u-idx + disp + 8*j]` followed by `lane0` onto reversed `acc`.
# local
def xa_be_x64_lf_sc32_lanes(dst, base, u_idx, disp, lane0, j: int, acc):
    if (j >= 4):
        return acc
    else:
        return xa_be_x64_lf_sc32_lanes(dst, base, u_idx, disp, lane0, al_wrap((j + 1)), xa_rev_prepend(lane0, cons([187, dst, base, u_idx, (disp + al_wrap((8 * j)))], acc)))

# Build a 4x-unrolled scalar untagged byte-index IV loop for Mode-4 serial-mul folds whose prep DAG has <= 2 muls.
# Runs at the exact serial fold latency floor without 256-bit cross-domain extract or per-lane `sar` overhead.
def xa_be_x64_lf_build_sc32(lh, lf, u_idx, exit_live, orig_rev, cmod):
    kind = nth(0, lf)
    cnt = nth(1, lf)
    lim = nth(2, lf)
    idx_r = nth(3, lf)
    step = nth(4, lf)
    base = nth(5, lf)
    disp = nth(6, lf)
    dst = nth(15, lf)
    lane0 = nth(16, lf)
    jlr_p = al_eq(kind, sym("jl-r"))
    al = xa_be_x64_avx_alloc_lbls((3 if al_truthy(jlr_p) else 1), cmod, None)
    ls = head(al)
    cm1 = tail(al)
    l_lp = nth(0, ls)
    l_orig = (nth(1, ls) if al_truthy(jlr_p) else None)
    l_done = (nth(2, ls) if al_truthy(jlr_p) else None)
    p0 = [[0, lh]]
    p1 = (
        cons([5, "o", l_orig], cons([11, u_idx, step], cons([1, u_idx, lim], p0)))
        if al_truthy(jlr_p)
        else p0
    )
    p2 = (
        cons([36, u_idx, 3], cons([1, u_idx, cnt], p1))
        if al_num_eq(step, 256)
        else cons([1, u_idx, cnt], p1)
    )
    b0 = cons([0, l_lp], cons([191], p2))
    b1 = xa_be_x64_lf_sc32_lanes(dst, base, u_idx, disp, lane0, 0, b0)
    b2 = cons(
        [5, "l", l_lp],
        cons(
            ([22, cnt, lim] if al_truthy(jlr_p) else [10, cnt, lim]),
            cons([11, cnt, step], cons([11, u_idx, 32], b1))
        )
    )
    e1 = (
        cons([36, idx_r, 3], cons([1, idx_r, cnt], b2))
        if ((idx_r >= 0) and
            al_num_eq(step, 256) and
            (not al_num_eq((exit_live & al_wrap((1 << (idx_r & 63)))), 0)))
        else b2
    )
    if (not al_truthy(jlr_p)):
        return cons(reverse(e1), cm1)
    else:
        sc = cons([0, l_orig], xa_append_fast(xa_be_x64_avx_retarget_sc(orig_rev, l_orig), [[0, l_done]]))
        return cons(xa_rev_prepend(cons([7, l_done], e1), sc), cm1)

# Collect extra invariant operands and mask flags (`oy` for `not`, `zy` for `neg`) needed by Mode-5 `fops`.
# Returns `(list extra-invs need-oy need-zy)` or nil if any op in `fops` is unsupported by 256-bit AVX-512VL+DQ.
# local
def xa_be_x64_st_512_scan_fops(fops, ex, oy, zy):
    if (fops is None):
        return [reverse(ex), oy, zy]
    else:
        f = head(fops)
        op = nth(0, f)
        arg = nth(1, f)
        if al_eq(op, sym("not")):
            return xa_be_x64_st_512_scan_fops(tail(fops), ex, True, zy)
        elif al_eq(op, sym("neg")):
            return xa_be_x64_st_512_scan_fops(tail(fops), ex, oy, True)
        elif (al_eq(op, sym("shl")) or al_eq(op, sym("shr")) or al_eq(op, sym("ror"))):
            if (numberp(arg) and (not f64p(arg)) and (arg >= 0) and (arg <= 63)):
                return xa_be_x64_st_512_scan_fops(tail(fops), ex, oy, zy)
            else:
                return None
        elif (al_eq(op, sym("add")) or
            al_eq(op, sym("sub")) or
            al_eq(op, sym("xor")) or
            al_eq(op, sym("and")) or
            al_eq(op, sym("or")) or
            al_eq(op, sym("mul"))):
            if al_eq(arg, sym("k")):
                return xa_be_x64_st_512_scan_fops(tail(fops), ex, oy, zy)
            elif (pairp(arg) and (al_eq(head(arg), sym("reg")) or al_eq(head(arg), sym("imm")))):
                return xa_be_x64_st_512_scan_fops(tail(fops), (ex if al_truthy(member(arg, ex)) else cons(arg, ex)), oy, zy)
            else:
                return None
        else:
            return None

# Emit a single 256-bit AVX-512VL+DQ binary op (`add/sub/xor/and/or` or `mul` via `op 264 vpmullq`).
# local
def xa_be_x64_st_512_bin(op, d, s1, s2):
    if al_eq(op, sym("mul")):
        return [264, d, s1, s2]
    else:
        return xa_be_x64_avx_v256_bin(op, d, s1, s2)

# Decrement remaining use count of `cid` in Mode-5 AVX-512VL+DQ DAG emission, returning `(cons rem1 free1)`.
# local
def xa_be_x64_st_512_dec(cid, keep_y, tdag, rem, loc, free):
    r1 = al_wrap((al_vec_ref(rem, cid) - 1))
    rem1 = i64_vec_set(rem, cid, r1)
    tag = head(al_vec_ref(tdag, cid))
    if ((not al_eq(tag, sym("inv"))) and
        (not al_eq(tag, sym("iv"))) and
        (not al_eq(tag, sym("acc"))) and
        al_num_eq(r1, 0) and
        (not al_num_eq(al_vec_ref(loc, cid), keep_y))):
        return cons(rem1, cons(al_vec_ref(loc, cid), free))
    else:
        return cons(rem1, free)

# True when DAG node `cid` is a non-pinned temp whose last remaining use is the current op.
# local
def xa_be_x64_st_512_dies_p(cid, tdag, rem):
    tag = head(al_vec_ref(tdag, cid))
    return (
        al_bool((not al_eq(tag, sym("inv")))) and
        (
            al_bool((not al_eq(tag, sym("iv")))) and
            (al_bool((not al_eq(tag, sym("acc")))) and al_bool(al_num_eq(al_vec_ref(rem, cid), 1)))
        )
    )

# Emit 256-bit AVX-512VL+DQ prep DAG nodes `i..n-1` (`vpmullq` for `mul`, `vprolq` for `ror`), or nil on exhaustion.
# local
def xa_be_x64_st_512_dag(i: int, n: int, tdag, rem, loc, inv_ys, oy: int, zy: int, free, acc):
    if (i >= n):
        return [loc, free, acc]
    else:
        nd = al_vec_ref(tdag, i)
        tag = head(nd)
        if al_eq(tag, sym("inv")):
            return xa_be_x64_st_512_dag(al_wrap((i + 1)), n, tdag, rem, i64_vec_set(loc, i, al_vec_ref(inv_ys, nth(1, nd))), inv_ys, oy, zy, free, acc)
        elif al_eq(tag, sym("un")):
            op = nth(1, nd)
            a = nth(2, nd)
            ra = al_vec_ref(loc, a)
            ru = xa_be_x64_st_512_dies_p(a, tdag, rem)
            if ((not al_truthy(ru)) and (free is None)):
                return None
            else:
                d = (ra if al_truthy(ru) else head(free))
                f1 = (free if al_truthy(ru) else tail(free))
                ins = ([113, d, ra, oy] if al_eq(op, sym("not")) else [249, d, zy, ra])
                dr = xa_be_x64_st_512_dec(a, d, tdag, rem, loc, f1)
                return xa_be_x64_st_512_dag(al_wrap((i + 1)), n, tdag, head(dr), i64_vec_set(loc, i, d), inv_ys, oy, zy, tail(dr), cons(ins, acc))
        elif al_eq(tag, sym("sh")):
            op = nth(1, nd)
            a = nth(2, nd)
            k = nth(3, nd)
            ra = al_vec_ref(loc, a)
            ru = xa_be_x64_st_512_dies_p(a, tdag, rem)
            if ((k < 0) or (k > 63) or ((not al_truthy(ru)) and (free is None))):
                return None
            else:
                d = (ra if al_truthy(ru) else head(free))
                f1 = (free if al_truthy(ru) else tail(free))
                a1 = ((acc if al_num_eq(d, ra) else cons([174, d, ra, ra], acc)) if (al_eq(op, sym("ror")) and al_num_eq(k, 0)) else (cons([265, d, ra, al_wrap((64 - k))], acc) if al_eq(op, sym("ror")) else (cons([253, d, ra, k], acc) if al_eq(op, sym("shr")) else cons([254, d, ra, k], acc))))
                dr = xa_be_x64_st_512_dec(a, d, tdag, rem, loc, f1)
                return xa_be_x64_st_512_dag(al_wrap((i + 1)), n, tdag, head(dr), i64_vec_set(loc, i, d), inv_ys, oy, zy, tail(dr), a1)
        elif al_eq(tag, sym("bin")):
            op = nth(1, nd)
            a = nth(2, nd)
            b = nth(3, nd)
            ra = al_vec_ref(loc, a)
            rb = al_vec_ref(loc, b)
            ra_ok = xa_be_x64_st_512_dies_p(a, tdag, rem)
            rb_ok = (xa_be_x64_st_512_dies_p(b, tdag, rem) if (not al_truthy(ra_ok)) else None)
            ru = (ra_ok if al_truthy(ra_ok) else rb_ok)
            if ((not al_truthy(ru)) and (free is None)):
                return None
            else:
                d = (ra if al_truthy(ra_ok) else (rb if al_truthy(rb_ok) else head(free)))
                f1 = (free if al_truthy(ru) else tail(free))
                a1 = cons(xa_be_x64_st_512_bin(op, d, ra, rb), acc)
                d1 = xa_be_x64_st_512_dec(a, d, tdag, rem, loc, f1)
                d2 = xa_be_x64_st_512_dec(b, d, tdag, head(d1), loc, tail(d1))
                return xa_be_x64_st_512_dag(al_wrap((i + 1)), n, tdag, head(d2), i64_vec_set(loc, i, d), inv_ys, oy, zy, tail(d2), a1)
        else:
            return None

# Emit 256-bit AVX-512VL+DQ fold ops `fops` updating 4-lane accumulator `ymm-v` from `res-y`, onto reversed `acc`.
# local
def xa_be_x64_st_512_fops(fops, ymm_v: int, res_y: int, oy: int, zy: int, fm, acc):
    if (fops is None):
        return acc
    else:
        f = head(fops)
        op = nth(0, f)
        arg = nth(1, f)
        a1 = (cons([113, ymm_v, ymm_v, oy], acc) if al_eq(op, sym("not")) else (cons([249, ymm_v, zy, ymm_v], acc) if al_eq(op, sym("neg")) else (cons([254, ymm_v, ymm_v, arg], acc) if al_eq(op, sym("shl")) else (cons([253, ymm_v, ymm_v, arg], acc) if al_eq(op, sym("shr")) else ((acc if al_num_eq(arg, 0) else cons([265, ymm_v, ymm_v, al_wrap((64 - arg))], acc)) if al_eq(op, sym("ror")) else (cons(xa_be_x64_st_512_bin(op, ymm_v, ymm_v, res_y), acc) if al_eq(arg, sym("k")) else cons(xa_be_x64_st_512_bin(op, ymm_v, ymm_v, fm.get(arg)), acc)))))))
        return xa_be_x64_st_512_fops(tail(fops), ymm_v, res_y, oy, zy, fm, a1)

# Assign sequential YMM registers starting at `y` to `ex` invariants, returning `(list fm-map emit-acc next-y)`.
# local
def xa_be_x64_st_512_bcast_ex(ex, y: int, tmp, fm, acc):
    if (ex is None):
        return [fm, acc, y]
    else:
        ic = head(ex)
        a1 = (
            cons([256, y, y], cons([259, y, tail(ic)], acc))
            if al_eq(head(ic), sym("reg"))
            else cons([256, y, y], cons([259, y, tmp], cons([4, tmp, tail(ic)], acc)))
        )
        return xa_be_x64_st_512_bcast_ex(tail(ex), al_wrap((y + 1)), tmp, map_put(fm, ic, y), a1)

# Emit `ns` 32-byte stripes of pure 256-bit AVX-512VL+DQ prep + fold onto reversed `acc`.
# local
def xa_be_x64_st_512_stripes(base, u_idx, disp, ns: int, dag_rev, ymm_v: int, res_y: int, oy: int, zy: int, fm, fops, acc):
    a0 = xa_append_fast(dag_rev, cons([210, 0, base, u_idx, disp, 0, 3], acc))
    a1 = xa_be_x64_st_512_fops(fops, ymm_v, res_y, oy, zy, fm, a0)
    if (ns <= 1):
        return a1
    else:
        return xa_be_x64_st_512_stripes(base, u_idx, (disp + 32), al_wrap((ns - 1)), dag_rev, ymm_v, res_y, oy, zy, fm, fops, a1)

# Wrap an AVX2 Mode-5H result `pp` with an outer `rt_has_avx512vl_dq`-guarded pure 256-bit EVEX 4-lane stripe arm
# using `op 264` (`vpmullq`) and `op 265` (`vprolq`), keeping `pp` intact as the AVX2/scalar fallback.
def xa_be_x64_st_try_avx512(lh, st, exit_live, pp, g_tmp, u_idx, tdag, invs, rtid, u1, need_oy0, need_zy0, fops):
    sf = xa_be_x64_st_512_scan_fops(fops, None, need_oy0, need_zy0)
    if ((sf is None) or (pp is None)):
        return pp
    else:
        ex = nth(0, sf)
        need_oy = nth(1, sf)
        need_zy = nth(2, sf)
        kind = nth(0, st)
        cnt = nth(1, st)
        lim = nth(2, st)
        idx_r = nth(3, st)
        copy_r = nth(4, st)
        step = nth(5, st)
        tgd = nth(6, st)
        ns = nth(7, st)
        base = nth(8, st)
        disp = nth(9, st)
        vs = nth(10, st)
        lim_r = (lim if al_eq(kind, sym("jl-r")) else (tail(lim) if al_eq(kind, sym("jl-m")) else -1))
        ninv = xa_list_len(invs)
        nex = xa_list_len(ex)
        y_ex = al_wrap((2 + ninv))
        y_oy = al_wrap((y_ex + nex))
        oy = (y_oy if al_truthy(need_oy) else -1)
        y_zy = (al_wrap((y_oy + 1)) if al_truthy(need_oy) else y_oy)
        zy = (y_zy if al_truthy(need_zy) else -1)
        ymm_v = (al_wrap((y_zy + 1)) if al_truthy(need_zy) else y_zy)
        if ((ymm_v > 13) or
            (not al_truthy(xa_be_x64_i32_fits((disp + al_wrap((32 * al_wrap((ns - 1))))))))):
            return pp
        else:
            inv_ys = xa_air_list_to_vec(xa_be_x64_st_512_seq(2, ninv, None))
            fys = tail(xa_be_x64_avx_free_list(al_wrap((ymm_v + 1)), None))
            loc0 = i64_vec_set(([-1] * al_len(tdag)), 0, 0)
            dr = xa_be_x64_st_512_dag(1, al_len(tdag), tdag, u1, loc0, inv_ys, oy, zy, fys, None)
            if (dr is None):
                return pp
            else:
                res_y = al_vec_ref(nth(0, dr), rtid)
                dag_rev = nth(2, dr)
                al = xa_be_x64_avx_alloc_lbls(3, tail(pp), None)
                ls = head(al)
                cm1 = tail(al)
                l_512 = nth(0, ls)
                l_avx2 = nth(1, ls)
                l_done = nth(2, ls)
                a0 = [[0, lh]]
                a1 = (cons(
                    [5, "o", l_avx2],
                    cons(
                        [11, g_tmp, step],
                        cons([5, "ge", l_avx2], cons([22, cnt, g_tmp], cons([2, g_tmp, 5, head(lim)], a0)))
                    )
                ) if al_eq(kind, sym("jl-m")) else (cons(
                    [5, "o", l_avx2],
                    cons([11, g_tmp, step], cons([1, g_tmp, lim], cons([5, "ge", l_avx2], cons([22, cnt, lim], a0))))
                ) if al_eq(kind, sym("jl-r")) else cons([5, "ge", l_avx2], cons([10, cnt, lim], a0))))
                a2 = cons(
                    [5, "l", l_avx2],
                    cons(
                        [10, g_tmp, al_wrap((4 * step))],
                        cons(
                            [5, "o", l_avx2],
                            cons(
                                [24, g_tmp, cnt],
                                cons(
                                    ([2, g_tmp, 5, head(lim)] if al_eq(kind, sym("jl-m")) else ([1, g_tmp, lim] if al_eq(kind, sym("jl-r")) else [4, g_tmp, lim])),
                                    a1
                                )
                            )
                        )
                    )
                )
                p0 = cons([5, "e", l_avx2], cons([28, g_tmp, g_tmp], cons([16, g_tmp, "rt_has_avx512vl_dq"], a2)))
                p1 = xa_be_x64_avx_emit_consts(invs, 0, inv_ys, {}, u_idx, p0)
                exr = xa_be_x64_st_512_bcast_ex(ex, y_ex, u_idx, {}, p1)
                fm = nth(0, exr)
                p2 = xa_be_x64_avx_emit_v256_masks([None, None, oy, zy, None, None, None, None, None, None], nth(1, exr))
                p3 = cons(
                    [257, ymm_v, ymm_v, 0, 1],
                    cons(
                        [252, 0, 0, 1],
                        cons(
                            [259, 1, nth(3, vs)],
                            cons(
                                [259, 0, nth(2, vs)],
                                cons([252, ymm_v, ymm_v, 0], cons([259, 0, nth(1, vs)], cons([259, ymm_v, nth(0, vs)], p2)))
                            )
                        )
                    )
                )
                p4 = (cons([2, lim_r, 5, head(lim)], p3) if al_eq(kind, sym("jl-m")) else p3)
                p5 = (
                    cons([36, u_idx, 3], cons([1, u_idx, cnt], p4))
                    if al_truthy(tgd)
                    else cons([1, u_idx, cnt], p4)
                )
                b0 = cons([0, l_512], cons([191], p5))
                b1 = xa_be_x64_st_512_stripes(base, u_idx, disp, ns, dag_rev, ymm_v, res_y, oy, zy, fm, fops, b0)
                b2 = cons(
                    [5, "l", l_512],
                    cons(
                        ([10, cnt, lim] if al_eq(kind, sym("jl-i")) else [22, cnt, lim_r]),
                        cons([11, cnt, step], cons([11, u_idx, al_wrap((32 * ns))], b1))
                    )
                )
                e0 = cons(
                    [260, nth(3, vs), 1],
                    cons(
                        [255, 1, 0, 238],
                        cons(
                            [260, nth(2, vs), 0],
                            cons(
                                [260, nth(1, vs), 1],
                                cons([255, 1, ymm_v, 238], cons([260, nth(0, vs), ymm_v], cons([258, 0, ymm_v, 1], b2)))
                            )
                        )
                    )
                )
                e1 = cons([105], e0)
                e2 = (
                    cons([1, copy_r, cnt], e1)
                    if ((copy_r >= 0) and (not al_num_eq((exit_live & al_wrap((1 << (copy_r & 63)))), 0)))
                    else e1
                )
                e3 = (
                    cons([36, idx_r, 3], cons([1, idx_r, cnt], e2))
                    if ((idx_r >= 0) and (not al_num_eq((exit_live & al_wrap((1 << (idx_r & 63)))), 0)))
                    else e2
                )
                fb = cons([0, l_avx2], xa_append_fast(tail(head(pp)), [[0, l_done]]))
                return cons(xa_rev_prepend(cons([7, l_done], e3), fb), cm1)

# Build sequential integer list `[start, start + cnt)` in forward order.
# local
def xa_be_x64_st_512_seq(start: int, cnt: int, acc):
    if (cnt <= 0):
        return reverse(acc)
    else:
        return xa_be_x64_st_512_seq(al_wrap((start + 1)), al_wrap((cnt - 1)), cons(start, acc))

# Match 3-instruction 64-bit bit-test `(l.shr M idx) + (l.and _ 1) + (l.eq/ne _ 0)` or
# `(l.shl 1 idx) + (l.and M _) + (l.eq/ne _ 0)` into `(list cc mask-op idx-op)` for `bt r64, r64`, or nil.
def xa_be_x64_bt_test_info(prev2, prev1, last_ins, use_cnt_m, loc_map, vmap, fr):
    lop = str(xa_air_inst_op(last_ins))
    p1op = str(xa_air_inst_op(prev1))
    p2op = str(xa_air_inst_op(prev2))
    if (not ((al_equal(lop, "l.eq") or al_equal(lop, "l.ne")) and
        al_equal(p1op, "l.and") and
        (al_equal(p2op, "l.shr") or al_equal(p2op, "l.shl")) and
        (not (fr is None)))):
        return None
    else:
        la = xa_air_inst_args(last_ins)
        tname = (xa_air_v_op_arg1(nth(0, la)) if (al_eq(xa_air_v_op_tag(nth(0, la)), sym("var")) and al_equal(nth(1, la), [sym("imm-i"), 0])) else (xa_air_v_op_arg1(nth(1, la)) if (al_eq(xa_air_v_op_tag(nth(1, la)), sym("var")) and al_equal(nth(0, la), [sym("imm-i"), 0])) else None))
        p1d = xa_air_inst_dsts(prev1)
        p2d = xa_air_inst_dsts(prev2)
        if ((tname is None) or
            (not al_equal(xa_be_x64_use_cnt(use_cnt_m, tname), 1)) or
            (not (pairp(p1d) and
                (tail(p1d) is None) and
                al_equal(xa_air_v_dst_name(head(p1d)), tname) and
                al_truthy(xa_be_x64_w64_p(str(xa_air_v_param_type(head(p1d))))))) or
            (not (pairp(p2d) and
                (tail(p2d) is None) and
                al_truthy(xa_be_x64_w64_p(str(xa_air_v_param_type(head(p2d)))))))):
            return None
        else:
            sn = xa_air_v_dst_name(head(p2d))
            p1a = xa_air_inst_args(prev1)
            p2a = xa_air_inst_args(prev2)
            mi = (None if (not al_equal(xa_be_x64_use_cnt(use_cnt_m, sn), 1)) else (cons(nth(0, p2a), nth(1, p2a)) if (al_equal(p2op, "l.shr") and
                ((al_eq(xa_air_v_op_tag(nth(0, p1a)), sym("var")) and
                        al_equal(xa_air_v_op_arg1(nth(0, p1a)), sn) and
                        al_equal(nth(1, p1a), [sym("imm-i"), 1])) or
                    (al_eq(xa_air_v_op_tag(nth(1, p1a)), sym("var")) and
                        al_equal(xa_air_v_op_arg1(nth(1, p1a)), sn) and
                        al_equal(nth(0, p1a), [sym("imm-i"), 1])))) else (cons(nth(1, p1a), nth(1, p2a)) if (al_equal(p2op, "l.shl") and
                al_equal(nth(0, p2a), [sym("imm-i"), 1]) and
                al_eq(xa_air_v_op_tag(nth(0, p1a)), sym("var")) and
                al_equal(xa_air_v_op_arg1(nth(0, p1a)), sn)) else (cons(nth(0, p1a), nth(1, p2a)) if (al_equal(p2op, "l.shl") and
                al_equal(nth(0, p2a), [sym("imm-i"), 1]) and
                al_eq(xa_air_v_op_tag(nth(1, p1a)), sym("var")) and
                al_equal(xa_air_v_op_arg1(nth(1, p1a)), sn)) else None))))
            if ((mi is None) or (not al_eq(xa_air_v_op_tag(tail(mi)), sym("var")))):
                return None
            else:
                mop = head(mi)
                iop = tail(mi)
                mg = (
                    xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(mop), loc_map, vmap, fr))
                    if al_eq(xa_air_v_op_tag(mop), sym("var"))
                    else -1
                )
                ig = xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(iop), loc_map, vmap, fr))
                mok = (
                    al_bool((mg >= 0)) and
                    (
                        al_bool((not al_num_eq(mg, 4))) and
                        (al_bool((not al_num_eq(mg, 5))) and al_bool((not al_num_eq(mg, 11))))
                    )
                )
                iok = (
                    al_bool((ig >= 0)) and
                    (
                        al_bool((not al_num_eq(ig, 4))) and
                        (al_bool((not al_num_eq(ig, 5))) and al_bool((not al_num_eq(ig, 11))))
                    )
                )
                if (al_truthy(mok) or al_truthy(iok)):
                    return [
                        ("ae" if al_equal(lop, "l.eq") else "b"),
                        mop,
                        iop,
                        (mg if al_truthy(mok) else -1),
                        (ig if al_truthy(iok) else -1)
                    ]
                else:
                    return None

# Scan final x86-64 IR for dead callee-saved `push`/`pop` pairs in call-free, `rsp`/`rbp`-free compact leaves.
# Returns `(cons push-mask used-body-mask)` or nil when the function has calls, frame setup, or `rsp` references.
# local
def xa_be_x64_dead_pp_scan(xs, pmask, umask):
    if (xs is None):
        return cons(pmask, umask)
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 9) or
            al_num_eq(op, 59) or
            al_num_eq(op, 20) or
            al_num_eq(op, 53) or
            al_num_eq(op, 60)):
            return None
        elif (al_num_eq(op, 18) and al_num_eq(nth(1, ins), 5)):
            return None
        elif (al_num_eq(op, 18) or al_num_eq(op, 19)):
            r = nth(1, ins)
            if (al_num_eq(r, 3) or ((r >= 12) and (r <= 15))):
                return xa_be_x64_dead_pp_scan(tail(xs), ((pmask | al_wrap((1 << (r & 63)))) if al_num_eq(op, 18) else pmask), umask)
            else:
                return None
        else:
            rm = xa_be_x64_dead_pp_regs(ins)
            if ((rm < 0) or (not al_num_eq((rm & 16), 0))):
                return None
            else:
                return xa_be_x64_dead_pp_scan(tail(xs), pmask, (umask | rm))

# Conservative bitmask of all GPRs (0..15) touched by non-push/pop instruction `ins` (`-1` if unsafe/unknown).
# Delegates to audited `xa-be-x64-lv-straight-rw-mask` plus pure control-flow, XMM-only, and CL-shift opcodes.
# local
def xa_be_x64_dead_pp_regs(ins):
    op = head(ins)
    sm = xa_be_x64_lv_straight_rw_mask(ins)
    if (sm >= 0):
        return sm
    else:
        __xar_case_k = op
        if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 105) or al_equal(__xar_case_k, 186) or al_equal(__xar_case_k, 191) or al_equal(__xar_case_k, 267):
            return 0
        elif al_equal(__xar_case_k, 17):
            if (pairp(tail(tail(ins))) and numberp(nth(2, ins))):
                return al_wrap((1 << (nth(2, ins) & 63)))
            else:
                return -1
        elif al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 67):
            if (pairp(tail(ins)) and numberp(nth(1, ins))):
                return (2 | al_wrap((1 << (nth(1, ins) & 63))))
            else:
                return -1
        elif al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 112) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 155) or al_equal(__xar_case_k, 156) or al_equal(__xar_case_k, 157) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162) or al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 169) or al_equal(__xar_case_k, 170) or al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 173) or al_equal(__xar_case_k, 174) or al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176) or al_equal(__xar_case_k, 179) or al_equal(__xar_case_k, 180) or al_equal(__xar_case_k, 181) or al_equal(__xar_case_k, 184) or al_equal(__xar_case_k, 185) or al_equal(__xar_case_k, 192) or al_equal(__xar_case_k, 193) or al_equal(__xar_case_k, 194) or al_equal(__xar_case_k, 195) or al_equal(__xar_case_k, 198) or al_equal(__xar_case_k, 199) or al_equal(__xar_case_k, 200) or al_equal(__xar_case_k, 201) or al_equal(__xar_case_k, 202) or al_equal(__xar_case_k, 203) or al_equal(__xar_case_k, 204) or al_equal(__xar_case_k, 205) or al_equal(__xar_case_k, 206) or al_equal(__xar_case_k, 212) or al_equal(__xar_case_k, 213) or al_equal(__xar_case_k, 214) or al_equal(__xar_case_k, 215) or al_equal(__xar_case_k, 216) or al_equal(__xar_case_k, 249) or al_equal(__xar_case_k, 250) or al_equal(__xar_case_k, 251) or al_equal(__xar_case_k, 252) or al_equal(__xar_case_k, 253) or al_equal(__xar_case_k, 254) or al_equal(__xar_case_k, 255) or al_equal(__xar_case_k, 256) or al_equal(__xar_case_k, 257) or al_equal(__xar_case_k, 258) or al_equal(__xar_case_k, 264) or al_equal(__xar_case_k, 265):
            return 0
        else:
            return -1

# Filter out `(18 r)` and `(19 r)` instructions whose register bit is set in `dead-mask`.
# local
def xa_be_x64_dead_pp_drop(xs, dead_mask, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        if ((al_num_eq(op, 18) or al_num_eq(op, 19)) and
            (not al_num_eq((dead_mask & al_wrap((1 << (nth(1, ins) & 63)))), 0))):
            return xa_be_x64_dead_pp_drop(tail(xs), dead_mask, acc)
        else:
            return xa_be_x64_dead_pp_drop(tail(xs), dead_mask, cons(ins, acc))

# Scan IR recording positions of all local labels `(0 L)` and collecting targets of compact conditional backward jumps (`<= 32` insts).
# local
def xa_be_x64_bk_tgt_scan(xs, pos: int, lpos, bk_m):
    if (xs is None):
        return bk_m
    else:
        ins = head(xs)
        op = head(ins)
        if al_num_eq(op, 0):
            return xa_be_x64_bk_tgt_scan(tail(xs), al_wrap((pos + 1)), map_put(lpos, nth(1, ins), pos), bk_m)
        elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
            tgt = nth(2, ins)
            tp = (lpos.get(tgt) if (tgt in lpos) else -1)
            return xa_be_x64_bk_tgt_scan(tail(xs), al_wrap((pos + 1)), lpos, (map_put(bk_m, tgt, True) if ((tp >= 0) and (al_wrap((pos - tp)) <= 32)) else bk_m))
        else:
            return xa_be_x64_bk_tgt_scan(tail(xs), al_wrap((pos + 1)), lpos, bk_m)

# Collect single-mov trampoline stubs `(0 L_stub) (1 d s) (7|8 L_join)` preceded by a non-fallthrough terminator
# (`7|8|21`, never `75` `pause` which falls through) and not self-looping (`L_stub != L_join`).
# local
def xa_be_x64_tm_scan(xs, prev_term, m):
    if ((xs is None) or (tail(xs) is None) or (tail(tail(xs)) is None)):
        return m
    elif (al_truthy(prev_term) and
        al_num_eq(head(nth(0, xs)), 0) and
        numberp(nth(1, nth(0, xs))) and
        al_num_eq(head(nth(1, xs)), 1) and
        (al_num_eq(head(nth(2, xs)), 7) or al_num_eq(head(nth(2, xs)), 8)) and
        numberp(nth(1, nth(2, xs))) and
        (not al_equal(nth(1, nth(0, xs)), nth(1, nth(2, xs)))) and
        (not (nth(1, nth(2, xs)) in m))):
        return xa_be_x64_tm_scan(tail(tail(tail(xs))), True, map_put(m, nth(1, nth(2, xs)), [nth(1, nth(0, xs)), nth(1, nth(1, xs)), nth(2, nth(1, xs))]))
    else:
        op = head(head(xs))
        return xa_be_x64_tm_scan(tail(xs), (al_bool(al_num_eq(op, 7)) or (al_bool(al_num_eq(op, 8)) or al_bool(al_num_eq(op, 21)))), m)

# Find all `(L_stub -> t)` entries in `tm-m` whose target `L_join` is immediately preceded by identical `(1 d s)`,
# and hoist `(0 L_stub)` right before that `(1 d s)` while dropping the dead stub `(0 L_stub) (1 d s) (7|8 L_join)`.
# local
def xa_be_x64_tm_find_hits(xs, tm_m, hits):
    if ((xs is None) or (tail(xs) is None)):
        return hits
    elif (al_num_eq(head(nth(0, xs)), 1) and
        al_num_eq(head(nth(1, xs)), 0) and
        (nth(1, nth(1, xs)) in tm_m)):
        e = tm_m.get(nth(1, nth(1, xs)))
        if (al_num_eq(nth(1, nth(0, xs)), nth(1, e)) and al_num_eq(nth(2, nth(0, xs)), nth(2, e))):
            return xa_be_x64_tm_find_hits(tail(xs), tm_m, map_put(hits, nth(1, nth(1, xs)), nth(0, e)))
        else:
            return xa_be_x64_tm_find_hits(tail(xs), tm_m, hits)
    else:
        return xa_be_x64_tm_find_hits(tail(xs), tm_m, hits)

# Rewrite IR applying `hits` (`{L_join -> L_stub}`): hoist `(0 L_stub)` before `(1 d s) (0 L_join)` and drop the stub.
# local
def xa_be_x64_tm_apply(xs, hits, drop_m, acc):
    if (xs is None):
        return reverse(acc)
    elif (al_num_eq(head(head(xs)), 0) and
        (nth(1, head(xs)) in drop_m) and
        pairp(tail(xs)) and
        pairp(tail(tail(xs)))):
        return xa_be_x64_tm_apply(tail(tail(tail(xs))), hits, drop_m, acc)
    elif (al_num_eq(head(head(xs)), 1) and
        pairp(tail(xs)) and
        al_num_eq(head(head(tail(xs))), 0) and
        (nth(1, head(tail(xs))) in hits)):
        return xa_be_x64_tm_apply(tail(xs), hits, drop_m, cons(head(xs), cons([0, hits.get(nth(1, head(tail(xs))))], acc)))
    else:
        return xa_be_x64_tm_apply(tail(xs), hits, drop_m, cons(head(xs), acc))

# Invert `{L_join -> L_stub}` into `{L_stub -> t}` set for stub dropping.
# local
def xa_be_x64_tm_drop_set(ks, hits, m):
    if (ks is None):
        return m
    else:
        return xa_be_x64_tm_drop_set(tail(ks), hits, map_put(m, hits.get(head(ks)), True))

# Tail-merge single-copy trampolines `(0 L_stub) (1 d s) (7 L_join)` into identical `(1 d s) (0 L_join)` fallthroughs.
def xa_be_x64_tail_merge_mov_tramp(ir):
    tm_m = xa_be_x64_tm_scan(ir, None, {})
    if al_num_eq(al_len(tm_m), 0):
        return ir
    else:
        hits = xa_be_x64_tm_find_hits(ir, tm_m, {})
        if al_num_eq(al_len(hits), 0):
            return ir
        else:
            return xa_be_x64_tm_apply(ir, hits, xa_be_x64_tm_drop_set(map_keys(hits), hits, {}), None)

# Insert `(51)` (`align16`) right before any unaligned compact backward-jump target label in `bk-m`.
# local
def xa_be_x64_align_bk_loop(xs, bk_m, prev_al, acc, chg):
    if (xs is None):
        if al_truthy(chg):
            return reverse(acc)
        else:
            return None
    else:
        ins = head(xs)
        op = head(ins)
        is_al = (
            al_bool(al_num_eq(op, 50)) or
            (al_bool(al_num_eq(op, 51)) or (al_bool(al_num_eq(op, 191)) or al_bool(al_num_eq(op, 267))))
        )
        if (al_num_eq(op, 0) and (not al_truthy(prev_al)) and (nth(1, ins) in bk_m)):
            return xa_be_x64_align_bk_loop(tail(xs), bk_m, True, cons(ins, cons([51], acc)), True)
        else:
            return xa_be_x64_align_bk_loop(tail(xs), bk_m, is_al, cons(ins, acc), chg)

# Extract a compact loop-latch body (`<= 6` non-call insts ending in `(5|6 cc L1) (7|8 L2)`) from `xs`, skipping
# intermediate local labels `(0 L)` (never copied into duplicated sites), or nil.
# local
def xa_be_x64_tdl_body(xs, cnt: int, acc):
    if ((xs is None) or (cnt > 6)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 0) and numberp(nth(1, ins))):
            return xa_be_x64_tdl_body(tail(xs), cnt, acc)
        elif (al_num_eq(op, 0) or
            al_num_eq(op, 20) or
            al_num_eq(op, 50) or
            al_num_eq(op, 51) or
            al_num_eq(op, 191) or
            al_num_eq(op, 267) or
            al_num_eq(op, 75) or
            al_num_eq(op, 21)):
            return None
        elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
            if (pairp(tail(xs)) and (al_num_eq(head(head(tail(xs))), 7) or al_num_eq(head(head(tail(xs))), 8))):
                return reverse(cons(head(tail(xs)), cons(ins, acc)))
            else:
                return None
        elif (al_num_eq(op, 7) or al_num_eq(op, 8)):
            return None
        else:
            return xa_be_x64_tdl_body(tail(xs), al_wrap((cnt + 1)), cons(ins, acc))

# Collect map `{L_latch -> body-list}` for compact loop latches whose backedge targets an earlier label in `lpos`.
# local
def xa_be_x64_tdl_scan(xs, pos: int, lpos, m):
    if (xs is None):
        return m
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 0) and numberp(nth(1, ins))):
            lbl = nth(1, ins)
            lpos1 = map_put(lpos, lbl, pos)
            bd = xa_be_x64_tdl_body(tail(xs), 0, None)
            ok = (
                (
                    lambda rev:
                        (
                            lambda jcc:
                                (lambda tgt: (al_bool((tgt in lpos1)) and al_bool((lpos1.get(tgt) <= pos))))(nth(2, jcc))
                        )(head(tail(rev)))
                )(reverse(bd))
                if (not (bd is None))
                else None
            )
            return xa_be_x64_tdl_scan(tail(xs), al_wrap((pos + 1)), lpos1, (map_put(m, lbl, bd) if al_truthy(ok) else m))
        else:
            return xa_be_x64_tdl_scan(tail(xs), al_wrap((pos + 1)), lpos, m)

# Count unconditional jumps `(7|8 L)` targeting each latch in `tdl-m`.
# local
def xa_be_x64_tdl_jcnt(xs, tdl_m, cm):
    if (xs is None):
        return cm
    else:
        ins = head(xs)
        op = head(ins)
        if ((al_num_eq(op, 7) or al_num_eq(op, 8)) and (nth(1, ins) in tdl_m)):
            l = nth(1, ins)
            return xa_be_x64_tdl_jcnt(tail(xs), tdl_m, map_put(cm, l, al_wrap(((cm.get(l) if (l in cm) else 0) + 1))))
        else:
            return xa_be_x64_tdl_jcnt(tail(xs), tdl_m, cm)

# Replace `(7|8 L)` with the compact latch body whenever `L` has `<= 4` unconditional jump sites.
# local
def xa_be_x64_tdl_apply(xs, tdl_m, cm, acc, chg):
    if (xs is None):
        if al_truthy(chg):
            return reverse(acc)
        else:
            return None
    else:
        ins = head(xs)
        op = head(ins)
        if ((al_num_eq(op, 7) or al_num_eq(op, 8)) and
            (nth(1, ins) in tdl_m) and
            (cm.get(nth(1, ins)) <= 4)):
            return xa_be_x64_tdl_apply(tail(xs), tdl_m, cm, xa_rev_prepend(tdl_m.get(nth(1, ins)), acc), True)
        else:
            return xa_be_x64_tdl_apply(tail(xs), tdl_m, cm, cons(ins, acc), chg)

# Tail-duplicate compact loop latches (`<= 6` insts) into unconditional `jmp L_latch` sites (`<= 4` copies per latch).
# local
def xa_be_x64_tail_dup_latch(ir):
    tdl_m = xa_be_x64_tdl_scan(ir, 0, {}, {})
    if al_num_eq(al_len(tdl_m), 0):
        return ir
    else:
        cm = xa_be_x64_tdl_jcnt(ir, tdl_m, {})
        out = xa_be_x64_tdl_apply(ir, tdl_m, cm, None, None)
        if (out is None):
            return ir
        else:
            return out

# Align compact conditional backward-jump loop headers (`<= 32` insts) to 16B and tail-dup compact latches in noguard leaves.
def xa_be_x64_align_backedge_loops(ir0):
    ir = xa_be_x64_tail_dup_latch(ir0)
    bk_m = xa_be_x64_bk_tgt_scan(ir, 0, {}, {})
    if al_num_eq(al_len(bk_m), 0):
        return ir
    else:
        out = xa_be_x64_align_bk_loop(ir, bk_m, True, None, None)
        if (out is None):
            return ir
        else:
            return out

# True when no block in `blks[i..n)` is a `loop-header`, `handler`, or ends in `switch`.
# local
def xa_be_x64_dag_ok_p(blks, i: int, n: int):
    if (i >= n):
        return True
    else:
        b = xa_air_v_blk_at(blks, i)
        at = xa_air_blk_attrs(b)
        tm = xa_air_blk_term(b)
        if (al_truthy(xa_air_v_has_attr_p(at, "loop-header")) or
            al_truthy(xa_air_v_has_attr_p(at, "handler")) or
            ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "switch"))):
            return None
        else:
            return xa_be_x64_dag_ok_p(blks, al_wrap((i + 1)), n)

# Push immediate CFG successor block IDs of `targs` onto BFS queue `q` with distance `d1`.
# local
def xa_be_x64_bfs_push(targs, bidx, d1: int, dist_m, q):
    if (targs is None):
        return cons(dist_m, q)
    else:
        a = head(targs)
        if (pairp(a) and al_eq(xa_air_v_op_tag(a), sym("blk-ref"))):
            sid = bidx.get(xa_air_v_op_arg1(a))
            if ((not (sid is None)) and (not (sid in dist_m))):
                return xa_be_x64_bfs_push(tail(targs), bidx, d1, map_put(dist_m, sid, d1), cons(sid, q))
            else:
                return xa_be_x64_bfs_push(tail(targs), bidx, d1, dist_m, q)
        else:
            return xa_be_x64_bfs_push(tail(targs), bidx, d1, dist_m, q)

# Compute shortest hop distance from entry block 0 for every reachable block in `blks` (two-stack BFS queue).
# local
def xa_be_x64_bfs_dist(blks, bidx, front, back, dist_m):
    if (front is None):
        if (back is None):
            return dist_m
        else:
            return xa_be_x64_bfs_dist(blks, bidx, reverse(back), None, dist_m)
    else:
        bid = head(front)
        d = dist_m.get(bid)
        tm = xa_air_blk_term(xa_air_v_blk_at(blks, bid))
        r = (
            cons(dist_m, back)
            if (tm is None)
            else xa_be_x64_bfs_push(xa_air_term_args(tm), bidx, al_wrap((d + 1)), dist_m, back)
        )
        return xa_be_x64_bfs_dist(blks, bidx, tail(front), tail(r), head(r))

# Partition `ord` into shallow (`dist <= 4`), deep (`dist > 4`), and cold blocks for large loop-free classifiers.
# local
def xa_be_x64_dag_part(ord, blks, dist_m, sh, dp, cd):
    if (ord is None):
        return xa_append_fast(reverse(sh), xa_append_fast(reverse(dp), reverse(cd)))
    else:
        bid = head(ord)
        b = xa_air_v_blk_at(blks, bid)
        d = (dist_m.get(bid) if (bid in dist_m) else 99)
        if al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "cold")):
            return xa_be_x64_dag_part(tail(ord), blks, dist_m, sh, dp, cons(bid, cd))
        elif (d <= 4):
            return xa_be_x64_dag_part(tail(ord), blks, dist_m, cons(bid, sh), dp, cd)
        else:
            return xa_be_x64_dag_part(tail(ord), blks, dist_m, sh, cons(bid, dp), cd)

# Reorder large loop-free `noguard` DAGs (`nb >= 80`) so shallow fast-path blocks (`dist <= 4`) sit contiguously near entry.
def xa_be_x64_order_shallow_dag(ord, blks, air_fn):
    nb = xa_air_v_nblks(blks)
    if ((nb < 80) or
        (xa_air_fn_blkidx(air_fn) is None) or
        (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(air_fn), "noguard"))) or
        (not al_truthy(xa_be_x64_dag_ok_p(blks, 0, nb)))):
        return ord
    else:
        dm = xa_be_x64_bfs_dist(blks, xa_air_fn_blkidx(air_fn), [0], None, map_put({}, 0, 0))
        return xa_be_x64_dag_part(ord, blks, dm, None, None, None)

# True when any instruction in `insts[i..n)` is a volatile memory op (`l.load.vol`, `l.store.vol`, or `"volatile"` attr).
# local
def xa_be_x64_blk_has_vol_p(insts, i: int, n: int):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        if (al_equal(op, "l.load.vol") or
            al_equal(op, "l.store.vol") or
            al_truthy(xa_air_v_has_attr_p(xa_air_inst_attrs(ins), "volatile"))):
            return True
        else:
            return xa_be_x64_blk_has_vol_p(insts, al_wrap((i + 1)), n)

# True when any block in `blks[i..n)` contains a volatile MMIO load or store (disables MIR store-to-load forwarding).
def xa_be_x64_fn_has_vol_p(blks, i: int, n: int):
    if (i >= n):
        return None
    else:
        insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i))
        if al_truthy(xa_be_x64_blk_has_vol_p(insts, 0, xa_air_v_ninsts(insts))):
            return True
        else:
            return xa_be_x64_fn_has_vol_p(blks, al_wrap((i + 1)), n)

# Strip dead callee-saved `push`/`pop` pairs left behind after post-compact peephole optimization in call-free leaves.
def xa_be_x64_strip_dead_push_pop(ir):
    sc = xa_be_x64_dead_pp_scan(ir, 0, 0)
    if (sc is None):
        return ir
    else:
        dead = (head(sc) & (tail(sc) ^ -1))
        if al_num_eq(dead, 0):
            return ir
        else:
            return xa_be_x64_dead_pp_drop(ir, dead, None)

# Lower a fused 3-instruction 64-bit bit-test + `br` directly into x86-64 `bt r64, r64` + `jb`/`jae`.
def xa_be_x64_lower_fused_bt_br(bid, prev2, prev1, last_ins, term, next_bid, air_fn, ctx, st):
    targs = xa_air_term_args(term)
    cname = xa_air_v_op_arg1(head(targs))
    tbref = xa_be_x64_bref_subst(cname, 1, nth(1, targs))
    fbref = xa_be_x64_bref_subst(cname, 0, nth(2, targs))
    data_map = al_at(ctx, 1)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    fr = al_at(ctx, 4)
    info = xa_be_x64_bt_test_info(prev2, prev1, last_ins, al_at(ctx, 8), loc_map, vmap, fr)
    cc = nth(0, info)
    mop = nth(1, info)
    iop = nth(2, info)
    mg = nth(3, info)
    ig = nth(4, info)
    st1 = (xa_be_x64_emit([263, mg, ig], st) if ((mg >= 0) and (ig >= 0)) else ((
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([263, mg, 11], __th_2)
            )(xa_be_x64_load_op_gpr(iop, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(st) if (mg >= 0) else (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([263, 11, ig], __th_2)
            )(xa_be_x64_load_op_gpr(mop, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(st)))
    return xa_be_x64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, st1)

# Lower `(trap (sym user) arg...)`: 1-arg calls register-passing `rt_err_val(rdi=v)`, others stage argv for `rt_b_error`.
def xa_be_x64_lower_term_trap_user(targs, air_fn, loc_map, vmap, fr, data_map, st):
    argc = xa_list_len(targs)
    nil_gc_p = (
        (
            (
                (
                    (
                        lambda fblks:
                            al_bool((not al_truthy(xa_air_ra_blocks_have_handler_p(fblks, 0, xa_air_v_nblks(fblks)))))
                    )(xa_air_fn_blocks(air_fn))
                    if (xa_be_x64_fr_n_tot(fr) <= 50)
                    else None
                )
                if al_truthy(xa_cmod_o2_p(nth(2, st)))
                else None
            )
            if al_truthy(xa_be_x64_fr_counted_p(fr))
            else None
        )
        if (argc > 0)
        else None
    )
    if al_num_eq(argc, 1):
        st1 = xa_be_x64_load_op_gpr(head(targs), 7, loc_map, vmap, fr, True, data_map, st)
        st2 = (
            xa_be_x64_emit_nil_gc_range(xa_list_len(xa_be_x64_fr_saved_roots(fr)), xa_be_x64_fr_n_tot(fr), st1)
            if al_truthy(nil_gc_p)
            else st1
        )
        return xa_be_x64_emit_trap_call("rt_err_val", fr, st2)
    else:
        st1 = xa_be_x64_stage_argv_loop(targs, 0, argc, fr, loc_map, vmap, data_map, st)
        st2 = (
            xa_be_x64_emit_nil_gc_range(
                xa_list_len(xa_be_x64_fr_saved_roots(fr)),
                xa_be_x64_fr_stage_start(fr),
                st1
            )
            if al_truthy(nil_gc_p)
            else st1
        )
        __th_1 = st2
        __th_2 = xa_be_x64_emit([4, 7, argc], __th_1)
        __th_3 = xa_be_x64_emit(
            ([4, 6, 0] if al_num_eq(argc, 0) else [14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)]),
            __th_2
        )
        return xa_be_x64_emit_trap_call("rt_b_error", fr, __th_3)

# Build static Alien string object IR `(align8; label lbl; quad-data hdr; quad-data n; ascii s; zero-bytes pad)` for JIT stubs.
# local
def xa_be_x64_jit_boot_str_ir(lbl, s):
    n = al_len(s)
    raw = (17 + n)
    p8 = xa_align8_pad(raw)
    hdr = (((raw + p8) * 256) + 16)
    return xa_norm_insts(
        [
            [sym("align8")],
            [sym("label"), lbl],
            [sym("quad-data"), hdr],
            [sym("quad-data"), n],
            [sym("ascii"), s],
            [sym("zero-bytes"), (1 + p8)]
        ]
    )

# Provide local fallback stubs for Wave S7 trap symbols missing from an older Stage-0 host's `rt_jit_symtab`.
# Returns `(list top-n udata-n local-lbls ext-tbl)` untouched when the host already exports all needed traps.
def xa_be_x64_jit_boot_trap_patch(top_n, udata_n, local_lbls, need, ext_tbl, symalist):
    m_val = (al_bool(("rt_err_val" in need)) and al_bool((not ("rt_err_val" in ext_tbl))))
    m_ma = (al_bool(("rt_err_match_arity" in need)) and al_bool((not ("rt_err_match_arity" in ext_tbl))))
    m_mf = (al_bool(("rt_err_match_fail" in need)) and al_bool((not ("rt_err_match_fail" in ext_tbl))))
    if (not (al_truthy(m_val) or al_truthy(m_ma) or al_truthy(m_mf))):
        return [top_n, udata_n, local_lbls, ext_tbl]
    else:
        ex_need = (
            lambda m0:
                (map_put(m0, "rt_fatal_str", True) if (al_truthy(m_ma) or al_truthy(m_mf)) else m0)
        )((map_put({}, "rt_b_error", True) if al_truthy(m_val) else {}))
        ext1 = xa_be_x64_jit_ext_need(symalist, ex_need, ext_tbl)
        s_val = (
            [[0, "rt_err_val"], [18, 7], [1, 6, 4], [4, 7, 1], [9, "rt_b_error"], [75]]
            if al_truthy(m_val)
            else None
        )
        s_ma = (
            [[0, "rt_err_match_arity"], [15, 7, ".Ljb_ma"], [11, 7, 2], [7, "rt_fatal_str"]]
            if al_truthy(m_ma)
            else None
        )
        s_mf = (
            [[0, "rt_err_match_fail"], [15, 7, ".Ljb_mf"], [11, 7, 2], [7, "rt_fatal_str"]]
            if al_truthy(m_mf)
            else None
        )
        d_ma = (
            xa_be_x64_jit_boot_str_ir(".Ljb_ma", "Match error: corrupted ADT arity")
            if al_truthy(m_ma)
            else None
        )
        d_mf = (xa_be_x64_jit_boot_str_ir(".Ljb_mf", "Match failure") if al_truthy(m_mf) else None)
        t1 = (cons(s_val, top_n) if al_truthy(m_val) else top_n)
        t2 = (cons(s_ma, t1) if al_truthy(m_ma) else t1)
        t3 = (cons(s_mf, t2) if al_truthy(m_mf) else t2)
        ud1 = xa_append_fast(udata_n, xa_append_fast(d_ma, d_mf))
        ll1 = (map_put(local_lbls, "rt_err_val", True) if al_truthy(m_val) else local_lbls)
        ll2 = (map_put(map_put(ll1, "rt_err_match_arity", True), ".Ljb_ma", True) if al_truthy(m_ma) else ll1)
        ll3 = (map_put(map_put(ll2, "rt_err_match_fail", True), ".Ljb_mf", True) if al_truthy(m_mf) else ll2)
        return [t3, ud1, ll3, ext1]

# Insert caller `flbl` onto reverse-edge lists of its tail-callees `cs`; return `(cons rev-m bad-p)` where `bad-p` is
# true if any callee is already absent from `sv-m`.
# local
def xa_be_x64_sv_add_rev(flbl, cs, sv_m, rev_m):
    if (cs is None):
        return cons(rev_m, None)
    else:
        c = head(cs)
        if (not (c in sv_m)):
            return cons(rev_m, True)
        else:
            prev = rev_m.get(c)
            return xa_be_x64_sv_add_rev(flbl, tail(cs), sv_m, map_put(rev_m, c, cons(flbl, prev)))

# Build reverse tail-call graph `rev-m` and initial disqualification worklist `q` in one O(V+E) pass over `deps`.
# local
def xa_be_x64_sv_build_rev(deps, sv_m, rev_m, q):
    if (deps is None):
        return [sv_m, rev_m, q]
    else:
        ent = head(deps)
        flbl = head(ent)
        if (not (flbl in sv_m)):
            return xa_be_x64_sv_build_rev(tail(deps), sv_m, rev_m, q)
        else:
            r = xa_be_x64_sv_add_rev(flbl, tail(ent), sv_m, rev_m)
            if al_truthy(tail(r)):
                return xa_be_x64_sv_build_rev(tail(deps), map_del(sv_m, flbl), head(r), cons(flbl, q))
            else:
                return xa_be_x64_sv_build_rev(tail(deps), sv_m, head(r), q)

# Enqueue all surviving callers `us` of a disqualified callee and remove them from `sv-m`.
# local
def xa_be_x64_sv_wl_step(us, sv_m, q):
    if (us is None):
        return cons(sv_m, q)
    else:
        u = head(us)
        if (u in sv_m):
            return xa_be_x64_sv_wl_step(tail(us), map_del(sv_m, u), cons(u, q))
        else:
            return xa_be_x64_sv_wl_step(tail(us), sv_m, q)

# Propagate single-value disqualifications backwards over `rev-m` in strict O(V+E) time.
# local
def xa_be_x64_sv_wl(q, rev_m, sv_m):
    if (q is None):
        return sv_m
    else:
        bad = head(q)
        us = rev_m.get(bad)
        if (us is None):
            return xa_be_x64_sv_wl(tail(q), rev_m, sv_m)
        else:
            r = xa_be_x64_sv_wl_step(us, sv_m, tail(q))
            return xa_be_x64_sv_wl(tail(r), rev_m, head(r))

# O(V+E) greatest-fixpoint worklist driver for single-value tail-call analysis.
def xa_be_x64_sv_worklist(deps, sv_m):
    br = xa_be_x64_sv_build_rev(deps, sv_m, {}, None)
    return xa_be_x64_sv_wl(nth(2, br), nth(1, br), nth(0, br))

# True when direct call target `tgt` is guaranteed to return with `gs:[224] == 0`.
# local
def xa_be_x64_mv_fwd_sv_p(tgt, sv_m):
    return (
        al_or(
            xa_be_x64_peep_rt_sv_p(tgt),
            lambda: (
                al_bool((not (sv_m is None))) and
                (al_bool((not al_eq(sv_m, True))) and al_bool((tgt in sv_m)))
            )
        )
        if stringp(tgt)
        else None
    )

# Zero-alloc prescan for forward MV-known-zero elimination: rejects catch-enter `(71 208 _)` and TC-base loads
# `(70 _ 0)`, and requires at least one `(150 224 0)` clear plus either an SV call or a second clear.
def xa_be_x64_mv_fwd_prescan(xs, sv_m, nclr, has_sv):
    if (xs is None):
        return ((has_sv if al_truthy(has_sv) else al_bool((nclr >= 2))) if (nclr >= 1) else None)
    else:
        ins = head(xs)
        op = head(ins)
        if ((al_num_eq(op, 71) and al_num_eq(nth(1, ins), 208)) or
            (al_num_eq(op, 70) and al_num_eq(nth(2, ins), 0))):
            return None
        elif (al_num_eq(op, 150) and al_num_eq(nth(1, ins), 224) and al_equal(nth(2, ins), 0)):
            return xa_be_x64_mv_fwd_prescan(tail(xs), sv_m, al_wrap((nclr + 1)), has_sv)
        elif (al_num_eq(op, 9) and
            (not al_truthy(has_sv)) and
            al_truthy(xa_be_x64_mv_fwd_sv_p(nth(1, ins), sv_m))):
            return xa_be_x64_mv_fwd_prescan(tail(xs), sv_m, nclr, True)
        else:
            return xa_be_x64_mv_fwd_prescan(tail(xs), sv_m, nclr, has_sv)

# Single-pass CFG split for forward MV-known-zero analysis: `(list rev-blks lbl-m bad-m)` with each block
# `(list bid rev-insns succ-lbl ft-p)`. Non-local labels, `ref0` jump-table labels, and address-taken labels enter `bad-m`.
# local
def xa_be_x64_mv_fwd_split(xs, bid, cur_rev, nonlbl, lbl_m, bad_m, acc):
    if (xs is None):
        acc1 = (acc if (cur_rev is None) else cons([bid, cur_rev, None, None], acc))
        return [acc1, lbl_m, bad_m]
    else:
        ins = head(xs)
        r1 = tail(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            l = nth(1, ins)
            bm1 = (bad_m if al_truthy(xa_be_x64_peep_local_lbl_p(l)) else map_put(bad_m, l, True))
            if al_truthy(nonlbl):
                nbid = al_wrap((bid + 1))
                return xa_be_x64_mv_fwd_split(r1, nbid, [ins], None, map_put(lbl_m, l, nbid), bm1, cons([bid, cur_rev, None, True], acc))
            else:
                return xa_be_x64_mv_fwd_split(r1, bid, cons(ins, cur_rev), None, map_put(lbl_m, l, bid), bm1, acc)
        elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
            return xa_be_x64_mv_fwd_split(r1, al_wrap((bid + 1)), None, None, lbl_m, bad_m, cons([bid, cons(ins, cur_rev), nth(1, ins), None], acc))
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
            return xa_be_x64_mv_fwd_split(r1, al_wrap((bid + 1)), None, None, lbl_m, bad_m, cons([bid, cons(ins, cur_rev), nth(2, ins), True], acc))
        elif al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 60):
            return xa_be_x64_mv_fwd_split(r1, al_wrap((bid + 1)), None, None, lbl_m, bad_m, cons([bid, cons(ins, cur_rev), None, None], acc))
        elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 180):
            return xa_be_x64_mv_fwd_split(r1, bid, cons(ins, cur_rev), True, lbl_m, map_put(bad_m, nth(2, ins), True), acc)
        elif al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47):
            return xa_be_x64_mv_fwd_split(r1, bid, cons(ins, cur_rev), True, lbl_m, map_put(bad_m, nth(1, ins), True), acc)
        elif al_equal(__xar_case_k, 9):
            tgt = nth(1, ins)
            bm1 = (map_put(bad_m, tgt, True) if al_truthy(xa_be_x64_peep_local_lbl_p(tgt)) else bad_m)
            return xa_be_x64_mv_fwd_split(r1, bid, cons(ins, cur_rev), True, lbl_m, bm1, acc)
        else:
            return xa_be_x64_mv_fwd_split(r1, bid, cons(ins, cur_rev), True, lbl_m, bad_m, acc)

# Summarize one reversed block's forward effect on `gs:[224]`: `(list bad-lbl-p eff has-clr)` where `eff` is
# `2` (always zero at exit), `0` (unknown/clobbered at exit), or `1` (identity: preserves entry `mv-zero`).
# local
def xa_be_x64_mv_fwd_rev_sum(rins, bad_m, sv_m, eff, has_clr):
    if (rins is None):
        return [None, eff, has_clr]
    else:
        ins = head(rins)
        op = head(ins)
        if al_num_eq(op, 0):
            if (nth(1, ins) in bad_m):
                return [True, eff, has_clr]
            else:
                return xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, eff, has_clr)
        elif (al_num_eq(op, 150) and al_num_eq(nth(1, ins), 224)):
            is0 = al_equal(nth(2, ins), 0)
            return xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, ((2 if al_truthy(is0) else 0) if al_num_eq(eff, 1) else eff), (has_clr if al_truthy(has_clr) else is0))
        elif (not al_num_eq(eff, 1)):
            return xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, eff, has_clr)
        elif (al_num_eq(op, 71) and al_num_eq(nth(1, ins), 224)):
            return xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, 0, has_clr)
        elif al_num_eq(op, 9):
            return xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, (2 if al_truthy(xa_be_x64_mv_fwd_sv_p(nth(1, ins), sv_m)) else 0), has_clr)
        elif (al_num_eq(op, 59) or al_num_eq(op, 53) or al_num_eq(op, 54) or al_num_eq(op, 178)):
            return xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, 0, has_clr)
        else:
            return xa_be_x64_mv_fwd_rev_sum(tail(rins), bad_m, sv_m, eff, has_clr)

# Populate dense `eff-v`, `in-v`, `has-pred-v` (length `nb + 1`, slot `nb` is a discard sink), `succs-acc`
# (ascending because `cur` is descending `nb-1..0`), and `clr-m` in one pass over `rev-blks`, then hand
# ownership of `in-v` directly to the O(B+E) downward worklist solver.
# local
# !unique: eff_v: !i64-vec, in_v: !i64-vec, hp_v: !i64-vec
def xa_be_x64_mv_fwd_prep(cur, rev_blks, nb, lbl_m, bad_m, sv_m, eff_v: list[int], in_v: list[int], hp_v: list[int], succs_acc, clr_m):
    if (cur is None):
        return xa_be_x64_mv_fwd_seed(0, nb, rev_blks, eff_v, in_v, hp_v, xa_air_list_to_vec(succs_acc), clr_m, sv_m, None)
    else:
        blk = head(cur)
        bid = nth(0, blk)
        rins = nth(1, blk)
        slbl = nth(2, blk)
        ft_p = nth(3, blk)
        sum_2 = xa_be_x64_mv_fwd_rev_sum(rins, bad_m, sv_m, 1, None)
        eff = nth(1, sum_2)
        in0 = (0 if (al_num_eq(bid, 0) or al_truthy(nth(0, sum_2))) else 1)
        cm1 = (map_put(clr_m, bid, True) if al_truthy(nth(2, sum_2)) else clr_m)
        ft_bid = (al_wrap((bid + 1)) if (al_truthy(ft_p) and (al_wrap((bid + 1)) < nb)) else -1)
        tb0 = (None if (slbl is None) else lbl_m.get(slbl))
        tbid = (-1 if (tb0 is None) else tb0)
        s0 = ([ft_bid] if (ft_bid >= 0) else None)
        s1 = (cons(tbid, s0) if ((tbid >= 0) and (not al_num_eq(tbid, ft_bid))) else s0)
        return xa_be_x64_mv_fwd_prep(tail(cur), rev_blks, nb, lbl_m, bad_m, sv_m, i64_vec_set(eff_v, bid, eff), i64_vec_set(in_v, bid, in0), i64_vec_set(
            i64_vec_set(hp_v, (ft_bid if (ft_bid >= 0) else nb), 1),
            (tbid if (tbid >= 0) else nb),
            1
        ), cons(s1, succs_acc), cm1)

# Seed initial O(B+E) downward worklist with every block whose initial `out[bid] == 0`, forcing `in[bid] = 0`
# on predecessorless blocks, then run the worklist and emit.
# local
# !unique: in_v: !i64-vec
def xa_be_x64_mv_fwd_seed(i, nb, rev_blks, eff_v, in_v: list[int], hp_v, succs_v, clr_m, sv_m, wl):
    if (i >= nb):
        in_fin = xa_be_x64_mv_fwd_wl(wl, eff_v, in_v, succs_v)
        return xa_be_x64_mv_fwd_emit(rev_blks, in_fin, clr_m, sv_m, None, None)
    else:
        in0 = (0 if al_num_eq(al_vec_ref(hp_v, i), 0) else al_vec_ref(in_v, i))
        eff = al_vec_ref(eff_v, i)
        out0 = (al_bool(al_num_eq(eff, 0)) or (al_bool(al_num_eq(eff, 1)) and al_bool(al_num_eq(in0, 0))))
        return xa_be_x64_mv_fwd_seed(al_wrap((i + 1)), nb, rev_blks, eff_v, i64_vec_set(in_v, i, in0), hp_v, succs_v, clr_m, sv_m, (cons(i, wl) if al_truthy(out0) else wl))

# Strict O(B+E) monotone downward worklist computing exact GFP `in-v[bid] == 1` iff `gs:[224] == 0` on every path to `bid`.
# local
# !unique: in_v: !i64-vec
def xa_be_x64_mv_fwd_wl(wl, eff_v, in_v: list[int], succs_v):
    if (wl is None):
        return in_v
    else:
        return xa_be_x64_mv_fwd_prop(al_vec_ref(succs_v, head(wl)), tail(wl), eff_v, in_v, succs_v)

# Propagate `out[u] == 0` along edges `(u -> v)` in `succs`, tail-continuing into `xa-be-x64-mv-fwd-wl`.
# local
# !unique: in_v: !i64-vec
def xa_be_x64_mv_fwd_prop(succs, wl, eff_v, in_v: list[int], succs_v):
    if (succs is None):
        return xa_be_x64_mv_fwd_wl(wl, eff_v, in_v, succs_v)
    else:
        v = head(succs)
        if al_num_eq(al_vec_ref(in_v, v), 0):
            return xa_be_x64_mv_fwd_prop(tail(succs), wl, eff_v, in_v, succs_v)
        else:
            return xa_be_x64_mv_fwd_prop(tail(succs), (cons(v, wl) if al_num_eq(al_vec_ref(eff_v, v), 1) else wl), eff_v, i64_vec_set(in_v, v, 0), succs_v)

# Forward rewrite of one block's forward instructions dropping redundant `(150 224 0)` when `mv` is already true;
# returns `(cons chg rev-insns)`.
# local
def xa_be_x64_mv_fwd_rw_blk(insns, mv, sv_m, chg, acc):
    if (insns is None):
        return cons(chg, acc)
    else:
        ins = head(insns)
        op = head(ins)
        if (al_num_eq(op, 150) and al_num_eq(nth(1, ins), 224)):
            if al_equal(nth(2, ins), 0):
                if al_truthy(mv):
                    return xa_be_x64_mv_fwd_rw_blk(tail(insns), True, sv_m, True, acc)
                else:
                    return xa_be_x64_mv_fwd_rw_blk(tail(insns), True, sv_m, chg, cons(ins, acc))
            else:
                return xa_be_x64_mv_fwd_rw_blk(tail(insns), None, sv_m, chg, cons(ins, acc))
        elif (al_num_eq(op, 71) and al_num_eq(nth(1, ins), 224)):
            return xa_be_x64_mv_fwd_rw_blk(tail(insns), None, sv_m, chg, cons(ins, acc))
        elif al_num_eq(op, 9):
            return xa_be_x64_mv_fwd_rw_blk(tail(insns), xa_be_x64_mv_fwd_sv_p(nth(1, ins), sv_m), sv_m, chg, cons(ins, acc))
        elif (al_num_eq(op, 59) or al_num_eq(op, 53) or al_num_eq(op, 54) or al_num_eq(op, 178)):
            return xa_be_x64_mv_fwd_rw_blk(tail(insns), None, sv_m, chg, cons(ins, acc))
        else:
            return xa_be_x64_mv_fwd_rw_blk(tail(insns), mv, sv_m, chg, cons(ins, acc))

# Rewrite all blocks in `rev-blks` directly onto forward accumulator `out`, returning `(cons chg out)`.
# local
def xa_be_x64_mv_fwd_emit(rev_blks, in_v, clr_m, sv_m, chg, out):
    if (rev_blks is None):
        return cons(chg, out)
    else:
        blk = head(rev_blks)
        bid = nth(0, blk)
        rins = nth(1, blk)
        if (not (bid in clr_m)):
            return xa_be_x64_mv_fwd_emit(tail(rev_blks), in_v, clr_m, sv_m, chg, xa_rev_prepend(rins, out))
        else:
            rw = xa_be_x64_mv_fwd_rw_blk(reverse(rins), al_bool((not al_num_eq(al_vec_ref(in_v, bid), 0))), sv_m, None, None)
            return xa_be_x64_mv_fwd_emit(tail(rev_blks), in_v, clr_m, sv_m, (chg if al_truthy(chg) else head(rw)), xa_rev_prepend(tail(rw), out))

# Core O(B+E) forward MV-known-zero elimination driver (returns `ir` eq if no clear was dropped).
def xa_be_x64_mv_fwd_run(ir, ref0, sv_m):
    sp = xa_be_x64_mv_fwd_split(ir, 0, None, None, {}, ref0, None)
    rev_blks = nth(0, sp)
    lbl_m = nth(1, sp)
    bad_m = nth(2, sp)
    if (rev_blks is None):
        return ir
    else:
        nb = al_wrap((nth(0, head(rev_blks)) + 1))
        em = xa_be_x64_mv_fwd_prep(rev_blks, rev_blks, nb, lbl_m, bad_m, sv_m, ([1] * nb), ([1] * nb), ([0] * (al_wrap((nb + 1)))), None, {})
        if al_truthy(head(em)):
            return tail(em)
        else:
            return ir

# True when `ins` is a pure x86-64 frame-teardown/callee-saved-restore instruction safe to commute before `(150 224 0)`.
# local
def xa_be_x64_mvclr_epi_ins_p(ins, tc_r15_p):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 1):
        return (al_equal(nth(1, ins), 4) and al_equal(nth(2, ins), 5))
    elif al_equal(__xar_case_k, 11):
        return al_equal(nth(1, ins), 4)
    elif al_equal(__xar_case_k, 19):
        r = nth(1, ins)
        return (al_bool((not al_num_eq(r, 4))) and al_bool((not (al_truthy(tc_r15_p) and al_num_eq(r, 15)))))
    elif al_equal(__xar_case_k, 2):
        r = nth(1, ins)
        return (
            al_equal(nth(2, ins), 5) and
            (
                (
                    al_bool(al_num_eq(r, 3)) or
                    (
                        al_bool(al_num_eq(r, 5)) or
                        (
                            al_bool(al_num_eq(r, 12)) or
                            (al_bool(al_num_eq(r, 13)) or (al_bool(al_num_eq(r, 14)) or al_bool(al_num_eq(r, 15))))
                        )
                    )
                ) and
                al_bool((not (al_truthy(tc_r15_p) and al_num_eq(r, 15))))
            )
        )
    elif al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 114):
        return al_equal(nth(2, ins), 5)
    else:
        return None

# Match `[0..12 pure epilogue insns]; (21)` right after `(150 224 0)`, returning `(cons epi-rev rest-after-ret)` or nil.
# local
def xa_be_x64_mvclr_match_tail(xs, tc_r15_p, k, acc):
    if ((xs is None) or (k > 12)):
        return None
    elif al_equal(head(xs), [21]):
        return cons(acc, tail(xs))
    elif al_truthy(xa_be_x64_mvclr_epi_ins_p(head(xs), tc_r15_p)):
        return xa_be_x64_mvclr_match_tail(tail(xs), tc_r15_p, al_wrap((k + 1)), cons(head(xs), acc))
    else:
        return None

# Fold `(150 224 0); [epilogue]; (21)` -> `[epilogue]; (7 "__xa_x64_mvclr_ret")` in one IR list; returns `(cons cnt ir2)`.
# local
def xa_be_x64_mvclr_fold_ir(xs, tc_r15_p, cnt, acc):
    if (xs is None):
        return cons(cnt, (reverse(acc) if (cnt > 0) else None))
    else:
        ins = head(xs)
        r1 = tail(xs)
        if al_equal(ins, [150, 224, 0]):
            mt = xa_be_x64_mvclr_match_tail(r1, tc_r15_p, 0, None)
            if (mt is None):
                return xa_be_x64_mvclr_fold_ir(r1, tc_r15_p, cnt, cons(ins, acc))
            else:
                return xa_be_x64_mvclr_fold_ir(tail(mt), tc_r15_p, al_wrap((cnt + 1)), cons([7, "__xa_x64_mvclr_ret"], xa_append_fast(head(mt), acc)))
        else:
            return xa_be_x64_mvclr_fold_ir(r1, tc_r15_p, cnt, cons(ins, acc))

# Fold `(150 224 0); [epilogue]; (21)` across non-ISR `irs`, returning `(cons total-cnt new-irs)`.
# local
def xa_be_x64_mvclr_fold_irs(irs, skip_m, tc_r15_p, tot, acc):
    if (irs is None):
        return cons(tot, reverse(acc))
    else:
        ir = head(irs)
        lbl = (
            nth(1, head(ir))
            if (pairp(ir) and al_num_eq(head(head(ir)), 0) and stringp(nth(1, head(ir))))
            else ""
        )
        if ((not (skip_m is None)) and (lbl in skip_m)):
            return xa_be_x64_mvclr_fold_irs(tail(irs), skip_m, tc_r15_p, tot, cons(ir, acc))
        else:
            r = xa_be_x64_mvclr_fold_ir(ir, tc_r15_p, 0, None)
            return xa_be_x64_mvclr_fold_irs(tail(irs), skip_m, tc_r15_p, al_wrap((tot + head(r))), cons((ir if (tail(r) is None) else tail(r)), acc))

# Under `-Os --lib` (non-`-g`), fold remaining `movq $0, %gs:0xe0; [epilogue]; ret` tails across `(rt-irs, u-irs)`
# into `jmp __xa_x64_mvclr_ret` when `>= 2` sites qualify; returns `(list rt-irs2 u-irs2 stub-ir)`.
def xa_be_x64_outline_mvclr_ret_skip(rt_irs, u_irs, skip_m, tc_r15_p):
    r1 = xa_be_x64_mvclr_fold_irs(rt_irs, skip_m, tc_r15_p, 0, None)
    r2 = xa_be_x64_mvclr_fold_irs(u_irs, skip_m, tc_r15_p, head(r1), None)
    if (head(r2) < 2):
        return [rt_irs, u_irs, None]
    else:
        return [tail(r1), tail(r2), [[0, "__xa_x64_mvclr_ret"], [150, 224, 0], [21]]]

# Collect label map of x86-64 `"isr"` functions so `-Os --lib` tail-outlining never rewrites ISR exits.
def xa_be_x64_isr_lbls(funcs, fn_lbl_map, m):
    if (funcs is None):
        return m
    else:
        fn = head(funcs)
        return xa_be_x64_isr_lbls(tail(funcs), fn_lbl_map, (
            map_put(m, xa_be_x64_fn_lbl(xa_air_fn_name(fn), fn_lbl_map), True)
            if al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "isr"))
            else m
        ))

# Emit VEX lane-loader for `rt_r4_macc_u8_hw` AVX2 path: loads 16 u8s from `[r11]` with stride `r10` into `xmm2`,
# using masks in `xmm6` (even), `xmm7` (dup-even), `xmm8` (stride-4), `xmm11..13` (stride-3), clobbering `rax, xmm3..5`.
# local
def xa_r4x_macc_load_avx(acc):
    a0 = xa_asm(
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
    )
    a1 = xa_asm(xa_r4x_vxmm_mem(xa_asm(a0, label(11)), None, 2, 11, 0), add_ri(11, 16), jmp(18))
    a2 = xa_asm(
        xa_r4x_vex(xa_r4x_vxmm_mem(xa_asm(a1, label(12)), None, 2, 11, 0), 2, 0, 0, 2, 0, 2, 7, -1),
        add_ri(11, 16),
        jmp(18)
    )
    a3 = xa_asm(
        xa_r4x_vex(xa_r4x_vmovq_xm(xa_asm(a2, label(13)), 2, 11), 1, 0, 0, 2, 96, 2, 2, -1),
        add_ri(11, 8),
        jmp(18)
    )
    a4 = xa_asm(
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
    )
    a5 = xa_r4x_vex(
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
    )
    a6 = xa_asm(xa_r4x_vex(a5, 1, 0, 0, 2, 108, 2, 3, -1), add_ri(11, 32), jmp(18))
    a7 = xa_r4x_vxmm_mem(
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
    )
    a8 = xa_r4x_vex(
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
    )
    a9 = xa_asm(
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
    )
    aa = xa_r4x_vxmm_mem(
        xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_asm(a9, label(17)), None, 2, 11, 0), None, 3, 11, 16),
        None,
        4,
        11,
        32
    )
    ab = xa_r4x_vex(
        xa_r4x_vex(xa_r4x_vex(aa, 2, 0, 0, 2, 0, 2, 11, -1), 2, 0, 0, 3, 0, 3, 12, -1),
        2,
        0,
        0,
        4,
        0,
        4,
        13,
        -1
    )
    return xa_asm(
        xa_r4x_vex(xa_r4x_vex(ab, 1, 0, 0, 2, 235, 2, 3, -1), 1, 0, 0, 2, 235, 2, 4, -1),
        add_ri(11, 48),
        label(18)
    )

# Emit one contiguous stride-1 lane accumulation for `rt_r4_macc_u8_hw` AVX2 fast path (16 u8s from [preg] * cymm).
# local
def xa_r4x_macc_st1_lane(acc, preg, cymm):
    a0 = xa_asm(xa_r4x_vxmm_mem(acc, None, 2, preg, 0), add_ri(preg, 16))
    a1 = xa_r4x_vex(
        xa_r4x_vex(xa_r4x_vex(a0, 2, 0, 1, 0, 49, 3, 2, -1), 2, 0, 1, 3, 64, 3, cymm, -1),
        1,
        0,
        1,
        0,
        254,
        0,
        3,
        -1
    )
    return xa_r4x_vex(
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

# Emit register-resident all-stride-1 AVX2 fast path for `rt_r4_macc_u8_hw` (nl in 2..4, zero stack/branch loop).
# local
def xa_r4x_macc_avx_st1(acc):
    a0 = xa_asm(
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
    )
    a1 = xa_r4x_vex(xa_r4x_vmovq_xr(xa_asm(a0, mov_rm(0, 2, 16)), 11, 0), 2, 0, 1, 0, 88, 11, 11, -1)
    a2 = xa_r4x_vex(xa_r4x_vmovq_xr(xa_asm(a1, mov_rm(0, 2, 24)), 12, 0), 2, 0, 1, 0, 88, 12, 12, -1)
    a3 = xa_r4x_vex(
        xa_r4x_vmovq_xr(xa_asm(a2, cmp_ri(3, 3), jcc("b", 31), mov_rm(10, 6, 16), mov_rm(0, 2, 32)), 13, 0),
        2,
        0,
        1,
        0,
        88,
        13,
        13,
        -1
    )
    a4 = xa_r4x_vex(
        xa_r4x_vmovq_xr(xa_asm(a3, cmp_ri(3, 4), jcc("b", 31), mov_rm(11, 6, 24), mov_rm(0, 2, 40)), 14, 0),
        2,
        0,
        1,
        0,
        88,
        14,
        14,
        -1
    )
    a5 = xa_r4x_vex(xa_r4x_vex(xa_asm(a4, label(31)), 1, 0, 1, 0, 111, 0, 9, -1), 1, 0, 1, 0, 111, 1, 9, -1)
    a6 = xa_r4x_macc_st1_lane(xa_r4x_macc_st1_lane(a5, 8, 11), 9, 12)
    a7 = xa_r4x_macc_st1_lane(xa_asm(a6, cmp_ri(3, 2), jcc("e", 33)), 10, 13)
    a8 = xa_r4x_macc_st1_lane(xa_asm(a7, cmp_ri(3, 3), jcc("e", 33)), 11, 14)
    a9 = xa_r4x_vex(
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
    )
    return xa_asm(
        xa_r4x_vxmm_mem(a9, True, 0, 7, 0),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 31),
        vzeroupper(),
        jmp(29),
        label(34)
    )

# Emit 16-pixel AVX2 `vpshufb` + `vpmaddwd` + shift/pack/store body for packed RGB24/RGBA (`ymm2`=px0..7, `ymm3`=px8..15).
# local
def xa_r4x_macc_rgb_avx_step(acc, mrg0, mb0, mrg1, mb1):
    a0 = xa_r4x_vex(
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
    )
    a1 = xa_r4x_vex(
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
    )
    a2 = xa_r4x_vex(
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
    )
    a3 = xa_r4x_vex(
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
    )
    return xa_r4x_vxmm_mem(a3, True, 0, 7, 0)

# Emit shared packed RGB24/BGR24 (st==3) & RGBA/BGRA (st==4) narrow-coeff header check (|c_k| <= 32767);
# leaves base in r8, stride in r10, packed `(c0 | c1<<16)` in r0, `c2&65535` in r11; else jumps to `lfb`.
# local
def xa_r4x_macc_rgb_hdr(acc, l0, l1, l2, lfb):
    return xa_asm(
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

# Store RGB24 (st==3, 64 B) or RGBA (st==4, 32 B) deinterleave `pshufb` masks onto `[rsp+0..]`.
# local
def xa_r4x_macc_rgb_masks(acc, st4_p):
    if al_truthy(st4_p):
        return xa_r4x_st32s(
            xa_r4x_st32s(acc, 0, 0, [-2147385344, -2147123196, -2146861048, -2146598900]),
            0,
            16,
            [-2139062270, -2139062266, -2139062262, -2139062258]
        )
    else:
        return xa_r4x_st32s(
            xa_r4x_st32s(
                xa_r4x_st32s(
                    xa_r4x_st32s(acc, 0, 0, [-2147385344, -2147188733, -2146992122, -2146795511]),
                    0,
                    16,
                    [-2139062270, -2139062267, -2139062264, -2139062261]
                ),
                0,
                32,
                [-2147123196, -2146926585, -2146729974, -2146533363]
            ),
            0,
            48,
            [-2139062266, -2139062263, -2139062260, -2139062257]
        )

# Emit single-pass packed RGB24 (st==3) & RGBA (st==4) 3-lane narrow-coeff AVX2 fast path (16 px/iter via vpmaddwd).
# local
def xa_r4x_macc_avx_rgb(acc):
    a0 = xa_r4x_macc_rgb_hdr(acc, 40, 47, 41, 59)
    a1 = xa_r4x_vex(
        xa_r4x_vmovq_xr(xa_r4x_vex(xa_r4x_vmovq_xr(a0, 6, 0), 2, 0, 1, 0, 88, 6, 6, -1), 7, 11),
        2,
        0,
        1,
        0,
        88,
        7,
        7,
        -1
    )
    a2 = xa_r4x_macc_rgb_masks(xa_asm(a1, cmp_ri(10, 4), jcc("e", 44)), None)
    a3 = xa_r4x_vxmm_mem(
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
    )
    a4 = xa_r4x_vex(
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
    )
    a5 = xa_r4x_vex(
        xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(xa_asm(a4, label(42)), None, 2, 8, 0), None, 4, 8, 12),
        3,
        0,
        1,
        2,
        56,
        2,
        4,
        1
    )
    a6 = xa_r4x_vex(
        xa_r4x_vxmm_mem(xa_r4x_vxmm_mem(a5, None, 3, 8, 24), None, 5, 8, 32),
        3,
        0,
        1,
        3,
        56,
        3,
        5,
        1
    )
    a7 = xa_r4x_macc_rgb_masks(xa_asm(
        xa_r4x_macc_rgb_avx_step(a6, 11, 12, 13, 14),
        add_ri(8, 48),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 42),
        vzeroupper(),
        jmp(29),
        label(44)
    ), True)
    a8 = xa_r4x_vex(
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
    )
    a9 = xa_r4x_macc_rgb_avx_step(xa_asm(a8, label(45), vmovdqu_ym(2, 8, 0), vmovdqu_ym(3, 8, 32)), 11, 12, 11, 12)
    return xa_asm(
        a9,
        add_ri(8, 64),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 45),
        vzeroupper(),
        jmp(29),
        label(59)
    )

# Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0` AVX2 body (mode==2).
# local
def xa_r4x_macc_avx_body(acc):
    a3 = xa_r4x_vmovq_xr(
        xa_asm(
            xa_r4x_vex(xa_r4x_vmovq_xr(xa_asm(acc, mov_rm(0, 2, 80)), 9, 0), 2, 0, 1, 0, 88, 9, 9, -1),
            mov_rm(0, 2, 88)
        ),
        10,
        0
    )
    as_ = xa_r4x_macc_avx_rgb(xa_r4x_macc_avx_st1(a3))
    a0 = xa_r4x_st32s(
        xa_r4x_st32s(
            xa_r4x_st32s(
                xa_r4x_st32s(
                    xa_r4x_st32s(
                        xa_r4x_st32s(as_, 0, 0, [100925952, 235670024, -2139062144, -2139062144]),
                        0,
                        16,
                        [33685504, 101057540, 168429576, 235801612]
                    ),
                    0,
                    32,
                    [201851904, -2139062144, -2139062144, -2139062144]
                ),
                0,
                48,
                [151388928, -2139091188, -2139062144, -2139062144]
            ),
            0,
            64,
            [-2139062144, 84050048, -2146563320, -2139062144]
        ),
        0,
        80,
        [-2139062144, -2139062144, 25198720, 218760964]
    )
    a1 = xa_r4x_vxmm_mem(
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
    )
    a4 = xa_asm(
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
    )
    a5 = xa_r4x_macc_load_avx(a4)
    a6 = xa_asm(
        a5,
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 4),
        mov_mr(0, 96, 11),
        mov_rr(0, 9),
        shl_ri(0, 3),
        add_rr(0, 2),
        mov_rm(0, 0, 16)
    )
    a7 = xa_r4x_vex(xa_r4x_vmovq_xr(a6, 5, 0), 2, 0, 1, 0, 88, 5, 5, -1)
    a8 = xa_r4x_vex(
        xa_r4x_vex(xa_r4x_vex(a7, 2, 0, 1, 0, 49, 3, 2, -1), 2, 0, 1, 3, 64, 3, 5, -1),
        1,
        0,
        1,
        0,
        254,
        0,
        3,
        -1
    )
    a9 = xa_r4x_vex(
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
    )
    aa = xa_asm(a9, add_ri(9, 1), mov_rm(0, 2, 0), cmp_rr(9, 0), jcc("b", 2))
    ab = xa_r4x_vex(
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
    )
    return xa_asm(
        xa_r4x_vxmm_mem(ab, True, 0, 7, 0),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 1),
        vzeroupper(),
        jmp(29)
    )

# Emit one 4-pixel SSSE3 `pshufb` + `pmaddwd` + shift chunk from `[r8 + off]` into `dst-xmm`.
# local
def xa_r4x_macc_sse_q(acc, dst_xmm, off, mrg, mb):
    a0 = xa_asm(acc, movdqu_xm(dst_xmm, 8, off), movdqa_xx(3, dst_xmm))
    a1 = xa_r4x_sse38(xa_r4x_sse38(a0, 0, dst_xmm, mrg), 0, 3, mb)
    a2 = xa_r4x_sse2(xa_r4x_sse2(a1, 245, dst_xmm, 6), 245, 3, 7)
    return xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(a2, 254, dst_xmm, 3), 254, dst_xmm, 9), 226, dst_xmm, 10)

# Emit single-pass packed RGB24 (st==3) & RGBA (st==4) SSSE3 fast path (16 px/iter, mode==1 so |c_k| <= 32767).
# local
def xa_r4x_macc_sse_rgb(acc):
    a0 = xa_asm(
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
    )
    a1 = xa_asm(
        xa_r4x_macc_rgb_masks(a0, None),
        movdqu_xm(11, 4, 0),
        movdqu_xm(12, 4, 16),
        movdqu_xm(13, 4, 32),
        movdqu_xm(14, 4, 48),
        label(62)
    )
    a2 = xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(a1, 0, 0, 11, 12), 1, 12, 11, 12), 4, 24, 11, 12), 5, 32, 13, 14)
    a3 = xa_asm(
        xa_r4x_macc_rgb_masks(xa_asm(
            xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(a2, 107, 0, 1), 107, 4, 5), 103, 0, 4),
            movdqu_mx(7, 0, 0),
            add_ri(8, 48),
            add_ri(7, 16),
            sub_ri(1, 16),
            jcc("ne", 62),
            jmp(29),
            label(64)
        ), True),
        movdqu_xm(11, 4, 0),
        movdqu_xm(12, 4, 16),
        label(65)
    )
    a4 = xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(xa_r4x_macc_sse_q(a3, 0, 0, 11, 12), 1, 16, 11, 12), 4, 32, 11, 12), 5, 48, 11, 12)
    return xa_asm(
        xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(a4, 107, 0, 1), 107, 4, 5), 103, 0, 4),
        movdqu_mx(7, 0, 0),
        add_ri(8, 64),
        add_ri(7, 16),
        sub_ri(1, 16),
        jcc("ne", 65),
        jmp(29),
        label(69)
    )

# Emit SSSE3 narrow-coeff body for `rt_r4_macc_u8_hw` (mode==1, |c_k| <= 32767, 16 B/iter RGB24/RGBA + 8 B/iter generic).
# local
def xa_r4x_macc_sse_body(acc):
    a0 = xa_asm(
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
    )
    a2 = xa_r4x_sse2(xa_asm(a0, movdqu_xm(2, 4, 64)), 96, 2, 11)
    a3 = xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(xa_asm(a2, movdqa_xx(3, 2)), 97, 3, 11), 245, 3, 5), 254, 0, 3)
    a4 = xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(a3, 105, 2, 11), 245, 2, 5), 254, 1, 2)
    a5 = xa_asm(a4, add_ri(9, 1), mov_rm(0, 2, 0), cmp_rr(9, 0), jcc("b", 22))
    a6 = xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(xa_r4x_sse2(a5, 226, 0, 10), 226, 1, 10), 107, 0, 1), 103, 0, 0)
    return xa_asm(xa_r4x_movq_mx(a6, 7, 0), add_ri(7, 8), sub_ri(1, 8), jcc("ne", 21))

# Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`.
def xa_r4x_macc_u8_ir():
    a0 = xa_asm(None, label("rt_r4_macc_u8_hw"), push(3), sub_ri(4, 128), cmp_ri(8, 2), jcc("ne", 20))
    a1 = xa_r4x_macc_sse_body(xa_r4x_macc_avx_body(a0))
    return reverse(xa_asm(a1, label(29), xor_rr(0, 0), add_ri(4, 128), pop(3), ret()))

