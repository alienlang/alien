// [Alien pure view (rust) | 8 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored

use macros::*;

use result as result;

/// Map associating string keys with 64-bit integer scores for lookup demos.
pub type ScoreMap = HashMap<String, i64>;

/// Increments a number by 1; used as a bare-symbol step in some-> demos.
// local
fn inc(n: i64) -> i64 {
    (n + 1)
}

/// Doubles a number; used as a bare-symbol step in -> and cond-> demos.
// local
fn dbl(n: i64) -> i64 {
    (n * 2)
}

/// Returns the map value only when strictly positive, yielding nil otherwise to drive conditional macros.
// local
fn lookup_pos(m: ScoreMap, key: String) -> Val {
    let v = al_map_get_or(m, key, 0);
    if (v > 0) {
        v
    } else {
        None
    }
}

/// Halves even integers and returns nil for odd ones to exercise nil-short-circuiting pipelines.
// local
fn safe_half(n: i64) -> Val {
    if (al_mod(n, 2) == 0) {
        al_div(n, 2)
    } else {
        None
    }
}

/// Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping.
// local
fn parse_positive(n: i64) -> Val {
    if (n > 0) {
        cons(sym("ok"), n)
    } else {
        cons(sym("err"), "non-positive")
    }
}

/// Wraps positive integers in result/Ok and non-positive ones in result/Err for let-result demos.
// local
fn check_pos_res(n: i64) -> result::Result<i64, String> {
    if (n > 0) {
        result::ok(n)
    } else {
        result::err("non-positive")
    }
}

/// Looks up a strictly positive score as a typed Option for let-some and do-with demos.
// local
fn lookup_pos_opt(m: ScoreMap, key: String) -> result::Option<i64> {
    let v = al_map_get_or(m, key, 0);
    if (v > 0) {
        result::some(v)
    } else {
        result::none()
    }
}

/// Exercises all 16 standard macros from lib/macros.aln and returns a tagged summary list.
pub fn demo() -> Val {
    let scores: ScoreMap = HashMap::from([("alpha", 10), ("beta", 0)]);
    let a = when((3 > 2), 10, 11);
    let b = unless(None, 22);
    let c = if_let(v(lookup_pos(scores, "alpha")), (v * 3), 0);
    let d = when_let(v(lookup_pos(scores, "alpha")), (v + 5));
    let e = _to_(3, 4, dbl);
    let f = doto(vec![1, 2], car(), cdr());
    let g = let_ok(x(parse_positive(7))(y(parse_positive((x + 3)))), cons(sym("ok"), (y * 2)));
    let h = cond_let(
        v(lookup_pos(scores, "beta"), (v + 100)),
        v(lookup_pos(scores, "alpha"), (v + 5)),
        else_(0)
    );
    let i = some_to_(scores, lookup_pos("alpha"), safe_half, inc);
    let j = some_to_(scores, lookup_pos("beta"), safe_half, inc);
    let k = as_to_(3, n, (n + 7), (n * 2), (100 - n));
    let l = cond_to_(10, (2 > 1), 5, (2 < 1), 99, true, dbl);
    let m = and_let_star_((x(lookup_pos(scores, "alpha")))(y(safe_half(x))), (x + y));
    let nt = score_val(make_score(42));
    let lr = let_result(x(check_pos_res(7))(y(check_pos_res((x + 3)))), result::ok((y * 2)));
    let ls = let_some((x(lookup_pos_opt(scores, "alpha")))(y(result::some(5))), result::some((x + y)));
    let dw = do_with(
        result::option_and_then,
        (x(lookup_pos_opt(scores, "alpha")))(_wild(result::some(0)), y(result::some(2))),
        result::some((x * y))
    );
    vec![
        sym("macros-ok"),
        vec![sym("when"), a, sym("unless"), b, sym("if-let"), c, sym("when-let"), d],
        vec![sym("thread"), e, sym("doto"), f, sym("let-ok"), g, sym("cond-let"), h],
        vec![sym("some-ok"), i, sym("some-nil"), j, sym("as"), k, sym("cond"), l, sym("and-let"), m],
        vec![
            sym("newtype"),
            nt,
            sym("let-result"),
            result::result_unwrap_or(lr, 0),
            sym("let-some"),
            result::option_unwrap_or(ls, 0),
            sym("do-with"),
            result::option_unwrap_or(dw, 0)
        ]
    ]
}

pub fn al_toplevel() {
    newtype(score, i64);
}

