# [Alien pure view (python) | 84 fns, 0 structs | 1 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Valtype byte for i32 values.
def xa_obj_wasm_i32():
    return 127

# Valtype byte for i64 values.
def xa_obj_wasm_i64():
    return 126

# Valtype byte for f32 values.
def xa_obj_wasm_f32():
    return 125

# Valtype byte for f64 values.
def xa_obj_wasm_f64():
    return 124

# Block type byte for an empty (void) structured block.
def xa_obj_wasm_bt_void():
    return 64

# Prepend one byte (masked to 0..255) onto a reversed accumulator.
def xa_obj_wasm_b(x, acc):
    return cons((x & 255), acc)

# Prepend a list of literal bytes (in forward order) onto a reversed accumulator.
def xa_obj_wasm_bs(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_obj_wasm_bs(tail(xs), cons(head(xs), acc))

# Prepend an unsigned LEB128 integer (any non-negative magnitude, BigInt-safe) onto a reversed accumulator.
def xa_obj_wasm_uleb(v, acc):
    if (v < 0):
        raise RuntimeError("xa-obj-wasm: negative unsigned LEB128 immediate")
    else:
        return xa_obj_wasm_uleb_loop(v, acc)

# Emit the remaining groups after checking the unsigned LEB128 input.
def xa_obj_wasm_uleb_loop(v, acc):
    byte = (v % 128)
    rest = al_div((v - byte), 128)
    if al_num_eq(rest, 0):
        return cons(byte, acc)
    else:
        return xa_obj_wasm_uleb_loop(rest, cons((byte + 128), acc))

# Prepend a signed LEB128 integer (BigInt-safe, floored arithmetic) onto a reversed accumulator.
def xa_obj_wasm_sleb(v, acc):
    byte = (v % 128)
    rest = al_div((v - byte), 128)
    sign = (byte & 64)
    if ((al_num_eq(rest, 0) and al_num_eq(sign, 0)) or (al_num_eq(rest, -1) and al_num_eq(sign, 64))):
        return cons(byte, acc)
    else:
        return xa_obj_wasm_sleb(rest, cons((byte + 128), acc))

# Normalize a raw 64-bit bit pattern for the signed LEB128 representation.
def xa_obj_wasm_norm_i64(v):
    if ((v >= -9223372036854775808) and (v < 9223372036854775808)):
        return v
    else:
        m = (v % 18446744073709551616)
        if (m >= 9223372036854775808):
            return (m - 18446744073709551616)
        else:
            return m

# Normalize an integer into the signed 32-bit range.
def xa_obj_wasm_norm_i32(v):
    m = (v % 4294967296)
    if (m >= 2147483648):
        return (m - 4294967296)
    else:
        return m

# Prepend a little-endian fixed-width unsigned integer of `n` bytes onto a reversed accumulator.
def xa_obj_wasm_le(v, n, acc):
    if (n <= 0):
        return acc
    else:
        byte = (v % 256)
        return xa_obj_wasm_le(al_div((v - byte), 256), al_wrap((n - 1)), cons(byte, acc))

# Prepend the raw bytes of a string (length-prefixed as a wasm `name`) onto a reversed accumulator.
def xa_obj_wasm_name(s, acc):
    return xa_obj_wasm_str_bytes(s, 0, al_len(s), xa_obj_wasm_uleb(al_len(s), acc))

# Prepend the bytes of `s[i..n)` onto a reversed accumulator.
def xa_obj_wasm_str_bytes(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_obj_wasm_str_bytes(s, al_wrap((i + 1)), n, cons(al_at(s, i), acc))

# Prepend a forward byte list onto a reversed accumulator (alias of xa-obj-wasm-bs for clarity at call sites).
def xa_obj_wasm_fwd(xs, acc):
    return xa_obj_wasm_bs(xs, acc)

# Return the length of a list without Stage-0 recursion.
def xa_obj_wasm_len(xs):
    return xa_obj_wasm_len_loop(xs, 0)

# Tail-recursive list length counter.
def xa_obj_wasm_len_loop(xs, n):
    if (xs is None):
        return n
    else:
        return xa_obj_wasm_len_loop(tail(xs), al_wrap((n + 1)))

# Reverse a list (forward bytes from a reversed accumulator).
def xa_obj_wasm_rev(xs):
    return reverse(xs)

# Emit a one-byte opcode.
def xa_obj_wasm_op(code, acc):
    return cons(code, acc)

# Emit an opcode followed by one unsigned LEB immediate (local/global/func/label indices).
def xa_obj_wasm_op_u(code, x, acc):
    return xa_obj_wasm_uleb(x, cons(code, acc))

# Emit an opcode followed by two unsigned LEB immediates (call_indirect, memarg).
def xa_obj_wasm_op_uu(code, x, y, acc):
    return xa_obj_wasm_uleb(y, xa_obj_wasm_uleb(x, cons(code, acc)))

# Emit `i32.const v`.
def xa_obj_wasm_i32_const(v, acc):
    return xa_obj_wasm_sleb(xa_obj_wasm_norm_i32(v), cons(65, acc))

# Emit `i64.const v`.
def xa_obj_wasm_i64_const(v, acc):
    return xa_obj_wasm_sleb(xa_obj_wasm_norm_i64(v), cons(66, acc))

# Emit `f64.const` from a raw 64-bit IEEE bit pattern (any integer; normalized to u64 little-endian).
def xa_obj_wasm_f64_const_bits(bits, acc):
    return xa_obj_wasm_le((bits % 18446744073709551616), 8, cons(68, acc))

# Emit `f32.const` from a raw 32-bit IEEE bit pattern.
def xa_obj_wasm_f32_const_bits(bits, acc):
    return xa_obj_wasm_le((bits % 4294967296), 4, cons(67, acc))

# Emit `local.get i`.
def xa_obj_wasm_local_get(i, acc):
    return xa_obj_wasm_uleb(i, cons(32, acc))

# Emit `local.set i`.
def xa_obj_wasm_local_set(i, acc):
    return xa_obj_wasm_uleb(i, cons(33, acc))

# Emit `local.tee i`.
def xa_obj_wasm_local_tee(i, acc):
    return xa_obj_wasm_uleb(i, cons(34, acc))

# Emit `global.get i`.
def xa_obj_wasm_global_get(i, acc):
    return xa_obj_wasm_uleb(i, cons(35, acc))

# Emit `global.set i`.
def xa_obj_wasm_global_set(i, acc):
    return xa_obj_wasm_uleb(i, cons(36, acc))

# Emit `call f`.
def xa_obj_wasm_call(f, acc):
    return xa_obj_wasm_uleb(f, cons(16, acc))

# Emit `return_call f` (tail-call proposal).
def xa_obj_wasm_return_call(f, acc):
    return xa_obj_wasm_uleb(f, cons(18, acc))

# Emit `call_indirect type table0`.
def xa_obj_wasm_call_indirect(ty, acc):
    return cons(0, xa_obj_wasm_uleb(ty, cons(17, acc)))

# Emit `return_call_indirect type table0` (tail-call proposal).
def xa_obj_wasm_return_call_indirect(ty, acc):
    return cons(0, xa_obj_wasm_uleb(ty, cons(19, acc)))

# Emit `br depth`.
def xa_obj_wasm_br(d, acc):
    return xa_obj_wasm_uleb(d, cons(12, acc))

# Emit `br_if depth`.
def xa_obj_wasm_br_if(d, acc):
    return xa_obj_wasm_uleb(d, cons(13, acc))

# Emit `br_table` with a forward list of label depths and a default depth.
def xa_obj_wasm_br_table(depths, dflt, acc):
    return xa_obj_wasm_uleb(dflt, xa_obj_wasm_br_table_loop(depths, xa_obj_wasm_uleb(xa_obj_wasm_len(depths), cons(14, acc))))

# Emit each br_table target depth.
def xa_obj_wasm_br_table_loop(ds, acc):
    if (ds is None):
        return acc
    else:
        return xa_obj_wasm_br_table_loop(tail(ds), xa_obj_wasm_uleb(head(ds), acc))

# Emit `block` with a block type byte (64 = void, or a valtype byte).
def xa_obj_wasm_block(bt, acc):
    return cons(bt, cons(2, acc))

# Emit `loop` with a block type byte.
def xa_obj_wasm_loop(bt, acc):
    return cons(bt, cons(3, acc))

# Emit `if` with a block type byte.
def xa_obj_wasm_if(bt, acc):
    return cons(bt, cons(4, acc))

# Emit `else`.
def xa_obj_wasm_else(acc):
    return cons(5, acc)

# Emit `end`.
def xa_obj_wasm_end(acc):
    return cons(11, acc)

# Emit `return`.
def xa_obj_wasm_return(acc):
    return cons(15, acc)

# Emit `unreachable`.
def xa_obj_wasm_unreachable(acc):
    return cons(0, acc)

# Emit `drop`.
def xa_obj_wasm_drop(acc):
    return cons(26, acc)

# Emit `select` (numeric operands).
def xa_obj_wasm_select(acc):
    return cons(27, acc)

# Emit a load/store opcode with memarg (align log2, offset).
def xa_obj_wasm_mem(code, align, off, acc):
    return xa_obj_wasm_uleb(off, xa_obj_wasm_uleb(align, cons(code, acc)))

# Emit `memory.size 0`.
def xa_obj_wasm_memory_size(acc):
    return cons(0, cons(63, acc))

# Emit `memory.grow 0`.
def xa_obj_wasm_memory_grow(acc):
    return cons(0, cons(64, acc))

# Emit a 0xFC-prefixed opcode (saturating truncation and bulk memory) with sub-opcode `sub`.
def xa_obj_wasm_fc(sub, acc):
    return xa_obj_wasm_uleb(sub, cons(252, acc))

# Emit `memory.copy 0 0`.
def xa_obj_wasm_memory_copy(acc):
    return cons(0, cons(0, xa_obj_wasm_fc(10, acc)))

# Emit `memory.fill 0`.
def xa_obj_wasm_memory_fill(acc):
    return cons(0, xa_obj_wasm_fc(11, acc))

# Emit legacy-EH `try` with a block type.
def xa_obj_wasm_try(bt, acc):
    return cons(bt, cons(6, acc))

# Emit legacy-EH `catch tag`.
def xa_obj_wasm_catch(tag, acc):
    return xa_obj_wasm_uleb(tag, cons(7, acc))

# Emit legacy-EH `catch_all`.
def xa_obj_wasm_catch_all(acc):
    return cons(25, acc)

# Emit legacy-EH `throw tag`.
def xa_obj_wasm_throw(tag, acc):
    return xa_obj_wasm_uleb(tag, cons(8, acc))

# Emit legacy-EH `rethrow depth`.
def xa_obj_wasm_rethrow(d, acc):
    return xa_obj_wasm_uleb(d, cons(9, acc))

# Fetch an alist entry value from a module spec, or nil.
def xa_obj_wasm_spec_get(spec, k):
    if (spec is None):
        return None
    elif al_eq(head(head(spec)), k):
        return tail(head(spec))
    else:
        return xa_obj_wasm_spec_get(tail(spec), k)

# Prepend a vector of valtypes (length-prefixed) onto a reversed accumulator.
def xa_obj_wasm_valtypes(vs, acc):
    return xa_obj_wasm_bs(vs, xa_obj_wasm_uleb(xa_obj_wasm_len(vs), acc))

# Encode the type section entries.
def xa_obj_wasm_enc_types(ts, acc):
    if (ts is None):
        return acc
    else:
        t0 = head(ts)
        return xa_obj_wasm_enc_types(tail(ts), xa_obj_wasm_valtypes(nth(1, t0), xa_obj_wasm_valtypes(nth(0, t0), cons(96, acc))))

# Encode function import entries.
def xa_obj_wasm_enc_imports(is_, acc):
    if (is_ is None):
        return acc
    else:
        i0 = head(is_)
        return xa_obj_wasm_enc_imports(tail(is_), xa_obj_wasm_uleb(nth(2, i0), cons(0, xa_obj_wasm_name(nth(1, i0), xa_obj_wasm_name(nth(0, i0), acc)))))

# Encode the function section (type index per defined function).
def xa_obj_wasm_enc_funcsec(fs, acc):
    if (fs is None):
        return acc
    else:
        return xa_obj_wasm_enc_funcsec(tail(fs), xa_obj_wasm_uleb(nth(0, head(fs)), acc))

# Encode resizable limits (min, optional max).
def xa_obj_wasm_limits(mn, mx, acc):
    if (mx is None):
        return xa_obj_wasm_uleb(mn, cons(0, acc))
    else:
        return xa_obj_wasm_uleb(mx, xa_obj_wasm_uleb(mn, cons(1, acc)))

# Encode global entries.
def xa_obj_wasm_enc_globals(gs, acc):
    if (gs is None):
        return acc
    else:
        g = head(gs)
        return xa_obj_wasm_enc_globals(tail(gs), cons(11, xa_obj_wasm_bs(nth(2, g), cons((1 if al_truthy(nth(1, g)) else 0), cons(nth(0, g), acc)))))

# Reject duplicate names across all export kinds before producing an invalid module.
def xa_obj_wasm_check_exports(es, seen):
    if (es is None):
        return True
    else:
        name = nth(0, head(es))
        if (name in seen):
            raise RuntimeError(("unsupported on wasm32: duplicate export name " + name))
        else:
            return xa_obj_wasm_check_exports(tail(es), map_put(seen, name, True))

# Encode export entries.
def xa_obj_wasm_enc_exports(es, acc):
    if (es is None):
        return acc
    else:
        e = head(es)
        return xa_obj_wasm_enc_exports(tail(es), xa_obj_wasm_uleb(nth(2, e), cons(nth(1, e), xa_obj_wasm_name(nth(0, e), acc))))

# Encode a list of unsigned indices (length-prefixed).
def xa_obj_wasm_idx_vec(xs, acc):
    return xa_obj_wasm_idx_loop(xs, xa_obj_wasm_uleb(xa_obj_wasm_len(xs), acc))

# Encode each index of an index vector.
def xa_obj_wasm_idx_loop(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_obj_wasm_idx_loop(tail(xs), xa_obj_wasm_uleb(head(xs), acc))

# Encode active element segments for table 0 (flags 0, i32.const offset).
def xa_obj_wasm_enc_elems(es, acc):
    if (es is None):
        return acc
    else:
        e = head(es)
        return xa_obj_wasm_enc_elems(tail(es), xa_obj_wasm_idx_vec(nth(1, e), cons(11, xa_obj_wasm_i32_const(nth(0, e), cons(0, acc)))))

# Encode active data segments for memory 0 (flags 0, i32.const offset).
def xa_obj_wasm_enc_datas(ds, acc):
    if (ds is None):
        return acc
    else:
        d = head(ds)
        bs = nth(1, d)
        return xa_obj_wasm_enc_datas(tail(ds), xa_obj_wasm_bs(bs, xa_obj_wasm_uleb(xa_obj_wasm_len(bs), cons(11, xa_obj_wasm_i32_const(nth(0, d), cons(0, acc))))))

# Compress a list of local valtypes into (count type) runs (reversed run list).
def xa_obj_wasm_local_runs(ls, cur, cnt, acc):
    if (ls is None):
        if (cnt > 0):
            return cons([cnt, cur], acc)
        else:
            return acc
    elif ((cnt > 0) and al_equal(head(ls), cur)):
        return xa_obj_wasm_local_runs(tail(ls), cur, al_wrap((cnt + 1)), acc)
    else:
        return xa_obj_wasm_local_runs(tail(ls), head(ls), 1, (cons([cnt, cur], acc) if (cnt > 0) else acc))

# Encode local declaration runs (already in forward order).
def xa_obj_wasm_enc_local_runs(rs, acc):
    if (rs is None):
        return acc
    else:
        return xa_obj_wasm_enc_local_runs(tail(rs), cons(nth(1, head(rs)), xa_obj_wasm_uleb(nth(0, head(rs)), acc)))

# Encode one function body (locals + instructions + end) as a size-prefixed entry.
def xa_obj_wasm_enc_body(f, acc):
    runs = reverse(xa_obj_wasm_local_runs(nth(1, f), 0, 0, None))
    hdr = xa_obj_wasm_enc_local_runs(runs, xa_obj_wasm_uleb(xa_obj_wasm_len(runs), None))
    body = nth(2, f)
    sz = al_wrap((al_wrap((xa_obj_wasm_len(hdr) + xa_obj_wasm_len(body))) + 1))
    return cons(11, xa_obj_wasm_bs(body, xa_obj_wasm_bs(reverse(hdr), xa_obj_wasm_uleb(sz, acc))))

# Encode all function bodies of the code section.
def xa_obj_wasm_enc_code(fs, acc):
    if (fs is None):
        return acc
    else:
        return xa_obj_wasm_enc_code(tail(fs), xa_obj_wasm_enc_body(head(fs), acc))

# Encode the function-name subsection entries (index, name).
def xa_obj_wasm_enc_fnames(ns, i, acc):
    if (ns is None):
        return acc
    else:
        return xa_obj_wasm_enc_fnames(tail(ns), al_wrap((i + 1)), xa_obj_wasm_name(head(ns), xa_obj_wasm_uleb(i, acc)))

# Append a section `(id size content)` given its REVERSED content accumulator; skipped when `emit-p` is nil.
def xa_obj_wasm_section(id, content_rev, emit_p, acc):
    if (not al_truthy(emit_p)):
        return acc
    else:
        return xa_obj_wasm_bs(reverse(content_rev), xa_obj_wasm_uleb(xa_obj_wasm_len(content_rev), cons(id, acc)))

# Encode a module spec alist into the forward byte list of a binary .wasm module.
def xa_obj_wasm_emit(spec):
    types = xa_obj_wasm_spec_get(spec, sym("types"))
    imports = xa_obj_wasm_spec_get(spec, sym("imports"))
    funcs = xa_obj_wasm_spec_get(spec, sym("funcs"))
    table = xa_obj_wasm_spec_get(spec, sym("table"))
    memory = xa_obj_wasm_spec_get(spec, sym("memory"))
    tags = xa_obj_wasm_spec_get(spec, sym("tags"))
    globals = xa_obj_wasm_spec_get(spec, sym("globals"))
    exports = xa_obj_wasm_spec_get(spec, sym("exports"))
    _ = xa_obj_wasm_check_exports(exports, {})
    start = xa_obj_wasm_spec_get(spec, sym("start"))
    elems = xa_obj_wasm_spec_get(spec, sym("elems"))
    datas = xa_obj_wasm_spec_get(spec, sym("datas"))
    names = xa_obj_wasm_spec_get(spec, sym("names"))
    customs = xa_obj_wasm_spec_get(spec, sym("customs"))
    a0 = xa_obj_wasm_bs([0, 97, 115, 109, 1, 0, 0, 0], None)
    a1 = xa_obj_wasm_section(1, xa_obj_wasm_enc_types(types, xa_obj_wasm_uleb(xa_obj_wasm_len(types), None)), al_bool((not (types is None))), a0)
    a2 = xa_obj_wasm_section(2, xa_obj_wasm_enc_imports(imports, xa_obj_wasm_uleb(xa_obj_wasm_len(imports), None)), al_bool((not (imports is None))), a1)
    a3 = xa_obj_wasm_section(3, xa_obj_wasm_enc_funcsec(funcs, xa_obj_wasm_uleb(xa_obj_wasm_len(funcs), None)), al_bool((not (funcs is None))), a2)
    a4 = xa_obj_wasm_section(4, (None if (table is None) else xa_obj_wasm_limits(nth(0, table), nth(1, table), [112, 1])), al_bool((not (table is None))), a3)
    a5 = xa_obj_wasm_section(5, (None if (memory is None) else xa_obj_wasm_limits(nth(0, memory), nth(1, memory), [1])), al_bool((not (memory is None))), a4)
    a5t = xa_obj_wasm_section(13, xa_obj_wasm_enc_tags(tags, xa_obj_wasm_uleb(xa_obj_wasm_len(tags), None)), al_bool((not (tags is None))), a5)
    a6 = xa_obj_wasm_section(6, xa_obj_wasm_enc_globals(globals, xa_obj_wasm_uleb(xa_obj_wasm_len(globals), None)), al_bool((not (globals is None))), a5t)
    a7 = xa_obj_wasm_section(7, xa_obj_wasm_enc_exports(exports, xa_obj_wasm_uleb(xa_obj_wasm_len(exports), None)), al_bool((not (exports is None))), a6)
    a8 = xa_obj_wasm_section(8, (None if (start is None) else xa_obj_wasm_uleb(start, None)), al_bool((not (start is None))), a7)
    a9 = xa_obj_wasm_section(9, xa_obj_wasm_enc_elems(elems, xa_obj_wasm_uleb(xa_obj_wasm_len(elems), None)), al_bool((not (elems is None))), a8)
    a10 = xa_obj_wasm_section(10, xa_obj_wasm_enc_code(funcs, xa_obj_wasm_uleb(xa_obj_wasm_len(funcs), None)), al_bool((not (funcs is None))), a9)
    a11 = xa_obj_wasm_section(11, xa_obj_wasm_enc_datas(datas, xa_obj_wasm_uleb(xa_obj_wasm_len(datas), None)), al_bool((not (datas is None))), a10)
    __th_1 = (
        a11
        if (names is None)
        else (
            lambda sub:
                (
                    lambda sub1:
                        (
                            lambda content:
                                xa_obj_wasm_section(0, xa_obj_wasm_bs(reverse(sub1), content), True, a11)
                        )(xa_obj_wasm_name("name", None))
                )(xa_obj_wasm_bs(reverse(sub), xa_obj_wasm_uleb(xa_obj_wasm_len(sub), [1])))
        )(xa_obj_wasm_enc_fnames(names, 0, xa_obj_wasm_uleb(xa_obj_wasm_len(names), None)))
    )
    __th_2 = xa_obj_wasm_enc_customs(customs, __th_1)
    return reverse(__th_2)

# Append custom sections (name, raw string payload).
def xa_obj_wasm_enc_customs(cs, acc):
    if (cs is None):
        return acc
    else:
        c = head(cs)
        return xa_obj_wasm_enc_customs(tail(cs), xa_obj_wasm_section(0, xa_obj_wasm_str_bytes(nth(1, c), 0, al_len(nth(1, c)), xa_obj_wasm_name(nth(0, c), None)), True, acc))

# Encode exception tag entries (attribute 0 = exception, function type index).
def xa_obj_wasm_enc_tags(ts, acc):
    if (ts is None):
        return acc
    else:
        return xa_obj_wasm_enc_tags(tail(ts), xa_obj_wasm_uleb(head(ts), cons(0, acc)))

# Build a small module exercising every section and the tail-call, br_table, memory and EH encoders.
def xa_obj_wasm_selftest_spec():
    i64_2 = xa_obj_wasm_i64()
    i32 = xa_obj_wasm_i32()
    b0 = (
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
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_23:
                                                                                                                                                                                            (lambda __th_24: xa_obj_wasm_return_call(2, __th_24))(xa_obj_wasm_local_get(1, __th_23))
                                                                                                                                                                                    )(xa_obj_wasm_end(__th_22))
                                                                                                                                                                            )(xa_obj_wasm_end(__th_21))
                                                                                                                                                                    )(xa_obj_wasm_br(0, __th_20))
                                                                                                                                                            )(xa_obj_wasm_local_set(0, __th_19))
                                                                                                                                                    )(xa_obj_wasm_op(125, __th_18))
                                                                                                                                            )(xa_obj_wasm_i64_const(1, __th_17))
                                                                                                                                    )(xa_obj_wasm_local_get(0, __th_16))
                                                                                                                            )(xa_obj_wasm_local_set(1, __th_15))
                                                                                                                    )(xa_obj_wasm_op(124, __th_14))
                                                                                                            )(xa_obj_wasm_local_get(0, __th_13))
                                                                                                    )(xa_obj_wasm_local_get(1, __th_12))
                                                                                            )(xa_obj_wasm_end(__th_11))
                                                                                    )(xa_obj_wasm_br_table([0, 0], 0, __th_10))
                                                                            )(xa_obj_wasm_i32_const(0, __th_9))
                                                                    )(xa_obj_wasm_block(64, __th_8))
                                                            )(xa_obj_wasm_br_if(1, __th_7))
                                                    )(xa_obj_wasm_op(80, __th_6))
                                            )(xa_obj_wasm_local_get(0, __th_5))
                                    )(xa_obj_wasm_loop(64, __th_4))
                            )(xa_obj_wasm_block(64, __th_3))
                    )(xa_obj_wasm_local_set(1, __th_2))
            )(xa_obj_wasm_i64_const(0, __th_1))
    )(None)
    b1 = (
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
                                                    (lambda __th_7: xa_obj_wasm_drop(__th_7))(xa_obj_wasm_memory_size(__th_6))
                                            )(xa_obj_wasm_mem(41, 3, 0, __th_5))
                                    )(xa_obj_wasm_i32_const(4096, __th_4))
                            )(xa_obj_wasm_mem(55, 3, 0, __th_3))
                    )(xa_obj_wasm_local_get(0, __th_2))
            )(xa_obj_wasm_i32_const(4096, __th_1))
    )(None)
    b2 = (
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
                                                                    (lambda __th_9: xa_obj_wasm_return_call_indirect(0, __th_9))(xa_obj_wasm_i32_const(0, __th_8))
                                                            )(xa_obj_wasm_i64_const(5, __th_7))
                                                    )(xa_obj_wasm_drop(__th_6))
                                            )(xa_obj_wasm_i64_const(-7046029254386353131, __th_5))
                                    )(xa_obj_wasm_end(__th_4))
                            )(xa_obj_wasm_catch(0, __th_3))
                    )(xa_obj_wasm_throw(0, __th_2))
            )(xa_obj_wasm_try(64, __th_1))
    )(None)
    b3 = (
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
                                                    (lambda __th_7: xa_obj_wasm_drop(__th_7))(xa_obj_wasm_memory_grow(__th_6))
                                            )(xa_obj_wasm_i32_const(1, __th_5))
                                    )(xa_obj_wasm_global_set(0, __th_4))
                            )(xa_obj_wasm_op(133, __th_3))
                    )(xa_obj_wasm_i64_const(9223372036854775808, __th_2))
            )(xa_obj_wasm_call(0, __th_1))
    )(None)
    return [
        cons(sym("types"), [[[i64_2], [i64_2]], [None, [i64_2]], [None, None]]),
        cons(sym("imports"), [["fixture", "init", 1]]),
        cons(
            sym("funcs"),
            [[0, [i64_2], reverse(b0)], [0, None, reverse(b1)], [1, None, reverse(b2)], [2, None, reverse(b3)]]
        ),
        cons(sym("table"), [1, 1]),
        cons(sym("memory"), [1, 16]),
        cons(sym("tags"), [2]),
        cons(sym("globals"), [[i64_2, True, reverse(xa_obj_wasm_i64_const(0, None))]]),
        cons(sym("exports"), [["sum", 0, 1], ["eh", 0, 3], ["memory", 2, 0], ["g0", 3, 0]]),
        cons(sym("start"), 4),
        cons(sym("elems"), [[0, [2]]]),
        cons(sym("datas"), [[8192, [104, 105]]]),
        cons(sym("names"), ["fixture_init", "sum", "mem_rt", "eh", "fixture_start"]),
        cons(sym("customs"), [["alien.fixture", "encoder"]])
    ]

# Encode the self-test module (validated live by tests/multi_target/wasm32_e2e_test.aln under node/bun).
def xa_obj_wasm_selftest_bytes():
    return xa_obj_wasm_emit(xa_obj_wasm_selftest_spec())

# CLI entry (`alien-compiler --call xa-obj-wasm-selftest-cli -- <out.wasm>`) writing the encoder self-test module.
# !caps: (!io !fs)
def xa_obj_wasm_selftest_cli():
    av = xa_obj_cli_after_dd(sys_argv())
    out = (head(av) if pairp(av) else "selftest.wasm")
    xa_obj_write_file(out, xa_obj_wasm_selftest_bytes())
    return 0

