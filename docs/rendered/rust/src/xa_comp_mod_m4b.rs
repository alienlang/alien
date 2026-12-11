// [Alien pure view (rust) | 124 fns, 0 structs | 0 effectful]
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Smallest cons-cell count shipped as a global-DAG static image; 16 packs medium quoted lists off the startup heap.
pub fn xa_qs_min_cells() -> Val {
    16
}

/// Whether the global static quote DAG totals 64Ki+ cells, the compiler-sized case `xa-qs-prefault-ir` serves.
pub fn xa_qs_prefault_p(ncells: Val) -> Val {
    (ncells >= 65536)
}

/// Count the cons cells of the quoted data on the work stack `stk` while every atom has a static encoding (nil,
/// numbers, strings, symbols); -1 at the first vector or map literal or other value.
pub fn xa_qs_cells_loop(stk: Val, n: Val) -> Val {
    if stk.is_none() {
        n
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if x.is_none() {
            xa_qs_cells_loop(rem, n)
        } else if pairp(x) {
            if al_truthy(&(xa_qs_marker_p(head(x)))) {
                -1
            } else {
                xa_qs_cells_loop(cons(head(x), cons(tail(x), rem)), al_wrap((n + 1)))
            }
        } else if (numberp(x) || f64p(x) || stringp(x) || symbolp(x)) {
            xa_qs_cells_loop(rem, n)
        } else {
            -1
        }
    }
}

/// True when quoted datum `qv` ships as a lazily unpacked static image: an encodable pair of at least
/// `xa-qs-min-cells` cells.
pub fn xa_qs_static_p(qv: Val) -> Val {
    (pairp(qv) && (xa_qs_cells_loop(vec![qv], 0) >= xa_qs_min_cells()))
}

/// Static quote slot labels added to the quote list `qs` in front of the pre-compile list `old`.
pub fn xa_qs_new_lbls(qs: Val, old: Val, mod_: Val, acc: Val) -> Val {
    if (qs.is_none() || al_eq(qs, old)) {
        acc
    } else {
        let ent = head(qs);
        xa_qs_new_lbls(tail(qs), old, mod_, if al_truthy(&(xa_qs_static_p(tail(ent)))) {
            cons(xa_obj_sym("xq_", head(ent), mod_), acc)
        } else {
            acc
        })
    }
}

/// True when slot label `s` appears in `lbls`.
pub fn xa_qs_lbl_in_p(s: Val, lbls: Val) -> Val {
    if lbls.is_none() {
        None
    } else if (s == head(lbls)) {
        true
    } else {
        xa_qs_lbl_in_p(s, tail(lbls))
    }
}

/// True when an instruction's operand list `ops` references any static quote slot in `lbls`.
pub fn xa_qs_ins_has_p(ops: Val, lbls: Val) -> Val {
    if (!pairp(ops)) {
        None
    } else if (stringp(head(ops)) && al_truthy(&(xa_qs_lbl_in_p(head(ops), lbls)))) {
        true
    } else {
        xa_qs_ins_has_p(tail(ops), lbls)
    }
}

/// Rewrite one function's final IR so every instruction touching a static quote slot first runs `call xa_qs_chk`,
/// which leaves the flags and all registers intact.
pub fn xa_qs_rewrite_ir(ir: Val, lbls: Val, acc: Val) -> Val {
    if ir.is_none() {
        reverse(acc)
    } else {
        let ins = head(ir);
        let hit = (if pairp(ins) { xa_qs_ins_has_p(tail(ins), lbls) } else { None });
        xa_qs_rewrite_ir(tail(ir), lbls, cons(ins, (if al_truthy(&(hit)) { cons(vec![9, "xa_qs_chk"], acc) } else { acc })))
    }
}

/// Resolve non-pair, non-nil, non-small-fixnum atom `x` to `(list lbl tag qmod1 wide-m1 wide-rev1 nwide1)` for `xa-qs-hc-u`.
// local
fn xa_qs_atom_info(x: Val, qmod: Val, wide_m: Val, wide_rev: Val, nwide: Val) -> Val {
    if f64p(x) {
        let pr = xa_cmod_add_quote(x, qmod);
        vec![xa_obj_sym("xq_", head(pr), tail(pr)), 2, tail(pr), wide_m, wide_rev, nwide]
    } else if numberp(x) {
        if al_truthy(&(xa_fixnum_fits(x))) {
            let hit = wide_m.get(x);
            if (!hit.is_none()) {
                vec![hit, 2, qmod, wide_m, wide_rev, nwide]
            } else {
                let lbl = xa_obj_sym("xqw_", nwide, qmod);
                vec![
                    lbl,
                    2,
                    qmod,
                    map_put(wide_m, x, lbl),
                    cons(cons(lbl, (x * 8)), wide_rev),
                    al_wrap((nwide + 1))
                ]
            }
        } else {
            let pr = xa_cmod_intern_big(x.to_string(), qmod);
            vec![xa_obj_sym("xbig_", head(pr), tail(pr)), 2, tail(pr), wide_m, wide_rev, nwide]
        }
    } else if stringp(x) {
        if (x.len() == 0) {
            vec!["rt_val_empty_str", 2, qmod, wide_m, wide_rev, nwide]
        } else {
            let pr = xa_cmod_intern_str(x, qmod);
            vec![xa_obj_sym("xstr_", head(pr), tail(pr)), 4, tail(pr), wide_m, wide_rev, nwide]
        }
    } else {
        let low = string_downcase(x.to_string());
        if (low == "t") {
            vec!["rt_val_t", 2, qmod, wide_m, wide_rev, nwide]
        } else {
            let pr = xa_cmod_intern_sym(low, qmod);
            vec![xa_obj_sym("xsym_", head(pr), tail(pr)), 2, tail(pr), wide_m, wide_rev, nwide]
        }
    }
}

/// Little-endian 8-byte image word for wide fixnum `w` (may exceed fixnum range, split into two 32-bit halves).
pub fn xa_qs_word_bytes(w: Val) -> Val {
    if ((w >= -1152921504606846976) && (w <= 1152921504606846975)) {
        bytes_u64(w)
    } else {
        let lo = al_mod(w, 4294967296);
        let hi = al_mod(al_div((w - lo), 4294967296), 4294967296);
        bytes_concat(vec![bytes_u32(lo), bytes_u32(hi)])
    }
}

/// Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`.
// local
fn xa_qs_push_cell(car_w: Val, cdr_w: Val, acc: Val) -> Val {
    if (cdr_w < 268435456) {
        cons(bytes_u64((car_w | al_wrap((cdr_w << 32)))), acc)
    } else {
        cons(bytes_u32(cdr_w), cons(bytes_u32(car_w), acc))
    }
}

/// Fused in-place `!map`/`!vec` bottom-up DAG hash-conser for static quotes using unique `(vec)` sentinel `mark`
/// (collision-free since `xa-qs-static-p` rejects vectors), eliminating per-pair vector/HAMT copies and tag conses.
// local
// !unique: src_m: !map, hc_f: !map, hc_s: !map, misc: !vec
fn xa_qs_hc_u(sq: Val, roots_rev: Val, qid: Val, stk: Val, w_stk: Val, mark: Val, src_m: HashMap<Val, Val>, hc_f: HashMap<Val, Val>, hc_s: HashMap<Val, Val>, misc: Vec<Val>, bytes_rev: Val, ncells: i64) -> Val {
    if stk.is_none() {
        let roots1 = cons(cons(qid, (head(w_stk) >> 3)), roots_rev);
        if sq.is_none() {
            vec![
                reverse(roots1),
                vec![
                    al_at(misc, 0),
                    src_m,
                    al_at(misc, 1),
                    al_at(misc, 2),
                    al_at(misc, 3),
                    al_at(misc, 4),
                    al_at(misc, 5),
                    hc_f,
                    hc_s,
                    bytes_rev,
                    ncells
                ]
            ]
        } else {
            let ent = head(sq);
            xa_qs_hc_u(tail(sq), roots1, head(ent), vec![tail(ent)], None, mark, src_m, hc_f, hc_s, misc, bytes_rev, ncells)
        }
    } else {
        let top = head(stk);
        let rem = tail(stk);
        if al_eq(top, mark) {
            let cdr_w = head(w_stk);
            let w1 = tail(w_stk);
            let car_w = head(w1);
            let w2 = tail(w1);
            let fast_p = ((car_w < 1073741824) && (cdr_w < 1073741824));
            let k = if al_truthy(&(fast_p)) {
                (al_wrap((car_w << 30)) | cdr_w)
            } else {
                ((car_w * 4294967296) + cdr_w)
            };
            let hit = (if al_truthy(&(fast_p)) { hc_f.get(k) } else { hc_s.get(k) });
            if (!hit.is_none()) {
                xa_qs_hc_u(sq, roots_rev, qid, rem, cons((al_wrap((hit << 3)) | 1), w2), mark, src_m, hc_f, hc_s, misc, bytes_rev, ncells)
            } else {
                let _chk = if (ncells >= 536870912) {
                    panic!("{}", "xa-qs-intern-pair: DAG cell index overflow")
                } else {
                    None
                };
                xa_qs_hc_u(sq, roots_rev, qid, rem, cons((al_wrap((ncells << 3)) | 1), w2), mark, src_m, (if al_truthy(&(fast_p)) { map_put(hc_f, k, ncells) } else { hc_f }), (if al_truthy(&(fast_p)) { hc_s } else { map_put(hc_s, k, ncells) }), misc, xa_qs_push_cell(car_w, cdr_w, bytes_rev), al_wrap((ncells + 1)))
            }
        } else if pairp(top) {
            xa_qs_hc_u(sq, roots_rev, qid, cons(head(top), cons(tail(top), cons(mark, rem))), w_stk, mark, src_m, hc_f, hc_s, misc, bytes_rev, ncells)
        } else if top.is_none() {
            xa_qs_hc_u(sq, roots_rev, qid, rem, cons(7, w_stk), mark, src_m, hc_f, hc_s, misc, bytes_rev, ncells)
        } else if (numberp(top) && (!f64p(top)) && (top >= -268435456) && (top <= 268435455)) {
            let w0 = al_wrap((top * 8));
            xa_qs_hc_u(sq, roots_rev, qid, rem, cons((if (w0 < 0) { (w0 + 4294967296) } else { w0 }), w_stk), mark, src_m, hc_f, hc_s, misc, bytes_rev, ncells)
        } else {
            let info = xa_qs_atom_info(top, al_at(misc, 0), al_at(misc, 3), al_at(misc, 4), al_at(misc, 5));
            let lbl = nth(0, info);
            let tag = nth(1, info);
            let m1: Vec<Val> = vec_set(
                vec_set(vec_set(vec_set(misc, 0, nth(2, info)), 3, nth(3, info)), 4, nth(4, info)),
                5,
                nth(5, info)
            ); // !unique
            let hit = src_m.get(lbl);
            if (!hit.is_none()) {
                xa_qs_hc_u(sq, roots_rev, qid, rem, cons((al_wrap((hit << 3)) | tag), w_stk), mark, src_m, hc_f, hc_s, m1, bytes_rev, ncells)
            } else {
                let idx = al_at(m1, 2);
                let _chk = if (idx >= 536870912) {
                    panic!("{}", "xa-qs-src-word: source table index overflow")
                } else {
                    None
                };
                let m2: Vec<Val> = vec_set(vec_set(m1, 1, cons(lbl, al_at(m1, 1))), 2, al_wrap((idx + 1))); // !unique
                xa_qs_hc_u(sq, roots_rev, qid, rem, cons((al_wrap((idx << 3)) | tag), w_stk), mark, map_put(src_m, lbl, idx), hc_f, hc_s, m2, bytes_rev, ncells)
            }
        }
    }
}

/// Hash-cons every static quote of `sq` (`(qid . datum)` entries) into one shared DAG; returns `#(roots-fwd st)`.
pub fn xa_qs_images_loop(sq: Val, roots_rev: Val, st: Val) -> Val {
    if sq.is_none() {
        vec![reverse(roots_rev), st]
    } else {
        let ent = head(sq);
        let s1 = al_at(st, 1);
        let s7 = al_at(st, 7);
        let s8 = al_at(st, 8);
        let src_m: HashMap<Val, Val> = if (s1.len() == 0) {
            HashMap::new()
        } else {
            xa_air_copy_to_umap(map_keys(s1), s1, HashMap::new())
        }; // !unique
        let hc_f: HashMap<Val, Val> = if (s7.len() == 0) {
            HashMap::new()
        } else {
            xa_air_copy_to_umap(map_keys(s7), s7, HashMap::new())
        }; // !unique
        let hc_s: HashMap<Val, Val> = if (s8.len() == 0) {
            HashMap::new()
        } else {
            xa_air_copy_to_umap(map_keys(s8), s8, HashMap::new())
        }; // !unique
        let misc: Vec<Val> = vec![al_at(st, 0), al_at(st, 2), al_at(st, 3), al_at(st, 4), al_at(st, 5), al_at(st, 6)]; // !unique
        xa_qs_hc_u(tail(sq), roots_rev, head(ent), vec![tail(ent)], None, vec![], src_m, hc_f, hc_s, misc, al_at(st, 9), al_at(st, 10))
    }
}

/// Static quote entries of the emission-ordered quote list `rquos`, kept in order.
pub fn xa_qs_static_quos(rquos: Val, acc: Val) -> Val {
    if rquos.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_qs_static_p(tail(head(rquos))))) {
        xa_qs_static_quos(tail(rquos), cons(head(rquos), acc))
    } else {
        xa_qs_static_quos(tail(rquos), acc)
    }
}

/// Build a map of static quote IDs for O(1) filtering in `xa-qs-eager-quos`.
pub fn xa_qs_qid_set(sq: Val, m: Val) -> Val {
    if sq.is_none() {
        m
    } else {
        xa_qs_qid_set(tail(sq), map_put(m, head(head(sq)), true))
    }
}

/// The emission-ordered quote list `rquos` without the static entries in `sq-m`: the quotes `xa_init_program` builds.
pub fn xa_qs_eager_quos(rquos: Val, sq_m: Val, acc: Val) -> Val {
    if rquos.is_none() {
        reverse(acc)
    } else if sq_m.contains_key(head(head(rquos))) {
        xa_qs_eager_quos(tail(rquos), sq_m, acc)
    } else {
        xa_qs_eager_quos(tail(rquos), sq_m, cons(head(rquos), acc))
    }
}

/// Prepend wide-fixnum 8-byte data slots onto reversed data accumulator `acc`.
// local
fn xa_qs_wide_items(ws: Val, acc: Val) -> Val {
    if ws.is_none() {
        acc
    } else {
        let w = head(ws);
        xa_qs_wide_items(tail(ws), cons(vec![48, xa_qs_word_bytes(tail(w))], cons(vec![0, head(w)], acc)))
    }
}

/// Prepend `(root-byte-off+1, &xq_<qid>)` pairs for each static quote onto reversed data accumulator `acc`.
// local
fn xa_qs_root_items(roots: Val, mod_: Val, acc: Val) -> Val {
    if roots.is_none() {
        acc
    } else {
        let r = head(roots);
        xa_qs_root_items(tail(roots), mod_, cons(
            vec![47, xa_obj_sym("xq_", head(r), mod_)],
            cons(vec![46, al_wrap((al_wrap((tail(r) * 24)) + 1))], acc)
        ))
    }
}

/// Prepend the source table entries (labels in index order) onto `acc`.
pub fn xa_qs_src_items(lbls: Val, acc: Val) -> Val {
    if lbls.is_none() {
        acc
    } else {
        xa_qs_src_items(tail(lbls), cons(vec![47, head(lbls)], acc))
    }
}

/// User-data records for the compact global DAG (`xa_qs_state`, wide fixnums, `xa_qs_src`, `xa_qs_roots`, `xqp_all`)
/// followed by the 16-aligned `.bss` target buffer `xa_qs_cells` (moved to NOBITS by `xa-rt-bss-split`).
pub fn xa_qs_data(roots: Val, wide_rev: Val, srcs: Val, packed_bytes: Val, ncells: Val, mod_: Val) -> Val {
    let bss_bytes = (al_wrap((al_wrap((ncells * 24)) + 15)) & -16);
    reverse(
        {
            let __th_1 = vec![
                vec![46, bss_bytes],
                vec![46, xa_list_len(roots)],
                vec![46, ncells],
                vec![46, 0],
                vec![46, 0],
                vec![46, 0],
                vec![0, "xa_qs_state"],
                vec![50]
            ];
            let __th_2 = xa_qs_wide_items(reverse(wide_rev), __th_1);
            let __th_3 = cons(vec![0, "xa_qs_src"], __th_2);
            let __th_4 = xa_qs_src_items(srcs, __th_3);
            let __th_5 = cons(vec![0, "xa_qs_roots"], __th_4);
            let __th_6 = xa_qs_root_items(roots, mod_, __th_5);
            let __th_7 = cons(vec![0, "xqp_all"], __th_6);
            let __th_8 = cons(vec![48, packed_bytes], __th_7);
            let __th_9 = cons(vec![51], __th_8);
            let __th_10 = cons(vec![0, "xa_qs_cells"], __th_9);
            cons(vec![49, bss_bytes], __th_10)
        }
    )
}

/// Append one field unpack of `xa_qs_fix`: load u32 `[rdi+src-off]`, decode tag 1 (DAG cell), 2 (source slot),
/// 4 (static string), or sign-extended small fixnum / nil (7), and store the 64-bit value at `[rdx+dst-off]`.
pub fn xa_qs_fix_field_ir(src_off: Val, dst_off: Val, sfx: Val, acc: Val) -> Val {
    let la = concat(".Lxa_qs_fa", sfx);
    let lb = concat(".Lxa_qs_fb", sfx);
    let lc = concat(".Lxa_qs_fc", sfx);
    let le = concat(".Lxa_qs_fe", sfx);
    xa_asm(
        acc,
        mov_rm32(0, 7, src_off),
        mov_rr(9, 0),
        and_ri(9, 7),
        cmp_ri(9, 1),
        jcc("ne", la),
        shr_ri(0, 3),
        imul_rri(0, 0, 24),
        add_rr(0, 6),
        add_ri(0, 1),
        jmp(le),
        label(la),
        cmp_ri(9, 2),
        jcc("ne", lb),
        shr_ri(0, 3),
        mov_rx64(0, 8, 0),
        mov_rm(0, 0, 0),
        jmp(le),
        label(lb),
        cmp_ri(9, 4),
        jcc("ne", lc),
        shr_ri(0, 3),
        mov_rx64(0, 8, 0),
        add_ri(0, 2),
        jmp(le),
        label(lc),
        shl_ri(0, 32),
        sar_ri(0, 32),
        label(le),
        mov_mr(2, dst_off, 0)
    )
}

/// Raw `xa_qs_chk` / `xa_qs_fix` routines (forward IR). `xa_qs_chk` returns immediately when `[xa_qs_state]` is set;
/// otherwise it takes the spin lock at `[xa_qs_state+8]`, optionally kicks `rt_w2s_qs_pf_kick` on `xa_qs_cells`,
/// runs `xa_qs_fix` to unpack `xqp_all` into `.bss` `xa_qs_cells` and populate all `xq_*` root slots, publishes the
/// flag and unlocks while preserving flags and every register.
pub fn xa_qs_routines_ir() -> Val {
    let pushfq = bytes_byte(156);
    let popfq = bytes_byte(157);
    let a0 = xa_asm(
        None,
        label("xa_qs_chk"),
        ascii(pushfq),
        push(0),
        mov_rrip(0, "xa_qs_state"),
        test_rr(0, 0),
        jcc("e", ".Lxa_qs_slow"),
        pop(0),
        ascii(popfq),
        ret(),
        label(".Lxa_qs_slow"),
        push(3),
        push(1),
        push(2),
        push(6),
        push(7),
        push(8),
        push(9),
        push(10),
        push(11),
        lea_rip(3, "xa_qs_state"),
        mov_rm(0, 3, 16),
        cmp_ri(0, 1),
        jcc("ne", ".Lxa_qs_retry"),
        mov_rgs(0, 224),
        push(0),
        mov_rr(3, 4),
        and_ri(4, -16),
        lea_rip(7, "xa_qs_state"),
        add_ri(7, 16),
        lea_rip(6, "xa_qs_cells"),
        mov_rm(2, 7, 24),
        add_rr(2, 6),
        call("rt_w2s_qs_pf_kick"),
        mov_rr(4, 3),
        pop(0),
        mov_gsr(224, 0),
        lea_rip(3, "xa_qs_state"),
        label(".Lxa_qs_retry"),
        mov_rm(0, 3, 0),
        test_rr(0, 0),
        jcc("ne", ".Lxa_qs_out"),
        mov_ri(0, 0),
        mov_ri(1, 1),
        lock_cmpxchg_mr(3, 8, 1),
        jcc("ne", ".Lxa_qs_spin"),
        mov_rm(0, 3, 0),
        test_rr(0, 0),
        jcc("ne", ".Lxa_qs_unlock"),
        call("xa_qs_fix"),
        mov_ri(0, 1),
        mov_mr(3, 0, 0),
        label(".Lxa_qs_unlock"),
        mov_ri(0, 0),
        mov_mr(3, 8, 0),
        jmp(".Lxa_qs_out"),
        label(".Lxa_qs_spin"),
        pause(),
        jmp(".Lxa_qs_retry"),
        label(".Lxa_qs_out"),
        pop(11),
        pop(10),
        pop(9),
        pop(8),
        pop(7),
        pop(6),
        pop(2),
        pop(1),
        pop(3),
        pop(0),
        ascii(popfq),
        ret()
    );
    xa_qs_fix_ir(a0)
}

/// Append leaf `xa_qs_fix` IR onto reversed accumulator `a0` and return the combined forward IR list.
/// Unpacks `xqp_all` into `.bss` `xa_qs_cells` and populates `xa_qs_roots` without touching `rsp`/`rbp`/XMM.
pub fn xa_qs_fix_ir(a0: Val) -> Val {
    let a1 = xa_asm(
        a0,
        label("xa_qs_fix"),
        lea_rip(6, "xa_qs_cells"),
        mov_rr(2, 6),
        lea_rip(7, "xqp_all"),
        mov_rm(1, 3, 24),
        lea_rip(8, "xa_qs_src"),
        mov_ri(11, 6152),
        label(".Lxa_qs_cell"),
        test_rr(1, 1),
        jcc("e", ".Lxa_qs_roots"),
        mov_mr(2, 0, 11)
    );
    let a2 = xa_qs_fix_field_ir(4, 16, "d", xa_qs_fix_field_ir(0, 8, "a", a1));
    reverse(
        xa_asm(
            a2,
            add_ri(7, 8),
            add_ri(2, 24),
            sub_ri(1, 1),
            jmp(".Lxa_qs_cell"),
            label(".Lxa_qs_roots"),
            lea_rip(7, "xa_qs_roots"),
            mov_rm(1, 3, 32),
            label(".Lxa_qs_rloop"),
            test_rr(1, 1),
            jcc("e", ".Lxa_qs_done"),
            mov_rm(0, 7, 0),
            add_rr(0, 6),
            mov_rm(9, 7, 8),
            mov_mr(9, 0, 0),
            add_ri(7, 16),
            sub_ri(1, 1),
            jmp(".Lxa_qs_rloop"),
            label(".Lxa_qs_done"),
            ret()
        )
    )
}

/// Startup IR run first in `xa_init_program` when the global DAG has 64Ki+ cells: it calls `rt_w2s_qs_prefault`
/// over the `.bss` cell buffer `[xa_qs_cells, xa_qs_cells + bss_bytes)`.
pub fn xa_qs_prefault_ir() -> Val {
    reverse(
        xa_asm(
            None,
            lea_rip(7, "xa_qs_state"),
            add_ri(7, 16),
            lea_rip(6, "xa_qs_cells"),
            mov_rm(2, 7, 24),
            add_rr(2, 6),
            call("rt_w2s_qs_prefault")
        )
    )
}

/// `xa-air-m4b-compile-init-program` for the par-fused M4b paths, whose workers rewrote every static quote slot load
/// (`xa-qs-rewrite-ir`). Returns `((cmod . sst) . qs-data)`: static quotes are hash-consed into one compact global
/// DAG unpacked lazily into `.bss` `xa_qs_cells`, while small quotes stay in `xa_init_program`.
pub fn xa_air_m4b_compile_init_program_qs(cmod: Val, top_fn: Val, sst: Val) -> Val {
    let qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None);
    let sq = xa_qs_static_quos(reverse(xa_cmod_xcmquos(qmod0)), None);
    if sq.is_none() {
        cons(xa_air_m4b_init_program_core(qmod0, reverse(xa_cmod_xcmquos(qmod0)), top_fn, sst, None), None)
    } else {
        let st0 = vec![
            qmod0,
            HashMap::new(),
            None,
            0,
            HashMap::new(),
            None,
            0,
            HashMap::new(),
            HashMap::new(),
            None,
            0
        ];
        let ir = xa_qs_images_loop(sq, None, st0);
        let st1 = al_at(ir, 1);
        let qmod1 = al_at(st1, 0);
        let ncells = al_at(st1, 10);
        let pre_ir = (if al_truthy(&(xa_qs_prefault_p(ncells))) { xa_qs_prefault_ir() } else { None });
        let eager = xa_qs_eager_quos(reverse(xa_cmod_xcmquos(qmod1)), xa_qs_qid_set(sq, HashMap::new()), None);
        let ipr = xa_air_m4b_init_program_core(qmod1, eager, top_fn, sst, pre_ir);
        let sst2 = xa_stream_add_ir(xa_qs_routines_ir(), 4194304, tail(ipr));
        let packed = bytes_concat(reverse(al_at(st1, 9)));
        cons(
            cons(head(ipr), sst2),
            xa_qs_data(al_at(ir, 0), al_at(st1, 5), reverse(al_at(st1, 2)), packed, ncells, qmod1)
        )
    }
}

/// Build pooled AOT data, then append the separately laid-out static quote images when present.
pub fn xa_air_m4b_user_data_qs(mod_: Val, qsd: Val) -> Val {
    let data = xa_build_user_data_pooled(mod_);
    if qsd.is_none() {
        data
    } else {
        xa_append_fast(data, qsd)
    }
}

/// Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
pub fn xa_air_m4b_compile_init_program(cmod: Val, top_fn: Val, sst: Val) -> Val {
    let qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None);
    xa_air_m4b_init_program_core(qmod0, reverse(xa_cmod_xcmquos(qmod0)), top_fn, sst, None)
}

/// Init program body over the code-reset module `qmod0`, building the emission-ordered quotes `rquos`; the forward
/// IR `pre-ir` runs right after the prologue, before symbol interning.
pub fn xa_air_m4b_init_program_core(qmod0: Val, rquos: Val, top_fn: Val, sst: Val, pre_ir: Val) -> Val {
    let initregs = vec![3, 14, 15];
    let ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None);
    if (xa_list_len(rquos) >= 16) {
        let pi = xa_init_preintern_quotes(rquos, 0, 0, 0, None, qmod0);
        let maxs = nth(0, pi);
        let totw = nth(1, pi);
        let wquos = nth(2, pi);
        let smod2 = nth(3, pi);
        let nslots0 = (3 + maxs);
        let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
        let objpfx = xa_cmod_xcmobjpfx(smod2);
        let pbuf0 = xa_asm(None, label("xa_init_program"));
        let pbuf1 = xa_rt_pro_with(nslots, 0, pbuf0);
        let pbuf2 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, xa_rev_prepend(pre_ir, pbuf1));
        let pbuf3 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, pbuf2);
        let sst1 = xa_stream_add_ir(xa_peephole_for_mod(reverse(pbuf3), smod2), 4194304, sst);
        let sst2 = xa_init_stream_par_quotes(wquos, rquos, totw, 0, xa_cmod_o2_p(smod2), smod2, 4194304, sst1);
        let fbuf = xa_asm(None, call("rt_freeze_const_globals"));
        let topcode = if xa_cmod_xcmtops(smod2).is_none() {
            None
        } else {
            xa_asm(None, call(concat("xfn_", top_fn)))
        };
        let tpr = xa_emit_init_topcode(topcode, true, smod2, fbuf);
        let smod2b = tail(tpr);
        let tbuf = xa_rt_epi_onto(head(tpr));
        let sst3 = xa_stream_add_ir(xa_peephole_for_mod(reverse(tbuf), smod2b), 4194304, sst2);
        let smod3 = xa_cmod_upd(smod2b, _code, None);
        cons(smod3, sst3)
    } else {
        let rq = xa_init_quotes_loop(rquos, ctx0, qmod0);
        let ctx2 = head(rq);
        let qmod1 = tail(rq);
        let quocode = reverse(xa_cmod_xcmcode(qmod1));
        let smod2 = xa_cmod_upd(qmod1, _code, None);
        let objpfx = xa_cmod_xcmobjpfx(smod2);
        let nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2));
        let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
        let buf = xa_asm(None, label("xa_init_program"));
        let buf_2 = xa_rt_pro_with(nslots, 0, buf);
        let buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, xa_rev_prepend(pre_ir, buf_2));
        let buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3);
        let buf_5 = xa_rev_prepend(quocode, buf_4);
        let buf_6 = xa_asm(buf_5, call("rt_freeze_const_globals"));
        let topcode = if xa_cmod_xcmtops(smod2).is_none() {
            None
        } else {
            xa_asm(None, call(concat("xfn_", top_fn)))
        };
        let tpr = xa_emit_init_topcode(topcode, true, smod2, buf_6);
        let smod2b = tail(tpr);
        let buf_7 = xa_rt_epi_onto(head(tpr));
        let opt = xa_peephole_for_mod(reverse(buf_7), smod2b);
        let sst2 = xa_stream_add_ir(opt, 4194304, sst);
        let smod3 = xa_cmod_upd(smod2b, _code, None);
        cons(smod3, sst2)
    }
}

/// Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
pub fn xa_air_m4b_bclo_target_fns(refs: Val, tbl: Val, acc: Val) -> Val {
    if refs.is_none() {
        acc
    } else {
        let hit = xa_sb_get(head(refs), tbl);
        if hit.is_none() {
            xa_air_m4b_bclo_target_fns(tail(refs), tbl, acc)
        } else {
            xa_air_m4b_bclo_target_fns(tail(refs), tbl, cons(nth(0, tail(hit)), acc))
        }
    }
}

/// Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
pub fn xa_air_m4b_merge_bclos_loop(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        if (xa_sb_get(x, seen)).is_none() {
            xa_air_m4b_merge_bclos_loop(tail(xs), xa_sb_put(x, true, seen), cons(x, acc))
        } else {
            xa_air_m4b_merge_bclos_loop(tail(xs), seen, acc)
        }
    }
}

/// Merge two builtin-closure reference lists without duplicates.
pub fn xa_air_m4b_merge_bclos(a: Val, b: Val) -> Val {
    xa_air_m4b_merge_bclos_loop(xa_append_fast(a, b), HashMap::new(), None)
}

/// Runtime functions the fixed M4b trampolines, startup and CLI paths call in every static ELF, whatever the program.
pub fn xa_air_m4b_static_rt_roots() -> Val {
    vec![
        "rt_gc_run",
        "rt_intern_buf",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_arity_clo",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth",
        "rt_fatal_str",
        "rt_b_vec",
        "rt_arena_unwind_to",
        "rt_arena_unwind_to_depth",
        "rt_sigaction_ign_pipe",
        "rt_init_main_stk",
        "rt_w1s_init_heap",
        "rt_freeze_const_globals",
        "rt_find_export",
        "rt_write_cstr",
        "rt_write_all",
        "rt_w1s_str_from_cstr",
        "rt_b_cons",
        "rt_b_reverse",
        "rt_prim_oob",
        "rt_sb_stack_err",
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_cli_env_telemetry",
        "rt_print_profile"
    ]
}

/// Minimal startup roots for compact shaken static ELFs (`dd-p` adds `m4b_parse_cli_dashdash` deps when `cli-args` is live).
pub fn xa_air_m4b_static_rt_roots_compact(dd_p: Val) -> Val {
    let base = vec![
        "rt_intern_buf",
        "rt_freeze_const_globals",
        "rt_sigaction_ign_pipe",
        "rt_init_main_stk",
        "rt_w1s_init_heap",
        "rt_find_export",
        "rt_write_cstr",
        "rt_write_all",
        "rt_cli_env_telemetry",
        "rt_print_profile",
        "rt_fatal_str",
        "rt_call_clo"
    ];
    if al_truthy(&(dd_p)) {
        cons("rt_w1s_str_from_cstr", cons("rt_b_cons", base))
    } else {
        base
    }
}

/// Runtime calls only the generic startup dispatcher emits; an exported xa-cli-main already owns argument handling.
pub fn xa_air_m4b_generic_cli_roots() -> Val {
    vec![
        "rt_cstr_to_num",
        "rt_b_parse_lisp",
        "rt_cli_args_list",
        "rt_apply_list",
        "rt_w1s_str_from_cstr",
        "rt_b_cons",
        "rt_b_reverse",
        "rt_cli_file_arg",
        "rt_cli_aln_file_arg",
        "rt_cli_aln_manifest",
        "rt_cli_validate_flags",
        "rt_cli_run_repl",
        "rt_cli_run_comp_daemon",
        "rt_cli_emit_result"
    ]
}

/// Check every exported function in `names` against `funs`: mode `'zero` requires arity == 0, `'repl` checks arity == 2 or -1.
// local
fn xa_air_m4b_exports_arity_loop(names: Val, cmod: Val, funs: Val, mode: Val) -> Val {
    if names.is_none() {
        al_eq(mode, sym("zero"))
    } else {
        let nm = head(names);
        if (!(al_truthy(&(xa_air_m4b_export_p(cmod, nm))))) {
            xa_air_m4b_exports_arity_loop(tail(names), cmod, funs, mode)
        } else {
            let rec = xa_sb_get_val(nm, funs);
            let ar = (if pairp(rec) { nth(1, rec) } else { -1 });
            if al_eq(mode, sym("zero")) {
                if (numberp(ar) && (ar == 0)) {
                    xa_air_m4b_exports_arity_loop(tail(names), cmod, funs, mode)
                } else {
                    None
                }
            } else if (numberp(ar) && ((ar == 2) || (ar == -1))) {
                true
            } else {
                xa_air_m4b_exports_arity_loop(tail(names), cmod, funs, mode)
            }
        }
    }
}

/// True when every exported function in `cmod` has fixed arity 0 (so CLI argument flags cannot invoke any export).
pub fn xa_air_m4b_exports_all_zero_p(cmod: Val) -> Val {
    if (!cmod.is_none()) {
        xa_air_m4b_exports_arity_loop(xa_cmod_xcmfunord(cmod), cmod, xa_cmod_xcmfuns(cmod), sym("zero"))
    } else {
        None
    }
}

/// True when at least one exported function in `cmod` can serve as a 2-arg `--repl-step` handler (arity 2 or variadic).
pub fn xa_air_m4b_exports_has_repl_step_p(cmod: Val) -> Val {
    if (!cmod.is_none()) {
        xa_air_m4b_exports_arity_loop(xa_cmod_xcmfunord(cmod), cmod, xa_cmod_xcmfuns(cmod), sym("repl"))
    } else {
        None
    }
}

/// Compute the shaken x86-64 trampoline bitmask from `cli-main-p`, kept runtime set `rt-kept`, `u-refs`, and `bclo-refs0`.
pub fn xa_air_m4b_tramp_mask_from_kept(cli_main_p: Val, rt_kept: Val, u_refs: Val, bclo_refs0: Val) -> Val {
    let m0 = (if al_truthy(&(cli_main_p)) { 1 } else { 0 });
    let m1 = (if al_truthy(&(xa_sb_has_p("rt_gc_run", rt_kept))) { (m0 | 2) } else { m0 });
    let try_p = al_or(
        xa_sb_has_p("rt_b_xa_try", rt_kept),
        || al_or(
            xa_air_rt_refs_use_try_p(u_refs),
            || al_or(
                xa_sb_has_p("rt_w2p_try_fresh_arena", rt_kept),
                || xa_sb_has_p("rt_w2p_exec_future_inline_try", rt_kept)
            )
        )
    );
    let catch_p = if (!al_truthy(&(try_p))) {
        al_or(
            xa_sb_has_p("rt_catch_barrier", rt_kept),
            || al_or(
                xa_sb_has_p("rt_unwind_return", rt_kept),
                || al_or(
                    xa_sb_has_p("rt_bad_ret", rt_kept),
                    || al_or(
                        xa_sb_has_p("rt_w2p_call_clo_barrier", rt_kept),
                        || al_or(
                            xa_air_rt_in_list_p("rt_catch_barrier", u_refs),
                            || xa_air_rt_in_list_p("rt_unwind_return", u_refs)
                        )
                    )
                )
            )
        )
    } else {
        None
    };
    let m2 = (if al_truthy(&(try_p)) { (m1 | 4) } else { (if al_truthy(&(catch_p)) { (m1 | 1024) } else { m1 }) });
    let m3 = if (al_truthy(&(xa_sb_has_p("rt_clone_thread", rt_kept))) ||
            al_truthy(&(xa_sb_has_p("rt_pal_spawn_thread", rt_kept))) ||
            al_truthy(&(xa_sb_has_p("rt_pal_thread_spawn", rt_kept)))) {
        (m2 | 8)
    } else {
        m2
    };
    let m4 = if (al_truthy(&(xa_sb_has_p("rt_tail_guard", rt_kept))) ||
            al_truthy(&(xa_sb_has_p("rt_tail_guard_chk", rt_kept))) ||
            al_truthy(&(xa_air_rt_in_list_p("rt_tail_guard", u_refs)))) {
        (m3 | 32)
    } else {
        m3
    };
    let m5 = if (al_truthy(&(xa_sb_has_p("rt_call_clo_vec", rt_kept))) ||
            al_truthy(&(xa_sb_has_p("rt_b_apply", rt_kept))) ||
            al_truthy(&(xa_sb_has_p("rt_w1s_apply", rt_kept))) ||
            al_truthy(&(xa_sb_has_p("rt_apply_list", rt_kept))) ||
            al_truthy(&(xa_sb_has_p("rt_apply_list_plain", rt_kept))) ||
            al_truthy(&(xa_sb_has_p("rt_w2p_task_vec_entry", rt_kept))) ||
            al_truthy(&(xa_sb_has_p("rt_call_clo_task_vec", rt_kept)))) {
        (m4 | 64)
    } else {
        m4
    };
    let m6 = if (al_truthy(&(xa_sb_has_p("rt_b_cli_args", rt_kept))) ||
            al_truthy(&(xa_air_rt_in_list_p("rt_b_cli_args", u_refs))) ||
            al_truthy(&(xa_air_rt_in_list_p("rt_clo_cli_args", bclo_refs0)))) {
        (m5 | 128)
    } else {
        m5
    };
    let sblj_p = if al_truthy(&(try_p)) {
        try_p
    } else {
        al_or(
            xa_sb_has_p("rt_fatal_str", rt_kept),
            || al_or(
                xa_sb_has_p("rt_b_error", rt_kept),
                || al_or(
                    xa_sb_has_p("rt_w2s_error_uncaught", rt_kept),
                    || al_or(
                        xa_sb_has_p("rt_sb_longjmp", rt_kept),
                        || al_or(
                            xa_sb_has_p("rt_jit_invoke_tramp", rt_kept),
                            || xa_sb_has_p("rt_w2p_actor_catch", rt_kept)
                        )
                    )
                )
            )
        )
    };
    let m7 = (if al_truthy(&(sblj_p)) { (m6 | 256) } else { m6 });
    if (al_truthy(&(xa_sb_has_p("rt_crc32c_raw", rt_kept))) ||
        al_truthy(&(xa_sb_has_p("rt_crc32c_hw", rt_kept)))) {
        (m7 | 512)
    } else {
        m7
    }
}

/// Prove the startup lookup for export name `nm` succeeds using the exact export rules of `xa-build-user-data`.
pub fn xa_air_m4b_export_p(cmod: Val, nm: Val) -> Val {
    if al_truthy(&(xa_sb_has_p(nm, xa_cmod_xcmfuns(cmod)))) {
        if al_truthy(&(xa_str_in_list_p(nm, xa_cmod_xcmfunord(cmod)))) {
            {
                let exps = xa_cmod_xcmexports(cmod);
                if exps.is_none() {
                    (xa_sb_get_val(nm, xa_cmod_xcmlocals(cmod))).is_none()
                } else {
                    xa_str_in_list_p(nm, exps)
                }
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Prove the startup lookup succeeds using the same export rules as xa-build-user-data, not mere name presence.
pub fn xa_air_m4b_main_export_p(cmod: Val) -> Val {
    xa_air_m4b_export_p(cmod, "xa-cli-main")
}

/// True when `cmod` exports both `--compile-daemon` hooks (`xa-daemon-prefix` and `xa-daemon-compile`).
pub fn xa_air_m4b_daemon_export_p(cmod: Val) -> Val {
    if al_truthy(&(xa_air_m4b_export_p(cmod, "xa-daemon-prefix"))) {
        xa_air_m4b_export_p(cmod, "xa-daemon-compile")
    } else {
        None
    }
}

/// Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
pub fn xa_air_m4b_extra_roots_opts(cmod: Val, bclo_refs: Val, bclo_tbl: Val, uses_jit_p: Val) -> Val {
    let base = xa_air_m4b_static_rt_roots();
    let r0a = if al_truthy(&(xa_air_m4b_main_export_p(cmod))) {
        base
    } else {
        xa_rev_prepend(xa_air_m4b_generic_cli_roots(), base)
    };
    let r0 = if al_truthy(&(uses_jit_p)) {
        cons("rt_sandbox_worker_main", cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", r0a)))
    } else {
        r0a
    };
    let __th_1 = (if xa_cmod_xcmbigord(cmod).is_none() { r0 } else { cons("rt_cstr_to_num", r0) });
    let __th_2 = xa_air_rt_scan_quos_roots(xa_cmod_xcmquos(cmod), None, __th_1);
    xa_air_m4b_bclo_target_fns(bclo_refs, bclo_tbl, __th_2)
}

/// True when the shaken runtime retains any SHA-256 routine that calls `rt_sha256_blocks_shani`.
// local
fn xa_rt_shani_needed_p(rt_names: Val) -> Val {
    xa_air_m4b_rt_shani_needed_p(rt_names)
}

/// Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
/// `rt-names` is the name -> t membership map of the kept runtime routines.
pub fn xa_air_m4b_nonjit_stubs_ir(rt_names: Val) -> Val {
    let a0 = None;
    let a1 = if (xa_sb_has_p("rt_sandbox_worker_main", rt_names)).is_none() {
        xa_asm(a0, label("rt_sandbox_worker_main"), mov_ri(7, 1), mov_ri(0, 231), syscall())
    } else {
        a0
    };
    let a2 = if (!(al_truthy(&(xa_sb_has_p("rt_w2s_jit_cli_exec", rt_names))) ||
            al_truthy(&(xa_sb_has_p("rt_aot_jit_cli_exec", rt_names))))) {
        xa_asm(a1, label("rt_w2s_jit_cli_exec"), mov_ri(7, 1), mov_ri(0, 231), syscall())
    } else {
        a1
    };
    let a3 = if (xa_sb_has_p("rt_w2s_jit_cli_cleanup", rt_names)).is_none() {
        xa_asm(a2, label("rt_w2s_jit_cli_cleanup"), ret())
    } else {
        a2
    };
    let base = reverse(xa_air_m4b_standalone_jit_stubs(xa_air_rt_standalone_jit_alts(), rt_names, a3));
    let with_shani = if al_truthy(&(xa_rt_shani_needed_p(rt_names))) {
        xa_append_fast(base, reverse(xa_air_m4b_tramp_shani_only_ir(None)))
    } else {
        base
    };
    let with_aead = if al_truthy(&(xa_rt_aead_needed_p(rt_names))) {
        xa_append_fast(with_shani, xa_rt_aead_x64_ir())
    } else {
        with_shani
    };
    let with_ecc = if al_truthy(&(xa_rt_ecc_needed_p(rt_names))) {
        xa_append_fast(with_aead, xa_rt_ecc_x64_ir())
    } else {
        with_aead
    };
    let with_modexp = if al_truthy(&(xa_rt_modexp_needed_p(rt_names))) {
        xa_append_fast(with_ecc, xa_rt_modexp_x64_ir())
    } else {
        with_ecc
    };
    if al_truthy(&(xa_rt_ffi_bmi2_needed_p(rt_names))) {
        xa_append_fast(with_modexp, xa_rt_ffi_bmi2_x64_ir())
    } else {
        with_modexp
    }
}

/// Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
pub fn xa_air_m4b_jit_err_i64_stubs(i: Val, acc: Val) -> Val {
    if (i > 15) {
        acc
    } else {
        xa_air_m4b_jit_err_i64_stubs((i + 1), xa_asm(acc, label(concat("rt_err_i64_r", i.to_string())), jmp("rt_err_not_num")))
    }
}

/// Emit JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) and AEAD + ECC HW leaves for M4b.
pub fn xa_air_m4b_jit_compat_ir() -> Val {
    xa_append_fast(
        reverse(
            xa_air_m4b_jit_err_i64_stubs(0, xa_asm(
                None,
                label("rt_bytes_notstr"),
                jmp("rt_err_not_str"),
                label("rt_f64_xmm0_to_int"),
                movq_rx(1, 0),
                shr_ri(1, 52),
                and_ri(1, 2047),
                cmp_ri(1, 2047),
                jcc("e", "rt_err_type"),
                cvttsd2si_rx(7, 0),
                mov_ri(1, 1),
                shl_ri(1, 63),
                cmp_rr(7, 1),
                jcc("ne", "rt_i64_to_val"),
                movq_rx(1, 0),
                mov_ri(2, 50144),
                shl_ri(2, 48),
                cmp_rr(1, 2),
                jcc("ne", "rt_err_type"),
                jmp("rt_i64_to_val")
            ))
        ),
        xa_append_fast(
            reverse(xa_air_m4b_tramp_shani_only_ir(None)),
            xa_append_fast(
                xa_rt_aead_x64_ir(),
                xa_append_fast(xa_rt_ecc_x64_ir(), xa_append_fast(xa_rt_modexp_x64_ir(), xa_rt_ffi_bmi2_x64_ir()))
            )
        )
    )
}

/// Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
pub fn xa_air_m4b_dedup_refs_loop(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(seen, acc)
    } else {
        let x = head(xs);
        if (stringp(x) && (xa_sb_get(x, seen)).is_none()) {
            xa_air_m4b_dedup_refs_loop(tail(xs), xa_sb_put(x, true, seen), cons(x, acc))
        } else {
            xa_air_m4b_dedup_refs_loop(tail(xs), seen, acc)
        }
    }
}

/// Scan newly prepended prefix `[cur .. stop)` of a bclo accumulator for full-runtime references in O(delta).
// local
fn xa_air_m4b_any_full_rt_until_p(cur: Val, stop: Val) -> Val {
    if (cur.is_none() || al_eq(cur, stop)) {
        None
    } else if al_truthy(&(xa_air_m4b_full_runtime_ref_p(head(cur)))) {
        true
    } else {
        xa_air_m4b_any_full_rt_until_p(tail(cur), stop)
    }
}

/// Lower one fused worker chunk `hfuncs` through H-opt -> H2L -> L-opt -> optional `--profile` fid tag,
/// collecting runtime-shaker refs, builtin-closure refs, and JIT usage while returning `(list lfuncs jit bseen bacc rt-acc)`.
// local
fn xa_air_m4b_par_fused_lower_loop(hfuncs: Val, data_kinds: Val, bclo_tbl: Val, jit_p: Val, bclo_seen: Val, bclo_acc: Val, rt_seen: Val, rt_acc: Val, pctx: Val, kd_ctx: Val, acc: Val) -> Val {
    if hfuncs.is_none() {
        vec![reverse(acc), jit_p, bclo_seen, bclo_acc, rt_acc]
    } else {
        let it = head(hfuncs);
        let afn3 = if al_eq(head(it), sym("ptw-l")) {
            xa_air_opt_l_fn_post(xa_air_opt_kd_apply_one(tail(it), kd_ctx))
        } else {
            xa_air_opt_l_fn(
                xa_air_opt_kd_apply_one(
                    xa_air_h2l_fn_with_data(xa_air_opt_h_fn_dk(it, data_kinds), data_kinds),
                    kd_ctx
                )
            )
        };
        let afn4 = (if pctx.is_none() { afn3 } else { xa_air_attach_prof_fid_one(afn3, head(pctx), tail(pctx)) });
        let blks = xa_air_fn_blocks(afn3);
        let nb = xa_air_v_nblks(blks);
        let fn_refs = (if al_truthy(&(jit_p)) { None } else { xa_air_rt_shake_scan_blks(blks, 0, nb, None) });
        let br = if al_truthy(&(jit_p)) {
            cons(bclo_seen, bclo_acc)
        } else {
            xa_air_rt_collect_blks_bclos(blks, 0, nb, bclo_tbl, bclo_seen, bclo_acc)
        };
        let nb_seen = head(br);
        let nb_acc = tail(br);
        let jit1 = if al_truthy(&(jit_p)) {
            jit_p
        } else {
            al_or(
                xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
                || al_or(
                    xa_air_m4b_any_full_runtime_ref_p(fn_refs),
                    || xa_air_m4b_any_full_rt_until_p(nb_acc, bclo_acc)
                )
            )
        };
        let rr = if al_truthy(&(jit1)) {
            cons(rt_seen, rt_acc)
        } else {
            xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc)
        };
        xa_air_m4b_par_fused_lower_loop(tail(hfuncs), data_kinds, bclo_tbl, jit1, nb_seen, nb_acc, head(rr), tail(rr), pctx, kd_ctx, cons(afn4, acc))
    }
}

/// Compile and stream already-lowered chunk `lfuncs` with chunk-wide GC and no-heap-regs facts.
// local
fn xa_air_m4b_par_fused_be_loop(lfuncs: Val, fn_lbl_map: Val, data_map: Val, mod_: Val, sst: Val, sdefs: Val, target: Val, nogc_fns: Val, nhr_ctx: Val) -> Val {
    if lfuncs.is_none() {
        vec![mod_, sst, sdefs]
    } else {
        let res = xa_be_x64_compile_fn_with_facts_nhr(
            head(lfuncs),
            fn_lbl_map,
            data_map,
            mod_,
            None,
            None,
            target,
            None,
            nogc_fns,
            nhr_ctx
        );
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_mod = nth(1, payload);
            let opt0 = xa_peephole_o2(ir_list);
            let qsl = xa_qs_new_lbls(xa_cmod_xcmquos(new_mod), xa_cmod_xcmquos(mod_), new_mod, None);
            let opt = (if qsl.is_none() { opt0 } else { xa_qs_rewrite_ir(opt0, qsl, None) });
            let streamed = xa_par_stream_fn(opt, sst, sdefs);
            let nsst = head(streamed);
            let nsdefs = tail(streamed);
            xa_air_m4b_par_fused_be_loop(tail(lfuncs), fn_lbl_map, data_map, xa_par_reset_code(new_mod), nsst, nsdefs, target, nogc_fns, nhr_ctx)
        }
    }
}

/// Streaming 1-pass fused M4b worker loop for large chunks (>32 fns): drops each AIR-L function immediately after
/// codegen so nursery/GC pressure stays O(1), while still unlocking local no-heap-regs via a hoisted target descriptor.
// local
fn xa_air_m4b_par_fused_stream_loop(hfuncs: Val, data_kinds: Val, fn_lbl_map: Val, data_map: Val, bclo_tbl: Val, mod_: Val, sst: Val, sdefs: Val, target: Val, nhr_ctx: Val, jit_p: Val, bclo_seen: Val, bclo_acc: Val, rt_seen: Val, rt_acc: Val, pctx: Val, kd_ctx: Val) -> Val {
    if hfuncs.is_none() {
        vec![mod_, sst, sdefs, jit_p, bclo_seen, bclo_acc, rt_acc]
    } else {
        let it = head(hfuncs);
        let afn3 = if al_eq(head(it), sym("ptw-l")) {
            xa_air_opt_l_fn_post(xa_air_opt_kd_apply_one(tail(it), kd_ctx))
        } else {
            xa_air_opt_l_fn(
                xa_air_opt_kd_apply_one(
                    xa_air_h2l_fn_with_data(xa_air_opt_h_fn_dk(it, data_kinds), data_kinds),
                    kd_ctx
                )
            )
        };
        let afn4 = (if pctx.is_none() { afn3 } else { xa_air_attach_prof_fid_one(afn3, head(pctx), tail(pctx)) });
        let blks = xa_air_fn_blocks(afn3);
        let nb = xa_air_v_nblks(blks);
        let fn_refs = (if al_truthy(&(jit_p)) { None } else { xa_air_rt_shake_scan_blks(blks, 0, nb, None) });
        let br = if al_truthy(&(jit_p)) {
            cons(bclo_seen, bclo_acc)
        } else {
            xa_air_rt_collect_blks_bclos(blks, 0, nb, bclo_tbl, bclo_seen, bclo_acc)
        };
        let nb_seen = head(br);
        let nb_acc = tail(br);
        let jit1 = if al_truthy(&(jit_p)) {
            jit_p
        } else {
            al_or(
                xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
                || al_or(
                    xa_air_m4b_any_full_runtime_ref_p(fn_refs),
                    || xa_air_m4b_any_full_rt_until_p(nb_acc, bclo_acc)
                )
            )
        };
        let rr = if al_truthy(&(jit1)) {
            cons(rt_seen, rt_acc)
        } else {
            xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc)
        };
        let res = xa_be_x64_compile_fn_with_facts_nhr(
            afn4,
            fn_lbl_map,
            data_map,
            mod_,
            None,
            None,
            target,
            None,
            None,
            nhr_ctx
        );
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_mod = nth(1, payload);
            let opt0 = xa_peephole_o2(ir_list);
            let qsl = xa_qs_new_lbls(xa_cmod_xcmquos(new_mod), xa_cmod_xcmquos(mod_), new_mod, None);
            let opt = (if qsl.is_none() { opt0 } else { xa_qs_rewrite_ir(opt0, qsl, None) });
            let streamed = xa_par_stream_fn(opt, sst, sdefs);
            let nsst = head(streamed);
            let nsdefs = tail(streamed);
            xa_air_m4b_par_fused_stream_loop(tail(hfuncs), data_kinds, fn_lbl_map, data_map, bclo_tbl, xa_par_reset_code(new_mod), nsst, nsdefs, target, nhr_ctx, jit1, nb_seen, nb_acc, head(rr), tail(rr), pctx, kd_ctx)
        }
    }
}

/// Fused M4b worker inner loop: uses 2-pass chunk-wide nogc/no-heap-regs GFP for small chunks (<=32 fns) and
/// 1-pass zero-retention streaming with hoisted local no-heap-regs for large chunks.
pub fn xa_air_m4b_par_fused_chunk_loop(hfuncs: Val, data_kinds: Val, fn_lbl_map: Val, data_map: Val, bclo_tbl: Val, mod_: Val, sst: Val, sdefs: Val, target: Val, jit_p: Val, bclo_seen: Val, bclo_acc: Val, rt_seen: Val, rt_acc: Val, pctx: Val, kd_ctx: Val) -> Val {
    if (xa_list_len(hfuncs) > 32) {
        xa_air_m4b_par_fused_stream_loop(hfuncs, data_kinds, fn_lbl_map, data_map, bclo_tbl, mod_, sst, sdefs, target, cons(sym("local"), xa_air_ra_target_x64_for_nhr(target)), jit_p, bclo_seen, bclo_acc, rt_seen, rt_acc, pctx, kd_ctx)
    } else {
        let lr = xa_air_m4b_par_fused_lower_loop(hfuncs, data_kinds, bclo_tbl, jit_p, bclo_seen, bclo_acc, rt_seen, rt_acc, pctx, kd_ctx, None);
        let lfuncs = nth(0, lr);
        let nogc_fns = xa_be_x64_compute_nogc_fns(lfuncs);
        let nhr_ctx = xa_be_x64_mk_nhr_ctx(lfuncs, target);
        let br = xa_air_m4b_par_fused_be_loop(lfuncs, fn_lbl_map, data_map, mod_, sst, sdefs, target, nogc_fns, nhr_ctx);
        vec![nth(0, br), nth(1, br), nth(2, br), nth(1, lr), nth(2, lr), nth(3, lr), nth(4, lr)]
    }
}

/// Whether source-level instrumentation requires preserving M4b calls as written.
pub fn xa_air_m4b_no_inline_p(cmod: Val, prof: Val) -> Val {
    if al_truthy(&(prof)) {
        prof
    } else {
        al_or(xa_cmod_trace_fn(cmod), || xa_cmod_contracts_p(cmod))
    }
}

/// Find private inlinees using the -O2 inliner's 95-node AST screen, without admitting a self-recursive peel.
pub fn xa_air_m4b_inline_candidates(names: Val, funs: Val, counts: Val, utbl: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let name = head(names);
        let count = xa_o2_cc_get(name, counts);
        let rec = xa_sb_get_val(name, funs);
        let body = nth(3, rec);
        let uniq = tail(xa_uq_utbl_get(name, utbl));
        let cost = if ((count > 0) &&
                (count <= 3) &&
                (nth(1, rec) <= 6) &&
                pairp(body) &&
                tail(body).is_none() &&
                uniq.is_none()) {
            xa_o2_inline_ast_loop(body, name, funs, 0, 0, 0)
        } else {
            None
        };
        xa_air_m4b_inline_candidates(tail(names), funs, counts, utbl, if (al_truthy(&(cost)) && (nth(1, cost) == 0) && ((count == 1) || (head(cost) <= 35))) {
            map_put(acc, name, count)
        } else {
            acc
        })
    }
}

/// Thin inlinee screen over every definition the private screen did not pick: called at least once, non-recursive, at
/// most 8 parameters, none unique, and a single-form body of at most 16 AST nodes (accessor-style getters and the thin
/// wrappers a module exports over its private kernels). Maps a private name to 0 and any other name to -1; the lowered
/// body must still fit the thin AIR budget (`xa-air-m4b-thin-fits-p`).
// local
fn xa_air_m4b_inline_thin_cands(names: Val, funs: Val, counts: Val, utbl: Val, privs: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let name = head(names);
        let rec = xa_sb_get_val(name, funs);
        let body = nth(3, rec);
        let cost = if ((!acc.contains_key(name)) &&
                (xa_o2_cc_get(name, counts) > 0) &&
                numberp(nth(1, rec)) &&
                (nth(1, rec) <= 8) &&
                pairp(body) &&
                tail(body).is_none() &&
                (tail(xa_uq_utbl_get(name, utbl))).is_none()) {
            xa_o2_inline_ast_loop(body, name, funs, 0, 0, 0)
        } else {
            None
        };
        xa_air_m4b_inline_thin_cands(tail(names), funs, counts, utbl, privs, if (al_truthy(&(cost)) &&
                (nth(1, cost) == 0) &&
                (head(cost) <= (if al_truthy(&(xa_sb_has_p(name, privs))) { 28 } else { 16 }))) {
            map_put(acc, name, (if al_truthy(&(xa_sb_has_p(name, privs))) { 0 } else { -1 }))
        } else {
            acc
        })
    }
}

/// Reuse the -O2 inliner's call-site cost estimate for private callees (count >= 1) and add the thin screen's entries
/// (0 for private, -1 for exported names). Dead-definition removal separately proves there are no references.
pub fn xa_air_m4b_inline_plan(cmod: Val) -> Val {
    let locals = xa_cmod_xcmlocals(cmod);
    let names = xa_cmod_xcmfunord(cmod);
    let exports = xa_build_name_set(xa_cmod_xcmexports(cmod), None);
    let private = xa_air_m4b_inline_private(names, locals, exports, None);
    let funs = xa_cmod_xcmfuns(cmod);
    let utbl = xa_cmod_utbl(cmod);
    let counts = xa_o2_cc_defuns(names, funs, xa_o2_cc_scan(xa_cmod_xcmtops(cmod), "", funs, HashMap::new()));
    xa_air_m4b_inline_thin_cands(names, funs, counts, utbl, xa_build_name_set(private, None), if private.is_none() {
        HashMap::new()
    } else {
        xa_air_m4b_inline_candidates(private, funs, counts, utbl, HashMap::new())
    })
}

/// Collect only private definitions which are not named in an explicit export list.
pub fn xa_air_m4b_inline_private(names: Val, locals: Val, exports: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let name = head(names);
        xa_air_m4b_inline_private(tail(names), locals, exports, if (al_truthy(&(xa_sb_get_val(name, locals))) && (!(al_truthy(&(xa_sb_has_p(name, exports)))))) {
            cons(name, acc)
        } else {
            acc
        })
    }
}

/// Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
pub fn xa_air_m4b_inline_safe_insts(insts: Val, i: Val, n: Val, vt: Val, kinds: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = al_at(insts, i);
        let op = xa_air_inst_op(ins);
        if (!((op == "h.catch.enter") ||
                (op == "h.catch.exit") ||
                (op == "h.arena.enter") ||
                (op == "h.arena.exit") ||
                (op == "h.clo.new") ||
                (op == "h.case") ||
                (op == "call.clo") ||
                (op == "h.mv.call") ||
                ((op == "call.rt") &&
                    al_truthy(&(xa_air_v_fbip_rt_p(xa_air_v_callee_name(xa_air_inst_args(ins)))))))) {
            if (!al_truthy(&(xa_air_v_is_consuming_p(ins)))) {
                if (!(al_truthy(&(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique"))))) {
                    if (!(al_truthy(&(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), vt))))) {
                        if al_truthy(&(xa_air_m4b_inline_data_ok_p(xa_air_inst_args(ins), kinds))) {
                            xa_air_m4b_inline_safe_insts(insts, al_wrap((i + 1)), n, vt, kinds)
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
            }
        } else {
            None
        }
    }
}

/// `xa-air-opt-h-inline-data-ok-p` that also admits a boxed `f64` literal (immutable shared data, as the single M4b data
/// list makes every label module-wide), so an `f64` kernel comparing against `0.0` stays inlinable.
// local
fn xa_air_m4b_inline_data_ok_p(args: Val, kinds: Val) -> Val {
    if args.is_none() {
        true
    } else if (al_eq(xa_air_v_op_tag(head(args)), sym("imm-data")) &&
        (kinds.get(xa_air_v_op_arg1(head(args)).to_string()) == "f64")) {
        xa_air_m4b_inline_data_ok_p(tail(args), kinds)
    } else if al_truthy(&(xa_air_opt_h_inline_data_ok_p(vec![head(args)], kinds))) {
        xa_air_m4b_inline_data_ok_p(tail(args), kinds)
    } else {
        None
    }
}

/// Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
pub fn xa_air_m4b_inline_returning_block(blk: Val, sigs: Val, nrets: Val, rets: Val, used: Val, next: Val) -> Val {
    let term = xa_air_blk_term(blk);
    let args = xa_air_term_args(term);
    let op = xa_air_term_op(term);
    let sig = (if (op == "tailcall") { xa_sb_get_val(xa_air_v_callee_name(args), sigs) } else { None });
    let tret = if (al_truthy(&(sig)) && (xa_list_len(sig) > 5) && pairp(nth(5, sig))) {
        tail(nth(5, sig))
    } else {
        "val"
    };
    if (!al_truthy(&(xa_air_v_tailcall_op_p(op)))) {
        cons(blk, next)
    } else if (al_truthy(&(sig)) &&
        xa_air_term_attrs(term).is_none() &&
        (nth(1, sig) == nrets) &&
        (((nrets == 1) && (tret == head(rets))) || ((nrets > 1) && al_truthy(&(nth(4, sig)))))) {
        let fr = xa_air_m4b_inline_results(rets, used, next, None);
        let dsts = head(fr);
        let c = xa_air_mk_inst(
            dsts,
            "call",
            args,
            xa_air_m4b_inline_call_facts(sig, nrets, tret),
            xa_air_term_src(term),
            (if (nrets > 1) { vec![vec!["mv-exact", true]] } else { None })
        );
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_list_to_vec(reverse(cons(c, xa_air_opt_vec_to_rev_list(insts, 0, insts.len(), None))));
        let ret = xa_air_mk_term("ret", xa_air_m4b_inline_result_ops(dsts, None), xa_air_term_src(term), None);
        cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ni,
                ret,
                xa_air_blk_attrs(blk)
            ),
            tail(fr)
        )
    } else {
        None
    }
}

/// The fact a normalized single-value `val` tail call's result carries: the one its target's single return guard proves
/// (as `xa-air-l-emit-call1` gives every direct call), so a join of an inlined chain keeps the result's `f64` kind.
// local
fn xa_air_m4b_inline_call_facts(sig: Val, nrets: Val, tret: Val) -> Val {
    let rg = (if ((nrets == 1) && (tret == "val")) { nth(3, sig) } else { None });
    let f = (if (pairp(rg) && tail(rg).is_none()) { xa_air_l_retguard_fact(head(rg)) } else { None });
    if f.is_none() {
        None
    } else {
        vec![f]
    }
}

/// Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
pub fn xa_air_m4b_inline_results(rets: Val, used: Val, next: Val, acc: Val) -> Val {
    if rets.is_none() {
        cons(reverse(acc), next)
    } else {
        let fr = xa_air_opt_fresh_var("inlret", next, used);
        xa_air_m4b_inline_results(tail(rets), used, tail(fr), cons(vec![head(fr), head(rets)], acc))
    }
}

/// Project SSA variables from a fixed-width result list.
pub fn xa_air_m4b_inline_result_ops(dsts: Val, acc: Val) -> Val {
    if dsts.is_none() {
        reverse(acc)
    } else {
        xa_air_m4b_inline_result_ops(tail(dsts), cons(vec![sym("var"), head(head(dsts))], acc))
    }
}

/// Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
pub fn xa_air_m4b_inline_callee_blocks(blocks: Val, i: Val, n: Val, vt: Val, kinds: Val, sigs: Val, nrets: Val, rets: Val, next: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let blk = al_at(blocks, i);
        let ins = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let op = xa_air_term_op(term);
        if ((!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))))) &&
            al_truthy(&(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(blk), vt))) &&
            al_truthy(&(xa_air_m4b_inline_safe_insts(ins, 0, ins.len(), vt, kinds))) &&
            al_truthy(&(if (op == "ret") {
                (xa_air_term_attrs(term).is_none() && (xa_list_len(xa_air_term_args(term)) == nrets))
            } else {
                if (op == "jump") {
                    true
                } else {
                    if (op == "br") {
                        true
                    } else {
                        if (op == "switch") {
                            true
                        } else {
                            (if (op == "trap") { true } else { xa_air_v_tailcall_op_p(op) })
                        }
                    }
                }
            }))) {
            let r = xa_air_m4b_inline_returning_block(blk, sigs, nrets, rets, vt, next);
            if al_truthy(&(r)) {
                xa_air_m4b_inline_callee_blocks(blocks, al_wrap((i + 1)), n, vt, kinds, sigs, nrets, rets, tail(r), cons(head(r), acc))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks. A callee
/// must also pass xa-air-m4b-inline-capfree-p (`fmap` maps names to functions), so a clone never moves a capability.
pub fn xa_air_m4b_inline_air_candidates(fns: Val, plan: Val, sigs: Val, kinds: Val, fmap: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        let fn_ = head(fns);
        let name = xa_air_fn_name(fn_);
        let sig = (if plan.contains_key(name) { xa_sb_get_val(name, sigs) } else { None });
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let rets = xa_air_fn_rets(fn_);
        let nrets = (if al_truthy(&(sig)) { nth(1, sig) } else { 0 });
        let new = if (al_truthy(&(sig)) &&
                (nrets > 0) &&
                (xa_list_len(rets) == nrets) &&
                ((nrets == 1) || al_truthy(&(nth(4, sig)))) &&
                (nb <= 16) &&
                (xa_air_fn_caps(fn_) == 0) &&
                (!al_truthy(&(xa_air_opt_h_inline_fn_forbidden_attr_p(fn_)))) &&
                al_truthy(&(xa_air_opt_h_inline_acyclic_p(blocks, xa_air_fn_blkidx(fn_)))) &&
                al_truthy(&(xa_air_m4b_inline_capfree_p(fn_, fmap)))) {
            xa_air_m4b_inline_callee_blocks(blocks, 0, nb, xa_air_fn_valtbl(fn_), kinds, sigs, nrets, rets, 0, None)
        } else {
            None
        };
        xa_air_m4b_inline_air_candidates(tail(fns), plan, sigs, kinds, fmap, if al_truthy(&(new)) {
            map_put(acc, name, xa_air_opt_rebuild_fn(fn_, xa_air_list_to_vec(new)))
        } else {
            acc
        })
    }
}

/// True when `fn` is pure under an empty capability grant: the AIR verifier's capability walk (xa-air-v-caps-eff-blks,
/// zero caps, unprivileged) finds no `(cap ...)` / `(caps ...)` attribute, privileged op, unproven-pure dynamic call or
/// call of a function holding a capability (`fmap` maps names to functions). Inlining such a body into any caller,
/// under any `--caps` grant, adds no capability use to it.
// local
fn xa_air_m4b_inline_capfree_p(fn_: Val, fmap: Val) -> Val {
    let bs = xa_air_fn_blocks(fn_);
    (tail(xa_air_v_caps_eff_blks(bs, 0, bs.len(), None, 0, fmap, xa_air_fn_name(fn_), 0, None))).is_none()
}

/// The inline plan `acc` with the raw worker of each dual-entry function among `names` (the xa-air-l-dual-target of its
/// signature in `sigs`) given its wrapper's plan entry: every direct call of the function enters the worker, so the
/// inliner takes the worker there, and a call site it skips still passes `f64` arguments unboxed.
// local
fn xa_air_m4b_inline_plan_duals(names: Val, sigs: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let w = xa_air_l_dual_target(xa_sb_get_val(head(names), sigs));
        xa_air_m4b_inline_plan_duals(tail(names), sigs, (if stringp(w) { map_put(acc, w, acc.get(head(names))) } else { acc }))
    }
}

/// Thin AIR budget: a normalized private `def-` inlinee of at most 20 instructions over at most 10 blocks (or an
/// exported cross-module thin callee of at most 8 instructions over at most 8 blocks).
// local
fn xa_air_m4b_thin_fits_p(fn_: Val, priv_p: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    (
        (blocks.len() <= (if al_truthy(&(priv_p)) { 10 } else { 8 })) &&
        (xa_air_opt_h_inline_count_insts_blks(blocks, 0, blocks.len(), 0) <= (if al_truthy(&(priv_p)) { 20 } else { 8 }))
    )
}

/// Split the normalized candidates `cands` (names `names`): thin ones join the thin set and inline under the per-caller
/// thin cap, other ones stay only when the private screen picked them (plan count >= 1). Returns `(cands . thin)`.
// local
fn xa_air_m4b_inline_thin_split(names: Val, cands: Val, plan: Val, acc: Val, thin: Val) -> Val {
    if names.is_none() {
        cons(acc, thin)
    } else {
        let nm = head(names);
        let fn_ = cands.get(nm);
        let pv = plan.get(nm);
        let tp = xa_air_m4b_thin_fits_p(fn_, (numberp(pv) && (pv >= 0)));
        xa_air_m4b_inline_thin_split(tail(names), cands, plan, (if (al_truthy(&(tp)) || (numberp(pv) && (pv > 0))) { map_put(acc, nm, fn_) } else { acc }), (if al_truthy(&(tp)) { map_put(thin, nm, true) } else { thin }))
    }
}

/// The entries of map `m` whose names `keep` holds.
// local
fn xa_air_m4b_inline_sub_map(names: Val, m: Val, keep: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else if keep.contains_key(head(names)) {
        xa_air_m4b_inline_sub_map(tail(names), m, keep, map_put(acc, head(names), m.get(head(names))))
    } else {
        xa_air_m4b_inline_sub_map(tail(names), m, keep, acc)
    }
}

/// Collapse thin-to-thin chains once, keeping an expanded body within the private (28/14) or exported (16/12) cap.
// local
fn xa_air_m4b_inline_thin_chain(names: Val, cands: Val, thin: Val, tcands: Val, plan: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let nm = head(names);
        let fn_ = cands.get(nm);
        let pv = plan.get(nm);
        let priv_p = (numberp(pv) && (pv >= 0));
        let nf = if thin.contains_key(nm) {
            head(xa_air_m4b_inline_air_fns(vec![fn_], tcands, thin, None))
        } else {
            fn_
        };
        let nbs = xa_air_fn_blocks(nf);
        xa_air_m4b_inline_thin_chain(tail(names), cands, thin, tcands, plan, map_put(acc, nm, if ((!(al_eq(nf, fn_))) &&
                (nbs.len() <= (if al_truthy(&(priv_p)) { 14 } else { 12 })) &&
                (xa_air_opt_h_inline_count_insts_blks(nbs, 0, nbs.len(), 0) <= (if al_truthy(&(priv_p)) { 28 } else { 16 }))) {
            nf
        } else {
            fn_
        }))
    }
}

/// Final candidate set for one compile: the private picks plus thin callees with their thin chains collapsed.
/// Returns `(cands . thin)`.
// local
fn xa_air_m4b_inline_final_cands(cands0: Val, plan: Val) -> Val {
    let ct = xa_air_m4b_inline_thin_split(map_keys(cands0), cands0, plan, HashMap::new(), HashMap::new());
    let cands = head(ct);
    let thin = tail(ct);
    if (thin.len() == 0) {
        ct
    } else {
        cons(
            xa_air_m4b_inline_thin_chain(map_keys(cands), cands, thin, xa_air_m4b_inline_sub_map(map_keys(cands), cands, thin, HashMap::new()), plan, HashMap::new()),
            thin
        )
    }
}

/// Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
pub fn xa_air_m4b_inline_call_candidate(ins: Val, caller: Val, candidates: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let name = (if (xa_air_inst_op(ins) == "call") { xa_air_v_callee_name(args) } else { None });
    let cand = if (al_truthy(&(name)) && (!(name == xa_air_fn_name(caller)))) {
        candidates.get(name)
    } else {
        None
    };
    let attrs = xa_air_inst_attrs(ins);
    let dsts = xa_air_inst_dsts(ins);
    let vt = xa_air_fn_valtbl(caller);
    if (al_truthy(&(cand)) &&
        (attrs.is_none() || (attrs == vec![vec!["mv-exact", true]])) &&
        (!(al_truthy(&(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique"))))) &&
        (!(al_truthy(&(xa_air_opt_h_inline_dsts_unique_p(dsts, vt))))) &&
        al_truthy(&(xa_air_opt_h_inline_dsts_match_p(dsts, xa_air_fn_rets(cand)))) &&
        al_truthy(&(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(cand), vt)))) {
        cand
    } else {
        None
    }
}

/// Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
/// `ctx` is `(vt cnt used-bnames b-cnt out n-private thin n-thin cold)`: at most 3 private and 16 thin sites per caller,
/// and no thin site in a cold block (`cold` marks the original block being scanned), where inlining buys nothing.
pub fn xa_air_m4b_inline_block(ins: Val, i: Val, n: Val, cur_name: Val, params: Val, attrs: Val, term: Val, caller: Val, candidates: Val, acc: Val, ctx: Val) -> Val {
    if (i >= n) {
        vec![
            cons(xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(acc)), term, attrs), nth(4, ctx)),
            nth(0, ctx),
            nth(1, ctx),
            nth(2, ctx),
            nth(3, ctx),
            nth(5, ctx),
            nth(7, ctx)
        ]
    } else {
        let site = al_at(ins, i);
        let cand0 = xa_air_m4b_inline_call_candidate(site, caller, candidates);
        let thin_p = (if al_truthy(&(cand0)) { (nth(6, ctx)).contains_key(xa_air_fn_name(cand0)) } else { None });
        let cand = (if cand0.is_none() { None } else { (if al_truthy(&(thin_p)) { (if ((nth(7, ctx) < 16) && (!(al_truthy(&(nth(8, ctx)))))) { cand0 } else { None }) } else { (if (nth(5, ctx) < 3) { cand0 } else { None }) }) });
        if cand.is_none() {
            xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, cur_name, params, attrs, term, caller, candidates, cons(site, acc), ctx)
        } else {
            let blocks = xa_air_fn_blocks(cand);
            let src = xa_air_inst_src(site);
            let abn = xa_air_opt_h_inline_alloc_bnames(blocks, 0, blocks.len(), nth(2, ctx), nth(3, ctx), HashMap::new());
            let bmap = nth(2, abn);
            let post = xa_air_opt_fresh_var("inljoin", nth(1, abn), nth(0, abn));
            let entry = bmap.get(xa_air_blk_name(al_at(blocks, 0)));
            let args = tail(xa_air_inst_args(site));
            let bp = xa_air_opt_h_inline_bind_params(
                xa_air_fn_params(cand),
                args,
                src,
                nth(0, ctx),
                xa_air_fn_valtbl(caller),
                nth(1, ctx),
                HashMap::new(),
                acc,
                0
            );
            let jmp = xa_air_mk_term("jump", vec![vec![sym("blk-ref"), entry, None]], src, None);
            let pre = xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(nth(4, bp))), jmp, attrs);
            let crpo = head(xa_air_opt_blks_rpo(blocks, xa_air_fn_blkidx(cand)));
            let cl = xa_air_opt_h_inline_clone_blks_rpo(
                crpo,
                blocks,
                bmap,
                head(post),
                xa_dws_inl_ctx(src, xa_air_fn_name(cand), head(post)),
                nth(0, bp),
                nth(1, bp),
                nth(2, bp),
                nth(3, bp),
                0,
                HashMap::new()
            );
            let out = xa_air_m4b_inline_clones(nth(5, cl), 0, nth(4, cl), cons(pre, nth(4, ctx)));
            let post_params = xa_air_m4b_inline_post_params(xa_air_inst_dsts(site), xa_air_inst_facts(site), None);
            let next = vec![
                nth(0, cl),
                nth(2, cl),
                map_put(nth(0, abn), head(post), true),
                tail(post),
                out,
                (if al_truthy(&(thin_p)) { nth(5, ctx) } else { al_wrap((nth(5, ctx) + 1)) }),
                nth(6, ctx),
                (if al_truthy(&(thin_p)) { al_wrap((nth(7, ctx) + 1)) } else { nth(7, ctx) }),
                nth(8, ctx)
            ];
            xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, head(post), post_params, None, term, caller, candidates, None, next)
        }
    }
}

/// Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
pub fn xa_air_m4b_inline_clones(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_m4b_inline_clones(blks, al_wrap((i + 1)), n, cons(blks.get(i), acc))
    }
}

/// Bind the original call result names, including all MV slots, on the continuation block.
pub fn xa_air_m4b_inline_post_params(dsts: Val, facts: Val, acc: Val) -> Val {
    if dsts.is_none() {
        reverse(acc)
    } else {
        let d = head(dsts);
        xa_air_m4b_inline_post_params(tail(dsts), facts, cons(vec![xa_air_v_dst_name(d), xa_air_v_dst_type(d), facts], acc))
    }
}

/// Walk only original blocks and preserve the original function when no call was changed.
pub fn xa_air_m4b_inline_blocks(blocks: Val, i: Val, n: Val, caller: Val, candidates: Val, ctx: Val) -> Val {
    if (i >= n) {
        if ((nth(5, ctx) == 0) && (nth(7, ctx) == 0)) {
            caller
        } else {
            xa_air_opt_rebuild_fn(caller, xa_air_list_to_vec(reverse(nth(4, ctx))))
        }
    } else {
        let blk = al_at(blocks, i);
        let ins = xa_air_blk_insts(blk);
        let r = xa_air_m4b_inline_block(ins, 0, ins.len(), xa_air_blk_name(blk), xa_air_blk_params(blk), xa_air_blk_attrs(blk), xa_air_blk_term(blk), caller, candidates, None, ctx);
        xa_air_m4b_inline_blocks(blocks, al_wrap((i + 1)), n, caller, candidates, vec![
            nth(1, r),
            nth(2, r),
            nth(3, r),
            nth(4, r),
            nth(0, r),
            nth(5, r),
            nth(6, ctx),
            nth(6, r),
            if (al_wrap((i + 1)) < n) {
                xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(blocks, al_wrap((i + 1)))), "cold")
            } else {
                None
            }
        ])
    }
}

/// Rewrite one caller with a small per-function expansion budget (`thin` names thin callees) and jump merging,
/// skipping callers with zero matching `call` sites before allocating block-name maps.
pub fn xa_air_m4b_inline_air_one(fn_: Val, candidates: Val, thin: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if ((nb <= 0) ||
        (!(al_truthy(&(xa_air_opt_h_inline_has_site_p(blocks, 0, nb, candidates, xa_air_fn_name(fn_))))))) {
        fn_
    } else {
        let nf = xa_air_m4b_inline_blocks(blocks, 0, nb, fn_, candidates, vec![
            xa_air_fn_valtbl(fn_),
            0,
            xa_air_opt_h_inline_seed_bnames(blocks, 0, nb, HashMap::new()),
            0,
            None,
            0,
            thin,
            0,
            xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(blocks, 0)), "cold")
        ]);
        if al_eq(nf, fn_) {
            fn_
        } else {
            xa_air_m4b_merge_jumps(nf)
        }
    }
}

/// Rewrite callers with a small per-function expansion budget (`thin` names the thin callees), retaining original
/// exported definitions.
pub fn xa_air_m4b_inline_air_fns(fns: Val, candidates: Val, thin: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_m4b_inline_air_fns(tail(fns), candidates, thin, cons(xa_air_m4b_inline_air_one(head(fns), candidates, thin), acc))
    }
}

/// Count each terminator edge into a block (`blk-ref`, also inside `sw-arm`) in `cnt`.
// local
fn xa_air_m4b_mj_count(ops: Val, cnt: Val) -> Val {
    if ops.is_none() {
        cnt
    } else if (pairp(head(ops)) && al_eq(head(head(ops)), sym("blk-ref"))) {
        let o = cnt.get(nth(1, head(ops)));
        xa_air_m4b_mj_count(tail(ops), map_put(cnt, nth(1, head(ops)), (if o.is_none() { 1 } else { al_wrap((o + 1)) })))
    } else if (pairp(head(ops)) && al_eq(head(head(ops)), sym("sw-arm"))) {
        xa_air_m4b_mj_count(cons(nth(2, head(ops)), tail(ops)), cnt)
    } else {
        xa_air_m4b_mj_count(tail(ops), cnt)
    }
}

/// True when an instruction of `insts` from `i` on opens or closes a catch or arena region or names a block (`h.case`).
// local
fn xa_air_m4b_mj_region_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&({
        let op = (xa_air_inst_op(al_vec_ref(insts, i))).to_string();
        (
            (op == "h.catch.enter") ||
            (
                (op == "h.catch.exit") ||
                ((op == "h.arena.enter") || ((op == "h.arena.exit") || (op == "h.case")))
            )
        )
    })) {
        true
    } else {
        xa_air_m4b_mj_region_p(insts, al_wrap((i + 1)), n)
    }
}

/// True when no instruction of `insts` from `i` on is pinned (`h.refine` or a flag-4 op): the AIR verifier keeps those
/// in the leading prefix of their own block, justified by its entry edge.
// local
fn xa_air_m4b_mj_unpinned_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if al_truthy(&({
        let op = xa_air_inst_op(al_vec_ref(insts, i));
        let info = xa_air_op_info(op);
        (info.is_none() || ((op.to_string() == "h.refine") || (!((xa_air_v_op_flags(info) & 4) == 0))))
    })) {
        None
    } else {
        xa_air_m4b_mj_unpinned_p(insts, al_wrap((i + 1)), n)
    }
}

/// Predecessor-edge count of every block name, and whether some instruction opens a region or names a block (such a
/// function is left alone). Returns `(cnt . region)`.
// local
fn xa_air_m4b_mj_scan(blocks: Val, b: Val, nb: Val, cnt: Val, region: Val) -> Val {
    if (b >= nb) {
        cons(cnt, region)
    } else {
        let blk = al_vec_ref(blocks, b);
        let term = xa_air_blk_term(blk);
        let insts = xa_air_blk_insts(blk);
        xa_air_m4b_mj_scan(blocks, al_wrap((b + 1)), nb, (if term.is_none() { cnt } else { xa_air_m4b_mj_count(xa_air_term_args(term), cnt) }), (if al_truthy(&(region)) { region } else { xa_air_m4b_mj_region_p(insts, 0, insts.len()) }))
    }
}

/// True when every fact of `pfs` (a block parameter's facts) is `equal` to one of `afs` (its argument's facts).
// local
fn xa_air_m4b_mj_facts_in_p(pfs: Val, afs: Val) -> Val {
    if pfs.is_none() {
        true
    } else if al_truthy(&(xa_air_m4b_mj_mem_p(head(pfs), afs))) {
        xa_air_m4b_mj_facts_in_p(tail(pfs), afs)
    } else {
        None
    }
}

/// True when `x` is `equal` to an element of `xs`.
// local
fn xa_air_m4b_mj_mem_p(x: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (x == head(xs)) {
        true
    } else {
        xa_air_m4b_mj_mem_p(x, tail(xs))
    }
}

/// Facts value `nm` is known to carry: its value-table facts, plus the kind an `h.check` defining it proves (the check
/// traps otherwise), which AIR-H facts only record later.
// local
fn xa_air_m4b_mj_arg_facts(nm: Val, vt: Val, blocks: Val) -> Val {
    let ve = xa_air_v_val_entry(nm, vt);
    let fs = nth(2, ve);
    let ins = if (pairp(ve) && (nth(5, ve) == "h.check") && numberp(nth(3, ve)) && numberp(nth(4, ve))) {
        al_vec_ref(xa_air_blk_insts(al_vec_ref(blocks, nth(3, ve))), nth(4, ve))
    } else {
        None
    };
    let a0 = (if ins.is_none() { None } else { head(xa_air_inst_args(ins)) });
    let k = if (pairp(a0) && al_eq(xa_air_v_op_tag(a0), sym("imm-kind"))) {
        xa_air_v_op_arg1(a0).to_string()
    } else {
        None
    };
    if k.is_none() {
        fs
    } else if (k == "fix") {
        cons("fix", fs)
    } else {
        cons(vec!["kind", k], fs)
    }
}

/// Bind the parameters `ps` of a block being absorbed to its edge arguments `args` (resolved through the substitution
/// built so far) in `subst`; nil when an argument is not a variable or is not known (`xa-air-m4b-mj-arg-facts`) to carry
/// a fact its parameter carries, so no fact is ever lost.
// local
fn xa_air_m4b_mj_bind(ps: Val, args: Val, vt: Val, blocks: Val, subst: Val) -> Val {
    let a = (if pairp(args) { xa_air_opt_subst_resolve(head(args), subst, 0) } else { None });
    if (ps.is_none() && args.is_none()) {
        subst
    } else if (ps.is_none() || args.is_none()) {
        None
    } else if (!(al_eq(xa_air_v_op_tag(a), sym("var")))) {
        None
    } else if (!(al_truthy(&(xa_air_m4b_mj_facts_in_p(nth(2, head(ps)), xa_air_m4b_mj_arg_facts(xa_air_v_op_arg1(a), vt, blocks)))))) {
        None
    } else {
        xa_air_m4b_mj_bind(tail(ps), tail(args), vt, blocks, map_put(subst, nth(0, head(ps)), a))
    }
}

/// Index of the block that terminator `term` of block `self` may absorb: the target of an unconditional `jump` that no
/// other edge enters, holding no pinned instruction, and neither the entry, a handler nor a loop header; else nil.
// local
fn xa_air_m4b_mj_target(term: Val, self_: Val, entry: Val, blocks: Val, blkidx: Val, cnt: Val, absorbed: Val) -> Val {
    let targs = if ((!term.is_none()) && (xa_air_term_op(term).to_string() == "jump")) {
        xa_air_term_args(term)
    } else {
        None
    };
    let r = if (pairp(targs) &&
            tail(targs).is_none() &&
            pairp(head(targs)) &&
            al_eq(head(head(targs)), sym("blk-ref"))) {
        head(targs)
    } else {
        None
    };
    let nm = (if r.is_none() { None } else { nth(1, r) });
    let ci = (if nm.is_none() { None } else { blkidx.get(nm) });
    let c = (if ci.is_none() { None } else { al_vec_ref(blocks, ci) });
    if ((!c.is_none()) &&
        (!(nm == self_)) &&
        (!(nm == entry)) &&
        (cnt.get(nm) == 1) &&
        (!absorbed.contains_key(ci)) &&
        (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(c), "handler"))))) &&
        (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(c), "loop-header"))))) &&
        al_truthy(&(xa_air_m4b_mj_unpinned_p(xa_air_blk_insts(c), 0, xa_air_blk_insts(c).len())))) {
        ci
    } else {
        None
    }
}

/// Absorb the chain of single-entry jump targets that follows block `self` (reversed instructions `insts-rev`, current
/// terminator `term`), at most `fuel` blocks. Returns `(insts-rev term absorbed subst)`.
// local
fn xa_air_m4b_mj_chain(self_: Val, insts_rev: Val, term: Val, blocks: Val, blkidx: Val, entry: Val, cnt: Val, vt: Val, absorbed: Val, subst: Val, fuel: Val) -> Val {
    let ci = if (fuel <= 0) {
        None
    } else {
        xa_air_m4b_mj_target(term, self_, entry, blocks, blkidx, cnt, absorbed)
    };
    let c = (if ci.is_none() { None } else { al_vec_ref(blocks, ci) });
    let s2 = if c.is_none() {
        None
    } else {
        xa_air_m4b_mj_bind(xa_air_blk_params(c), nth(2, head(xa_air_term_args(term))), vt, blocks, subst)
    };
    if s2.is_none() {
        vec![insts_rev, term, absorbed, subst]
    } else {
        xa_air_m4b_mj_chain(self_, xa_air_opt_vec_to_rev_list(xa_air_blk_insts(c), 0, xa_air_blk_insts(c).len(), insts_rev), xa_air_blk_term(c), blocks, blkidx, entry, cnt, vt, map_put(absorbed, ci, true), s2, al_wrap((fuel - 1)))
    }
}

/// Visit the blocks of `rpo` in order, each absorbing its chain (absorbed blocks are skipped; a block's only
/// predecessor precedes it in RPO). Returns `(rewritten-map absorbed subst)`.
// local
fn xa_air_m4b_mj_loop(rpo: Val, blocks: Val, blkidx: Val, entry: Val, cnt: Val, vt: Val, out: Val, absorbed: Val, subst: Val) -> Val {
    if rpo.is_none() {
        vec![out, absorbed, subst]
    } else if absorbed.contains_key(head(rpo)) {
        xa_air_m4b_mj_loop(tail(rpo), blocks, blkidx, entry, cnt, vt, out, absorbed, subst)
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let r = xa_air_m4b_mj_chain(xa_air_blk_name(blk), xa_air_opt_vec_to_rev_list(insts, 0, insts.len(), None), xa_air_blk_term(blk), blocks, blkidx, entry, cnt, vt, absorbed, subst, 64);
        xa_air_m4b_mj_loop(tail(rpo), blocks, blkidx, entry, cnt, vt, if al_eq(nth(1, r), xa_air_blk_term(blk)) {
            out
        } else {
            map_put(out, b, xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_list_to_vec(reverse(nth(0, r))),
                nth(1, r),
                xa_air_blk_attrs(blk)
            ))
        }, nth(2, r), nth(3, r))
    }
}

/// Blocks `b`..`nb`-1 with the rewritten ones of `out`, dropping the absorbed ones.
// local
fn xa_air_m4b_mj_keep(blocks: Val, b: Val, nb: Val, out: Val, absorbed: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else if absorbed.contains_key(b) {
        xa_air_m4b_mj_keep(blocks, al_wrap((b + 1)), nb, out, absorbed, acc)
    } else {
        xa_air_m4b_mj_keep(blocks, al_wrap((b + 1)), nb, out, absorbed, cons(
            {
                let o = out.get(b);
                if o.is_none() {
                    al_vec_ref(blocks, b)
                } else {
                    o
                }
            },
            acc
        ))
    }
}

/// In a function the M4b inliner rewrote, merge every block that a single unconditional `jump` enters into the block
/// ending in that jump, binding its parameters to the edge arguments. Inlining splits the caller around each clone; this
/// removes the split, the clone's entry-to-body hand-off and a single-return continuation, so the f64 join analysis
/// (`xa-air-h2l-fp-select`) sees no single-entry parameter that would keep an inlined helper's float boxed. A function
/// with a catch, arena or `h.case` region is left unchanged.
// local
fn xa_air_m4b_merge_jumps(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let blkidx = xa_air_fn_blkidx(fn_);
    let sc = xa_air_m4b_mj_scan(blocks, 0, nb, HashMap::new(), None);
    let r = if al_truthy(&(tail(sc))) {
        vec![None, HashMap::new(), None]
    } else {
        xa_air_m4b_mj_loop(head(xa_air_opt_blks_rpo(blocks, blkidx)), blocks, blkidx, xa_air_blk_name(blocks[0]), head(sc), xa_air_fn_valtbl(fn_), HashMap::new(), HashMap::new(), HashMap::new())
    };
    if ((nth(1, r)).len() == 0) {
        fn_
    } else {
        let kept = xa_air_m4b_mj_keep(blocks, 0, nb, nth(0, r), nth(1, r), None);
        xa_air_opt_rebuild_fn(fn_, xa_air_opt_apply_subst_blks(kept, 0, kept.len(), nth(2, r), None))
    }
}

/// Direct-spine AST node weight walker skipping atoms and single-tail pushes, capping at `lim`.
// local
fn xa_air_expr_weight_walk(x: Val, stk: Val, w: i64, lim: i64) -> i64 {
    if (w >= lim) {
        w
    } else if pairp(x) {
        let hd = head(x);
        let tl = tail(x);
        if al_eq(hd, sym("quote")) {
            let w2 = al_wrap((w + 2));
            if ((w2 >= lim) || stk.is_none()) {
                w2
            } else {
                xa_air_expr_weight_walk(head(stk), tail(stk), w2, lim)
            }
        } else if pairp(hd) {
            xa_air_expr_weight_walk(hd, (if pairp(tl) { cons(tl, stk) } else { stk }), al_wrap((w + 1)), lim)
        } else if pairp(tl) {
            xa_air_expr_weight_walk(tl, stk, al_wrap((w + 1)), lim)
        } else if stk.is_none() {
            al_wrap((w + 1))
        } else {
            xa_air_expr_weight_walk(head(stk), tail(stk), al_wrap((w + 1)), lim)
        }
    } else if stk.is_none() {
        w
    } else {
        xa_air_expr_weight_walk(head(stk), tail(stk), w, lim)
    }
}

/// Estimate unquoted AST node weight of an expression, skipping inside `(quote ...)` and capping at `lim`.
pub fn xa_air_expr_weight_loop(stk: Val, w: Val, lim: Val) -> Val {
    if (stk.is_none() || (w >= lim)) {
        w
    } else {
        xa_air_expr_weight_walk(head(stk), tail(stk), w, lim)
    }
}

/// Compute unquoted AST compilation weight for a scanned definition record `(fname params retcnt caps body ...)`.
pub fn xa_air_def_weight(d: Val) -> Val {
    xa_air_expr_weight_loop(vec![nth(4, d)], 1, 2500)
}

/// Sum AIR block instruction counts across a function's block vector to weight parallel compilation chunks.
pub fn xa_air_hfn_blks_weight(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_hfn_blks_weight(blks, al_wrap((i + 1)), n, al_wrap((acc + al_wrap((2 + (xa_air_blk_insts(al_at(blks, i))).len())))))
    }
}

/// Compute total AIR instruction weight for an already-lowered AIR-H function (or `'ptw-l` pre-lowered entry).
pub fn xa_air_hfn_weight(afn: Val) -> Val {
    let blks = xa_air_fn_blocks((if al_eq(head(afn), sym("ptw-l")) { tail(afn) } else { afn }));
    xa_air_hfn_blks_weight(blks, 0, blks.len(), 1)
}

/// Sum total AIR-H instruction counts across a list of lowered functions for O(n) inline size guarding.
pub fn xa_air_m4b_count_fns_insts(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        xa_air_m4b_count_fns_insts(tail(fns), al_wrap((acc + xa_air_hfn_weight(head(fns)))))
    }
}

/// Stable descending merge of two `(weight . item)` lists sorted by non-increasing fixnum weight.
pub fn xa_air_wmerge_desc(a: Val, b: Val, acc: Val) -> Val {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else if (head(head(a)) >= head(head(b))) {
        xa_air_wmerge_desc(tail(a), b, cons(head(a), acc))
    } else {
        xa_air_wmerge_desc(a, tail(b), cons(head(b), acc))
    }
}

/// Merge adjacent pairs of descending sorted runs into a single pass of bottom-up merge sort.
pub fn xa_air_wmerge_pass_desc(runs: Val, acc: Val) -> Val {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_air_wmerge_pass_desc(tail(tail(runs)), cons(xa_air_wmerge_desc(head(runs), nth(1, runs), None), acc))
    }
}

/// Split `(weight . item)` pairs into maximal non-increasing runs for bottom-up natural merge sort.
pub fn xa_air_wruns_desc(xs: Val, cur_rev: Val, runs: Val) -> Val {
    if xs.is_none() {
        reverse((if cur_rev.is_none() { runs } else { cons(reverse(cur_rev), runs) }))
    } else if (cur_rev.is_none() || (head(head(cur_rev)) >= head(head(xs)))) {
        xa_air_wruns_desc(tail(xs), cons(head(xs), cur_rev), runs)
    } else {
        xa_air_wruns_desc(tail(xs), vec![head(xs)], cons(reverse(cur_rev), runs))
    }
}

/// Repeatedly merge descending run lists until a single globally sorted list remains.
pub fn xa_air_wmsort_runs_desc(runs: Val) -> Val {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_air_wmsort_runs_desc(xa_air_wmerge_pass_desc(runs, None))
    }
}

/// Deterministically sort `(weight . item)` pairs by non-increasing fixnum weight (preserving input order on ties).
pub fn xa_air_wsort_desc(xs: Val) -> Val {
    xa_air_wmsort_runs_desc(xa_air_wruns_desc(xs, None, None))
}

/// Attach unquoted AST weights to scanned defs in module order.
pub fn xa_air_weight_defs_loop(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else {
        let d = head(defs);
        xa_air_weight_defs_loop(tail(defs), cons(cons(xa_air_def_weight(d), d), acc))
    }
}

/// Attach AIR instruction weights to lowered AIR-H functions in module order.
pub fn xa_air_weight_hfns_loop(hfns: Val, acc: Val) -> Val {
    if hfns.is_none() {
        reverse(acc)
    } else {
        let f = head(hfns);
        xa_air_weight_hfns_loop(tail(hfns), cons(cons(xa_air_hfn_weight(f), f), acc))
    }
}

/// Maps each pre-certification function name to its original weight so LPT chunking preserves exact baseline layout.
// local
// !unique: acc: !map, -> !map
fn xa_air_hfn_weight_map(hfns: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if hfns.is_none() {
        acc
    } else {
        let f = head(hfns);
        xa_air_hfn_weight_map(tail(hfns), map_put(acc, xa_air_fn_name(f), xa_air_hfn_weight(f)))
    }
}

/// Pairs each function in `hfns` with its pre-certification weight from `wmap` (falling back to current weight).
// local
fn xa_air_weight_hfns_orig_loop(hfns: Val, wmap: Val, acc: Val) -> Val {
    if hfns.is_none() {
        reverse(acc)
    } else {
        let f = head(hfns);
        let af = (if al_eq(head(f), sym("ptw-l")) { tail(f) } else { f });
        let w0 = wmap.get(xa_air_fn_name(af));
        xa_air_weight_hfns_orig_loop(tail(hfns), wmap, cons(cons((if w0.is_none() { xa_air_hfn_weight(af) } else { w0 }), f), acc))
    }
}

/// Find the bucket index in `[0, k)` with minimum current load (breaking ties by smallest index).
pub fn xa_air_lpt_min_idx(loads: Val, i: Val, k: Val, best_i: Val, best_v: Val) -> Val {
    if (i >= k) {
        best_i
    } else {
        let v = al_vec_ref(loads, i);
        if (v < best_v) {
            xa_air_lpt_min_idx(loads, al_wrap((i + 1)), k, i, v)
        } else {
            xa_air_lpt_min_idx(loads, al_wrap((i + 1)), k, best_i, best_v)
        }
    }
}

/// Greedily assign descending weighted items to the lightest of `k` buckets (deterministic LPT scheduling).
pub fn xa_air_lpt_assign(witems: Val, loads: Val, bmap: Val, k: Val) -> Val {
    if witems.is_none() {
        cons(loads, bmap)
    } else {
        let wi = head(witems);
        let w = head(wi);
        let it = tail(wi);
        let bi = xa_air_lpt_min_idx(loads, 1, k, 0, loads[0]);
        let nloads = i64_vec_set(loads, bi, al_wrap((al_vec_ref(loads, bi) + w)));
        let cur = xa_sb_get_val(bi, bmap);
        let nbmap = xa_sb_put(bi, cons(it, cur), bmap);
        xa_air_lpt_assign(tail(witems), nloads, nbmap, k)
    }
}

/// Collect non-empty LPT buckets as `(load . forward-items)` pairs for heaviest-first work-stealing ordering.
pub fn xa_air_lpt_collect(loads: Val, bmap: Val, i: Val, k: Val, acc: Val) -> Val {
    if (i >= k) {
        reverse(acc)
    } else {
        let rev = xa_sb_get_val(i, bmap);
        if rev.is_none() {
            xa_air_lpt_collect(loads, bmap, al_wrap((i + 1)), k, acc)
        } else {
            xa_air_lpt_collect(loads, bmap, al_wrap((i + 1)), k, cons(cons(al_vec_ref(loads, i), reverse(rev)), acc))
        }
    }
}

/// Strip total-load keys from sorted LPT buckets to produce the final chunk list (heaviest chunk first).
pub fn xa_air_lpt_strip_loads(wbuckets: Val, acc: Val) -> Val {
    if wbuckets.is_none() {
        reverse(acc)
    } else {
        xa_air_lpt_strip_loads(tail(wbuckets), cons(tail(head(wbuckets)), acc))
    }
}

/// Partition weighted items into up to `nchunks` deterministic LPT buckets ordered heaviest-first for `pmap-vec`.
pub fn xa_air_lpt_partition(witems: Val, nchunks: Val) -> Val {
    if witems.is_none() {
        None
    } else {
        let n = xa_list_len(witems);
        let k = (if (n < nchunks) { n } else { nchunks });
        let sorted = xa_air_wsort_desc(witems);
        let res = xa_air_lpt_assign(sorted, vec![0; (k) as usize], HashMap::new(), k);
        let raw_b = xa_air_lpt_collect(head(res), tail(res), 0, k, None);
        xa_air_lpt_strip_loads(xa_air_wsort_desc(raw_b), None)
    }
}

/// Choose deterministic user chunk count fitting per-chunk allocations inside the 16 MiB worker nursery.
pub fn xa_air_choose_nchunks(n: Val, unified_jit_p: Val) -> Val {
    if (n >= 256) {
        16
    } else if (n >= 48) {
        if al_truthy(&(unified_jit_p)) {
            11
        } else {
            12
        }
    } else if al_truthy(&(unified_jit_p)) {
        7
    } else {
        8
    }
}

/// Lower a list of scanned definitions to AIR-H, using LPT-balanced parallel chunks from 64 defs on.
pub fn xa_air_m4b_lower_defs_par(defs: Val, sigs: Val, top_fn: Val, pure_clo: Val) -> Val {
    let n = xa_list_len(defs);
    if (n >= 64) {
        let k = (if (n >= 160) { 16 } else { 8 });
        let chunks = xa_air_lpt_partition(xa_air_weight_defs_loop(defs, None), k);
        let tasks = xa_air_mk_lower_tasks(chunks, 0, sigs, top_fn, pure_clo, None);
        xa_air_merge_lower_chunks(pmap_vec(xa_air_par_lower_chunk, tasks), 0, None, None)
    } else {
        let r = xa_air_par_lower_chunk(vec![0, defs, sigs, top_fn, pure_clo]);
        if al_truthy(&(xa_air_err_p(r))) {
            panic!("{}", tail(r));
        } else {
            tail(r)
        }
    }
}

/// Pack LPT def chunks into a vector of `xa-air-par-lower-chunk` tasks with disjoint data-label base IDs.
pub fn xa_air_mk_lower_tasks(chunks: Val, idx: Val, sigs: Val, top_fn: Val, pure_clo: Val, acc: Val) -> Val {
    if chunks.is_none() {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_mk_lower_tasks(tail(chunks), al_wrap((idx + 1)), sigs, top_fn, pure_clo, cons(vec![(al_wrap((idx + 1)) * 1000000), head(chunks), sigs, top_fn, pure_clo], acc))
    }
}

/// Prove a private definition has no remaining direct call, tail call, or closure reference.
pub fn xa_air_m4b_inline_live_name(op: Val, args: Val, candidates: Val, live: Val) -> Val {
    if (al_truthy(&(xa_air_v_call_op_p(op))) || (op == "h.clo.new")) {
        let name = xa_air_v_callee_name(args);
        if candidates.contains_key(name) {
            map_put(live, name, true)
        } else {
            live
        }
    } else {
        live
    }
}

/// Accumulate candidate references in one lowered instruction vector.
pub fn xa_air_m4b_inline_live_insts(ins: Val, i: Val, n: Val, candidates: Val, live: Val) -> Val {
    if (i >= n) {
        live
    } else {
        let in_ = al_at(ins, i);
        xa_air_m4b_inline_live_insts(ins, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_name(xa_air_inst_op(in_), xa_air_inst_args(in_), candidates, live))
    }
}

/// Include terminators so a surviving tail call keeps its target and closure metadata.
pub fn xa_air_m4b_inline_live_blocks(blocks: Val, i: Val, n: Val, candidates: Val, live: Val) -> Val {
    if (i >= n) {
        live
    } else {
        let b = al_at(blocks, i);
        let ins = xa_air_blk_insts(b);
        let term = xa_air_blk_term(b);
        let next = xa_air_m4b_inline_live_name(xa_air_term_op(term), xa_air_term_args(term), candidates, live);
        xa_air_m4b_inline_live_blocks(blocks, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_insts(ins, 0, ins.len(), candidates, next))
    }
}

/// Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
pub fn xa_air_m4b_inline_live_fns(fns: Val, candidates: Val, live: Val) -> Val {
    if fns.is_none() {
        live
    } else {
        let blocks = xa_air_fn_blocks(head(fns));
        xa_air_m4b_inline_live_fns(tail(fns), candidates, xa_air_m4b_inline_live_blocks(blocks, 0, blocks.len(), candidates, live))
    }
}

/// Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
pub fn xa_air_m4b_inline_shake_fns(fns: Val, candidates: Val, live: Val, dead: Val, kept: Val) -> Val {
    if fns.is_none() {
        cons(reverse(kept), dead)
    } else {
        let fn_ = head(fns);
        let name = xa_air_fn_name(fn_);
        if (candidates.contains_key(name) &&
            (!live.contains_key(name)) &&
            (!al_truthy(&(xa_fp_std_hook_p(name)))) &&
            (!al_truthy(&(xa_air_rt_jit_fn_name_p(name))))) {
            xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, map_put(dead, name, true), kept)
        } else {
            xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, dead, cons(fn_, kept))
        }
    }
}

/// Drop closure and backtrace data for the private definitions removed from codegen.
pub fn xa_air_m4b_inline_keep_ord(names: Val, dead: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        xa_air_m4b_inline_keep_ord(tail(names), dead, (if dead.contains_key(head(names)) { acc } else { cons(head(names), acc) }))
    }
}

/// Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
pub fn xa_air_m4b_worker_cmod(mod_: Val, prof: Val) -> Val {
    make_xa_cmod(
        None,
        None,
        xa_cmod_xcmid(mod_),
        (if al_truthy(&(prof)) { xa_cmod_xcmfuns(mod_) } else { None }),
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmsyms(mod_),
        None,
        xa_cmod_xcmstrs(mod_),
        None,
        xa_cmod_xcmbigs(mod_),
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmprof(mod_),
        xa_cmod_xcmobjpfx(mod_),
        xa_cmod_xcmpure(mod_),
        xa_cmod_o2_p(mod_),
        xa_cmod_xcmqlbls(mod_),
        xa_cmod_xcmdbg(mod_)
    )
}

/// Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
/// registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
pub fn xa_air_m4b_par_fused_chunk(task: Val) -> Val {
    let k = nth(0, task);
    let base_id = nth(1, task);
    let base_did = nth(2, task);
    let chunk_defs = nth(3, task);
    let cmodp = nth(4, task);
    let fn_sigs = nth(5, task);
    let flm_in = nth(6, task);
    let fn_lbl_map0 = if ((!flm_in.is_none()) && flm_in.contains_key(sym("xa-fpx-preconditions"))) {
        flm_in
    } else {
        xa_be_x64_fpx_label_map(flm_in)
    };
    let top_fn = nth(7, task);
    let wopts = nth(8, task);
    let init_jit_p = nth(0, wopts);
    let prof = nth(1, wopts);
    let inline_p = nth(2, wopts);
    let pure_clo = nth(3, wopts);
    let wt4 = tail(tail(tail(tail(wopts))));
    let hoist_bclo = (if pairp(wt4) { head(wt4) } else { None });
    let hoist_tgt = (if (pairp(wt4) && pairp(tail(wt4))) { head(tail(wt4)) } else { None });
    let st0 = xa_air_l_mk_st(fn_sigs, HashMap::new(), None, base_did);
    let st0a = xa_air_l_st_set_opts(st0, pure_clo, None, None, top_fn);
    let lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None);
    if al_truthy(&(xa_air_err_p(lr))) {
        panic!("{}", tail(lr));
    } else {
        let hfuncs = head(tail(lr));
        let chunk_data = tail(tail(lr));
        let data_map = xa_air_build_data_map_loop(chunk_data, HashMap::new());
        let data_kinds = xa_air_h2l_build_data_kinds(chunk_data, HashMap::new());
        let hfuncs1 = (if al_truthy(&(inline_p)) { xa_air_opt_h_known_clo_local(hfuncs) } else { hfuncs });
        let objpfx = xa_cat3("_c", k.to_string(), "_");
        let fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs1, fn_lbl_map0, objpfx, 0);
        let m0 = xa_cmod_upd(
            cmodp,
            _code,
            None,
            _cold,
            None,
            _id,
            base_id,
            _lams,
            None,
            _symord,
            None,
            _strord,
            None,
            _bigord,
            None,
            _quos,
            None,
            _data,
            xa_air_emit_lam_clos_loop(hfuncs1, fn_lbl_map, top_fn, fn_lbl_map0, None),
            _dbg,
            xa_dws_dbg_worker(xa_cmod_xcmdbg(cmodp), base_id)
        );
        let bclo_tbl = (if al_truthy(&(init_jit_p)) { HashMap::new() } else { (if (!hoist_bclo.is_none()) { hoist_bclo } else { xa_air_rt_bclo_table() }) });
        let target = (if hoist_tgt.is_none() { xa_air_ra_target_x64() } else { hoist_tgt });
        let pctx = (if prof.is_none() { None } else { cons(xa_cmod_xcmfuns(m0), top_fn) });
        let res = xa_air_m4b_par_fused_chunk_loop(hfuncs1, data_kinds, fn_lbl_map, data_map, bclo_tbl, m0, xa_stream_new(0, None), None, target, init_jit_p, HashMap::new(), None, HashMap::new(), None, pctx, None);
        let mf = nth(0, res);
        let csst = nth(1, res);
        let sdefs = nth(2, res);
        let jit0 = nth(3, res);
        let bseen0 = nth(4, res);
        let bacc0 = nth(5, res);
        let rt_refs = nth(6, res);
        let b1 = if (al_truthy(&(jit0)) || chunk_data.is_none()) {
            cons(bseen0, bacc0)
        } else {
            xa_air_rt_scan_sexp_bclos(chunk_data, bclo_tbl, bseen0, bacc0)
        };
        let mfd = xa_cmod_xcmdata(mf);
        let mfq = xa_cmod_xcmquos(mf);
        let b2 = if (al_truthy(&(jit0)) || mfd.is_none()) {
            b1
        } else {
            xa_air_rt_scan_sexp_bclos(mfd, bclo_tbl, head(b1), tail(b1))
        };
        let b3 = if (al_truthy(&(jit0)) || mfq.is_none()) {
            b2
        } else {
            xa_air_rt_scan_sexp_bclos(mfq, bclo_tbl, head(b2), tail(b2))
        };
        let bclos = (if al_truthy(&(jit0)) { None } else { reverse(tail(b3)) });
        let jit_f = (if al_truthy(&(jit0)) { jit0 } else { xa_air_m4b_any_full_runtime_ref_p(bclos) });
        let cpos0 = head(csst);
        let cpad = xa_align16_pad(cpos0);
        let cpos = al_wrap((cpos0 + cpad));
        let cacc = xa_push_nops(cpad, nth(2, csst));
        let packed = xa_par_pack_cacc(cacc, 0, None, None);
        let pchunk = vec![
            cpos,
            nth(0, packed),
            nth(1, packed),
            nth(2, packed),
            sdefs,
            xa_cmod_xcmcold(mf),
            xa_cmod_xcmsymord(mf),
            xa_cmod_xcmstrord(mf),
            xa_cmod_xcmbigord(mf),
            mfq,
            mfd,
            xa_cmod_xcmdbg(mf)
        ];
        vec![pchunk, jit_f, bclos, (if al_truthy(&(jit_f)) { None } else { rt_refs })]
    }
}

/// Sum cons-cell counts of all static quote images (`>= xa-qs-min-cells` cells) in `(qid . qv)` list `quos`.
// local
fn xa_air_m4b_qs_cells_sum(quos: Val, acc: Val) -> Val {
    if quos.is_none() {
        acc
    } else {
        let qv = tail(head(quos));
        let n = (if pairp(qv) { xa_qs_cells_loop(vec![qv], 0) } else { -1 });
        xa_air_m4b_qs_cells_sum(tail(quos), (if (n >= xa_qs_min_cells()) { al_wrap((acc + n)) } else { acc }))
    }
}

