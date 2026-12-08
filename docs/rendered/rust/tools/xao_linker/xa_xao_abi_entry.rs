// [Alien pure view (rust) | 7 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Vet the `abi-entry` records of one XIF1 interface text before it is parsed; the stub accepts every interface.
pub fn xa_xao_abi_entry_check(text: String) -> bool {
    true
}

/// True when the relocation against worker alias `sym` in linked object `obj` (index `oi`) is a checked direct call
/// or jump backed by a matching importer record and provider descriptor, given every linked object `iobjs`, the target
/// (`is-a64`) and the alias owners `owners` (alias -> defining object index); the stub accepts it.
pub fn xa_xao_abi_entry_rel_ok_p(sym_2: String, oi: i64, obj: Vec<Val>, iobjs: Vec<XalIdxobjpair>, is_a64: bool, owners: XalIntmap) -> bool {
    true
}

/// `(vec owners err)` after recording every `__air_w_*` definition of the packed `[u32 off, u32 slen, sym]*` table
/// `bin` of object `oi` in `owners`; `err` names an alias a second object defines (no COMDAT folding), else nil.
pub fn xa_xao_abi_entry_owners_bin(bin: String, pos: i64, n: i64, oi: i64, owners: XalIntmap) -> Vec<Val> {
    if (pos >= n) {
        vec![owners, None]
    } else {
        let slen = xal_read_u32_at(bin, al_wrap((pos + 4)));
        let s0 = al_wrap((pos + 8));
        let sym_2 = xal_read_slice_at(bin, s0, slen, "def sym");
        let w_p = string_eq_at(sym_2, 0, "__air_w_");
        let prev = (if al_truthy(&(w_p)) { owners.get(sym_2) } else { None });
        if (!al_truthy(&(w_p))) {
            xa_xao_abi_entry_owners_bin(bin, al_wrap((s0 + slen)), n, oi, owners)
        } else if ((!prev.is_none()) && (!(prev == oi))) {
            vec![
                owners,
                concat("Link error: guard-eliding worker alias ", sym_2, " is defined twice or by a foreign object")
            ]
        } else {
            xa_xao_abi_entry_owners_bin(bin, al_wrap((s0 + slen)), n, oi, map_put(owners, sym_2, oi))
        }
    }
}

/// `(vec owners err)` over the global text and deferred closure definition tables of every user object of `iobjs`
/// (the objects xal-check-dup-syms walks), pinning each worker alias to its one defining object.
pub fn xa_xao_abi_entry_owners(iobjs: Vec<XalIdxobjpair>, owners: XalIntmap) -> Vec<Val> {
    if iobjs.is_none() {
        vec![owners, None]
    } else {
        let oi = head(head(iobjs));
        let obj = tail(head(iobjs));
        if (al_truthy(&(al_at(obj, 2))) || (!(al_truthy(&(xal_obj_has_local_pfx(al_at(obj, 0))))))) {
            xa_xao_abi_entry_owners(tail(iobjs), owners)
        } else {
            let r1 = xa_xao_abi_entry_owners_bin(al_at(obj, 7), 0, (al_at(obj, 7)).len(), oi, owners);
            let r2 = if al_truthy(&(al_at(r1, 1))) {
                r1
            } else {
                xa_xao_abi_entry_owners_bin(al_at(obj, 15), 0, (al_at(obj, 15)).len(), oi, al_at(r1, 0))
            };
            if al_truthy(&(al_at(r2, 1))) {
                r2
            } else {
                xa_xao_abi_entry_owners(tail(iobjs), al_at(r2, 0))
            }
        }
    }
}

/// First diagnostic for a relocation of object `obj` (index `oi`, packed relocation symbol table `rbin`) against a
/// worker alias that xa-xao-abi-entry-rel-ok-p rejects, or nil; `ctx` is `(vec iobjs is-a64 owners)`.
pub fn xa_xao_abi_entry_obj_rels(rbin: String, pos: i64, n: i64, oi: i64, obj: Vec<Val>, ctx: Vec<Val>) -> Val {
    if (pos >= n) {
        None
    } else {
        let (sym_2, npos) = xal_read_str_at(rbin, pos);
        if (al_truthy(&(string_eq_at(sym_2, 0, "__air_w_"))) &&
            (!(al_truthy(&(xa_xao_abi_entry_rel_ok_p(sym_2, oi, obj, al_at(ctx, 0), al_at(ctx, 1), al_at(ctx, 2))))))) {
            concat("Link error: relocation against guard-eliding worker alias ", sym_2, " in ", (al_at(obj, 0)).to_string(), " is not a checked direct call")
        } else {
            xa_xao_abi_entry_obj_rels(rbin, npos, n, oi, obj, ctx)
        }
    }
}

/// First relocation diagnostic over the final packed relocation tables of the objects `xs` (fresh or decoded), or nil.
pub fn xa_xao_abi_entry_rels_loop(xs: Vec<XalIdxobjpair>, ctx: Vec<Val>) -> Val {
    if xs.is_none() {
        None
    } else {
        let obj = tail(head(xs));
        let err = xa_xao_abi_entry_obj_rels(al_at(obj, 13), 0, (al_at(obj, 13)).len(), head(head(xs)), obj, ctx);
        if al_truthy(&(err)) {
            err
        } else {
            xa_xao_abi_entry_rels_loop(tail(xs), ctx)
        }
    }
}

/// Full `abi-entry` link check over every linked object `iobjs` for the target `is-a64`: pin each worker alias to one
/// defining object, then check every relocation against one; returns the first diagnostic or nil.
pub fn xa_xao_abi_entry_verify_links(iobjs: Vec<XalIdxobjpair>, is_a64: bool) -> Val {
    let ow = xa_xao_abi_entry_owners(iobjs, HashMap::new());
    if al_truthy(&(al_at(ow, 1))) {
        al_at(ow, 1)
    } else {
        xa_xao_abi_entry_rels_loop(iobjs, vec![iobjs, is_a64, al_at(ow, 0)])
    }
}

