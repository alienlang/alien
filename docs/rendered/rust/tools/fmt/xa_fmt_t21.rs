// [Alien pure view (rust) | 16 fns, 0 structs | 1 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Recognize the six Pillar C vector builtins as core symbols safe under opaque imports (not pure-duplicable).
pub fn xaf_t21_vec_builtin_p(s: String) -> bool {
    (
        (s == "vec-append") ||
        (
            (s == "vec-push") ||
            ((s == "vec-sub") || ((s == "vec-take") || ((s == "vec-drop") || (s == "vec-tail"))))
        )
    )
}

/// Recognize polymorphic two-argument length-indexed vector type heads (`vec`, `!vec`, `&vec`, `pvec`).
pub fn xaf_t21_poly_vec_head_p(hn: String) -> bool {
    ((hn == "vec") || ((hn == "!vec") || ((hn == "&vec") || (hn == "pvec"))))
}

/// Recognize specialized one-argument length-indexed packed vector type heads across plain, `!`, and `&` forms.
pub fn xaf_t21_packed_vec_head_p(hn: String) -> bool {
    (
        (hn == "i64-vec") ||
        (
            (hn == "!i64-vec") ||
            (
                (hn == "&i64-vec") ||
                (
                    (hn == "f64-vec") ||
                    (
                        (hn == "!f64-vec") ||
                        (
                            (hn == "&f64-vec") ||
                            (
                                (hn == "f32-vec") ||
                                (
                                    (hn == "!f32-vec") ||
                                    (
                                        (hn == "&f32-vec") ||
                                        (
                                            (hn == "i32-vec") ||
                                            (
                                                (hn == "!i32-vec") ||
                                                ((hn == "&i32-vec") || ((hn == "u8-vec") || ((hn == "!u8-vec") || (hn == "&u8-vec"))))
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

/// Recognize any length-indexed vector type constructor head.
pub fn xaf_t21_vecn_head_p(hn: String) -> bool {
    al_or(xaf_t21_poly_vec_head_p(hn), || xaf_t21_packed_vec_head_p(hn))
}

/// Recognize a linear length arithmetic operator head (`+`, `-`, `*`).
// local
fn xaf_t21_len_op_p(hn: String) -> bool {
    ((hn == "+") || ((hn == "-") || (hn == "*")))
}

/// Check whether a CST node is a syntactically well-shaped compound length expression (`+`, `-`, `*` tree).
pub fn xaf_t21_len_expr_node_p(nd: Vec<Val>) -> bool {
    if al_eq(al_at(nd, 0), sym("list")) {
        {
            let items = al_at(nd, 1);
            if pairp(items) {
                if pairp(tail(items)) {
                    if pairp(tail(tail(items))) {
                        {
                            let hn = xaf_sym_low(xaf_item_node(head(items)));
                            if (!hn.is_none()) {
                                if al_truthy(&(xaf_t21_len_op_p(hn))) {
                                    xaf_all_p(
                                        tail(items),
                                        (|it| {
                                            let cnd = xaf_item_node(it);
                                            (if al_eq(al_at(cnd, 0), sym("atom")) { true } else { xaf_t21_len_expr_node_p(cnd) })
                                        })
                                    )
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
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
    } else {
        None
    }
}

/// Check whether a compound length CST node is completely free of leading, inline, or trailing comments.
// local
fn xaf_t21_len_cmt_free_p(nd: Vec<Val>) -> bool {
    if al_eq(al_at(nd, 0), sym("atom")) {
        true
    } else if al_eq(al_at(nd, 0), sym("list")) {
        if (xaf_strip_blank_triv(al_at(nd, 2), None)).is_none() {
            xaf_all_p(
                al_at(nd, 1),
                (|it| {
                    if (!al_truthy(&(xaf_item_has_cmts_p(it)))) {
                        xaf_t21_len_cmt_free_p(xaf_item_node(it))
                    } else {
                        None
                    }
                })
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Render a comment-free CST item inside a compound length expression onto a single line.
// local
fn xaf_t21_flat_len_item(src: String, it: Vec<Val>, col: i64) -> Val {
    if al_truthy(&(xaf_item_has_cmts_p(it))) {
        None
    } else {
        xaf_t21_flat_len_node(src, xaf_item_node(it), col)
    }
}

/// Join rendered child items of a comment-free compound length list with single spaces.
// local
fn xaf_t21_flat_len_list(src: String, items: Vec<Vec<Val>>, col: i64, acc: Vec<String>) -> Val {
    if items.is_none() {
        string_join(reverse(acc), " ")
    } else {
        let part = xaf_t21_flat_len_item(src, head(items), col);
        if part.is_none() {
            None
        } else {
            xaf_t21_flat_len_list(src, tail(items), al_wrap((col + al_wrap((part.len() + 1)))), cons(part, acc))
        }
    }
}

/// Render a comment-free compound length CST node as a single line, or nil if comments or newlines block it.
pub fn xaf_t21_flat_len_node(src: String, nd: Vec<Val>, col: i64) -> Val {
    if al_eq(al_at(nd, 0), sym("list")) {
        if (!((xaf_strip_blank_triv(al_at(nd, 2), None)).is_none())) {
            None
        } else {
            let inside = xaf_t21_flat_len_list(src, al_at(nd, 1), al_wrap((col + 1)), None);
            if inside.is_none() {
                None
            } else {
                concat("(", inside, ")")
            }
        }
    } else {
        let out = xaf_emit_node(src, nd, col);
        if al_truthy(&(xaf_has_nl(out))) {
            None
        } else {
            out
        }
    }
}

/// Rebuild a comment-free compound length CST tree with `'t21-len` tags so the emitter always keeps it on one line.
// local
fn xaf_t21_tag_len_items(items: Vec<Vec<Val>>, acc: Val) -> Val {
    if items.is_none() {
        reverse(acc)
    } else {
        let it = head(items);
        let cnd = xaf_item_node(it);
        let nnd = (if al_eq(al_at(cnd, 0), sym("list")) { xaf_t21_tag_len_node(cnd) } else { cnd });
        xaf_t21_tag_len_items(tail(items), cons(xaf_mk_item(None, nnd, ""), acc))
    }
}

/// Construct a synthetic `'t21-len`-tagged CST list node for a comment-free compound length expression.
// local
fn xaf_t21_tag_len_node(nd: Vec<Val>) -> Vec<Val> {
    vec![sym("list"), xaf_t21_tag_len_items(al_at(nd, 1), None), None, -1, -1, -1, sym("t21-len")]
}

/// Normalize a compound length slot onto one line when comment-free and not already canonical; preserve comments.
pub fn xaf_t21_xform_len_node(nd: Vec<Val>, src: Val) -> Val {
    if ((!al_truthy(&(xaf_t21_len_expr_node_p(nd)))) || (!al_truthy(&(xaf_t21_len_cmt_free_p(nd))))) {
        (None, nd)
    } else {
        let st = xaf_node_start(nd);
        if ((st < 0) || src.is_none()) {
            (None, nd)
        } else {
            let flat = xaf_t21_flat_len_node(src, nd, xaf_node_col(nd));
            let orig = (&src[st..xaf_node_end(nd)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if ((!flat.is_none()) && (!(flat == orig))) {
                (true, xaf_t21_tag_len_node(nd))
            } else {
                (None, nd)
            }
        }
    }
}

/// Construct a rebuilt vector type node tagged `'t21-len` when comment-free so `(vec T (+ ...))` stays on one line.
// local
fn xaf_t21_ret_vecn_if(chg: bool, items: Vec<Vec<Val>>, trail: Val, orig: Vec<Val>) -> Val {
    if (!al_truthy(&(chg))) {
        (None, orig)
    } else if ((xaf_strip_blank_triv(trail, None)).is_none() &&
        al_truthy(&(xaf_all_p(
            items,
            (|it| {
                (!al_truthy(&(xaf_item_has_cmts_p(it))))
            })
        )))) {
        (true, vec![sym("list"), items, None, -1, -1, -1, sym("t21-len")])
    } else {
        (true, xaf_mk_list_node(items, trail))
    }
}

/// Transform a length-indexed vector type node, formatting its element type (if any) and keeping compound lengths on one line.
pub fn xaf_t21_xform_vecn_type(nd: Vec<Val>, items: Vec<Vec<Val>>, bound: Val, flags: Val, src: Val) -> Val {
    let hd_it = head(items);
    let hn = xaf_sym_low(xaf_item_node(hd_it));
    let args = tail(items);
    let argc = xaf_list_len(args);
    if (al_truthy(&(xaf_t21_poly_vec_head_p(hn))) && (argc == 2)) {
        let e_it = head(args);
        let l_it = head(tail(args));
        let (echg, e2) = xaf_xform_type_node(xaf_item_node(e_it), bound, flags);
        let (lchg, l2) = xaf_t21_xform_len_node(xaf_item_node(l_it), src);
        xaf_t21_ret_vecn_if((if al_truthy(&(echg)) { echg } else { lchg }), vec![hd_it, xaf_item_with_node(e_it, e2), xaf_item_with_node(l_it, l2)], al_at(nd, 2), nd)
    } else if (al_truthy(&(xaf_t21_packed_vec_head_p(hn))) && (argc == 1)) {
        let l_it = head(args);
        let (lchg, l2) = xaf_t21_xform_len_node(xaf_item_node(l_it), src);
        xaf_t21_ret_vecn_if(lchg, vec![hd_it, xaf_item_with_node(l_it, l2)], al_at(nd, 2), nd)
    } else if (al_truthy(&(xaf_t21_poly_vec_head_p(hn))) && (argc == 1)) {
        let e_it = head(args);
        let (echg, e2) = xaf_xform_type_node(xaf_item_node(e_it), bound, flags);
        xaf_ret_list_if(echg, vec![hd_it, xaf_item_with_node(e_it, e2)], al_at(nd, 2), nd)
    } else {
        (None, nd)
    }
}

/// Exercise one-line compound length reflow, idempotence, comment preservation, refinement disambiguation, and builtin safety.
// !caps: (!io !fs !exec)
pub fn xaf_run_wave_t21_self_tests() -> Val {
    let all = vec![true, true, true, true, None, None];
    let fold = vec![true, true, true, true, true, None];
    xaf_all_pass(
        xaf_st_case(
            "t21c-compound-len-reflow-one-line",
            concat("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N)))\n", "  -> (vec i64 (+\n", "               M\n", "               N))\n", "  (vec-append a b))\n", "(def (tail-f N) ((v (f64-vec (+\n", "                               (* 2 N)\n", "                               1)))) -> (f64-vec (-\n", "                                                   (* 2 N)\n", "                                                   0))\n", "  (vec-tail v))\n"),
            concat("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n", "  (vec-append a b))\n", "(def (tail-f N) ((v (f64-vec (+ (* 2 N) 1)))) -> (f64-vec (- (* 2 N) 0))\n", "  (vec-tail v))\n"),
            all
        ),
        xaf_st_case(
            "t21c-long-compound-len-stays-one-line",
            concat("(def (wide-concat a b c d e f g h) ((xs (vec i64 (+ 1 (* 2 a) b c d e f (+ g\n", "                                                                          h)))))\n", "  -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n", "  xs)\n"),
            concat("(def (wide-concat a b c d e f g h) ((xs\n", "                                      (vec i64 (+ 1 (* 2 a) b c d e f (+ g h))))) -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n", "  xs)\n"),
            all
        ),
        xaf_st_unchanged(
            "t21c-all-families-and-disambig-idempotent",
            concat("(def (six M N)\n", "  ((a (vec i64 (+ M N))) (b (!i64-vec (- (+ M N) 1))) (c (&f64-vec (* 2 N)))\n", "   (d (f32-vec (+ M (+ M 1)))) (e (!i32-vec (* N 3))) (f (&u8-vec (+ 1 M))))\n", "  -> (? (vec i64 (+ M N)))\n", "  (vec-append a (vec-push (vec-take a M) 1)))\n", "(def (nine a b c d e f g h) ((v (vec i64 (+ 1 (+ a b c d e f g h)))))\n", "  -> (vec i64 (+ 1 (+ a b c d e f g h)))\n", "  v)\n", "(def (bor-len M N) ((v (&vec i64 (+ M N)))) -> (vec i64 (- (+ M N) 1))\n", "  (vec-tail v))\n"),
            all
        ),
        xaf_st_cmt_ok(
            "t21c-compound-len-comments-preserved",
            concat("(def (f M N)\n", "  ((v (vec i64 (+ M ; left\n", "                  N)))) ; right\n", "  -> (vec i64 (+ M N))\n", "  (let ((x (vec-take v M)))\n", "    (let ((y (vec-drop v M)))\n", "      (vec-append x y))))\n"),
            all
        ),
        xaf_st_case(
            "t21c-body-letstar-and-builtins-preserved",
            concat("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n", "  (let ((x (vec-sub a 0 M)))\n", "    (let ((y (vec-sub b 0 N)))\n", "      (vec-append x y))))\n"),
            concat("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n", "  (let* ((x (vec-sub a 0 M))\n", "         (y (vec-sub b 0 N)))\n", "    (vec-append x y)))\n"),
            all
        ),
        xaf_st_unchanged(
            "t21c-fold-macros-does-not-duplicate-vec-push",
            concat("(defmacro dup2 (x) `(list ,x ,x))\n", "(def f ((v (vec i64))) -> (list (vec i64))\n", "  (list (vec-push v 1) (vec-push v 1)))\n"),
            fold
        ),
        xaf_st_thread_typing(
            "t21c-compound-uniq-and-bor-no-thread",
            all,
            "(import ext)\n",
            ("(def (f-uniq M N) ((v (!vec i64 (+ M N)))) -> (!vec i64 (+ M N))")("v", "a", "b", true),
            ("(def (f-bor M N) ((v (&f64-vec (+ M N)))) -> (f64-vec (+ M N))")("v", "a", "b", true)
        )
    )
}

