// [Alien pure view (rust) | 17 fns, 0 structs | 1 effectful]
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;

// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored

use macros::*;

use result as result;

/// Map associating string keys with 64-bit integer scores for lookup demos.
pub type ScoreMap = HashMap<String, i64>;

/// Nullable score used by the nil-short-circuiting macro examples.
pub type OptScore = Option<i64>;

/// Fixed-shape card pairing an entry label with its normalized score.
pub type ScoreCard = (String, i64);

/// Closed-union payload of a parse-positive result: the accepted score or its error message.
pub type ParseOut = AlienVal<(i64, String)>;

/// Request record demonstrating Wave-T18A structural record patterns with an optional :timeout field.
pub type JobReq = HashMap<Val, Val> /* record {:kind: String, :path: String, :timeout?: i64} */;

/// Closed union matched exhaustively via nil, (: p T) type patterns, and open record patterns.
pub type EventPayload = AlienVal<(i64, Symbol, Option<JobReq>)>;

/// Strict element type for tagged demo summary rows (zero explicit 'any').
pub type DemoAtom = Option<AlienVal<(Symbol, AlienInt, String, Vec<AlienInt>, (Symbol, ParseOut))>>;

/// Strict top-level entry in the demo summary list.
pub type DemoRow = AlienVal<(Symbol, Vec<DemoAtom>)>;

#[repr(transparent)]
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct Score(pub i64);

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

/// Returns the map value only when strictly positive, yielding nil otherwise as a typed (? i64).
// local
fn lookup_pos(m: ScoreMap, key: String) -> OptScore {
    let v = al_map_get_or(m, key, 0);
    if (v > 0) {
        v
    } else {
        None
    }
}

/// Halves even integers and returns nil for odd ones as (? i64) to drive nil-short-circuiting pipelines.
// local
fn safe_half(n: i64) -> OptScore {
    if (al_mod(n, 2) == 0) {
        al_div(n, 2)
    } else {
        None
    }
}

/// Narrows a nullable OptScore to a guaranteed i64 via flow-sensitive null checking.
// local
fn score_or(v: OptScore, fallback: i64) -> i64 {
    if (!v.is_none()) {
        v
    } else {
        fallback
    }
}

/// Splits an integer into quotient and remainder using statically checked multiple return values.
// local
fn split_score(n: i64) -> (i64, i64) {
    (al_div(n, 2), al_mod(n, 2))
}

/// Packs a label and narrowed optional score into a fixed-arity heterogeneous (tuple str i64).
// local
fn make_score_card(label: String, v: OptScore) -> ScoreCard {
    vec![label, score_or(v, 0)]
}

/// Applies an effect-polymorphic unary transform (fn (i64) i64 !e) to an integer score.
// local
// !caps: !e
fn apply_score(f: impl Fn(i64) -> i64, n: i64) -> i64 {
    f(n)
}

/// Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping,
/// widening each payload into the closed union (or i64 str).
// local
fn parse_positive(n: i64) -> (Symbol, ParseOut) {
    if (n > 0) {
        let v: ParseOut = n;
        cons(sym("ok"), v)
    } else {
        let v: ParseOut = "non-positive";
        cons(sym("err"), v)
    }
}

/// Narrows a let-ok payload to i64 by ruling out the str alternative, falling back to 0 on a message.
// local
fn parse_out_i64(v: ParseOut) -> i64 {
    if stringp(v) {
        0
    } else {
        v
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

/// Routes a JobReq exhaustively using Wave-T18A structural record patterns and an :opt default.
// local
fn route_job(q: JobReq) -> i64 {
    let __xar_t18_tmp183 = q;
    if (true &&
        (((__xar_t18_tmp183).contains_key(&(sym(":kind")))) &&
            (((__xar_t18_tmp183).get(&(sym(":kind"))).cloned()).expect("record key present") == "GET")) &&
        ((__xar_t18_tmp183).contains_key(&(sym(":path")))) &&
        ((((__xar_t18_tmp183).len()) as i64) == (((if ((__xar_t18_tmp183).contains_key(&(sym(":timeout")))) { 1 } else { 0 })) + (1) + (1)))) {
        let __xar_t18_tmp184 = if ((__xar_t18_tmp183).contains_key(&(sym(":timeout")))) {
            ((__xar_t18_tmp183).get(&(sym(":timeout"))).cloned()).expect("record key present")
        } else {
            5000
        };
        let p = ((__xar_t18_tmp183).get(&(sym(":path"))).cloned()).expect("record key present");
        let tmo = __xar_t18_tmp184;
        (p.len() + tmo)
    } else if (true &&
        ((__xar_t18_tmp183).contains_key(&(sym(":kind")))) &&
        ((__xar_t18_tmp183).contains_key(&(sym(":path")))) &&
        ((((__xar_t18_tmp183).len()) as i64) == (((if ((__xar_t18_tmp183).contains_key(&(sym(":timeout")))) { 1 } else { 0 })) + (1) + (1)))) {
        let k = ((__xar_t18_tmp183).get(&(sym(":kind"))).cloned()).expect("record key present");
        k.len()
    } else {
        panic!("{}", "Match failure");
    }
}

/// Summarizes an EventPayload exhaustively via nil, (: p T) type patterns, and an open record pattern.
// local
fn describe_payload(v: EventPayload) -> i64 {
    let __xar_t18_tmp183 = v;
    if (__xar_t18_tmp183).is_none() {
        0
    } else if fixnump(__xar_t18_tmp183) {
        let n = ((__xar_t18_tmp183).clone());
        n
    } else if symbolp(__xar_t18_tmp183) {
        let tag = __xar_t18_tmp183;
        tag.to_string().len()
    } else if (mapp(__xar_t18_tmp183) && ((__xar_t18_tmp183).contains_key(&(sym(":path"))))) {
        let p = ((__xar_t18_tmp183).get(&(sym(":path"))).cloned()).expect("record key present");
        p.len()
    } else {
        panic!("{}", "Match failure");
    }
}

/// Exercises Wave-T18A record patterns, :opt defaults, typed union match, and if-some/when-some/if-match.
// local
fn demo_t18a(scores: ScoreMap) -> Vec<DemoAtom> {
    let get_dflt: JobReq = HashMap::from([(sym(":kind"), "GET"), (sym(":path"), "/jobs")]);
    let get_fast: JobReq = HashMap::from([(sym(":kind"), "GET"), (sym(":path"), "/jobs"), (sym(":timeout"), 75)]);
    let post_req: JobReq = HashMap::from([(sym(":kind"), "POST"), (sym(":path"), "/jobs")]);
    let p_nil: EventPayload = None;
    let p_int: EventPayload = 17;
    let p_sym: EventPayload = sym("hello");
    let p_req: EventPayload = get_dflt;
    let r_dflt = route_job(get_dflt);
    let r_fast = route_job(get_fast);
    let r_post = route_job(post_req);
    let u_sum = ((describe_payload(p_nil) + describe_payload(p_int)) + (describe_payload(p_sym) + describe_payload(p_req)));
    let is_chain = {
        let __xar_t18_tmp183 = lookup_pos(scores, "alpha");
        let __xar_t18_tmp184 = if (__xar_t18_tmp183).is_none() {
            None
        } else {
            {
                let x = __xar_t18_tmp183;
                safe_half(x)
            }
        };
        if (__xar_t18_tmp184).is_none() {
            0
        } else {
            let y = __xar_t18_tmp184;
            let x = __xar_t18_tmp183;
            (x + y)
        }
    };
    let ws_hit = {
        let __xar_t18_tmp183 = lookup_pos(scores, "alpha");
        if (__xar_t18_tmp183).is_none() {
            None
        } else {
            let x = __xar_t18_tmp183;
            (x + 2)
        }
    };
    let im_rec = {
        let __xar_t18_tmp183 = get_dflt;
        if (true &&
            (((__xar_t18_tmp183).contains_key(&(sym(":kind")))) &&
                (((__xar_t18_tmp183).get(&(sym(":kind"))).cloned()).expect("record key present") == "GET"))) {
            let __xar_t18_tmp184 = if ((__xar_t18_tmp183).contains_key(&(sym(":timeout")))) {
                ((__xar_t18_tmp183).get(&(sym(":timeout"))).cloned()).expect("record key present")
            } else {
                250
            };
            let tmo = __xar_t18_tmp184;
            tmo
        } else {
            0
        }
    };
    let im_ty = {
        let __xar_t18_tmp183 = p_int;
        if fixnump(__xar_t18_tmp183) {
            let n = ((__xar_t18_tmp183).clone());
            (n * 2)
        } else {
            0
        }
    };
    vec![
        sym("t18a"),
        sym("route-dflt"),
        r_dflt,
        sym("route-fast"),
        r_fast,
        sym("route-post"),
        r_post,
        sym("union-sum"),
        u_sum,
        sym("if-some"),
        is_chain,
        sym("when-some"),
        score_or(ws_hit, 0),
        sym("if-match-rec"),
        im_rec,
        sym("if-match-ty"),
        im_ty
    ]
}

/// Widens any DemoAtom value uniformly so heterogeneous summary rows check under --strict-types.
// local
fn da(x: DemoAtom) -> DemoAtom {
    x
}

/// Exercises all 15 standard macros from lib/macros.aln alongside compiler-native newtype and typed forms.
pub fn demo() -> Vec<DemoRow> {
    let scores: ScoreMap = HashMap::from([("alpha", 10), ("beta", 0)]);
    let a = when((3 > 2), 10, 11);
    let b = unless(None, 22);
    let c = if_let(v(lookup_pos(scores, "alpha")), (v * 3), 0);
    let d = when_let(v(lookup_pos(scores, "alpha")), (v + 5));
    let e = _to_(3, 4, dbl);
    let f = doto(vec![1, 2], car(), cdr());
    let g = let_ok(
        x(parse_positive(7))(y(parse_positive((parse_out_i64(x) + 3)))),
        cons(sym("ok"), (parse_out_i64(y) * 2))
    );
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
    let nt = Score(42).0;
    let lr = {
        // let-result: short-circuits on Err
        let x = check_pos_res(7)?;
        let y = check_pos_res((x + 3))?;
        result::ok((y * 2))
    };
    let ls = {
        // let-some: short-circuits on None
        let x = lookup_pos_opt(scores, "alpha")?;
        let y = result::some(5)?;
        result::some((x + y))
    };
    let dw = do_with(
        result::option_and_then,
        (x(lookup_pos_opt(scores, "alpha")))(_wild(result::some(0)), y(result::some(2))),
        result::some((x * y))
    );
    let card = make_score_card("alpha", lookup_pos(scores, "alpha"));
    let boosted = apply_score((|x: i64| -> i64 {
        (x + 1)
    }), al_at(card, 1));
    let split_sum = {
        let (q, r): (i64, i64) = split_score(boosted);
        (q + r)
    };
    let r1: Vec<DemoAtom> = vec![
        da(sym("when")),
        da(a),
        da(sym("unless")),
        da(b),
        da(sym("if-let")),
        da(c),
        da(sym("when-let")),
        da(d)
    ];
    let r2: Vec<DemoAtom> = vec![sym("thread"), e, sym("doto"), f, sym("let-ok"), g, sym("cond-let"), h];
    let r3: Vec<DemoAtom> = vec![
        da(sym("some-ok")),
        da(i),
        da(sym("some-nil")),
        da(j),
        da(sym("as")),
        da(k),
        da(sym("cond")),
        da(l),
        da(sym("and-let")),
        da(m)
    ];
    let r4: Vec<DemoAtom> = vec![
        da(sym("newtype")),
        da(nt),
        da(sym("let-result")),
        da(result::result_unwrap_or(lr, 0)),
        da(sym("let-some")),
        da(result::option_unwrap_or(ls, 0)),
        da(sym("do-with")),
        da(result::option_unwrap_or(dw, 0))
    ];
    let r5: Vec<DemoAtom> = vec![sym("card-label"), al_at(card, 0), sym("boosted"), boosted, sym("split-sum"), split_sum];
    let r6: Vec<DemoAtom> = demo_t18a(scores);
    vec![sym("macros-ok"), r1, r2, r3, r4, r5, r6]
}

