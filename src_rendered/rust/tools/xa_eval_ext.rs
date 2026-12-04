// [Alien pure view (rust) | 813 fns, 0 structs | 140 effectful]
// effects: sys-exec=4, xa-jit-call=1, spawn=3, pmap=1, io=9
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// List of strings (escaped chunks, formatted lines, exports, CLI argv, suite names).
pub type XaeStrList = Vec<String>;

/// List of symbols (builtin names, parameter lists, symbol key lists).
pub type XaeSymList = Vec<Symbol>;

/// Set of string keys (type params, alias DFS sets, module export/def sets, lexical shadow sets).
pub type XaeStrSet = HashMap<String, bool>;

/// String-to-string lookup table (module privacy maps).
pub type XaeStrMap = HashMap<String, String>;

/// String-to-integer lookup table (module type-arity maps, macro gensym ownership maps).
pub type XaeStrIntMap = HashMap<String, i64>;

/// Symbol-keyed table holding arbitrary evaluator values (global bindings, struct/type registry).
pub type XaeSymMap = HashMap<Symbol, Val>;

/// Pair of strings (module prefix and local name).
pub type XaeStrPair = (String, String);

/// Lexical environment association list mapping bound symbols to runtime values.
pub type XaeLenv = Vec<(Symbol, Val)>;

/// Token stream or iterative formatter work stack of tagged items (tag-code . payload).
pub type XaeTaggedList = Vec<(i64, Val)>;

/// Interpreted callable (closure, builtin, or future) represented as a 0-arg descriptor thunk.
pub type XaeCallable = Box<dyn Fn() -> Vec<Val>>;

/// Result pair from high-level try helpers: (ok-bool . value-or-error-msg).
pub type XaeTryRes = (bool, Val);

/// Polymorphic predicate function type used by higher-order list helpers.
pub type XaePred<A> = Box<dyn Fn(A) -> bool>;

/// Unforgeable marker tagging normal return values inside catch-return envelopes.
pub fn xae_ok_sentinel() -> Val {
    None
}

/// Unforgeable marker tagging (return-val ...) unwind envelopes inside catch-return.
pub fn xae_ret_sentinel() -> Val {
    None
}

/// Unforgeable marker tagging raised runtime errors across catch-return boundaries.
pub fn xae_err_sentinel() -> Val {
    None
}

/// Unforgeable cons-head marker distinguishing packed multi-values from ordinary lists.
pub fn xae_mv_sentinel() -> Val {
    None
}

/// Unforgeable vector-slot-0 marker identifying interpreted future thunks.
pub fn xae_future_sentinel() -> Val {
    None
}

/// Unwinds evaluation to the enclosing evaluator boundary with an error envelope.
pub fn xae_raise(msg: String) -> Val {
    return cons(xae_err_sentinel, msg);
}

/// Errors the compiled runtime reports WITHOUT a trailing newline (user (error ...) and parse-lisp errors): xa-try must return
/// exactly the same string as compiled code, so these are carried as #(nonl msg) and unwrapped at the boundaries.
pub fn xae_raise_nonl(msg: String) -> Val {
    return cons(xae_err_sentinel, vec![sym("nonl"), msg]);
}

/// Unwraps the raw error string from either a plain message or a #(nonl msg) wrapper.
pub fn xae_err_text(m: Val) -> Val {
    if vecp(m) {
        al_at(m, 1)
    } else {
        m
    }
}

/// Recognizes packed multi-value envelopes produced by (values ...) with 2+ results.
pub fn xae_mvp(v: Val) -> bool {
    (pairp(v) && al_eq(head(v), xae_mv_sentinel))
}

/// Truncates a multi-value envelope to its primary (first) value for single-value contexts.
pub fn xae_single(v: Val) -> Val {
    if (pairp(v) && al_eq(head(v), xae_mv_sentinel)) {
        al_list_head_or(tail(v), None)
    } else {
        v
    }
}

/// Checks whether an integer fits in Alien's signed 61-bit tagged fixnum range.
pub fn xae_fix61p(n: Val) -> Val {
    ((n >= -1152921504606846976) && (n <= 1152921504606846975))
}

/// Wraps an arbitrary-precision integer modulo 2^61 into signed 61-bit fixnum range.
pub fn xae_to_fix61(n: Val) -> Val {
    if al_truthy(xae_fix61p(n)) {
        n
    } else {
        let m = al_mod(n, 2305843009213693952);
        if (m >= 1152921504606846976) {
            (m - 2305843009213693952)
        } else {
            m
        }
    }
}

/// Interpreted closures and builtins are represented as native 0-arg pure closures
/// returning a descriptor vector, so native functionp/vecp/pairp/mapp/pidp/eq/equal
/// all behave with 100% exact parity without tag collisions or escaping effects.
/// Precomputes closure dispatch bitmask: bit0=has-contracts, bit1=has-ptypes, bit2=has-ret-type.
pub fn xae_clo_flags(reqs: Val, ens: Val, decs: Val, ptypes: Val, rt: Val) -> i64 {
    let f0 = (if ((!reqs.is_none()) || (!ens.is_none()) || (!decs.is_none())) { 1 } else { 0 });
    let f1 = (if (!ptypes.is_none()) { (f0 | 2) } else { f0 });
    let has_rt = ((!rt.is_none()) && ((rt == "any") || ((rt == "bool") || (!al_truthy(xae_pt_trivial_p(rt))))));
    if al_truthy(has_rt) {
        (f1 | 4)
    } else {
        f1
    }
}

/// Builds an interpreted closure carrying contracts plus parameter/return runtime type guards in a uniform 12-slot vector.
pub fn xae_make_clo_t(params: Val, body: Val, lenv: XaeLenv, genv: Vec<Val>, name: Val, reqs: Val, ens: Val, decs: Val, ptypes: Val, rt: Val) -> XaeCallable {
    let desc = vec![
        sym("xae-clo"),
        params,
        body,
        lenv,
        genv,
        name,
        reqs,
        ens,
        decs,
        ptypes,
        rt,
        xae_clo_flags(reqs, ens, decs, ptypes, rt)
    ];
    (|| {
        desc
    })
}

/// Builds an interpreted closure with requires, ensures, and decreases contracts (no runtime type guards).
pub fn xae_make_clo_cd(params: Val, body: Val, lenv: XaeLenv, genv: Vec<Val>, name: Val, reqs: Val, ens: Val, decs: Val) -> XaeCallable {
    xae_make_clo_t(params, body, lenv, genv, name, reqs, ens, decs, None, None)
}

/// Builds an interpreted closure with requires/ensures contracts and no decreases or type guards.
pub fn xae_make_clo_c(params: Val, body: Val, lenv: XaeLenv, genv: Vec<Val>, name: Val, reqs: Val, ens: Val) -> XaeCallable {
    xae_make_clo_cd(params, body, lenv, genv, name, reqs, ens, None)
}

/// Builds a plain interpreted closure with no contracts or runtime type annotations.
pub fn xae_make_clo(params: Val, body: Val, lenv: XaeLenv, genv: Vec<Val>, name: Val) -> XaeCallable {
    xae_make_clo_c(params, body, lenv, genv, name, None, None)
}

/// Wraps a builtin name in a zero-arg descriptor closure for uniform functionp/eq parity.
pub fn xae_make_builtin(bname: Symbol) -> XaeCallable {
    let desc = vec![sym("xae-builtin"), bname];
    (|| {
        desc
    })
}

/// Wraps a thunk closure and memoization id in a future descriptor closure.
pub fn xae_make_future_id(fid: i64, val: Val) -> XaeCallable {
    let desc = vec![xae_future_sentinel, val, fid];
    (|| {
        desc
    })
}

/// Wraps a restored or uncached thunk in a future descriptor closure with id -1.
pub fn xae_make_future(val: Val) -> XaeCallable {
    xae_make_future_id(-1, val)
}

/// Recognizes interpreted future objects without misclassifying ordinary closures.
pub fn xae_futurep(v: Val) -> bool {
    if al_truthy(functionp(v)) {
        {
            let desc = v();
            (vecp(desc) && ((desc.len() >= 2) && al_eq(al_at(desc, 0), xae_future_sentinel)))
        }
    } else {
        None
    }
}

/// genv = (vec bindings node peers crashed is-child structs stash env-id depth ctr chk fcache barrier try-depth nest-try)
/// Reads the global symbol-to-value binding map from evaluator state.
pub fn xae_genv_bindings(genv: Vec<Val>) -> XaeSymMap {
    al_at(genv, 0)
}

/// Reads the local distributed-actor node descriptor from evaluator state.
pub fn xae_genv_node(genv: Vec<Val>) -> Val {
    al_at(genv, 1)
}

/// Reads the map of connected remote actor peer nodes from evaluator state.
pub fn xae_genv_peers(genv: Vec<Val>) -> HashMap<Val, Val> {
    al_at(genv, 2)
}

/// Reads the set of child actor pids that reported internal crash tags.
pub fn xae_genv_crashed(genv: Vec<Val>) -> HashMap<Val, Val> {
    al_at(genv, 3)
}

/// Returns whether this evaluator instance runs inside a spawned child actor thread.
pub fn xae_genv_is_child(genv: Vec<Val>) -> bool {
    al_at(genv, 4)
}

/// Reads the struct/ADT descriptor and type-declaration registry from evaluator state.
pub fn xae_genv_structs(genv: Vec<Val>) -> XaeSymMap {
    al_at(genv, 5)
}

/// Reads the selective-receive mailbox stash of unmatched actor messages.
pub fn xae_genv_stash(genv: Vec<Val>) -> Vec<Val> {
    al_at(genv, 6)
}

/// Reads the unique environment identity used to detect cross-environment closure calls.
pub fn xae_genv_id(genv: Vec<Val>) -> Val {
    al_at(genv, 7)
}

/// Returns t iff genv is a sandboxed pure macro-expansion environment where effectful builtins are forbidden.
pub fn xae_genv_pure_p(genv: Vec<Val>) -> bool {
    let gid = xae_genv_id(genv);
    (pairp(gid) && al_eq(head(gid), sym("pure-env")))
}

/// Reads the current non-tail evaluation nesting depth for recursion-limit enforcement.
pub fn xae_genv_depth(genv: Vec<Val>) -> i64 {
    al_at(genv, 8)
}

/// Reads whether --check-contracts runtime contract checking is enabled.
pub fn xae_genv_ctr(genv: Vec<Val>) -> bool {
    al_at(genv, 9)
}

/// Reads the (depth . pending-return-types) frame used for O(1)-stack typed tail calls.
pub fn xae_genv_chk(genv: Vec<Val>) -> Val {
    al_at(genv, 10)
}

/// Reads the (next-id . results-map) future memoization cache from evaluator state.
pub fn xae_genv_fcache(genv: Vec<Val>) -> Val {
    al_at(genv, 11)
}

/// 12: task barrier flag (t while evaluating a pmap/pmap-vec/pfold/force/par-let task body outside any catch-return of that body)
pub fn xae_genv_barrier(genv: Vec<Val>) -> bool {
    al_at(genv, 12)
}

/// Reads the current xa-try nesting depth from evaluator state (0 outside xa-try).
pub fn xae_genv_try_depth(genv: Vec<Val>) -> i64 {
    al_at(genv, 13)
}

/// Reads the cached native xa-try nestability probe result (0 unchecked, 1 nestable, -1 not nestable).
pub fn xae_genv_nest_try(genv: Vec<Val>) -> i64 {
    al_at(genv, 14)
}

/// Reads the active with-arena nesting depth (capped at 64 for compiled-runtime parity).
pub fn xae_genv_arena_depth(genv: Vec<Val>) -> i64 {
    al_at(genv, 15)
}

/// Returns non-zero once any hot pure builtin has been globally redefined, disabling direct fast paths.
pub fn xae_genv_hot_redef(genv: Vec<Val>) -> i64 {
    al_at(genv, 16)
}

/// Returns updated evaluator state with a replaced global binding map.
pub fn xae_genv_with_bindings(genv: Vec<Val>, nb: XaeSymMap) -> Vec<Val> {
    map_put(genv, 0, nb)
}

/// Returns updated evaluator state with a replaced local distributed node descriptor.
pub fn xae_genv_with_node(genv: Vec<Val>, nn: Val) -> Vec<Val> {
    map_put(genv, 1, nn)
}

/// Returns updated evaluator state with a replaced remote actor peer table.
pub fn xae_genv_with_peers(genv: Vec<Val>, np: HashMap<Val, Val>) -> Vec<Val> {
    map_put(genv, 2, np)
}

/// Returns updated evaluator state with a replaced crashed-child pid set.
pub fn xae_genv_with_crashed(genv: Vec<Val>, nc: HashMap<Val, Val>) -> Vec<Val> {
    map_put(genv, 3, nc)
}

/// Returns updated evaluator state with a replaced struct/ADT metadata registry.
pub fn xae_genv_with_structs(genv: Vec<Val>, ns: XaeSymMap) -> Vec<Val> {
    map_put(genv, 5, ns)
}

/// Returns updated evaluator state with a replaced selective-receive message stash.
pub fn xae_genv_with_stash(genv: Vec<Val>, nst: Vec<Val>) -> Vec<Val> {
    map_put(genv, 6, nst)
}

/// Returns updated evaluator state with a replaced non-tail recursion depth counter.
pub fn xae_genv_with_depth(genv: Vec<Val>, nd: i64) -> Vec<Val> {
    map_put(genv, 8, nd)
}

/// Returns updated evaluator state with contract-checking mode toggled.
pub fn xae_genv_with_ctr(genv: Vec<Val>, nc: bool) -> Vec<Val> {
    map_put(genv, 9, nc)
}

/// Returns updated evaluator state with a replaced pending typed-return check frame.
pub fn xae_genv_with_chk(genv: Vec<Val>, nck: Val) -> Vec<Val> {
    map_put(genv, 10, nck)
}

/// Returns updated evaluator state with a replaced future memoization cache.
pub fn xae_genv_with_fcache(genv: Vec<Val>, nfc: Val) -> Vec<Val> {
    map_put(genv, 11, nfc)
}

/// Returns updated evaluator state with the parallel-task catch-return barrier flag updated.
pub fn xae_genv_with_barrier(genv: Vec<Val>, nb: bool) -> Vec<Val> {
    map_put(genv, 12, nb)
}

/// Returns updated evaluator state with a replaced xa-try nesting depth.
pub fn xae_genv_with_try_depth(genv: Vec<Val>, td: i64) -> Vec<Val> {
    map_put(genv, 13, td)
}

/// Returns updated evaluator state with a replaced native xa-try nestability cache flag.
pub fn xae_genv_with_nest_try(genv: Vec<Val>, nt: i64) -> Vec<Val> {
    map_put(genv, 14, nt)
}

/// Returns updated evaluator state with the active with-arena nesting depth updated.
pub fn xae_genv_with_arena_depth(genv: Vec<Val>, nad: i64) -> Vec<Val> {
    map_put(genv, 15, nad)
}

/// Searches lexical bindings by symbol identity. Two entries per turn reduce loop overhead on misses.
pub fn xae_lenv_find<K, V>(sym_2: K, lenv: Vec<(K, V)>) -> Val {
    if lenv.is_none() {
        None
    } else {
        let ent = head(lenv);
        let rest = tail(lenv);
        if al_eq(head(ent), sym_2) {
            ent
        } else if rest.is_none() {
            None
        } else {
            let next = head(rest);
            if al_eq(head(next), sym_2) {
                next
            } else {
                xae_lenv_find(sym_2, tail(rest))
            }
        }
    }
}

/// Private missing-binding marker keeps bound nil distinct from an absent global.
pub fn xae_unbound_sentinel() -> Val {
    None
}

/// Resolves lexical and global bindings before falling back to the unbound t/nil constants.
pub fn xae_env_lookup(sym_2: Symbol, lenv: XaeLenv, genv: Vec<Val>) -> Val {
    let ent = xae_lenv_find(sym_2, lenv);
    if al_truthy(ent) {
        tail(ent)
    } else {
        let v = al_map_get_or(xae_genv_bindings(genv), sym_2, xae_unbound_sentinel);
        if (!(al_eq(v, xae_unbound_sentinel))) {
            v
        } else if al_eq(sym_2, true) {
            true
        } else if al_eq(sym_2, sym("nil")) {
            None
        } else {
            xae_raise(concat("Unbound symbol: ", sym_2.to_string()))
        }
    }
}

/// Returns t iff sym is one of the hot pure builtins eligible for unshadowed direct dispatch in xae-eval-special-d.
pub fn xae_hot_bi_p(sym_2: Symbol) -> bool {
    let __xar_case_k = sym_2;
    if __xar_case_k == sym("=") || __xar_case_k == sym("-") || __xar_case_k == sym("+") || __xar_case_k == sym("*") || __xar_case_k == sym("<") || __xar_case_k == sym(">") || __xar_case_k == sym("<=") || __xar_case_k == sym(">=") || __xar_case_k == sym("cons") || __xar_case_k == sym("car") || __xar_case_k == sym("cdr") || __xar_case_k == sym("list") || __xar_case_k == sym("apply") || __xar_case_k == sym("funcall") || __xar_case_k == sym("null") || __xar_case_k == sym("not") || __xar_case_k == sym("eq") || __xar_case_k == sym("fx+") || __xar_case_k == sym("fx-") || __xar_case_k == sym("fx=") || __xar_case_k == sym("fx<") || __xar_case_k == sym("fx>") || __xar_case_k == sym("fx<=") || __xar_case_k == sym("fx>=") || __xar_case_k == sym("f64+") || __xar_case_k == sym("f64-") {
        true
    } else {
        None
    }
}

/// Inserts or overwrites a top-level symbol binding in the threaded global environment, invalidating hot-builtin fast paths if needed.
pub fn xae_env_define_global(sym_2: Symbol, val: Val, genv: Vec<Val>) -> Vec<Val> {
    let g1 = xae_genv_with_bindings(genv, map_put(xae_genv_bindings(genv), sym_2, val));
    if ((xae_genv_hot_redef(g1) == 0) && al_truthy(xae_hot_bi_p(sym_2))) {
        map_put(g1, 16, 1)
    } else {
        g1
    }
}

/// Tests whether every element of a proper list satisfies a predicate (tail-recursive).
pub fn xae_list_all_p<A>(pred: XaePred<A>, xs: Vec<A>) -> bool {
    if xs.is_none() {
        true
    } else if al_truthy(pred(head(xs))) {
        xae_list_all_p(pred, tail(xs))
    } else {
        None
    }
}

/// Tests whether any element of a proper list satisfies a predicate (tail-recursive).
pub fn xae_list_any_p<A>(pred: XaePred<A>, xs: Vec<A>) -> bool {
    if xs.is_none() {
        None
    } else if al_truthy(pred(head(xs))) {
        true
    } else {
        xae_list_any_p(pred, tail(xs))
    }
}

/// Maps a function over a proper list using an accumulator (tail-recursive).
pub fn xae_list_map_acc<A, B>(f: impl Fn(A) -> B, xs: Vec<A>, acc: Vec<B>) -> Vec<B> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xae_list_map_acc(f, tail(xs), cons(f(head(xs)), acc))
    }
}

/// Counts elements of a proper list tail-recursively, returning -1 on improper/dotted tails.
pub fn xae_proper_list_len_loop(xs: Val, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xae_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    } else {
        -1
    }
}

/// Verifies a value is a proper list and returns its length, raising a formatted error otherwise.
pub fn xae_check_proper_list(xs: Val, who: String) -> i64 {
    let n = xae_proper_list_len_loop(xs, 0);
    if (n < 0) {
        xae_raise(concat(who, ": expected proper list, got ", xae_format_sexp(xs)))
    } else {
        n
    }
}

/// Maps a runtime value to the compiler-parity type name used in error diagnostics.
pub fn xae_type_name(v: Val) -> String {
    if v.is_none() {
        "nil"
    } else if numberp(v) {
        "integer"
    } else if pairp(v) {
        "pair"
    } else if stringp(v) {
        "string"
    } else if symbolp(v) {
        "symbol"
    } else if al_truthy(xae_futurep(v)) {
        "object"
    } else if al_truthy(functionp(v)) {
        "function"
    } else if f64p(v) {
        "f64"
    } else if vecp(v) {
        "vec"
    } else if mapp(v) {
        "map"
    } else if al_truthy(slicep(v)) {
        "slice"
    } else if al_truthy(pidp(v)) {
        "pid"
    } else if i64_vecp(v) {
        "i64-vec"
    } else if f64_vecp(v) {
        "f64-vec"
    } else if f32_vecp(v) {
        "f32-vec"
    } else if i32_vecp(v) {
        "i32-vec"
    } else if u8_vecp(v) {
        "u8-vec"
    } else {
        "object"
    }
}

/// Normalizes anonymous lambda/future/empty names to "function" for arity mismatch messages.
pub fn xae_arity_display_name(fn_name: Val) -> String {
    if (fn_name.is_none() || (fn_name == "") || (fn_name == "<lambda>") || (fn_name == "<future>")) {
        "function"
    } else {
        fn_name
    }
}

/// Raises an exact-arity mismatch error matching the compiled runtime's diagnostic format.
pub fn xae_raise_arity(fn_name: Val, expected: i64, got: i64) -> Val {
    xae_raise(concat("Arity mismatch: ", xae_arity_display_name(fn_name), " expects ", expected.to_string(), (if (expected == 1) { " argument, got " } else { " arguments, got " }), got.to_string()))
}

/// Raises a minimum-arity mismatch error for variadic callables like funcall and apply.
pub fn xae_raise_arity_min(fn_name: Val, min_n: i64, got: i64) -> Val {
    xae_raise(concat("Arity mismatch: ", xae_arity_display_name(fn_name), " expects at least ", min_n.to_string(), (if (min_n == 1) { " argument, got " } else { " arguments, got " }), got.to_string()))
}

/// Tests whether a list has strictly more than a threshold number of pairs without scanning the full tail.
pub fn xae_len_gt_p(xs: Val, lim: i64) -> bool {
    if (lim <= 0) {
        pairp(xs)
    } else if pairp(xs) {
        xae_len_gt_p(tail(xs), al_wrap((lim - 1)))
    } else {
        None
    }
}

/// Enforces zero-argument arity for nullary builtins.
pub fn xae_arity0(args: Val, name: Val) -> Val {
    if args.is_none() {
        None
    } else {
        xae_raise_arity("function", 0, xae_proper_list_len_loop(args, 0))
    }
}

/// Enforces unary arity and extracts the single argument for 1-arg builtins.
pub fn xae_arity1(args: Val, name: Val) -> Val {
    if (pairp(args) && tail(args).is_none()) {
        head(args)
    } else {
        xae_raise_arity("function", 1, xae_proper_list_len_loop(args, 0))
    }
}

/// Enforces binary arity for 2-arg builtins.
pub fn xae_arity2(args: Val, name: Val) -> Val {
    if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
        args
    } else {
        xae_raise_arity("function", 2, xae_proper_list_len_loop(args, 0))
    }
}

/// Enforces ternary arity for 3-arg builtins.
pub fn xae_arity3(args: Val, name: Val) -> Val {
    if (pairp(args) &&
        pairp(tail(args)) &&
        pairp(tail(tail(args))) &&
        tail(tail(tail(args))).is_none()) {
        args
    } else {
        xae_raise_arity("function", 3, xae_proper_list_len_loop(args, 0))
    }
}

/// Enforces 4-argument arity for 4-arg builtins.
pub fn xae_arity4(args: Val, name: Val) -> Val {
    if (pairp(args) &&
        pairp(tail(args)) &&
        pairp(tail(tail(args))) &&
        pairp(tail(tail(tail(args)))) &&
        tail(tail(tail(tail(args)))).is_none()) {
        args
    } else {
        xae_raise_arity("function", 4, xae_proper_list_len_loop(args, 0))
    }
}

/// Validates that a builtin argument is an integer (fixnum or BigInt).
pub fn xae_expect_int(v: Val, name: Val) -> Val {
    if numberp(v) {
        v
    } else {
        xae_raise("Expected integer")
    }
}

/// Validates that an index argument is a 61-bit fixnum, rejecting BigInt indices for AOT parity.
pub fn xae_expect_idx(v: Val, name: Val) -> Val {
    if (numberp(v) && al_truthy(xae_fix61p(v))) {
        v
    } else {
        xae_raise("Expected integer")
    }
}

/// Validates that a value is an integer within signed 64-bit raw i64 range, raising overflow or type error.
pub fn xae_expect_i64(v: Val, name: Val) -> Val {
    if al_truthy(xae_fix64p(v)) {
        v
    } else if numberp(v) {
        xae_raise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)")
    } else {
        xae_raise(concat("Type error: expected i64, got ", xae_type_name(v)))
    }
}

/// Validates that a builtin argument is a string.
pub fn xae_expect_str(v: Val, name: Val) -> Val {
    if stringp(v) {
        v
    } else {
        xae_raise("Expected string")
    }
}

/// Validates that an argument is a vector, matching compiled runtime error messages per caller builtin.
pub fn xae_expect_vec(v: Val, name: Val) -> Val {
    if vecp(v) {
        v
    } else if ((name == "vec-ref") || (name == "vec-set")) {
        xae_raise(concat(name, " expects vec, got ", xae_type_name(v)))
    } else if (name == "vec-len") {
        xae_raise("Index out of bounds")
    } else if (name == "pmap-vec") {
        xae_raise("Runtime type error")
    } else {
        xae_raise("Expected vector")
    }
}

/// Validates that a builtin argument is a map.
pub fn xae_expect_map(v: Val, name: Val) -> Val {
    if mapp(v) {
        v
    } else {
        xae_raise("Expected map")
    }
}

/// Validates that a builtin argument is an actor pid.
pub fn xae_expect_pid(v: Val, name: Val) -> Val {
    if al_truthy(pidp(v)) {
        v
    } else {
        xae_raise("Expected pid")
    }
}

/// Validates that a builtin argument is a byte slice.
pub fn xae_expect_slice(v: Val, name: Val) -> Val {
    if al_truthy(slicep(v)) {
        v
    } else {
        xae_raise("Expected slice")
    }
}

/// Validates that an argument is numeric (f64 or integer) with caller-specific type error parity.
pub fn xae_expect_f64num(v: Val, name: Val) -> Val {
    if (f64p(v) || numberp(v)) {
        v
    } else if ((name == "f64-vec-from-list") || (name == "f64-vec-set")) {
        xae_raise(concat("expected an f64 value, got ", xae_type_name(v)))
    } else {
        xae_raise("Expected integer")
    }
}

/// Validates that a proper list contains only strings.
pub fn xae_check_str_list(xs: Val, who: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xae_expect_str(head(xs), who);
        xae_check_str_list(tail(xs), who)
    } else {
        xae_raise(concat(who, " expects proper list of strings"))
    }
}

/// Validates string elements for >1030-arg string-append calls with compiler-parity diagnostics.
pub fn xae_check_str_list_long(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if stringp(head(xs)) {
            xae_check_str_list_long(tail(xs))
        } else {
            xae_raise(concat("string-append expects strings, got ", xae_type_name(head(xs))))
        }
    } else {
        xae_raise("Expected string")
    }
}

/// Validates that a proper list contains only symbols (used by export and macro forms).
pub fn xae_check_sym_list(xs: Val, who: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if symbolp(head(xs)) {
            xae_check_sym_list(tail(xs), who)
        } else {
            xae_raise(concat(who, " expects symbol, got ", xae_format_sexp(head(xs))))
        }
    } else {
        xae_raise(concat(who, " expects proper list of symbols"))
    }
}

/// Maps escapable ASCII control/quote/backslash byte codes to their Lisp string-literal escapes.
pub fn xae_esc_char(cc: i64, ch: String) -> String {
    match cc {
        92 => {
            "\\\\"
        }
        34 => {
            "\\\""
        }
        10 => {
            "\\n"
        }
        9 => {
            "\\t"
        }
        13 => {
            "\\r"
        }
        _ => {
            ch
        }
    }
}

/// Tail-recursively scans string bytes and wraps the escaped text in double quotes.
pub fn xae_esc_loop(s: String, idx: i64, lim: i64, acc: XaeStrList) -> String {
    if (idx >= lim) {
        bytes_concat(reverse(cons("\"", acc)))
    } else {
        let cc = al_at(s, idx);
        let rep = if ((cc == 92) || (cc == 34) || (cc == 10) || (cc == 9) || (cc == 13)) {
            xae_esc_char(cc, "")
        } else {
            string_ref(s, idx)
        };
        xae_esc_loop(s, al_wrap((idx + 1)), lim, cons(rep, acc))
    }
}

/// Formats a string as a double-quoted Lisp literal with standard backslash escapes.
pub fn xae_escape_str(s: String) -> String {
    xae_esc_loop(s, 0, s.len(), vec!["\""])
}

/// Recognizes 2-element (quote x) lists so the formatter prints them using shorthand 'x syntax.
pub fn xae_is_quote_form(v: Val) -> bool {
    (pairp(v) && (al_eq(head(v), sym("quote")) && (pairp(tail(v)) && tail(tail(v)).is_none())))
}

/// Splits a pair chain into reversed proper elements and its final tail (nil or dotted cdr).
pub fn xae_collect_list(cur: Val, acc: Vec<Val>) -> (Vec<Val>, Val) {
    if pairp(cur) {
        xae_collect_list(tail(cur), cons(head(cur), acc))
    } else {
        cons(acc, cur)
    }
}

/// Pushes reversed list elements separated by spaces onto the iterative formatter work stack.
pub fn xae_push_rev_elems(relems: Vec<Val>, stk: XaeTaggedList) -> XaeTaggedList {
    if relems.is_none() {
        stk
    } else {
        let s1 = cons(cons(1, head(relems)), stk);
        let nxt = tail(relems);
        if nxt.is_none() {
            s1
        } else {
            xae_push_rev_elems(nxt, cons(cons(0, " "), s1))
        }
    }
}

/// Pushes vector elements in index order separated by spaces onto the iterative formatter stack.
pub fn xae_push_vec_elems(v: Vec<Val>, idx: i64, stk: XaeTaggedList) -> XaeTaggedList {
    if (idx < 0) {
        stk
    } else {
        let s1 = cons(cons(1, al_at(v, idx)), stk);
        if (idx == 0) {
            s1
        } else {
            xae_push_vec_elems(v, al_wrap((idx - 1)), cons(cons(0, " "), s1))
        }
    }
}

/// Stack-driven iterative S-expression serializer matching native format-sexp plus #<fn>/#<future>.
pub fn xae_fmt_loop(stk: XaeTaggedList, out: XaeStrList) -> String {
    if stk.is_none() {
        bytes_concat(reverse(out))
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let tag = head(top);
        let item = tail(top);
        if (tag == 0) {
            xae_fmt_loop(rem, cons(item, out))
        } else if item.is_none() {
            xae_fmt_loop(rem, cons("nil", out))
        } else if symbolp(item) {
            xae_fmt_loop(rem, cons(xa_std_sym_repr(item.to_string()), out))
        } else if numberp(item) {
            xae_fmt_loop(rem, cons(item.to_string(), out))
        } else if stringp(item) {
            xae_fmt_loop(rem, cons(xae_escape_str(item), out))
        } else if vecp(item) {
            let n = item.len();
            let s1 = cons(cons(0, ")"), rem);
            let s2 = xae_push_vec_elems(item, al_wrap((n - 1)), s1);
            xae_fmt_loop(s2, cons("#(", out))
        } else if mapp(item) {
            xae_fmt_loop(rem, cons(concat("#<map:", item.len().to_string(), ">"), out))
        } else if al_truthy(pidp(item)) {
            xae_fmt_loop(rem, cons(format_sexp(item), out))
        } else if f64p(item) {
            xae_fmt_loop(rem, cons(item.to_string(), out))
        } else if (i64_vecp(item) || f64_vecp(item) || f32_vecp(item) || i32_vecp(item) || u8_vecp(item)) {
            xae_fmt_loop(rem, cons(format_sexp(item), out))
        } else if al_truthy(slicep(item)) {
            xae_fmt_loop(rem, cons(xae_escape_str(item.to_string()), out))
        } else if al_truthy(functionp(item)) {
            xae_fmt_loop(rem, cons((if al_truthy(xae_futurep(item)) { "#<future>" } else { "#<fn>" }), out))
        } else if pairp(item) {
            if al_truthy(xae_is_quote_form(item)) {
                xae_fmt_loop(cons(cons(1, head(tail(item))), rem), cons("'", out))
            } else {
                let col = xae_collect_list(item, None);
                let relems = head(col);
                let tail_2 = tail(col);
                let s1 = cons(cons(0, ")"), rem);
                let s2 = (if tail_2.is_none() { s1 } else { cons(cons(0, " . "), cons(cons(1, tail_2), s1)) });
                let s3 = xae_push_rev_elems(relems, s2);
                xae_fmt_loop(s3, cons("(", out))
            }
        } else {
            xae_fmt_loop(rem, cons("#<obj>", out))
        }
    }
}

/// Formats any Alien runtime value into its canonical S-expression string representation.
pub fn xae_format_sexp(val: Val) -> String {
    xae_fmt_loop(vec![cons(1, val)], None)
}

/// Tail-recursively builds an indentation string using 8-space chunks to minimize consing.
pub fn xae_spaces_loop(n: i64, acc: XaeStrList) -> String {
    if (n <= 0) {
        bytes_concat(acc)
    } else if (n >= 8) {
        xae_spaces_loop(al_wrap((n - 8)), cons("        ", acc))
    } else {
        xae_spaces_loop(al_wrap((n - 1)), cons(" ", acc))
    }
}

/// Returns a string of n ASCII spaces for pretty-printer indentation.
pub fn xae_spaces(n: i64) -> String {
    xae_spaces_loop(n, None)
}

/// Formats a list of values with xae-format-sexp joined by a fixed separator string.
pub fn xae_fmt_list_sep(xs: Vec<Val>, sep: String, acc: XaeStrList) -> String {
    if xs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = xae_format_sexp(head(xs));
        let nxt = tail(xs);
        if nxt.is_none() {
            bytes_concat(reverse(cons(s, acc)))
        } else {
            xae_fmt_list_sep(nxt, sep, cons(sep, cons(s, acc)))
        }
    }
}

/// Formats each sub-form with xae-format-pretty prefixed by a newline-plus-indent pad.
pub fn xae_fmt_pretty_items(xs: Vec<Val>, ind: i64, pad: String, acc: XaeStrList) -> String {
    if xs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = concat(pad, xae_format_pretty(head(xs), ind));
        xae_fmt_pretty_items(tail(xs), ind, pad, cons(s, acc))
    }
}

/// 88-column pretty printer for def/let/par-let/if/progn forms matching native format-program.
pub fn xae_format_pretty(val: Val, ind: i64) -> String {
    if (pairp(val) &&
        (al_eq(head(val), sym("defun")) ||
            al_eq(head(val), sym("defun-local")) ||
            al_eq(head(val), sym("def")) ||
            al_eq(head(val), sym("def-")))) {
        let n = xae_proper_list_len_loop(val, 0);
        if (n >= 4) {
            let kw = head(val).to_string();
            let nm = xae_format_sexp(nth(1, val));
            let ps = nth(2, val);
            let pstr = xae_format_sexp(ps);
            let body = tail(tail(tail(val)));
            let hdr = concat("(", kw, " ", nm, " ", pstr);
            let flat = concat(hdr, " ", xae_fmt_list_sep(body, " ", None), ")");
            if (al_wrap((flat.len() + ind)) <= 88) {
                flat
            } else {
                let nind = al_wrap((ind + 2));
                let pad = concat("\n", xae_spaces(nind));
                concat(hdr, xae_fmt_pretty_items(body, nind, pad, None), ")")
            }
        } else {
            xae_format_sexp(val)
        }
    } else {
        let flat = xae_format_sexp(val);
        if ((al_wrap((flat.len() + ind)) <= 88) || (!pairp(val))) {
            flat
        } else {
            let n = xae_proper_list_len_loop(val, 0);
            if (n < 0) {
                flat
            } else {
                let hd = head(val);
                let nind = al_wrap((ind + 2));
                let pad = concat("\n", xae_spaces(nind));
                if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) && (n >= 3) && pairp(nth(1, val))) {
                    let kw = hd.to_string();
                    let bnds = nth(1, val);
                    let bindind = al_wrap((ind + (if al_eq(hd, sym("let")) { 6 } else { 10 })));
                    let bpad = concat("\n", xae_spaces(bindind));
                    let first_b = xae_format_pretty(head(bnds), bindind);
                    let rest_b = xae_fmt_pretty_items(tail(bnds), bindind, bpad, None);
                    let body = tail(tail(val));
                    concat("(", kw, " (", first_b, rest_b, ")", xae_fmt_pretty_items(body, nind, pad, None), ")")
                } else if (al_eq(hd, sym("if")) && ((n == 3) || (n == 4))) {
                    let tst = xae_format_pretty(nth(1, val), al_wrap((ind + 4)));
                    let thn = xae_format_pretty(nth(2, val), nind);
                    if (n == 4) {
                        concat("(if ", tst, pad, thn, pad, xae_format_pretty(nth(3, val), nind), ")")
                    } else {
                        concat("(if ", tst, pad, thn, ")")
                    }
                } else if (al_eq(hd, sym("progn")) && (n >= 2)) {
                    concat("(progn", xae_fmt_pretty_items(tail(val), nind, pad, None), ")")
                } else {
                    flat
                }
            }
        }
    }
}

/// Formats top-level forms separated by blank lines with a single trailing newline.
pub fn xae_format_program_loop(forms: Vec<Val>, acc: XaeStrList) -> String {
    if forms.is_none() {
        bytes_concat(reverse(cons("\n", acc)))
    } else {
        let s = xae_format_pretty(head(forms), 0);
        let nxt = tail(forms);
        if nxt.is_none() {
            xae_format_program_loop(nxt, cons(s, acc))
        } else {
            xae_format_program_loop(nxt, cons("\n\n", cons(s, acc)))
        }
    }
}

/// Validates a proper list of forms and pretty-prints them as a complete Alien source file.
pub fn xae_format_program(forms: Val) -> String {
    xae_check_proper_list(forms, "format-program");
    if forms.is_none() {
        ""
    } else {
        xae_format_program_loop(forms, None)
    }
}

/// Tests whether an ASCII byte code is S-expression whitespace (space, tab, LF, CR).
pub fn xae_is_ws(cc: i64) -> bool {
    ((cc == 32) || ((cc == 9) || ((cc == 10) || (cc == 13))))
}

/// Tests whether an ASCII byte code terminates an unquoted atom token.
pub fn xae_is_delim(cc: i64) -> bool {
    al_or(
        xae_is_ws(cc),
        || (
            (cc == 40) ||
            ((cc == 41) || ((cc == 59) || ((cc == 34) || ((cc == 39) || ((cc == 44) || (cc == 96))))))
        )
    )
}

/// Advances the scanner index past a semicolon line comment up to the terminating newline or EOF.
pub fn xae_skip_comment(s: String, idx: i64, n: i64) -> i64 {
    if (idx >= n) {
        idx
    } else if (al_at(s, idx) == 10) {
        idx
    } else {
        xae_skip_comment(s, al_wrap((idx + 1)), n)
    }
}

/// Advances the scanner index across an unquoted symbol or numeric atom until the next delimiter.
pub fn xae_scan_atom(s: String, idx: i64, n: i64) -> i64 {
    if (idx >= n) {
        idx
    } else if al_truthy(xae_is_delim(al_at(s, idx))) {
        idx
    } else {
        xae_scan_atom(s, al_wrap((idx + 1)), n)
    }
}

/// Translates backslash escape characters inside string and |symbol| literals.
pub fn xae_unesc_char(cc: i64, ch: String) -> String {
    match cc {
        110 => {
            "\n"
        }
        116 => {
            "\t"
        }
        114 => {
            "\r"
        }
        34 => {
            "\""
        }
        92 => {
            "\\"
        }
        _ => {
            ch
        }
    }
}

/// Scans a quoted string or |...| escaped symbol until its matching terminator, raising on EOF.
pub fn xae_scan_str(s: String, idx: i64, n: i64, seg_start: i64, acc: XaeStrList, term: i64) -> (i64, String) {
    if (idx >= n) {
        xae_raise((if (term == 34) { "Unterminated string literal" } else { "Unterminated |symbol|" }))
    } else {
        let cc = al_at(s, idx);
        if (cc == term) {
            let acc2 = if (idx > seg_start) {
                cons((&s[seg_start..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            cons(al_wrap((idx + 1)), bytes_concat(reverse(acc2)))
        } else if ((cc == 92) && (al_wrap((idx + 1)) < n)) {
            let acc2 = if (idx > seg_start) {
                cons((&s[seg_start..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            let ncc = al_at(s, al_wrap((idx + 1)));
            let rep = if ((ncc == 110) || (ncc == 116) || (ncc == 114) || (ncc == 34) || (ncc == 92)) {
                xae_unesc_char(ncc, "")
            } else {
                string_ref(s, al_wrap((idx + 1)))
            };
            xae_scan_str(s, al_wrap((idx + 2)), n, al_wrap((idx + 2)), cons(rep, acc2), term)
        } else {
            xae_scan_str(s, al_wrap((idx + 1)), n, seg_start, acc, term)
        }
    }
}

/// Token kinds: 1=LPAREN, 2=RPAREN, 3=QUOTE, 4=STR, 5=ATOM, 6=HASH_LPAREN, 7=QUASIQUOTE, 8=UNQUOTE, 9=UNQUOTE_SPLICING, 10=|SYMBOL|
/// Lexes Alien source text into tagged tokens covering parens, #(...), quotes, strings, |syms|, and atoms.
pub fn xae_tok_loop(s: String, idx: i64, n: i64, acc: XaeTaggedList) -> XaeTaggedList {
    if (idx >= n) {
        reverse(acc)
    } else {
        let cc = al_at(s, idx);
        if al_truthy(xae_is_ws(cc)) {
            xae_tok_loop(s, al_wrap((idx + 1)), n, acc)
        } else if (cc == 59) {
            xae_tok_loop(s, xae_skip_comment(s, al_wrap((idx + 1)), n), n, acc)
        } else if ((cc == 35) && (al_wrap((idx + 1)) < n) && (al_at(s, al_wrap((idx + 1))) == 40)) {
            xae_tok_loop(s, al_wrap((idx + 2)), n, cons(cons(6, None), acc))
        } else if (cc == 40) {
            xae_tok_loop(s, al_wrap((idx + 1)), n, cons(cons(1, None), acc))
        } else if (cc == 41) {
            xae_tok_loop(s, al_wrap((idx + 1)), n, cons(cons(2, None), acc))
        } else if (cc == 39) {
            xae_tok_loop(s, al_wrap((idx + 1)), n, cons(cons(3, None), acc))
        } else if (cc == 96) {
            xae_tok_loop(s, al_wrap((idx + 1)), n, cons(cons(7, None), acc))
        } else if (cc == 44) {
            if ((al_wrap((idx + 1)) < n) && (al_at(s, al_wrap((idx + 1))) == 64)) {
                xae_tok_loop(s, al_wrap((idx + 2)), n, cons(cons(9, None), acc))
            } else {
                xae_tok_loop(s, al_wrap((idx + 1)), n, cons(cons(8, None), acc))
            }
        } else if (cc == 34) {
            let res = xae_scan_str(s, al_wrap((idx + 1)), n, al_wrap((idx + 1)), None, 34);
            xae_tok_loop(s, head(res), n, cons(cons(4, tail(res)), acc))
        } else if (cc == 124) {
            let res = xae_scan_str(s, al_wrap((idx + 1)), n, al_wrap((idx + 1)), None, 124);
            xae_tok_loop(s, head(res), n, cons(cons(10, tail(res)), acc))
        } else {
            let end = xae_scan_atom(s, idx, n);
            xae_tok_loop(s, end, n, cons(cons(5, (&s[idx..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), acc))
        }
    }
}

/// Checks whether every byte in a string slice is an ASCII decimal digit.
pub fn xae_all_digits(s: String, idx: i64, n: i64) -> bool {
    if (idx >= n) {
        true
    } else {
        let cc = al_at(s, idx);
        if ((cc < 48) || (cc > 57)) {
            None
        } else {
            xae_all_digits(s, al_wrap((idx + 1)), n)
        }
    }
}

/// Recognizes optional-minus decimal integer literals for exact Fixnum/BigInt parsing.
pub fn xae_is_int_str(s: String) -> bool {
    let n = s.len();
    if (n == 0) {
        None
    } else {
        let c0 = al_at(s, 0);
        if ((c0 == 45) && (n > 1)) {
            xae_all_digits(s, 1, n)
        } else {
            xae_all_digits(s, 0, n)
        }
    }
}

/// f64 literal token: [+-]? D+ ( "." D+ )? ( [eE] [+-]? D+ )? with a fraction or an exponent (1.5 -0.5 1e5 1.0e+22);
/// "1." ".5" "1e" "e5" "1.2.3" "0x1f" "a.b" stay symbols. Same grammar as the runtime reader / xa-std-fl-lit-p.
/// Advances past a run of ASCII decimal digits while matching the f64 literal grammar.
pub fn xae_fl_digits(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        i
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xae_fl_digits(s, (i + 1), n)
        } else {
            i
        }
    }
}

/// Parses an optional [eE][+-]?D+ float exponent suffix, returning -1 if the exponent has no digits.
pub fn xae_fl_exp_end(s: String, i: i64, n: i64) -> i64 {
    if ((i < n) && ((al_at(s, i) == 101) || (al_at(s, i) == 69))) {
        let j = if (((i + 1) < n) && ((al_at(s, (i + 1)) == 45) || (al_at(s, (i + 1)) == 43))) {
            (i + 2)
        } else {
            (i + 1)
        };
        let k = xae_fl_digits(s, j, n);
        if (k == j) {
            -1
        } else {
            k
        }
    } else {
        i
    }
}

/// Validates the runtime f64 literal grammar so invalid forms like 1. or .5 remain symbols.
pub fn xae_fl_lit_p(s: String) -> bool {
    let n = s.len();
    let c0 = (if (n > 0) { al_at(s, 0) } else { 0 });
    let i1 = (if ((c0 == 45) || (c0 == 43)) { 1 } else { 0 });
    let e1 = xae_fl_digits(s, i1, n);
    if (e1 == i1) {
        None
    } else {
        let dot = ((e1 < n) && (al_at(s, e1) == 46));
        let e2 = (if al_truthy(dot) { xae_fl_digits(s, (e1 + 1), n) } else { e1 });
        if (al_truthy(dot) && (e2 == (e1 + 1))) {
            None
        } else {
            let e3 = xae_fl_exp_end(s, e2, n);
            (if (e3 == n) { (if al_truthy(dot) { dot } else { (e3 > e2) }) } else { None })
        }
    }
}

/// Converts a bare atom token into nil, t, Fixnum/BigInt, f64, dotted-pair sentinel, or symbol.
pub fn xae_parse_atom(s: String) -> Val {
    let low = string_downcase(s);
    if (low == "nil") {
        None
    } else if (low == "t") {
        true
    } else if al_truthy(xae_is_int_str(s)) {
        (s as i64)
    } else if al_truthy(xae_fl_lit_p(s)) {
        f64(s)
    } else if (s == ".") {
        xae_dot_marker()
    } else {
        string_to_symbol(s)
    }
}

/// Applies stacked prefix reader macros (', `, ,, ,@) around a parsed datum from innermost outward.
pub fn xae_wrap_quotes(val: Val, qs: Vec<i64>) -> Val {
    if qs.is_none() {
        val
    } else {
        let q = head(qs);
        if (q == 7) {
            xae_wrap_quotes(vec![sym("quasiquote"), val], tail(qs))
        } else if (q == 8) {
            xae_wrap_quotes(vec![sym("unquote"), val], tail(qs))
        } else if (q == 9) {
            xae_wrap_quotes(vec![sym("unquote-splicing"), val], tail(qs))
        } else {
            xae_wrap_quotes(vec![sym("quote"), val], tail(qs))
        }
    }
}

/// A bare unescaped "." token is the dotted-pair marker (an f64 NaN: no token can produce one); the quoted tokens |.| and
/// (quote .) are ordinary symbols. A marker that is not the penultimate item of a list turns back into the symbol '.
pub fn xae_dot_marker() -> f64 {
    (f64(0) / f64(0))
}

/// Detects the NaN dotted-pair sentinel produced exclusively by an unescaped bare "." token.
pub fn xae_dot_p(x: Val) -> bool {
    (f64p(x) && (!(x == x)))
}

/// Converts a non-structural dotted-pair sentinel back into the ordinary symbol '.
pub fn xae_undot(x: Val) -> Val {
    if al_truthy(xae_dot_p(x)) {
        sym(".")
    } else {
        x
    }
}

/// Reverses accumulated frame elements while restoring any non-structural dot sentinels to symbols.
pub fn xae_fix_dots(ritems: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if ritems.is_none() {
        acc
    } else {
        xae_fix_dots(tail(ritems), cons(xae_undot(head(ritems)), acc))
    }
}

/// Reverses elements before a penultimate dot onto the dotted tail cdr.
pub fn xae_build_dotted_rev(ritems: Vec<Val>, acc: Val) -> Val {
    if ritems.is_none() {
        acc
    } else {
        xae_build_dotted_rev(tail(ritems), cons(xae_undot(head(ritems)), acc))
    }
}

/// Checks whether a reversed frame ends with the valid dotted-pair pattern (a ... . b).
pub fn xae_has_dot_penult(ritems: Vec<Val>) -> bool {
    if pairp(ritems) {
        if pairp(tail(ritems)) {
            (if pairp(tail(tail(ritems))) { xae_dot_p(head(tail(ritems))) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Finalizes a closed list or #(...) vector frame, rejecting dotted pairs inside vector literals.
pub fn xae_close_frame(fkind: i64, ritems: Vec<Val>) -> Val {
    if (fkind == 2) {
        if al_truthy(xae_has_dot_penult(ritems)) {
            xae_raise("Dotted pair syntax not allowed inside vector literal")
        } else {
            apply(vec, xae_fix_dots(ritems, None))
        }
    } else if al_truthy(xae_has_dot_penult(ritems)) {
        xae_build_dotted_rev(tail(tail(ritems)), xae_undot(head(ritems)))
    } else {
        xae_fix_dots(ritems, None)
    }
}

/// Wraps a completed datum in any pending prefix quotes and appends it to the active parser frame.
pub fn xae_parse_attach(val: Val, stk: Vec<Vec<Val>>, kstk: Vec<i64>, qstk: Vec<Vec<i64>>, toks: XaeTaggedList) -> Vec<Val> {
    let qs = head(qstk);
    let w = xae_wrap_quotes((if (!qs.is_none()) { xae_undot(val) } else { val }), qs);
    let nstk = cons(cons(w, head(stk)), tail(stk));
    let nqstk = cons(None, tail(qstk));
    xae_parse_loop(toks, nstk, kstk, nqstk)
}

/// kstk kinds: 0=TOP, 1=LIST, 2=VEC
/// Iterative shift-reduce S-expression parser enforcing balanced frames, quotes, and dotted-pair rules.
pub fn xae_parse_loop(toks: XaeTaggedList, stk: Vec<Vec<Val>>, kstk: Vec<i64>, qstk: Vec<Vec<i64>>) -> Vec<Val> {
    if toks.is_none() {
        if (pairp(tail(stk)) || (!head(qstk).is_none())) {
            xae_raise("Unclosed '(' or '#(' or dangling quote")
        } else {
            xae_fix_dots(head(stk), None)
        }
    } else {
        let tok = head(toks);
        let rem = tail(toks);
        let kind = head(tok);
        let val = tail(tok);
        match kind {
            3 => {
                xae_parse_loop(rem, stk, kstk, cons(cons(3, head(qstk)), tail(qstk)))
            }
            7 => {
                xae_parse_loop(rem, stk, kstk, cons(cons(7, head(qstk)), tail(qstk)))
            }
            8 => {
                xae_parse_loop(rem, stk, kstk, cons(cons(8, head(qstk)), tail(qstk)))
            }
            9 => {
                xae_parse_loop(rem, stk, kstk, cons(cons(9, head(qstk)), tail(qstk)))
            }
            1 => {
                xae_parse_loop(rem, cons(None, stk), cons(1, kstk), cons(None, qstk))
            }
            6 => {
                xae_parse_loop(rem, cons(None, stk), cons(2, kstk), cons(None, qstk))
            }
            2 => {
                if tail(stk).is_none() {
                    xae_raise("Unexpected ')'")
                } else if (!head(qstk).is_none()) {
                    xae_raise("Dangling quote before ')'")
                } else {
                    let closed = xae_close_frame(head(kstk), head(stk));
                    xae_parse_attach(closed, tail(stk), tail(kstk), tail(qstk), rem)
                }
            }
            4 => {
                xae_parse_attach(val, stk, kstk, qstk, rem)
            }
            10 => {
                xae_parse_attach(string_to_symbol(val), stk, kstk, qstk, rem)
            }
            _ => {
                xae_parse_attach(xae_parse_atom(val), stk, kstk, qstk, rem)
            }
        }
    }
}

/// The compiler merges identical string / BigInt literals into one constant, so
/// (eq "ab" "ab") is t in compiled code: intern literals per source text.
pub fn xae_intern_toks(toks: XaeTaggedList, m: HashMap<Val, Val>, acc: XaeTaggedList) -> XaeTaggedList {
    if toks.is_none() {
        reverse(acc)
    } else {
        let tok = head(toks);
        let kind = head(tok);
        let val = tail(tok);
        if (kind == 4) {
            let hit = m.get(val);
            if hit.is_none() {
                xae_intern_toks(tail(toks), map_put(m, val, vec![val]), cons(tok, acc))
            } else {
                xae_intern_toks(tail(toks), m, cons(cons(4, head(hit)), acc))
            }
        } else if ((kind == 5) && (val.len() >= 19) && al_truthy(xae_is_int_str(val))) {
            let n = (val as i64);
            let key = vec![sym("big"), val];
            let hit = m.get(key);
            if hit.is_none() {
                xae_intern_toks(tail(toks), map_put(m, key, vec![n]), cons(cons(4, n), acc))
            } else {
                xae_intern_toks(tail(toks), m, cons(cons(4, head(hit)), acc))
            }
        } else {
            xae_intern_toks(tail(toks), m, cons(tok, acc))
        }
    }
}

/// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
pub fn xae_skip_shebang(s: String, n: i64) -> i64 {
    if ((n >= 2) && (al_at(s, 0) == 35) && (al_at(s, 1) == 33)) {
        let nl = xae_skip_comment(s, 2, n);
        if (nl < n) {
            al_wrap((nl + 1))
        } else {
            n
        }
    } else {
        0
    }
}

/// Tokenizes, interns string/BigInt literals for eq parity, and parses Alien source into a form list.
pub fn xae_parse_lisp(src: String) -> Vec<Val> {
    let n = src.len();
    let start = xae_skip_shebang(src, n);
    let toks = xae_intern_toks(xae_tok_loop(src, start, n, None), HashMap::new(), None);
    xae_parse_loop(toks, vec![None], vec![0], vec![None])
}

/// Pushes vector elements onto an iterative work stack.
pub fn xae_push_vec_work<A>(v: Vec<A>, idx: i64, stk: Vec<A>) -> Vec<A> {
    if (idx < 0) {
        stk
    } else {
        xae_push_vec_work(v, al_wrap((idx - 1)), cons(al_at(v, idx), stk))
    }
}

/// Pushes map keys and values onto an iterative work stack.
pub fn xae_push_map_work<K, V>(m: HashMap<K, V>, ks: Vec<K>, stk: Vec<Val>) -> Vec<Val> {
    if ks.is_none() {
        stk
    } else {
        let k0 = head(ks);
        xae_push_map_work(m, tail(ks), cons(k0, cons(m.get(k0), stk)))
    }
}

/// Iteratively verifies that a value graph contains only pure immutable data (no closures or futures).
pub fn xae_pure_loop(stk: Vec<Val>) -> bool {
    if stk.is_none() {
        true
    } else {
        let item = head(stk);
        let rem = tail(stk);
        if (item.is_none() ||
            numberp(item) ||
            stringp(item) ||
            symbolp(item) ||
            al_truthy(pidp(item)) ||
            f64p(item) ||
            al_truthy(slicep(item)) ||
            i64_vecp(item) ||
            f64_vecp(item) ||
            f32_vecp(item) ||
            i32_vecp(item) ||
            u8_vecp(item)) {
            xae_pure_loop(rem)
        } else if pairp(item) {
            xae_pure_loop(cons(head(item), cons(tail(item), rem)))
        } else if vecp(item) {
            xae_pure_loop(xae_push_vec_work(item, al_wrap((item.len() - 1)), rem))
        } else if mapp(item) {
            xae_pure_loop(xae_push_map_work(item, map_keys(item), rem))
        } else if al_truthy(xae_futurep(item)) {
            None
        } else {
            None
        }
    }
}

/// Returns true iff a value and all nested containers are pure immutable values safe to send across actors.
pub fn xae_is_pure_p(val: Val) -> bool {
    xae_pure_loop(vec![val])
}

/// Enforces pure immutability for actor message sends and spawn args, raising a descriptive error on failure.
pub fn xae_check_pure(val: Val, who: String) -> Val {
    if al_truthy(xae_is_pure_p(val)) {
        val
    } else {
        xae_raise(concat(who, ": value is not pure immutable: ", xae_format_sexp(val)))
    }
}

/// Extracts the numeric node id from a formatted #<pid node.local> value.
pub fn xae_pid_node_id(pid: Pid) -> i64 {
    let s = format_sexp(pid);
    let dot = string_find(s, ".", 6);
    ((&s[6..dot] /* approximate: byte-string sub, panics off a UTF-8 boundary */) as i64)
}

/// Extracts the numeric local actor id from a formatted #<pid node.local> value.
pub fn xae_pid_local_id(pid: Pid) -> i64 {
    let s = format_sexp(pid);
    let dot = string_find(s, ".", 6);
    let n = s.len();
    ((&s[al_wrap((dot + 1))..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) as i64)
}

/// Serializes an interpreted closure descriptor and its captured lexical snapshot into a pure vector for spawn.
pub fn xae_snap_clo(desc: Vec<Val>, sub: XaeLenv) -> Vec<Val> {
    vec![
        sym("sc"),
        al_at(desc, 1),
        al_at(desc, 2),
        sub,
        al_at(desc, 5),
        al_at(desc, 6),
        al_at(desc, 7),
        al_vec_get_or(desc, 9, None),
        al_vec_get_or(desc, 10, None)
    ]
}

/// Snapshots pure values, builtins, futures, and closures (up to bounded depth) from a lexical env for child actors.
pub fn xae_snap_lenv(lenv: XaeLenv, depth: i64, acc: XaeLenv) -> XaeLenv {
    if lenv.is_none() {
        reverse(acc)
    } else {
        let ent = head(lenv);
        let sym_2 = head(ent);
        let v = tail(ent);
        if al_truthy(xae_futurep(v)) {
            if (depth > 0) {
                let tdesc = (al_at(v(), 1))();
                let sub = xae_snap_lenv(al_at(tdesc, 3), al_wrap((depth - 1)), None);
                xae_snap_lenv(tail(lenv), depth, cons(cons(sym_2, vec![sym("sfut"), xae_snap_clo(tdesc, sub)]), acc))
            } else {
                xae_snap_lenv(tail(lenv), depth, acc)
            }
        } else if al_truthy(xae_is_pure_p(v)) {
            xae_snap_lenv(tail(lenv), depth, cons(cons(sym_2, vec![sym("sv"), v]), acc))
        } else if al_truthy(functionp(v)) {
            let desc = v();
            if al_eq(al_at(desc, 0), sym("xae-builtin")) {
                xae_snap_lenv(tail(lenv), depth, cons(cons(sym_2, vec![sym("sb"), al_at(desc, 1)]), acc))
            } else if (al_eq(al_at(desc, 0), sym("xae-clo")) && (depth > 0)) {
                let sub = xae_snap_lenv(al_at(desc, 3), al_wrap((depth - 1)), None);
                xae_snap_lenv(tail(lenv), depth, cons(cons(sym_2, xae_snap_clo(desc, sub)), acc))
            } else {
                xae_snap_lenv(tail(lenv), depth, acc)
            }
        } else {
            xae_snap_lenv(tail(lenv), depth, acc)
        }
    }
}

/// Serializes a top-level builtin or closure value into a sendable snapshot vector for actor spawn.
pub fn xae_snap_fn(fn_: XaeCallable) -> Vec<Val> {
    let desc = fn_();
    if al_eq(al_at(desc, 0), sym("xae-builtin")) {
        vec![sym("sb"), al_at(desc, 1)]
    } else {
        xae_snap_clo(desc, xae_snap_lenv(al_at(desc, 3), 4, None))
    }
}

/// Serializes non-default global bindings into pure snapshot entries transferable across OS-thread actors.
pub fn xae_snap_genv_loop(m: XaeSymMap, ks: XaeSymList, acc: XaeSymMap) -> XaeSymMap {
    if ks.is_none() {
        acc
    } else {
        let sym_2 = head(ks);
        let v = m.get(sym_2);
        if al_truthy(functionp(v)) {
            let desc = v();
            if al_eq(al_at(desc, 0), xae_future_sentinel) {
                xae_snap_genv_loop(m, tail(ks), map_put(acc, sym_2, vec![sym("sfut"), xae_snap_fn(al_at(desc, 1))]))
            } else if al_eq(al_at(desc, 0), sym("xae-builtin")) {
                if al_eq(al_at(desc, 1), sym_2) {
                    xae_snap_genv_loop(m, tail(ks), acc)
                } else {
                    xae_snap_genv_loop(m, tail(ks), map_put(acc, sym_2, vec![sym("sb"), al_at(desc, 1)]))
                }
            } else {
                let sub = xae_snap_lenv(al_at(desc, 3), 4, None);
                xae_snap_genv_loop(m, tail(ks), map_put(acc, sym_2, xae_snap_clo(desc, sub)))
            }
        } else if al_truthy(xae_is_pure_p(v)) {
            xae_snap_genv_loop(m, tail(ks), map_put(acc, sym_2, vec![sym("sv"), v]))
        } else {
            xae_snap_genv_loop(m, tail(ks), acc)
        }
    }
}

/// Bundles global bindings, node/peer state, struct metadata, and contract mode for spawning a child actor.
pub fn xae_snap_genv(genv: Vec<Val>) -> Vec<Val> {
    let m = xae_genv_bindings(genv);
    vec![
        xae_snap_genv_loop(m, map_keys(m), HashMap::new()),
        xae_genv_node(genv),
        xae_genv_peers(genv),
        xae_genv_structs(genv),
        xae_genv_ctr(genv)
    ]
}

/// Reconstructs a live lexical environment from a spawned actor's serialized closure snapshot.
pub fn xae_restore_lenv(entries: XaeLenv, genv: Vec<Val>, acc: XaeLenv) -> XaeLenv {
    if entries.is_none() {
        reverse(acc)
    } else {
        let ent = head(entries);
        let sym_2 = head(ent);
        let val = xae_restore_val(tail(ent), genv);
        xae_restore_lenv(tail(entries), genv, cons(cons(sym_2, val), acc))
    }
}

/// Materializes a serialized pure value, builtin, future, or closure snapshot inside a child actor's genv.
pub fn xae_restore_val(sval: Vec<Val>, genv: Vec<Val>) -> Val {
    let tag = al_at(sval, 0);
    if al_eq(tag, sym("sv")) {
        al_at(sval, 1)
    } else if al_eq(tag, sym("sfut")) {
        xae_make_future(xae_restore_val(al_at(sval, 1), genv))
    } else if al_eq(tag, sym("sb")) {
        xae_genv_bindings(genv).get(al_at(sval, 1))
    } else {
        let rlenv = xae_restore_lenv(al_at(sval, 3), genv, None);
        let reqs = al_vec_get_or(sval, 5, None);
        let ens = al_vec_get_or(sval, 6, None);
        xae_make_clo_t(al_at(sval, 1), al_at(sval, 2), rlenv, genv, al_at(sval, 4), reqs, ens, None, al_vec_get_or(sval, 7, None), al_vec_get_or(sval, 8, None))
    }
}

/// Populates a newly spawned child actor's global environment from the parent's binding snapshot.
pub fn xae_restore_genv_loop(snap_map: XaeSymMap, ks: XaeSymList, genv: Vec<Val>) -> Vec<Val> {
    if ks.is_none() {
        genv
    } else {
        let sym_2 = head(ks);
        let val = xae_restore_val(snap_map.get(sym_2), genv);
        let ng = xae_env_define_global(sym_2, val, genv);
        xae_restore_genv_loop(snap_map, tail(ks), ng)
    }
}

/// Top-level zero-capture entry point invoked by native OS-thread (spawn ...)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_actor_entry(fn_snap: Val, args: Val, genv_snap: Val, spawner_pid: Val) -> Val {
    let cg0 = xae_make_env_ex(true);
    let cg1 = xae_genv_with_node(cg0, al_at(genv_snap, 1));
    let cg2 = xae_genv_with_peers(cg1, al_at(genv_snap, 2));
    let cg3 = xae_genv_with_structs(cg2, al_at(genv_snap, 3));
    let cg4 = xae_genv_with_ctr(cg3, al_at(genv_snap, 4));
    let smap = al_at(genv_snap, 0);
    let cgenv = xae_restore_genv_loop(smap, map_keys(smap), cg4);
    let fn_ = xae_restore_val(fn_snap, cgenv);
    let res = catch_return(|| {
        let (v, _ng) = xae_apply_tail(fn_, args, cgenv);
        cons(xae_ok_sentinel, v)
    });
    if (pairp(res) && al_eq(head(res), xae_ok_sentinel)) {
        None;
    } else {
        panic!("{}", "actor-crash");
    }
    None
}

/// Blocking mailbox receive pulling directly from the host actor TLS[65480] stash and MPSC mailbox.
// !caps: !actors
pub fn xae_recv_raw_blocking(genv: Val) -> Val {
    (recv(), genv)
}

/// Timed mailbox receive pulling directly from the host actor TLS[65480] stash and MPSC mailbox.
// !caps: !actors
pub fn xae_recv_raw_timeout(ms: Val, genv: Val) -> Val {
    (recv_timeout(ms), genv)
}

/// Polls the actor mailbox until a monotonic nanosecond deadline (or indefinitely if negative) for recv-match.
// !caps: (!io !actors)
pub fn xae_recv_mbox_until(deadline: Val, genv: Val) -> Val {
    if (deadline < 0) {
        (cons(sym("ok"), recv()), genv)
    } else if (deadline == 0) {
        (recv_timeout(0), genv)
    } else {
        let rem = (deadline - sys_time_ns());
        if (rem <= 0) {
            (None, genv)
        } else {
            let wms0 = al_div(rem, 1000000);
            let wms = (if (wms0 <= 0) { 1 } else { wms0 });
            let hit = recv_timeout(wms);
            if hit.is_none() {
                xae_recv_mbox_until(deadline, genv)
            } else {
                (hit, genv)
            }
        }
    }
}

/// Serves (recv) directly via the host actor mailbox and TLS[65480] stash so unwinds preserve FIFO order.
// !caps: !actors
pub fn xae_recv_loop(genv: Val) -> Val {
    xae_recv_raw_blocking(genv)
}

/// Serves (recv-timeout) directly via the host actor mailbox and TLS[65480] stash so unwinds preserve FIFO order.
// !caps: !actors
pub fn xae_recv_timeout_loop(ms: Val, genv: Val) -> Val {
    xae_recv_raw_timeout(ms, genv)
}

/// Skip the actor-state lookup below both non-tail stack limits.
pub fn xae_depth_limit_p(d: i64, genv: Vec<Val>) -> bool {
    (if (d >= 2500) { (if (d >= 12000) { true } else { al_at(genv, 4) }) } else { None })
}

/// Syncs unboxed depth `d` into genv slot 8 only when crossing from the fast `-d` evaluator into a cold helper.
pub fn xae_sync_depth(genv: Vec<Val>, d: i64) -> Vec<Val> {
    if (d == xae_genv_depth(genv)) {
        genv
    } else {
        xae_genv_with_depth(genv, d)
    }
}

/// Restores original genv slot 8 after a cold helper returns `(values v ng)` from a depth-synced call.
pub fn xae_unsync_depth(genv: Vec<Val>, g_sync: Vec<Val>, ng: Vec<Val>) -> Vec<Val> {
    if al_eq(ng, g_sync) {
        genv
    } else {
        let d0 = xae_genv_depth(genv);
        if (d0 == xae_genv_depth(ng)) {
            ng
        } else {
            xae_genv_with_depth(ng, d0)
        }
    }
}

/// Fast non-tail evaluation threading unboxed depth `d` without allocating a genv copy per subexpression.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_nt_raw_d(expr: Val, lenv: Val, genv: Val, d: i64) -> Val {
    if pairp(expr) {
        if al_truthy(xae_depth_limit_p(d, genv)) {
            xae_raise("Maximum recursion depth exceeded")
        } else {
            xae_eval_raw_d(expr, lenv, genv, al_wrap((d + 1)))
        }
    } else {
        xae_eval_raw_d(expr, lenv, genv, d)
    }
}

/// Non-tail evaluation: bounds native recursion depth (clean LispError instead of
/// SIGSEGV) and isolates pending typed-return checks of the enclosing tail chain.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_nt_raw(expr: Val, lenv: Val, genv: Val) -> Val {
    xae_eval_nt_raw_d(expr, lenv, genv, xae_genv_depth(genv))
}

/// Fast single-value non-tail evaluation threading unboxed depth `d` (bound variables never hold multi-value envelopes).
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_nt_d(expr: Val, lenv: Val, genv: Val, d: i64) -> Val {
    if symbolp(expr) {
        (xae_env_lookup(expr, lenv, genv), genv)
    } else if pairp(expr) {
        if al_truthy(xae_depth_limit_p(d, genv)) {
            xae_raise("Maximum recursion depth exceeded")
        } else {
            let (v, ng) = xae_eval_raw_d(expr, lenv, genv, al_wrap((d + 1)));
            (xae_single(v), ng)
        }
    } else {
        (expr, genv)
    }
}

/// Evaluates atoms directly and truncates any multi-value expression result to its first value.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_nt(expr: Val, lenv: Val, genv: Val) -> Val {
    xae_eval_nt_d(expr, lenv, genv, xae_genv_depth(genv))
}

/// Non-tail closure application from a builtin (pmap, xa-try, ...).
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_apply_nt(fn_: Val, args: Val, genv: Val) -> Val {
    let d = xae_genv_depth(genv);
    if al_truthy(xae_depth_limit_p(d, genv)) {
        xae_raise("Maximum recursion depth exceeded")
    } else {
        let (v, ng) = xae_apply_tail_d(fn_, args, genv, al_wrap((d + 1)));
        (xae_single(v), ng)
    }
}

/// Task boundary (pmap, pmap-vec, pfold, force, par-let): like the compiled runtime's task barrier a (return-val ...) inside a task body
/// cannot unwind into the caller's catch-return; it raises "return-val outside catch-return" (a plain error) instead. This is a flag in
/// the evaluator state (not a native catch-return record, so deep pmap recursion does not use up the catch-return table): set while a
/// task body runs, cleared inside a catch-return of that body, checked by return-val.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_apply_task(fn_: Val, args: Val, genv: Val) -> Val {
    let b0 = xae_genv_barrier(genv);
    let (v, ng) = xae_apply_tail(fn_, args, xae_genv_with_barrier(genv, true));
    (v, xae_genv_with_barrier(ng, b0))
}

/// Applies a parallel-task body in non-tail position under both the recursion-depth cap and task barrier.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_apply_task_nt(fn_: Val, args: Val, genv: Val) -> Val {
    let d = xae_genv_depth(genv);
    if al_truthy(xae_depth_limit_p(d, genv)) {
        xae_raise("Maximum recursion depth exceeded")
    } else {
        let (v, ng) = xae_apply_task(fn_, args, xae_genv_with_depth(genv, al_wrap((d + 1))));
        (xae_single(v), xae_genv_with_depth(ng, d))
    }
}

/// Evaluates an implicit progn body sequentially with explicit unboxed depth `d`, preserving tail position on the last form.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_seq_d(forms: Val, lenv: Val, genv: Val, d: i64) -> Val {
    if forms.is_none() {
        (None, genv)
    } else if tail(forms).is_none() {
        xae_eval_raw_d(head(forms), lenv, genv, d)
    } else {
        let (_v, ng) = xae_eval_nt_raw_d(head(forms), lenv, genv, d);
        xae_eval_seq_d(tail(forms), lenv, ng, d)
    }
}

/// Evaluates an implicit progn body sequentially, preserving tail position and multi-values for the last form.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_seq(forms: Val, lenv: Val, genv: Val) -> Val {
    xae_eval_seq_d(forms, lenv, genv, xae_genv_depth(genv))
}

/// Evaluates call arguments left-to-right in single-value non-tail context with unboxed depth `d`.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_args_loop_d(exprs: Val, lenv: Val, genv: Val, d: i64, acc: Val) -> Val {
    if exprs.is_none() {
        (reverse(acc), genv)
    } else if pairp(exprs) {
        let (v, ng) = xae_eval_nt_d(head(exprs), lenv, genv, d);
        xae_eval_args_loop_d(tail(exprs), lenv, ng, d, cons(v, acc))
    } else {
        xae_raise("Malformed argument list")
    }
}

/// Builds short (0..3) call argument lists directly with unboxed depth `d`, preserving left-to-right effects and errors.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_args_d(exprs: Val, lenv: Val, genv: Val, d: i64) -> Val {
    if exprs.is_none() {
        (None, genv)
    } else if pairp(exprs) {
        let (a, ng1) = xae_eval_nt_d(head(exprs), lenv, genv, d);
        let r1 = tail(exprs);
        if r1.is_none() {
            (vec![a], ng1)
        } else if pairp(r1) {
            let (b, ng2) = xae_eval_nt_d(head(r1), lenv, ng1, d);
            let r2 = tail(r1);
            if r2.is_none() {
                (vec![a, b], ng2)
            } else if pairp(r2) {
                let (c, ng3) = xae_eval_nt_d(head(r2), lenv, ng2, d);
                let r3 = tail(r2);
                if r3.is_none() {
                    (vec![a, b, c], ng3)
                } else {
                    xae_eval_args_loop_d(r3, lenv, ng3, d, vec![c, b, a])
                }
            } else {
                xae_raise("Malformed argument list")
            }
        } else {
            xae_raise("Malformed argument list")
        }
    } else {
        xae_raise("Malformed argument list")
    }
}

/// Builds short call argument lists directly while preserving left-to-right effects and errors.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_args(exprs: Val, lenv: Val, genv: Val) -> Val {
    xae_eval_args_d(exprs, lenv, genv, xae_genv_depth(genv))
}

/// Parses a let/let* binding LHS (bare symbol or typed pair), validating any ! uniqueness annotation.
pub fn xae_extract_bind_lhs(lhs: Val) -> Val {
    if symbolp(lhs) {
        lhs
    } else if (pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && tail(tail(lhs)).is_none()) {
        let _chk = xae_validate_type_expr_bangs(head(tail(lhs)));
        head(lhs)
    } else {
        None
    }
}

/// Bind parallel let initializers against the original lexical scope, while building
/// the body scope directly in reverse binding order. Duplicate names are case-insensitive.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_let_bnds_d(bnds: Val, lenv: Val, genv: Val, d: i64, body_env: XaeLenv, seen: Val, who: Val) -> Val {
    if bnds.is_none() {
        (body_env, genv)
    } else if pairp(bnds) {
        let b = head(bnds);
        let vsym = if (pairp(b) && pairp(tail(b)) && tail(tail(b)).is_none()) {
            xae_extract_bind_lhs(head(b))
        } else {
            None
        };
        if (!vsym.is_none()) {
            let key = string_downcase(vsym.to_string());
            if (al_truthy(seen) && seen.contains_key(key)) {
                xae_raise(concat("Duplicate binding ", vsym.to_string(), " in ", who))
            } else {
                let (v, ng) = xae_eval_nt_d(head(tail(b)), lenv, genv, d);
                let rest = tail(bnds);
                let next_env = cons(cons(vsym, v), body_env);
                if rest.is_none() {
                    (next_env, ng)
                } else {
                    xae_eval_let_bnds_d(rest, lenv, ng, d, next_env, map_put((if al_truthy(seen) { seen } else { HashMap::new() }), key, true), who)
                }
            }
        } else {
            xae_raise(concat("Invalid ", who, " binding: ", xae_format_sexp(b)))
        }
    } else {
        xae_raise(concat("Malformed ", who, " bindings list"))
    }
}

/// Evaluates sequential let* bindings left-to-right, extending the lexical environment after each initializer.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_letstar_bnds_d(bnds: Val, lenv: Val, genv: Val, d: i64) -> Val {
    if bnds.is_none() {
        (lenv, genv)
    } else if pairp(bnds) {
        let b = head(bnds);
        let vsym = if (pairp(b) && pairp(tail(b)) && tail(tail(b)).is_none()) {
            xae_extract_bind_lhs(head(b))
        } else {
            None
        };
        if (!vsym.is_none()) {
            let (v, ng) = xae_eval_nt_d(head(tail(b)), lenv, genv, d);
            xae_eval_letstar_bnds_d(tail(bnds), cons(cons(vsym, v), lenv), ng, d)
        } else {
            xae_raise(concat("Invalid let* binding: ", xae_format_sexp(b)))
        }
    } else {
        xae_raise("Malformed let* bindings list")
    }
}

/// Binds mv-let/bind target variables to positional multi-values, padding missing values with nil.
pub fn xae_bind_mv_vars(vars: XaeSymList, mvals: Vec<Val>, lenv: XaeLenv) -> XaeLenv {
    if vars.is_none() {
        lenv
    } else {
        let v = al_list_head_or(mvals, None);
        let rm = (if pairp(mvals) { tail(mvals) } else { None });
        xae_bind_mv_vars(tail(vars), rm, cons(cons(head(vars), v), lenv))
    }
}

/// Checks whether a case key equals any datum in a clause's datum list.
pub fn xae_case_match_list(key: Val, datums: Val) -> Val {
    if datums.is_none() {
        None
    } else if pairp(datums) {
        if (key == head(datums)) {
            true
        } else {
            xae_case_match_list(key, tail(datums))
        }
    } else {
        xae_raise("Malformed case datum list")
    }
}

/// Validates that a case clause datum list is a proper list before matching.
pub fn xae_case_check_datums(ds: Val) -> Val {
    if al_truthy(xae_case_proper_p(ds)) {
        ds
    } else {
        xae_raise("Malformed case datum list")
    }
}

/// Proper-list predicate specialized for validating case clause datum lists.
pub fn xae_case_proper_p(ds: Val) -> Val {
    if ds.is_none() {
        true
    } else if pairp(ds) {
        xae_case_proper_p(tail(ds))
    } else {
        None
    }
}

/// Detects disallowed f64 literals in a case clause head or datum list for AOT compiler parity.
pub fn xae_case_float_key_p(chd: Val) -> Val {
    if f64p(chd) {
        true
    } else if pairp(chd) {
        if f64p(head(chd)) {
            true
        } else {
            xae_case_float_key_p(tail(chd))
        }
    } else {
        None
    }
}

/// Recognizes unshadowed t, else, or otherwise cond tests so shadowed variables still evaluate normally.
pub fn xae_cond_default_p(tst: Val, lenv: Val, genv: Val) -> Val {
    if al_eq(tst, true) {
        (xae_lenv_find(true, lenv)).is_none()
    } else if (al_eq(tst, sym("else")) || al_eq(tst, sym("otherwise"))) {
        ((xae_lenv_find(tst, lenv)).is_none() && (!xae_genv_bindings(genv).contains_key(tst)))
    } else {
        None
    }
}

/// Preserve the task barrier for par-let and use the same parallel lexical binding rules as let.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_par_let_bnds_d(bnds: Val, lenv: Val, genv: Val, d: i64) -> Val {
    let b0 = xae_genv_barrier(genv);
    let (body_env, ng) = xae_eval_let_bnds_d(bnds, lenv, xae_genv_with_barrier(genv, true), d, lenv, None, "par-let");
    (body_env, xae_genv_with_barrier(ng, b0))
}

/// Evaluates a catch-return block, clearing the task barrier inside and restoring depth/type-check/barrier/arena state on exit.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_catch(body: Val, lenv: Val, genv: Val) -> Val {
    let d0 = xae_genv_depth(genv);
    let c0 = xae_genv_chk(genv);
    let b0 = xae_genv_barrier(genv);
    let a0 = xae_genv_arena_depth(genv);
    let caught = catch_return(|| {
        let (v, ng) = xae_eval_nt_raw(cons(sym("progn"), body), lenv, xae_genv_with_barrier(genv, None));
        vec![xae_ok_sentinel, v, ng]
    });
    if (vecp(caught) &&
        (caught.len() == 3) &&
        (al_eq(al_at(caught, 0), xae_ok_sentinel) || al_eq(al_at(caught, 0), xae_ret_sentinel))) {
        (al_at(caught, 1), xae_genv_with_arena_depth(xae_genv_with_barrier(xae_genv_with_chk(xae_genv_with_depth(al_at(caught, 2), d0), c0), b0), a0))
    } else {
        return caught;
    }
}

/// Evaluates a with-arena body non-tail with explicit depth `d`, enforcing the 64-level nesting limit and restoring depth on exit.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_with_arena_d(args: Val, lenv: Val, genv: Val, d: i64) -> Val {
    let ad = xae_genv_arena_depth(genv);
    if (ad >= 64) {
        xae_raise_nonl("with-arena nesting depth exceeded")
    } else {
        let deeper = xae_genv_with_arena_depth(genv, al_wrap((ad + 1)));
        let (v, ng) = xae_eval_seq_d(args, lenv, deeper, d);
        (v, (if al_eq(ng, deeper) { genv } else { xae_genv_with_arena_depth(ng, ad) }))
    }
}

/// Evaluates a with-arena body non-tail while enforcing the 64-level nesting limit and restoring depth on exit.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_with_arena(args: Val, lenv: Val, genv: Val) -> Val {
    xae_eval_with_arena_d(args, lenv, genv, xae_genv_depth(genv))
}

/// Binds positional call arguments to parameter names while enforcing exact arity.
pub fn xae_bind_params_loop(params: XaeSymList, args: Vec<Val>, lenv: XaeLenv, fn_name: Val, n_done: i64) -> XaeLenv {
    if params.is_none() {
        if args.is_none() {
            lenv
        } else {
            xae_raise_arity(fn_name, n_done, al_wrap((n_done + xae_proper_list_len_loop(args, 0))))
        }
    } else if args.is_none() {
        xae_raise_arity(fn_name, al_wrap((n_done + xae_proper_list_len_loop(params, 0))), n_done)
    } else {
        xae_bind_params_loop(tail(params), tail(args), cons(cons(head(params), head(args)), lenv), fn_name, al_wrap((n_done + 1)))
    }
}

/// Entry helper binding a closure's formal parameters to its evaluated call arguments.
pub fn xae_bind_params(params: XaeSymList, args: Vec<Val>, lenv: XaeLenv, fn_name: Val) -> XaeLenv {
    xae_bind_params_loop(params, args, lenv, fn_name, 0)
}

/// Identifies variadic builtins (+, *, list, vec, append, string-append, cat) exempt from the 1030-arg apply cap.
pub fn xae_large_apply_builtin_p(fn_: Val) -> bool {
    if ((!al_truthy(functionp(fn_))) || al_truthy(xae_futurep(fn_))) {
        None
    } else {
        let desc = fn_();
        if al_eq(al_at(desc, 0), sym("xae-builtin")) {
            let bn = al_at(desc, 1);
            (
                al_eq(bn, sym("+")) ||
                (
                    al_eq(bn, sym("*")) ||
                    (
                        al_eq(bn, sym("list")) ||
                        (
                            al_eq(bn, sym("vec")) ||
                            (al_eq(bn, sym("append")) || (al_eq(bn, sym("string-append")) || al_eq(bn, sym("cat"))))
                        )
                    )
                )
            )
        } else {
            None
        }
    }
}

/// Extracts the display name of an apply target for argument-limit mismatch diagnostics.
pub fn xae_callee_apply_name(fn_: XaeCallable) -> String {
    let desc = fn_();
    if al_eq(al_at(desc, 0), sym("xae-clo")) {
        xae_arity_display_name(al_at(desc, 5))
    } else {
        "function"
    }
}

/// Raises the compiled-runtime-parity error when apply exceeds 1030 arguments on a non-exempt callable.
pub fn xae_raise_apply_limit(fn_: Val) -> Val {
    if ((!al_truthy(functionp(fn_))) || al_truthy(xae_futurep(fn_))) {
        xae_raise("Not callable")
    } else {
        xae_raise(concat("Arity mismatch: apply of ", xae_callee_apply_name(fn_), " with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)"))
    }
}

/// Validates the final apply list argument is proper, checking the 1030-arg cap lazily only if length reaches 1031.
pub fn xae_walk_apply_tail(cur: Val, cnt: i64, fn_: Val) -> Val {
    if cur.is_none() {
        cnt
    } else if pairp(cur) {
        let ncnt = al_wrap((cnt + 1));
        if (ncnt == 1031) {
            if al_truthy(xae_large_apply_builtin_p(fn_)) {
                xae_walk_apply_tail_unbounded(tail(cur), ncnt)
            } else {
                xae_raise_apply_limit(fn_)
            }
        } else {
            xae_walk_apply_tail(tail(cur), ncnt, fn_)
        }
    } else {
        xae_raise(concat("apply expects a proper list as its last argument, got ", xae_type_name(cur)))
    }
}

/// Validates properness of an apply tail list beyond 1030 args for exempt variadic builtins.
pub fn xae_walk_apply_tail_unbounded(cur: Val, cnt: i64) -> Val {
    if cur.is_none() {
        cnt
    } else if pairp(cur) {
        xae_walk_apply_tail_unbounded(tail(cur), al_wrap((cnt + 1)))
    } else {
        xae_raise(concat("apply expects a proper list as its last argument, got ", xae_type_name(cur)))
    }
}

/// Flattens apply's prefix arguments with its validated final list, fast-pathing 0 and 1 prefix args.
pub fn xae_flatten_apply_args(fn_: Val, xs: Val, acc: Val, npfx: i64) -> Val {
    if tail(xs).is_none() {
        let last_l = head(xs);
        let _chk0 = if ((npfx > 1030) && (!al_truthy(xae_large_apply_builtin_p(fn_)))) {
            xae_raise_apply_limit(fn_)
        } else {
            None
        };
        let _tot = if (npfx > 1030) {
            xae_walk_apply_tail_unbounded(last_l, npfx)
        } else {
            xae_walk_apply_tail(last_l, npfx, fn_)
        };
        if acc.is_none() {
            last_l
        } else if tail(acc).is_none() {
            cons(head(acc), last_l)
        } else {
            xae_rev_append(acc, last_l)
        }
    } else {
        xae_flatten_apply_args(fn_, tail(xs), cons(head(xs), acc), al_wrap((npfx + 1)))
    }
}

/// Evaluates requires or ensures contract predicates under --check-contracts, raising on any falsy clause.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_check_contract_list(exprs: Val, lenv: Val, genv: Val, kind: Val, cname: Val) -> Val {
    if exprs.is_none() {
        (true, genv)
    } else {
        let e = head(exprs);
        let (v, ng) = xae_eval_nt(e, lenv, genv);
        if al_truthy(v) {
            xae_check_contract_list(tail(exprs), lenv, ng, kind, cname)
        } else {
            xae_raise(concat("Contract violation (", kind, ") in ", cname, ": ", xae_format_sexp(e)))
        }
    }
}

/// Evaluates decreases termination measures under --check-contracts, requiring non-negative integer values.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_check_decreases_list(exprs: Val, lenv: Val, genv: Val, cname: Val) -> Val {
    if exprs.is_none() {
        (true, genv)
    } else {
        let e = head(exprs);
        let (v, ng) = xae_eval_nt(e, lenv, genv);
        if (numberp(v) && (v >= 0)) {
            xae_check_decreases_list(tail(exprs), lenv, ng, cname)
        } else {
            xae_raise(concat("Contract violation (decreases) in ", cname, ": ", xae_format_sexp(e)))
        }
    }
}

/// Fast-path parameter binder for 0, 1, 2, and 3 positional args before falling back to xae-bind-params-loop.
pub fn xae_bind_params_fast(params: XaeSymList, args: Vec<Val>, lenv: XaeLenv, fn_name: Val) -> XaeLenv {
    if params.is_none() {
        if args.is_none() {
            lenv
        } else {
            xae_bind_params_loop(params, args, lenv, fn_name, 0)
        }
    } else if args.is_none() {
        xae_bind_params_loop(params, args, lenv, fn_name, 0)
    } else if tail(params).is_none() {
        if tail(args).is_none() {
            cons(cons(head(params), head(args)), lenv)
        } else {
            xae_bind_params_loop(params, args, lenv, fn_name, 0)
        }
    } else if tail(args).is_none() {
        xae_bind_params_loop(params, args, lenv, fn_name, 0)
    } else if tail(tail(params)).is_none() {
        if tail(tail(args)).is_none() {
            cons(cons(head(tail(params)), head(tail(args))), cons(cons(head(params), head(args)), lenv))
        } else {
            xae_bind_params_loop(params, args, lenv, fn_name, 0)
        }
    } else if tail(tail(args)).is_none() {
        xae_bind_params_loop(params, args, lenv, fn_name, 0)
    } else if tail(tail(tail(params))).is_none() {
        if tail(tail(tail(args))).is_none() {
            cons(
                cons(head(tail(tail(params))), head(tail(tail(args)))),
                cons(cons(head(tail(params)), head(tail(args))), cons(cons(head(params), head(args)), lenv))
            )
        } else {
            xae_bind_params_loop(params, args, lenv, fn_name, 0)
        }
    } else {
        xae_bind_params_loop(params, args, lenv, fn_name, 0)
    }
}

/// Dispatches the hottest pure builtins directly without syncing depth into genv, falling back to xae-dispatch-builtin.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_dispatch_builtin_d(bname: Symbol, arg_vals: Val, genv: Val, d: i64) -> Val {
    let __xar_case_k = bname;
    if __xar_case_k == sym("=") {
        (xae_b_num_eq(arg_vals, genv), genv)
    } else if __xar_case_k == sym("-") {
        (xae_b_sub(arg_vals, genv), genv)
    } else if __xar_case_k == sym("+") {
        (xae_b_add(arg_vals, genv), genv)
    } else if __xar_case_k == sym("*") {
        (xae_b_mul(arg_vals, genv), genv)
    } else if __xar_case_k == sym("cons") {
        (xae_b_cons(arg_vals, genv), genv)
    } else if __xar_case_k == sym("car") {
        (xae_b_car(arg_vals, genv), genv)
    } else if __xar_case_k == sym("cdr") {
        (xae_b_cdr(arg_vals, genv), genv)
    } else if __xar_case_k == sym("list") {
        (xae_b_list(arg_vals, genv), genv)
    } else if __xar_case_k == sym("null") {
        (xae_b_null(arg_vals, genv), genv)
    } else if __xar_case_k == sym("not") {
        (xae_b_not(arg_vals, genv), genv)
    } else if __xar_case_k == sym("eq") {
        (xae_b_eq(arg_vals, genv), genv)
    } else if __xar_case_k == sym("<") {
        (xae_b_lt(arg_vals, genv), genv)
    } else if __xar_case_k == sym(">") {
        (xae_b_gt(arg_vals, genv), genv)
    } else if __xar_case_k == sym("<=") {
        (xae_b_le(arg_vals, genv), genv)
    } else if __xar_case_k == sym(">=") {
        (xae_b_ge(arg_vals, genv), genv)
    } else if __xar_case_k == sym("fx+") {
        (xae_b_fx_add(arg_vals, genv), genv)
    } else if __xar_case_k == sym("fx-") {
        (xae_b_fx_sub(arg_vals, genv), genv)
    } else if __xar_case_k == sym("fx*") {
        (xae_b_fx_mul(arg_vals, genv), genv)
    } else if __xar_case_k == sym("fx=") {
        (xae_b_fx_eq(arg_vals, genv), genv)
    } else if __xar_case_k == sym("fx<") {
        (xae_b_fx_lt(arg_vals, genv), genv)
    } else if __xar_case_k == sym("fx>") {
        (xae_b_fx_gt(arg_vals, genv), genv)
    } else if __xar_case_k == sym("fx<=") {
        (xae_b_fx_le(arg_vals, genv), genv)
    } else if __xar_case_k == sym("fx>=") {
        (xae_b_fx_ge(arg_vals, genv), genv)
    } else if __xar_case_k == sym("pairp") {
        (xae_b_pairp(arg_vals, genv), genv)
    } else if __xar_case_k == sym("equal") {
        (xae_b_equal(arg_vals, genv), genv)
    } else if __xar_case_k == sym("cadr") {
        (xae_b_cadr(arg_vals, genv), genv)
    } else if __xar_case_k == sym("cddr") {
        (xae_b_cddr(arg_vals, genv), genv)
    } else if __xar_case_k == sym("mod") {
        (xae_b_mod(arg_vals, genv), genv)
    } else if __xar_case_k == sym("get") || __xar_case_k == sym("map-get") {
        (xae_b_map_get(arg_vals, genv), genv)
    } else if __xar_case_k == sym("put") {
        (xae_b_put(arg_vals, genv), genv)
    } else if __xar_case_k == sym("map-put") {
        (xae_b_map_put(arg_vals, genv), genv)
    } else if __xar_case_k == sym("numberp") {
        (xae_b_numberp(arg_vals, genv), genv)
    } else if __xar_case_k == sym("symbolp") {
        (xae_b_symbolp(arg_vals, genv), genv)
    } else {
        let g_sync = xae_sync_depth(genv, d);
        let (v, ng) = xae_dispatch_builtin(bname, arg_vals, g_sync);
        (v, xae_unsync_depth(genv, g_sync, ng))
    }
}

/// Tail-applies builtins or interpreted closures with explicit unboxed depth `d` and single descriptor lookup.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_apply_tail_d(fn_: Val, arg_vals: Val, genv: Val, d: i64) -> Val {
    if (!al_truthy(functionp(fn_))) {
        xae_raise("Not callable")
    } else {
        let desc = fn_();
        let kind = al_at(desc, 0);
        if al_eq(kind, sym("xae-clo")) {
            let params = al_at(desc, 1);
            let body = al_at(desc, 2);
            let clenv = al_at(desc, 3);
            let cgenv = al_at(desc, 4);
            let cname = al_at(desc, 5);
            let flags = al_at(desc, 11);
            let same_env = al_eq(xae_genv_id(cgenv), xae_genv_id(genv));
            if ((flags == 0) && al_truthy(same_env)) {
                xae_eval_seq_d(body, xae_bind_params_fast(params, arg_vals, clenv, cname), genv, d)
            } else {
                let reqs = al_at(desc, 6);
                let ens = al_at(desc, 7);
                let decs = al_at(desc, 8);
                let ptypes = al_at(desc, 9);
                let rt = al_at(desc, 10);
                let use_genv = if al_truthy(same_env) {
                    genv
                } else {
                    xae_genv_with_arena_depth(xae_genv_with_nest_try(xae_genv_with_try_depth(xae_genv_with_barrier(xae_genv_with_depth(cgenv, d), xae_genv_barrier(genv)), xae_genv_try_depth(genv)), xae_genv_nest_try(genv)), xae_genv_arena_depth(genv))
                };
                let chk_ctr = xae_genv_ctr(use_genv);
                let has_rt = (!((flags & 4) == 0));
                let call_lenv = xae_bind_params_fast(params, arg_vals, clenv, cname);
                if (!((flags & 2) == 0)) {
                    xae_check_ptypes(ptypes, arg_vals, xae_genv_structs(use_genv), cname);
                }
                if ((chk_ctr.is_none() || ((flags & 1) == 0)) && al_truthy(same_env)) {
                    if al_truthy(has_rt) {
                        xae_eval_seq_rt_d(body, call_lenv, use_genv, rt, cname, d)
                    } else {
                        xae_eval_seq_d(body, call_lenv, use_genv, d)
                    }
                } else {
                    let g_sync = xae_sync_depth(use_genv, d);
                    let (_rq, ng1) = if (reqs.is_none() || chk_ctr.is_none()) {
    (true, g_sync)
} else {
    xae_check_contract_list(reqs, call_lenv, g_sync, "requires", cname)
};
                    let (_dc, ng2) = if (decs.is_none() || chk_ctr.is_none()) {
    (true, ng1)
} else {
    xae_check_decreases_list(decs, call_lenv, ng1, cname)
};
                    if (ens.is_none() || chk_ctr.is_none()) {
                        if al_truthy(same_env) {
                            let ng2u = xae_unsync_depth(genv, g_sync, ng2);
                            if al_truthy(has_rt) {
                                xae_eval_seq_rt_d(body, call_lenv, ng2u, rt, cname, d)
                            } else {
                                xae_eval_seq_d(body, call_lenv, ng2u, d)
                            }
                        } else {
                            let (res, _ng3) = if al_truthy(has_rt) {
    xae_eval_seq_rt_d(body, call_lenv, ng2, rt, cname, d)
} else {
    xae_eval_seq_d(body, call_lenv, ng2, d)
};
                            (res, genv)
                        }
                    } else {
                        let (res, ng3) = if al_truthy(has_rt) {
    xae_eval_seq_rt_d(body, call_lenv, ng2, rt, cname, d)
} else {
    xae_eval_seq_d(body, call_lenv, ng2, d)
};
                        let sres = xae_single(res);
                        let ens_lenv = cons(cons(sym("result"), sres), call_lenv);
                        let (_en, ng4) = xae_check_contract_list(ens, ens_lenv, ng3, "ensures", cname);
                        (res, (if al_truthy(same_env) { xae_unsync_depth(genv, g_sync, ng4) } else { genv }))
                    }
                }
            }
        } else if al_eq(kind, sym("xae-builtin")) {
            let bname = al_at(desc, 1);
            if al_eq(bname, sym("funcall")) {
                if arg_vals.is_none() {
                    xae_raise_arity_min("funcall", 1, 0)
                } else {
                    xae_apply_tail_d(head(arg_vals), tail(arg_vals), genv, d)
                }
            } else if al_eq(bname, sym("apply")) {
                if (arg_vals.is_none() || tail(arg_vals).is_none()) {
                    xae_raise_arity_min("apply", 2, xae_proper_list_len_loop(arg_vals, 0))
                } else {
                    xae_apply_tail_d(head(arg_vals), xae_flatten_apply_args(head(arg_vals), tail(arg_vals), None, 0), genv, d)
                }
            } else {
                xae_dispatch_builtin_d(bname, arg_vals, genv, d)
            }
        } else {
            xae_raise("Not callable")
        }
    }
}

/// Tail-applies builtins or interpreted closures, enforcing arity, runtime type guards, contracts, and typed TCO.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_apply_tail(fn_: Val, arg_vals: Val, genv: Val) -> Val {
    xae_apply_tail_d(fn_, arg_vals, genv, xae_genv_depth(genv))
}

/// Matches a fixed-length (list ...) pattern element-by-element against a runtime list value.
pub fn xae_match_list_elems(pats: Val, val: Val, lenv: Val, genv: Val) -> Val {
    if pats.is_none() {
        if val.is_none() {
            cons(true, lenv)
        } else {
            None
        }
    } else if (!pairp(val)) {
        None
    } else {
        let r1 = xae_match_pat(head(pats), head(val), lenv, genv);
        if r1.is_none() {
            None
        } else {
            xae_match_list_elems(tail(pats), tail(val), tail(r1), genv)
        }
    }
}

/// Matches positional sub-patterns against vector or struct/ADT payload slots starting at a given index.
pub fn xae_match_vec_elems(pats: Val, val: Val, idx: Val, n: Val, lenv: Val, genv: Val) -> Val {
    if (idx >= n) {
        cons(true, lenv)
    } else {
        let r1 = xae_match_pat(head(pats), al_at(val, idx), lenv, genv);
        if r1.is_none() {
            None
        } else {
            xae_match_vec_elems(tail(pats), val, al_wrap((idx + 1)), n, tail(r1), genv)
        }
    }
}

/// Evaluates an (or ...) pattern left-to-right, returning bindings from the first matching alternative.
pub fn xae_match_or_pats(pats: Val, val: Val, lenv: Val, genv: Val) -> Val {
    if pats.is_none() {
        None
    } else {
        let r1 = xae_match_pat(head(pats), val, lenv, genv);
        if al_truthy(r1) {
            r1
        } else {
            xae_match_or_pats(tail(pats), val, lenv, genv)
        }
    }
}

/// Looks up a struct or ADT variant descriptor in the registry with case-insensitive symbol fallback.
pub fn xae_struct_lookup(s: Val, smap: XaeSymMap) -> Val {
    al_or(
        smap.get(s),
        || (if symbolp(s) { smap.get(string_to_symbol(string_downcase(s.to_string()))) } else { None })
    )
}

/// Tests whether a symbol names a registered ADT variant (identified by an integer variant tag).
pub fn xae_is_adt_variant_sym_p(s: Val, smap: XaeSymMap) -> bool {
    if (!symbolp(s)) {
        None
    } else {
        let st = xae_struct_lookup(s, smap);
        ((!st.is_none()) && numberp(head(st)))
    }
}

/// Determines whether a match form targets an ADT so exhaustiveness, wildcard, and t/else rules match AOT.
pub fn xae_is_adt_match_p(cls: Val, smap: XaeSymMap) -> bool {
    if (cls.is_none() || (!pairp(cls))) {
        None
    } else {
        let cl = head(cls);
        if (!pairp(cl)) {
            xae_is_adt_match_p(tail(cls), smap)
        } else {
            let pat = head(cl);
            if (pairp(pat) && symbolp(head(pat))) {
                if al_truthy(xae_is_adt_variant_sym_p(head(pat), smap)) {
                    true
                } else {
                    xae_is_adt_match_p(tail(cls), smap)
                }
            } else if symbolp(pat) {
                let sn = string_downcase(pat.to_string());
                if ((sn == "_") || (sn == "else") || (sn == "t") || (sn == "nil")) {
                    xae_is_adt_match_p(tail(cls), smap)
                } else if al_truthy(xae_is_adt_variant_sym_p(pat, smap)) {
                    true
                } else {
                    xae_is_adt_match_p(tail(cls), smap)
                }
            } else {
                xae_is_adt_match_p(tail(cls), smap)
            }
        }
    }
}

/// Normalizes a bare top-level else clause head to the non-binding wildcard _ in every match and recv-match
/// (top-level t only in ADT matches), like the compiler; an else nested in a pattern is an ordinary variable.
pub fn xae_norm_top_pat(pat: Val, is_adt: Val) -> Val {
    if (symbolp(pat) && (!pat.is_none()) && (string_downcase(pat.to_string()) == "else")) {
        sym("_")
    } else if (al_truthy(is_adt) && al_eq(pat, true)) {
        sym("_")
    } else {
        pat
    }
}

/// Matches a single pattern (literal, variable, wildcard, list, cons, vec, or, struct, ADT variant) against a value.
pub fn xae_match_pat(pat: Val, val: Val, lenv: Val, genv: Val) -> Val {
    if pat.is_none() {
        if val.is_none() {
            cons(true, lenv)
        } else {
            None
        }
    } else if al_eq(pat, true) {
        if al_eq(val, true) {
            cons(true, lenv)
        } else {
            None
        }
    } else if (numberp(pat) || stringp(pat)) {
        if (val == pat) {
            cons(true, lenv)
        } else {
            None
        }
    } else if symbolp(pat) {
        if al_eq(pat, sym("_")) {
            cons(true, lenv)
        } else if al_eq(pat, None) {
            if val.is_none() {
                cons(true, lenv)
            } else {
                None
            }
        } else if al_eq(pat, true) {
            if al_eq(val, true) {
                cons(true, lenv)
            } else {
                None
            }
        } else {
            let st = xae_struct_lookup(pat, xae_genv_structs(genv));
            if ((!st.is_none()) && numberp(head(st))) {
                let vtag = head(st);
                let nf = tail(st);
                if (!(nf == 0)) {
                    xae_raise(concat("match: wrong arity for variant ", pat.to_string()))
                } else if (vecp(val) && (val.len() == 1) && numberp(al_at(val, 0)) && (al_at(val, 0) == vtag)) {
                    cons(true, lenv)
                } else {
                    None
                }
            } else {
                cons(true, cons(cons(pat, val), lenv))
            }
        }
    } else if (!pairp(pat)) {
        if (val == pat) {
            cons(true, lenv)
        } else {
            None
        }
    } else {
        let hd = head(pat);
        let pargs = tail(pat);
        if (!symbolp(hd)) {
            xae_raise("match: invalid pattern")
        } else if al_eq(hd, sym("quote")) {
            if (pairp(pargs) && (val == head(pargs))) {
                cons(true, lenv)
            } else {
                None
            }
        } else if al_eq(hd, sym("__xa_vec_lit")) {
            if (val == apply(vec, pargs)) {
                cons(true, lenv)
            } else {
                None
            }
        } else if al_eq(hd, sym("list")) {
            xae_match_list_elems(pargs, val, lenv, genv)
        } else if al_eq(hd, sym("cons")) {
            if (!(pairp(pargs) && pairp(tail(pargs)) && tail(tail(pargs)).is_none())) {
                xae_raise("match: cons pattern expects 2 args")
            } else if (!pairp(val)) {
                None
            } else {
                let r1 = xae_match_pat(head(pargs), head(val), lenv, genv);
                if r1.is_none() {
                    None
                } else {
                    xae_match_pat(head(tail(pargs)), tail(val), tail(r1), genv)
                }
            }
        } else if al_eq(hd, sym("vec")) {
            let k = xae_proper_list_len_loop(pargs, 0);
            if (vecp(val) && (val.len() == k)) {
                xae_match_vec_elems(pargs, val, 0, k, lenv, genv)
            } else {
                None
            }
        } else if al_eq(hd, sym("or")) {
            xae_match_or_pats(pargs, val, lenv, genv)
        } else {
            let st = xae_struct_lookup(hd, xae_genv_structs(genv));
            if st.is_none() {
                xae_raise(concat("match: unknown pattern head: ", hd.to_string()))
            } else {
                let tag = head(st);
                let nf = tail(st);
                let np = xae_proper_list_len_loop(pargs, 0);
                if (!(np == nf)) {
                    xae_raise(concat("match: wrong arity for struct ", hd.to_string()))
                } else if (vecp(val) && (val.len() == al_wrap((nf + 1))) && (al_at(val, 0) == tag)) {
                    xae_match_vec_elems(pargs, val, 1, al_wrap((nf + 1)), lenv, genv)
                } else {
                    None
                }
            }
        }
    }
}

/// Checks a sequence of sub-patterns for duplicate bound variable names.
pub fn xae_pat_check_dups_list(pats: Val, genv: Val, seen: Val) -> Val {
    if pats.is_none() {
        seen
    } else if (!pairp(pats)) {
        xae_raise("match: invalid pattern list")
    } else {
        xae_pat_check_dups_list(tail(pats), genv, xae_pat_check_dups(head(pats), genv, seen))
    }
}

/// Checks duplicate variables within each (or ...) alternative against the shared outer seen set.
pub fn xae_pat_check_dups_or(pats: Val, genv: Val, base_seen: Val, merged_seen: Val) -> Val {
    if pats.is_none() {
        merged_seen
    } else if (!pairp(pats)) {
        xae_raise("match: invalid or pattern")
    } else {
        let bseen = xae_pat_check_dups(head(pats), genv, base_seen);
        xae_pat_check_dups_or(tail(pats), genv, base_seen, map_merge(merged_seen, bseen))
    }
}

/// Rejects duplicate pattern variable bindings within a match arm for compiler parity.
pub fn xae_pat_check_dups(pat: Val, genv: Val, seen: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        seen
    } else if symbolp(pat) {
        if (al_eq(pat, sym("_")) || al_eq(pat, None) || al_eq(pat, true)) {
            seen
        } else {
            let st = xae_struct_lookup(pat, xae_genv_structs(genv));
            if ((!st.is_none()) && numberp(head(st))) {
                seen
            } else if seen.contains_key(pat) {
                xae_raise(concat("Match error: duplicate pattern variable ", pat.to_string()))
            } else {
                map_put(seen, pat, true)
            }
        }
    } else if (!pairp(pat)) {
        seen
    } else {
        let hd = head(pat);
        let pargs = tail(pat);
        if (!symbolp(hd)) {
            xae_raise("match: invalid pattern")
        } else if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit"))) {
            if al_truthy(xae_proper_list_p(pargs)) {
                seen
            } else {
                xae_raise("match: invalid pattern list")
            }
        } else if al_eq(hd, sym("or")) {
            xae_pat_check_dups_or(pargs, genv, seen, seen)
        } else {
            xae_pat_check_dups_list(pargs, genv, seen)
        }
    }
}

/// Collects the variables one or-pattern alternative binds (a nested or-pattern contributes its first
/// alternative), mirroring the compiler's binder-consistency rule.
pub fn xae_pat_or_vars(pat: Val, genv: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        if (al_eq(pat, sym("_")) || al_eq(pat, None) || al_eq(pat, true)) {
            acc
        } else {
            let st = xae_struct_lookup(pat, xae_genv_structs(genv));
            if ((!st.is_none()) && numberp(head(st))) {
                acc
            } else {
                map_put(acc, pat, true)
            }
        }
    } else if ((!pairp(pat)) || (!symbolp(head(pat)))) {
        acc
    } else if (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))) {
        acc
    } else if al_eq(head(pat), sym("or")) {
        if pairp(tail(pat)) {
            xae_pat_or_vars(head(tail(pat)), genv, acc)
        } else {
            acc
        }
    } else {
        xae_pat_or_vars_list(tail(pat), genv, acc)
    }
}

/// Folds xae-pat-or-vars over the sub-patterns of a compound pattern.
pub fn xae_pat_or_vars_list(pats: Val, genv: Val, acc: Val) -> Val {
    if pairp(pats) {
        xae_pat_or_vars_list(tail(pats), genv, xae_pat_or_vars(head(pats), genv, acc))
    } else {
        acc
    }
}

/// Tests whether every key of a variable list is present in a variable map.
pub fn xae_var_keys_in_p(ks: Val, m: Val) -> Val {
    if ks.is_none() {
        true
    } else if m.contains_key(head(ks)) {
        xae_var_keys_in_p(tail(ks), m)
    } else {
        None
    }
}

/// Rejects an or-pattern alternative whose bound variables differ from the first alternative's.
pub fn xae_pat_check_or_alts(alts: Val, genv: Val, ref_: Val) -> Val {
    if alts.is_none() {
        true
    } else {
        let vs = xae_pat_or_vars(head(alts), genv, HashMap::new());
        if ((vs.len() == ref_.len()) && al_truthy(xae_var_keys_in_p(map_keys(vs), ref_))) {
            xae_pat_check_or_alts(tail(alts), genv, ref_)
        } else {
            xae_raise("Match error: or-pattern alternatives must bind identical variables")
        }
    }
}

/// Validates every or-pattern nested anywhere in a match pattern (non-empty proper list, identical binders),
/// raising the compiler's diagnostics.
pub fn xae_pat_check_ors(pat: Val, genv: Val) -> Val {
    if ((!pairp(pat)) || (!symbolp(head(pat)))) {
        true
    } else if (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))) {
        true
    } else {
        if al_eq(head(pat), sym("or")) {
            if (tail(pat).is_none() || (xae_proper_list_len_loop(tail(pat), 0) < 0)) {
                xae_raise("Match error: invalid or-pattern");
            } else {
                xae_pat_check_or_alts(tail(tail(pat)), genv, xae_pat_or_vars(head(tail(pat)), genv, HashMap::new()));
            }
        } else {
            true;
        }
        xae_pat_check_ors_list(tail(pat), genv)
    }
}

/// Applies xae-pat-check-ors to each sub-pattern of a compound pattern.
pub fn xae_pat_check_ors_list(pats: Val, genv: Val) -> Val {
    if pairp(pats) {
        xae_pat_check_ors(head(pats), genv);
        xae_pat_check_ors_list(tail(pats), genv)
    } else {
        true
    }
}

/// Parses a match clause into #(pat has-guard guard-expr body-forms), validating optional :when guards.
pub fn xae_split_match_clause(cl: Val) -> Val {
    if ((!pairp(cl)) || (xae_proper_list_len_loop(cl, 0) < 0)) {
        xae_raise("Match error: invalid match clause")
    } else {
        let pat = head(cl);
        let crest = tail(cl);
        if (pairp(crest) && symbolp(head(crest)) && (string_downcase(head(crest).to_string()) == ":when")) {
            if (!pairp(tail(crest))) {
                xae_raise("Match error: :when expects guard expression")
            } else if (!pairp(tail(tail(crest)))) {
                xae_raise("Match error: missing body after :when guard")
            } else {
                vec![pat, true, head(tail(crest)), tail(tail(crest))]
            }
        } else {
            vec![pat, None, true, crest]
        }
    }
}

/// Validates all match arms up front for syntax, duplicate binders, and unreachable arms after ADT wildcards.
pub fn xae_validate_match_clauses(cls: Val, genv: Val, is_adt: Val) -> Val {
    if cls.is_none() {
        true
    } else if (!pairp(cls)) {
        xae_raise("Malformed match clauses")
    } else {
        let sc = xae_split_match_clause(head(cls));
        let pat = al_at(sc, 0);
        let npat = xae_norm_top_pat(pat, is_adt);
        xae_pat_check_dups(npat, genv, HashMap::new());
        xae_pat_check_ors(npat, genv);
        if (al_truthy(is_adt) && (!(al_truthy(al_at(sc, 1)))) && al_eq(npat, sym("_")) && pairp(tail(cls))) {
            xae_raise("Match error: unreachable arm after wildcard")
        } else {
            xae_validate_match_clauses(tail(cls), genv, is_adt)
        }
    }
}

/// Evaluates match arms in order with explicit unboxed depth `d`, preserving tail-call optimization for arm bodies.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_match_clauses_d(scrut: Val, cls: Val, lenv: Val, genv: Val, is_adt: Val, d: i64) -> Val {
    if cls.is_none() {
        if al_truthy(is_adt) {
            xae_raise("Match failure")
        } else {
            (None, genv)
        }
    } else if (!pairp(cls)) {
        xae_raise("Malformed match clauses")
    } else {
        let sc = xae_split_match_clause(head(cls));
        let pat = al_at(sc, 0);
        let hasg = al_at(sc, 1);
        let guard = al_at(sc, 2);
        let body = al_at(sc, 3);
        let res = xae_match_pat(xae_norm_top_pat(pat, is_adt), scrut, lenv, genv);
        if res.is_none() {
            xae_eval_match_clauses_d(scrut, tail(cls), lenv, genv, is_adt, d)
        } else if (!al_truthy(hasg)) {
            if body.is_none() {
                (None, genv)
            } else {
                xae_eval_seq_d(body, tail(res), genv, d)
            }
        } else {
            let (gv, ng) = xae_eval_nt_d(guard, tail(res), genv, d);
            if al_truthy(gv) {
                if body.is_none() {
                    (None, ng)
                } else {
                    xae_eval_seq_d(body, tail(res), ng, d)
                }
            } else {
                xae_eval_match_clauses_d(scrut, tail(cls), lenv, ng, is_adt, d)
            }
        }
    }
}

/// Evaluates match arms in order with optional :when guards, raising Match failure on unmatched ADT scrutinees.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_match_clauses(scrut: Val, cls: Val, lenv: Val, genv: Val, is_adt: Val) -> Val {
    xae_eval_match_clauses_d(scrut, cls, lenv, genv, is_adt, xae_genv_depth(genv))
}

/// Recognizes built-in Alien type names and reserved keywords that cannot be used as generic type parameters.
pub fn xae_known_type_sym_p(sym_2: Val) -> Val {
    if (!symbolp(sym_2)) {
        None
    } else {
        let s = string_downcase(sym_2.to_string());
        (
            (s == "i64") ||
            (
                (s == "int") ||
                (
                    (s == "fixnum") ||
                    (
                        (s == "f64") ||
                        (
                            (s == "float") ||
                            (
                                (s == "bool") ||
                                (
                                    (s == "boolean") ||
                                    (
                                        (s == "str") ||
                                        (
                                            (s == "string") ||
                                            (
                                                (s == "sym") ||
                                                (
                                                    (s == "symbol") ||
                                                    (
                                                        (s == "slice") ||
                                                        (
                                                            (s == "f64-vec") ||
                                                            (
                                                                (s == "i64-vec") ||
                                                                (
                                                                    (s == "f32-vec") ||
                                                                    (
                                                                        (s == "i32-vec") ||
                                                                        (
                                                                            (s == "u8-vec") ||
                                                                            (
                                                                                (s == "vec") ||
                                                                                (
                                                                                    (s == "vector") ||
                                                                                    (
                                                                                        (s == "pvec") ||
                                                                                        (
                                                                                            (s == "map") ||
                                                                                            (
                                                                                                (s == "pid") ||
                                                                                                (
                                                                                                    (s == "any") ||
                                                                                                    (
                                                                                                        (s == "t") ||
                                                                                                        (
                                                                                                            (s == "nil") ||
                                                                                                            (
                                                                                                                (s == "_") ||
                                                                                                                (
                                                                                                                    (s == "list") ||
                                                                                                                    (
                                                                                                                        (s == "pair") ||
                                                                                                                        (
                                                                                                                            (s == "fn") ||
                                                                                                                            (
                                                                                                                                (s == "function") ||
                                                                                                                                (
                                                                                                                                    (s == "values") ||
                                                                                                                                    ((s == "struct") || ((s == "data") || ((s == "type") || ((s == "module") || (s == "import")))))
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
}

/// Recognizes built-in atomic type names valid bare in type positions (excluding declaration keywords).
pub fn xae_atomic_type_sym_p(sym_2: Val) -> Val {
    if (!symbolp(sym_2)) {
        None
    } else {
        let s = string_downcase(sym_2.to_string());
        (
            (s == "i64") ||
            (
                (s == "int") ||
                (
                    (s == "fixnum") ||
                    (
                        (s == "f64") ||
                        (
                            (s == "float") ||
                            (
                                (s == "bool") ||
                                (
                                    (s == "boolean") ||
                                    (
                                        (s == "str") ||
                                        (
                                            (s == "string") ||
                                            (
                                                (s == "sym") ||
                                                (
                                                    (s == "symbol") ||
                                                    (
                                                        (s == "slice") ||
                                                        (
                                                            (s == "f64-vec") ||
                                                            (
                                                                (s == "i64-vec") ||
                                                                (
                                                                    (s == "f32-vec") ||
                                                                    (
                                                                        (s == "i32-vec") ||
                                                                        (
                                                                            (s == "u8-vec") ||
                                                                            (
                                                                                (s == "vec") ||
                                                                                (
                                                                                    (s == "vector") ||
                                                                                    (
                                                                                        (s == "pvec") ||
                                                                                        (
                                                                                            (s == "map") ||
                                                                                            (
                                                                                                (s == "pid") ||
                                                                                                (
                                                                                                    (s == "any") ||
                                                                                                    (
                                                                                                        (s == "t") ||
                                                                                                        (
                                                                                                            (s == "nil") ||
                                                                                                            ((s == "_") || ((s == "list") || ((s == "pair") || ((s == "fn") || (s == "function")))))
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
                                )
                            )
                        )
                    )
                )
            )
        )
    }
}

/// Lists the container base types eligible for ! uniqueness/FBIP annotations.
pub fn xae_type_fbip_base_p(s: Val) -> Val {
    (
        (s == "vec") ||
        (
            (s == "map") ||
            (
                (s == "i64-vec") ||
                ((s == "f64-vec") || ((s == "f32-vec") || ((s == "i32-vec") || (s == "u8-vec"))))
            )
        )
    )
}

/// Tests whether a symbol starts with '!' (used for capability and uniqueness type annotations).
pub fn xae_sym_bang_p(x: Val) -> Val {
    if symbolp(x) {
        {
            let s = x.to_string();
            ((s.len() > 0) && (al_at(s, 0) == 33))
        }
    } else {
        None
    }
}

/// Validates a !-prefixed uniqueness type annotation and returns its lowercase base container name.
pub fn xae_check_bang_type(typ: Val) -> Val {
    let s = (if stringp(typ) { typ } else { typ.to_string() });
    let base = if (s.len() > 1) {
        string_downcase((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        ""
    };
    if al_truthy(xae_type_fbip_base_p(base)) {
        base
    } else {
        xae_raise("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec")
    }
}

/// Validates every type expression element in a proper type argument list with the given allow-bang policy.
pub fn xae_validate_type_expr_list(xs: Val, allow_bang: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xae_validate_type_expr_bangs_in(head(xs), allow_bang);
        xae_validate_type_expr_list(tail(xs), allow_bang)
    } else {
        xae_raise("Type error: malformed type argument list")
    }
}

/// Validates !-uniqueness annotations (disallowing nested !), container arities, and non-type/reserved/wildcard args inside type expressions.
pub fn xae_validate_type_expr_bangs_in(texpr: Val, allow_bang: Val) -> Val {
    if texpr.is_none() {
        if al_truthy(allow_bang) {
            true
        } else {
            xae_raise("Type error: invalid type argument nil")
        }
    } else if symbolp(texpr) {
        if al_truthy(xae_sym_bang_p(texpr)) {
            if al_truthy(allow_bang) {
                xae_check_bang_type(texpr);
                true
            } else {
                xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
            }
        } else if (!al_truthy(allow_bang)) {
            let s = string_downcase(texpr.to_string());
            if ((s == "values") ||
                (s == "struct") ||
                (s == "data") ||
                (s == "type") ||
                (s == "module") ||
                (s == "import") ||
                (s == "_") ||
                (s == "nil") ||
                (s == "t")) {
                xae_raise(concat("Type error: invalid type argument ", s))
            } else {
                true
            }
        } else {
            true
        }
    } else if pairp(texpr) {
        if (symbolp(head(texpr)) && (!head(texpr).is_none()) && (xae_proper_list_len_loop(texpr, 0) >= 0)) {
            let hd = head(texpr);
            let args = tail(texpr);
            let isb = xae_sym_bang_p(hd);
            let s = (if al_truthy(isb) { xae_check_bang_type(hd) } else { string_downcase(hd.to_string()) });
            let n = xae_proper_list_len_loop(args, 0);
            if (al_truthy(isb) && (!al_truthy(allow_bang))) {
                xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
            } else if (al_truthy(isb) && (s == "vec")) {
                if (!(n == 1)) {
                    xae_raise("Type error: !vec expects 1 type argument")
                } else {
                    xae_validate_type_expr_list(args, None)
                }
            } else if (al_truthy(isb) && (s == "map")) {
                if (!(n == 2)) {
                    xae_raise("Type error: !map expects 2 type arguments")
                } else {
                    xae_validate_type_expr_list(args, None)
                }
            } else if al_truthy(isb) {
                xae_raise(concat("Type error: uniqueness annotation !", s, " cannot be parameterized"))
            } else if ((s == "vec") || (s == "list") || (s == "pvec")) {
                if (!(n == 1)) {
                    xae_raise(concat("Type error: ", s, " expects 1 type argument"))
                } else {
                    xae_validate_type_expr_list(args, None)
                }
            } else if ((s == "map") || (s == "pair")) {
                if (!(n == 2)) {
                    xae_raise(concat("Type error: ", s, " expects 2 type arguments"))
                } else {
                    xae_validate_type_expr_list(args, None)
                }
            } else if (s == "values") {
                if (n < 1) {
                    xae_raise("Type error: values expects at least 1 type argument")
                } else {
                    xae_validate_type_expr_list(args, None)
                }
            } else if (s == "struct") {
                if ((!(n == 1)) || (!symbolp(head(args))) || head(args).is_none()) {
                    xae_raise("Type error: invalid struct type specifier")
                } else {
                    true
                }
            } else if ((s == "fn") || (s == "function")) {
                if ((!(n == 2)) || (xae_proper_list_len_loop(head(args), 0) < 0)) {
                    xae_raise(concat("Type error: invalid ", s, " type specifier"))
                } else {
                    xae_validate_type_expr_list(head(args), None);
                    xae_validate_type_expr_bangs_in(head(tail(args)), None)
                }
            } else {
                xae_validate_type_expr_list(args, None)
            }
        } else {
            xae_raise(concat("Type error: invalid type expression ", xae_format_sexp(texpr)))
        }
    } else {
        if al_truthy(allow_bang) {
            xae_raise(concat("Type error: invalid type expression ", xae_format_sexp(texpr)))
        } else {
            xae_raise(concat("Type error: invalid type argument ", xae_format_sexp(texpr)))
        }
    }
}

/// Top-level entry validating !-uniqueness annotations and container type arguments inside a type expression.
pub fn xae_validate_type_expr_bangs(texpr: Val) -> Val {
    xae_validate_type_expr_bangs_in(texpr, true)
}

/// Recognizes built-in parameterized type constructors (vec, list, map, pair, values, fn, struct).
pub fn xae_builtin_type_ctor_p(s: Val) -> Val {
    (
        (s == "vec") ||
        (
            (s == "pvec") ||
            (
                (s == "list") ||
                ((s == "map") || ((s == "pair") || ((s == "values") || ((s == "fn") || (s == "struct")))))
            )
        )
    )
}

/// Validates and lowercases generic type parameters, rejecting reserved names, slashes, !-prefixes, and duplicates.
pub fn xae_parse_tparams_loop(ps: Val, nstr: Val, seen: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        if (!symbolp(p)) {
            xae_raise(concat("Type error: invalid type parameter ", p.to_string(), " in ", nstr))
        } else {
            let raw = p.to_string();
            let low = string_downcase(raw);
            if ((raw.len() == 0) ||
                (al_at(raw, 0) == 33) ||
                (string_find(raw, "/", 0) >= 0) ||
                al_truthy(xae_known_type_sym_p(p))) {
                xae_raise(concat("Type error: invalid type parameter ", raw, " in ", nstr))
            } else if seen.contains_key(low) {
                xae_raise(concat("Type error: duplicate type parameter ", low, " in ", nstr))
            } else {
                xae_parse_tparams_loop(tail(ps), nstr, map_put(seen, low, true), cons(low, acc))
            }
        }
    }
}

/// Parses a struct or data type header (bare name or generic (Name T ...)) into #(name arity tparams).
pub fn xae_parse_type_hdr(hdr: Val, errpfx: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none())) {
        vec![string_downcase(hdr.to_string()), 0, None]
    } else if (pairp(hdr) &&
        (xae_proper_list_len_loop(hdr, 0) >= 0) &&
        symbolp(head(hdr)) &&
        (!head(hdr).is_none())) {
        let nstr = string_downcase(head(hdr).to_string());
        if (!pairp(tail(hdr))) {
            xae_raise(concat("Type error: generic ", nstr, " expects at least 1 type parameter"))
        } else {
            let tps = xae_parse_tparams_loop(tail(hdr), nstr, HashMap::new(), None);
            vec![nstr, xae_proper_list_len_loop(tps, 0), tps]
        }
    } else {
        xae_raise(concat(errpfx, ": expected type name"))
    }
}

/// Extracts the function or type name symbol from a plain symbol or generic (Name T ...) header, or nil if invalid.
pub fn xae_def_hdr_name(hdr: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none())) {
        hdr
    } else if (pairp(hdr) && symbolp(head(hdr)) && (!head(hdr).is_none())) {
        head(hdr)
    } else {
        None
    }
}

/// Parses a def/def-/defun/defun-local header (name or (name tp1 ...)) into #(name-sym tparams tpset), rejecting invalid headers.
pub fn xae_parse_fn_hdr(hdr: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none())) {
        vec![hdr, None, HashMap::new()]
    } else if pairp(hdr) {
        if (xae_proper_list_len_loop(hdr, 0) < 0) {
            xae_raise("Type error: malformed generic function header")
        } else if ((!symbolp(head(hdr))) || head(hdr).is_none()) {
            xae_raise("Type error: invalid generic function header")
        } else if (!pairp(tail(hdr))) {
            xae_raise(concat("Type error: generic ", string_downcase(head(hdr).to_string()), " expects at least 1 type parameter"))
        } else {
            let nstr = string_downcase(head(hdr).to_string());
            let tps = xae_parse_tparams_loop(tail(hdr), nstr, HashMap::new(), None);
            vec![head(hdr), tps, xae_tparam_set(tps, HashMap::new())]
        }
    } else {
        xae_raise("defun requires name, params, and body")
    }
}

/// Parses a (type Alias ...) or (type (Alias tp1 ...) ...) header into #(name arity tparams), rejecting reserved or invalid names.
pub fn xae_parse_type_alias_hdr(hdr: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none())) {
        let raw = hdr.to_string();
        let low = string_downcase(raw);
        if ((raw.len() == 0) || al_truthy(xae_sym_bang_p(hdr)) || al_truthy(xae_known_type_sym_p(hdr))) {
            xae_raise(concat("Type error: invalid type alias name ", raw))
        } else {
            vec![low, 0, None]
        }
    } else if pairp(hdr) {
        if (xae_proper_list_len_loop(hdr, 0) < 0) {
            xae_raise("Type error: malformed type alias header")
        } else if ((!symbolp(head(hdr))) || head(hdr).is_none()) {
            xae_raise("Type error: invalid type alias header")
        } else {
            let raw = head(hdr).to_string();
            let low = string_downcase(raw);
            if ((raw.len() == 0) ||
                al_truthy(xae_sym_bang_p(head(hdr))) ||
                al_truthy(xae_known_type_sym_p(head(hdr)))) {
                xae_raise(concat("Type error: invalid type alias name ", raw))
            } else if (!pairp(tail(hdr))) {
                xae_raise(concat("Type error: generic ", low, " expects at least 1 type parameter"))
            } else {
                let tps = xae_parse_tparams_loop(tail(hdr), low, HashMap::new(), None);
                vec![low, xae_proper_list_len_loop(tps, 0), tps]
            }
        }
    } else {
        xae_raise("Type error: invalid type alias header")
    }
}

/// Scans for the rightmost '/' in a qualified name to separate module prefix from local type name.
pub fn xae_split_mod_prefix_loop(s: String, i: i64, last: i64) -> XaeStrPair {
    if (i >= s.len()) {
        if (last < 0) {
            cons("", s)
        } else {
            cons(
                (&s[0..al_wrap((last + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&s[al_wrap((last + 1))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        }
    } else {
        xae_split_mod_prefix_loop(s, al_wrap((i + 1)), (if (al_at(s, i) == 47) { i } else { last }))
    }
}

/// Splits a possibly module-qualified type name into (prefix-with-slash . base-name).
pub fn xae_split_mod_prefix(s: String) -> XaeStrPair {
    xae_split_mod_prefix_loop(s, 0, -1)
}

/// Queries the registered generic type-parameter arity for a declared struct, data type, or type alias.
pub fn xae_lookup_tdecl_arity(nm: String, smap: XaeSymMap) -> Val {
    let hit = smap.get(string_to_symbol(concat("__typ_decl:", nm)));
    if (!hit.is_none()) {
        hit
    } else {
        None
    }
}

/// Looks up a registered type alias record #(tparams rhs) by lowercase name, returning nil when absent.
pub fn xae_lookup_alias(nm: String, smap: XaeSymMap) -> Val {
    smap.get(string_to_symbol(concat("__typ_alias:", nm)))
}

/// Collects all alias names referenced across a list of type expressions for cycle detection.
pub fn xae_alias_refs_list(xs: Val, tpset: XaeStrSet, smap: XaeSymMap, acc: XaeStrList) -> XaeStrList {
    if (!pairp(xs)) {
        acc
    } else {
        xae_alias_refs_list(tail(xs), tpset, smap, xae_alias_refs_loop(head(xs), tpset, smap, acc))
    }
}

/// Walks a type expression collecting every referenced type alias name while ignoring bound type parameters.
pub fn xae_alias_refs_loop(texpr: Val, tpset: XaeStrSet, smap: XaeSymMap, acc: XaeStrList) -> XaeStrList {
    if texpr.is_none() {
        acc
    } else if symbolp(texpr) {
        if al_truthy(xae_sym_bang_p(texpr)) {
            acc
        } else {
            let s = string_downcase(texpr.to_string());
            if (tpset.contains_key(s) || (xae_lookup_alias(s, smap)).is_none()) {
                acc
            } else {
                cons(s, acc)
            }
        }
    } else if (pairp(texpr) &&
        (xae_proper_list_len_loop(texpr, 0) >= 0) &&
        symbolp(head(texpr)) &&
        (!head(texpr).is_none())) {
        let hd = head(texpr);
        let hs = string_downcase(hd.to_string());
        let args = tail(texpr);
        let acc1 = if (al_truthy(xae_sym_bang_p(hd)) || (xae_lookup_alias(hs, smap)).is_none()) {
            acc
        } else {
            cons(hs, acc)
        };
        if (((hs == "fn") || (hs == "function")) &&
            pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none()) {
            xae_alias_refs_loop(head(tail(args)), tpset, smap, xae_alias_refs_list(head(args), tpset, smap, acc1))
        } else {
            xae_alias_refs_list(args, tpset, smap, acc1)
        }
    } else if pairp(texpr) {
        xae_alias_refs_loop(tail(texpr), tpset, smap, xae_alias_refs_loop(head(texpr), tpset, smap, acc))
    } else {
        acc
    }
}

/// Runs DFS cycle detection over a list of alias dependency names, threading the completed-node set.
pub fn xae_alias_check_dfs_list(refs: XaeStrList, visiting: XaeStrSet, done: XaeStrSet, smap: XaeSymMap) -> XaeStrSet {
    if refs.is_none() {
        done
    } else {
        xae_alias_check_dfs_list(tail(refs), visiting, xae_alias_check_dfs(head(refs), visiting, done, smap), smap)
    }
}

/// Detects direct or mutual cycles in type alias definitions via DFS and raises a Type error on cycles.
pub fn xae_alias_check_dfs(nm: String, visiting: XaeStrSet, done: XaeStrSet, smap: XaeSymMap) -> XaeStrSet {
    if visiting.contains_key(nm) {
        xae_raise(concat("Type error: cyclic type alias ", nm))
    } else if done.contains_key(nm) {
        done
    } else {
        let arec = xae_lookup_alias(nm, smap);
        if arec.is_none() {
            map_put(done, nm, true)
        } else {
            let tpset = xae_tparam_set(al_at(arec, 0), HashMap::new());
            let rhs = al_at(arec, 1);
            let refs = xae_alias_refs_loop(rhs, tpset, smap, None);
            let done1 = xae_alias_check_dfs_list(refs, map_put(visiting, nm, true), done, smap);
            map_put(done1, nm, true)
        }
    }
}

/// Checks all registered type alias names in a batch for direct or mutual dependency cycles.
pub fn xae_alias_check_all(names: XaeStrList, done: XaeStrSet, smap: XaeSymMap) -> XaeStrSet {
    if names.is_none() {
        done
    } else {
        xae_alias_check_all(tail(names), xae_alias_check_dfs(head(names), HashMap::new(), done, smap), smap)
    }
}

/// Validates every element of a type argument list against declared types, arities, and in-scope type parameters.
pub fn xae_validate_type_list(xs: Val, smap: Val, tpset: Val, intarg: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xae_validate_type_expr(head(xs), smap, tpset, intarg);
        xae_validate_type_list(tail(xs), smap, tpset, intarg)
    } else {
        xae_raise("Type error: malformed type argument list")
    }
}

/// Strictly validates a surface type expression: !-uniqueness, builtin/user/alias arities, fn types, and scoped type params.
pub fn xae_validate_type_expr(texpr: Val, smap: Val, tpset: Val, intarg: Val) -> Val {
    if texpr.is_none() {
        if al_truthy(intarg) {
            xae_raise("Type error: invalid type argument nil")
        } else {
            true
        }
    } else if symbolp(texpr) {
        let s = string_downcase(texpr.to_string());
        if al_truthy(xae_sym_bang_p(texpr)) {
            if al_truthy(intarg) {
                xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
            } else {
                xae_check_bang_type(texpr);
                true
            }
        } else if al_truthy(xae_atomic_type_sym_p(texpr)) {
            if (al_truthy(intarg) && ((s == "t") || (s == "nil") || (s == "_"))) {
                xae_raise(concat("Type error: invalid type argument ", s))
            } else {
                true
            }
        } else if al_truthy(xae_known_type_sym_p(texpr)) {
            xae_raise(concat("Type error: invalid type expression ", s))
        } else if tpset.contains_key(s) {
            true
        } else {
            let ar = xae_lookup_tdecl_arity(s, smap);
            if ar.is_none() {
                xae_raise(concat("Type error: unknown type ", s))
            } else if (ar == 0) {
                true
            } else {
                xae_raise(concat("Type error: type ", s, " expects ", ar.to_string(), (if (ar == 1) { " type argument, got 0" } else { " type arguments, got 0" })))
            }
        }
    } else if pairp(texpr) {
        if (!((xae_proper_list_len_loop(texpr, 0) >= 0) && symbolp(head(texpr)) && (!head(texpr).is_none()))) {
            xae_raise(concat("Type error: invalid type expression ", xae_format_sexp(texpr)))
        } else {
            let hd = head(texpr);
            let args = tail(texpr);
            let isb = xae_sym_bang_p(hd);
            let s = (if al_truthy(isb) { xae_check_bang_type(hd) } else { string_downcase(hd.to_string()) });
            let n = xae_proper_list_len_loop(args, 0);
            if (al_truthy(isb) && al_truthy(intarg)) {
                xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
            } else if (al_truthy(isb) && (s == "vec")) {
                if (!(n == 1)) {
                    xae_raise("Type error: !vec expects 1 type argument")
                } else {
                    xae_validate_type_expr(head(args), smap, tpset, true)
                }
            } else if (al_truthy(isb) && (s == "map")) {
                if (!(n == 2)) {
                    xae_raise("Type error: !map expects 2 type arguments")
                } else {
                    xae_validate_type_list(args, smap, tpset, true)
                }
            } else if al_truthy(isb) {
                xae_raise(concat("Type error: uniqueness annotation !", s, " cannot be parameterized"))
            } else if ((s == "vec") || (s == "list") || (s == "pvec")) {
                if (!(n == 1)) {
                    xae_raise(concat("Type error: ", s, " expects 1 type argument"))
                } else {
                    xae_validate_type_expr(head(args), smap, tpset, true)
                }
            } else if ((s == "map") || (s == "pair")) {
                if (!(n == 2)) {
                    xae_raise(concat("Type error: ", s, " expects 2 type arguments"))
                } else {
                    xae_validate_type_list(args, smap, tpset, true)
                }
            } else if (s == "values") {
                if (n < 1) {
                    xae_raise("Type error: values expects at least 1 type argument")
                } else {
                    xae_validate_type_list(args, smap, tpset, true)
                }
            } else if (s == "struct") {
                if ((!(n == 1)) || (!symbolp(head(args))) || head(args).is_none()) {
                    xae_raise("Type error: invalid struct type specifier")
                } else {
                    true
                }
            } else if ((s == "fn") || (s == "function")) {
                if ((!(n == 2)) || (xae_proper_list_len_loop(head(args), 0) < 0)) {
                    xae_raise(concat("Type error: invalid ", s, " type specifier"))
                } else {
                    xae_validate_type_list(head(args), smap, tpset, true);
                    xae_validate_type_expr(head(tail(args)), smap, tpset, true)
                }
            } else {
                let ar = xae_lookup_tdecl_arity(s, smap);
                if (!ar.is_none()) {
                    if (!(n == ar)) {
                        xae_raise(concat("Type error: type ", s, " expects ", ar.to_string(), (if (ar == 1) { " type argument, got " } else { " type arguments, got " }), n.to_string()))
                    } else {
                        xae_validate_type_list(args, smap, tpset, true)
                    }
                } else if al_truthy(xae_known_type_sym_p(hd)) {
                    xae_raise(concat("Type error: type ", s, " expects 0 type arguments, got ", n.to_string()))
                } else {
                    xae_raise(concat("Type error: unknown parameterized type ", s))
                }
            }
        }
    } else {
        xae_raise(concat("Type error: invalid type expression ", xae_format_sexp(texpr)))
    }
}

/// Builds a simultaneous type-parameter substitution map pairing each formal tparam string with (expanded-type . node-size).
pub fn xae_bind_tparam_sub(tps: Val, args: Val, szs: Val, acc: Val) -> Val {
    if (tps.is_none() || args.is_none()) {
        acc
    } else {
        xae_bind_tparam_sub(tail(tps), tail(args), tail(szs), map_put(acc, head(tps), cons(head(args), head(szs))))
    }
}

/// Expands all type aliases across a list of type expressions while threading expanded node sizes and the shared budget.
pub fn xae_expand_type_list_in(xs: Val, smap: Val, tpset: Val, submap: Val, visiting: Val, budget: Val, eacc: Val, szacc: Val, tot_sz: Val) -> Val {
    if xs.is_none() {
        (reverse(eacc), reverse(szacc), tot_sz, budget)
    } else {
        let (et, sz, b1) = xae_expand_type_in(head(xs), smap, tpset, submap, visiting, budget);
        xae_expand_type_list_in(tail(xs), smap, tpset, submap, visiting, b1, cons(et, eacc), cons(sz, szacc), al_wrap((tot_sz + sz)))
    }
}

/// Hygienically expands type aliases with simultaneous substitution, cycle detection, and a shared 4096-node budget.
pub fn xae_expand_type_in(texpr: Val, smap: Val, tpset: Val, submap: Val, visiting: Val, budget: Val) -> Val {
    if (budget <= 0) {
        xae_raise("Type error: type alias expansion limit exceeded")
    } else {
        let b0 = al_wrap((budget - 1));
        if texpr.is_none() {
            (None, 1, b0)
        } else if symbolp(texpr) {
            if al_truthy(xae_sym_bang_p(texpr)) {
                (texpr, 1, b0)
            } else {
                let s = string_downcase(texpr.to_string());
                if submap.contains_key(s) {
                    let ent = submap.get(s);
                    let sz = tail(ent);
                    if (budget < sz) {
                        xae_raise("Type error: type alias expansion limit exceeded")
                    } else {
                        (head(ent), sz, al_wrap((budget - sz)))
                    }
                } else if tpset.contains_key(s) {
                    (texpr, 1, b0)
                } else {
                    let arec = xae_lookup_alias(s, smap);
                    if arec.is_none() {
                        (texpr, 1, b0)
                    } else {
                        let tps = al_at(arec, 0);
                        let rhs = al_at(arec, 1);
                        if (!tps.is_none()) {
                            let want = xae_proper_list_len_loop(tps, 0);
                            xae_raise(concat("Type error: type ", s, " expects ", want.to_string(), (if (want == 1) { " type argument, got 0" } else { " type arguments, got 0" })))
                        } else if visiting.contains_key(s) {
                            xae_raise(concat("Type error: cyclic type alias ", s))
                        } else {
                            xae_expand_type_in(rhs, smap, HashMap::new(), HashMap::new(), map_put(visiting, s, true), b0)
                        }
                    }
                }
            }
        } else if (pairp(texpr) && symbolp(head(texpr)) && (!head(texpr).is_none())) {
            let hd = head(texpr);
            let args = tail(texpr);
            let hs = string_downcase(hd.to_string());
            if ((hs == "fn") || (hs == "function")) {
                if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
                    let (eparams, _pszs, psz, b1) = xae_expand_type_list_in(head(args), smap, tpset, submap, visiting, b0, None, None, 0);
                    let (eret, rsz, b2) = xae_expand_type_in(head(tail(args)), smap, tpset, submap, visiting, b1);
                    (vec![hd, eparams, eret], al_wrap((1 + al_wrap((psz + rsz)))), b2)
                } else {
                    (texpr, 1, b0)
                }
            } else if (hs == "struct") {
                if (pairp(args) && tail(args).is_none() && symbolp(head(args))) {
                    let (et, esz, b1) = xae_expand_type_in(head(args), smap, tpset, submap, visiting, b0);
                    ((if symbolp(et) { vec![hd, et] } else { et }), al_wrap((1 + esz)), b1)
                } else {
                    (texpr, 1, b0)
                }
            } else {
                let arec = (if al_truthy(xae_sym_bang_p(hd)) { None } else { xae_lookup_alias(hs, smap) });
                if arec.is_none() {
                    let (eargs, _szs, asz, b1) = xae_expand_type_list_in(args, smap, tpset, submap, visiting, b0, None, None, 0);
                    (cons(hd, eargs), al_wrap((1 + asz)), b1)
                } else {
                    let tps = al_at(arec, 0);
                    let rhs = al_at(arec, 1);
                    let want = xae_proper_list_len_loop(tps, 0);
                    let got = xae_proper_list_len_loop(args, 0);
                    if (!(want == got)) {
                        xae_raise(concat("Type error: type ", hs, " expects ", want.to_string(), (if (want == 1) { " type argument, got " } else { " type arguments, got " }), got.to_string()))
                    } else {
                        let (eargs, eszs, _asz, b1) = xae_expand_type_list_in(args, smap, tpset, submap, visiting, b0, None, None, 0);
                        if visiting.contains_key(hs) {
                            xae_raise(concat("Type error: cyclic type alias ", hs))
                        } else {
                            xae_expand_type_in(rhs, smap, HashMap::new(), xae_bind_tparam_sub(tps, eargs, eszs, HashMap::new()), map_put(visiting, hs, true), b1)
                        }
                    }
                }
            }
        } else {
            (texpr, 1, b0)
        }
    }
}

/// Entry point expanding all type aliases in a type expression under a bounded 4096-node expansion budget.
pub fn xae_expand_type(texpr: Val, smap: Val, tpset: Val, submap: Val, visiting: Val) -> Val {
    let (et, _sz, _rem) = xae_expand_type_in(texpr, smap, tpset, submap, visiting, 4096);
    et
}

/// Validates a surface type expression, expands all type aliases, and re-validates the expanded target type.
pub fn xae_validate_and_expand_type(texpr: Val, smap: Val, tpset: Val) -> Val {
    xae_validate_type_expr(texpr, smap, tpset, None);
    let et = xae_expand_type(texpr, smap, tpset, HashMap::new(), HashMap::new());
    xae_validate_type_expr(et, smap, tpset, None);
    et
}

/// Walks elements of a quasiquoted vector literal to validate typed let annotations inside depth-0 unquote holes.
pub fn xae_validate_qq_vec_types(v: Val, i: Val, n: Val, depth: Val, smap: Val, tpset: Val) -> Val {
    if (i >= n) {
        true
    } else {
        xae_validate_qq_types(al_at(v, i), depth, smap, tpset);
        xae_validate_qq_vec_types(v, al_wrap((i + 1)), n, depth, smap, tpset)
    }
}

/// Walks quasiquote templates (lists and vectors) to validate typed let annotations inside depth-0 unquote holes.
pub fn xae_validate_qq_types(form: Val, depth: Val, smap: Val, tpset: Val) -> Val {
    if vecp(form) {
        xae_validate_qq_vec_types(form, 0, form.len(), depth, smap, tpset)
    } else if (!pairp(form)) {
        true
    } else {
        let hd = head(form);
        let tl = tail(form);
        if (symbolp(hd) &&
            al_truthy({
                let hn = string_downcase(hd.to_string());
                ((hn == "unquote") || (hn == "unquote-splicing"))
            }) &&
            pairp(tl) &&
            tail(tl).is_none()) {
            if (depth == 0) {
                xae_validate_expr_types(head(tl), smap, tpset)
            } else {
                xae_validate_qq_types(head(tl), al_wrap((depth - 1)), smap, tpset)
            }
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            xae_validate_qq_types(head(tl), al_wrap((depth + 1)), smap, tpset)
        } else {
            xae_validate_qq_types(hd, depth, smap, tpset);
            xae_validate_qq_types(tl, depth, smap, tpset)
        }
    }
}

/// Validates typed let annotations across both test and body expressions of every cond clause.
pub fn xae_validate_cond_types(cls: Val, smap: Val, tpset: Val) -> Val {
    if (!pairp(cls)) {
        true
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xae_validate_exprs_types(cl, smap, tpset);
        } else {
            xae_validate_expr_types(cl, smap, tpset);
        }
        xae_validate_cond_types(tail(cls), smap, tpset)
    }
}

/// Validates type annotations and initializer expressions across a let/let*/par-let binding list.
pub fn xae_validate_let_bnds_types(bnds: Val, smap: Val, tpset: Val) -> Val {
    if (!pairp(bnds)) {
        true
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b)) && tail(tail(b)).is_none()) {
            let lhs = head(b);
            if (pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && tail(tail(lhs)).is_none()) {
                xae_validate_and_expand_type(head(tail(lhs)), smap, tpset);
            } else {
                true;
            }
            xae_validate_expr_types(head(tail(b)), smap, tpset);
        } else {
            true;
        }
        xae_validate_let_bnds_types(tail(bnds), smap, tpset)
    }
}

/// Validates typed let annotations inside case clause bodies while skipping literal datum keys.
pub fn xae_validate_case_types(cls: Val, smap: Val, tpset: Val) -> Val {
    if (!pairp(cls)) {
        true
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xae_validate_exprs_types(tail(cl), smap, tpset);
        } else {
            true;
        }
        xae_validate_case_types(tail(cls), smap, tpset)
    }
}

/// Validates typed let annotations inside match/recv-match guards, bodies, and :after timeouts while skipping patterns.
pub fn xae_validate_match_types(cls: Val, isrecv: Val, smap: Val, tpset: Val) -> Val {
    if (!pairp(cls)) {
        true
    } else {
        let cl = head(cls);
        if pairp(cl) {
            let pat = head(cl);
            let rem = tail(cl);
            if (al_truthy(isrecv) &&
                pairp(pat) &&
                symbolp(head(pat)) &&
                (string_downcase(head(pat).to_string()) == ":after") &&
                pairp(tail(pat))) {
                xae_validate_expr_types(head(tail(pat)), smap, tpset);
                xae_validate_exprs_types(rem, smap, tpset);
            } else if (pairp(rem) &&
                symbolp(head(rem)) &&
                (string_downcase(head(rem).to_string()) == ":when") &&
                pairp(tail(rem))) {
                xae_validate_exprs_types(tail(rem), smap, tpset);
            } else {
                xae_validate_exprs_types(rem, smap, tpset);
            }
        } else {
            true;
        }
        xae_validate_match_types(tail(cls), isrecv, smap, tpset)
    }
}

/// Recursively validates typed let annotations across a list of expressions under the active function tpset.
pub fn xae_validate_exprs_types(exprs: Val, smap: Val, tpset: Val) -> Val {
    if (!pairp(exprs)) {
        true
    } else {
        xae_validate_expr_types(head(exprs), smap, tpset);
        xae_validate_exprs_types(tail(exprs), smap, tpset)
    }
}

/// Walks an expression tree to enforce scoped type-parameter and alias validation on all nested typed let forms.
pub fn xae_validate_expr_types(expr: Val, smap: Val, tpset: Val) -> Val {
    if (!pairp(expr)) {
        true
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if (!symbolp(hd)) {
            xae_validate_exprs_types(expr, smap, tpset)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                true
            } else if (hn == "quasiquote") {
                if (pairp(args) && tail(args).is_none()) {
                    xae_validate_qq_types(head(args), 0, smap, tpset)
                } else {
                    true
                }
            } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
                if pairp(args) {
                    xae_validate_let_bnds_types(head(args), smap, tpset);
                    xae_validate_exprs_types(tail(args), smap, tpset)
                } else {
                    true
                }
            } else if ((hn == "lambda") || (hn == "mv-let") || (hn == "bind")) {
                if pairp(args) {
                    xae_validate_exprs_types(tail(args), smap, tpset)
                } else {
                    true
                }
            } else if (hn == "case") {
                if pairp(args) {
                    xae_validate_expr_types(head(args), smap, tpset);
                    xae_validate_case_types(tail(args), smap, tpset)
                } else {
                    true
                }
            } else if (hn == "cond") {
                xae_validate_cond_types(args, smap, tpset)
            } else if (hn == "match") {
                if pairp(args) {
                    xae_validate_expr_types(head(args), smap, tpset);
                    xae_validate_match_types(tail(args), None, smap, tpset)
                } else {
                    true
                }
            } else if (hn == "recv-match") {
                xae_validate_match_types(args, true, smap, tpset)
            } else if ((hn == "def") ||
                (hn == "def-") ||
                (hn == "defun") ||
                (hn == "defun-local") ||
                (hn == "struct") ||
                (hn == "defstruct") ||
                (hn == "data") ||
                (hn == "export")) {
                true
            } else {
                xae_validate_exprs_types(args, smap, tpset)
            }
        }
    }
}

/// Validates typed let annotations in top-level expressions (descending into top-level progn) using an empty tpset.
pub fn xae_validate_top_types(forms: Val, smap: Val) -> Val {
    if forms.is_none() {
        true
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (!head(f).is_none()) &&
            (string_downcase(head(f).to_string()) == "progn") &&
            al_truthy(xae_proper_list_p(f))) {
            xae_validate_top_types(tail(f), smap);
        } else if (pairp(f) &&
            symbolp(head(f)) &&
            (!head(f).is_none()) &&
            (string_downcase(head(f).to_string()) == "type")) {
            true;
        } else {
            xae_validate_expr_types(f, smap, HashMap::new());
        }
        xae_validate_top_types(tail(forms), smap)
    }
}

/// Lowercases a type symbol and strips any leading '!' uniqueness sigil.
pub fn xae_unbang_type_str(sym_2: Val) -> Val {
    let s = string_downcase(sym_2.to_string());
    if ((s.len() > 1) && (al_at(s, 0) == 33)) {
        (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        s
    }
}

/// Checks that every element of a list is a well-formed type expression.
pub fn xae_type_expr_list_p(xs: Val, smap: Val, tpset: Val) -> Val {
    if xs.is_none() {
        true
    } else if (pairp(xs) && al_truthy(xae_type_expr_p(head(xs), smap, tpset))) {
        xae_type_expr_list_p(tail(xs), smap, tpset)
    } else {
        None
    }
}

/// Recognizes valid type expressions so return-type refinements (T pred) are not confused with parameterized types.
pub fn xae_type_expr_p(expr: Val, smap: Val, tpset: Val) -> Val {
    if symbolp(expr) {
        let s = xae_unbang_type_str(expr);
        al_or(
            xae_known_type_sym_p(expr),
            || al_or(
                (if al_truthy(xae_sym_bang_p(expr)) { xae_type_fbip_base_p(s) } else { None }),
                || if tpset.contains_key(string_downcase(expr.to_string())) {
                    true
                } else {
                    {
                        let ar = xae_lookup_tdecl_arity(s, smap);
                        ((!ar.is_none()) && (ar == 0))
                    }
                }
            )
        )
    } else if (pairp(expr) &&
        (xae_proper_list_len_loop(expr, 0) >= 0) &&
        symbolp(head(expr)) &&
        (!head(expr).is_none()) &&
        (!(al_eq(head(expr), true)))) {
        let hd = head(expr);
        let args = tail(expr);
        let raw_s = string_downcase(hd.to_string());
        let is_bang = xae_sym_bang_p(hd);
        let s = xae_unbang_type_str(hd);
        let n = xae_proper_list_len_loop(args, 0);
        if (al_truthy(is_bang) && (s == "vec")) {
            (if (n == 1) { xae_type_expr_p(head(args), smap, tpset) } else { None })
        } else if (al_truthy(is_bang) && (s == "map")) {
            (if (n == 2) { xae_type_expr_list_p(args, smap, tpset) } else { None })
        } else if al_truthy(is_bang) {
            None
        } else if ((s == "list") || (s == "vec") || (s == "pvec")) {
            (if (n == 1) { xae_type_expr_p(head(args), smap, tpset) } else { None })
        } else if ((s == "map") || (s == "pair")) {
            (if (n == 2) { xae_type_expr_list_p(args, smap, tpset) } else { None })
        } else if (s == "values") {
            xae_type_expr_list_p(args, smap, tpset)
        } else if (s == "struct") {
            (if (n == 1) { xae_type_expr_p(head(args), smap, tpset) } else { None })
        } else if ((s == "fn") || (s == "function")) {
            if (n == 2) {
                if (xae_proper_list_len_loop(head(args), 0) >= 0) {
                    if al_truthy(xae_type_expr_list_p(head(args), smap, tpset)) {
                        xae_type_expr_p(head(tail(args)), smap, tpset)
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
            let ar = xae_lookup_tdecl_arity(raw_s, smap);
            if (!ar.is_none()) {
                if (ar > 0) {
                    (if (n == ar) { xae_type_expr_list_p(args, smap, tpset) } else { None })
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

/// Explicit-stack walk checking whether a return-annotation subform contains an unquoted reference to result.
pub fn xae_ret_mentions_result_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if (symbolp(expr) && (!expr.is_none())) {
            if (string_downcase(expr.to_string()) == "result") {
                true
            } else {
                xae_ret_mentions_result_loop(rem)
            }
        } else if pairp(expr) {
            let hd = head(expr);
            if (symbolp(hd) &&
                (!hd.is_none()) &&
                al_truthy({
                    let hn = string_downcase(hd.to_string());
                    ((hn == "quote") || (hn == "__xa_vec_lit"))
                })) {
                xae_ret_mentions_result_loop(rem)
            } else {
                xae_ret_mentions_result_loop(cons(hd, cons(tail(expr), rem)))
            }
        } else {
            xae_ret_mentions_result_loop(rem)
        }
    }
}

/// Detects whether a return-annotation subform mentions result, distinguishing refinement predicates from type args.
pub fn xae_ret_mentions_result_p(expr: Val) -> Val {
    xae_ret_mentions_result_loop(vec![expr])
}

/// Recognizes known refinement predicate head operators to distinguish (list (= x 999)) from invalid (vec (Bogus)).
pub fn xae_ret_pred_head_p(p0: Val) -> Val {
    if pairp(p0) {
        if symbolp(head(p0)) {
            if (!head(p0).is_none()) {
                {
                    let s = string_downcase(head(p0).to_string());
                    (
                        (s == "=") ||
                        (
                            (s == "<") ||
                            (
                                (s == ">") ||
                                (
                                    (s == "<=") ||
                                    (
                                        (s == ">=") ||
                                        (
                                            (s == "fx=") ||
                                            (
                                                (s == "fx<") ||
                                                (
                                                    (s == "fx>") ||
                                                    (
                                                        (s == "fx<=") ||
                                                        (
                                                            (s == "fx>=") ||
                                                            (
                                                                (s == "f64=") ||
                                                                (
                                                                    (s == "f64<") ||
                                                                    (
                                                                        (s == "f64>") ||
                                                                        (
                                                                            (s == "f64<=") ||
                                                                            (
                                                                                (s == "f64>=") ||
                                                                                (
                                                                                    (s == "and") ||
                                                                                    (
                                                                                        (s == "or") ||
                                                                                        (
                                                                                            (s == "not") ||
                                                                                            (
                                                                                                (s == "eq") ||
                                                                                                (
                                                                                                    (s == "equal") ||
                                                                                                    (
                                                                                                        (s == "null") ||
                                                                                                        (
                                                                                                            (s == "pairp") ||
                                                                                                            (
                                                                                                                (s == "vecp") ||
                                                                                                                (
                                                                                                                    (s == "pvecp") ||
                                                                                                                    ((s == "mapp") || ((s == "numberp") || ((s == "stringp") || (s == "symbolp"))))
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
                                        )
                                    )
                                )
                            )
                        )
                    )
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

/// Separates a declared return type from an optional refinement predicate (T pred) attached to -> annotations.
pub fn xae_split_ret_refinement(rawret: Val, smap: Val, tpset: Val) -> Val {
    if (pairp(rawret) && (xae_proper_list_len_loop(rawret, 0) == 2)) {
        let t0 = head(rawret);
        let p0 = head(tail(rawret));
        let res_tp = tpset.contains_key("result");
        let has_res = (if (!al_truthy(res_tp)) { xae_ret_mentions_result_p(p0) } else { None });
        if ((!al_truthy(res_tp)) && al_eq(p0, sym("result"))) {
            cons(t0, p0)
        } else if (!pairp(p0)) {
            cons(rawret, None)
        } else if (symbolp(t0) && (!t0.is_none())) {
            let ts = string_downcase(t0.to_string());
            if ((ts == "values") || (ts == "fn") || (ts == "function") || (ts == "struct")) {
                cons(rawret, None)
            } else if ((ts == "list") ||
                (ts == "vec") ||
                (ts == "pvec") ||
                (ts == "!vec") ||
                (ts == "map") ||
                (ts == "!map") ||
                (ts == "pair")) {
                if (al_truthy(has_res) || al_truthy(xae_ret_pred_head_p(p0))) {
                    cons(t0, p0)
                } else {
                    cons(rawret, None)
                }
            } else {
                let ar = xae_lookup_tdecl_arity(ts, smap);
                if ((!ar.is_none()) && (ar > 0)) {
                    if ((ar == 1) && (!al_truthy(has_res)) && al_truthy(xae_type_expr_p(p0, smap, tpset))) {
                        cons(rawret, None)
                    } else if al_truthy(has_res) {
                        cons(t0, p0)
                    } else {
                        cons(rawret, None)
                    }
                } else if al_truthy(xae_type_expr_p(rawret, smap, tpset)) {
                    cons(rawret, None)
                } else {
                    cons(t0, p0)
                }
            }
        } else {
            cons(t0, p0)
        }
    } else {
        cons(rawret, None)
    }
}

/// Validates lowercase capability names against Alien's supported capability set.
pub fn xae_cap_name_valid_p(low: Val) -> Val {
    (
        (low == "io") ||
        (
            (low == "fs-ro") ||
            (
                (low == "fs-rw") ||
                (
                    (low == "fs") ||
                    (
                        (low == "net") ||
                        (
                            (low == "exec") ||
                            ((low == "actors") || ((low == "jit") || ((low == "try") || (low == "dyn"))))
                        )
                    )
                )
            )
        )
    )
}

/// Validates a single !cap annotation, explicitly rejecting the removed !pure annotation.
pub fn xae_check_one_cap(sym_2: Val) -> Val {
    if (!symbolp(sym_2)) {
        xae_raise(concat("Unknown capability annotation: ", xae_format_sexp(sym_2)))
    } else {
        let raw = sym_2.to_string();
        if ((raw.len() < 2) || (!(al_at(raw, 0) == 33))) {
            xae_raise(concat("Unknown capability annotation: ", raw))
        } else {
            let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if (low == "pure") {
                xae_raise("Capability error: functions are pure by default; !pure is removed")
            } else if al_truthy(xae_cap_name_valid_p(low)) {
                low
            } else {
                xae_raise(concat("Unknown capability annotation: ", raw))
            }
        }
    }
}

/// Validates every capability symbol inside a parenthesized (!cap1 !cap2 ...) capability list.
pub fn xae_check_cap_list_loop(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        xae_raise("Unknown capability annotation: invalid capability list")
    } else {
        xae_check_one_cap(head(xs));
        xae_check_cap_list_loop(tail(xs))
    }
}

/// Validates either a single capability symbol or a list of capability symbols on a function definition.
pub fn xae_check_cap_spec(c0: Val) -> Val {
    if symbolp(c0) {
        xae_check_one_cap(c0);
        true
    } else if pairp(c0) {
        xae_check_cap_list_loop(c0)
    } else {
        xae_raise("Unknown capability annotation: invalid capability spec")
    }
}

/// Consumes and validates an optional capability specification immediately before a function's contracts/body.
pub fn xae_split_defun_cap(rest: Val) -> Val {
    if (pairp(rest) && pairp(tail(rest))) {
        let c0 = head(rest);
        if (al_truthy(xae_sym_bang_p(c0)) || (pairp(c0) && al_truthy(xae_sym_bang_p(head(c0))))) {
            xae_check_cap_spec(c0);
            tail(rest)
        } else {
            rest
        }
    } else {
        rest
    }
}

/// Tail-recursively prepends reversed list elements onto a target list.
pub fn xae_rev_append<A>(rxs: Vec<A>, tail_2: Vec<A>) -> Vec<A> {
    if rxs.is_none() {
        tail_2
    } else {
        xae_rev_append(tail(rxs), cons(head(rxs), tail_2))
    }
}

/// Peels leading (requires ...), (ensures ...), and (decreases ...) clauses off a function body.
pub fn xae_split_contracts_loop(forms: Val, reqs_rev: Val, ens_rev: Val, decs_rev: Val) -> Val {
    if (pairp(forms) && pairp(tail(forms)) && pairp(head(forms)) && symbolp(head(head(forms)))) {
        let hd = string_downcase(head(head(forms)).to_string());
        if (hd == "requires") {
            xae_split_contracts_loop(tail(forms), xae_rev_append(tail(head(forms)), reqs_rev), ens_rev, decs_rev)
        } else if (hd == "ensures") {
            xae_split_contracts_loop(tail(forms), reqs_rev, xae_rev_append(tail(head(forms)), ens_rev), decs_rev)
        } else if (hd == "decreases") {
            xae_split_contracts_loop(tail(forms), reqs_rev, ens_rev, xae_rev_append(tail(head(forms)), decs_rev))
        } else {
            vec![reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), forms]
        }
    } else {
        vec![reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), forms]
    }
}

/// Strips type annotations from parameter or field declarations while validating and expanding types in scope.
pub fn xae_strip_param_types_loop(xs: Val, who: String, smap: XaeSymMap, tpset: XaeStrSet, acc: XaeSymList) -> XaeSymList {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        let p = head(xs);
        if symbolp(p) {
            xae_strip_param_types_loop(tail(xs), who, smap, tpset, cons(p, acc))
        } else if (pairp(p) && symbolp(head(p)) && pairp(tail(p)) && tail(tail(p)).is_none()) {
            xae_validate_and_expand_type(head(tail(p)), smap, tpset);
            xae_strip_param_types_loop(tail(xs), who, smap, tpset, cons(head(p), acc))
        } else {
            xae_raise(concat(who, " expects symbol or (name type), got ", xae_format_sexp(p)))
        }
    } else {
        xae_raise(concat(who, " expects proper list"))
    }
}

/// Extracts bare parameter/field symbol names from an optionally typed declaration list.
pub fn xae_strip_param_types(xs: Val, who: String, smap: XaeSymMap, tpset: XaeStrSet) -> XaeSymList {
    xae_strip_param_types_loop(xs, who, smap, tpset, None)
}

/// Parses def/lambda parameters of shape x, (x T), or refined (x T pred), validating types and collecting inline requires.
pub fn xae_parse_params_with_reqs_loop(xs: Val, who: Val, smap: Val, tpset: Val, pacc: Val, racc: Val) -> Val {
    if xs.is_none() {
        cons(reverse(pacc), reverse(racc))
    } else if pairp(xs) {
        let p = head(xs);
        if symbolp(p) {
            xae_parse_params_with_reqs_loop(tail(xs), who, smap, tpset, cons(p, pacc), racc)
        } else if (pairp(p) && symbolp(head(p)) && pairp(tail(p)) && tail(tail(p)).is_none()) {
            xae_validate_and_expand_type(head(tail(p)), smap, tpset);
            xae_parse_params_with_reqs_loop(tail(xs), who, smap, tpset, cons(head(p), pacc), racc)
        } else if (pairp(p) &&
            symbolp(head(p)) &&
            pairp(tail(p)) &&
            pairp(tail(tail(p))) &&
            tail(tail(tail(p))).is_none()) {
            xae_validate_and_expand_type(head(tail(p)), smap, tpset);
            xae_parse_params_with_reqs_loop(tail(xs), who, smap, tpset, cons(head(p), pacc), cons(nth(2, p), racc))
        } else {
            xae_raise(concat(who, " expects symbol, (name type), or (name type pred), got ", xae_format_sexp(p)))
        }
    } else {
        xae_raise(concat(who, " expects proper list"))
    }
}

/// Rejects typed parameter forms in lambda/mv-let/bind for parity with the AOT compiler.
pub fn xae_reject_typed_binders(ps: Val) -> Val {
    if pairp(ps) {
        if pairp(head(ps)) {
            xae_raise("Malformed lambda form: typed parameters are not supported in lambda/bind")
        } else {
            xae_reject_typed_binders(tail(ps))
        }
    } else {
        true
    }
}

/// Extracts parameter names and any inline refinement predicates from a function parameter list.
pub fn xae_parse_params_with_reqs(xs: Val, who: Val, smap: Val, tpset: Val) -> Val {
    xae_parse_params_with_reqs_loop(xs, who, smap, tpset, None, None)
}

/// Runtime type descriptors (mirror of the compiler's normalised types):
///   0 any / 1 i64 (fixnum) / "i64raw" (raw all-i64 struct field: any int64)
///   "f64" "bool" "str" "sym" "slice" "f64-vec" "i64-vec" "f32-vec" "i32-vec"
///   "u8-vec" "vec" "map" "pid" "pair" "list" "fn"
///   (name-sym . dtype-key-sym)  struct / data type reference
/// Constructs the (name-sym . __dtype:name) runtime type descriptor pair for struct/ADT checks.
pub fn xae_struct_pt(s: String) -> (Symbol, Symbol) {
    cons(string_to_symbol(s), string_to_symbol(concat("__dtype:", s)))
}

/// Normalizes a lowercase atomic type name into the evaluator's compact runtime type descriptor.
pub fn xae_norm_sym_type(s: Val) -> Val {
    if ((s == "any") || (s == "t") || (s == "nil") || (s == "_")) {
        0
    } else if ((s == "i64") || (s == "int") || (s == "fixnum")) {
        1
    } else if ((s == "f64") || (s == "float")) {
        "f64"
    } else if ((s == "bool") || (s == "boolean")) {
        "bool"
    } else if ((s == "str") || (s == "string")) {
        "str"
    } else if ((s == "sym") || (s == "symbol")) {
        "sym"
    } else if ((s == "slice") ||
        (s == "f64-vec") ||
        (s == "i64-vec") ||
        (s == "f32-vec") ||
        (s == "i32-vec") ||
        (s == "u8-vec")) {
        s
    } else if ((s == "vec") || (s == "vector")) {
        "vec"
    } else if ((s == "pvec") || (s == "map") || (s == "pid") || (s == "pair") || (s == "list")) {
        s
    } else if ((s == "fn") || (s == "function")) {
        "fn"
    } else {
        xae_struct_pt(s)
    }
}

/// Normalizes a surface type expression (expanding aliases, stripping !, and erasing generic type params) into a runtime descriptor.
pub fn xae_norm_type(typ0: Val, tpset: Val, smap: Val) -> Val {
    let typ = xae_expand_type(typ0, smap, tpset, HashMap::new(), HashMap::new());
    if typ.is_none() {
        0
    } else if symbolp(typ) {
        let s = string_downcase(typ.to_string());
        if ((s.len() > 1) && (al_at(s, 0) == 33)) {
            xae_norm_sym_type((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else if tpset.contains_key(s) {
            0
        } else {
            xae_norm_sym_type(s)
        }
    } else if (pairp(typ) && symbolp(head(typ))) {
        let hs = xae_unbang_type_str(head(typ));
        if ((hs == "vec") || (hs == "pvec") || (hs == "list") || (hs == "map") || (hs == "pair")) {
            hs
        } else if ((hs == "fn") || (hs == "function")) {
            "fn"
        } else if (hs == "values") {
            0
        } else if ((hs == "struct") && pairp(tail(typ)) && symbolp(head(tail(typ)))) {
            xae_struct_pt(string_downcase(head(tail(typ)).to_string()))
        } else {
            xae_struct_pt(hs)
        }
    } else {
        0
    }
}

/// Return-type marker of a declared `-> T`: the normalised type, or "any" for a declared type that needs no check
/// (any/t/nil/bool-like) so the function still truncates its result to ONE value like the compiled modes do;
/// `-> (values ...)` declares multiple results and keeps them (marker nil).
/// Recognizes a (values ...) return-type annotation so multiple return values are not truncated.
pub fn xae_values_type_p(typ: Val) -> Val {
    (pairp(typ) && (symbolp(head(typ)) && (string_downcase(head(typ).to_string()) == "values")))
}

/// Produces the return-type check marker for a -> annotation, expanding aliases and preserving multi-values for -> (values ...).
pub fn xae_ret_marker(typ0: Val, tpset: Val, smap: Val) -> Val {
    let typ = xae_expand_type(typ0, smap, tpset, HashMap::new(), HashMap::new());
    if al_truthy(xae_values_type_p(typ)) {
        None
    } else {
        let nt = xae_norm_type(typ, tpset, smap);
        if (nt == 0) {
            "any"
        } else {
            nt
        }
    }
}

/// Checks whether an integer fits in signed 64-bit two's-complement raw i64 range.
pub fn xae_fix64p(v: Val) -> Val {
    (numberp(v) && ((v >= -9223372036854775808) && (v <= 9223372036854775807)))
}

/// Evaluates a normalized runtime type guard against a value, matching AOT struct, ADT, and fixnum/raw-i64 checks.
pub fn xae_type_ok_p(pt: Val, v: Val, smap: Val) -> Val {
    if (pt == 0) {
        true
    } else if (pt == "any") {
        true
    } else if (pt == 1) {
        (if numberp(v) { xae_fix61p(v) } else { None })
    } else if pairp(pt) {
        let st = smap.get(head(pt));
        if ((!st.is_none()) && symbolp(head(st))) {
            (vecp(v) && ((v.len() == al_wrap((tail(st) + 1))) && al_eq(al_at(v, 0), head(st))))
        } else {
            let dt = smap.get(tail(pt));
            if dt.is_none() {
                true
            } else {
                if vecp(v) {
                    if (v.len() >= 1) {
                        {
                            let tg = al_at(v, 0);
                            if numberp(tg) {
                                if al_truthy(xae_fix61p(tg)) {
                                    ((tg >= head(dt)) && (tg < al_wrap((head(dt) + tail(dt)))))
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
            }
        }
    } else if (pt == "f64") {
        f64p(v)
    } else if (pt == "str") {
        stringp(v)
    } else if (pt == "sym") {
        symbolp(v)
    } else if (pt == "bool") {
        true
    } else if (pt == "list") {
        (v.is_none() || pairp(v))
    } else if (pt == "pair") {
        pairp(v)
    } else if (pt == "fn") {
        (if al_truthy(functionp(v)) { (!al_truthy(xae_futurep(v))) } else { None })
    } else if (pt == "vec") {
        vecp(v)
    } else if (pt == "pvec") {
        pvecp(v)
    } else if (pt == "map") {
        mapp(v)
    } else if (pt == "slice") {
        slicep(v)
    } else if (pt == "pid") {
        pidp(v)
    } else if (pt == "i64-vec") {
        i64_vecp(v)
    } else if (pt == "f32-vec") {
        f32_vecp(v)
    } else if (pt == "i32-vec") {
        i32_vecp(v)
    } else if (pt == "u8-vec") {
        u8_vecp(v)
    } else if (pt == "f64-vec") {
        f64_vecp(v)
    } else if (pt == "i64raw") {
        xae_fix64p(v)
    } else {
        true
    }
}

/// Checks all typed call arguments against parameter descriptors, raising compiler-parity overflow or type errors.
pub fn xae_check_ptypes(pts: Val, vals: Val, smap: Val, cname: Val) -> Val {
    if (pts.is_none() || vals.is_none()) {
        true
    } else if al_truthy(xae_type_ok_p(head(pts), head(vals), smap)) {
        xae_check_ptypes(tail(pts), tail(vals), smap, cname)
    } else if (head(pts) == 1) {
        if numberp(head(vals)) {
            xae_raise("i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)")
        } else {
            xae_raise(concat("Type error: expected i64, got ", xae_type_name(head(vals))))
        }
    } else if (head(pts) == "i64raw") {
        if numberp(head(vals)) {
            xae_raise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)")
        } else {
            xae_raise(concat("Type error: expected i64, got ", xae_type_name(head(vals))))
        }
    } else {
        xae_raise("Runtime type error")
    }
}

/// Checks a function's return value against all accumulated tail-chain return-type descriptors.
pub fn xae_check_rets(pend: Val, v: Val, smap: Val, cname: Val) -> Val {
    if pend.is_none() {
        true
    } else if al_truthy(xae_type_ok_p(head(pend), v, smap)) {
        xae_check_rets(tail(pend), v, smap, cname)
    } else if (head(pend) == 1) {
        if numberp(v) {
            xae_raise("i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)")
        } else {
            xae_raise(concat("Type error: expected i64, got ", xae_type_name(v)))
        }
    } else if (head(pend) == "i64raw") {
        if numberp(v) {
            xae_raise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)")
        } else {
            xae_raise(concat("Type error: expected i64, got ", xae_type_name(v)))
        }
    } else {
        xae_raise("Runtime type error")
    }
}

/// Identifies type descriptors (nil, any/0, bool) that impose no runtime representation check.
pub fn xae_pt_trivial_p(pt: Val) -> bool {
    (pt.is_none() || ((pt == 0) || (pt == "bool")))
}

/// Removes existing occurrences of `pt` from a tail frame's pending return-type list for move-to-front dedup.
pub fn xae_pt_remove(pt: Val, xs: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if xs.is_none() {
        reverse(acc)
    } else if (pt == head(xs)) {
        xae_pt_remove(pt, tail(xs), acc)
    } else {
        xae_pt_remove(pt, tail(xs), cons(head(xs), acc))
    }
}

/// Typed return with tail-call preservation using explicit unboxed depth `d` so self-tail loops avoid genv copies,
/// moving each tail return type to the front (deduplicated) to preserve exact inner-to-outer error ordering.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_seq_rt_d(body: Val, lenv: Val, cgenv: Val, rt: Val, cname: Val, d: i64) -> Val {
    let cur = xae_genv_chk(cgenv);
    if ((!cur.is_none()) && (head(cur) == d)) {
        let ps = tail(cur);
        let g1 = if (pairp(ps) && (rt == head(ps))) {
            cgenv
        } else {
            xae_genv_with_chk(cgenv, cons(d, cons(rt, xae_pt_remove(rt, ps, None))))
        };
        xae_eval_seq_d(body, lenv, g1, d)
    } else if al_truthy(xae_depth_limit_p(d, cgenv)) {
        xae_raise("Maximum recursion depth exceeded")
    } else {
        let nd = al_wrap((d + 1));
        let g1 = xae_genv_with_chk(cgenv, cons(nd, vec![rt]));
        let (res, ng) = xae_eval_seq_d(body, lenv, g1, nd);
        let pend_pair = xae_genv_chk(ng);
        let pend = (if (pairp(pend_pair) && (head(pend_pair) == nd)) { tail(pend_pair) } else { vec![rt] });
        let ng1 = (if al_eq(ng, g1) { cgenv } else { xae_genv_with_chk(ng, cur) });
        xae_check_rets(pend, xae_single(res), xae_genv_structs(ng1), cname);
        (xae_single(res), ng1)
    }
}

/// Typed return wrapper delegating to xae-eval-seq-rt-d at genv's stored depth.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_seq_rt(body: Val, lenv: Val, cgenv: Val, rt: Val, cname: Val) -> Val {
    xae_eval_seq_rt_d(body, lenv, cgenv, rt, cname, xae_genv_depth(cgenv))
}

/// Extracts normalized runtime type descriptors for each parameter in a function signature.
pub fn xae_params_ptypes(xs: Val, tpset: Val, smap: Val) -> Val {
    if pairp(xs) {
        cons(
            if (pairp(head(xs)) && pairp(tail(head(xs)))) {
                xae_norm_type(head(tail(head(xs))), tpset, smap)
            } else {
                0
            },
            xae_params_ptypes(tail(xs), tpset, smap)
        )
    } else {
        None
    }
}

/// Checks whether every parameter type descriptor is untyped (0) so call-time type checks can be skipped.
pub fn xae_all_trivial_p(pts: Vec<Val>) -> bool {
    xae_list_all_p((|pt| {
        (pt == 0)
    }), pts)
}

/// Heuristic distinguishing a single typed struct field (f T) from a list of untyped field names.
pub fn xae_field_texpr_p(texpr: Val, tpset: Val, smap: Val) -> Val {
    if al_truthy(xae_known_type_sym_p(texpr)) {
        true
    } else if al_truthy(xae_sym_bang_p(texpr)) {
        xae_check_bang_type(texpr);
        true
    } else if symbolp(texpr) {
        let low = string_downcase(texpr.to_string());
        (
            (string_find(low, "/", 0) >= 0) ||
            (
                tpset.contains_key(low) ||
                (
                    (!smap.get(texpr).is_none()) ||
                    (
                        (!smap.get(string_to_symbol(low)).is_none()) ||
                        (!(smap.get(string_to_symbol(concat("__typ_decl:", low)))).is_none())
                    )
                )
            )
        )
    } else if (pairp(texpr) && (xae_proper_list_len_loop(texpr, 0) >= 0) && symbolp(head(texpr))) {
        true
    } else {
        None
    }
}

/// Normalizes both (struct S (f1 f2)) and (struct S f1 f2) field-list syntaxes into a uniform field list.
pub fn xae_defstruct_raw_fields(r2: Val, tpset: Val, smap: Val) -> Val {
    if r2.is_none() {
        None
    } else if (tail(r2).is_none() && (head(r2).is_none() || pairp(head(r2)))) {
        let f0 = head(r2);
        if f0.is_none() {
            None
        } else if (symbolp(head(f0)) &&
            pairp(tail(f0)) &&
            tail(tail(f0)).is_none() &&
            al_truthy(xae_field_texpr_p(head(tail(f0)), tpset, smap))) {
            vec![f0]
        } else {
            f0
        }
    } else {
        r2
    }
}

/// Extracts normalized runtime type descriptors for each declared struct or ADT variant field.
pub fn xae_field_pts(raw_fields: Val, tpset: Val, smap: Val) -> Val {
    if pairp(raw_fields) {
        cons(
            if (pairp(head(raw_fields)) && pairp(tail(head(raw_fields)))) {
                xae_norm_type(head(tail(head(raw_fields))), tpset, smap)
            } else {
                0
            },
            xae_field_pts(tail(raw_fields), tpset, smap)
        )
    } else {
        None
    }
}

/// Detects unboxed all-i64 structs (1..6 fields, non-generic) whose fields accept full 64-bit raw i64s in AOT.
pub fn xae_all_i64_pts_p(pts: Vec<Val>) -> bool {
    xae_list_all_p((|pt| {
        (pt == 1)
    }), pts)
}

/// Replaces fixnum-i64 descriptors with "i64raw" descriptors for unboxed all-i64 struct constructors and updaters.
pub fn xae_raw_i64_pts(pts: Vec<Val>) -> XaeStrList {
    xae_list_map_acc((|_p| {
        "i64raw"
    }), pts, None)
}

/// Returns nil when all parameter descriptors are trivial so closures omit unnecessary runtime type checks.
pub fn xae_opt_pts(pts: Vec<Val>) -> Vec<Val> {
    if al_truthy(xae_all_trivial_p(pts)) {
        None
    } else {
        pts
    }
}

/// Extracts lowercase symbol strings from a generic struct/data tparam list without raising on malformed items.
pub fn xae_collect_sym_strs(xs: Val, acc: XaeStrList) -> XaeStrList {
    if (!pairp(xs)) {
        acc
    } else if (symbolp(head(xs)) && (!head(xs).is_none())) {
        xae_collect_sym_strs(tail(xs), cons(string_downcase(head(xs).to_string()), acc))
    } else {
        xae_collect_sym_strs(tail(xs), acc)
    }
}

/// Records generic struct/data type-parameter strings in smap under '__all_tparams (matching compiler legacy implicit scope).
pub fn xae_smap_add_all_tparams(smap: XaeSymMap, tps: XaeStrList) -> XaeSymMap {
    if tps.is_none() {
        smap
    } else {
        let cur = al_map_get_or(smap, sym("__all_tparams"), HashMap::new());
        map_put(smap, sym("__all_tparams"), xae_tparam_set(tps, cur))
    }
}

/// Builds a lookup set map from a list of keys to erase generic type parameters during normalization.
pub fn xae_tparam_set<K>(tps: Vec<K>, acc: HashMap<K, bool>) -> HashMap<K, bool> {
    if tps.is_none() {
        acc
    } else {
        xae_tparam_set(tail(tps), map_put(acc, head(tps), true))
    }
}

/// Rejects top-level definitions and struct/data-generated bindings that would hijack private stdlib twins.
pub fn xae_chk_reserved_name(nm: Symbol) -> bool {
    let __xar_case_k = string_to_symbol(string_downcase(nm.to_string()));
    if __xar_case_k == sym("xa-pvec-ok-p") || __xar_case_k == sym("xa-pvec-len") || __xar_case_k == sym("xa-pvec-ref") || __xar_case_k == sym("xa-std-parse-lisp-try") {
        xae_raise(concat("Reserved internal name: ", nm.to_string()))
    } else {
        true
    }
}

/// Defines typed struct-field accessor (S-f) and functional updater (S-with-f) closures in global scope.
pub fn xae_defstruct_fields_loop(nstr: Val, fields: Val, idx: Val, genv: Val, pts: Val, cpts: Val, rawi64: Val) -> Val {
    if fields.is_none() {
        genv
    } else {
        let fstr = head(fields).to_string();
        let accsym = string_to_symbol(concat(nstr, "-", fstr));
        let updsym = string_to_symbol(concat(nstr, "-with-", fstr));
        let _ra = xae_chk_reserved_name(accsym);
        let _ru = xae_chk_reserved_name(updsym);
        let stpt = xae_struct_pt(nstr);
        let g1 = xae_env_define_global(accsym, xae_make_clo_t(vec![sym("v")], vec![vec![sym("__xae_b_vec-ref"), sym("v"), idx]], None, genv, accsym.to_string(), None, None, None, vec![stpt], (if al_truthy(rawi64) { "i64raw" } else { head(pts) })), genv);
        let g2 = xae_env_define_global(updsym, xae_make_clo_t(vec![sym("v"), sym("nv")], vec![vec![sym("__xae_b_vec-set"), sym("v"), idx, sym("nv")]], None, g1, updsym.to_string(), None, None, None, vec![stpt, head(cpts)], None), g1);
        xae_defstruct_fields_loop(nstr, tail(fields), al_wrap((idx + 1)), g2, tail(pts), tail(cpts), rawi64)
    }
}

/// Mirrors the compiler's xa-mac-validate-fields with identical messages: every struct/variant field spec is a bare
/// symbol or a 2-element proper (field type) list with a symbol name, and field names are unique case-insensitively.
pub fn xae_validate_fields(fields: Val, pfx: String, ctx: String, seen: XaeStrSet) -> bool {
    if fields.is_none() {
        true
    } else if (!pairp(fields)) {
        xae_raise(concat(pfx, ": malformed field list in ", ctx))
    } else {
        let sp = head(fields);
        if (!(symbolp(sp) || (pairp(sp) && symbolp(head(sp)) && pairp(tail(sp)) && tail(tail(sp)).is_none()))) {
            xae_raise(concat(pfx, ": invalid field specification in ", ctx))
        } else {
            let fnm = string_downcase((if pairp(sp) { head(sp) } else { sp }).to_string());
            if seen.contains_key(fnm) {
                xae_raise(concat(pfx, ": duplicate field name ", fnm, " in ", ctx))
            } else {
                xae_validate_fields(tail(fields), pfx, ctx, map_put(seen, fnm, true))
            }
        }
    }
}

/// Mirrors the compiler's struct header checks: a struct may reuse neither an evaluated data type's name nor an earlier
/// struct's (the `__typ_decl:` prescan entries exist for every declaration, so evaluation-only markers are used).
pub fn xae_chk_struct_redecl(nstr: String, smap: Val) -> bool {
    if (!(smap.get(string_to_symbol(concat("__dtype:", nstr)))).is_none()) {
        xae_raise(concat("Struct error: type ", nstr, " conflicts with existing data type"))
    } else if (!(smap.get(string_to_symbol(concat("__stype:", nstr)))).is_none()) {
        xae_raise(concat("Struct error: duplicate struct type ", nstr))
    } else {
        true
    }
}

/// Evaluates (struct/defstruct ...), registering metadata and binding constructor, predicate, accessors, and updaters.
pub fn xae_eval_defstruct(args: Val, genv: Val) -> Val {
    if (!pairp(args)) {
        xae_raise("defstruct requires struct name")
    } else {
        let hinfo = xae_parse_type_hdr(head(args), "Struct error");
        let nstr = al_at(hinfo, 0);
        let _dchk = xae_chk_struct_redecl(nstr, xae_genv_structs(genv));
        let _pchk = if al_truthy(xae_proper_list_p(args)) {
            true
        } else {
            xae_raise("Struct error: malformed struct form")
        };
        let ntparams = al_at(hinfo, 1);
        let tparams = al_at(hinfo, 2);
        let tpset = xae_tparam_set(tparams, HashMap::new());
        let sname = string_to_symbol(nstr);
        let smap = xae_genv_structs(genv);
        let smap0 = xae_smap_add_all_tparams(map_put(smap, string_to_symbol(concat("__typ_decl:", nstr)), ntparams), tparams);
        let r2 = tail(args);
        let raw_fields = xae_defstruct_raw_fields(r2, tpset, smap0);
        let _fchk = xae_validate_fields(raw_fields, "Struct error", nstr, HashMap::new());
        let fields = xae_strip_param_types(raw_fields, "defstruct", smap0, tpset);
        let nf = xae_proper_list_len_loop(fields, 0);
        let pts = xae_field_pts(raw_fields, tpset, smap0);
        let rawi64 = if (ntparams == 0) {
            (if (nf >= 1) { (if (nf <= 6) { xae_all_i64_pts_p(pts) } else { None }) } else { None })
        } else {
            None
        };
        let cpts = (if al_truthy(rawi64) { xae_raw_i64_pts(pts) } else { pts });
        let tag = string_to_symbol(concat("__struct_", nstr));
        let mp = xae_split_mod_prefix(nstr);
        let mksym = string_to_symbol(concat(head(mp), "make-", tail(mp)));
        let predsym = string_to_symbol(concat(nstr, "-p"));
        let _rm = xae_chk_reserved_name(mksym);
        let _rp = xae_chk_reserved_name(predsym);
        let smap1 = map_put(map_put(smap0, sname, cons(tag, nf)), string_to_symbol(concat("__stype:", nstr)), true);
        let g1 = xae_genv_with_structs(genv, smap1);
        let g2 = xae_env_define_global(mksym, xae_make_clo_t(fields, vec![cons(sym("__xae_b_vec"), cons(vec![sym("quote"), tag], fields))], None, g1, mksym.to_string(), None, None, None, xae_opt_pts(cpts), None), g1);
        let g3 = xae_env_define_global(predsym, xae_make_clo(vec![sym("v")], vec![
            vec![
                sym("and"),
                vec![sym("__xae_b_vecp"), sym("v")],
                vec![
                    sym("and"),
                    vec![sym("__xae_b_fx="), vec![sym("__xae_b_vec-len"), sym("v")], al_wrap((nf + 1))],
                    vec![sym("__xae_b_eq"), vec![sym("__xae_b_vec-ref"), sym("v"), 0], vec![sym("quote"), tag]]
                ]
            ]
        ], None, g2, predsym.to_string()), g2);
        let g4 = xae_defstruct_fields_loop(nstr, fields, 1, g3, pts, cpts, rawi64);
        (sname, g4)
    }
}

/// Computes the polynomial rolling hash over an ADT type name matching the compiler's variant tag base.
pub fn xae_data_hash_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xae_data_hash_loop(s, al_wrap((i + 1)), n, al_mod(((acc * 31) + al_at(s, i)), 100000))
    }
}

/// Derives an ADT's deterministic integer base tag (1000 + hash*64) reserving a 64-tag slot per type.
pub fn xae_data_base_tag(tlow: Val) -> Val {
    let h = xae_data_hash_loop(tlow, 0, tlow.len(), 7);
    (1000 + (al_mod(h, 100000) * 64))
}

/// Defines variant-checked field accessor closures (V-f) for one ADT variant in global scope.
pub fn xae_data_fields_loop(vlow: Val, fields: Val, idx: Val, nf: Val, vtag: Val, genv: Val, pts: Val, tpt: Val) -> Val {
    if fields.is_none() {
        genv
    } else {
        let fstr = string_downcase(head(fields).to_string());
        let accsym = string_to_symbol(concat(vlow, "-", fstr));
        let _ra = xae_chk_reserved_name(accsym);
        let chk = vec![
            sym("and"),
            vec![sym("__xae_b_vecp"), sym("v")],
            vec![
                sym("and"),
                vec![sym("__xae_b_fx="), vec![sym("__xae_b_vec-len"), sym("v")], al_wrap((nf + 1))],
                vec![
                    sym("and"),
                    vec![sym("__xae_b_numberp"), vec![sym("__xae_b_vec-ref"), sym("v"), 0]],
                    vec![sym("__xae_b_fx="), vec![sym("__xae_b_vec-ref"), sym("v"), 0], vtag]
                ]
            ]
        ];
        let body = vec![
            sym("if"),
            chk,
            vec![sym("__xae_b_vec-ref"), sym("v"), idx],
            vec![sym("__xa_b_error"), concat(vlow, "-", fstr, ": wrong variant")]
        ];
        let g1 = xae_env_define_global(accsym, xae_make_clo_t(vec![sym("v")], vec![body], None, genv, accsym.to_string(), None, None, None, vec![tpt], head(pts)), genv);
        xae_data_fields_loop(vlow, tail(fields), al_wrap((idx + 1)), nf, vtag, g1, tail(pts), tpt)
    }
}

/// Mirrors the compiler's per-variant `data` checks in declaration order (malformed variant list, 64-variant cap, variant
/// spec shape, reserved nil/t/_ names, field specs) with identical messages, before duplicate-variant checks.
pub fn xae_data_precheck_loop(tstr: String, variants: Val, k: i64) -> bool {
    if variants.is_none() {
        true
    } else if (!pairp(variants)) {
        xae_raise(concat("Data error: malformed data declaration in ", tstr))
    } else if (k >= 64) {
        xae_raise(concat("Data error: too many variants (max 64) in ", tstr))
    } else {
        let v = head(variants);
        if (!(symbolp(v) || (pairp(v) && al_truthy(xae_proper_list_p(v)) && symbolp(head(v))))) {
            xae_raise(concat("Data error: invalid variant spec in ", tstr))
        } else {
            let vlow = string_downcase((if symbolp(v) { v } else { head(v) }).to_string());
            if ((vlow == "nil") || (vlow == "t") || (vlow == "_")) {
                xae_raise(concat("Data error: reserved variant name ", vlow))
            } else {
                xae_validate_fields((if pairp(v) { tail(v) } else { None }), "Data error", concat(tstr, "/", vlow), HashMap::new());
                xae_data_precheck_loop(tstr, tail(variants), al_wrap((k + 1)))
            }
        }
    }
}

/// Validates ADT variant declarations up front (max 64 variants, unique names, valid field types) before mutating genv.
pub fn xae_data_validate_loop(tstr: Val, variants: Val, k: Val, smap: Val, seen: Val, acc: Val, tpset: Val) -> Val {
    if variants.is_none() {
        reverse(acc)
    } else if (!pairp(variants)) {
        xae_raise("data: malformed variant list")
    } else if (k >= 64) {
        xae_raise(concat("Data error: too many variants (max 64) in ", tstr))
    } else {
        let v = head(variants);
        if (!(symbolp(v) || (pairp(v) && symbolp(head(v))))) {
            xae_raise(concat("data: malformed variant ", xae_format_sexp(v)))
        } else {
            let vsym_raw = (if symbolp(v) { v } else { head(v) });
            let vlow = string_downcase(vsym_raw.to_string());
            let vsym = string_to_symbol(vlow);
            if (seen.contains_key(vlow) || (!smap.get(vsym).is_none())) {
                xae_raise(concat("Data error: duplicate variant name ", vlow))
            } else {
                let raw_fields = (if pairp(v) { tail(v) } else { None });
                let fields = xae_strip_param_types(raw_fields, "data", smap, tpset);
                xae_data_validate_loop(tstr, tail(variants), al_wrap((k + 1)), smap, map_put(seen, vlow, true), cons(vec![vsym, fields, xae_field_pts(raw_fields, tpset, smap)], acc), tpset)
            }
        }
    }
}

/// Registers each validated ADT variant tag and defines its constructor, variant predicate, and field accessors.
pub fn xae_data_commit_loop(vspecs: Val, base_tag: Val, k: Val, genv: Val, arities_rev: Val, tpt: Val) -> Val {
    if vspecs.is_none() {
        (reverse(arities_rev), genv)
    } else {
        let spec = head(vspecs);
        let vsym_raw = al_at(spec, 0);
        let vlow = string_downcase(vsym_raw.to_string());
        let vsym = string_to_symbol(vlow);
        let fields = al_at(spec, 1);
        let fpts = al_at(spec, 2);
        let nf = xae_proper_list_len_loop(fields, 0);
        let vtag = (base_tag + k);
        let vpredsym = string_to_symbol(concat(vlow, "-p"));
        let _rv = xae_chk_reserved_name(vsym);
        let _rp = xae_chk_reserved_name(vpredsym);
        let g1 = xae_genv_with_structs(genv, map_put(xae_genv_structs(genv), vsym, cons(vtag, nf)));
        let g2 = xae_env_define_global(vsym, xae_make_clo_t(fields, vec![cons(sym("__xae_b_vec"), cons(vtag, fields))], None, g1, vlow, None, None, None, xae_opt_pts(fpts), None), g1);
        let g3 = xae_env_define_global(vpredsym, xae_make_clo(vec![sym("v")], vec![
            vec![
                sym("and"),
                vec![sym("__xae_b_vecp"), sym("v")],
                vec![
                    sym("and"),
                    vec![sym("__xae_b_fx="), vec![sym("__xae_b_vec-len"), sym("v")], al_wrap((nf + 1))],
                    vec![
                        sym("and"),
                        vec![sym("__xae_b_numberp"), vec![sym("__xae_b_vec-ref"), sym("v"), 0]],
                        vec![sym("__xae_b_fx="), vec![sym("__xae_b_vec-ref"), sym("v"), 0], vtag]
                    ]
                ]
            ]
        ], None, g2, vpredsym.to_string()), g2);
        let g4 = xae_data_fields_loop(vlow, fields, 1, nf, vtag, g3, fpts, tpt);
        xae_data_commit_loop(tail(vspecs), base_tag, al_wrap((k + 1)), g4, cons(nf, arities_rev), tpt)
    }
}

/// Evaluates (data ...), checking duplicate/hash-collision tags and defining the type predicate plus all variants.
pub fn xae_eval_data(args: Val, genv: Val) -> Val {
    if (!pairp(args)) {
        xae_raise("data requires type name")
    } else {
        let hinfo = xae_parse_type_hdr(head(args), "Data error");
        let tlow = al_at(hinfo, 0);
        let ntparams = al_at(hinfo, 1);
        let tname = string_to_symbol(tlow);
        let base_tag = xae_data_base_tag(tlow);
        let bkey = string_to_symbol(concat("__data_base:", base_tag.to_string()));
        let smap = xae_genv_structs(genv);
        let bhit = smap.get(bkey);
        if (!bhit.is_none()) {
            if (bhit == tlow) {
                xae_raise(concat("Data error: duplicate data type ", tlow))
            } else {
                xae_raise(concat("Data error: tag hash collision for ", tlow))
            }
        } else {
            let _sclash = if (smap.get(string_to_symbol(concat("__stype:", tlow)))).is_none() {
                true
            } else {
                xae_raise(concat("Data error: type ", tlow, " conflicts with existing struct type"))
            };
            let tpredsym = string_to_symbol(concat(tlow, "-p"));
            let _rtp = xae_chk_reserved_name(tpredsym);
            let smap0 = xae_smap_add_all_tparams(map_put(smap, string_to_symbol(concat("__typ_decl:", tlow)), ntparams), al_at(hinfo, 2));
            let _vchk = xae_data_precheck_loop(tlow, tail(args), 0);
            let vspecs = xae_data_validate_loop(tlow, tail(args), 0, smap0, HashMap::new(), None, xae_tparam_set(al_at(hinfo, 2), HashMap::new()));
            let g1 = xae_genv_with_structs(genv, map_put(map_put(smap0, bkey, tlow), string_to_symbol(concat("__dtype:", tlow)), cons(base_tag, xae_proper_list_len_loop(vspecs, 0))));
            let (arities, g2) = xae_data_commit_loop(vspecs, base_tag, 0, g1, None, xae_struct_pt(tlow));
            let nv = xae_proper_list_len_loop(arities, 0);
            let g3 = if (nv == 0) {
                xae_env_define_global(tpredsym, xae_make_clo(vec![sym("v")], vec![None], None, g2, tpredsym.to_string()), g2)
            } else {
                {
                    let avec = apply(vec, arities);
                    xae_env_define_global(tpredsym, xae_make_clo(vec![sym("v")], vec![
                        vec![
                            sym("and"),
                            vec![sym("__xae_b_vecp"), sym("v")],
                            vec![
                                sym("and"),
                                vec![sym("__xae_b_fx>="), vec![sym("__xae_b_vec-len"), sym("v")], 1],
                                vec![
                                    sym("and"),
                                    vec![sym("__xae_b_numberp"), vec![sym("__xae_b_vec-ref"), sym("v"), 0]],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("idx"), vec![sym("__xae_b_fx-"), vec![sym("__xae_b_vec-ref"), sym("v"), 0], base_tag]]],
                                        vec![
                                            sym("and"),
                                            vec![sym("__xae_b_fx>="), sym("idx"), 0],
                                            vec![
                                                sym("and"),
                                                vec![sym("__xae_b_fx<"), sym("idx"), nv],
                                                vec![
                                                    sym("__xae_b_fx="),
                                                    vec![sym("__xae_b_vec-len"), sym("v")],
                                                    vec![sym("__xae_b_fx+"), vec![sym("__xae_b_vec-ref"), vec![sym("quote"), avec], sym("idx")], 1]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ], None, g2, tpredsym.to_string()), g2)
                }
            };
            (tname, g3)
        }
    }
}

/// Evaluates a (type Alias Target) or (type (Alias T ...) Target) declaration as a no-op returning nil after validation.
pub fn xae_eval_type(args: Val, genv: Val) -> Val {
    if (!(xae_proper_list_len_loop(args, 0) == 2)) {
        xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
    } else {
        let hinfo = xae_parse_type_alias_hdr(head(args));
        let aname = al_at(hinfo, 0);
        let ntparams = al_at(hinfo, 1);
        let tparams = al_at(hinfo, 2);
        let rhs = head(tail(args));
        let smap = xae_genv_structs(genv);
        let prev = xae_lookup_alias(aname, smap);
        let decl = xae_lookup_tdecl_arity(aname, smap);
        if ((!prev.is_none()) && (al_at(prev, 0) == tparams) && (al_at(prev, 1) == rhs)) {
            (None, genv)
        } else if (!prev.is_none()) {
            xae_raise(concat("Type error: duplicate type alias ", aname))
        } else if (!decl.is_none()) {
            xae_raise(concat("Type error: duplicate type definition ", aname))
        } else {
            let smap1 = map_put(map_put(smap, string_to_symbol(concat("__typ_decl:", aname)), ntparams), string_to_symbol(concat("__typ_alias:", aname)), vec![tparams, rhs]);
            let _cyc = xae_alias_check_dfs(aname, HashMap::new(), HashMap::new(), smap1);
            let _val = xae_validate_and_expand_type(rhs, smap1, xae_tparam_set(tparams, HashMap::new()));
            (None, xae_genv_with_structs(genv, smap1))
        }
    }
}

/// Parses recv-match clauses and optional trailing ((:after ms) body...) timeout arm.
pub fn xae_parse_recv_clauses_loop(clauses: Val, seen_after: Val, pcls: Val, after_spec: Val) -> Val {
    if clauses.is_none() {
        if (pcls.is_none() && seen_after.is_none()) {
            xae_raise("recv-match: expected at least one clause")
        } else {
            vec![reverse(pcls), seen_after, after_spec]
        }
    } else {
        let cl = head(clauses);
        if (!pairp(cl)) {
            xae_raise("recv-match: invalid clause")
        } else if al_truthy(seen_after) {
            xae_raise("recv-match: :after clause must be last")
        } else {
            let c0 = head(cl);
            if (symbolp(c0) && (string_downcase(c0.to_string()) == ":after")) {
                xae_raise("recv-match: :after clause must be ((:after timeout-ms) body...)")
            } else if (pairp(c0) && symbolp(head(c0)) && (string_downcase(head(c0).to_string()) == ":after")) {
                if ((!pairp(tail(c0))) || (!tail(tail(c0)).is_none())) {
                    xae_raise("recv-match: :after expects 1 timeout expression")
                } else {
                    xae_parse_recv_clauses_loop(tail(clauses), true, pcls, cons(head(tail(c0)), tail(cl)))
                }
            } else {
                let sc = xae_split_match_clause(cl);
                xae_parse_recv_clauses_loop(tail(clauses), None, cons(sc, pcls), after_spec)
            }
        }
    }
}

/// Detects whether any recv-match arm mentions an ADT variant to apply ADT pattern rules.
pub fn xae_recv_match_adt_p(pcls: Val, smap: Val) -> Val {
    if pcls.is_none() {
        None
    } else {
        let pat = al_at(head(pcls), 0);
        if al_truthy(xae_is_adt_match_p(vec![vec![pat]], smap)) {
            true
        } else {
            xae_recv_match_adt_p(tail(pcls), smap)
        }
    }
}

/// Checks all parsed recv-match clauses up front for duplicate pattern binders and asymmetric or-patterns.
pub fn xae_recv_check_pcls(pcls: Val, genv: Val, is_adt: Val) -> Val {
    if pcls.is_none() {
        true
    } else {
        let npat = xae_norm_top_pat(al_at(head(pcls), 0), is_adt);
        xae_pat_check_dups(npat, genv, HashMap::new());
        xae_pat_check_ors(npat, genv);
        xae_recv_check_pcls(tail(pcls), genv, is_adt)
    }
}

/// Walks the post-guard stash `cur` against the pre-guard FIFO envelopes `sf` (which end at the peeked envelope
/// `menv`) by envelope identity, returning `(sk-rev tail stolen)`: survivors of the skipped prefix stay tested.
pub fn xae_recv_reconcile_prefix(sf: Val, cur: Val, menv: Val, nsk: Val) -> Val {
    if (pairp(cur) && (!(al_eq(head(sf), menv)))) {
        if al_eq(head(cur), head(sf)) {
            xae_recv_reconcile_prefix(tail(sf), tail(cur), menv, cons(head(cur), nsk))
        } else {
            xae_recv_reconcile_prefix(tail(sf), cur, menv, nsk)
        }
    } else if (pairp(cur) && al_eq(head(cur), menv)) {
        (nsk, tail(cur), None)
    } else {
        (nsk, cur, true)
    }
}

/// Reconciles the post-guard host stash against the installed `saved` envelope list (O(1) when untouched), so
/// duplicate `eq`/`equal` messages are never confused across nested receives, rebuilds or unwinds.
pub fn xae_recv_reconcile(post: Val, saved: Val, menv: Val, sk_rev: Val, q: Val) -> Val {
    if al_eq(post, saved) {
        (sk_rev, q, None)
    } else {
        xae_recv_reconcile_prefix(saved, post, menv, None)
    }
}

/// Tries recv-match arms and their :when guards against one message (envelope `menv`) using unboxed depth `d`,
/// preserving the host TLS[65480] FIFO envelope stash across guard unwinds and threading genv updates.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_recv_match_first_arm_d(pcls: Val, msg: Val, menv: Val, lenv: Val, genv: Val, is_adt: Val, sk_rev: Val, q: Val, q0ok: Val, d: i64) -> Val {
    if pcls.is_none() {
        (None, genv, sk_rev, q, None, q0ok)
    } else {
        let sc = head(pcls);
        let pat = al_at(sc, 0);
        let hasg = al_at(sc, 1);
        let guard = al_at(sc, 2);
        let body = al_at(sc, 3);
        let res = xae_match_pat(xae_norm_top_pat(pat, is_adt), msg, lenv, genv);
        if res.is_none() {
            xae_recv_match_first_arm_d(tail(pcls), msg, menv, lenv, genv, is_adt, sk_rev, q, q0ok, d)
        } else if (!al_truthy(hasg)) {
            (cons(tail(res), body), genv, sk_rev, q, None, q0ok)
        } else {
            let saved = xae_rev_append(sk_rev, cons(menv, q));
            __xa_recv_stash_put(saved);
            let (gv, ng) = xae_eval_nt_d(guard, tail(res), genv, d);
            let post = __xa_recv_stash_take();
            let nq0ok = (if al_eq(post, saved) { q0ok } else { None });
            let (nsk, nq, stolen) = xae_recv_reconcile(post, saved, menv, sk_rev, q);
            if al_truthy(gv) {
                (cons(tail(res), body), ng, nsk, nq, stolen, nq0ok)
            } else if al_truthy(stolen) {
                (None, ng, nsk, nq, true, nq0ok)
            } else {
                xae_recv_match_first_arm_d(tail(pcls), msg, menv, lenv, ng, is_adt, nsk, nq, nq0ok, d)
            }
        }
    }
}

/// Scans host TLS[65480] stashed envelopes, then newly arriving mailbox messages (enveloped on arrival), with depth
/// `d`, reusing the untouched incoming stash list on MPSC matches and keeping FIFO order across guard unwinds.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_recv_match_loop_d(pcls: Val, is_adt: Val, deadline: Val, q: Val, sk_rev: Val, q0st: Val, has_after: Val, abody: Val, lenv: Val, genv: Val, d: i64) -> Val {
    let q0 = head(q0st);
    let q0ok = tail(q0st);
    if pairp(q) {
        let menv = head(q);
        let msg = head(menv);
        let nq = tail(q);
        let (hit, ng, nsk, nq2, stolen, nq0ok) = xae_recv_match_first_arm_d(pcls, msg, menv, lenv, genv, is_adt, sk_rev, nq, q0ok, d);
        if al_truthy(hit) {
            __xa_recv_stash_put(xae_rev_append(nsk, nq2));
            if tail(hit).is_none() {
                (None, ng)
            } else {
                xae_eval_seq_d(tail(hit), head(hit), ng, d)
            }
        } else {
            let nq0st = (if al_eq(nq0ok, q0ok) { q0st } else { cons(q0, nq0ok) });
            xae_recv_match_loop_d(pcls, is_adt, deadline, nq2, (if al_truthy(stolen) { nsk } else { cons(menv, nsk) }), nq0st, has_after, abody, lenv, ng, d)
        }
    } else {
        let (got, ng1) = xae_recv_mbox_until(deadline, genv);
        if got.is_none() {
            __xa_recv_stash_put((if al_truthy(q0ok) { q0 } else { (if sk_rev.is_none() { None } else { reverse(sk_rev) }) }));
            if abody.is_none() {
                (None, ng1)
            } else {
                xae_eval_seq_d(abody, lenv, ng1, d)
            }
        } else {
            let msg = tail(got);
            let menv = cons(msg, None);
            let (hit, ng2, nsk, nq2, stolen, nq0ok) = xae_recv_match_first_arm_d(pcls, msg, menv, lenv, ng1, is_adt, sk_rev, None, q0ok, d);
            if al_truthy(hit) {
                __xa_recv_stash_put((if al_truthy(nq0ok) { q0 } else { xae_rev_append(nsk, nq2) }));
                if tail(hit).is_none() {
                    (None, ng2)
                } else {
                    xae_eval_seq_d(tail(hit), head(hit), ng2, d)
                }
            } else {
                let nq0st = (if q0ok.is_none() { q0st } else { cons(q0, None) });
                xae_recv_match_loop_d(pcls, is_adt, deadline, nq2, (if al_truthy(stolen) { nsk } else { cons(menv, nsk) }), nq0st, has_after, abody, lenv, ng2, d)
            }
        }
    }
}

/// Evaluates selective actor receive (recv-match ...) with explicit depth `d`, host TLS[65480] stash
/// preservation across unwinds, fixnum :after timeout parity, and TCO for arm bodies.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_recv_match_d(clauses: Val, lenv: Val, genv: Val, d: i64) -> Val {
    let parsed = xae_parse_recv_clauses_loop(clauses, None, None, None);
    let pcls = al_at(parsed, 0);
    let has_after = al_at(parsed, 1);
    let aspec = al_at(parsed, 2);
    let is_adt = xae_recv_match_adt_p(pcls, xae_genv_structs(genv));
    xae_recv_check_pcls(pcls, genv, is_adt);
    let (ams, ng1) = if al_truthy(has_after) {
    {
        let (av, ng0) = xae_eval_nt_d(head(aspec), lenv, genv, d);
        let iv = xae_expect_int(av, "recv-match :after");
        if al_truthy(xae_fix61p(iv)) {
            (iv, ng0)
        } else {
            xae_raise("Expected integer")
        }
    }
} else {
    (-1, genv)
};
    let deadline = (if (!al_truthy(has_after)) { -1 } else { (if (ams <= 0) { 0 } else { {
        let cms = (if (ams > 1000000000) { 1000000000 } else { ams });
        (sys_time_ns() + (cms * 1000000))
    } }) });
    let abody = (if al_truthy(has_after) { tail(aspec) } else { None });
    let q = __xa_recv_stash_take();
    xae_recv_match_loop_d(pcls, is_adt, deadline, q, None, cons(q, true), has_after, abody, lenv, ng1, d)
}

/// Evaluates selective actor receive (recv-match ...) with pattern guards, mailbox stashing, and bounded timeouts.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_recv_match(clauses: Val, lenv: Val, genv: Val) -> Val {
    xae_eval_recv_match_d(clauses, lenv, genv, xae_genv_depth(genv))
}

/// Recognizes unshadowable control/effectful builtins that module macro templates shield via __xa_b_* aliases.
pub fn xae_mtp_shielded_bi_p(nm: String) -> bool {
    (
        (string_find(nm, "|", 0) < 0) &&
        (string_find(
            "|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|",
            concat("|", concat(nm, "|")),
            0
        ) >= 0)
    )
}

/// Extracts the canonical builtin name from a shielded __xa_b_* alias string, or nil when not a shielded alias.
pub fn xae_shielded_bi_alias_name(s: String) -> Val {
    if ((s.len() > 7) && (al_at(s, 0) == 95) && (al_at(s, 1) == 95)) {
        let low = string_downcase(s);
        if ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_") {
            let bn = (&low[7..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if al_truthy(xae_mtp_shielded_bi_p(bn)) {
                bn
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

/// Standard symbol-head function call path (used when a hot builtin is shadowed, redefined, or called with non-fast arity).
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_call_slow(hd: Val, args: Val, lenv: Val, genv: Val, d: i64) -> Val {
    let bn = xae_shielded_bi_alias_name(hd.to_string());
    if al_truthy(bn) {
        if ((!(bn == "error")) && al_truthy(xae_genv_pure_p(genv))) {
            xae_raise(concat("Undefined variable: ", hd.to_string()))
        } else {
            let (arg_vals, ng1) = xae_eval_args_d(args, lenv, genv, d);
            xae_dispatch_builtin_d(string_to_symbol(bn), arg_vals, ng1, d)
        }
    } else {
        let fn_ = xae_env_lookup(hd, lenv, genv);
        let (arg_vals, ng1) = xae_eval_args_d(args, lenv, genv, d);
        xae_apply_tail_d(fn_, arg_vals, ng1, d)
    }
}

/// Returns t iff hot builtin symbol hd has neither been globally redefined nor lexically shadowed in lenv.
pub fn xae_hot_unshadowed_p(hd: Symbol, lenv: XaeLenv, genv: Vec<Val>) -> bool {
    ((xae_genv_hot_redef(genv) == 0) && (xae_lenv_find(hd, lenv)).is_none())
}

/// Dispatches Alien special forms via O(1) `case` with explicit unboxed depth `d`, preserving Wave 1+2 typing and direct unshadowed hot-builtin fast paths.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_special_d(hd: Val, args: Val, lenv: Val, genv: Val, d: i64) -> Val {
    let __xar_case_k = hd;
    if __xar_case_k == sym("if") {
        if ((!pairp(args)) ||
            (!pairp(tail(args))) ||
            (pairp(tail(tail(args))) && (!tail(tail(tail(args))).is_none()))) {
            xae_raise("Malformed if")
        } else {
            let (cv, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            if al_truthy(cv) {
                xae_eval_raw_d(head(tail(args)), lenv, ng1, d)
            } else {
                let rest2 = tail(tail(args));
                if pairp(rest2) {
                    xae_eval_raw_d(head(rest2), lenv, ng1, d)
                } else {
                    (None, ng1)
                }
            }
        }
    } else if __xar_case_k == sym("=") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("="), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && numberp(b)) {
                ((a == b), ng2)
            } else {
                (xae_b_num_eq(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("-") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("-"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && numberp(b)) {
                ((a - b), ng2)
            } else {
                (xae_b_sub(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("+") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("+"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && numberp(b)) {
                ((a + b), ng2)
            } else {
                (xae_b_add(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("*") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("*"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && numberp(b)) {
                ((a * b), ng2)
            } else {
                (xae_b_mul(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("<") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("<"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && numberp(b)) {
                ((a < b), ng2)
            } else {
                (xae_b_lt(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym(">") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym(">"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && numberp(b)) {
                ((a > b), ng2)
            } else {
                (xae_b_gt(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("<=") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("<="), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && numberp(b)) {
                ((a <= b), ng2)
            } else {
                (xae_b_le(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym(">=") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym(">="), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && numberp(b)) {
                ((a >= b), ng2)
            } else {
                (xae_b_ge(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("cons") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("cons"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            (cons(a, b), ng2)
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("car") {
        if (pairp(args) && tail(args).is_none() && al_truthy(xae_hot_unshadowed_p(sym("car"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            (xae_safe_car(a, "car"), ng1)
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("cdr") {
        if (pairp(args) && tail(args).is_none() && al_truthy(xae_hot_unshadowed_p(sym("cdr"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            (xae_safe_cdr(a, "cdr"), ng1)
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("list") {
        if al_truthy(xae_hot_unshadowed_p(sym("list"), lenv, genv)) {
            xae_eval_args_d(args, lenv, genv, d)
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("null") || __xar_case_k == sym("not") {
        if (pairp(args) && tail(args).is_none() && al_truthy(xae_hot_unshadowed_p(hd, lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            (a.is_none(), ng1)
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("eq") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("eq"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            (al_eq(a, b), ng2)
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("funcall") {
        if (pairp(args) && al_truthy(xae_hot_unshadowed_p(sym("funcall"), lenv, genv))) {
            let (fn_, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (avals, ng2) = xae_eval_args_d(tail(args), lenv, ng1, d);
            xae_apply_tail_d(fn_, avals, ng2, d)
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("apply") {
        if (pairp(args) && pairp(tail(args)) && al_truthy(xae_hot_unshadowed_p(sym("apply"), lenv, genv))) {
            if tail(tail(args)).is_none() {
                let (fn_, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
                let (last_l, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
                let _tot = xae_walk_apply_tail(last_l, 0, fn_);
                xae_apply_tail_d(fn_, last_l, ng2, d)
            } else {
                let (fn_, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
                let (rest_vals, ng2) = xae_eval_args_d(tail(args), lenv, ng1, d);
                xae_apply_tail_d(fn_, xae_flatten_apply_args(fn_, rest_vals, None, 0), ng2, d)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("f64+") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("f64+"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (f64p(a) && f64p(b)) {
                ((a + b), ng2)
            } else {
                (xae_b_f64_add(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("f64-") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("f64-"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (f64p(a) && f64p(b)) {
                ((a - b), ng2)
            } else {
                (xae_b_f64_sub(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("fx+") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("fx+"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && al_truthy(xae_fix61p(a)) && numberp(b) && al_truthy(xae_fix61p(b))) {
                (al_wrap((a + b)), ng2)
            } else {
                (xae_b_fx_add(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("fx-") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("fx-"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && al_truthy(xae_fix61p(a)) && numberp(b) && al_truthy(xae_fix61p(b))) {
                (al_wrap((a - b)), ng2)
            } else {
                (xae_b_fx_sub(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("fx=") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("fx="), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && al_truthy(xae_fix61p(a)) && numberp(b) && al_truthy(xae_fix61p(b))) {
                ((a == b), ng2)
            } else {
                (xae_b_fx_eq(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("fx<") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("fx<"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && al_truthy(xae_fix61p(a)) && numberp(b) && al_truthy(xae_fix61p(b))) {
                ((a < b), ng2)
            } else {
                (xae_b_fx_lt(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("fx>") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("fx>"), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && al_truthy(xae_fix61p(a)) && numberp(b) && al_truthy(xae_fix61p(b))) {
                ((a > b), ng2)
            } else {
                (xae_b_fx_gt(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("fx<=") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("fx<="), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && al_truthy(xae_fix61p(a)) && numberp(b) && al_truthy(xae_fix61p(b))) {
                ((a <= b), ng2)
            } else {
                (xae_b_fx_le(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("fx>=") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            al_truthy(xae_hot_unshadowed_p(sym("fx>="), lenv, genv))) {
            let (a, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let (b, ng2) = xae_eval_nt_d(head(tail(args)), lenv, ng1, d);
            if (numberp(a) && al_truthy(xae_fix61p(a)) && numberp(b) && al_truthy(xae_fix61p(b))) {
                ((a >= b), ng2)
            } else {
                (xae_b_fx_ge(vec![a, b], ng2), ng2)
            }
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else if __xar_case_k == sym("quote") {
        if (pairp(args) && tail(args).is_none()) {
            (head(args), genv)
        } else {
            xae_raise("quote expects 1 arg")
        }
    } else if __xar_case_k == sym("let") {
        if ((!pairp(args)) || (!pairp(tail(args)))) {
            xae_raise("Malformed let")
        } else {
            let bnds = head(args);
            if (pairp(bnds) &&
                tail(bnds).is_none() &&
                pairp(head(bnds)) &&
                symbolp(head(head(bnds))) &&
                pairp(tail(head(bnds))) &&
                tail(tail(head(bnds))).is_none()) {
                let b = head(bnds);
                let (v, ng1) = xae_eval_nt_d(head(tail(b)), lenv, genv, d);
                xae_eval_seq_d(tail(args), cons(cons(head(b), v), lenv), ng1, d)
            } else {
                let (body_env, ng1) = xae_eval_let_bnds_d(bnds, lenv, genv, d, lenv, None, "let");
                xae_eval_seq_d(tail(args), body_env, ng1, d)
            }
        }
    } else if __xar_case_k == sym("par-let") {
        if ((!pairp(args)) || (!pairp(tail(args)))) {
            xae_raise("Malformed par-let")
        } else {
            let (body_env, ng1) = xae_eval_par_let_bnds_d(head(args), lenv, genv, d);
            xae_eval_seq_d(tail(args), body_env, ng1, d)
        }
    } else if __xar_case_k == sym("values") {
        let (vals, ng1) = xae_eval_args_d(args, lenv, genv, d);
        if vals.is_none() {
            (None, ng1)
        } else if tail(vals).is_none() {
            (head(vals), ng1)
        } else {
            (cons(xae_mv_sentinel, vals), ng1)
        }
    } else if __xar_case_k == sym("mv-let") || __xar_case_k == sym("bind") {
        if ((!pairp(args)) || (!pairp(tail(args))) || (!pairp(tail(tail(args))))) {
            xae_raise("mv-let requires vars, producer, and body")
        } else {
            let vars = {
                xae_reject_typed_binders(head(args));
                xae_strip_param_types(head(args), "mv-let", xae_genv_structs(genv), HashMap::new())
            };
            let prod_e = head(tail(args));
            let body = tail(tail(args));
            let (prod, ng1) = xae_eval_nt_raw_d(prod_e, lenv, genv, d);
            let mvals = (if al_truthy(xae_mvp(prod)) { tail(prod) } else { vec![prod] });
            let nlenv = xae_bind_mv_vars(vars, mvals, lenv);
            xae_eval_seq_d(body, nlenv, ng1, d)
        }
    } else if __xar_case_k == sym("progn") {
        xae_eval_seq_d(args, lenv, genv, d)
    } else if __xar_case_k == sym("with-arena") {
        xae_eval_with_arena_d(args, lenv, genv, d)
    } else if __xar_case_k == sym("and") {
        xae_eval_and_d(args, lenv, genv, d)
    } else if __xar_case_k == sym("or") {
        xae_eval_or_d(args, lenv, genv, d)
    } else if __xar_case_k == sym("cond") {
        xae_eval_cond_clauses_d(args, lenv, genv, d)
    } else if __xar_case_k == sym("case") {
        if (!pairp(args)) {
            xae_raise("case requires a key expression")
        } else {
            let (kv, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            xae_eval_case_clauses_d(kv, tail(args), lenv, ng1, d)
        }
    } else if __xar_case_k == sym("lambda") {
        if ((!pairp(args)) || (!pairp(tail(args)))) {
            xae_raise("lambda requires params and body")
        } else {
            let _tb = xae_reject_typed_binders(head(args));
            let pinfo = xae_parse_params_with_reqs(head(args), "lambda", xae_genv_structs(genv), HashMap::new());
            let params = head(pinfo);
            let preqs = tail(pinfo);
            let body = tail(args);
            (xae_make_clo_cd(params, body, lenv, genv, "<lambda>", preqs, None, None), genv)
        }
    } else if __xar_case_k == sym("let*") {
        if ((!pairp(args)) || (!pairp(tail(args)))) {
            xae_raise("let* requires bindings and body")
        } else {
            let (nlenv, ng1) = xae_eval_letstar_bnds_d(head(args), lenv, genv, d);
            xae_eval_seq_d(tail(args), nlenv, ng1, d)
        }
    } else if __xar_case_k == sym("future") {
        if (pairp(args) && tail(args).is_none()) {
            let fc = xae_genv_fcache(genv);
            let fid = head(fc);
            let ng = xae_genv_with_fcache(genv, cons(al_wrap((fid + 1)), tail(fc)));
            (xae_make_future_id(fid, xae_make_clo(None, vec![head(args)], lenv, genv, "<future>")), ng)
        } else {
            xae_raise("future expects 1 arg")
        }
    } else if __xar_case_k == sym("quasiquote") {
        if (pairp(args) && tail(args).is_none()) {
            let g_sync = xae_sync_depth(genv, d);
            let (v, ng1) = xae_eval_qq(head(args), 0, lenv, g_sync);
            (v, xae_unsync_depth(genv, g_sync, ng1))
        } else {
            xae_raise("quasiquote expects 1 arg")
        }
    } else if __xar_case_k == sym("unquote") {
        xae_raise("unquote (,) outside quasiquote")
    } else if __xar_case_k == sym("unquote-splicing") {
        xae_raise("unquote-splicing (,@) outside quasiquote")
    } else if __xar_case_k == sym("->>") {
        if ((!pairp(args)) || (!al_truthy(xae_proper_list_p(args)))) {
            xae_raise("Syntax error: ->> requires at least 1 argument")
        } else if tail(args).is_none() {
            xae_eval_raw_d(head(args), lenv, genv, d)
        } else {
            let _chk = xae_thread_validate_steps(tail(args));
            let (v0, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            xae_eval_thread_steps_d(tail(args), v0, lenv, ng1, d)
        }
    } else if __xar_case_k == sym("defvar") || __xar_case_k == sym("setq") || __xar_case_k == sym("while") {
        xae_raise(concat("Pure error: Alien is strictly pure; ", hd.to_string(), " is not supported"))
    } else if __xar_case_k == sym("catch-return") {
        let g_sync = xae_sync_depth(genv, d);
        let (v, ng1) = xae_eval_catch(args, lenv, g_sync);
        (v, xae_unsync_depth(genv, g_sync, ng1))
    } else if __xar_case_k == sym("return-val") {
        let g_sync = xae_sync_depth(genv, d);
        let (v, ng1) = (if pairp(args) { xae_eval_raw(head(args), lenv, g_sync) } else { (None, g_sync) });
        if al_truthy(xae_genv_barrier(ng1)) {
            xae_raise("return-val outside catch-return")
        } else {
            return vec![xae_ret_sentinel, v, ng1];
        }
    } else if __xar_case_k == sym("defun") || __xar_case_k == sym("defun-local") || __xar_case_k == sym("def") || __xar_case_k == sym("def-") {
        if ((!pairp(args)) || (!pairp(tail(args))) || (!pairp(tail(tail(args))))) {
            xae_raise("defun requires name, params, and body")
        } else {
            let hinfo = xae_parse_fn_hdr(head(args));
            let fname = al_at(hinfo, 0);
            let _reserved = xae_chk_reserved_name(fname);
            let smap = xae_genv_structs(genv);
            let tpset = if (al_at(hinfo, 1)).is_none() {
                al_map_get_or(smap, sym("__all_tparams"), HashMap::new())
            } else {
                al_at(hinfo, 2)
            };
            let pinfo = xae_parse_params_with_reqs(head(tail(args)), "defun", smap, tpset);
            let params = head(pinfo);
            let preqs = tail(pinfo);
            let after = tail(tail(args));
            let has_ret = (pairp(after) && (symbolp(head(after)) && (string_downcase(head(after).to_string()) == "->")));
            let rawret = if al_truthy(has_ret) {
                if (pairp(tail(after)) && pairp(tail(tail(after)))) {
                    head(tail(after))
                } else {
                    xae_raise("defun -> requires return type and body")
                }
            } else {
                None
            };
            let rpair = if al_truthy(has_ret) {
                xae_split_ret_refinement(rawret, smap, tpset)
            } else {
                cons(None, None)
            };
            let _retchk = (if al_truthy(has_ret) { xae_validate_and_expand_type(head(rpair), smap, tpset) } else { true });
            let rpred = tail(rpair);
            let after1 = (if al_truthy(has_ret) { tail(tail(after)) } else { after });
            let rem = xae_split_defun_cap(after1);
            let cinfo = xae_split_contracts_loop(rem, None, None, None);
            let reqs = append(preqs, al_at(cinfo, 0));
            let ens0 = al_at(cinfo, 1);
            let ens = (if rpred.is_none() { ens0 } else { cons(rpred, ens0) });
            let decs = al_at(cinfo, 2);
            let body = al_at(cinfo, 3);
            let _bchk = xae_validate_exprs_types(body, smap, tpset);
            let _qchk = xae_validate_exprs_types(reqs, smap, tpset);
            let _echk = xae_validate_exprs_types(ens, smap, tpset);
            let _dchk = xae_validate_exprs_types(decs, smap, tpset);
            let clo = xae_make_clo_t(params, body, lenv, genv, fname.to_string(), reqs, ens, decs, xae_opt_pts(xae_params_ptypes(head(tail(args)), tpset, smap)), (if al_truthy(has_ret) { xae_ret_marker(head(rpair), tpset, smap) } else { None }));
            let ng = xae_env_define_global(fname, clo, genv);
            (fname, ng)
        }
    } else if __xar_case_k == sym("export") {
        xae_check_sym_list(args, "export");
        (None, genv)
    } else if __xar_case_k == sym("defstruct") || __xar_case_k == sym("struct") {
        xae_eval_defstruct(args, genv)
    } else if __xar_case_k == sym("data") {
        xae_eval_data(args, genv)
    } else if __xar_case_k == sym("match") {
        if (!pairp(args)) {
            xae_raise("match requires a scrutinee expression")
        } else {
            let (scrut, ng1) = xae_eval_nt_d(head(args), lenv, genv, d);
            let cls = tail(args);
            let is_adt = xae_is_adt_match_p(cls, xae_genv_structs(ng1));
            xae_validate_match_clauses(cls, ng1, is_adt);
            xae_eval_match_clauses_d(scrut, cls, lenv, ng1, is_adt, d)
        }
    } else if __xar_case_k == sym("recv-match") {
        xae_eval_recv_match_d(args, lenv, genv, d)
    } else if __xar_case_k == sym("module") {
        xae_raise("Module error: module must be at top level")
    } else if __xar_case_k == sym("import") {
        xae_raise("Module error: import must be at top level")
    } else if __xar_case_k == sym("__xa_vec_lit") {
        (apply(vec, args), genv)
    } else if __xar_case_k == sym("__xae_b_vec") || __xar_case_k == sym("__xae_b_vecp") || __xar_case_k == sym("__xae_b_vec-len") || __xar_case_k == sym("__xae_b_vec-ref") || __xar_case_k == sym("__xae_b_vec-set") || __xar_case_k == sym("__xae_b_eq") || __xar_case_k == sym("__xae_b_fx=") || __xar_case_k == sym("__xae_b_fx>=") || __xar_case_k == sym("__xae_b_fx<") || __xar_case_k == sym("__xae_b_fx-") || __xar_case_k == sym("__xae_b_fx+") || __xar_case_k == sym("__xae_b_numberp") {
        let (arg_vals, ng1) = xae_eval_args_d(args, lenv, genv, d);
        let s = hd.to_string();
        xae_dispatch_builtin_d(string_to_symbol((&s[8..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), arg_vals, ng1, d)
    } else if __xar_case_k == sym("fxshl") || __xar_case_k == sym("fxshr") {
        if (pairp(args) &&
            pairp(tail(args)) &&
            tail(tail(args)).is_none() &&
            numberp(head(tail(args))) &&
            (!al_truthy(xae_fix61p(head(tail(args)))))) {
            xae_eval_raw_d(vec![hd, head(args), al_mod(head(tail(args)), 64)], lenv, genv, d)
        } else {
            xae_eval_call_slow(hd, args, lenv, genv, d)
        }
    } else {
        xae_eval_call_slow(hd, args, lenv, genv, d)
    }
}

/// Short-circuiting logical conjunction threading unboxed depth `d` and preserving tail position on the final form.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_and_d(args: Val, lenv: Val, genv: Val, d: i64) -> Val {
    if args.is_none() {
        (true, genv)
    } else if tail(args).is_none() {
        xae_eval_raw_d(head(args), lenv, genv, d)
    } else {
        let (v, ng) = xae_eval_nt_d(head(args), lenv, genv, d);
        if v.is_none() {
            (None, ng)
        } else {
            xae_eval_and_d(tail(args), lenv, ng, d)
        }
    }
}

/// Short-circuiting logical disjunction threading unboxed depth `d` and preserving tail position on the final form.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_or_d(args: Val, lenv: Val, genv: Val, d: i64) -> Val {
    if args.is_none() {
        (None, genv)
    } else if tail(args).is_none() {
        xae_eval_raw_d(head(args), lenv, genv, d)
    } else {
        let (v, ng) = xae_eval_nt_d(head(args), lenv, genv, d);
        if al_truthy(v) {
            (v, ng)
        } else {
            xae_eval_or_d(tail(args), lenv, ng, d)
        }
    }
}

/// Evaluates cond clauses sequentially with explicit unboxed depth `d` and tail-position body evaluation.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_cond_clauses_d(cls: Val, lenv: Val, genv: Val, d: i64) -> Val {
    if cls.is_none() {
        (None, genv)
    } else if pairp(cls) {
        let cl = head(cls);
        if (!pairp(cl)) {
            xae_raise("Empty cond clause")
        } else {
            let tst = head(cl);
            let body = tail(cl);
            if al_truthy(xae_cond_default_p(tst, lenv, genv)) {
                if body.is_none() {
                    (true, genv)
                } else {
                    xae_eval_seq_d(body, lenv, genv, d)
                }
            } else {
                let (cv, ng) = xae_eval_nt_d(tst, lenv, genv, d);
                if al_truthy(cv) {
                    if body.is_none() {
                        (cv, ng)
                    } else {
                        xae_eval_seq_d(body, lenv, ng, d)
                    }
                } else {
                    xae_eval_cond_clauses_d(tail(cls), lenv, ng, d)
                }
            }
        }
    } else {
        xae_raise("Malformed cond clauses")
    }
}

/// Dispatches case clauses in order with explicit unboxed depth `d` and tail-position body evaluation.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_case_clauses_d(key: Val, cls: Val, lenv: Val, genv: Val, d: i64) -> Val {
    if cls.is_none() {
        (None, genv)
    } else if pairp(cls) {
        let cl = head(cls);
        if (!pairp(cl)) {
            xae_raise("Empty or malformed case clause")
        } else {
            let chd = head(cl);
            let cbody = tail(cl);
            let hit = (if (al_eq(chd, sym("else")) || al_eq(chd, true)) { true } else { (if al_truthy(xae_case_float_key_p(chd)) { xae_raise("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)") } else { (if pairp(chd) { xae_case_match_list(key, xae_case_check_datums(chd)) } else { (if chd.is_none() { None } else { (key == chd) }) }) }) });
            if al_truthy(hit) {
                if cbody.is_none() {
                    (None, genv)
                } else {
                    xae_eval_seq_d(cbody, lenv, genv, d)
                }
            } else {
                xae_eval_case_clauses_d(key, tail(cls), lenv, genv, d)
            }
        }
    } else {
        xae_raise("Malformed case clauses")
    }
}

/// Dispatches all Alien special forms and falls back to symbol lookup plus tail-call application.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_special(hd: Val, args: Val, lenv: Val, genv: Val) -> Val {
    xae_eval_special_d(hd, args, lenv, genv, xae_genv_depth(genv))
}

/// Evaluates quasiquoted vector elements at nesting depth, handling ,@ splicing at depth 0.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_qq_vec_loop(v: Val, i: Val, n: Val, depth: Val, lenv: Val, genv: Val, acc: Val) -> Val {
    if (i >= n) {
        (apply(vec, reverse(acc)), genv)
    } else {
        let el = al_at(v, i);
        if ((depth == 0) && pairp(el) && al_eq(head(el), sym("unquote-splicing"))) {
            if (!(pairp(tail(el)) && tail(tail(el)).is_none())) {
                xae_raise("Malformed unquote-splicing: expects 1 argument")
            } else {
                let (sp, ng1) = xae_eval_nt(head(tail(el)), lenv, genv);
                xae_check_proper_list(sp, "unquote-splicing");
                xae_eval_qq_vec_loop(v, al_wrap((i + 1)), n, depth, lenv, ng1, append(reverse(sp), acc))
            }
        } else {
            let (ev, ng1) = xae_eval_qq(el, depth, lenv, genv);
            xae_eval_qq_vec_loop(v, al_wrap((i + 1)), n, depth, lenv, ng1, cons(ev, acc))
        }
    }
}

/// Evaluates quasiquote templates tracking nesting depth for nested `, ,, and ,@ forms and vector literals.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_qq(form: Val, depth: Val, lenv: Val, genv: Val) -> Val {
    if vecp(form) {
        xae_eval_qq_vec_loop(form, 0, form.len(), depth, lenv, genv, None)
    } else if (!pairp(form)) {
        (form, genv)
    } else {
        let hd = head(form);
        let tl = tail(form);
        if ((depth == 0) && al_eq(hd, sym("__xa_vec_lit"))) {
            let (els, ng) = xae_eval_qq(tl, 0, lenv, genv);
            xae_check_proper_list(els, "quasiquote vector");
            (apply(vec, els), ng)
        } else if al_eq(hd, sym("unquote")) {
            if (!(pairp(tl) && tail(tl).is_none())) {
                xae_raise("Malformed unquote: expects 1 argument")
            } else if (depth == 0) {
                xae_eval_nt(head(tl), lenv, genv)
            } else {
                let (v, ng) = xae_eval_qq(head(tl), al_wrap((depth - 1)), lenv, genv);
                (vec![sym("unquote"), v], ng)
            }
        } else if al_eq(hd, sym("unquote-splicing")) {
            if (!(pairp(tl) && tail(tl).is_none())) {
                xae_raise("Malformed unquote-splicing: expects 1 argument")
            } else if (depth == 0) {
                xae_raise("unquote-splicing (,@) only valid inside list quasiquote")
            } else {
                let (v, ng) = xae_eval_qq(head(tl), al_wrap((depth - 1)), lenv, genv);
                (vec![sym("unquote-splicing"), v], ng)
            }
        } else if al_eq(hd, sym("quasiquote")) {
            if (!(pairp(tl) && tail(tl).is_none())) {
                xae_raise("Malformed quasiquote: expects 1 argument")
            } else {
                let (v, ng) = xae_eval_qq(head(tl), al_wrap((depth + 1)), lenv, genv);
                (vec![sym("quasiquote"), v], ng)
            }
        } else if ((depth == 0) && pairp(hd) && al_eq(head(hd), sym("unquote-splicing"))) {
            if (!(pairp(tail(hd)) && tail(tail(hd)).is_none())) {
                xae_raise("Malformed unquote-splicing: expects 1 argument")
            } else {
                let (sp, ng1) = xae_eval_nt(head(tail(hd)), lenv, genv);
                xae_check_proper_list(sp, "unquote-splicing");
                let (rest, ng2) = xae_eval_qq(tl, 0, lenv, ng1);
                (append(sp, rest), ng2)
            }
        } else {
            let (a, ng1) = xae_eval_qq(hd, depth, lenv, genv);
            let (d, ng2) = xae_eval_qq(tl, depth, lenv, ng1);
            (cons(a, d), ng2)
        }
    }
}

/// Returns true iff a value is nil or a nil-terminated pair chain.
pub fn xae_proper_list_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xae_proper_list_p(tail(xs))
    } else {
        None
    }
}

/// Rejects special forms and reserved keywords as ->> thread-last step heads for compiler parity.
pub fn xae_thread_bad_head_p(hn: Val) -> Val {
    (
        (hn == "quote") ||
        (
            (hn == "quasiquote") ||
            (
                (hn == "unquote") ||
                (
                    (hn == "unquote-splicing") ||
                    (
                        (hn == "defmacro") ||
                        (
                            (hn == "__xa_vec_lit") ||
                            (
                                (hn == "if") ||
                                (
                                    (hn == "cond") ||
                                    (
                                        (hn == "case") ||
                                        (
                                            (hn == "match") ||
                                            (
                                                (hn == "recv-match") ||
                                                (
                                                    (hn == "let") ||
                                                    (
                                                        (hn == "let*") ||
                                                        (
                                                            (hn == "par-let") ||
                                                            (
                                                                (hn == "mv-let") ||
                                                                (
                                                                    (hn == "bind") ||
                                                                    (
                                                                        (hn == "lambda") ||
                                                                        (
                                                                            (hn == "progn") ||
                                                                            (
                                                                                (hn == "and") ||
                                                                                (
                                                                                    (hn == "or") ||
                                                                                    (
                                                                                        (hn == "def") ||
                                                                                        (
                                                                                            (hn == "defun") ||
                                                                                            (
                                                                                                (hn == "def-") ||
                                                                                                (
                                                                                                    (hn == "defun-local") ||
                                                                                                    (
                                                                                                        (hn == "struct") ||
                                                                                                        (
                                                                                                            (hn == "defstruct") ||
                                                                                                            (
                                                                                                                (hn == "data") ||
                                                                                                                (
                                                                                                                    (hn == "module") ||
                                                                                                                    (
                                                                                                                        (hn == "import") ||
                                                                                                                        (
                                                                                                                            (hn == "export") ||
                                                                                                                            (
                                                                                                                                (hn == "setq") ||
                                                                                                                                (
                                                                                                                                    (hn == "defvar") ||
                                                                                                                                    (
                                                                                                                                        (hn == "while") ||
                                                                                                                                        (
                                                                                                                                            (hn == "with-arena") ||
                                                                                                                                            (
                                                                                                                                                (hn == "catch-return") ||
                                                                                                                                                (
                                                                                                                                                    (hn == "return-val") ||
                                                                                                                                                    ((hn == "values") || ((hn == "future") || ((hn == "map") || (hn == "->>"))))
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

/// Validates that a single ->> pipeline step is a callable symbol or proper list with an allowed head.
pub fn xae_thread_validate_step(step: Val) -> Val {
    if symbolp(step) {
        if (step.is_none() || al_truthy(xae_thread_bad_head_p(string_downcase(step.to_string())))) {
            xae_raise(concat("Invalid ->> step: ", xae_format_sexp(step)))
        } else {
            true
        }
    } else if (pairp(step) && al_truthy(xae_proper_list_p(step))) {
        let shd = head(step);
        if (pairp(shd) ||
            (symbolp(shd) && (!al_truthy(xae_thread_bad_head_p(string_downcase(shd.to_string())))))) {
            true
        } else {
            xae_raise(concat("Invalid ->> step: ", xae_format_sexp(step)))
        }
    } else {
        xae_raise(concat("Invalid ->> step: ", xae_format_sexp(step)))
    }
}

/// Validates every step in a ->> pipeline before evaluating its seed expression.
pub fn xae_thread_validate_steps(steps: Val) -> Val {
    if steps.is_none() {
        true
    } else {
        xae_thread_validate_step(head(steps));
        xae_thread_validate_steps(tail(steps))
    }
}

/// Rewrites one ->> step by appending the quoted prior result as its final argument.
pub fn xae_thread_build_step(step: Val, val: Val) -> Val {
    let _chk = xae_thread_validate_step(step);
    let qval = vec![sym("quote"), val];
    if symbolp(step) {
        vec![step, qval]
    } else {
        append(step, vec![qval])
    }
}

/// Evaluates a ->> pipeline step-by-step with explicit unboxed depth `d`, preserving tail position on the final step.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_thread_steps_d(steps: Val, val: Val, lenv: Val, genv: Val, d: i64) -> Val {
    if tail(steps).is_none() {
        xae_eval_raw_d(xae_thread_build_step(head(steps), val), lenv, genv, d)
    } else {
        let (nv, ng1) = xae_eval_nt_d(xae_thread_build_step(head(steps), val), lenv, genv, d);
        xae_eval_thread_steps_d(tail(steps), nv, lenv, ng1, d)
    }
}

/// Evaluates a ->> pipeline step-by-step while preserving tail position for the final step.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_thread_steps(steps: Val, val: Val, lenv: Val, genv: Val) -> Val {
    xae_eval_thread_steps_d(steps, val, lenv, genv, xae_genv_depth(genv))
}

/// Core tail-position expression evaluator threading unboxed depth `d` without per-subexpression genv copies.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_raw_d(expr: Val, lenv: Val, genv: Val, d: i64) -> Val {
    if symbolp(expr) {
        (xae_env_lookup(expr, lenv, genv), genv)
    } else if (!pairp(expr)) {
        (expr, genv)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd) {
            xae_eval_special_d(hd, args, lenv, genv, d)
        } else {
            let (fn_, ng1) = xae_eval_nt_d(hd, lenv, genv, d);
            let (arg_vals, ng2) = xae_eval_args_d(args, lenv, ng1, d);
            xae_apply_tail_d(fn_, arg_vals, ng2, d)
        }
    }
}

/// Core tail-position expression evaluator returning raw values (including multi-value envelopes) and updated genv.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_raw(expr: Val, lenv: Val, genv: Val) -> Val {
    xae_eval_raw_d(expr, lenv, genv, xae_genv_depth(genv))
}

/// Evaluates a top-level progn body sequentially, dispatching nested top-level type declarations via xae-eval.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_top_progn(forms: Val, genv: Val, last: Val) -> Val {
    if forms.is_none() {
        (last, genv)
    } else {
        let (v, ng) = xae_eval(head(forms), genv);
        xae_eval_top_progn(tail(forms), ng, v)
    }
}

/// Top-level single-value expression evaluator in an empty lexical environment, dispatching top-level type aliases.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval(expr: Val, genv: Val) -> Val {
    if (pairp(expr) && symbolp(head(expr)) && al_eq(head(expr), sym("type"))) {
        xae_eval_type(tail(expr), genv)
    } else if (pairp(expr) &&
        symbolp(head(expr)) &&
        al_eq(head(expr), sym("progn")) &&
        al_truthy(xae_proper_list_p(expr))) {
        xae_eval_top_progn(tail(expr), genv, None)
    } else {
        xae_eval_nt(expr, None, genv)
    }
}

/// Wraps a generated builtin argument expression in the matching xae-expect-* runtime type guard.
pub fn xae_bmac_wrap_arg(expr: Val, kind: Val, bname: Val) -> Val {
    let __xar_case_k = kind;
    if __xar_case_k == sym("any") {
        expr
    } else if __xar_case_k == sym("str") {
        vec![sym("xae-expect-str"), expr, bname]
    } else if __xar_case_k == sym("int") {
        vec![sym("xae-expect-int"), expr, bname]
    } else if __xar_case_k == sym("idx") {
        vec![sym("xae-expect-idx"), expr, bname]
    } else if __xar_case_k == sym("vec") {
        vec![sym("xae-expect-vec"), expr, bname]
    } else if __xar_case_k == sym("map") {
        vec![sym("xae-expect-map"), expr, bname]
    } else if __xar_case_k == sym("pid") {
        vec![sym("xae-expect-pid"), expr, bname]
    } else if __xar_case_k == sym("slice") {
        vec![sym("xae-expect-slice"), expr, bname]
    } else if __xar_case_k == sym("f64") {
        vec![sym("xae-expect-f64"), expr, bname]
    } else if __xar_case_k == sym("f64num") {
        vec![sym("xae-expect-f64num"), expr, bname]
    } else if __xar_case_k == sym("f64num-f64") {
        vec![sym("f64"), vec![sym("xae-expect-f64num"), expr, bname]]
    } else if __xar_case_k == sym("f64vec") {
        vec![sym("xae-expect-f64vec"), expr, bname]
    } else if __xar_case_k == sym("i64vec") {
        vec![sym("xae-expect-i64vec"), expr, bname]
    } else if __xar_case_k == sym("f32vec") {
        vec![sym("xae-expect-f32vec"), expr, bname]
    } else if __xar_case_k == sym("i32vec") {
        vec![sym("xae-expect-i32vec"), expr, bname]
    } else if __xar_case_k == sym("u8vec") {
        vec![sym("xae-expect-u8vec"), expr, bname]
    } else if __xar_case_k == sym("i32") {
        vec![sym("xae-expect-i32"), expr, bname]
    } else if __xar_case_k == sym("u8") {
        vec![sym("xae-expect-u8"), expr, bname]
    } else if __xar_case_k == sym("pvec") {
        vec![sym("xae-expect-pvec"), expr, bname]
    } else {
        panic!("{}", concat("Unknown xae-def-b arg kind: ", kind.to_string()));
    }
}

/// Builds a 0-to-3-arg builtin handler def with arity checking, argument guards, and optional capability annotation.
pub fn xae_bmac_build(fname: Val, bname: Val, caps: Val, op: Val, kinds: Val, asym: Val, gsym: Val) -> Val {
    let body = (if kinds.is_none() { vec![vec![sym("xae-arity0"), asym, bname], vec![op]] } else { (if tail(kinds).is_none() { vec![vec![op, xae_bmac_wrap_arg(vec![sym("xae-arity1"), asym, bname], head(kinds), bname)]] } else { (if tail(tail(kinds)).is_none() { vec![
        vec![sym("xae-arity2"), asym, bname],
        vec![
            op,
            xae_bmac_wrap_arg(vec![sym("car"), asym], head(kinds), bname),
            xae_bmac_wrap_arg(vec![sym("cadr"), asym], head(tail(kinds)), bname)
        ]
    ] } else { (if tail(tail(tail(kinds))).is_none() { vec![
        vec![sym("xae-arity3"), asym, bname],
        vec![
            op,
            xae_bmac_wrap_arg(vec![sym("car"), asym], head(kinds), bname),
            xae_bmac_wrap_arg(vec![sym("cadr"), asym], head(tail(kinds)), bname),
            xae_bmac_wrap_arg(vec![sym("nth"), 2, asym], nth(2, kinds), bname)
        ]
    ] } else { panic!("{}", concat("Unsupported xae-def-b arity for ", bname)) }) }) }) });
    if caps.is_none() {
        cons(sym("def"), cons(fname, cons(vec![asym, gsym], body)))
    } else {
        cons(sym("def"), cons(fname, cons(vec![asym, gsym], cons(caps, body))))
    }
}

/// Defines a pure 0-to-3-arg builtin handler delegating to a native Alien primitive after arity/type checks.
// macro
pub fn xae_def_b(fname: Val, bname: Val, op: Val, kinds: Val) -> Val {
    xae_bmac_build(fname, bname, None, op, kinds, sym("a#"), sym("g#"))
}

/// Defines a capability-annotated 0-to-3-arg builtin handler delegating to a native Alien primitive.
// macro
pub fn xae_def_b_cap(fname: Val, bname: Val, caps: Val, op: Val, kinds: Val) -> Val {
    xae_bmac_build(fname, bname, caps, op, kinds, sym("a#"), sym("g#"))
}

/// Defines a 2-arg indexed-read builtin supporting negative indexing and caller-specific out-of-bounds errors.
// macro
pub fn xae_def_b_ref(fname: Val, bname: Val, ckind: Val, ikind: Val, len_fn: Val, ref_fn: Val) -> Val {
    let asym = sym("a#");
    let gsym = sym("g#");
    let c_expr = xae_bmac_wrap_arg(vec![sym("car"), asym], ckind, bname);
    let i_expr = xae_bmac_wrap_arg(vec![sym("cadr"), asym], ikind, bname);
    let is_pvec = (bname == "pvec-ref");
    let oob_expr = if al_truthy(is_pvec) {
        vec![sym("xae-raise-nonl"), "pvec-ref: index out of bounds"]
    } else {
        vec![sym("xae-raise"), "Index out of bounds"]
    };
    vec![sym("def"), fname, vec![asym, gsym], vec![sym("xae-arity2"), asym, bname], vec![sym("let*"), vec![vec![sym("v#"), c_expr], vec![sym("idx#"), i_expr], vec![sym("n#"), vec![len_fn, sym("v#")]], vec![sym("ridx#"), vec![sym("if"), vec![sym("<"), sym("idx#"), 0], vec![sym("+"), sym("idx#"), sym("n#")], sym("idx#")]]], vec![sym("if"), vec![sym("or"), vec![sym("<"), sym("ridx#"), 0], vec![sym(">="), sym("ridx#"), sym("n#")]], oob_expr, vec![ref_fn, sym("v#"), sym("ridx#")]]]]
}

/// Defines a 3-arg indexed-write builtin supporting negative indexing and caller-specific out-of-bounds errors.
// macro
pub fn xae_def_b_set(fname: Val, bname: Val, ckind: Val, vkind: Val, len_fn: Val, set_fn: Val) -> Val {
    let asym = sym("a#");
    let gsym = sym("g#");
    let c_expr = xae_bmac_wrap_arg(vec![sym("car"), asym], ckind, bname);
    let i_expr = vec![sym("xae-expect-int"), vec![sym("cadr"), asym], bname];
    let v_expr = xae_bmac_wrap_arg(vec![sym("nth"), 2, asym], vkind, bname);
    let is_pvec = (bname == "pvec-set");
    let oob_expr = if al_truthy(is_pvec) {
        vec![sym("xae-raise-nonl"), "pvec-set: index out of bounds"]
    } else {
        vec![sym("xae-raise"), "Index out of bounds"]
    };
    vec![sym("def"), fname, vec![asym, gsym], vec![sym("xae-arity3"), asym, bname], vec![sym("let*"), vec![vec![sym("v#"), c_expr], vec![sym("idx#"), i_expr], vec![sym("val#"), v_expr], vec![sym("n#"), vec![len_fn, sym("v#")]], vec![sym("ridx#"), vec![sym("if"), vec![sym("<"), sym("idx#"), 0], vec![sym("+"), sym("idx#"), sym("n#")], sym("idx#")]]], vec![sym("if"), vec![sym("or"), vec![sym("<"), sym("ridx#"), 0], vec![sym(">="), sym("ridx#"), sym("n#")]], oob_expr, vec![set_fn, sym("v#"), sym("ridx#"), sym("val#")]]]]
}

/// Defines a binary typed-vector builtin that checks equal vector lengths before delegating to the native op.
// macro
pub fn xae_def_b_veclen2(fname: Val, bname: Val, vkind: Val, len_fn: Val, op: Val) -> Val {
    let asym = sym("a#");
    let gsym = sym("g#");
    let a_expr = xae_bmac_wrap_arg(vec![sym("car"), asym], vkind, bname);
    let b_expr = xae_bmac_wrap_arg(vec![sym("cadr"), asym], vkind, bname);
    let mm = if ((bname == "f32-vec-add") || (bname == "i32-vec-add")) {
        concat(bname, " length mismatch")
    } else {
        "Index out of bounds"
    };
    vec![sym("def"), fname, vec![asym, gsym], vec![sym("xae-arity2"), asym, bname], vec![sym("let"), vec![vec![sym("x#"), a_expr], vec![sym("y#"), b_expr]], vec![sym("if"), vec![sym("not"), vec![sym("fx="), vec![len_fn, sym("x#")], vec![len_fn, sym("y#")]]], vec![sym("xae-raise"), mm], vec![op, sym("x#"), sym("y#")]]]]
}

/// Defines a fixed-width binary byte-buffer reader checking offset + width bounds against string length.
// macro
pub fn xae_def_b_bytes_at(fname: Val, bname: Val, width: Val, op: Val) -> Val {
    vec![sym("def"), fname, vec![sym("a#"), sym("g#")], vec![sym("xae-arity2"), sym("a#"), bname], vec![sym("let*"), vec![vec![sym("s#"), vec![sym("xae-expect-str"), vec![sym("car"), sym("a#")], bname]], vec![sym("off#"), vec![sym("cadr"), sym("a#")]], vec![sym("n#"), vec![sym("len"), sym("s#")]]], vec![sym("if"), vec![sym("or"), vec![sym("not"), vec![sym("and"), vec![sym("numberp"), sym("off#")], vec![sym("xae-fix61p"), sym("off#")]]], vec![sym("<"), sym("off#"), 0], vec![sym(">"), vec![sym("+"), sym("off#"), width], sym("n#")]], vec![sym("xae-raise"), "Index out of bounds"], vec![op, sym("s#"), sym("off#")]]]]
}

/// Implements nil-tolerant car matching compiled runtime semantics (nil -> nil, non-pair -> error).
pub fn xae_safe_car(x: Val, who: Val) -> Val {
    if x.is_none() {
        None
    } else if pairp(x) {
        head(x)
    } else {
        xae_raise("Expected pair")
    }
}

/// Implements nil-tolerant cdr matching compiled runtime semantics (nil -> nil, non-pair -> error).
pub fn xae_safe_cdr(x: Val, who: Val) -> Val {
    if x.is_none() {
        None
    } else if pairp(x) {
        tail(x)
    } else {
        xae_raise("Expected pair")
    }
}

/// Builtin handler for car with nil-tolerance and non-pair error parity.
pub fn xae_b_car(args: Val, genv: Val) -> Val {
    xae_safe_car(xae_arity1(args, "car"), "car")
}

/// Builtin handler for cdr with nil-tolerance and non-pair error parity.
pub fn xae_b_cdr(args: Val, genv: Val) -> Val {
    xae_safe_cdr(xae_arity1(args, "cdr"), "cdr")
}

/// Builtin handler for cadr composing nil-tolerant cdr then car.
pub fn xae_b_cadr(args: Val, genv: Val) -> Val {
    xae_safe_car(xae_safe_cdr(xae_arity1(args, "cadr"), "cadr"), "cadr")
}

/// Builtin handler for cddr composing two nil-tolerant cdr steps.
pub fn xae_b_cddr(args: Val, genv: Val) -> Val {
    xae_safe_cdr(xae_safe_cdr(xae_arity1(args, "cddr"), "cddr"), "cddr")
}

/// Builtin handler for caar composing two nil-tolerant car steps.
pub fn xae_b_caar(args: Val, genv: Val) -> Val {
    xae_safe_car(xae_safe_car(xae_arity1(args, "caar"), "caar"), "caar")
}

/// Builtin handler for cdar composing nil-tolerant car then cdr.
pub fn xae_b_cdar(args: Val, genv: Val) -> Val {
    xae_safe_cdr(xae_safe_car(xae_arity1(args, "cdar"), "cdar"), "cdar")
}

/// Builtin handler for list returning its evaluated argument list directly.
pub fn xae_b_list(args: Val, genv: Val) -> Val {
    args
}

/// Builtin handler for functionp that excludes interpreted futures from matching as functions.
pub fn xae_b_functionp(args: Val, genv: Val) -> Val {
    let v = xae_arity1(args, "functionp");
    (if al_truthy(functionp(v)) { (!al_truthy(xae_futurep(v))) } else { None })
}

/// Validates that all non-final arguments to append are proper lists.
pub fn xae_append_check_prefix(xs: Val) -> Val {
    if tail(xs).is_none() {
        true
    } else {
        xae_check_proper_list(head(xs), "append");
        xae_append_check_prefix(tail(xs))
    }
}

/// Checks prefix arguments for >1030-arg append calls with compiled-runtime type error parity.
pub fn xae_append_chk_long_rev(rxs: Val) -> Val {
    if rxs.is_none() {
        true
    } else {
        let a = head(rxs);
        if (a.is_none() || pairp(a)) {
            xae_append_chk_long_rev(tail(rxs))
        } else {
            xae_raise(concat("append expects lists, got ", xae_type_name(a)))
        }
    }
}

/// Builtin handler for append matching compiled non-list tolerance for <=1030 args and strict checks above.
pub fn xae_b_append(args: Val, genv: Val) -> Val {
    if args.is_none() {
        None
    } else if al_truthy(xae_len_gt_p(args, 1030)) {
        xae_append_chk_long_rev(tail(reverse(args)));
        apply(append, args)
    } else {
        apply(append, args)
    }
}

/// Walks a list up to index idx, tolerating non-list tails by returning nil for out-of-range positions.
pub fn xae_nth_walk(idx: Val, cur: Val) -> Val {
    if ((idx <= 0) || (!pairp(cur))) {
        if ((idx == 0) && pairp(cur)) {
            head(cur)
        } else {
            None
        }
    } else {
        xae_nth_walk((idx - 1), tail(cur))
    }
}

/// Builtin handler for nth rejecting BigInt indices and returning nil for negative or out-of-bounds indices.
pub fn xae_b_nth(args: Val, genv: Val) -> Val {
    xae_arity2(args, "nth");
    let idx = xae_expect_idx(head(args), "nth");
    let lst = head(tail(args));
    if (idx < 0) {
        None
    } else {
        xae_nth_walk(idx, lst)
    }
}

/// Builtin handler for polymorphic sequence indexing across vectors, strings (with negative index), and lists.
pub fn xae_b_elt(args: Val, genv: Val) -> Val {
    xae_arity2(args, "elt");
    let seq = head(args);
    let idx = xae_expect_idx(head(tail(args)), "elt");
    if vecp(seq) {
        xae_b_vec_ref(args, genv)
    } else if stringp(seq) {
        let n = seq.len();
        let ridx = (if (idx < 0) { (idx + n) } else { idx });
        if ((ridx < 0) || (ridx >= n)) {
            xae_raise("Index out of bounds")
        } else {
            string_ref(seq, ridx)
        }
    } else {
        if (idx < 0) {
            None
        } else {
            xae_nth_walk(idx, seq)
        }
    }
}

/// Validates that a value is an f64 float, raising a descriptive type error otherwise.
pub fn xae_expect_f64(v: Val, name: Val) -> Val {
    if f64p(v) {
        v
    } else {
        xae_raise(concat("expected an f64 value, got ", xae_type_name(v)))
    }
}

/// Accumulates variadic integer addition while type-checking each operand.
pub fn xae_add_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xae_add_loop(tail(xs), (acc + xae_expect_int(head(xs), "+")))
    }
}

/// Accumulates variadic f64 addition after binary float dispatch.
pub fn xae_f64_add_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xae_f64_add_loop(tail(xs), (acc + xae_expect_f64(head(xs), "+")))
    }
}

/// Builtin handler for + supporting 0-arg identity, arbitrary-precision ints, and 2+-arg f64 addition.
pub fn xae_b_add(args: Val, genv: Val) -> Val {
    if args.is_none() {
        0
    } else if tail(args).is_none() {
        xae_expect_int(head(args), "+")
    } else if (f64p(head(args)) && f64p(head(tail(args)))) {
        xae_f64_add_loop(tail(tail(args)), (head(args) + head(tail(args))))
    } else {
        xae_add_loop(args, 0)
    }
}

/// Accumulates variadic integer subtraction while type-checking each operand.
pub fn xae_sub_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xae_sub_loop(tail(xs), (acc - xae_expect_int(head(xs), "-")))
    }
}

/// Accumulates variadic f64 subtraction after binary float dispatch.
pub fn xae_f64_sub_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xae_f64_sub_loop(tail(xs), (acc - xae_expect_f64(head(xs), "-")))
    }
}

/// Builtin handler for - supporting unary integer negation and variadic integer or f64 subtraction.
pub fn xae_b_sub(args: Val, genv: Val) -> Val {
    if args.is_none() {
        xae_raise("Arity mismatch")
    } else {
        let a0 = head(args);
        if tail(args).is_none() {
            (0 - xae_expect_int(a0, "-"))
        } else if (f64p(a0) && f64p(head(tail(args)))) {
            xae_f64_sub_loop(tail(tail(args)), (a0 - head(tail(args))))
        } else {
            xae_sub_loop(tail(args), xae_expect_int(a0, "-"))
        }
    }
}

/// Accumulates variadic integer multiplication while type-checking each operand.
pub fn xae_mul_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xae_mul_loop(tail(xs), (acc * xae_expect_int(head(xs), "*")))
    }
}

/// Accumulates variadic f64 multiplication after binary float dispatch.
pub fn xae_f64_mul_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xae_f64_mul_loop(tail(xs), (acc * xae_expect_f64(head(xs), "*")))
    }
}

/// Builtin handler for * supporting 0-arg identity, arbitrary-precision ints, and 2+-arg f64 products.
pub fn xae_b_mul(args: Val, genv: Val) -> Val {
    if args.is_none() {
        1
    } else if tail(args).is_none() {
        xae_expect_int(head(args), "*")
    } else if (f64p(head(args)) && f64p(head(tail(args)))) {
        xae_f64_mul_loop(tail(tail(args)), (head(args) * head(tail(args))))
    } else {
        xae_mul_loop(args, 1)
    }
}

/// Builtin handler for / dispatching f64 division vs exact integer division with zero-divisor error.
pub fn xae_b_div(args: Val, genv: Val) -> Val {
    xae_arity2(args, "/");
    if (f64p(head(args)) && f64p(head(tail(args)))) {
        (head(args) / head(tail(args)))
    } else {
        let a = xae_expect_int(head(args), "/");
        let b = xae_expect_int(head(tail(args)), "/");
        if (b == 0) {
            xae_raise("Division by zero")
        } else {
            al_div(a, b)
        }
    }
}

/// Builtin handler for mod enforcing integer operands and raising Division by zero on 0 divisor.
pub fn xae_b_mod(args: Val, genv: Val) -> Val {
    xae_arity2(args, "mod");
    let a = xae_expect_int(head(args), "mod");
    let b = xae_expect_int(head(tail(args)), "mod");
    if (b == 0) {
        xae_raise("Division by zero")
    } else {
        al_mod(a, b)
    }
}

/// Builtin handler for < dispatching f64 comparison when both operands are f64, else integer comparison.
pub fn xae_b_lt(args: Val, genv: Val) -> Val {
    xae_arity2(args, "<");
    if (f64p(head(args)) && f64p(head(tail(args)))) {
        (head(args) < head(tail(args)))
    } else {
        (xae_expect_int(head(args), "<") < xae_expect_int(head(tail(args)), "<"))
    }
}

/// Builtin handler for > dispatching f64 comparison when both operands are f64, else integer comparison.
pub fn xae_b_gt(args: Val, genv: Val) -> Val {
    xae_arity2(args, ">");
    if (f64p(head(args)) && f64p(head(tail(args)))) {
        (head(args) > head(tail(args)))
    } else {
        (xae_expect_int(head(args), ">") > xae_expect_int(head(tail(args)), ">"))
    }
}

/// Builtin handler for = dispatching IEEE f64= when both operands are f64, else integer equality.
pub fn xae_b_num_eq(args: Val, genv: Val) -> Val {
    xae_arity2(args, "=");
    if (f64p(head(args)) && f64p(head(tail(args)))) {
        (head(args) == head(tail(args)))
    } else {
        (xae_expect_int(head(args), "=") == xae_expect_int(head(tail(args)), "="))
    }
}

/// Builtin handler for string-append using compiler-parity >1030-arg diagnostics and bytes-concat.
pub fn xae_b_string_append(args: Val, genv: Val) -> Val {
    if al_truthy(xae_len_gt_p(args, 1030)) {
        xae_check_str_list_long(args);
    } else {
        xae_check_str_list(args, "string-append");
    }
    bytes_concat(args)
}

/// Builtin handler for symbol-to-string mapping nil to "nil" and rejecting non-symbols with Runtime type error.
pub fn xae_b_symbol_to_string(args: Val, genv: Val) -> Val {
    let x = xae_arity1(args, "symbol-to-string");
    if x.is_none() {
        "nil"
    } else if symbolp(x) {
        x.to_string()
    } else {
        xae_raise("Runtime type error")
    }
}

/// Builtin handler for string-eq-at returning nil for negative or BigInt offsets instead of trapping.
pub fn xae_b_string_eq_at(args: Val, genv: Val) -> Val {
    xae_arity3(args, "string-eq-at");
    let s = xae_expect_str(head(args), "string-eq-at");
    let off = xae_expect_int(head(tail(args)), "string-eq-at");
    let pat = xae_expect_str(nth(2, args), "string-eq-at");
    if ((off < 0) || (!al_truthy(xae_fix61p(off)))) {
        None
    } else {
        string_eq_at(s, off, pat)
    }
}

/// Builtin handler for string-find rejecting BigInt start indices and clamping negative starts to 0.
pub fn xae_b_string_find(args: Val, genv: Val) -> Val {
    xae_arity3(args, "string-find");
    let s = xae_expect_str(head(args), "string-find");
    let pat = xae_expect_str(head(tail(args)), "string-find");
    let st = xae_expect_idx(nth(2, args), "string-find");
    let rst = (if (st < 0) { 0 } else { st });
    string_find(s, pat, rst)
}

/// Validates a proper list of strings for string-join and bytes-concat with compiler-parity errors.
pub fn xae_check_join_list(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if stringp(head(xs)) {
            xae_check_join_list(tail(xs))
        } else {
            xae_raise("Expected string")
        }
    } else {
        xae_raise("Expected pair")
    }
}

/// Builtin handler for string-join checking separator and string-list types before delegating natively.
pub fn xae_b_string_join(args: Val, genv: Val) -> Val {
    xae_arity2(args, "string-join");
    let xs = head(args);
    let sep = head(tail(args));
    if (!stringp(sep)) {
        xae_raise("Expected string")
    } else {
        xae_check_join_list(xs);
        string_join(xs, sep)
    }
}

/// Builtin handler for funcall enforcing >=1 argument and tail-applying the target callable.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_b_funcall(args: Val, genv: Val) -> Val {
    if args.is_none() {
        xae_raise_arity_min("funcall", 1, 0)
    } else {
        xae_apply_tail(head(args), tail(args), genv)
    }
}

/// Builtin handler for apply flattening prefix args with the final list under the 1030-arg limit.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_b_apply(args: Val, genv: Val) -> Val {
    if (args.is_none() || tail(args).is_none()) {
        xae_raise_arity_min("apply", 2, xae_proper_list_len_loop(args, 0))
    } else {
        xae_apply_tail(head(args), xae_flatten_apply_args(head(args), tail(args), None, 0), genv)
    }
}

/// Builtin handler for read-file verifying file existence via sys-stat before reading bytes.
// !caps: !fs-ro
pub fn xae_b_read_file(args: Val, genv: Val) -> Val {
    let p = xae_expect_str(xae_arity1(args, "read-file"), "read-file");
    if sys_stat(p).is_none() {
        xae_raise(concat("read-file failed: ", p))
    } else {
        read_file(p)
    }
}

/// Builtin handler for parse-lisp wrapping reader errors via xae-raise-nonl for compiled xa-try parity.
pub fn xae_b_parse_lisp(args: Val, genv: Val) -> Val {
    let src = xae_expect_str(xae_arity1(args, "parse-lisp"), "parse-lisp");
    let res = catch_return(|| cons(xae_ok_sentinel, xae_parse_lisp(src)));
    if (pairp(res) && al_eq(head(res), xae_ok_sentinel)) {
        tail(res)
    } else {
        xae_raise_nonl(xae_err_text(tail(res)))
    }
}

/// Builtin handler for pure try-parse-lisp returning #(ok forms) or #(err msg) without !try.
pub fn xae_b_try_parse_lisp(args: Val, genv: Val) -> Val {
    let src = xae_expect_str(xae_arity1(args, "try-parse-lisp"), "try-parse-lisp");
    let res = catch_return(|| cons(xae_ok_sentinel, xae_parse_lisp(src)));
    if (pairp(res) && al_eq(head(res), xae_ok_sentinel)) {
        vec![sym("ok"), tail(res)]
    } else {
        vec![sym("err"), xae_err_text(tail(res))]
    }
}

/// Private stdlib twin of `try-parse-lisp` (reserved by the compiler; lib/result.aln's parse-lisp-result calls it).
pub fn xae_b_xa_std_parse_lisp_try(args: Val, genv: Val) -> Val {
    xae_b_try_parse_lisp(args, genv)
}

/// Formats print/print-err/error arguments space-separated (strings unquoted) and tracks the last value.
pub fn xae_fmt_print_items(args: Val, acc: Val, last: Val) -> Val {
    if args.is_none() {
        cons(string_join(reverse(acc), " "), last)
    } else {
        let x = head(args);
        let s = (if stringp(x) { x } else { xae_format_sexp(x) });
        xae_fmt_print_items(tail(args), cons(s, acc), x)
    }
}

/// Builtin handler for print writing space-separated formatted args to stdout and returning the last value.
// !caps: !io
pub fn xae_b_print(args: Val, genv: Val) -> Val {
    let res = xae_fmt_print_items(args, None, None);
    print(head(res));
    tail(res)
}

/// Builtin handler for print-err writing space-separated formatted args to stderr and returning the last value.
// !caps: !io
pub fn xae_b_print_err(args: Val, genv: Val) -> Val {
    let res = xae_fmt_print_items(args, None, None);
    print_err(head(res));
    tail(res)
}

/// Builtin handler for user (error ...) raising a no-trailing-newline error matching compiled runtime output.
pub fn xae_b_error(args: Val, genv: Val) -> Val {
    let res = xae_fmt_print_items(args, None, None);
    xae_raise_nonl(head(res))
}

/// Builtin handler for vec constructing an immutable vector from arbitrary evaluated arguments.
pub fn xae_b_vec(args: Val, genv: Val) -> Val {
    apply(vec, args)
}

/// Builtin handler for bytes-concat validating a proper list of byte strings before concatenating.
pub fn xae_b_bytes_concat(args: Val, genv: Val) -> Val {
    let xs = xae_arity1(args, "bytes-concat");
    xae_check_join_list(xs);
    bytes_concat(xs)
}

/// Check byte offsets before inspecting the patch value, matching native type and bounds errors.
pub fn xae_b_bytes_patch_u32(args: Val, genv: Val) -> Val {
    xae_arity3(args, "bytes-patch-u32");
    let s = xae_expect_str(head(args), "bytes-patch-u32");
    let off = head(tail(args));
    if ((!(numberp(off) && al_truthy(xae_fix61p(off)))) || (off < 0) || ((off + 4) > s.len())) {
        xae_raise("Index out of bounds")
    } else {
        bytes_patch_u32(s, off, al_mod(xae_expect_int(nth(2, args), "bytes-patch-u32"), 4294967296))
    }
}

/// Builtin handler for fx- supporting both unary negation and binary 61-bit fixnum subtraction.
pub fn xae_b_fx_sub(args: Val, genv: Val) -> Val {
    if (pairp(args) && tail(args).is_none()) {
        al_wrap((-(xae_expect_idx(head(args), "fx-"))))
    } else if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
        al_wrap((xae_expect_idx(head(args), "fx-") - xae_expect_idx(head(tail(args)), "fx-")))
    } else {
        xae_raise("Arity mismatch")
    }
}

/// Builtin handler for fx/ enforcing 61-bit fixnum operands and raising Division by zero on 0 divisor.
pub fn xae_b_fx_div(args: Val, genv: Val) -> Val {
    xae_arity2(args, "fx/");
    let a = xae_expect_idx(head(args), "fx/");
    let b = xae_expect_idx(head(tail(args)), "fx/");
    if (b == 0) {
        xae_raise("Division by zero")
    } else {
        al_wrap(al_div(a, b))
    }
}

/// Builtin handler for fxmod enforcing 61-bit fixnum operands and raising Division by zero on 0 divisor.
pub fn xae_b_fx_mod(args: Val, genv: Val) -> Val {
    xae_arity2(args, "fxmod");
    let a = xae_expect_idx(head(args), "fxmod");
    let b = xae_expect_idx(head(tail(args)), "fxmod");
    if (b == 0) {
        xae_raise("Division by zero")
    } else {
        al_mod(a, b)
    }
}

/// Raises spawn's argument-list error with the improper tail's type, as both compiled runtimes report it (like apply).
pub fn xae_check_spawn_args(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if pairp(xs) {
        xae_check_spawn_args(tail(xs))
    } else {
        xae_raise(concat("spawn: expected proper list, got ", xae_type_name(xs)))
    }
}

/// Builtin handler for spawn snapshotting callable and genv to launch a real OS-thread actor running xae-actor-entry.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_b_spawn(args: Val, genv: Val) -> Val {
    xae_arity2(args, "spawn");
    let fn_ = head(args);
    let a_list = head(tail(args));
    if ((!al_truthy(functionp(fn_))) || al_truthy(xae_futurep(fn_))) {
        xae_raise("Not callable")
    } else {
        xae_check_spawn_args(a_list);
        xae_check_pure(a_list, "spawn");
        let fn_snap = xae_snap_fn(fn_);
        let genv_snap = xae_snap_genv(genv);
        spawn(xae_actor_entry, vec![fn_snap, a_list, genv_snap, self_()])
    }
}

/// Builtin handler for make-pid validating unsigned 32-bit node and local actor ids before constructing a pid.
// !caps: !net
pub fn xae_b_make_pid(args: Val, genv: Val) -> Val {
    xae_arity2(args, "make-pid");
    let nid = head(args);
    let lid = head(tail(args));
    if ((!numberp(nid)) ||
        (!numberp(lid)) ||
        (nid < 0) ||
        (lid < 0) ||
        (nid > 4294967295) ||
        (lid > 4294967295)) {
        xae_raise("make-pid expects node and local ids in 0..4294967295")
    } else {
        make_pid(nid, lid)
    }
}

/// Builtin handler for send enforcing pure payload immutability and connected-peer checks for remote nodes.
// !caps: !actors
pub fn xae_b_send(args: Val, genv: Val) -> Val {
    xae_arity2(args, "send");
    let pid = xae_expect_pid(head(args), "send");
    let msg = head(tail(args));
    xae_check_pure(msg, "send");
    if (!al_truthy(xae_genv_is_child(genv))) {
        let tnid = xae_pid_node_id(pid);
        let lnid = xae_pid_node_id(self_());
        if ((!(tnid == lnid)) && (!xae_genv_peers(genv).contains_key(tnid))) {
            xae_raise(concat("send: remote node ", tnid.to_string(), " is not connected"));
        }
    }
    send(pid, msg)
}

/// Builtin handler for recv pulling from the selective-receive stash or blocking on the actor mailbox.
// !caps: !actors
pub fn xae_b_recv(args: Val, genv: Val) -> Val {
    xae_arity0(args, "recv");
    xae_recv_loop(genv)
}

/// Builtin handler for recv-timeout rejecting BigInt timeouts and draining the stash before waiting.
// !caps: !actors
pub fn xae_b_recv_timeout(args: Val, genv: Val) -> Val {
    let ms = xae_expect_int(xae_arity1(args, "recv-timeout"), "recv-timeout");
    if al_truthy(xae_fix61p(ms)) {
        xae_recv_timeout_loop(ms, genv)
    } else {
        xae_raise("Expected integer")
    }
}

/// Security: the interpreter delegates to the host runtime's node-listen / node-connect, so it speaks the identical
/// authenticated transport: 127.0.0.1-only bind (opt-in ALIEN_NODE_BIND), mandatory env ALIEN_NODE_COOKIE (>= 16 bytes)
/// and the mutual HMAC-SHA256 challenge-response handshake (the cookie never crosses the wire) before any frame
/// (see src/xa_rt_actors.aln, rt_nsec_*); sha256 / hmac-sha256 are the same host builtins.
// !caps: !net
pub fn xae_b_node_listen(args: Val, genv: Val) -> Val {
    xae_arity2(args, "node-listen");
    let nid = xae_expect_int(head(args), "node-listen");
    let port = xae_expect_int(head(tail(args)), "node-listen");
    if ((nid < 0) || (port < 0) || (port > 65535)) {
        xae_raise("node-listen expects valid node-id and port 0..65535")
    } else {
        let r = node_listen(nid, port);
        (r, xae_genv_with_node(genv, nid))
    }
}

/// Builtin handler for node-connect validating peer id/port, opening authenticated TCP link, and recording peer in genv.
// !caps: !net
pub fn xae_b_node_connect(args: Val, genv: Val) -> Val {
    xae_arity3(args, "node-connect");
    let peer = xae_expect_int(head(args), "node-connect");
    let host = xae_expect_str(head(tail(args)), "node-connect");
    let port = xae_expect_int(nth(2, args), "node-connect");
    if ((peer < 0) || (port <= 0) || (port > 65535)) {
        xae_raise("node-connect expects valid peer-node-id and port 1..65535")
    } else {
        let r = node_connect(peer, host, port);
        (r, xae_genv_with_peers(genv, map_put(xae_genv_peers(genv), peer, true)))
    }
}

/// Checks whether an ASCII byte code is a valid leading identifier character (A-Z, a-z, _).
pub fn xae_mod_alpha_p(c: Val) -> Val {
    (((c >= 65) && (c <= 90)) || (((c >= 97) && (c <= 122)) || (c == 95)))
}

/// Checks whether an ASCII byte code is valid inside a module/alias segment (alphanumeric, _, -).
pub fn xae_mod_rest_p(c: Val) -> Val {
    al_or(xae_mod_alpha_p(c), || (((c >= 48) && (c <= 57)) || (c == 45)))
}

/// Scans remaining bytes of a module alias segment to ensure all match xae-mod-rest-p.
pub fn xae_mod_valid_seg_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if al_truthy(xae_mod_rest_p(al_at(s, i))) {
        xae_mod_valid_seg_loop(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Validates a single 1..64 char module alias identifier starting with an ASCII letter or underscore.
pub fn xae_mod_valid_seg_p(s: Val) -> Val {
    if stringp(s) {
        if (s.len() >= 1) {
            if (s.len() <= 64) {
                if al_truthy(xae_mod_alpha_p(al_at(s, 0))) {
                    xae_mod_valid_seg_loop(s, 1, s.len())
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

/// Validates dot-separated module path segments (at most 8 segments, each starting with alpha/_).
pub fn xae_mod_valid_name_loop(s: Val, i: Val, n: Val, dotstart: Val, seg_cnt: Val) -> Val {
    if (i >= n) {
        ((i > dotstart) && (seg_cnt <= 8))
    } else {
        let c = al_at(s, i);
        if (c == 46) {
            if ((i == dotstart) || (seg_cnt >= 8)) {
                None
            } else {
                xae_mod_valid_name_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), al_wrap((seg_cnt + 1)))
            }
        } else if (i == dotstart) {
            if al_truthy(xae_mod_alpha_p(c)) {
                xae_mod_valid_name_loop(s, al_wrap((i + 1)), n, dotstart, seg_cnt)
            } else {
                None
            }
        } else if al_truthy(xae_mod_rest_p(c)) {
            xae_mod_valid_name_loop(s, al_wrap((i + 1)), n, dotstart, seg_cnt)
        } else {
            None
        }
    }
}

/// Validates a dotted module name (1..64 bytes, 1..8 valid segments) for AOT module parity.
pub fn xae_mod_valid_name_p(s: Val) -> Val {
    if stringp(s) {
        if (s.len() >= 1) {
            (if (s.len() <= 64) { xae_mod_valid_name_loop(s, 0, s.len(), 0, 1) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Finds the byte index of the rightmost '/' in a string, or -1 if unqualified.
pub fn xae_mod_last_slash(s: String, i: i64, last: i64) -> i64 {
    if (i >= s.len()) {
        last
    } else {
        xae_mod_last_slash(s, al_wrap((i + 1)), (if (al_at(s, i) == 47) { i } else { last }))
    }
}

/// Fast-path check testing whether a top-level form list contains any module or import declarations.
pub fn xae_mod_has_forms_p(forms: Vec<Val>) -> bool {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "module") || (hn == "import")) {
                true
            } else {
                xae_mod_has_forms_p(tail(forms))
            }
        } else {
            xae_mod_has_forms_p(tail(forms))
        }
    }
}

/// Validates a module-local identifier symbol, rejecting any '/' character and returning lowercase text.
pub fn xae_mod_check_no_slash_sym(sym_2: Val, what: String) -> String {
    if (!symbolp(sym_2)) {
        xae_raise(concat("Module error: expected identifier for ", what))
    } else {
        let s = sym_2.to_string();
        if (string_find(s, "/", 0) >= 0) {
            xae_raise(concat("Module error: identifier cannot contain '/': ", s))
        } else {
            string_downcase(s)
        }
    }
}

/// Registers generated struct field accessors (S-f) and updaters (S-with-f) in a module's local def table, stopping at
/// an improper tail so the expanded struct's field validator reports it (as the compiler does).
pub fn xae_mod_add_struct_defs(nstr: String, fields: Val, defmap: XaeStrSet) -> XaeStrSet {
    if (!pairp(fields)) {
        defmap
    } else {
        let f0 = head(fields);
        let fsym = (if pairp(f0) { head(f0) } else { f0 });
        let fnm = string_downcase(fsym.to_string());
        let d1 = map_put(defmap, concat(nstr, "-", fnm), true);
        let d2 = map_put(d1, concat(nstr, "-with-", fnm), true);
        xae_mod_add_struct_defs(nstr, tail(fields), d2)
    }
}

/// Registers generated ADT variant field accessors (V-f) in a module's local def table, stopping at an improper tail
/// so the expanded `data` validator reports it (as the compiler does).
pub fn xae_mod_add_data_var_defs(vname: String, fspecs: Val, defmap: XaeStrSet) -> XaeStrSet {
    if (!pairp(fspecs)) {
        defmap
    } else {
        let f0 = head(fspecs);
        let fsym = (if pairp(f0) { head(f0) } else { f0 });
        let fnm = string_downcase(fsym.to_string());
        xae_mod_add_data_var_defs(vname, tail(fspecs), map_put(defmap, concat(vname, "-", fnm), true))
    }
}

/// Registers ADT variant constructors, predicates, accessors, and nullary/ctor tags for a module's data decl (an
/// improper variant list or field list is left to the expanded `data` validator, matching the compiler).
pub fn xae_mod_add_data_vars(tname: String, vars: Val, defmap: XaeStrSet, adtset: HashMap<String, Symbol>) -> (XaeStrSet, HashMap<String, Symbol>) {
    if (!pairp(vars)) {
        cons(defmap, adtset)
    } else {
        let v = head(vars);
        let vsym = (if symbolp(v) { v } else { (if pairp(v) { head(v) } else { None }) });
        let vn = xae_mod_check_no_slash_sym(vsym, concat("variant of ", tname));
        let fspecs = (if symbolp(v) { None } else { tail(v) });
        let d1 = map_put(map_put(defmap, vn, true), concat(vn, "-p"), true);
        let d2 = xae_mod_add_data_var_defs(vn, fspecs, d1);
        let a1 = map_put(adtset, vn, (if fspecs.is_none() { sym("nullary") } else { sym("ctor") }));
        xae_mod_add_data_vars(tname, tail(vars), d2, a1)
    }
}

/// Collects validated lowercase symbol names from an (export ...) form inside a module body.
pub fn xae_mod_add_exports_loop(syms: Vec<Val>, mname: String, exps: XaeStrList) -> XaeStrList {
    if syms.is_none() {
        exps
    } else {
        let nm = xae_mod_check_no_slash_sym(head(syms), concat("export in module ", mname));
        xae_mod_add_exports_loop(tail(syms), mname, cons(nm, exps))
    }
}

/// Module-pass heuristic distinguishing a typed struct field (f T) from an untyped field name list.
pub fn xae_mod_field_texpr_p(texpr: Val, tpset: XaeStrSet, typmap: XaeStrIntMap) -> bool {
    if al_truthy(xae_known_type_sym_p(texpr)) {
        true
    } else if al_truthy(xae_sym_bang_p(texpr)) {
        xae_check_bang_type(texpr);
        true
    } else if symbolp(texpr) {
        let low = string_downcase(texpr.to_string());
        ((string_find(low, "/", 0) >= 0) || (tpset.contains_key(low) || typmap.contains_key(low)))
    } else if (pairp(texpr) && (xae_proper_list_len_loop(texpr, 0) >= 0) && symbolp(head(texpr))) {
        true
    } else {
        None
    }
}

/// Normalizes parenthesized vs flat struct field lists during module definition scanning.
pub fn xae_mod_raw_struct_fields(r2: Val, tpset: Val, typmap: Val) -> Val {
    if r2.is_none() {
        None
    } else if (tail(r2).is_none() && (head(r2).is_none() || pairp(head(r2)))) {
        let f0 = head(r2);
        if f0.is_none() {
            None
        } else if (symbolp(head(f0)) &&
            pairp(tail(f0)) &&
            tail(tail(f0)).is_none() &&
            al_truthy(xae_mod_field_texpr_p(head(tail(f0)), tpset, typmap))) {
            vec![f0]
        } else {
            f0
        }
    } else {
        r2
    }
}

/// Counts elements of a type-parameter list when every element is a symbol, returning -1 otherwise.
pub fn xae_mod_sym_list_len(xs: Val, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else if (pairp(xs) && symbolp(head(xs)) && (!head(xs).is_none()) && (!(al_eq(head(xs), true)))) {
        xae_mod_sym_list_len(tail(xs), al_wrap((acc + 1)))
    } else {
        -1
    }
}

/// Non-throwing parser for a type header (`Name` or `(Name T ...)`) returning `(name . arity)` or nil.
pub fn xae_mod_try_type_hdr(hdr: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none()) && (!(al_eq(hdr, true)))) {
        cons(string_downcase(hdr.to_string()), 0)
    } else if (pairp(hdr) && symbolp(head(hdr)) && (!head(hdr).is_none()) && (!(al_eq(head(hdr), true)))) {
        let n = xae_mod_sym_list_len(tail(hdr), 0);
        if (n >= 0) {
            cons(string_downcase(head(hdr).to_string()), n)
        } else {
            None
        }
    } else {
        None
    }
}

/// Non-throwing prescan of declared struct/data/type arities in a module body for cross-module import hints.
pub fn xae_mod_prescan_types_safe(body: Val, acc: Val) -> Val {
    if body.is_none() {
        acc
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) {
                let hi = xae_mod_try_type_hdr(head(tail(f)));
                if hi.is_none() {
                    xae_mod_prescan_types_safe(tail(body), acc)
                } else {
                    xae_mod_prescan_types_safe(tail(body), map_put(acc, head(hi), tail(hi)))
                }
            } else {
                xae_mod_prescan_types_safe(tail(body), acc)
            }
        } else {
            xae_mod_prescan_types_safe(tail(body), acc)
        }
    }
}

/// Collects raw exported symbol names from one `(export ...)` clause without throwing on malformed items.
pub fn xae_mod_prescan_exp_syms(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else if (pairp(syms) && symbolp(head(syms))) {
        xae_mod_prescan_exp_syms(tail(syms), map_put(acc, string_downcase(head(syms).to_string()), true))
    } else if pairp(syms) {
        xae_mod_prescan_exp_syms(tail(syms), acc)
    } else {
        acc
    }
}

/// Walks a module body collecting all declared export names into a map set.
pub fn xae_mod_prescan_mod_exports(body: Val, acc: Val) -> Val {
    if body.is_none() {
        acc
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "export")) {
            xae_mod_prescan_mod_exports(tail(body), xae_mod_prescan_exp_syms(tail(f), acc))
        } else {
            xae_mod_prescan_mod_exports(tail(body), acc)
        }
    }
}

/// Restricts a module's prescanned type arity map to the type names listed in its `(export ...)` clauses.
pub fn xae_mod_filter_exp_types(ks: Val, typmap: Val, expset: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        if expset.contains_key(k) {
            xae_mod_filter_exp_types(tail(ks), typmap, expset, map_put(acc, k, typmap.get(k)))
        } else {
            xae_mod_filter_exp_types(tail(ks), typmap, expset, acc)
        }
    }
}

/// Pre-indexes every module's exported type names/arities so sibling `(import ...)` forms disambiguate 1-field structs.
pub fn xae_mod_prescan_mod_exptyps(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f)) &&
            symbolp(head(tail(f))) &&
            al_truthy(xae_proper_list_p(f))) {
            let mname = string_downcase(head(tail(f)).to_string());
            if (al_truthy(xae_mod_valid_name_p(mname)) && (!acc.contains_key(mname))) {
                let body = tail(tail(f));
                let typs = xae_mod_prescan_types_safe(body, HashMap::new());
                let exps = xae_mod_prescan_mod_exports(body, HashMap::new());
                let exptyps = xae_mod_filter_exp_types(map_keys(typs), typs, exps, HashMap::new());
                xae_mod_prescan_mod_exptyps(tail(forms), map_put(acc, mname, exptyps))
            } else {
                xae_mod_prescan_mod_exptyps(tail(forms), acc)
            }
        } else {
            xae_mod_prescan_mod_exptyps(tail(forms), acc)
        }
    }
}

/// Non-throwing option scan for `(import mod ...)` returning `#(has-as has-only onlyset)` for field-type hints.
pub fn xae_mod_scan_imp_opts(opts: Val, hasas: Val, hasonly: Val, onlyset: Val) -> Val {
    if (!pairp(opts)) {
        vec![hasas, hasonly, onlyset]
    } else {
        let kw = head(opts);
        if (!symbolp(kw)) {
            vec![true, None, HashMap::new()]
        } else {
            let ks = string_downcase(kw.to_string());
            if (ks == ":as") {
                if pairp(tail(opts)) {
                    xae_mod_scan_imp_opts(tail(tail(opts)), true, hasonly, onlyset)
                } else {
                    vec![true, None, HashMap::new()]
                }
            } else if (ks == ":only") {
                if (pairp(tail(opts)) && al_truthy(xae_proper_list_p(head(tail(opts))))) {
                    xae_mod_scan_imp_opts(tail(tail(opts)), hasas, true, xae_mod_prescan_exp_syms(head(tail(opts)), onlyset))
                } else {
                    vec![true, None, HashMap::new()]
                }
            } else {
                vec![true, None, HashMap::new()]
            }
        }
    }
}

/// Merges exported types from an unqualified imported module (filtered by `:only` if present) into `acc`.
pub fn xae_mod_put_imp_types(ks: Val, exptyps: Val, hasonly: Val, onlyset: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        if (al_truthy(hasonly) && (!onlyset.contains_key(k))) {
            xae_mod_put_imp_types(tail(ks), exptyps, hasonly, onlyset, acc)
        } else {
            xae_mod_put_imp_types(tail(ks), exptyps, hasonly, onlyset, map_put(acc, k, exptyps.get(k)))
        }
    }
}

/// Updates a module body's field-type map when an unqualified `(import mod ...)` brings exported types in scope.
pub fn xae_mod_scan_imp_types(impform: Val, mod_exptyps: Val, field_types: Val) -> Val {
    if (al_truthy(xae_proper_list_p(impform)) && pairp(tail(impform)) && symbolp(head(tail(impform)))) {
        let tname = string_downcase(head(tail(impform)).to_string());
        if (!mod_exptyps.contains_key(tname)) {
            field_types
        } else {
            let opts = xae_mod_scan_imp_opts(tail(tail(impform)), None, None, HashMap::new());
            let hasas = al_at(opts, 0);
            let hasonly = al_at(opts, 1);
            let onlyset = al_at(opts, 2);
            let exptyps = mod_exptyps.get(tname);
            if al_truthy(hasas) {
                field_types
            } else {
                xae_mod_put_imp_types(map_keys(exptyps), exptyps, hasonly, onlyset, field_types)
            }
        }
    } else {
        field_types
    }
}

/// Prescans type headers so forward declarations and outer types disambiguate one-field structs.
pub fn xae_mod_prescan_types(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        let hn = if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            string_downcase(head(f).to_string())
        } else {
            ""
        };
        if (hn == "type") {
            let hinfo = xae_parse_type_alias_hdr(head(tail(f)));
            xae_mod_prescan_types(tail(forms), map_put(acc, al_at(hinfo, 0), al_at(hinfo, 1)))
        } else if ((hn == "struct") || (hn == "defstruct") || (hn == "data")) {
            let hinfo = xae_parse_type_hdr(head(tail(f)), "Type error");
            xae_mod_prescan_types(tail(forms), map_put(acc, al_at(hinfo, 0), al_at(hinfo, 1)))
        } else {
            xae_mod_prescan_types(tail(forms), acc)
        }
    }
}

/// Scans a module body to collect exports, local definitions, type arities, and ADT constructors, rejecting nested modules/defvar.
pub fn xae_mod_scan_body(field_types: Val, mod_exptyps: Val, body: Val, mname: Val, exps: Val, defmap: Val, typmap: Val, adtset: Val) -> Val {
    if body.is_none() {
        vec![reverse(exps), defmap, typmap, adtset]
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "module") {
                xae_raise("Module error: nested modules are not allowed")
            } else if (hn == "import") {
                xae_mod_scan_body(xae_mod_scan_imp_types(f, mod_exptyps, field_types), mod_exptyps, tail(body), mname, exps, defmap, typmap, adtset)
            } else if (hn == "export") {
                if (xae_proper_list_len_loop(f, 0) < 0) {
                    xae_raise(concat("Module error: invalid export form in module ", mname))
                } else {
                    xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, xae_mod_add_exports_loop(tail(f), mname, exps), defmap, typmap, adtset)
                }
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                if (!pairp(tail(f))) {
                    xae_raise(concat("Module error: malformed definition in module ", mname))
                } else {
                    let hinfo = xae_parse_fn_hdr(head(tail(f)));
                    let nm = xae_mod_check_no_slash_sym(al_at(hinfo, 0), concat(hn, " in module ", mname));
                    xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, map_put(defmap, nm, true), typmap, adtset)
                }
            } else if (hn == "defmacro") {
                if (!pairp(tail(f))) {
                    xae_raise(concat("Module error: malformed definition in module ", mname))
                } else {
                    let nm = xae_mod_check_no_slash_sym(head(tail(f)), concat(hn, " in module ", mname));
                    xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, map_put(defmap, nm, true), typmap, adtset)
                }
            } else if (hn == "type") {
                if (!(xae_proper_list_len_loop(f, 0) == 3)) {
                    xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
                } else {
                    let hinfo = xae_parse_type_alias_hdr(head(tail(f)));
                    let aname = al_at(hinfo, 0);
                    let ntparams = al_at(hinfo, 1);
                    let _chk = if (string_find(aname, "/", 0) >= 0) {
                        xae_raise(concat("Module error: type alias name cannot contain '/': ", aname))
                    } else {
                        true
                    };
                    xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, map_put(defmap, aname, true), map_put(typmap, aname, ntparams), adtset)
                }
            } else if (hn == "defvar") {
                xae_raise("Pure error: Alien is strictly pure; defvar is not supported")
            } else if ((hn == "struct") || (hn == "defstruct")) {
                if (!pairp(tail(f))) {
                    xae_raise(concat("Module error: invalid struct in module ", mname))
                } else {
                    let hinfo = xae_parse_type_hdr(head(tail(f)), "Struct error");
                    let sname = al_at(hinfo, 0);
                    let ntparams = al_at(hinfo, 1);
                    let _chk = if (string_find(sname, "/", 0) >= 0) {
                        xae_raise(concat("Module error: struct name cannot contain '/': ", sname))
                    } else {
                        true
                    };
                    let _pchk = if al_truthy(xae_proper_list_p(f)) {
                        true
                    } else {
                        xae_raise("Struct error: malformed struct form")
                    };
                    let tpset = xae_tparam_set(al_at(hinfo, 2), HashMap::new());
                    let fields = xae_mod_raw_struct_fields(tail(tail(f)), tpset, map_merge(field_types, typmap));
                    let d0 = map_put(map_put(map_put(defmap, sname, true), concat("make-", sname), true), concat(sname, "-p"), true);
                    let d1 = xae_mod_add_struct_defs(sname, fields, d0);
                    xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, d1, map_put(typmap, sname, ntparams), adtset)
                }
            } else if (hn == "data") {
                if (!pairp(tail(f))) {
                    xae_raise(concat("Module error: invalid data type in module ", mname))
                } else {
                    let hinfo = xae_parse_type_hdr(head(tail(f)), "Data error");
                    let tname = al_at(hinfo, 0);
                    let ntparams = al_at(hinfo, 1);
                    let _chk = if (string_find(tname, "/", 0) >= 0) {
                        xae_raise(concat("Module error: data name cannot contain '/': ", tname))
                    } else {
                        true
                    };
                    let d0 = map_put(map_put(defmap, tname, true), concat(tname, "-p"), true);
                    let res = xae_mod_add_data_vars(tname, tail(tail(f)), d0, adtset);
                    xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, head(res), map_put(typmap, tname, ntparams), tail(res))
                }
            } else {
                xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, defmap, typmap, adtset)
            }
        } else {
            xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, defmap, typmap, adtset)
        }
    }
}

/// Verifies every symbol named in (export ...) is actually defined in the module and builds the export map.
pub fn xae_mod_verify_exports(exps: XaeStrList, defmap: XaeStrSet, mname: String, acc: XaeStrSet) -> XaeStrSet {
    if exps.is_none() {
        acc
    } else {
        let e = head(exps);
        if (!defmap.contains_key(e)) {
            xae_raise(concat("Module error: exported symbol ", e, " is not defined in module ", mname))
        } else {
            xae_mod_verify_exports(tail(exps), defmap, mname, map_put(acc, e, true))
        }
    }
}

/// Collects lowercase names of all defmacro definitions inside a module body for import conflict checks.
pub fn xae_mod_macro_names(body: Val, acc: XaeStrSet) -> XaeStrSet {
    if (!pairp(body)) {
        acc
    } else {
        let f = head(body);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "defmacro") &&
            pairp(tail(f)) &&
            symbolp(head(tail(f)))) {
            xae_mod_macro_names(tail(body), map_put(acc, string_downcase(head(tail(f)).to_string()), true))
        } else {
            xae_mod_macro_names(tail(body), acc)
        }
    }
}

/// First pass over a program indexing all modules and top-level definitions/types/ADTs before rewriting.
pub fn xae_mod_collect_loop(outer_types: Val, mod_exptyps: Val, forms: Val, modmap: Val, topdefs: Val, toptypes: Val, topadt: Val) -> Val {
    if forms.is_none() {
        vec![modmap, topdefs, toptypes, topadt]
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "module") {
                if ((xae_proper_list_len_loop(f, 0) < 0) || (!pairp(tail(f))) || (!symbolp(head(tail(f))))) {
                    xae_raise("Module error: expected (module name ...)")
                } else {
                    let mname = string_downcase(head(tail(f)).to_string());
                    if (!al_truthy(xae_mod_valid_name_p(mname))) {
                        xae_raise(concat("Module error: invalid module name ", head(tail(f)).to_string()))
                    } else if modmap.contains_key(mname) {
                        xae_raise(concat("Module error: duplicate module ", mname))
                    } else {
                        let local_types = xae_mod_prescan_types(tail(tail(f)), HashMap::new());
                        let sc = xae_mod_scan_body(outer_types, mod_exptyps, tail(tail(f)), mname, None, HashMap::new(), local_types, HashMap::new());
                        let expmap = xae_mod_verify_exports(al_at(sc, 0), al_at(sc, 1), mname, HashMap::new());
                        let mrec = vec![
                            expmap,
                            al_at(sc, 1),
                            al_at(sc, 2),
                            al_at(sc, 3),
                            xae_mod_macro_names(tail(tail(f)), HashMap::new())
                        ];
                        xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), map_put(modmap, mname, mrec), topdefs, toptypes, topadt)
                    }
                }
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                if pairp(tail(f)) {
                    let hinfo = xae_parse_fn_hdr(head(tail(f)));
                    let nm = xae_mod_check_no_slash_sym(al_at(hinfo, 0), hn);
                    xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, map_put(topdefs, nm, true), toptypes, topadt)
                } else {
                    xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, toptypes, topadt)
                }
            } else if (hn == "defmacro") {
                if pairp(tail(f)) {
                    let nm = xae_mod_check_no_slash_sym(head(tail(f)), hn);
                    xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, map_put(topdefs, nm, true), toptypes, topadt)
                } else {
                    xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, toptypes, topadt)
                }
            } else if (hn == "type") {
                if (!(xae_proper_list_len_loop(f, 0) == 3)) {
                    xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
                } else {
                    let hinfo = xae_parse_type_alias_hdr(head(tail(f)));
                    let aname = al_at(hinfo, 0);
                    let ntparams = al_at(hinfo, 1);
                    let _chk = if (string_find(aname, "/", 0) >= 0) {
                        xae_raise(concat("Module error: identifier cannot contain '/': ", aname))
                    } else {
                        true
                    };
                    xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, map_put(toptypes, aname, ntparams), topadt)
                }
            } else if (hn == "defvar") {
                xae_raise("Pure error: Alien is strictly pure; defvar is not supported")
            } else if ((hn == "struct") || (hn == "defstruct")) {
                if (!pairp(tail(f))) {
                    xae_raise("Struct error: invalid struct form")
                } else {
                    let hinfo = xae_parse_type_hdr(head(tail(f)), "Struct error");
                    let sname = al_at(hinfo, 0);
                    let ntparams = al_at(hinfo, 1);
                    let _chk = if (string_find(sname, "/", 0) >= 0) {
                        xae_raise(concat("Module error: identifier cannot contain '/': ", sname))
                    } else {
                        true
                    };
                    let _pchk = if al_truthy(xae_proper_list_p(f)) {
                        true
                    } else {
                        xae_raise("Struct error: malformed struct form")
                    };
                    xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, map_put(toptypes, sname, ntparams), topadt)
                }
            } else if (hn == "data") {
                if (!pairp(tail(f))) {
                    xae_raise("Data error: invalid data form")
                } else {
                    let hinfo = xae_parse_type_hdr(head(tail(f)), "Data error");
                    let tname = al_at(hinfo, 0);
                    let ntparams = al_at(hinfo, 1);
                    let _chk = if (string_find(tname, "/", 0) >= 0) {
                        xae_raise(concat("Module error: identifier cannot contain '/': ", tname))
                    } else {
                        true
                    };
                    let res = xae_mod_add_data_vars(tname, tail(tail(f)), topdefs, topadt);
                    xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, head(res), map_put(toptypes, tname, ntparams), tail(res))
                }
            } else {
                xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, toptypes, topadt)
            }
        } else {
            xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, toptypes, topadt)
        }
    }
}

/// Validates every symbol in an import's :only (...) list against the target module's exports.
pub fn xae_mod_parse_only_list(syms: Vec<Val>, tname: String, expmap: XaeStrSet, onlyset: XaeStrSet) -> XaeStrSet {
    if syms.is_none() {
        onlyset
    } else {
        let s = xae_mod_check_no_slash_sym(head(syms), concat(":only import of ", tname));
        if (!expmap.contains_key(s)) {
            xae_raise(concat("Module error: symbol ", s, " is not exported by module ", tname))
        } else {
            xae_mod_parse_only_list(tail(syms), tname, expmap, map_put(onlyset, s, true))
        }
    }
}

/// Parses optional :as alias and :only (...) modifiers on an (import ...) form, rejecting duplicates or unknown keys.
pub fn xae_mod_parse_imp_opts(opts: Val, tname: Val, expmap: Val, alias: Val, onlyset: Val, hasonly: Val) -> Val {
    if opts.is_none() {
        vec![alias, onlyset, hasonly]
    } else {
        let kw = head(opts);
        if (!symbolp(kw)) {
            xae_raise(concat("Module error: invalid import option in import of ", tname))
        } else {
            let ks = string_downcase(kw.to_string());
            if (ks == ":as") {
                if (!alias.is_none()) {
                    xae_raise(concat("Module error: duplicate :as option in import of ", tname))
                } else if ((!pairp(tail(opts))) || (!symbolp(head(tail(opts))))) {
                    xae_raise(concat("Module error: invalid :as option in import of ", tname))
                } else {
                    let al = string_downcase(head(tail(opts)).to_string());
                    if (!al_truthy(xae_mod_valid_seg_p(al))) {
                        xae_raise(concat("Module error: invalid import alias ", head(tail(opts)).to_string()))
                    } else {
                        xae_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, al, onlyset, hasonly)
                    }
                }
            } else if (ks == ":only") {
                if (al_truthy(hasonly) ||
                    (!pairp(tail(opts))) ||
                    (xae_proper_list_len_loop(head(tail(opts)), 0) < 0)) {
                    xae_raise(concat("Module error: invalid :only option in import of ", tname))
                } else {
                    let os = xae_mod_parse_only_list(head(tail(opts)), tname, expmap, HashMap::new());
                    xae_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, alias, os, true)
                }
            } else {
                xae_raise(concat("Module error: unknown import option ", ks))
            }
        }
    }
}

/// Binds unqualified imported names while rejecting conflicts with local defs, top-level defs, top-level macros, or other imports.
pub fn xae_mod_bind_unqual_keys(keys: XaeStrList, tname: String, curmod: Val, localdefs: XaeStrSet, unqual: HashMap<String, XaeStrPair>, macset: XaeStrSet) -> HashMap<String, XaeStrPair> {
    if keys.is_none() {
        unqual
    } else {
        let k = head(keys);
        if ((!curmod.is_none()) && localdefs.contains_key(k)) {
            xae_raise(concat("Module error: ambiguous import of ", k, " conflicts with local definition in ", curmod))
        } else {
            let prev = unqual.get(k);
            let nq = concat(tname, "/", k);
            if (curmod.is_none() && localdefs.contains_key(k)) {
                if macset.contains_key(k) {
                    xae_raise(concat("Module error: local definition of ", k, " conflicts with imported macro ", nq));
                } else {
                    xae_raise(concat("Module error: top-level definition of ", k, " conflicts with imported ", nq));
                }
            }
            if ((!prev.is_none()) && (!(tail(prev) == nq))) {
                xae_raise(concat("Module error: ambiguous unqualified import of ", k, " from ", head(prev), " and ", tname))
            } else {
                xae_mod_bind_unqual_keys(tail(keys), tname, curmod, localdefs, map_put(unqual, k, cons(tname, nq)), macset)
            }
        }
    }
}

/// Validates an (import ...) declaration against modmap and updates unqualified bindings and alias tables.
pub fn xae_mod_process_import(impform: Val, curmod: Val, localdefs: Val, unqual: Val, aliases: Val, modmap: Val) -> Val {
    if ((xae_proper_list_len_loop(impform, 0) < 0) ||
        (!pairp(tail(impform))) ||
        (!symbolp(head(tail(impform))))) {
        xae_raise("Module error: invalid import declaration")
    } else {
        let tname = string_downcase(head(tail(impform)).to_string());
        if (!al_truthy(xae_mod_valid_name_p(tname))) {
            xae_raise(concat("Module error: invalid module name ", head(tail(impform)).to_string()))
        } else if ((!curmod.is_none()) && (tname == curmod)) {
            xae_raise(concat("Module error: module cannot import itself: ", curmod))
        } else {
            let mrec = modmap.get(tname);
            if mrec.is_none() {
                xae_raise(concat("Module error: unknown module ", tname))
            } else {
                let expmap = al_at(mrec, 0);
                let opts = xae_mod_parse_imp_opts(tail(tail(impform)), tname, expmap, None, HashMap::new(), None);
                let alias = al_at(opts, 0);
                let onlyset = al_at(opts, 1);
                let hasonly = al_at(opts, 2);
                let allowed = (if al_truthy(hasonly) { onlyset } else { expmap });
                let qallowed = (if alias.is_none() { expmap } else { allowed });
                let apfx = (if alias.is_none() { tname } else { alias });
                let aprev = aliases.get(apfx);
                if ((!aprev.is_none()) && (!(al_at(aprev, 0) == tname))) {
                    xae_raise(concat("Module error: duplicate import alias ", apfx))
                } else {
                    let naliases = map_put(aliases, apfx, vec![tname, qallowed, expmap]);
                    if alias.is_none() {
                        let nunqual = xae_mod_bind_unqual_keys(map_keys(allowed), tname, curmod, localdefs, unqual, al_at(mrec, 4));
                        cons(nunqual, naliases)
                    } else {
                        cons(unqual, naliases)
                    }
                }
            }
        }
    }
}

/// Checks whether a symbol is both exported and declared as a struct/data type by a given module.
pub fn xae_mod_is_exported_type_p(tmod: String, nm: String, modmap: HashMap<String, Vec<Val>>) -> bool {
    let mrec = modmap.get(tmod);
    if mrec.is_none() {
        None
    } else {
        ((al_at(mrec, 0)).contains_key(nm) && (al_at(mrec, 2)).contains_key(nm))
    }
}

/// Checks whether an unqualified name resolves to a local or imported nullary ADT variant constructor.
pub fn xae_mod_is_adt_ctor_p(nm: Val, unqual: Val, env: Val) -> Val {
    let curmod = al_at(env, 0);
    let adtset = al_at(env, 3);
    let modmap = al_at(env, 6);
    if ((!curmod.is_none()) && al_eq(adtset.get(nm), sym("nullary"))) {
        true
    } else {
        let uhit = unqual.get(nm);
        if uhit.is_none() {
            None
        } else {
            let mrec = modmap.get(head(uhit));
            if mrec.is_none() {
                None
            } else {
                ((al_at(mrec, 0)).contains_key(nm) && al_eq((al_at(mrec, 3)).get(nm), sym("nullary")))
            }
        }
    }
}

/// Qualifies a free symbol reference using lexical shadowing, alias/module lookup, and export visibility rules.
pub fn xae_mod_rw_sym(s: Val, lex: Val, istype: Val, env: Val) -> Val {
    if (!symbolp(s)) {
        s
    } else {
        let nm = string_downcase(s.to_string());
        if ((nm == "/") || (nm == "fx/") || (nm == "f64/") || lex.contains_key(nm)) {
            s
        } else {
            let curmod = al_at(env, 0);
            let defmap = al_at(env, 1);
            let typmap = al_at(env, 2);
            let unqual = al_at(env, 4);
            let aliases = al_at(env, 5);
            let modmap = al_at(env, 6);
            let sl = xae_mod_last_slash(nm, 0, -1);
            if (sl >= 0) {
                let pfx = (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let mem = (&nm[al_wrap((sl + 1))..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if ((pfx.len() == 0) || (mem.len() == 0)) {
                    xae_raise(concat("Module error: invalid qualified symbol ", nm))
                } else {
                    let ahit = aliases.get(pfx);
                    if ahit.is_none() {
                        let mrec = modmap.get(pfx);
                        if mrec.is_none() {
                            xae_raise(concat("Module error: undefined alias ", pfx, " in ", nm))
                        } else if (!(al_at(mrec, 0)).contains_key(mem)) {
                            xae_raise(concat("Module error: symbol ", mem, " is not exported by module ", pfx))
                        } else {
                            xae_raise(concat("Module error: module ", pfx, " is not imported for ", nm))
                        }
                    } else {
                        let tm = al_at(ahit, 0);
                        if (!(al_at(ahit, 2)).contains_key(mem)) {
                            xae_raise(concat("Module error: symbol ", mem, " is not exported by module ", tm))
                        } else if (!(al_at(ahit, 1)).contains_key(mem)) {
                            xae_raise(concat("Module error: symbol ", mem, " is not imported from module ", tm))
                        } else {
                            string_to_symbol(concat(tm, "/", mem))
                        }
                    }
                }
            } else if al_truthy(istype) {
                if ((!curmod.is_none()) && typmap.contains_key(nm)) {
                    string_to_symbol(concat(curmod, "/", nm))
                } else {
                    let uhit = unqual.get(nm);
                    if ((!uhit.is_none()) && al_truthy(xae_mod_is_exported_type_p(head(uhit), nm, modmap))) {
                        string_to_symbol(tail(uhit))
                    } else {
                        s
                    }
                }
            } else if ((!curmod.is_none()) && defmap.contains_key(nm)) {
                string_to_symbol(concat(curmod, "/", nm))
            } else {
                let uhit = unqual.get(nm);
                if (!uhit.is_none()) {
                    string_to_symbol(tail(uhit))
                } else {
                    s
                }
            }
        }
    }
}

/// Reads the active function type-parameter set stored on slot 11 of a module rewrite env, or an empty map.
pub fn xae_mod_env_tpset(env: Vec<Val>) -> XaeStrSet {
    al_vec_get_or(env, 11, HashMap::new())
}

/// Returns a copy of a module rewrite env with its active function type-parameter set replaced on slot 11.
pub fn xae_mod_env_with_tpset(env: Vec<Val>, tpset: XaeStrSet) -> Vec<Val> {
    vec![
        al_at(env, 0),
        al_at(env, 1),
        al_at(env, 2),
        al_at(env, 3),
        al_at(env, 4),
        al_at(env, 5),
        al_at(env, 6),
        al_at(env, 7),
        al_at(env, 8),
        al_at(env, 9),
        al_at(env, 10),
        tpset
    ]
}

/// Qualifies user-defined struct/data/alias type names inside a type expression while leaving ! types and generics intact.
pub fn xae_mod_rw_type(texpr: Val, tpset: Val, env: Val) -> Val {
    if texpr.is_none() {
        None
    } else if symbolp(texpr) {
        let s = texpr.to_string();
        if ((s.len() > 0) && (al_at(s, 0) == 33)) {
            texpr
        } else {
            xae_mod_rw_sym(texpr, tpset, true, env)
        }
    } else if (pairp(texpr) && (xae_proper_list_len_loop(texpr, 0) >= 0)) {
        xae_mod_rw_type_list(texpr, tpset, env, None)
    } else {
        texpr
    }
}

/// Maps xae-mod-rw-type across argument type expressions inside a compound type form.
pub fn xae_mod_rw_type_list(xs: Val, tpset: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xae_mod_rw_type_list(tail(xs), tpset, env, cons(xae_mod_rw_type(head(xs), tpset, env), acc))
    }
}

/// Rewrites pattern constructor heads/nullary ADT variants to qualified names while collecting pattern-bound variables
/// (a bare top-level else clause head binds nothing; an else nested in a pattern is a variable, like the compiler).
pub fn xae_mod_pat_eval(pat: Val, headp: Val, env: Val, pvars: Val) -> Val {
    if (symbolp(pat) && (!pat.is_none()) && (string_downcase(pat.to_string()) == "else")) {
        cons(pat, pvars)
    } else {
        xae_mod_subpat_eval(pat, headp, env, pvars)
    }
}

/// Rewrites one (sub-)pattern for xae-mod-pat-eval, collecting every bound variable (else included).
pub fn xae_mod_subpat_eval(pat: Val, headp: Val, env: Val, pvars: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        cons(pat, pvars)
    } else if symbolp(pat) {
        let sn = string_downcase(pat.to_string());
        if ((sn == "_") || (sn == "nil") || (sn == "t")) {
            cons(pat, pvars)
        } else if al_truthy(headp) {
            cons(xae_mod_rw_sym(pat, HashMap::new(), None, env), pvars)
        } else if ((xae_mod_last_slash(sn, 0, -1) >= 0) ||
            al_truthy(xae_mod_is_adt_ctor_p(sn, al_at(env, 4), env))) {
            cons(xae_mod_rw_sym(pat, HashMap::new(), None, env), pvars)
        } else {
            cons(pat, map_put(pvars, sn, true))
        }
    } else if (!pairp(pat)) {
        cons(pat, pvars)
    } else {
        let hd = head(pat);
        if (!symbolp(hd)) {
            cons(pat, pvars)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                cons(pat, pvars)
            } else if (!al_truthy(xae_proper_list_p(tail(pat)))) {
                xae_raise((if (hn == "or") { "match: invalid or pattern" } else { "match: invalid pattern list" }))
            } else {
                let nhd = if ((hn == "cons") || (hn == "vec") || (hn == "list") || (hn == "or")) {
                    hd
                } else {
                    xae_mod_rw_sym(hd, HashMap::new(), None, env)
                };
                let res = xae_mod_pat_list(tail(pat), env, pvars, None);
                cons(cons(nhd, head(res)), tail(res))
            }
        }
    }
}

/// Rewrites a list of sub-patterns left-to-right, threading accumulated pattern variable bindings.
pub fn xae_mod_pat_list(xs: Val, env: Val, pvars: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(reverse(acc), pvars)
    } else {
        let r1 = xae_mod_subpat_eval(head(xs), None, env, pvars);
        xae_mod_pat_list(tail(xs), env, tail(r1), cons(head(r1), acc))
    }
}

/// Adds parameter or binding variable names (bare or typed pairs) into a lexical shadowing map.
pub fn xae_mod_add_syms_lex(xs: Vec<Val>, lex: XaeStrSet) -> XaeStrSet {
    if xs.is_none() {
        lex
    } else {
        let x = head(xs);
        let s = (if pairp(x) { head(x) } else { x });
        let nlex = (if symbolp(s) { map_put(lex, string_downcase(s.to_string()), true) } else { lex });
        xae_mod_add_syms_lex(tail(xs), nlex)
    }
}

/// Rewrites the optional type annotation on a let/let* binding LHS without renaming the bound variable.
pub fn xae_mod_rw_bnd_pair(b: Val, lex: Val, env: Val) -> Val {
    if pairp(b) {
        let lhs = head(b);
        if pairp(lhs) {
            vec![head(lhs), xae_mod_rw_type(head(tail(lhs)), xae_mod_env_tpset(env), env)]
        } else {
            lhs
        }
    } else {
        b
    }
}

/// Extracts the variable symbols from a reversed list of rewritten let binding pairs.
pub fn xae_mod_rw_bnd_names(rbnds: Val, acc: Val) -> Val {
    if rbnds.is_none() {
        reverse(acc)
    } else {
        let lhs = head(head(rbnds));
        let s = (if pairp(lhs) { head(lhs) } else { lhs });
        xae_mod_rw_bnd_names(tail(rbnds), cons(s, acc))
    }
}

/// Rewrites let/par-let/let* binding initializers and returns rewritten bindings plus the extended lexical map.
pub fn xae_mod_rw_let_bnds(bnds: Val, lex: Val, baselex: Val, isstar: Val, env: Val, acc: Val) -> Val {
    if bnds.is_none() {
        let rbnds = reverse(acc);
        cons(
            rbnds,
            if al_truthy(isstar) {
                lex
            } else {
                xae_mod_add_syms_lex(xae_mod_rw_bnd_names(rbnds, None), baselex)
            }
        )
    } else {
        let b = head(bnds);
        let nlhs = xae_mod_rw_bnd_pair(b, lex, env);
        let nrhs = xae_mod_rw_expr(head(tail(b)), lex, env);
        let vname = string_downcase((if pairp(nlhs) { head(nlhs) } else { nlhs }).to_string());
        let nlex = (if al_truthy(isstar) { map_put(lex, vname, true) } else { lex });
        xae_mod_rw_let_bnds(tail(bnds), nlex, baselex, isstar, env, cons(vec![nlhs, nrhs], acc))
    }
}

/// Rewrites test and body expressions across every clause of a cond form.
pub fn xae_mod_rw_cond_cls(cls: Val, lex: Val, env: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else {
        xae_mod_rw_cond_cls(tail(cls), lex, env, cons(xae_mod_rw_exprs(head(cls), lex, env), acc))
    }
}

/// Rewrites case clause bodies while leaving literal datum keys untouched.
pub fn xae_mod_rw_case_cls(cls: Val, lex: Val, env: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else {
        let cl = head(cls);
        xae_mod_rw_case_cls(tail(cls), lex, env, cons(cons(head(cl), xae_mod_rw_exprs(tail(cl), lex, env)), acc))
    }
}

/// Rewrites match and recv-match clauses (including :after timeouts) with per-arm pattern-bound lexical scopes.
pub fn xae_mod_rw_match_cls(cls: Val, isrecv: Val, lex: Val, env: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else {
        let cl = head(cls);
        if (al_truthy(isrecv) &&
            pairp(head(cl)) &&
            symbolp(head(head(cl))) &&
            (string_downcase(head(head(cl)).to_string()) == ":after")) {
            let a0 = head(cl);
            let nt = xae_mod_rw_expr(head(tail(a0)), lex, env);
            let nb = xae_mod_rw_exprs(tail(cl), lex, env);
            xae_mod_rw_match_cls(tail(cls), isrecv, lex, env, cons(cons(vec![sym(":after"), nt], nb), acc))
        } else {
            let pr = xae_mod_pat_eval(head(cl), None, env, lex);
            let npat = head(pr);
            let clex = tail(pr);
            let nb = xae_mod_rw_exprs(tail(cl), clex, env);
            xae_mod_rw_match_cls(tail(cls), isrecv, lex, env, cons(cons(npat, nb), acc))
        }
    }
}

/// Extends lexical scope with function parameter names and rewrites parameter type/refinement expressions.
pub fn xae_mod_rw_params(ps: Val, lex: Val, env: Val) -> Val {
    let nlex = xae_mod_add_syms_lex(ps, lex);
    cons(xae_mod_rw_params_loop(ps, nlex, env, None), nlex)
}

/// Rewrites parameter type annotations and optional refinement predicates for each parameter entry.
pub fn xae_mod_rw_params_loop(ps: Val, lex: Val, env: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        if pairp(p) {
            let nt = xae_mod_rw_type(head(tail(p)), xae_mod_env_tpset(env), env);
            if (pairp(tail(p)) && pairp(tail(tail(p)))) {
                let np = xae_mod_rw_expr(nth(2, p), lex, env);
                xae_mod_rw_params_loop(tail(ps), lex, env, cons(vec![head(p), nt, np], acc))
            } else {
                xae_mod_rw_params_loop(tail(ps), lex, env, cons(vec![head(p), nt], acc))
            }
        } else {
            xae_mod_rw_params_loop(tail(ps), lex, env, cons(p, acc))
        }
    }
}

/// ---- flow analysis: which quasiquote nodes / quoted symbols of a module's macros (and of the helper functions
/// whose result reaches a macro result) can become part of an expansion ----
/// fl is t when the value of the expression may reach the macro result (the default for anything the analysis does
/// not positively know to be consumed as data). The only constructs that stop the flow are listed in
/// xae-mfl-consume-p (comparisons, predicates, arithmetic, string builders), conditions of if/cond, case keys and
/// the key/probe arguments of lookups (assoc/member/map-get/get). acc collects the nodes (pairs) that are
/// templates and, as strings, the names of variables and functions that were seen in a flowing position (fv, the
/// set of those names from the previous pass, makes let-bound variables and helper results flow: fixpoint).
/// Identifies data-consuming primitives (comparisons, predicates, math, string builders) that halt template flow.
pub fn xae_mfl_consume_p(hn: Val) -> Val {
    (
        (hn == "equal") ||
        (
            (hn == "eq") ||
            (
                (hn == "null") ||
                (
                    (hn == "not") ||
                    (
                        (hn == "pairp") ||
                        (
                            (hn == "symbolp") ||
                            (
                                (hn == "numberp") ||
                                (
                                    (hn == "stringp") ||
                                    (
                                        (hn == "atom") ||
                                        (
                                            (hn == "length") ||
                                            (
                                                (hn == "len") ||
                                                (
                                                    (hn == "has") ||
                                                    (
                                                        (hn == "map-has") ||
                                                        (
                                                            (hn == "str") ||
                                                            (
                                                                (hn == "cat") ||
                                                                (
                                                                    (hn == "format-sexp") ||
                                                                    (
                                                                        (hn == "error") ||
                                                                        (
                                                                            (hn == "=") ||
                                                                            (
                                                                                (hn == "<") ||
                                                                                (
                                                                                    (hn == ">") ||
                                                                                    (
                                                                                        (hn == "<=") ||
                                                                                        (
                                                                                            (hn == ">=") ||
                                                                                            (
                                                                                                (hn == "+") ||
                                                                                                (
                                                                                                    (hn == "-") ||
                                                                                                    (
                                                                                                        (hn == "*") ||
                                                                                                        (
                                                                                                            (hn == "/") ||
                                                                                                            (
                                                                                                                (hn == "mod") ||
                                                                                                                (
                                                                                                                    (hn == "fx=") ||
                                                                                                                    (
                                                                                                                        (hn == "fx<") ||
                                                                                                                        ((hn == "fx>") || ((hn == "fx<=") || ((hn == "fx>=") || ((hn == "fx+") || (hn == "fx-")))))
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

/// results are (parts of) their arguments: the arguments flow when the call's value does
pub fn xae_mfl_derive_p(hn: Val) -> Val {
    (
        (hn == "car") ||
        (
            (hn == "cdr") ||
            (
                (hn == "cadr") ||
                (
                    (hn == "cddr") ||
                    (
                        (hn == "caar") ||
                        (
                            (hn == "nth") ||
                            (
                                (hn == "first") ||
                                ((hn == "second") || ((hn == "third") || ((hn == "rest") || (hn == "last"))))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Recognizes lookup primitives (assoc, member, map-get, get) whose quoted probe keys are data, not templates.
pub fn xae_mfl_lookup_p(hn: Val) -> Val {
    ((hn == "assoc") || ((hn == "member") || ((hn == "map-get") || (hn == "get"))))
}

/// Pointer-identity membership test used to recognize flow-tagged AST template nodes without structural equality.
pub fn xae_mfl_memq<A>(x: A, xs: Vec<A>) -> bool {
    if xs.is_none() {
        None
    } else if al_eq(x, head(xs)) {
        true
    } else {
        xae_mfl_memq(x, tail(xs))
    }
}

/// Checks whether a symbol's lowercase name is in the set of flowing variable/helper names.
pub fn xae_mfl_name_in_p(v: Val, fv: Val) -> Val {
    (symbolp(v) && ((!v.is_none()) && (!fv.get(string_downcase(v.to_string())).is_none())))
}

/// Checks whether any variable in a bind/mv-let target list is in the flowing-names set.
pub fn xae_mfl_names_in_p(vs: Val, fv: Val) -> Val {
    if pairp(vs).is_none() {
        None
    } else if al_truthy(xae_mfl_name_in_p(head(vs), fv)) {
        true
    } else {
        xae_mfl_names_in_p(tail(vs), fv)
    }
}

/// Recognizes (quote ...) AST nodes during macro template flow analysis.
pub fn xae_mfl_quote_form_p(x: Val) -> Val {
    (
        pairp(x) &&
        (symbolp(head(x)) && ((string_downcase(head(x).to_string()) == "quote") && pairp(tail(x))))
    )
}

/// Recognizes quoted def/defun/def-/defun-local/defmacro keywords so emitted definition names stay use-site local.
pub fn xae_mfl_definer_quote_p(x: Val) -> Val {
    if al_truthy(xae_mfl_quote_form_p(x)) {
        if symbolp(nth(1, x)) {
            {
                let s = string_downcase((nth(1, x)).to_string());
                (
                    (s == "def") ||
                    ((s == "defun") || ((s == "def-") || ((s == "defun-local") || (s == "defmacro"))))
                )
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Mutual-recursion helper dispatching sub-expression flow analysis to xae-mfl-expr.
pub fn xae_mfl_sub(e: Val, fl: Val, fv: Val, acc: Val) -> Val {
    xae_mfl_expr(e, fl, fv, acc)
}

/// Runs flow analysis across every expression in a list with a uniform flowing flag.
pub fn xae_mfl_list(xs: Val, fl: Val, fv: Val, acc: Val) -> Val {
    if pairp(xs) {
        xae_mfl_list(tail(xs), fl, fv, xae_mfl_sub(head(xs), fl, fv, acc))
    } else {
        acc
    }
}

/// lookup arguments: quoted probes are only compared, the other arguments (the table) flow with the call
/// a table that is itself computed (a call) and probed with a quoted key is data: its quoted keys must keep matching the
/// plain probe, so it is not a template and the helpers building it keep their run-time values
/// Recognizes non-quote call expressions when detecting computed lookup tables probed by quoted keys.
pub fn xae_mfl_call_form_p(x: Val) -> Val {
    (pairp(x) && (symbolp(head(x)) && (!al_truthy(xae_mfl_quote_form_p(x)))))
}

/// Checks whether any argument to a lookup call is a quoted probe literal.
pub fn xae_mfl_any_quote_p(xs: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if al_truthy(xae_mfl_quote_form_p(head(xs))) {
        true
    } else {
        xae_mfl_any_quote_p(tail(xs))
    }
}

/// Analyzes lookup arguments so quoted probes and computed tables probed by quoted keys do not flow as templates.
pub fn xae_mfl_lookup_args_in(xs: Val, fl: Val, qp: Val, fv: Val, acc: Val) -> Val {
    if pairp(xs) {
        xae_mfl_lookup_args_in(tail(xs), fl, qp, fv, xae_mfl_sub(head(xs), if al_truthy(fl) {
            (
                (!al_truthy(xae_mfl_quote_form_p(head(xs)))) &&
                (!(al_truthy(qp) && al_truthy(xae_mfl_call_form_p(head(xs)))))
            )
        } else {
            None
        }, fv, acc))
    } else {
        acc
    }
}

/// Entry wrapper analyzing assoc/member/map-get/get arguments for data-vs-template flow.
pub fn xae_mfl_lookup_args(xs: Val, fl: Val, fv: Val, acc: Val) -> Val {
    xae_mfl_lookup_args_in(xs, fl, xae_mfl_any_quote_p(xs), fv, acc)
}

/// (list 'def 'name ...) builds a definition: the quoted name belongs to the use site
pub fn xae_mfl_list_args(xs: Val, fv: Val, acc: Val) -> Val {
    if (pairp(xs) && al_truthy(xae_mfl_definer_quote_p(head(xs))) && pairp(tail(xs))) {
        xae_mfl_list(tail(tail(xs)), true, fv, xae_mfl_sub(nth(1, xs), (!(al_truthy(xae_mfl_quote_form_p(nth(1, xs))))), fv, acc))
    } else {
        xae_mfl_list(xs, true, fv, acc)
    }
}

/// Iterative quasiquote walker that propagates flow into depth-0 unquote holes except under quoted holes ',x.
pub fn xae_mfl_qq_loop(stk: Val, fl: Val, fv: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let top = head(stk);
        let q = head(top);
        let depth = tail(top);
        let rem = tail(stk);
        if pairp(q).is_none() {
            xae_mfl_qq_loop(rem, fl, fv, acc)
        } else {
            let hd = head(q);
            let tl = tail(q);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "unquote") ||
                    (string_downcase(hd.to_string()) == "unquote-splicing")) &&
                pairp(tl) &&
                tail(tl).is_none()) {
                if (depth == 0) {
                    xae_mfl_qq_loop(rem, fl, fv, xae_mfl_sub(head(tl), fl, fv, acc))
                } else {
                    xae_mfl_qq_loop(cons(cons(head(tl), (depth - 1)), rem), fl, fv, acc)
                }
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tl) &&
                tail(tl).is_none()) {
                xae_mfl_qq_loop(cons(cons(head(tl), (depth + 1)), rem), fl, fv, acc)
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quote") &&
                (depth == 0) &&
                pairp(tl) &&
                tail(tl).is_none() &&
                al_truthy(xae_mtp_hole_p(head(tl)))) {
                xae_mfl_qq_loop(rem, fl, fv, xae_mfl_sub(nth(1, head(tl)), None, fv, acc))
            } else {
                xae_mfl_qq_loop(cons(cons(hd, depth), cons(cons(tl, depth), rem)), fl, fv, acc)
            }
        }
    }
}

/// Analyzes cond clauses treating tests as non-flowing conditions and trailing bodies as flowing with the cond.
pub fn xae_mfl_clauses(cls: Val, fl: Val, fv: Val, acc: Val) -> Val {
    if pairp(cls).is_none() {
        acc
    } else {
        let cl = head(cls);
        xae_mfl_clauses(tail(cls), fl, fv, (if pairp(cl).is_none() { acc } else { (if pairp(tail(cl)).is_none() { xae_mfl_sub(head(cl), fl, fv, acc) } else { xae_mfl_list(tail(cl), fl, fv, xae_mfl_sub(head(cl), None, fv, acc)) }) }))
    }
}

/// Analyzes case/match/recv-match arm bodies while ignoring pattern/key heads.
pub fn xae_mfl_body_clauses(cls: Val, fl: Val, fv: Val, acc: Val) -> Val {
    if pairp(cls).is_none() {
        acc
    } else {
        let cl = head(cls);
        xae_mfl_body_clauses(tail(cls), fl, fv, (if pairp(cl) { xae_mfl_list(tail(cl), fl, fv, acc) } else { acc }))
    }
}

/// Propagates flow to a let binding's initializer only if the bound variable itself is in the flowing-names set.
pub fn xae_mfl_let_bnds(bnds: Val, fv: Val, acc: Val) -> Val {
    if pairp(bnds).is_none() {
        acc
    } else {
        let b = head(bnds);
        xae_mfl_let_bnds(tail(bnds), fv, if (pairp(b) && pairp(tail(b))) {
            xae_mfl_sub(nth(1, b), xae_mfl_name_in_p((if pairp(head(b)) { head(head(b)) } else { head(b) }), fv), fv, acc)
        } else {
            acc
        })
    }
}

/// Records flowing call nodes/callee names and routes argument flow according to consume/derive/lookup/list rules.
pub fn xae_mfl_call(e: Val, hd: Val, hn: Val, tl: Val, fl: Val, fv: Val, acc: Val) -> Val {
    let acc1 = (if (al_truthy(fl) && (!hd.is_none())) { cons(e, cons(hn, acc)) } else { acc });
    if al_truthy(xae_mfl_consume_p(hn)) {
        xae_mfl_list(tl, None, fv, acc1)
    } else if al_truthy(xae_mfl_derive_p(hn)) {
        xae_mfl_list(tl, fl, fv, acc1)
    } else if al_truthy(xae_mfl_lookup_p(hn)) {
        xae_mfl_lookup_args(tl, fl, fv, acc1)
    } else if ((hn == "map-get-or") || (hn == "get-or")) {
        if (pairp(tl) && pairp(tail(tl))) {
            let acc2 = xae_mfl_lookup_args(vec![head(tl), head(tail(tl))], fl, fv, acc1);
            xae_mfl_list(tail(tail(tl)), fl, fv, acc2)
        } else {
            xae_mfl_list(tl, fl, fv, acc1)
        }
    } else if (hn == "list") {
        xae_mfl_list_args(tl, fv, acc1)
    } else {
        xae_mfl_list(tl, true, fv, acc1)
    }
}

/// Core flow-analysis visitor collecting quasiquote/quoted-symbol template nodes and flowing variable/helper names.
pub fn xae_mfl_expr(e: Val, fl: Val, fv: Val, acc: Val) -> Val {
    if symbolp(e) {
        if (al_truthy(fl) && (!e.is_none())) {
            cons(string_downcase(e.to_string()), acc)
        } else {
            acc
        }
    } else if pairp(e).is_none() {
        acc
    } else {
        let hd = head(e);
        let tl = tail(e);
        if symbolp(hd).is_none() {
            xae_mfl_list(e, true, fv, acc)
        } else {
            let hn = string_downcase(hd.to_string());
            if (hn == "__xa_vec_lit") {
                acc
            } else if (hn == "quote") {
                if (al_truthy(fl) && pairp(tl) && symbolp(head(tl)) && (!head(tl).is_none())) {
                    cons(e, acc)
                } else {
                    acc
                }
            } else if (hn == "quasiquote") {
                if (pairp(tl) && tail(tl).is_none()) {
                    xae_mfl_qq_loop(vec![cons(head(tl), 0)], fl, fv, (if al_truthy(fl) { cons(e, acc) } else { acc }))
                } else {
                    acc
                }
            } else if (hn == "if") {
                if pairp(tl) {
                    xae_mfl_list(tail(tl), fl, fv, xae_mfl_sub(head(tl), None, fv, acc))
                } else {
                    acc
                }
            } else if (hn == "cond") {
                xae_mfl_clauses(tl, fl, fv, acc)
            } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
                if pairp(tl) {
                    xae_mfl_list(tail(tl), fl, fv, xae_mfl_let_bnds(head(tl), fv, acc))
                } else {
                    acc
                }
            } else if ((hn == "bind") || (hn == "mv-let")) {
                if (pairp(tl) && pairp(tail(tl))) {
                    xae_mfl_list(tail(tail(tl)), fl, fv, xae_mfl_sub(nth(1, tl), xae_mfl_names_in_p(head(tl), fv), fv, acc))
                } else {
                    acc
                }
            } else if (hn == "lambda") {
                if pairp(tl) {
                    xae_mfl_list(tail(tl), fl, fv, acc)
                } else {
                    acc
                }
            } else if (hn == "case") {
                if pairp(tl) {
                    xae_mfl_body_clauses(tail(tl), fl, fv, xae_mfl_sub(head(tl), None, fv, acc))
                } else {
                    acc
                }
            } else if (hn == "match") {
                if pairp(tl) {
                    xae_mfl_body_clauses(tail(tl), fl, fv, xae_mfl_sub(head(tl), true, fv, acc))
                } else {
                    acc
                }
            } else if (hn == "recv-match") {
                xae_mfl_body_clauses(tl, fl, fv, acc)
            } else if ((hn == "and") ||
                (hn == "or") ||
                (hn == "progn") ||
                (hn == "values") ||
                (hn == "catch-return") ||
                (hn == "return-val") ||
                (hn == "with-arena") ||
                (hn == "future") ||
                (hn == "->>")) {
                xae_mfl_list(tl, fl, fv, acc)
            } else {
                xae_mfl_call(e, hd, hn, tl, fl, fv, acc)
            }
        }
    }
}

/// Analyzes a function/macro body so only the final tail expression flows into its return value.
pub fn xae_mfl_body_loop(xs: Val, fv: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        acc
    } else if pairp(tail(xs)).is_none() {
        xae_mfl_sub(head(xs), true, fv, acc)
    } else {
        xae_mfl_body_loop(tail(xs), fv, xae_mfl_sub(head(xs), None, fv, acc))
    }
}

/// body forms of a (def name params [-> ret] [!caps] body...) form
pub fn xae_mfl_def_body(f: Val) -> Val {
    let after = tail(tail(tail(f)));
    let hasret = (pairp(after) && (symbolp(head(after)) && (string_downcase(head(after).to_string()) == "->")));
    let after1 = (if al_truthy(hasret) { tail(tail(after)) } else { after });
    let hascap = if pairp(after1) {
        if pairp(tail(after1)) {
            al_or(
                xae_sym_bang_p(head(after1)),
                || (if pairp(head(after1)) { xae_sym_bang_p(head(head(after1))) } else { None })
            )
        } else {
            None
        }
    } else {
        None
    };
    if al_truthy(hascap) {
        tail(after1)
    } else {
        after1
    }
}

/// the analysable functions of a module: (macro-p name body-forms); macros always return their body's value,
/// helper functions only when some flowing position names them (name in fv)
pub fn xae_mfl_specs(forms: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        xae_mfl_specs(tail(forms), if (pairp(f) && symbolp(head(f)) && pairp(tail(f)) && pairp(tail(tail(f)))) {
            {
                let hn = string_downcase(head(f).to_string());
                if ((hn == "defmacro") && symbolp(nth(1, f))) {
                    cons(vec![true, "", tail(tail(tail(f)))], acc)
                } else if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                    (!(xae_def_hdr_name(nth(1, f))).is_none())) {
                    cons(
                        vec![None, string_downcase((xae_def_hdr_name(nth(1, f))).to_string()), xae_mfl_def_body(f)],
                        acc
                    )
                } else {
                    acc
                }
            }
        } else {
            acc
        })
    }
}

/// Checks whether a module defines at least one defmacro so hygiene flow analysis can be skipped otherwise.
pub fn xae_mfl_has_macro_p(specs: Val) -> Val {
    if specs.is_none() {
        None
    } else if al_truthy(head(head(specs))) {
        true
    } else {
        xae_mfl_has_macro_p(tail(specs))
    }
}

/// Runs one flow-analysis pass over all module macros and any helper functions currently marked flowing.
pub fn xae_mfl_pass(specs: Val, fv: Val, acc: Val) -> Val {
    if specs.is_none() {
        acc
    } else {
        let sp = head(specs);
        xae_mfl_pass(tail(specs), fv, if (al_truthy(nth(0, sp)) || (!(fv.get(nth(1, sp))).is_none())) {
            xae_mfl_body_loop(nth(2, sp), fv, acc)
        } else {
            acc
        })
    }
}

/// Adds newly discovered flowing variable and helper names into the fixpoint set fv.
pub fn xae_mfl_grow(acc: Val, fv: Val) -> Val {
    if acc.is_none() {
        fv
    } else if (stringp(head(acc)) && fv.get(head(acc)).is_none()) {
        xae_mfl_grow(tail(acc), map_put(fv, head(acc), true))
    } else {
        xae_mfl_grow(tail(acc), fv)
    }
}

/// Filters collected flow-analysis entries down to the pair AST nodes representing hygienic templates.
pub fn xae_mfl_nodes(acc: Val, out: Val) -> Val {
    if acc.is_none() {
        out
    } else if pairp(head(acc)) {
        xae_mfl_nodes(tail(acc), cons(head(acc), out))
    } else {
        xae_mfl_nodes(tail(acc), out)
    }
}

/// Iterates flow-analysis passes until the flowing-names set reaches a fixpoint, returning (fv . template-nodes).
pub fn xae_mfl_fix(specs: Val, fv: Val) -> Val {
    let acc = xae_mfl_pass(specs, fv, None);
    let nf = xae_mfl_grow(acc, fv);
    if al_eq(nf, fv) {
        cons(fv, xae_mfl_nodes(acc, None))
    } else {
        xae_mfl_fix(specs, nf)
    }
}

/// (flowing-names . template-nodes) of a module body (list of forms)
pub fn xae_mfl_module(forms: Val) -> Val {
    let specs = xae_mfl_specs(forms, None);
    if al_truthy(xae_mfl_has_macro_p(specs)) {
        xae_mfl_fix(specs, HashMap::new())
    } else {
        cons(HashMap::new(), None)
    }
}

/// ---- scope-aware template walker ----
/// Recognizes unary (unquote ...) and (unquote-splicing ...) holes inside a quasiquote template.
pub fn xae_mtp_hole_p(x: Val) -> Val {
    if pairp(x) {
        if symbolp(head(x)) {
            if pairp(tail(x)) {
                if tail(tail(x)).is_none() {
                    {
                        let hn = string_downcase(head(x).to_string());
                        ((hn == "unquote") || (hn == "unquote-splicing"))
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

/// Rewrites the expression inside an unquote/unquote-splicing hole using the macro's own lexical scope.
pub fn xae_mtp_hole(x: Val, mlex: Val, env: Val) -> Val {
    vec![head(x), xae_mod_rw_expr(nth(1, x), mlex, env)]
}

/// template data / unsupported shapes: nothing is renamed, only unquote holes are processed
pub fn xae_mtp_opaque(f: Val, mlex: Val, env: Val) -> Val {
    xae_mod_rw_qq(f, 0, mlex, env)
}

/// Qualifies a free template symbol in the defining module, leaving unknown-prefix slash symbols untouched.
pub fn xae_mtp_sym(s: Val, sc: Val, env: Val) -> Val {
    let nm = string_downcase(s.to_string());
    let sl = xae_mod_last_slash(nm, 0, -1);
    if ((sl >= 0) &&
        ((sl <= 0) ||
            (al_at(env, 5)).get((&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)).is_none())) {
        s
    } else {
        xae_mod_rw_sym(s, sc, None, env)
    }
}

/// Records a template-introduced binder (skipping &rest and unquote holes) into the template lexical scope.
pub fn xae_mtp_bind(x: Val, sc: Val) -> Val {
    let s = (if (pairp(x) && xae_mtp_hole_p(x).is_none()) { head(x) } else { x });
    if (symbolp(s) && (!s.is_none()) && (!(string_downcase(s.to_string()) == "&rest"))) {
        map_put(sc, string_downcase(s.to_string()), true)
    } else {
        sc
    }
}

/// Reverses accumulated template elements onto a possibly dotted tail without losing improper-list shape.
pub fn xae_mtp_rev_onto(acc: Val, tail_2: Val) -> Val {
    if acc.is_none() {
        tail_2
    } else {
        xae_mtp_rev_onto(tail(acc), cons(head(acc), tail_2))
    }
}

/// Mutual-recursion helper dispatching template sub-form rewriting to xae-mtp-expr.
pub fn xae_mtp_sub(f: Val, sc: Val, mlex: Val, env: Val) -> Val {
    xae_mtp_expr(f, sc, mlex, env)
}

/// Rewrites a sequence of template expressions while preserving dotted tails and tail unquote holes.
pub fn xae_mtp_list_loop(xs: Val, sc: Val, mlex: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs).is_none() {
        xae_mtp_rev_onto(acc, xs)
    } else if al_truthy(xae_mtp_hole_p(xs)) {
        xae_mtp_rev_onto(acc, xae_mtp_hole(xs, mlex, env))
    } else {
        xae_mtp_list_loop(tail(xs), sc, mlex, env, cons(xae_mtp_sub(head(xs), sc, mlex, env), acc))
    }
}

/// Rewrites a list of template sub-expressions under the current template and macro lexical scopes.
pub fn xae_mtp_list(xs: Val, sc: Val, mlex: Val, env: Val) -> Val {
    xae_mtp_list_loop(xs, sc, mlex, env, None)
}

/// names a (proper) parameter / variable list binds; nil when the shape is not a plain list of symbols,
/// typed pairs (name type [default]) and unquote holes
pub fn xae_mtp_params_ok(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        None
    } else if al_truthy(xae_mtp_hole_p(ps)) {
        true
    } else {
        let p = head(ps);
        if (symbolp(p) ||
            al_truthy(xae_mtp_hole_p(p)) ||
            (pairp(p) &&
                symbolp(head(p)) &&
                pairp(tail(p)) &&
                al_truthy(xae_proper_list_p(p)) &&
                (xae_proper_list_len_loop(p, 0) <= 3))) {
            xae_mtp_params_ok(tail(ps))
        } else {
            None
        }
    }
}

/// Maps xae-mtp-rw-type across compound type arguments inside a hygienic macro template.
pub fn xae_mtp_rw_type_list(xs: Val, mlex: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xae_mtp_rw_type_list(tail(xs), mlex, env, cons(xae_mtp_rw_type(head(xs), mlex, env), acc))
    }
}

/// Rewrites a type expression inside a macro template, honoring unquote holes and active generic tparams.
pub fn xae_mtp_rw_type(texpr: Val, mlex: Val, env: Val) -> Val {
    if texpr.is_none() {
        None
    } else if al_truthy(xae_mtp_hole_p(texpr)) {
        xae_mtp_hole(texpr, mlex, env)
    } else if symbolp(texpr) {
        xae_mod_rw_type(texpr, xae_mod_env_tpset(env), env)
    } else if (pairp(texpr) && al_truthy(xae_proper_list_p(texpr))) {
        xae_mtp_rw_type_list(texpr, mlex, env, None)
    } else {
        xae_mtp_opaque(texpr, mlex, env)
    }
}

/// Checks that every type parameter entry in a template generic def header is a non-nil symbol or unquote hole.
pub fn xae_mtp_hdr_tps_ok(tps: Val) -> Val {
    if tps.is_none() {
        true
    } else if pairp(tps).is_none() {
        None
    } else if ((symbolp(head(tps)) && (!head(tps).is_none())) || al_truthy(xae_mtp_hole_p(head(tps)))) {
        xae_mtp_hdr_tps_ok(tail(tps))
    } else {
        None
    }
}

/// Checks whether a template def header is a valid plain name, unquote hole, or generic (name tp1 ...) list.
pub fn xae_mtp_hdr_ok(hdr: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none())) {
        true
    } else {
        al_or(
            xae_mtp_hole_p(hdr),
            || if pairp(hdr) {
                if al_truthy(xae_proper_list_p(hdr)) {
                    if pairp(tail(hdr)) {
                        if al_truthy((if (symbolp(head(hdr)) && (!head(hdr).is_none())) { true } else { xae_mtp_hole_p(head(hdr)) })) {
                            xae_mtp_hdr_tps_ok(tail(hdr))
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
        )
    }
}

/// Collects literal type-parameter names from a template generic def header into a tpset map.
pub fn xae_mtp_hdr_tpset(tps: Val, acc: XaeStrSet) -> XaeStrSet {
    if pairp(tps).is_none() {
        acc
    } else if (symbolp(head(tps)) && (!head(tps).is_none())) {
        xae_mtp_hdr_tpset(tail(tps), map_put(acc, string_downcase(head(tps).to_string()), true))
    } else {
        xae_mtp_hdr_tpset(tail(tps), acc)
    }
}

/// Rewrites unquote holes inside a generic template def header while leaving literal name and tparams intact.
pub fn xae_mtp_rw_hdr_list(xs: Val, mlex: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        xae_mtp_rw_hdr_list(tail(xs), mlex, env, cons((if al_truthy(xae_mtp_hole_p(x)) { xae_mtp_hole(x, mlex, env) } else { x }), acc))
    }
}

/// Rewrites a plain or generic template def header, processing only unquote holes.
pub fn xae_mtp_rw_hdr(hdr: Val, mlex: Val, env: Val) -> Val {
    if al_truthy(xae_mtp_hole_p(hdr)) {
        xae_mtp_hole(hdr, mlex, env)
    } else if pairp(hdr) {
        xae_mtp_rw_hdr_list(hdr, mlex, env, None)
    } else {
        hdr
    }
}

/// Rewrites a template def's -> return type or (T pred) refinement hygienically under the def's tpset and scope.
pub fn xae_mtp_rw_ret(rawret: Val, sc: Val, mlex: Val, env: Val) -> Val {
    if al_truthy(xae_mtp_hole_p(rawret)) {
        xae_mtp_hole(rawret, mlex, env)
    } else {
        let typs = xae_mod_all_types_map(env);
        let aliases = al_at(env, 5);
        let modmap = al_at(env, 6);
        let tpset = xae_mod_env_tpset(env);
        if (pairp(rawret) && (xae_proper_list_len_loop(rawret, 0) == 2)) {
            let t0 = head(rawret);
            let p0 = head(tail(rawret));
            let res_tp = tpset.contains_key("result");
            let has_res = (if (!al_truthy(res_tp)) { xae_ret_mentions_result_p(p0) } else { None });
            if al_truthy(xae_mtp_hole_p(p0)) {
                xae_mtp_rw_type(rawret, mlex, env)
            } else if ((!al_truthy(res_tp)) && al_eq(p0, sym("result"))) {
                vec![xae_mtp_rw_type(t0, mlex, env), xae_mtp_sub(p0, sc, mlex, env)]
            } else if (!pairp(p0)) {
                xae_mtp_rw_type(rawret, mlex, env)
            } else if (symbolp(t0) && (!t0.is_none())) {
                let ts = string_downcase(t0.to_string());
                if ((ts == "values") || (ts == "fn") || (ts == "function") || (ts == "struct")) {
                    xae_mtp_rw_type(rawret, mlex, env)
                } else if ((ts == "list") ||
                    (ts == "vec") ||
                    (ts == "pvec") ||
                    (ts == "!vec") ||
                    (ts == "map") ||
                    (ts == "!map") ||
                    (ts == "pair")) {
                    if (al_truthy(has_res) || al_truthy(xae_ret_pred_head_p(p0))) {
                        vec![xae_mtp_rw_type(t0, mlex, env), xae_mtp_sub(p0, sc, mlex, env)]
                    } else {
                        xae_mtp_rw_type(rawret, mlex, env)
                    }
                } else {
                    let ar = xae_mod_lookup_type_arity(ts, typs, aliases, modmap);
                    if ((!ar.is_none()) && (ar > 0)) {
                        if ((ar == 1) &&
                            (!al_truthy(has_res)) &&
                            al_truthy(xae_mod_type_expr_p(p0, typs, aliases, modmap, tpset))) {
                            xae_mtp_rw_type(rawret, mlex, env)
                        } else if al_truthy(has_res) {
                            vec![xae_mtp_rw_type(t0, mlex, env), xae_mtp_sub(p0, sc, mlex, env)]
                        } else {
                            xae_mtp_rw_type(rawret, mlex, env)
                        }
                    } else if al_truthy(xae_mod_type_expr_p(rawret, typs, aliases, modmap, tpset)) {
                        xae_mtp_rw_type(rawret, mlex, env)
                    } else {
                        vec![xae_mtp_rw_type(t0, mlex, env), xae_mtp_sub(p0, sc, mlex, env)]
                    }
                }
            } else {
                vec![xae_mtp_rw_type(t0, mlex, env), xae_mtp_sub(p0, sc, mlex, env)]
            }
        } else {
            xae_mtp_rw_type(rawret, mlex, env)
        }
    }
}

/// Collects literal parameter names before rewriting refinements, leaving unquote holes opaque.
pub fn xae_mtp_params_scope(ps: Val, sc: Val) -> Val {
    if (pairp(ps).is_none() || al_truthy(xae_mtp_hole_p(ps))) {
        sc
    } else {
        xae_mtp_params_scope(tail(ps), xae_mtp_bind(head(ps), sc))
    }
}

/// Rewrites template parameter types, in-scope refinements, and unquote holes.
pub fn xae_mtp_params_loop(ps: Val, sc: Val, mlex: Val, env: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if pairp(ps).is_none() {
        xae_mtp_rev_onto(acc, ps)
    } else if al_truthy(xae_mtp_hole_p(ps)) {
        xae_mtp_rev_onto(acc, xae_mtp_hole(ps, mlex, env))
    } else {
        let p = head(ps);
        xae_mtp_params_loop(tail(ps), sc, mlex, env, cons(
            (if al_truthy(xae_mtp_hole_p(p)) { xae_mtp_hole(p, mlex, env) } else { (if pairp(p) { if pairp(tail(tail(p))) {
                vec![head(p), xae_mtp_rw_type(nth(1, p), mlex, env), xae_mtp_sub(nth(2, p), sc, mlex, env)]
            } else {
                vec![head(p), xae_mtp_rw_type(nth(1, p), mlex, env)]
            } } else { p }) }),
            acc
        ))
    }
}

/// Returns rewritten template parameters and their scope for the surrounding body and contracts.
pub fn xae_mtp_params(ps: Val, sc: Val, mlex: Val, env: Val) -> Val {
    let psc = xae_mtp_params_scope(ps, sc);
    cons(xae_mtp_params_loop(ps, psc, mlex, env, None), psc)
}

/// Scope-aware template rewriter for (lambda params body...), falling back to opaque on non-standard shapes.
pub fn xae_mtp_lambda(f: Val, sc: Val, mlex: Val, env: Val) -> Val {
    if (pairp(tail(f)) && al_truthy(xae_mtp_params_ok(nth(1, f)))) {
        let pr = xae_mtp_params(nth(1, f), sc, mlex, env);
        cons(head(f), cons(head(pr), xae_mtp_list(tail(tail(f)), tail(pr), mlex, env)))
    } else {
        xae_mtp_opaque(f, mlex, env)
    }
}

/// Rewrites leading requires/ensures/decreases clauses of a template def body, scoping result only inside ensures.
pub fn xae_mtp_contracts_body(xs: Val, sc: Val, mlex: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs).is_none() {
        xae_mtp_rev_onto(acc, xs)
    } else if al_truthy(xae_mtp_hole_p(xs)) {
        xae_mtp_rev_onto(acc, xae_mtp_hole(xs, mlex, env))
    } else {
        let f = head(xs);
        if al_truthy(xae_mtp_hole_p(f)) {
            xae_mtp_contracts_body(tail(xs), sc, mlex, env, cons(xae_mtp_hole(f, mlex, env), acc))
        } else if ((!tail(xs).is_none()) && pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "ensures") {
                xae_mtp_contracts_body(tail(xs), sc, mlex, env, cons(cons(head(f), xae_mtp_list(tail(f), map_put(sc, "result", true), mlex, env)), acc))
            } else if ((hn == "requires") || (hn == "decreases")) {
                xae_mtp_contracts_body(tail(xs), sc, mlex, env, cons(cons(head(f), xae_mtp_list(tail(f), sc, mlex, env)), acc))
            } else {
                xae_mtp_list_loop(xs, sc, mlex, env, acc)
            }
        } else {
            xae_mtp_list_loop(xs, sc, mlex, env, acc)
        }
    }
}

/// (def name|(name tp1 ...) params [-> ret] [!caps] body...) emitted by a template: name/tparams belong to use site; params scope contracts/body (`result` only in return refinements and `ensures`).
pub fn xae_mtp_def(f: Val, sc: Val, mlex: Val, env: Val) -> Val {
    let hdr = (if pairp(tail(f)) { nth(1, f) } else { None });
    let after = (if (pairp(tail(f)) && pairp(tail(tail(f)))) { tail(tail(tail(f))) } else { None });
    let isdm = (string_downcase(head(f).to_string()) == "defmacro");
    if (pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        al_truthy(xae_mtp_hdr_ok(hdr)) &&
        (symbolp(hdr) || al_truthy(xae_mtp_hole_p(hdr)) || (!al_truthy(isdm))) &&
        al_truthy(xae_mtp_params_ok(nth(2, f)))) {
        let hasret = (
            (!al_truthy(isdm)) &&
            (pairp(after) && (symbolp(head(after)) && (string_downcase(head(after).to_string()) == "->")))
        );
        let retok = ((!al_truthy(hasret)) || (pairp(tail(after)) && pairp(tail(tail(after)))));
        if (!al_truthy(retok)) {
            xae_mtp_opaque(f, mlex, env)
        } else {
            let tpset = if (pairp(hdr) && (!al_truthy(xae_mtp_hole_p(hdr)))) {
                xae_mtp_hdr_tpset(tail(hdr), HashMap::new())
            } else {
                HashMap::new()
            };
            let env1 = xae_mod_env_with_tpset(env, tpset);
            let pr = xae_mtp_params(nth(2, f), sc, mlex, env1);
            let bsc = tail(pr);
            let nhdr = xae_mtp_rw_hdr(hdr, mlex, env);
            let nret = if al_truthy(hasret) {
                xae_mtp_rw_ret(head(tail(after)), map_put(bsc, "result", true), mlex, env1)
            } else {
                None
            };
            let after1 = (if al_truthy(hasret) { tail(tail(after)) } else { after });
            let hascap = if (!al_truthy(isdm)) {
                if pairp(after1) {
                    if pairp(tail(after1)) {
                        al_or(
                            xae_sym_bang_p(head(after1)),
                            || (if pairp(head(after1)) { xae_sym_bang_p(head(head(after1))) } else { None })
                        )
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            };
            let rem = (if al_truthy(hascap) { tail(after1) } else { after1 });
            let nbody = if al_truthy(isdm) {
                xae_mtp_list(rem, bsc, mlex, env1)
            } else {
                xae_mtp_contracts_body(rem, bsc, mlex, env1, None)
            };
            let wcap = (if al_truthy(hascap) { cons(head(after1), nbody) } else { nbody });
            let nrest = (if al_truthy(hasret) { cons(head(after), cons(nret, wcap)) } else { wcap });
            cons(head(f), cons(nhdr, cons(head(pr), nrest)))
        }
    } else {
        xae_mtp_opaque(f, mlex, env)
    }
}

/// Validates that a template let/let* binding list has standard symbol, hole, or (lhs init) entries.
pub fn xae_mtp_bnds_ok(bnds: Val) -> Val {
    if bnds.is_none() {
        true
    } else if pairp(bnds).is_none() {
        None
    } else {
        let b = head(bnds);
        if ((symbolp(b) && (!b.is_none())) ||
            al_truthy(xae_mtp_hole_p(b)) ||
            (pairp(b) &&
                al_truthy(xae_proper_list_p(b)) &&
                pairp(tail(b)) &&
                tail(tail(b)).is_none() &&
                (symbolp(head(b)) ||
                    al_truthy(xae_mtp_hole_p(head(b))) ||
                    (pairp(head(b)) &&
                        symbolp(head(head(b))) &&
                        pairp(tail(head(b))) &&
                        tail(tail(head(b))).is_none())))) {
            xae_mtp_bnds_ok(tail(bnds))
        } else {
            None
        }
    }
}

/// rewrite the inits of a let-style binding list; returns (rewritten-bindings . scope-for-body)
pub fn xae_mtp_bnds_loop(bnds: Val, sc: Val, isstar: Val, nsc: Val, mlex: Val, env: Val, acc: Val) -> Val {
    if pairp(bnds).is_none() {
        cons(reverse(acc), nsc)
    } else {
        let b = head(bnds);
        if al_truthy(xae_mtp_hole_p(b)) {
            xae_mtp_bnds_loop(tail(bnds), sc, isstar, nsc, mlex, env, cons(xae_mtp_hole(b, mlex, env), acc))
        } else if pairp(b) {
            let lhs = head(b);
            let init = xae_mtp_sub(nth(1, b), (if al_truthy(isstar) { nsc } else { sc }), mlex, env);
            let nlhs = (if al_truthy(xae_mtp_hole_p(lhs)) { xae_mtp_hole(lhs, mlex, env) } else { (if pairp(lhs) { vec![head(lhs), xae_mtp_rw_type(nth(1, lhs), mlex, env)] } else { lhs }) });
            xae_mtp_bnds_loop(tail(bnds), sc, isstar, xae_mtp_bind(lhs, nsc), mlex, env, cons(vec![nlhs, init], acc))
        } else {
            xae_mtp_bnds_loop(tail(bnds), sc, isstar, xae_mtp_bind(b, nsc), mlex, env, cons(b, acc))
        }
    }
}

/// Scope-aware template rewriter for let/let*/par-let, propagating sequential vs parallel binder scopes.
pub fn xae_mtp_let(f: Val, sc: Val, mlex: Val, env: Val) -> Val {
    let bnds = nth(1, f);
    if pairp(tail(f)).is_none() {
        xae_mtp_opaque(f, mlex, env)
    } else if al_truthy(xae_mtp_hole_p(bnds)) {
        cons(head(f), cons(xae_mtp_hole(bnds, mlex, env), xae_mtp_list(tail(tail(f)), sc, mlex, env)))
    } else if al_truthy(xae_mtp_bnds_ok(bnds)) {
        let isstar = (string_downcase(head(f).to_string()) == "let*");
        let br = xae_mtp_bnds_loop(bnds, sc, isstar, sc, mlex, env, None);
        cons(head(f), cons(head(br), xae_mtp_list(tail(tail(f)), tail(br), mlex, env)))
    } else {
        xae_mtp_opaque(f, mlex, env)
    }
}

/// Scope-aware template rewriter for (bind/mv-let vars producer body...), scoping vars only over body.
pub fn xae_mtp_bind_form(f: Val, sc: Val, mlex: Val, env: Val) -> Val {
    if (pairp(tail(f)) && pairp(tail(tail(f))) && al_truthy(xae_mtp_params_ok(nth(1, f)))) {
        let pr = xae_mtp_params(nth(1, f), sc, mlex, env);
        cons(
            head(f),
            cons(
                head(pr),
                cons(xae_mtp_sub(nth(2, f), sc, mlex, env), xae_mtp_list(tail(tail(tail(f))), tail(pr), mlex, env))
            )
        )
    } else {
        xae_mtp_opaque(f, mlex, env)
    }
}

/// Rewrites template cond clauses while preserving unquote holes and dotted tails.
pub fn xae_mtp_cond_cls(cls: Val, sc: Val, mlex: Val, env: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else if pairp(cls).is_none() {
        xae_mtp_rev_onto(acc, cls)
    } else if al_truthy(xae_mtp_hole_p(cls)) {
        xae_mtp_rev_onto(acc, xae_mtp_hole(cls, mlex, env))
    } else {
        let cl = head(cls);
        xae_mtp_cond_cls(tail(cls), sc, mlex, env, cons(
            if al_truthy(xae_mtp_hole_p(cl)) {
                xae_mtp_hole(cl, mlex, env)
            } else {
                xae_mtp_list(cl, sc, mlex, env)
            },
            acc
        ))
    }
}

/// Rewrites template case clauses keeping datum keys opaque (holes only) and rewriting arm bodies.
pub fn xae_mtp_case_cls(cls: Val, sc: Val, mlex: Val, env: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else if pairp(cls).is_none() {
        xae_mtp_rev_onto(acc, cls)
    } else if al_truthy(xae_mtp_hole_p(cls)) {
        xae_mtp_rev_onto(acc, xae_mtp_hole(cls, mlex, env))
    } else {
        let cl = head(cls);
        xae_mtp_case_cls(tail(cls), sc, mlex, env, cons(
            (if al_truthy(xae_mtp_hole_p(cl)) { xae_mtp_hole(cl, mlex, env) } else { (if pairp(cl) { cons(xae_mtp_opaque(head(cl), mlex, env), xae_mtp_list(tail(cl), sc, mlex, env)) } else { cl }) }),
            acc
        ))
    }
}

/// Iteratively detects whether a match pattern contains any unquote/unquote-splicing hole.
pub fn xae_mtp_pat_has_hole(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else if al_truthy(xae_mtp_hole_p(head(stk))) {
        true
    } else if pairp(head(stk)) {
        xae_mtp_pat_has_hole(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))))
    } else {
        xae_mtp_pat_has_hole(tail(stk))
    }
}

/// variables an opaque (hole-carrying) pattern may bind: every symbol except list heads, quoted data, _ and t
pub fn xae_mtp_pat_syms(stk: Val, sc: Val) -> Val {
    if stk.is_none() {
        sc
    } else if symbolp(head(stk)) {
        let s = string_downcase(head(stk).to_string());
        if (head(stk).is_none() || (s == "_") || (s == "t")) {
            xae_mtp_pat_syms(tail(stk), sc)
        } else {
            xae_mtp_pat_syms(tail(stk), map_put(sc, s, true))
        }
    } else if pairp(head(stk)) {
        let p = head(stk);
        if (symbolp(head(p)) &&
            ((string_downcase(head(p).to_string()) == "quote") ||
                (string_downcase(head(p).to_string()) == "__xa_vec_lit"))) {
            xae_mtp_pat_syms(tail(stk), sc)
        } else {
            xae_mtp_pat_syms(cons(
                (if symbolp(head(p)) { tail(p) } else { head(p) }),
                cons((if symbolp(head(p)) { None } else { tail(p) }), tail(stk))
            ), sc)
        }
    } else {
        xae_mtp_pat_syms(tail(stk), sc)
    }
}

/// Rewrites template match/recv-match clauses (including :after and hole-carrying patterns) with per-arm scopes.
pub fn xae_mtp_match_cls(cls: Val, isrecv: Val, sc: Val, mlex: Val, env: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else if pairp(cls).is_none() {
        xae_mtp_rev_onto(acc, cls)
    } else if al_truthy(xae_mtp_hole_p(cls)) {
        xae_mtp_rev_onto(acc, xae_mtp_hole(cls, mlex, env))
    } else {
        let cl = head(cls);
        xae_mtp_match_cls(tail(cls), isrecv, sc, mlex, env, cons(
            (if al_truthy(xae_mtp_hole_p(cl)) { xae_mtp_hole(cl, mlex, env) } else { (if pairp(cl).is_none() { cl } else { (if (al_truthy(isrecv) &&
                pairp(head(cl)) &&
                symbolp(head(head(cl))) &&
                (string_downcase(head(head(cl)).to_string()) == ":after") &&
                pairp(tail(head(cl)))) { cons(
                vec![head(head(cl)), xae_mtp_sub(nth(1, head(cl)), sc, mlex, env)],
                xae_mtp_list(tail(cl), sc, mlex, env)
            ) } else { (if al_truthy(xae_mtp_pat_has_hole(vec![head(cl)])) { cons(
                xae_mtp_opaque(head(cl), mlex, env),
                xae_mtp_list(tail(cl), xae_mtp_pat_syms(vec![head(cl)], sc), mlex, env)
            ) } else { {
                let pr = xae_mod_pat_eval(head(cl), None, env, sc);
                cons(head(pr), xae_mtp_list(tail(cl), tail(pr), mlex, env))
            } }) }) }) }),
            acc
        ))
    }
}

/// Qualifies a macro-template call head, rewriting unshadowed control/effectful builtins to unshadowable __xa_b_* aliases.
pub fn xae_mtp_call_head(s: Val, sc: Val, env: Val) -> Val {
    let r = xae_mtp_sym(s, sc, env);
    if (symbolp(r) && al_eq(r, s) && (!s.is_none())) {
        let nm = string_downcase(s.to_string());
        if (sc.contains_key(nm).is_none() && al_truthy(xae_mtp_shielded_bi_p(nm))) {
            string_to_symbol(concat("__xa_b_", nm))
        } else {
            r
        }
    } else {
        r
    }
}

/// Main scope-aware quasiquote template rewriter qualifying free module symbols without capturing template binders.
pub fn xae_mtp_expr(f: Val, sc: Val, mlex: Val, env: Val) -> Val {
    if vecp(f) {
        xae_mtp_opaque(f, mlex, env)
    } else if pairp(f).is_none() {
        if (symbolp(f) && (!f.is_none())) {
            xae_mtp_sym(f, sc, env)
        } else {
            f
        }
    } else if al_truthy(xae_mtp_hole_p(f)) {
        xae_mtp_hole(f, mlex, env)
    } else if xae_proper_list_p(f).is_none() {
        xae_mtp_opaque(f, mlex, env)
    } else if symbolp(head(f)).is_none() {
        xae_mtp_list(f, sc, mlex, env)
    } else {
        let hn = string_downcase(head(f).to_string());
        if ((hn == "quote") ||
            (hn == "__xa_vec_lit") ||
            (hn == "quasiquote") ||
            (hn == "unquote") ||
            (hn == "unquote-splicing") ||
            (hn == "struct") ||
            (hn == "defstruct") ||
            (hn == "data") ||
            (hn == "type") ||
            (hn == "module") ||
            (hn == "import") ||
            (hn == "export")) {
            xae_mtp_opaque(f, mlex, env)
        } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
            xae_mtp_let(f, sc, mlex, env)
        } else if (hn == "lambda") {
            xae_mtp_lambda(f, sc, mlex, env)
        } else if ((hn == "bind") || (hn == "mv-let")) {
            xae_mtp_bind_form(f, sc, mlex, env)
        } else if ((hn == "def") ||
            (hn == "defun") ||
            (hn == "def-") ||
            (hn == "defun-local") ||
            (hn == "defmacro")) {
            xae_mtp_def(f, sc, mlex, env)
        } else if (hn == "cond") {
            cons(head(f), xae_mtp_cond_cls(tail(f), sc, mlex, env, None))
        } else if (hn == "case") {
            if pairp(tail(f)) {
                cons(
                    head(f),
                    cons(xae_mtp_sub(nth(1, f), sc, mlex, env), xae_mtp_case_cls(tail(tail(f)), sc, mlex, env, None))
                )
            } else {
                f
            }
        } else if (hn == "match") {
            if pairp(tail(f)) {
                cons(
                    head(f),
                    cons(
                        xae_mtp_sub(nth(1, f), sc, mlex, env),
                        xae_mtp_match_cls(tail(tail(f)), None, sc, mlex, env, None)
                    )
                )
            } else {
                f
            }
        } else if (hn == "recv-match") {
            cons(head(f), xae_mtp_match_cls(tail(f), true, sc, mlex, env, None))
        } else if ((hn == "if") ||
            (hn == "and") ||
            (hn == "or") ||
            (hn == "progn") ||
            (hn == "__xa_while") ||
            (hn == "catch-return") ||
            (hn == "return-val") ||
            (hn == "values") ||
            (hn == "with-arena") ||
            (hn == "future") ||
            (hn == "->>")) {
            cons(head(f), xae_mtp_list(tail(f), sc, mlex, env))
        } else {
            cons(xae_mtp_call_head(head(f), sc, env), xae_mtp_list(tail(f), sc, mlex, env))
        }
    }
}

/// names a template defines itself (def/defun/defmacro heads at any depth): they belong to the use site
pub fn xae_mtp_def_names(stk: Val, sc: Val) -> Val {
    if stk.is_none() {
        sc
    } else if pairp(head(stk)).is_none() {
        xae_mtp_def_names(tail(stk), sc)
    } else {
        let x = head(stk);
        let hd = head(x);
        let hn = (if symbolp(hd) { string_downcase(hd.to_string()) } else { "" });
        let dnm = if (((hn == "def") ||
                    (hn == "defun") ||
                    (hn == "def-") ||
                    (hn == "defun-local") ||
                    (hn == "defmacro")) &&
                pairp(tail(x))) {
            xae_def_hdr_name(nth(1, x))
        } else {
            None
        };
        let sc2 = (if (!dnm.is_none()) { map_put(sc, string_downcase(dnm.to_string()), true) } else { sc });
        xae_mtp_def_names(cons(head(x), cons(tail(x), tail(stk))), sc2)
    }
}

/// Entry point for hygienic module template rewriting, pre-seeding scope with use-site def names in the template.
pub fn xae_mod_tpl_root(form: Val, mlex: Val, env: Val) -> Val {
    xae_mtp_expr(form, xae_mtp_def_names(vec![form], HashMap::new()), mlex, env)
}

/// Rewrites expressions inside unquote holes within a quasiquoted vector literal.
pub fn xae_mod_rw_qq_vec(v: Val, i: Val, n: Val, depth: Val, lex: Val, env: Val, acc: Val) -> Val {
    if (i >= n) {
        apply(vec, reverse(acc))
    } else {
        xae_mod_rw_qq_vec(v, al_wrap((i + 1)), n, depth, lex, env, cons(xae_mod_rw_qq(al_at(v, i), depth, lex, env), acc))
    }
}

/// Non-template quasiquote rewriter that leaves template data untouched and rewrites only depth-0 unquote holes.
pub fn xae_mod_rw_qq(form: Val, depth: Val, lex: Val, env: Val) -> Val {
    if vecp(form) {
        xae_mod_rw_qq_vec(form, 0, form.len(), depth, lex, env, None)
    } else if (!pairp(form)) {
        form
    } else {
        let hd = head(form);
        let tl = tail(form);
        if (symbolp(hd) &&
            ((string_downcase(hd.to_string()) == "unquote") ||
                (string_downcase(hd.to_string()) == "unquote-splicing")) &&
            pairp(tl) &&
            tail(tl).is_none()) {
            if (depth == 0) {
                vec![hd, xae_mod_rw_expr(head(tl), lex, env)]
            } else {
                vec![hd, xae_mod_rw_qq(head(tl), al_wrap((depth - 1)), lex, env)]
            }
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            vec![hd, xae_mod_rw_qq(head(tl), al_wrap((depth + 1)), lex, env)]
        } else {
            cons(xae_mod_rw_qq(hd, depth, lex, env), xae_mod_rw_qq(tl, depth, lex, env))
        }
    }
}

/// macro-time code (a defmacro body, a macro-time helper copy) calls a flowing module helper through its
/// macro-time copy `<mod>/__xa_mh_<name>`; the helper's own run-time definition is never altered
pub fn xae_mod_rw_csym(s: Val, lex: Val, env: Val, callp: Val) -> Val {
    let r = xae_mod_rw_sym(s, lex, None, env);
    if (al_truthy(callp) &&
        (env.len() > 10) &&
        (!(al_at(env, 7)).is_none()) &&
        (!(al_at(env, 0)).is_none()) &&
        symbolp(s) &&
        (!s.is_none())) {
        let nm = string_downcase(s.to_string());
        if ((!lex.contains_key(nm)) &&
            (al_at(env, 10)).contains_key(nm) &&
            (string_downcase(r.to_string()) == concat(al_at(env, 0), "/", nm))) {
            string_to_symbol(concat(al_at(env, 0), "/__xa_mh_", nm))
        } else {
            r
        }
    } else {
        r
    }
}

/// A let-shaped datum is rewritten as a binding form only if every entry is (lhs rhs).
pub fn xae_mod_bnds_pair_list_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else {
        let b = head(xs);
        if pairp(b) {
            if pairp(tail(b)) {
                (if tail(tail(b)).is_none() { xae_mod_bnds_pair_list_p(tail(xs)) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Clause walkers require a proper list of nonempty proper clauses, not raw macro data.
pub fn xae_mod_all_proper_pairs_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if (pairp(head(xs)) && al_truthy(xae_proper_list_p(head(xs)))) {
        xae_mod_all_proper_pairs_p(tail(xs))
    } else {
        None
    }
}

/// Rewrites module expressions without applying special-form walkers to opaque macro arguments.
pub fn xae_mod_rw_expr(expr: Val, lex: Val, env: Val) -> Val {
    if (!pairp(expr)) {
        if symbolp(expr) {
            xae_mod_rw_csym(expr, lex, env, true)
        } else {
            expr
        }
    } else if (!al_truthy(xae_proper_list_p(tail(expr)))) {
        expr
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if (!symbolp(hd)) {
            xae_mod_rw_exprs(expr, lex, env)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                if ((hn == "quote") &&
                    (env.len() > 7) &&
                    (!(al_at(env, 7)).is_none()) &&
                    pairp(args) &&
                    al_truthy(xae_mfl_memq(expr, al_at(env, 8)))) {
                    vec![hd, xae_mtp_sym(head(args), HashMap::new(), env)]
                } else {
                    expr
                }
            } else if (hn == "quasiquote") {
                if (!(pairp(args) && tail(args).is_none())) {
                    xae_raise("Malformed quasiquote: expects 1 argument")
                } else {
                    vec![
                        hd,
                        if ((env.len() > 7) &&
                                (!(al_at(env, 7)).is_none()) &&
                                al_truthy(xae_mfl_memq(expr, al_at(env, 8)))) {
                            xae_mod_tpl_root(head(args), lex, env)
                        } else {
                            xae_mod_rw_qq(head(args), 0, lex, env)
                        }
                    ]
                }
            } else if (hn == "module") {
                xae_raise("Module error: module must be at top level")
            } else if (hn == "import") {
                xae_raise("Module error: import must be at top level")
            } else if (((hn == "let") || (hn == "par-let") || (hn == "let*")) &&
                pairp(args) &&
                al_truthy(xae_mod_bnds_pair_list_p(head(args)))) {
                let br = xae_mod_rw_let_bnds(head(args), lex, lex, (hn == "let*"), env, None);
                let rbnds = head(br);
                let blex = tail(br);
                cons(hd, cons(rbnds, xae_mod_rw_exprs(tail(args), blex, env)))
            } else if (((hn == "mv-let") || (hn == "bind")) &&
                pairp(args) &&
                pairp(tail(args)) &&
                al_truthy(xae_proper_list_p(head(args)))) {
                let nlex = xae_mod_add_syms_lex(head(args), lex);
                cons(
                    hd,
                    cons(
                        head(args),
                        cons(xae_mod_rw_expr(head(tail(args)), lex, env), xae_mod_rw_exprs(tail(tail(args)), nlex, env))
                    )
                )
            } else if ((hn == "lambda") && pairp(args) && al_truthy(xae_proper_list_p(head(args)))) {
                let pr = xae_mod_rw_params(head(args), lex, env);
                cons(hd, cons(head(pr), xae_mod_rw_exprs(tail(args), tail(pr), env)))
            } else if ((hn == "case") && pairp(args) && al_truthy(xae_mod_all_proper_pairs_p(tail(args)))) {
                cons(
                    hd,
                    cons(xae_mod_rw_expr(head(args), lex, env), xae_mod_rw_case_cls(tail(args), lex, env, None))
                )
            } else if ((hn == "cond") && al_truthy(xae_mod_all_proper_pairs_p(args))) {
                cons(hd, xae_mod_rw_cond_cls(args, lex, env, None))
            } else if ((hn == "match") && pairp(args) && al_truthy(xae_mod_all_proper_pairs_p(tail(args)))) {
                cons(
                    hd,
                    cons(xae_mod_rw_expr(head(args), lex, env), xae_mod_rw_match_cls(tail(args), None, lex, env, None))
                )
            } else if ((hn == "recv-match") && al_truthy(xae_mod_all_proper_pairs_p(args))) {
                cons(hd, xae_mod_rw_match_cls(args, true, lex, env, None))
            } else if ((hn == "if") ||
                (hn == "and") ||
                (hn == "or") ||
                (hn == "progn") ||
                (hn == "catch-return") ||
                (hn == "return-val") ||
                (hn == "values") ||
                (hn == "with-arena") ||
                (hn == "future") ||
                (hn == "->>") ||
                (hn == "let") ||
                (hn == "let*") ||
                (hn == "par-let") ||
                (hn == "mv-let") ||
                (hn == "bind") ||
                (hn == "lambda") ||
                (hn == "case") ||
                (hn == "cond") ||
                (hn == "match") ||
                (hn == "recv-match")) {
                cons(hd, xae_mod_rw_exprs(args, lex, env))
            } else if ((hn == "setq") || (hn == "defvar") || (hn == "while")) {
                xae_raise(concat("Pure error: Alien is strictly pure; ", hn, " is not supported"))
            } else {
                let nhd = xae_mod_rw_csym(hd, lex, env, xae_mfl_memq(expr, al_at(env, 8)));
                cons(nhd, xae_mod_rw_exprs(args, lex, env))
            }
        }
    }
}

/// Tail-recursively applies xae-mod-rw-expr across a list of expressions.
pub fn xae_mod_rw_exprs_loop(xs: Val, lex: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xae_mod_rw_exprs_loop(tail(xs), lex, env, cons(xae_mod_rw_expr(head(xs), lex, env), acc))
    }
}

/// Rewrites a list of module expressions under the current lexical shadowing map.
pub fn xae_mod_rw_exprs(xs: Val, lex: Val, env: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        xae_mod_rw_exprs_loop(xs, lex, env, None)
    }
}

/// Merges local module type arities with exported types brought in via unqualified imports.
pub fn xae_mod_all_types_map(env: Vec<Val>) -> XaeStrIntMap {
    let typmap = al_at(env, 2);
    let unqual = al_at(env, 4);
    let modmap = al_at(env, 6);
    xae_mod_collect_typs_unqual(map_keys(unqual), unqual, modmap, typmap)
}

/// Populates a type-arity map with every unqualified-imported symbol that names an exported struct or data type.
pub fn xae_mod_collect_typs_unqual(ks: XaeStrList, unqual: HashMap<String, XaeStrPair>, modmap: HashMap<String, Vec<Val>>, acc: XaeStrIntMap) -> XaeStrIntMap {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let tmod = head(unqual.get(k));
        if al_truthy(xae_mod_is_exported_type_p(tmod, k, modmap)) {
            let mrec = modmap.get(tmod);
            let ar0 = (if mrec.is_none() { 0 } else { (al_at(mrec, 2)).get(k) });
            let ar = (if numberp(ar0) { ar0 } else { 0 });
            xae_mod_collect_typs_unqual(tail(ks), unqual, modmap, map_put(acc, k, ar))
        } else {
            xae_mod_collect_typs_unqual(tail(ks), unqual, modmap, acc)
        }
    }
}

/// Resolves the generic parameter arity of a local or alias/module-qualified type name.
pub fn xae_mod_lookup_type_arity(hs: Val, typs: Val, aliases: Val, modmap: Val) -> Val {
    let sl = xae_mod_last_slash(hs, 0, -1);
    if ((sl > 0) && (al_wrap((sl + 1)) < hs.len())) {
        let pfx = (&hs[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let mem = (&hs[al_wrap((sl + 1))..hs.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let ah = (if aliases.is_none() { None } else { aliases.get(pfx) });
        let tm = (if ah.is_none() { pfx } else { al_at(ah, 0) });
        let mrec = (if modmap.is_none() { None } else { modmap.get(tm) });
        if mrec.is_none() {
            None
        } else {
            (al_at(mrec, 2)).get(mem)
        }
    } else {
        typs.get(hs)
    }
}

/// Checks that every argument in a module-level compound type expression is a valid type expression.
pub fn xae_mod_type_expr_list_p(xs: Val, typs: Val, aliases: Val, modmap: Val, tpset: Val) -> Val {
    if xs.is_none() {
        true
    } else if (pairp(xs) && al_truthy(xae_mod_type_expr_p(head(xs), typs, aliases, modmap, tpset))) {
        xae_mod_type_expr_list_p(tail(xs), typs, aliases, modmap, tpset)
    } else {
        None
    }
}

/// Module-pass predicate distinguishing valid type expressions from return-type refinement pairs (T pred).
pub fn xae_mod_type_expr_p(expr: Val, typs: Val, aliases: Val, modmap: Val, tpset: Val) -> Val {
    if symbolp(expr) {
        let ls = xae_unbang_type_str(expr);
        al_or(
            xae_known_type_sym_p(expr),
            || al_or(
                (if al_truthy(xae_sym_bang_p(expr)) { xae_type_fbip_base_p(ls) } else { None }),
                || if tpset.contains_key(string_downcase(expr.to_string())) {
                    true
                } else {
                    {
                        let ar = xae_mod_lookup_type_arity(ls, typs, aliases, modmap);
                        ((!ar.is_none()) && (ar == 0))
                    }
                }
            )
        )
    } else if (pairp(expr) &&
        (xae_proper_list_len_loop(expr, 0) >= 0) &&
        symbolp(head(expr)) &&
        (!head(expr).is_none()) &&
        (!(al_eq(head(expr), true)))) {
        let hd = head(expr);
        let args = tail(expr);
        let raw_s = string_downcase(hd.to_string());
        let is_bang = xae_sym_bang_p(hd);
        let s = xae_unbang_type_str(hd);
        let n = xae_proper_list_len_loop(args, 0);
        if (al_truthy(is_bang) && (s == "vec")) {
            (if (n == 1) { xae_mod_type_expr_p(head(args), typs, aliases, modmap, tpset) } else { None })
        } else if (al_truthy(is_bang) && (s == "map")) {
            (if (n == 2) { xae_mod_type_expr_list_p(args, typs, aliases, modmap, tpset) } else { None })
        } else if al_truthy(is_bang) {
            None
        } else if ((s == "list") || (s == "vec") || (s == "pvec")) {
            (if (n == 1) { xae_mod_type_expr_p(head(args), typs, aliases, modmap, tpset) } else { None })
        } else if ((s == "map") || (s == "pair")) {
            (if (n == 2) { xae_mod_type_expr_list_p(args, typs, aliases, modmap, tpset) } else { None })
        } else if (s == "values") {
            xae_mod_type_expr_list_p(args, typs, aliases, modmap, tpset)
        } else if (s == "struct") {
            (if (n == 1) { xae_mod_type_expr_p(head(args), typs, aliases, modmap, tpset) } else { None })
        } else if ((s == "fn") || (s == "function")) {
            if (n == 2) {
                if (xae_proper_list_len_loop(head(args), 0) >= 0) {
                    if al_truthy(xae_mod_type_expr_list_p(head(args), typs, aliases, modmap, tpset)) {
                        xae_mod_type_expr_p(head(tail(args)), typs, aliases, modmap, tpset)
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
            let ar = xae_mod_lookup_type_arity(raw_s, typs, aliases, modmap);
            if (!ar.is_none()) {
                if (ar > 0) {
                    (if (n == ar) { xae_mod_type_expr_list_p(args, typs, aliases, modmap, tpset) } else { None })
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

/// Rewrites a function's -> return type and optional refinement predicate (binding result in scope).
pub fn xae_mod_rw_ret_sig(rawret: Val, lex: Val, env: Val) -> Val {
    let typs = xae_mod_all_types_map(env);
    let aliases = al_at(env, 5);
    let modmap = al_at(env, 6);
    let tpset = xae_mod_env_tpset(env);
    if (pairp(rawret) && (xae_proper_list_len_loop(rawret, 0) == 2)) {
        let t0 = head(rawret);
        let p0 = head(tail(rawret));
        let res_tp = tpset.contains_key("result");
        let has_res = (if (!al_truthy(res_tp)) { xae_ret_mentions_result_p(p0) } else { None });
        if ((!al_truthy(res_tp)) && al_eq(p0, sym("result"))) {
            vec![xae_mod_rw_type(t0, tpset, env), xae_mod_rw_expr(p0, map_put(lex, "result", true), env)]
        } else if (!pairp(p0)) {
            xae_mod_rw_type(rawret, tpset, env)
        } else if (symbolp(t0) && (!t0.is_none())) {
            let ts = string_downcase(t0.to_string());
            if ((ts == "values") || (ts == "fn") || (ts == "function") || (ts == "struct")) {
                xae_mod_rw_type(rawret, tpset, env)
            } else if ((ts == "list") ||
                (ts == "vec") ||
                (ts == "pvec") ||
                (ts == "!vec") ||
                (ts == "map") ||
                (ts == "!map") ||
                (ts == "pair")) {
                if (al_truthy(has_res) || al_truthy(xae_ret_pred_head_p(p0))) {
                    vec![xae_mod_rw_type(t0, tpset, env), xae_mod_rw_expr(p0, map_put(lex, "result", true), env)]
                } else {
                    xae_mod_rw_type(rawret, tpset, env)
                }
            } else {
                let ar = xae_mod_lookup_type_arity(ts, typs, aliases, modmap);
                if ((!ar.is_none()) && (ar > 0)) {
                    if ((ar == 1) &&
                        (!al_truthy(has_res)) &&
                        al_truthy(xae_mod_type_expr_p(p0, typs, aliases, modmap, tpset))) {
                        xae_mod_rw_type(rawret, tpset, env)
                    } else if al_truthy(has_res) {
                        vec![xae_mod_rw_type(t0, tpset, env), xae_mod_rw_expr(p0, map_put(lex, "result", true), env)]
                    } else {
                        xae_mod_rw_type(rawret, tpset, env)
                    }
                } else if al_truthy(xae_mod_type_expr_p(rawret, typs, aliases, modmap, tpset)) {
                    xae_mod_rw_type(rawret, tpset, env)
                } else {
                    vec![xae_mod_rw_type(t0, tpset, env), xae_mod_rw_expr(p0, map_put(lex, "result", true), env)]
                }
            }
        } else {
            vec![xae_mod_rw_type(t0, tpset, env), xae_mod_rw_expr(p0, map_put(lex, "result", true), env)]
        }
    } else {
        xae_mod_rw_type(rawret, tpset, env)
    }
}

/// Rewrites leading requires/decreases/ensures contract clauses (binding result in ensures) followed by body forms.
pub fn xae_mod_rw_contracts_body(xs: Val, lex: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let f = head(xs);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "ensures") {
                xae_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), xae_mod_rw_exprs(tail(f), map_put(lex, "result", true), env)), acc))
            } else if ((hn == "requires") || (hn == "decreases")) {
                xae_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), xae_mod_rw_exprs(tail(f), lex, env)), acc))
            } else {
                append(reverse(acc), xae_mod_rw_exprs(xs, lex, env))
            }
        } else {
            append(reverse(acc), xae_mod_rw_exprs(xs, lex, env))
        }
    }
}

/// the same environment in macro-time mode: templates are qualified and flowing helpers are called through their copies
pub fn xae_mod_env_mt(env: Val) -> Val {
    vec![
        al_at(env, 0),
        al_at(env, 1),
        al_at(env, 2),
        al_at(env, 3),
        al_at(env, 4),
        al_at(env, 5),
        al_at(env, 6),
        true,
        al_at(env, 8),
        al_at(env, 9),
        al_at(env, 10),
        xae_mod_env_tpset(env)
    ]
}

/// names of the module's function definitions that some flowing position names (they get a macro-time copy)
pub fn xae_mfl_copyset(forms: Val, fv: Val, acc: Val) -> Val {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        xae_mfl_copyset(tail(forms), fv, {
            let dnm = if (pairp(f) &&
                    symbolp(head(f)) &&
                    pairp(tail(f)) &&
                    pairp(tail(tail(f))) &&
                    al_truthy({
                        let hn = string_downcase(head(f).to_string());
                        ((hn == "def") || ((hn == "defun") || ((hn == "def-") || (hn == "defun-local"))))
                    })) {
                xae_def_hdr_name(head(tail(f)))
            } else {
                None
            };
            if ((!dnm.is_none()) && fv.contains_key(string_downcase(dnm.to_string()))) {
                map_put(acc, string_downcase(dnm.to_string()), true)
            } else {
                acc
            }
        })
    }
}

/// Rewrites a def/defun/def-/defun-local definition, qualifying its name, params, return sig, contracts, and body.
pub fn xae_mod_rw_def_form(f: Val, env: Val) -> Val {
    let curmod = al_at(env, 0);
    let hdr = head(tail(f));
    let hinfo = xae_parse_fn_hdr(hdr);
    let fnm = al_at(hinfo, 0);
    let tparams = al_at(hinfo, 1);
    let tpset = al_at(hinfo, 2);
    let nfnm = if curmod.is_none() {
        fnm
    } else {
        string_to_symbol(concat(curmod, "/", string_downcase(fnm.to_string())))
    };
    let nhdr = (if tparams.is_none() { nfnm } else { cons(nfnm, tail(hdr)) });
    let env1 = xae_mod_env_with_tpset(env, tpset);
    let pr = xae_mod_rw_params(nth(2, f), HashMap::new(), env1);
    let nparams = head(pr);
    let lex0 = tail(pr);
    let after = tail(tail(tail(f)));
    let hasret = (pairp(after) && (symbolp(head(after)) && (string_downcase(head(after).to_string()) == "->")));
    let nret = (if al_truthy(hasret) { xae_mod_rw_ret_sig(head(tail(after)), lex0, env1) } else { None });
    let after1 = (if al_truthy(hasret) { tail(tail(after)) } else { after });
    let hascap = if pairp(after1) {
        if pairp(tail(after1)) {
            al_or(
                xae_sym_bang_p(head(after1)),
                || (if pairp(head(after1)) { xae_sym_bang_p(head(head(after1))) } else { None })
            )
        } else {
            None
        }
    } else {
        None
    };
    let rawcap = (if al_truthy(hascap) { head(after1) } else { None });
    let rem = (if al_truthy(hascap) { tail(after1) } else { after1 });
    let nbody = xae_mod_rw_contracts_body(rem, lex0, env1, None);
    let withcap = (if al_truthy(hascap) { cons(rawcap, nbody) } else { nbody });
    let nrest = (if al_truthy(hasret) { cons(sym("->"), cons(nret, withcap)) } else { withcap });
    cons(head(f), cons(nhdr, cons(nparams, nrest)))
}

/// Rewrites field type annotations inside a module struct or ADT variant declaration, keeping extra spec elements and an
/// improper tail verbatim so the expanded declaration is still rejected exactly as it would be at top level.
pub fn xae_mod_rw_struct_fields(fields: Val, tpset: Val, env: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else if (!pairp(fields)) {
        xae_rev_onto(acc, fields)
    } else {
        let sp = head(fields);
        if (pairp(sp) && pairp(tail(sp))) {
            xae_mod_rw_struct_fields(tail(fields), tpset, env, cons(cons(head(sp), cons(xae_mod_rw_type(head(tail(sp)), tpset, env), tail(tail(sp)))), acc))
        } else {
            xae_mod_rw_struct_fields(tail(fields), tpset, env, cons(sp, acc))
        }
    }
}

/// Prepends the reversed accumulator onto tail (restoring source order before an improper tail).
pub fn xae_rev_onto(acc: Val, tail_2: Val) -> Val {
    if pairp(acc) {
        xae_rev_onto(tail(acc), cons(head(acc), tail_2))
    } else {
        tail_2
    }
}

/// Rewrites ADT variant constructors and field types, qualifying variant names with the enclosing module and keeping
/// malformed variants and an improper variant tail verbatim for the expanded `data` validator.
pub fn xae_mod_rw_data_vars(vars: Val, curmod: Val, tpset: Val, env: Val, acc: Val) -> Val {
    if vars.is_none() {
        reverse(acc)
    } else if (!pairp(vars)) {
        xae_rev_onto(acc, vars)
    } else {
        let v = head(vars);
        if symbolp(v) {
            let vn = string_downcase(v.to_string());
            let nv = (if curmod.is_none() { v } else { string_to_symbol(concat(curmod, "/", vn)) });
            xae_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(nv, acc))
        } else if pairp(v) {
            let vn = string_downcase(head(v).to_string());
            let nv = (if curmod.is_none() { head(v) } else { string_to_symbol(concat(curmod, "/", vn)) });
            let rfs = xae_mod_rw_struct_fields(tail(v), tpset, env, None);
            xae_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(cons(nv, rfs), acc))
        } else {
            xae_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(v, acc))
        }
    }
}

/// Qualifies a bare or generic struct/data header type name with the enclosing module prefix.
pub fn xae_mod_rw_top_hdr(hdr: Val, curmod: Val) -> Val {
    if curmod.is_none() {
        hdr
    } else if symbolp(hdr) {
        string_to_symbol(concat(curmod, "/", string_downcase(hdr.to_string())))
    } else {
        cons(string_to_symbol(concat(curmod, "/", string_downcase(head(hdr).to_string()))), tail(hdr))
    }
}

/// the macro-time copy of a flowing helper definition: same source, qualified templates, copy-calling, fresh name
pub fn xae_mod_rw_def_copy(f: Val, env: Val) -> Val {
    let curmod = al_at(env, 0);
    let hdr = head(tail(f));
    let fnm = xae_def_hdr_name(hdr);
    let lowfn = (if fnm.is_none() { "" } else { string_downcase(fnm.to_string()) });
    if ((!curmod.is_none()) &&
        (!fnm.is_none()) &&
        (env.len() > 10) &&
        (al_at(env, 10)).contains_key(lowfn)) {
        let mhsym = string_to_symbol(concat("__xa_mh_", lowfn));
        let mhhdr = (if pairp(hdr) { cons(mhsym, tail(hdr)) } else { mhsym });
        let cf = xae_mod_rw_def_form(cons(head(f), cons(mhhdr, tail(tail(f)))), xae_mod_env_mt(env));
        cons(sym("defun-local"), tail(cf))
    } else {
        None
    }
}

/// Flattens modules and imports into top-level qualified forms, emitting macro-time helper copies and __xa_mod_top wrappers.
pub fn xae_mod_rw_top_list(outer_types: Val, forms: Val, env: Val, stk: Val, acc: Val) -> Val {
    if forms.is_none() {
        if stk.is_none() {
            reverse(acc)
        } else {
            let top = head(stk);
            xae_mod_rw_top_list(outer_types, tail(top), head(top), tail(stk), acc)
        }
    } else {
        let f = head(forms);
        let curmod = al_at(env, 0);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "module") {
                let mname = string_downcase(head(tail(f)).to_string());
                let mrec = (al_at(env, 6)).get(mname);
                let mfl = xae_mfl_module(tail(tail(f)));
                let menv = vec![
                    mname,
                    al_at(mrec, 1),
                    al_at(mrec, 2),
                    al_at(mrec, 3),
                    HashMap::new(),
                    HashMap::new(),
                    al_at(env, 6),
                    None,
                    tail(mfl),
                    head(mfl),
                    if (head(mfl).len() == 0) {
                        HashMap::new()
                    } else {
                        xae_mfl_copyset(tail(tail(f)), head(mfl), HashMap::new())
                    }
                ];
                xae_mod_rw_top_list(outer_types, tail(tail(f)), menv, cons(cons(env, tail(forms)), stk), acc)
            } else if (hn == "import") {
                let res = xae_mod_process_import(f, curmod, al_at(env, 1), al_at(env, 4), al_at(env, 5), al_at(env, 6));
                let nenv = vec![
                    curmod,
                    al_at(env, 1),
                    al_at(env, 2),
                    al_at(env, 3),
                    head(res),
                    tail(res),
                    al_at(env, 6),
                    None,
                    al_at(env, 8),
                    al_at(env, 9),
                    al_at(env, 10)
                ];
                xae_mod_rw_top_list(outer_types, tail(forms), nenv, stk, acc)
            } else if (hn == "export") {
                if curmod.is_none() {
                    xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(f, acc))
                } else {
                    xae_mod_rw_top_list(outer_types, tail(forms), env, stk, acc)
                }
            } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
                let cp = xae_mod_rw_def_copy(f, env);
                xae_mod_rw_top_list(outer_types, tail(forms), env, stk, if cp.is_none() {
                    cons(xae_mod_rw_def_form(f, env), acc)
                } else {
                    cons(cp, cons(xae_mod_rw_def_form(f, env), acc))
                })
            } else if (hn == "defmacro") {
                if ((!al_truthy(xae_proper_list_p(f))) ||
                    (xae_proper_list_len_loop(f, 0) < 4) ||
                    (!symbolp(head(tail(f))))) {
                    xae_raise("Malformed defmacro")
                } else {
                    let fnm = head(tail(f));
                    let nfnm = if curmod.is_none() {
                        fnm
                    } else {
                        string_to_symbol(concat(curmod, "/", string_downcase(fnm.to_string())))
                    };
                    let ps = nth(2, f);
                    let mlex = xae_mac_bind_ps(ps, HashMap::new());
                    let menv2 = if (curmod.is_none() && ((al_at(env, 4)).len() == 0) && ((al_at(env, 5)).len() == 0)) {
                        env
                    } else {
                        xae_mod_env_mt(env)
                    };
                    let nbody = xae_mod_rw_exprs(tail(tail(tail(f))), mlex, menv2);
                    xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(cons(sym("defmacro"), cons(nfnm, cons(ps, nbody))), acc))
                }
            } else if ((hn == "struct") || (hn == "defstruct")) {
                let hinfo = xae_parse_type_hdr(head(tail(f)), "Struct error");
                let _pchk = if al_truthy(xae_proper_list_p(f)) {
                    true
                } else {
                    xae_raise("Struct error: malformed struct form")
                };
                let tpset = xae_tparam_set(al_at(hinfo, 2), HashMap::new());
                let typs = map_merge(outer_types, xae_mod_all_types_map(env));
                let fields = xae_mod_raw_struct_fields(tail(tail(f)), tpset, typs);
                let qname = (if curmod.is_none() { al_at(hinfo, 0) } else { concat(curmod, "/", al_at(hinfo, 0)) });
                let _fchk = xae_validate_fields(fields, "Struct error", qname, HashMap::new());
                let nhdr = xae_mod_rw_top_hdr(head(tail(f)), curmod);
                let nfs = xae_mod_rw_struct_fields(fields, tpset, env, None);
                xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(cons(head(f), cons(nhdr, nfs)), acc))
            } else if (hn == "data") {
                let hinfo = xae_parse_type_hdr(head(tail(f)), "Data error");
                let tpset = xae_tparam_set(al_at(hinfo, 2), HashMap::new());
                let nhdr = xae_mod_rw_top_hdr(head(tail(f)), curmod);
                let nvs = xae_mod_rw_data_vars(tail(tail(f)), curmod, tpset, env, None);
                xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(cons(sym("data"), cons(nhdr, nvs)), acc))
            } else if (hn == "type") {
                if (!(xae_proper_list_len_loop(f, 0) == 3)) {
                    xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
                } else {
                    let hinfo = xae_parse_type_alias_hdr(head(tail(f)));
                    let tpset = xae_tparam_set(al_at(hinfo, 2), HashMap::new());
                    let nhdr = xae_mod_rw_top_hdr(head(tail(f)), curmod);
                    let nrhs = xae_mod_rw_type(nth(2, f), tpset, env);
                    xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(vec![sym("type"), nhdr, nrhs], acc))
                }
            } else if (hn == "defvar") {
                xae_raise("Pure error: Alien is strictly pure; defvar is not supported")
            } else {
                let rw = xae_mod_rw_expr(f, HashMap::new(), env);
                let outf = (if curmod.is_none() { rw } else { vec![sym("__xa_mod_top"), curmod, rw] });
                xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(outf, acc))
            }
        } else {
            let rw = xae_mod_rw_expr(f, HashMap::new(), env);
            let outf = (if curmod.is_none() { rw } else { vec![sym("__xa_mod_top"), curmod, rw] });
            xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(outf, acc))
        }
    }
}

/// Records all non-exported module definitions as qualified private keys mapped to their owning module.
pub fn xae_mod_add_privs_for(mname: String, ks: XaeStrList, expmap: XaeStrSet, acc: XaeStrMap) -> XaeStrMap {
    if ks.is_none() {
        acc
    } else {
        let d = head(ks);
        if expmap.contains_key(d) {
            xae_mod_add_privs_for(mname, tail(ks), expmap, acc)
        } else {
            xae_mod_add_privs_for(mname, tail(ks), expmap, map_put(acc, concat(mname, "/", d), mname))
        }
    }
}

/// Builds the global map of private qualified module symbols used to enforce encapsulation after macro expansion.
pub fn xae_mod_build_privmap_loop(mns: XaeStrList, modmap: HashMap<String, Vec<Val>>, acc: XaeStrMap) -> XaeStrMap {
    if mns.is_none() {
        acc
    } else {
        let mn = head(mns);
        let mrec = modmap.get(mn);
        let expmap = al_at(mrec, 0);
        let defmap = al_at(mrec, 1);
        xae_mod_build_privmap_loop(tail(mns), modmap, xae_mod_add_privs_for(mn, map_keys(defmap), expmap, acc))
    }
}

/// Extracts the owning module prefix from a qualified function name, or nil for top-level definitions.
pub fn xae_mod_priv_of_fn(fnm: String) -> Val {
    let low = string_downcase(fnm);
    let sl = xae_mod_last_slash(low, 0, -1);
    if (sl < 0) {
        None
    } else {
        (&low[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Iteratively scans an AST tree and raises a Module error if any private symbol is referenced outside its owning module.
pub fn xae_mod_chk_priv_stk(stk: Vec<Val>, privmap: XaeStrMap, ownmod: Val) -> bool {
    if ((privmap.len() == 0) || stk.is_none()) {
        true
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let low = string_downcase(x.to_string());
            let pmod = privmap.get(low);
            if ((!pmod.is_none()) && (ownmod.is_none() || (!(pmod == ownmod)))) {
                let sl = xae_mod_last_slash(low, 0, -1);
                let mem = if (sl < 0) {
                    low
                } else {
                    (&low[al_wrap((sl + 1))..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                };
                xae_raise(concat("Module error: symbol ", mem, " is not exported by module ", pmod))
            } else {
                xae_mod_chk_priv_stk(rem, privmap, ownmod)
            }
        } else if pairp(x) {
            xae_mod_chk_priv_stk(cons(head(x), cons(tail(x), rem)), privmap, ownmod)
        } else if vecp(x) {
            xae_mod_chk_priv_stk(xae_push_vec_work(x, al_wrap((x.len() - 1)), rem), privmap, ownmod)
        } else {
            xae_mod_chk_priv_stk(rem, privmap, ownmod)
        }
    }
}

/// Enforces module privacy across all top-level forms and unwraps internal __xa_mod_top ownership markers.
pub fn xae_mod_enforce_privs_loop(forms: Vec<Val>, privmap: XaeStrMap, acc: Vec<Val>) -> Vec<Val> {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "__xa_mod_top") &&
                pairp(tail(f)) &&
                pairp(tail(tail(f))) &&
                tail(tail(tail(f))).is_none()) {
                let own = head(tail(f));
                let inn = nth(2, f);
                let _ok = xae_mod_chk_priv_stk(vec![inn], privmap, own);
                xae_mod_enforce_privs_loop(tail(forms), privmap, cons(inn, acc))
            } else if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                pairp(tail(f)) &&
                (!xae_def_hdr_name(head(tail(f))).is_none())) {
                let own = xae_mod_priv_of_fn(xae_def_hdr_name(head(tail(f))).to_string());
                let _ok = xae_mod_chk_priv_stk(tail(tail(f)), privmap, own);
                xae_mod_enforce_privs_loop(tail(forms), privmap, cons(f, acc))
            } else if ((hn == "type") && pairp(tail(f)) && (!xae_def_hdr_name(head(tail(f))).is_none())) {
                let own = xae_mod_priv_of_fn(xae_def_hdr_name(head(tail(f))).to_string());
                let _ok = xae_mod_chk_priv_stk(tail(tail(f)), privmap, own);
                xae_mod_enforce_privs_loop(tail(forms), privmap, cons(f, acc))
            } else if ((hn == "struct") || (hn == "defstruct") || (hn == "data")) {
                xae_mod_enforce_privs_loop(tail(forms), privmap, cons(f, acc))
            } else {
                let _ok = xae_mod_chk_priv_stk(vec![f], privmap, None);
                xae_mod_enforce_privs_loop(tail(forms), privmap, cons(f, acc))
            }
        } else {
            let _ok = xae_mod_chk_priv_stk(vec![f], privmap, None);
            xae_mod_enforce_privs_loop(tail(forms), privmap, cons(f, acc))
        }
    }
}

/// Collects lowercase symbol names from a top-level import's :only list without raising on malformed input.
pub fn xae_mod_imp_only_set(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        cons(true, acc)
    } else if (pairp(syms) && symbolp(head(syms)) && (!head(syms).is_none())) {
        xae_mod_imp_only_set(tail(syms), map_put(acc, string_downcase(head(syms).to_string()), true))
    } else {
        None
    }
}

/// Parses top-level import options to detect unqualified imports (:as absent) and any :only filter without raising.
pub fn xae_mod_imp_unqual_opts(opts: Val, hasonly: Val, onlyset: Val) -> Val {
    if opts.is_none() {
        vec![true, hasonly, onlyset]
    } else if (!symbolp(head(opts))) {
        None
    } else {
        let ks = string_downcase(head(opts).to_string());
        if (ks == ":as") {
            None
        } else if (ks == ":only") {
            if (al_truthy(hasonly) ||
                (!pairp(tail(opts))) ||
                (!al_truthy(xae_proper_list_p(head(tail(opts)))))) {
                None
            } else {
                let os = xae_mod_imp_only_set(head(tail(opts)), HashMap::new());
                if os.is_none() {
                    None
                } else {
                    xae_mod_imp_unqual_opts(tail(tail(opts)), true, tail(os))
                }
            }
        } else {
            None
        }
    }
}

/// Adds unqualified-imported exported type arities from one module into the top-level type map for struct parsing.
pub fn xae_mod_imp_add_types(ks: Val, expmap: Val, typmap: Val, hasonly: Val, onlyset: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        if (expmap.contains_key(k) && (hasonly.is_none() || onlyset.contains_key(k))) {
            let ar0 = typmap.get(k);
            let ar = (if numberp(ar0) { ar0 } else { 0 });
            xae_mod_imp_add_types(tail(ks), expmap, typmap, hasonly, onlyset, map_put(acc, k, ar))
        } else {
            xae_mod_imp_add_types(tail(ks), expmap, typmap, hasonly, onlyset, acc)
        }
    }
}

/// Extends top-level type arities with exported types brought into scope by an unqualified top-level (import ...).
pub fn xae_mod_imp_types_step(impform: Val, modmap: Val, typs: Val) -> Val {
    if ((!al_truthy(xae_proper_list_p(impform))) ||
        (!pairp(tail(impform))) ||
        (!symbolp(head(tail(impform))))) {
        typs
    } else {
        let mrec = modmap.get(string_downcase(head(tail(impform)).to_string()));
        if mrec.is_none() {
            typs
        } else {
            let opts = xae_mod_imp_unqual_opts(tail(tail(impform)), None, HashMap::new());
            if opts.is_none() {
                typs
            } else {
                let typmap = al_at(mrec, 2);
                xae_mod_imp_add_types(map_keys(typmap), al_at(mrec, 0), typmap, al_at(opts, 1), al_at(opts, 2), typs)
            }
        }
    }
}

/// Adds the names a top-level struct/data/type declaration defines (type name, constructor, predicate, accessors,
/// updaters) to the top-level definition set, tracking unqualified imported types in source order so single-field
/// structs referencing imported types parse accurately before collision checks.
pub fn xae_mod_top_decl_defs(forms: Val, modmap: Val, toptypes: Val, defs: Val) -> Val {
    if forms.is_none() {
        defs
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "import") {
                xae_mod_top_decl_defs(tail(forms), modmap, xae_mod_imp_types_step(f, modmap, toptypes), defs)
            } else if ((hn == "struct") || (hn == "defstruct")) {
                let hinfo = xae_parse_type_hdr(head(tail(f)), "Struct error");
                let sname = al_at(hinfo, 0);
                let d0 = map_put(map_put(map_put(defs, sname, true), concat("make-", sname), true), concat(sname, "-p"), true);
                let d1 = if al_truthy(xae_proper_list_p(f)) {
                    {
                        let fields = xae_mod_raw_struct_fields(tail(tail(f)), xae_tparam_set(al_at(hinfo, 2), HashMap::new()), toptypes);
                        if al_truthy(xae_proper_list_p(fields)) {
                            xae_mod_add_struct_defs(sname, fields, d0)
                        } else {
                            d0
                        }
                    }
                } else {
                    d0
                };
                xae_mod_top_decl_defs(tail(forms), modmap, toptypes, d1)
            } else if (hn == "data") {
                let tname = al_at(xae_parse_type_hdr(head(tail(f)), "Data error"), 0);
                xae_mod_top_decl_defs(tail(forms), modmap, toptypes, map_put(map_put(defs, tname, true), concat(tname, "-p"), true))
            } else if (hn == "type") {
                let aname = al_at(xae_parse_type_alias_hdr(head(tail(f))), 0);
                xae_mod_top_decl_defs(tail(forms), modmap, toptypes, map_put(defs, aname, true))
            } else {
                xae_mod_top_decl_defs(tail(forms), modmap, toptypes, defs)
            }
        } else {
            xae_mod_top_decl_defs(tail(forms), modmap, toptypes, defs)
        }
    }
}

/// Runs module collection, rewriting, and privacy-map construction, returning (rewritten-forms . privmap).
pub fn xae_expand_modules_with_privs(forms: Val) -> Val {
    let outer_types = xae_mod_prescan_types(forms, HashMap::new());
    let mod_exptyps = xae_mod_prescan_mod_exptyps(forms, HashMap::new());
    let col = xae_mod_collect_loop(outer_types, mod_exptyps, forms, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
    let modmap = al_at(col, 0);
    let privmap = xae_mod_build_privmap_loop(map_keys(modmap), modmap, HashMap::new());
    let topdefs = xae_mod_top_decl_defs(forms, modmap, al_at(col, 2), al_at(col, 1));
    let topmfl = (if (modmap.len() == 0) { cons(HashMap::new(), None) } else { xae_mfl_module(forms) });
    let env0 = vec![
        None,
        topdefs,
        al_at(col, 2),
        al_at(col, 3),
        HashMap::new(),
        HashMap::new(),
        modmap,
        None,
        tail(topmfl),
        head(topmfl),
        HashMap::new()
    ];
    let rewritten = xae_mod_rw_top_list(outer_types, forms, env0, None, None);
    cons(rewritten, privmap)
}

/// Expands all module/import forms and immediately enforces module export privacy.
pub fn xae_expand_modules(forms: Val) -> Val {
    let pr = xae_expand_modules_with_privs(forms);
    xae_mod_enforce_privs_loop(head(pr), tail(pr), None)
}

/// Pass 1 of type prescanning: indexes struct, data, and type alias arities/bodies while rejecting alias name collisions.
pub fn xae_prescan_collect_loop(forms: Val, smap: Val, sd_seen: Val, al_seen: Val, al_names: Val) -> Val {
    if forms.is_none() {
        cons(smap, reverse(al_names))
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "progn") && al_truthy(xae_proper_list_p(f))) {
                xae_prescan_collect_loop(append(tail(f), tail(forms)), smap, sd_seen, al_seen, al_names)
            } else if ((hn == "struct") || (hn == "defstruct") || (hn == "data")) {
                let hdr = head(tail(f));
                if (symbolp(hdr) && (!hdr.is_none())) {
                    let nm = string_downcase(hdr.to_string());
                    if al_seen.contains_key(nm) {
                        xae_raise(concat("Type error: duplicate type definition ", nm))
                    } else {
                        xae_prescan_collect_loop(tail(forms), map_put(smap, string_to_symbol(concat("__typ_decl:", nm)), 0), map_put(sd_seen, nm, true), al_seen, al_names)
                    }
                } else if (pairp(hdr) &&
                    symbolp(head(hdr)) &&
                    (!head(hdr).is_none()) &&
                    (xae_proper_list_len_loop(tail(hdr), 0) > 0)) {
                    let nm = string_downcase(head(hdr).to_string());
                    let ar = xae_proper_list_len_loop(tail(hdr), 0);
                    let tps = xae_collect_sym_strs(tail(hdr), None);
                    if al_seen.contains_key(nm) {
                        xae_raise(concat("Type error: duplicate type definition ", nm))
                    } else {
                        xae_prescan_collect_loop(tail(forms), xae_smap_add_all_tparams(map_put(smap, string_to_symbol(concat("__typ_decl:", nm)), ar), tps), map_put(sd_seen, nm, true), al_seen, al_names)
                    }
                } else {
                    xae_prescan_collect_loop(tail(forms), smap, sd_seen, al_seen, al_names)
                }
            } else if (hn == "type") {
                if (!(xae_proper_list_len_loop(f, 0) == 3)) {
                    xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
                } else {
                    let hinfo = xae_parse_type_alias_hdr(head(tail(f)));
                    let nm = al_at(hinfo, 0);
                    let ar = al_at(hinfo, 1);
                    let tps = al_at(hinfo, 2);
                    let rhs = nth(2, f);
                    if al_seen.contains_key(nm) {
                        xae_raise(concat("Type error: duplicate type alias ", nm))
                    } else if sd_seen.contains_key(nm) {
                        xae_raise(concat("Type error: duplicate type definition ", nm))
                    } else {
                        let sm1 = map_put(map_put(smap, string_to_symbol(concat("__typ_decl:", nm)), ar), string_to_symbol(concat("__typ_alias:", nm)), vec![tps, rhs]);
                        xae_prescan_collect_loop(tail(forms), sm1, sd_seen, map_put(al_seen, nm, true), cons(nm, al_names))
                    }
                }
            } else {
                xae_prescan_collect_loop(tail(forms), smap, sd_seen, al_seen, al_names)
            }
        } else {
            xae_prescan_collect_loop(tail(forms), smap, sd_seen, al_seen, al_names)
        }
    }
}

/// Pass 2 of type prescanning: validates every collected type alias RHS for boundness, arities, and expanded validity.
pub fn xae_prescan_validate_aliases(al_names: Val, smap: Val) -> Val {
    if al_names.is_none() {
        true
    } else {
        let arec = xae_lookup_alias(head(al_names), smap);
        if (!arec.is_none()) {
            xae_validate_and_expand_type(al_at(arec, 1), smap, xae_tparam_set(al_at(arec, 0), HashMap::new()));
        } else {
            true;
        }
        xae_prescan_validate_aliases(tail(al_names), smap)
    }
}

/// Lenient type prescan for intermediate macro-expansion waves where macro-emitted types may not yet be expanded.
pub fn xae_prescan_type_decls_soft(forms: Val, smap: Val) -> Val {
    let res = catch_return(|| cons(
        xae_ok_sentinel,
        head(xae_prescan_collect_loop(forms, smap, HashMap::new(), HashMap::new(), None))
    ));
    if (pairp(res) && al_eq(head(res), xae_ok_sentinel)) {
        tail(res)
    } else {
        smap
    }
}

/// Pre-populates struct, data, and type alias declarations into smap and verifies alias acyclicity and well-formedness.
pub fn xae_prescan_type_decls_loop(forms: Val, smap: Val) -> Val {
    let res = xae_prescan_collect_loop(forms, smap, HashMap::new(), HashMap::new(), None);
    let sm1 = head(res);
    let al_names = tail(res);
    if (!al_names.is_none()) {
        xae_alias_check_all(al_names, HashMap::new(), sm1);
        xae_prescan_validate_aliases(al_names, sm1);
    } else {
        true;
    }
    sm1
}

/// Up-front program validation (parity with the compiler's xa-check-no-internal-ops): the whole program is walked
/// before anything runs, so malformed special-form shapes (let/case/cond/lambda/... anywhere in a body, reachable or not),
/// duplicate else clauses and forbidden internal compiler names are rejected exactly like the compilers do.
/// Returns proper list length or -1 for improper tails during up-front AST validation.
pub fn xae_pv_plen(xs: Val, n: Val) -> Val {
    if pairp(xs) {
        xae_pv_plen(tail(xs), (n + 1))
    } else if xs.is_none() {
        n
    } else {
        -1
    }
}

/// String-equality membership check over small fixed keyword and internal-op lists.
pub fn xae_pv_member(s: String, names: XaeStrList) -> bool {
    xae_list_any_p((|nm| {
        (s == nm)
    }), names)
}

/// Recognizes compiler-internal __xa_* operator names forbidden in user code.
pub fn xae_pv_internal_op_p(hn: Val) -> Val {
    xae_pv_member(hn, vec![
        "__xa_raw_f64_struct",
        "__xa_raw_f64_ref",
        "__xa_raw_i64_struct",
        "__xa_raw_i64_ref",
        "__xa_recv_stash_take",
        "__xa_recv_stash_put",
        "__xa_recv_deadline",
        "__xa_recv_mbox_raw",
        "__xa_uniq",
        "__xa_while",
        "__xa_setq",
        "__xa_str_range_to_sym",
        "__xa_map_get_str_range",
        "__xa_mod_priv_meta",
        "__xa_mod_top",
        "__xa_contract_fail",
        "__xa_contract_nonnegative",
        "__xa_str_range_eq",
        "__xa_str_range_to_str",
        "__xa_slice_chk",
        "__xa_struct_meta",
        "__xa_data_meta",
        "__xa_par_run",
        "__xa_future",
        "__xa_par_vec",
        "__xa_par_ref"
    ])
}

/// Checks whether a symbol name carries the reserved __xa_ compiler prefix.
pub fn xae_pv_xa_pfx_p(s: Val) -> Val {
    (
        (s.len() >= 5) &&
        ((&string_downcase(s)[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
    )
}

/// Checks whether a symbol name carries the __xa_licm_ loop-invariant code motion prefix allowed in let/setq.
pub fn xae_pv_licm_pfx_p(s: Val) -> Val {
    (
        (s.len() >= 10) &&
        ((&string_downcase(s)[0..10] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_licm_")
    )
}

/// Rejects forbidden internal names (__xa_*, __xam_*, quote, __xa_vec_lit) in binder positions.
pub fn xae_pv_bad_bind_p(s: Val, allow_licm: Val) -> Val {
    let low = string_downcase(s);
    if ((low == "quote") || (low == "__xa_vec_lit")) {
        true
    } else if al_truthy(xae_pv_internal_op_p(low)) {
        true
    } else if al_truthy(xae_mac_xam_pfx_p(low)) {
        true
    } else if al_truthy(xae_pv_xa_pfx_p(low)) {
        if al_truthy(allow_licm) {
            xae_pv_licm_pfx_p(low).is_none()
        } else {
            true
        }
    } else {
        None
    }
}

/// Rejects forbidden internal compiler symbols appearing in expression value positions.
pub fn xae_pv_bad_val_sym_p(s: Val) -> Val {
    let low = string_downcase(s);
    if (low == "__xa_vec_lit") {
        true
    } else {
        al_or(
            xae_pv_internal_op_p(low),
            || al_or(
                xae_mac_xam_pfx_p(low),
                || (if al_truthy(xae_pv_xa_pfx_p(low)) { xae_pv_licm_pfx_p(low).is_none() } else { None })
            )
        )
    }
}

/// Rejects forbidden internal compiler symbols in call-head position (permitting __xa_vec_lit and shielded hygienic builtin aliases).
pub fn xae_pv_bad_op_head_p(s: Val) -> Val {
    let low = string_downcase(s);
    al_or(
        xae_pv_internal_op_p(low),
        || al_or(
            xae_mac_xam_pfx_p(low),
            || if ((low.len() >= 8) &&
                    ((&low[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xae_b_")) {
                true
            } else {
                if al_truthy(xae_pv_xa_pfx_p(low)) {
                    ((!(low == "__xa_vec_lit")) && xae_shielded_bi_alias_name(low).is_none())
                } else {
                    None
                }
            }
        )
    )
}

/// Raises the compiler-parity error for forbidden internal compiler operators in user code.
pub fn xae_pv_forbid(s: Val) -> Val {
    xae_raise(concat("Forbidden internal compiler op in user code: ", s))
}

/// Recognizes case default clause heads else and t for duplicate-else detection.
pub fn xae_pv_case_else_p(hd: Val) -> Val {
    if symbolp(hd).is_none() {
        None
    } else {
        let nm = hd.to_string();
        ((nm == "else") || (nm == "t"))
    }
}

/// Identifies special forms whose argument list shape is validated up front before execution.
pub fn xae_pv_shape_special_p(hn: Val) -> Val {
    xae_pv_member(hn, vec![
        "if",
        "let",
        "par-let",
        "let*",
        "quote",
        "setq",
        "while",
        "lambda",
        "bind",
        "mv-let",
        "case",
        "cond",
        "defvar",
        "match",
        "def",
        "defun",
        "def-",
        "defun-local",
        "return-val",
        "progn",
        "and",
        "or",
        "with-arena",
        "catch-return",
        "values",
        "future",
        "->>"
    ])
}

/// Validates that every let/par-let/let* binding entry is a proper 2-element (lhs init) pair.
pub fn xae_pv_shape_let_bnds(bnds: Val, hn: Val) -> Val {
    if bnds.is_none() {
        true
    } else if pairp(bnds).is_none() {
        xae_raise(concat("Malformed ", hn, " bindings list"))
    } else {
        let b = head(bnds);
        let n = (if pairp(b) { xae_pv_plen(b, 0) } else { -1 });
        if ((n == 2) &&
            head(b).is_none().is_none() &&
            (symbolp(head(b)) || (pairp(head(b)) && symbolp(head(head(b)))))) {
            xae_pv_shape_let_bnds(tail(bnds), hn)
        } else {
            xae_raise(concat("Invalid ", hn, " binding: ", xae_format_sexp(b)))
        }
    }
}

/// Validates that a parameter/binder list is a proper list of non-nil symbols or (name ...) pairs.
pub fn xae_pv_shape_params(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        xae_raise("Malformed argument list")
    } else {
        let p = head(ps);
        if ((symbolp(p) && p.is_none().is_none()) || (pairp(p) && symbolp(head(p)))) {
            xae_pv_shape_params(tail(ps))
        } else {
            xae_raise("Malformed argument list")
        }
    }
}

/// Validates case clause shapes, proper datum lists, and rejects duplicate else/t clauses.
pub fn xae_pv_shape_case_cls(cls: Val, seen: Val) -> Val {
    if cls.is_none() {
        true
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xae_raise("Malformed case clauses")
        } else if (xae_pv_plen(cl, 0) < 1) {
            xae_raise("Malformed case clauses")
        } else if (pairp(head(cl)) && (xae_pv_plen(head(cl), 0) < 0)) {
            xae_raise("Malformed case datum list")
        } else if al_truthy(xae_pv_case_else_p(head(cl))) {
            if al_truthy(seen) {
                xae_raise("Duplicate else clause in case")
            } else {
                xae_pv_shape_case_cls(tail(cls), true)
            }
        } else {
            xae_pv_shape_case_cls(tail(cls), seen)
        }
    }
}

/// Validates that every cond clause is a non-empty proper list.
pub fn xae_pv_shape_cond_cls(cls: Val) -> Val {
    if cls.is_none() {
        true
    } else {
        let cl = head(cls);
        if cl.is_none() {
            xae_raise("Empty cond clause")
        } else if (xae_pv_plen(cl, 0) < 1) {
            xae_raise("Malformed cond clauses")
        } else {
            xae_pv_shape_cond_cls(tail(cls))
        }
    }
}

/// Validates that every match clause is a non-empty proper list.
pub fn xae_pv_shape_match_cls(cls: Val) -> Val {
    if cls.is_none() {
        true
    } else if (xae_pv_plen(head(cls), 0) < 1) {
        xae_raise("Malformed match clauses")
    } else {
        xae_pv_shape_match_cls(tail(cls))
    }
}

/// Validates arity and sub-clause structure for case, cond, defvar, match, def*, return-val, future, and ->>.
pub fn xae_pv_shape_form_b(hn: Val, args: Val, n: Val) -> Val {
    if (hn == "case") {
        if (n < 1) {
            xae_raise("case requires a key expression")
        } else {
            xae_pv_shape_case_cls(tail(args), None)
        }
    } else if (hn == "cond") {
        xae_pv_shape_cond_cls(args)
    } else if (hn == "defvar") {
        if ((n == 2) && symbolp(head(args)) && head(args).is_none().is_none()) {
            true
        } else {
            xae_raise("defvar requires name and value")
        }
    } else if (hn == "match") {
        if (n < 1) {
            xae_raise("match requires a scrutinee expression")
        } else {
            xae_pv_shape_match_cls(tail(args))
        }
    } else if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
        if (n < 3) {
            xae_raise("defun requires name, params, and body")
        } else {
            let _h = xae_parse_fn_hdr(head(args));
            xae_pv_shape_params(nth(1, args))
        }
    } else if (hn == "return-val") {
        if (n > 1) {
            xae_raise("return-val expects at most 1 arg")
        } else {
            true
        }
    } else if (hn == "future") {
        if (n == 1) {
            true
        } else {
            xae_raise("future expects 1 arg")
        }
    } else if (hn == "->>") {
        if (n < 1) {
            xae_raise("Syntax error: ->> requires at least 1 argument")
        } else {
            xae_thread_validate_steps(tail(args))
        }
    } else {
        true
    }
}

/// Validates arity and binder structure for if, let*, quote, setq, while, lambda, and bind/mv-let.
pub fn xae_pv_shape_form_a(hn: Val, args: Val, n: Val) -> Val {
    if (hn == "if") {
        if ((n < 2) || (n > 3)) {
            xae_raise("Malformed if")
        } else {
            true
        }
    } else if ((hn == "let") || (hn == "par-let") || (hn == "let*")) {
        if (n < 2) {
            xae_raise(concat("Malformed ", hn))
        } else {
            xae_pv_shape_let_bnds(head(args), hn)
        }
    } else if (hn == "quote") {
        if (n == 1) {
            true
        } else {
            xae_raise("quote expects 1 arg")
        }
    } else if (hn == "setq") {
        if (n == 2).is_none() {
            xae_raise("Malformed setq")
        } else if (symbolp(head(args)) && head(args).is_none().is_none()) {
            true
        } else {
            xae_raise(concat("setq target must be symbol: ", xae_format_sexp(head(args))))
        }
    } else if (hn == "while") {
        if (n < 1) {
            xae_raise("Malformed while")
        } else {
            true
        }
    } else if (hn == "lambda") {
        if (n < 2) {
            xae_raise("lambda requires params and body")
        } else {
            let _r = xae_reject_typed_binders(head(args));
            xae_pv_shape_params(head(args))
        }
    } else if ((hn == "bind") || (hn == "mv-let")) {
        if (n < 3) {
            xae_raise("mv-let requires vars, producer, and body")
        } else {
            let _r = xae_reject_typed_binders(head(args));
            xae_pv_shape_params(head(args))
        }
    } else {
        xae_pv_shape_form_b(hn, args, n)
    }
}

/// Rejects impure setq/while/defvar up front and delegates remaining special-form shape checks.
pub fn xae_pv_shape_form(hn: Val, args: Val) -> Val {
    if ((hn == "setq") || (hn == "while") || (hn == "defvar")) {
        xae_raise(concat("Pure error: Alien is strictly pure; ", hn, " is not supported"))
    } else {
        xae_pv_shape_form_c(hn, args)
    }
}

/// Verifies proper argument lists on recognized special forms before dispatching shape validation.
pub fn xae_pv_shape_form_c(hn: Val, args: Val) -> Val {
    if al_truthy(xae_pv_shape_special_p(hn)) {
        let n = xae_pv_plen(args, 0);
        if (n < 0) {
            xae_raise(concat("Malformed ", hn, ": improper argument list"))
        } else {
            xae_pv_shape_form_a(hn, args, n)
        }
    } else {
        true
    }
}

/// declarations (type names, binder heads): every symbol is checked as a binder name
pub fn xae_pv_decl(d: Val) -> Val {
    if symbolp(d) {
        if al_truthy(xae_pv_bad_bind_p(d.to_string(), None)) {
            xae_pv_forbid(d.to_string())
        } else {
            true
        }
    } else if pairp(d) {
        xae_pv_decl_list(d)
    } else {
        true
    }
}

/// Walks a declaration list or dotted pair validating every symbol with xae-pv-decl.
pub fn xae_pv_decl_list(d: Val) -> Val {
    if pairp(d) {
        let _a = xae_pv_decl(head(d));
        xae_pv_decl_list(tail(d))
    } else if d.is_none() {
        true
    } else {
        xae_pv_decl(d)
    }
}

/// Recursively runs up-front program validation over every expression in a list.
pub fn xae_pv_exprs(xs: Val, istop: Val) -> Val {
    if pairp(xs) {
        let _a = xae_pv_expr(head(xs), istop);
        xae_pv_exprs(tail(xs), istop)
    } else if xs.is_none() {
        true
    } else {
        xae_pv_expr(xs, istop)
    }
}

/// Validates only the body expressions of case/match clauses (skipping literal keys/patterns).
pub fn xae_pv_clauses_bodies(cls: Val) -> Val {
    if pairp(cls) {
        let cl = head(cls);
        let _a = (if pairp(cl) { xae_pv_exprs(tail(cl), None) } else { xae_pv_expr(cl, None) });
        xae_pv_clauses_bodies(tail(cls))
    } else {
        true
    }
}

/// Validates both test and body expressions of every cond clause.
pub fn xae_pv_clauses_all(cls: Val) -> Val {
    if pairp(cls) {
        let cl = head(cls);
        let _a = (if pairp(cl) { xae_pv_exprs(cl, None) } else { xae_pv_expr(cl, None) });
        xae_pv_clauses_all(tail(cls))
    } else {
        true
    }
}

/// Validates recv-match clause timeouts (:after), guards (:when), and bodies while skipping pattern heads.
pub fn xae_pv_recv_clauses(cls: Val) -> Val {
    if pairp(cls) {
        let cl = head(cls);
        let _a = if pairp(cl).is_none() {
            xae_pv_expr(cl, None)
        } else {
            {
                let pat = head(cl);
                if (pairp(pat) && symbolp(head(pat)) && (string_downcase(head(pat).to_string()) == ":after")) {
                    let _b = xae_pv_exprs(tail(pat), None);
                    xae_pv_exprs(tail(cl), None)
                } else {
                    let rest = tail(cl);
                    xae_pv_exprs(if (pairp(rest) && symbolp(head(rest)) && (string_downcase(head(rest).to_string()) == ":when")) {
                        tail(rest)
                    } else {
                        rest
                    }, None)
                }
            }
        };
        xae_pv_recv_clauses(tail(cls))
    } else {
        true
    }
}

/// Validates let/par-let/let* binding names against forbidden internal symbols and checks initializer expressions.
pub fn xae_pv_let_bnds(bnds: Val) -> Val {
    if pairp(bnds) {
        let b = head(bnds);
        let _a = (if pairp(b) { {
            let v = head(b);
            let _n = (if symbolp(v) { if al_truthy(xae_pv_bad_bind_p(v.to_string(), true)) {
                xae_pv_forbid(v.to_string())
            } else {
                true
            } } else { (if (pairp(v) && symbolp(head(v))) { {
                let _h = if al_truthy(xae_pv_bad_bind_p(head(v).to_string(), true)) {
                    xae_pv_forbid(head(v).to_string())
                } else {
                    true
                };
                xae_pv_decl_list(tail(v))
            } } else { (if pairp(v) { xae_pv_decl(v) } else { true }) }) });
            xae_pv_exprs(tail(b), None)
        } } else { (if (symbolp(b) && al_truthy(xae_pv_bad_bind_p(b.to_string(), true))) { xae_pv_forbid(b.to_string()) } else { true }) });
        xae_pv_let_bnds(tail(bnds))
    } else {
        true
    }
}

/// Validates lambda/mv-let/bind/export binder lists against forbidden internal symbols.
pub fn xae_pv_syms_or_exprs(xs: Val, allow_licm: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs).is_none() {
        if symbolp(xs) {
            if al_truthy(xae_pv_bad_bind_p(xs.to_string(), allow_licm)) {
                xae_pv_forbid(xs.to_string())
            } else {
                true
            }
        } else {
            xae_pv_expr(xs, None)
        }
    } else {
        let x = head(xs);
        let _a = if symbolp(x) {
            if al_truthy(xae_pv_bad_bind_p(x.to_string(), allow_licm)) {
                xae_pv_forbid(x.to_string())
            } else {
                true
            }
        } else {
            xae_pv_expr(x, None)
        };
        xae_pv_syms_or_exprs(tail(xs), allow_licm)
    }
}

/// Validates def/defun typed parameter lists (plain, (name type), or (name type pred)) against forbidden internal names.
pub fn xae_pv_typed_params(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        if (symbolp(ps) && al_truthy(xae_pv_bad_bind_p(ps.to_string(), None))) {
            xae_pv_forbid(ps.to_string())
        } else {
            true
        }
    } else {
        let p = head(ps);
        let _a = (if symbolp(p) { if al_truthy(xae_pv_bad_bind_p(p.to_string(), None)) {
            xae_pv_forbid(p.to_string())
        } else {
            true
        } } else { (if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))) && tail(tail(tail(p))).is_none()) { {
            let _n = if symbolp(head(p)) {
                if al_truthy(xae_pv_bad_bind_p(head(p).to_string(), None)) {
                    xae_pv_forbid(head(p).to_string())
                } else {
                    true
                }
            } else {
                xae_pv_decl(head(p))
            };
            let _t = xae_pv_decl(head(tail(p)));
            xae_pv_expr(nth(2, p), None)
        } } else { (if pairp(p) { xae_pv_decl(p) } else { true }) }) });
        xae_pv_typed_params(tail(ps))
    }
}

/// Checks whether a def parameter list has valid bare-symbol, (name type), or (name type pred) entries.
pub fn xae_pv_param_list_p(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        None
    } else {
        let p = head(ps);
        if (symbolp(p) ||
            (pairp(p) && symbolp(head(p)) && pairp(tail(p)) && tail(tail(p)).is_none()) ||
            (pairp(p) &&
                symbolp(head(p)) &&
                pairp(tail(p)) &&
                pairp(tail(tail(p))) &&
                tail(tail(tail(p))).is_none())) {
            xae_pv_param_list_p(tail(ps))
        } else {
            None
        }
    }
}

/// Validates a top-level def/defun name (or generic header), parameter list, optional -> return type, and body expressions.
pub fn xae_pv_def_form(args: Val) -> Val {
    let fn_ = (if pairp(args) { xae_def_hdr_name(head(args)) } else { None });
    if ((!fn_.is_none()) && pairp(tail(args)) && al_truthy(xae_pv_param_list_p(nth(1, args)))) {
        let _f = if al_truthy(xae_pv_bad_bind_p(fn_.to_string(), None)) {
            xae_pv_forbid(fn_.to_string())
        } else {
            true
        };
        let _tp = (if pairp(head(args)) { xae_pv_decl_list(tail(head(args))) } else { true });
        let _p = xae_pv_typed_params(nth(1, args));
        let rest = tail(tail(args));
        if (pairp(rest) && symbolp(head(rest)) && (head(rest).to_string() == "->") && pairp(tail(rest))) {
            let _r = xae_pv_decl(nth(1, rest));
            xae_pv_exprs(tail(tail(rest)), None)
        } else {
            xae_pv_exprs(rest, None)
        }
    } else {
        xae_pv_exprs(args, None)
    }
}

/// Dispatches AST validation for lambda, bind, setq/defvar, top-level defs, struct/data/type, export, and module forms.
pub fn xae_pv_form_b(hn: Val, args: Val, istop: Val) -> Val {
    if ((hn == "lambda") || (hn == "mv-let") || (hn == "bind")) {
        if pairp(args) {
            let _a = xae_pv_syms_or_exprs(head(args), None);
            xae_pv_exprs(tail(args), None)
        } else {
            xae_pv_exprs(args, None)
        }
    } else if ((hn == "setq") || (hn == "defvar")) {
        if (pairp(args) && symbolp(head(args))) {
            if al_truthy(xae_pv_bad_bind_p(head(args).to_string(), (hn == "setq"))) {
                xae_pv_forbid(head(args).to_string())
            } else {
                xae_pv_exprs(tail(args), None)
            }
        } else {
            xae_pv_exprs(args, None)
        }
    } else if (al_truthy(istop) && (hn == "progn")) {
        xae_pv_exprs(args, true)
    } else if (al_truthy(istop) &&
        ((hn == "defun") || (hn == "def") || (hn == "def-") || (hn == "defun-local"))) {
        xae_pv_def_form(args)
    } else if (al_truthy(istop) && ((hn == "defstruct") || (hn == "struct") || (hn == "data"))) {
        xae_pv_decl_list(args)
    } else if (al_truthy(istop) && (hn == "type")) {
        let n = xae_pv_plen(args, 0);
        if (!(n == 2)) {
            xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
        } else {
            let _h = xae_parse_type_alias_hdr(head(args));
            xae_pv_decl_list(args)
        }
    } else if (al_truthy(istop) && (hn == "export")) {
        xae_pv_syms_or_exprs(args, None)
    } else if (al_truthy(istop) && (hn == "module")) {
        xae_pv_exprs((if pairp(args) { tail(args) } else { args }), true)
    } else {
        xae_pv_exprs(args, None)
    }
}

/// Walks elements of a quasiquote list during up-front program validation.
pub fn xae_pv_qq_list(xs: Val, depth: Val) -> Val {
    if pairp(xs) {
        let _a = xae_pv_qq_walk(head(xs), depth);
        xae_pv_qq_list(tail(xs), depth)
    } else if xs.is_none() {
        true
    } else {
        xae_pv_qq_walk(xs, depth)
    }
}

/// Walks elements of a quasiquote vector during up-front program validation.
pub fn xae_pv_qq_vec(v: Val, i: Val, n: Val, depth: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let _a = xae_pv_qq_walk(al_at(v, i), depth);
        xae_pv_qq_vec(v, al_wrap((i + 1)), n, depth)
    }
}

/// Tracks quasiquote nesting depth so only depth-0 unquote/unquote-splicing holes are validated as code.
pub fn xae_pv_qq_walk(e: Val, depth: Val) -> Val {
    if vecp(e) {
        xae_pv_qq_vec(e, 0, e.len(), depth)
    } else if pairp(e).is_none() {
        true
    } else {
        let hd = head(e);
        let tl = tail(e);
        if symbolp(hd) {
            let hn = string_downcase(hd.to_string());
            if (((hn == "unquote") || (hn == "unquote-splicing")) && pairp(tl) && tail(tl).is_none()) {
                if (depth == 0) {
                    xae_pv_expr(head(tl), None)
                } else {
                    xae_pv_qq_walk(head(tl), al_wrap((depth - 1)))
                }
            } else if ((hn == "quasiquote") && pairp(tl) && tail(tl).is_none()) {
                xae_pv_qq_walk(head(tl), al_wrap((depth + 1)))
            } else {
                let _a = xae_pv_qq_walk(hd, depth);
                xae_pv_qq_list(tl, depth)
            }
        } else {
            let _a = xae_pv_qq_walk(hd, depth);
            xae_pv_qq_list(tl, depth)
        }
    }
}

/// Duplicate binder / case-key checks (mirror of the compiler's xa-chk-dup-form; same messages)
/// Extracts the bare symbol name from a plain or (name ...) binder form for duplicate-binder checking.
pub fn xae_pv_binder_name(b: Val) -> Val {
    if symbolp(b) {
        b
    } else if (pairp(b) && symbolp(head(b))) {
        head(b)
    } else {
        None
    }
}

/// Rejects case-insensitive duplicate parameter or variable names in def/lambda/bind/mv-let forms.
pub fn xae_pv_dup_binders(xs: Val, seen: Val, what: Val, ctx: Val) -> Val {
    if pairp(xs).is_none() {
        true
    } else {
        let nm = xae_pv_binder_name(head(xs));
        if nm.is_none() {
            xae_pv_dup_binders(tail(xs), seen, what, ctx)
        } else {
            let key = string_downcase(nm.to_string());
            if seen.contains_key(key) {
                xae_raise(concat("Duplicate ", what, " ", nm.to_string(), " in ", ctx))
            } else {
                xae_pv_dup_binders(tail(xs), map_put(seen, key, true), what, ctx)
            }
        }
    }
}

/// Rejects case-insensitive duplicate binding names in let and par-let forms.
pub fn xae_pv_dup_let_bnds(bnds: Val, seen: Val, hn: Val) -> Val {
    if pairp(bnds).is_none() {
        true
    } else {
        let b = head(bnds);
        let nm = (if pairp(b) { xae_pv_binder_name(head(b)) } else { xae_pv_binder_name(b) });
        if nm.is_none() {
            xae_pv_dup_let_bnds(tail(bnds), seen, hn)
        } else {
            let key = string_downcase(nm.to_string());
            if seen.contains_key(key) {
                xae_raise(concat("Duplicate binding ", nm.to_string(), " in ", hn))
            } else {
                xae_pv_dup_let_bnds(tail(bnds), map_put(seen, key, true), hn)
            }
        }
    }
}

/// Encodes a case datum with a type prefix (y:/n:/s:/o:) so distinct types with matching string forms do not collide.
pub fn xae_pv_case_key_tag(k: Val) -> Val {
    if k.is_none() {
        "o:nil"
    } else if symbolp(k) {
        concat("y:", string_downcase(k.to_string()))
    } else if numberp(k) {
        concat("n:", k.to_string())
    } else if stringp(k) {
        concat("s:", k)
    } else {
        concat("o:", k.to_string())
    }
}

/// Checks a clause's case keys against already-seen tags, raising on duplicate case keys.
pub fn xae_pv_case_keys(ks: Val, seen: Val) -> Val {
    if pairp(ks).is_none() {
        seen
    } else {
        let tag = xae_pv_case_key_tag(head(ks));
        if seen.contains_key(tag) {
            xae_raise(concat("Duplicate case key ", (if head(ks).is_none() { "nil" } else { head(ks).to_string() })))
        } else {
            xae_pv_case_keys(tail(ks), map_put(seen, tag, true))
        }
    }
}

/// Scans all non-else clauses of a case form to reject duplicate datum keys across arms.
pub fn xae_pv_case_dups(cls: Val, seen: Val) -> Val {
    if pairp(cls).is_none() {
        true
    } else {
        let cl = head(cls);
        if (pairp(cl) && xae_pv_case_else_p(head(cl)).is_none()) {
            let hd = head(cl);
            xae_pv_case_dups(tail(cls), xae_pv_case_keys((if pairp(hd) { hd } else { (if hd.is_none() { None } else { vec![hd] }) }), seen))
        } else {
            xae_pv_case_dups(tail(cls), seen)
        }
    }
}

/// Dispatches up-front duplicate binder and duplicate case-key checks for binding and case forms.
pub fn xae_pv_dup_form(hn: Val, args: Val) -> Val {
    if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
        let fn_ = (if pairp(args) { xae_def_hdr_name(head(args)) } else { None });
        if ((!fn_.is_none()) && pairp(tail(args))) {
            xae_pv_dup_binders(nth(1, args), HashMap::new(), "parameter", fn_.to_string())
        } else {
            true
        }
    } else if (hn == "lambda") {
        if pairp(args) {
            xae_pv_dup_binders(head(args), HashMap::new(), "parameter", "lambda")
        } else {
            true
        }
    } else if ((hn == "bind") || (hn == "mv-let")) {
        if pairp(args) {
            xae_pv_dup_binders(head(args), HashMap::new(), "variable", hn)
        } else {
            true
        }
    } else if ((hn == "let") || (hn == "par-let")) {
        if pairp(args) {
            xae_pv_dup_let_bnds(head(args), HashMap::new(), hn)
        } else {
            true
        }
    } else if ((hn == "case") && pairp(args)) {
        xae_pv_case_dups(tail(args), HashMap::new())
    } else {
        true
    }
}

/// Validates one special form or call expression for shape, duplicates, forbidden ops, and sub-expressions.
pub fn xae_pv_form(hd: Val, hn: Val, args: Val, istop: Val) -> Val {
    let _shape = xae_pv_shape_form(hn, args);
    let _dup = (if (hn == "quote") { true } else { xae_pv_dup_form(hn, args) });
    if (hn == "quote") {
        true
    } else if (hn == "quasiquote") {
        if (pairp(args) && tail(args).is_none()) {
            xae_pv_qq_walk(head(args), 0)
        } else {
            xae_raise("quasiquote expects 1 arg")
        }
    } else if (hn == "__xa_vec_lit") {
        if (xae_pv_plen(args, 0) < 0) {
            xae_raise("Malformed vector literal: improper argument list")
        } else {
            true
        }
    } else if al_truthy(xae_pv_bad_op_head_p(hn)) {
        xae_pv_forbid(hd.to_string())
    } else if ((hn == "let") || (hn == "par-let") || (hn == "let*")) {
        if pairp(args) {
            let _a = xae_pv_let_bnds(head(args));
            xae_pv_exprs(tail(args), None)
        } else {
            xae_pv_exprs(args, None)
        }
    } else if (hn == "cond") {
        xae_pv_clauses_all(args)
    } else if ((hn == "case") || (hn == "match")) {
        if pairp(args) {
            let _a = xae_pv_expr(head(args), None);
            xae_pv_clauses_bodies(tail(args))
        } else {
            xae_pv_exprs(args, None)
        }
    } else if (hn == "recv-match") {
        xae_pv_recv_clauses(args)
    } else {
        xae_pv_form_b(hn, args, istop)
    }
}

/// Recursively validates a single expression node for forbidden symbols and malformed special forms.
pub fn xae_pv_expr(e: Val, istop: Val) -> Val {
    if symbolp(e) {
        if (e.is_none().is_none() && al_truthy(xae_pv_bad_val_sym_p(e.to_string()))) {
            xae_pv_forbid(e.to_string())
        } else {
            true
        }
    } else if pairp(e).is_none() {
        true
    } else if symbolp(head(e)) {
        xae_pv_form(head(e), string_downcase(head(e).to_string()), tail(e), istop)
    } else {
        xae_pv_exprs(e, None)
    }
}

/// Entry point running full up-front compiler-parity program validation across top-level forms.
pub fn xae_prevalidate(forms: Val) -> Val {
    xae_pv_exprs(forms, true)
}

/// Pre-macro internal-op scan (runs even when defmacro is present so unexpanded
/// defmacro bodies, discarded macro args, and def/def- __xam_* names are checked).
/// Walks a quasiquote list during the pre-macro internal-op scan.
pub fn xae_pvi_qq_list(xs: Val, depth: Val) -> Val {
    if pairp(xs) {
        let _a = xae_pvi_qq_walk(head(xs), depth);
        xae_pvi_qq_list(tail(xs), depth)
    } else if xs.is_none() {
        true
    } else {
        xae_pvi_qq_walk(xs, depth)
    }
}

/// Walks a quasiquote vector during the pre-macro internal-op scan.
pub fn xae_pvi_qq_vec(v: Val, i: Val, n: Val, depth: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let _a = xae_pvi_qq_walk(al_at(v, i), depth);
        xae_pvi_qq_vec(v, al_wrap((i + 1)), n, depth)
    }
}

/// Tracks quasiquote nesting depth during the pre-macro scan to check depth-0 unquote holes for forbidden ops.
pub fn xae_pvi_qq_walk(e: Val, depth: Val) -> Val {
    if vecp(e) {
        xae_pvi_qq_vec(e, 0, e.len(), depth)
    } else if pairp(e).is_none() {
        true
    } else {
        let hd = head(e);
        let tl = tail(e);
        if symbolp(hd) {
            let hn = string_downcase(hd.to_string());
            if (((hn == "unquote") || (hn == "unquote-splicing")) && pairp(tl) && tail(tl).is_none()) {
                if (depth == 0) {
                    xae_pvi_expr(head(tl))
                } else {
                    xae_pvi_qq_walk(head(tl), al_wrap((depth - 1)))
                }
            } else if ((hn == "quasiquote") && pairp(tl) && tail(tl).is_none()) {
                xae_pvi_qq_walk(head(tl), al_wrap((depth + 1)))
            } else {
                let _a = xae_pvi_qq_walk(hd, depth);
                xae_pvi_qq_list(tl, depth)
            }
        } else {
            let _a = xae_pvi_qq_walk(hd, depth);
            xae_pvi_qq_list(tl, depth)
        }
    }
}

/// Checks let/par-let/let* bindings for forbidden __xa_/__xam_ symbols before macro expansion runs.
pub fn xae_pvi_let_bnds(bnds: Val) -> Val {
    if pairp(bnds) {
        let b = head(bnds);
        let _a = (if pairp(b) { {
            let v = head(b);
            let _n = (if symbolp(v) { if al_truthy(xae_pv_bad_bind_p(v.to_string(), true)) {
                xae_pv_forbid(v.to_string())
            } else {
                true
            } } else { (if (pairp(v) && symbolp(head(v))) { {
                let _h = if al_truthy(xae_pv_bad_bind_p(head(v).to_string(), true)) {
                    xae_pv_forbid(head(v).to_string())
                } else {
                    true
                };
                xae_pv_decl_list(tail(v))
            } } else { (if pairp(v) { xae_pv_decl(v) } else { true }) }) });
            xae_pvi_list(tail(b))
        } } else { (if (symbolp(b) && al_truthy(xae_pv_bad_bind_p(b.to_string(), true))) { xae_pv_forbid(b.to_string()) } else { true }) });
        xae_pvi_let_bnds(tail(bnds))
    } else {
        true
    }
}

/// Runs the pre-macro internal-op scan across every form in a list.
pub fn xae_pvi_list(xs: Val) -> Val {
    if pairp(xs) {
        let _a = xae_pvi_expr(head(xs));
        xae_pvi_list(tail(xs))
    } else if xs.is_none() {
        true
    } else {
        xae_pvi_expr(xs)
    }
}

/// Rejects forbidden internal prefixes in defmacro parameter lists before macro registration.
pub fn xae_pvi_mac_params(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if symbolp(ps) {
        let low = string_downcase(ps.to_string());
        if (al_truthy(xae_pv_xa_pfx_p(low)) ||
            al_truthy(xae_mac_xam_pfx_p(low)) ||
            al_truthy(xae_pv_internal_op_p(low))) {
            xae_pv_forbid(ps.to_string())
        } else {
            true
        }
    } else if pairp(ps) {
        let _a = xae_pvi_mac_params(head(ps));
        xae_pvi_mac_params(tail(ps))
    } else {
        true
    }
}

/// Rejects forbidden internal prefixes in def/defun parameter names, types, and refinement predicates pre-macro.
pub fn xae_pvi_def_params(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if symbolp(ps) {
        if al_truthy(xae_pv_bad_bind_p(ps.to_string(), None)) {
            xae_pv_forbid(ps.to_string())
        } else {
            true
        }
    } else if pairp(ps) {
        let p = head(ps);
        let _a = (if symbolp(p) { if al_truthy(xae_pv_bad_bind_p(p.to_string(), None)) {
            xae_pv_forbid(p.to_string())
        } else {
            true
        } } else { (if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) { {
            let _n = if symbolp(head(p)) {
                if al_truthy(xae_pv_bad_bind_p(head(p).to_string(), None)) {
                    xae_pv_forbid(head(p).to_string())
                } else {
                    true
                }
            } else {
                xae_pv_decl(head(p))
            };
            let _t = xae_pv_decl(head(tail(p)));
            xae_pvi_list(tail(tail(p)))
        } } else { (if pairp(p) { xae_pv_decl(p) } else { true }) }) });
        xae_pvi_def_params(tail(ps))
    } else {
        true
    }
}

/// Pre-macro AST walker rejecting forbidden internal ops and malformed quote/quasiquote/vector literals even in unexpanded code.
pub fn xae_pvi_expr(e: Val) -> Val {
    if symbolp(e) {
        if ((!e.is_none()) && al_truthy(xae_pv_bad_val_sym_p(e.to_string()))) {
            xae_pv_forbid(e.to_string())
        } else {
            true
        }
    } else if (!pairp(e)) {
        true
    } else if symbolp(head(e)) {
        let hd = head(e);
        let hn = string_downcase(hd.to_string());
        let tl = tail(e);
        if (hn == "quote") {
            if (pairp(tl) && tail(tl).is_none()) {
                true
            } else {
                xae_raise("Malformed quote: expects 1 argument")
            }
        } else if (hn == "__xa_vec_lit") {
            if (xae_pv_plen(tl, 0) < 0) {
                xae_raise("Malformed vector literal: improper argument list")
            } else {
                true
            }
        } else if (hn == "quasiquote") {
            if (pairp(tl) && tail(tl).is_none()) {
                xae_pvi_qq_walk(head(tl), 0)
            } else {
                xae_raise("quasiquote expects 1 arg")
            }
        } else if al_truthy(xae_pv_bad_op_head_p(hn)) {
            xae_pv_forbid(hd.to_string())
        } else if ((hn == "let") || (hn == "par-let") || (hn == "let*")) {
            if pairp(tl) {
                let _a = xae_pvi_let_bnds(head(tl));
                xae_pvi_list(tail(tl))
            } else {
                xae_pvi_list(tl)
            }
        } else if (hn == "defmacro") {
            let _n = if (pairp(tl) && symbolp(head(tl)) && al_truthy(xae_pv_bad_bind_p(head(tl).to_string(), None))) {
                xae_pv_forbid(head(tl).to_string())
            } else {
                true
            };
            if (pairp(tl) && pairp(tail(tl))) {
                let _p = xae_pvi_mac_params(head(tail(tl)));
                xae_pvi_list(tail(tail(tl)))
            } else {
                xae_pvi_list((if pairp(tl) { tail(tl) } else { tl }))
            }
        } else if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
            let fn_ = (if pairp(tl) { xae_def_hdr_name(head(tl)) } else { None });
            let _n = if ((!fn_.is_none()) && al_truthy(xae_pv_bad_bind_p(fn_.to_string(), None))) {
                xae_pv_forbid(fn_.to_string())
            } else {
                true
            };
            let _tp = (if (pairp(tl) && pairp(head(tl))) { xae_pv_decl_list(tail(head(tl))) } else { true });
            if (pairp(tl) && pairp(tail(tl))) {
                let _p = xae_pvi_def_params(head(tail(tl)));
                xae_pvi_list(tail(tail(tl)))
            } else {
                xae_pvi_list((if pairp(tl) { tail(tl) } else { tl }))
            }
        } else {
            xae_pvi_list(tl)
        }
    } else {
        xae_pvi_list(e)
    }
}

/// Pre-macro internal-op scan for one top-level form, treating only top-level/module/progn `(type ...)` as declarations.
pub fn xae_pvi_top(e: Val) -> Val {
    if (pairp(e) && symbolp(head(e))) {
        let hn = string_downcase(head(e).to_string());
        let tl = tail(e);
        if (hn == "type") {
            xae_pv_decl_list(tl)
        } else if (hn == "progn") {
            xae_pvi_top_list(tl)
        } else if ((hn == "module") && pairp(tl)) {
            xae_pvi_top_list(tail(tl))
        } else {
            xae_pvi_expr(e)
        }
    } else {
        xae_pvi_expr(e)
    }
}

/// Runs the top-level pre-macro internal-op scan across a sequence of top-level forms.
pub fn xae_pvi_top_list(xs: Val) -> Val {
    if pairp(xs) {
        let _a = xae_pvi_top(head(xs));
        xae_pvi_top_list(tail(xs))
    } else if xs.is_none() {
        true
    } else {
        xae_pvi_expr(xs)
    }
}

/// Entry point running the pre-macro internal-op scan over a raw program before defmacro expansion.
pub fn xae_pvi_forms(forms: Val) -> Val {
    xae_pvi_top_list(forms)
}

/// Evaluates a sequence of top-level forms in order, threading genv and returning the final form's value.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_forms_loop(forms: Val, genv: Val, last: Val) -> Val {
    if forms.is_none() {
        (last, genv)
    } else {
        let (v, ng) = xae_eval(head(forms), genv);
        xae_eval_forms_loop(tail(forms), ng, v)
    }
}

/// Adds one non-&rest parameter or binding symbol into a macro-shadowing lexical map.
pub fn xae_mac_bind_one(p: Val, lex: Val) -> Val {
    let s = (if pairp(p) { head(p) } else { p });
    if (symbolp(s) && (!s.is_none()) && (!(al_eq(s, sym("&rest"))))) {
        map_put(lex, string_downcase(s.to_string()), true)
    } else {
        lex
    }
}

/// Adds a proper or dotted parameter list into a macro-shadowing lexical map.
pub fn xae_mac_bind_ps(ps: Val, lex: Val) -> Val {
    if ps.is_none() {
        lex
    } else if pairp(ps) {
        xae_mac_bind_ps(tail(ps), xae_mac_bind_one(head(ps), lex))
    } else {
        xae_mac_bind_one(ps, lex)
    }
}

/// Fast-path check testing whether a program (including inside modules) defines any defmacro.
pub fn xae_has_defmacro_p(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else if (pairp(head(forms)) && symbolp(head(head(forms)))) {
        let hn = string_downcase(head(head(forms)).to_string());
        if (hn == "defmacro") {
            true
        } else if ((hn == "module") && pairp(tail(head(forms))) && pairp(tail(tail(head(forms))))) {
            al_or(xae_has_defmacro_p(tail(tail(head(forms)))), || xae_has_defmacro_p(tail(forms)))
        } else {
            xae_has_defmacro_p(tail(forms))
        }
    } else {
        xae_has_defmacro_p(tail(forms))
    }
}

/// Detects !cap annotations on defmacro bodies so impure macros can be rejected.
pub fn xae_mac_cap_spec_p(x: Val) -> Val {
    al_or(xae_sym_bang_p(x), || (if pairp(x) { xae_sym_bang_p(head(x)) } else { None }))
}

/// Checks whether a symbol carries the reserved __xam_ internal macro-expander prefix.
pub fn xae_mac_xam_pfx_p(s: Val) -> Val {
    let low = string_downcase(s);
    (
        (low.len() >= 6) &&
        ((&low[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_")
    )
}

/// Lists special forms, contract/proof keywords, and reserved prefixes that cannot be named by defmacro.
pub fn xae_mac_reserved_p(hn: Val) -> Val {
    (
        (hn == "nil") ||
        (
            (hn == "t") ||
            (
                (hn == "quote") ||
                (
                    (hn == "quasiquote") ||
                    (
                        (hn == "unquote") ||
                        (
                            (hn == "unquote-splicing") ||
                            (
                                (hn == "if") ||
                                (
                                    (hn == "cond") ||
                                    (
                                        (hn == "case") ||
                                        (
                                            (hn == "match") ||
                                            (
                                                (hn == "recv-match") ||
                                                (
                                                    (hn == "let") ||
                                                    (
                                                        (hn == "let*") ||
                                                        (
                                                            (hn == "par-let") ||
                                                            (
                                                                (hn == "mv-let") ||
                                                                (
                                                                    (hn == "bind") ||
                                                                    (
                                                                        (hn == "lambda") ||
                                                                        (
                                                                            (hn == "progn") ||
                                                                            (
                                                                                (hn == "and") ||
                                                                                (
                                                                                    (hn == "or") ||
                                                                                    (
                                                                                        (hn == "def") ||
                                                                                        (
                                                                                            (hn == "defun") ||
                                                                                            (
                                                                                                (hn == "def-") ||
                                                                                                (
                                                                                                    (hn == "defun-local") ||
                                                                                                    (
                                                                                                        (hn == "defmacro") ||
                                                                                                        (
                                                                                                            (hn == "struct") ||
                                                                                                            (
                                                                                                                (hn == "defstruct") ||
                                                                                                                (
                                                                                                                    (hn == "data") ||
                                                                                                                    (
                                                                                                                        (hn == "type") ||
                                                                                                                        (
                                                                                                                            (hn == "module") ||
                                                                                                                            (
                                                                                                                                (hn == "import") ||
                                                                                                                                (
                                                                                                                                    (hn == "export") ||
                                                                                                                                    (
                                                                                                                                        (hn == "law") ||
                                                                                                                                        (
                                                                                                                                            (hn == "bidi-law") ||
                                                                                                                                            (
                                                                                                                                                (hn == "verify-theorem") ||
                                                                                                                                                (
                                                                                                                                                    (hn == "requires") ||
                                                                                                                                                    (
                                                                                                                                                        (hn == "ensures") ||
                                                                                                                                                        (
                                                                                                                                                            (hn == "decreases") ||
                                                                                                                                                            (
                                                                                                                                                                (hn == "setq") ||
                                                                                                                                                                (
                                                                                                                                                                    (hn == "defvar") ||
                                                                                                                                                                    (
                                                                                                                                                                        (hn == "while") ||
                                                                                                                                                                        (
                                                                                                                                                                            (hn == "with-arena") ||
                                                                                                                                                                            (
                                                                                                                                                                                (hn == "catch-return") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (hn == "return-val") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (hn == "values") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (hn == "future") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (hn == "map") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (hn == "->>") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (hn.len() >= 5) &&
                                                                                                                                                                                                            ((&hn[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
                                                                                                                                                                                                        ) ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (hn.len() >= 6) &&
                                                                                                                                                                                                                ((&hn[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_")
                                                                                                                                                                                                            ) ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (hn.len() >= 7) &&
                                                                                                                                                                                                                    ((&hn[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")
                                                                                                                                                                                                                ) ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (hn.len() >= 8) &&
                                                                                                                                                                                                                    ((&hn[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-pvec-")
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

/// Parses the numeric expansion id out of a __mg_<id>_... gensym name, returning -1 if malformed.
pub fn xae_mac_mgid_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        -1
    } else {
        let c = al_at(s, i);
        if (c == 95) {
            if (i > 5) {
                acc
            } else {
                -1
            }
        } else if ((c >= 48) && (c <= 57)) {
            xae_mac_mgid_loop(s, al_wrap((i + 1)), n, ((acc * 10) + al_wrap((c - 48))))
        } else {
            -1
        }
    }
}

/// Collects all __mg_<id>_... gensym symbols passed into a macro via its arguments as legitimate pass-throughs.
pub fn xae_mac_mg_collect(stk: Vec<Val>, am: XaeStrSet) -> XaeStrSet {
    if stk.is_none() {
        am
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let s = string_downcase(x.to_string());
            if ((s.len() >= 7) &&
                ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__mg_") &&
                (xae_mac_mgid_loop(s, 5, s.len(), 0) >= 0)) {
                xae_mac_mg_collect(rem, map_put(am, s, true))
            } else {
                xae_mac_mg_collect(rem, am)
            }
        } else if pairp(x) {
            xae_mac_mg_collect(cons(head(x), cons(tail(x), rem)), am)
        } else if vecp(x) {
            xae_mac_mg_collect(xae_push_vec_work(x, al_wrap((x.len() - 1)), rem), am)
        } else {
            xae_mac_mg_collect(rem, am)
        }
    }
}

/// Macro output may only contain gensym-prefixed (__mg_<id>_...) symbols that this expansion generated itself
/// (id == its own expansion id) or that were handed to it in its arguments; anything else is a forged name.
/// Inserts a list of allowed keys into a membership set map.
pub fn xae_mac_ids_put<K>(ids: Vec<K>, am: HashMap<K, bool>) -> HashMap<K, bool> {
    if ids.is_none() {
        am
    } else {
        xae_mac_ids_put(tail(ids), map_put(am, head(ids), true))
    }
}

/// a name derived from a received/defined gensym: the full name followed by a suffix whose first character is not alphanumeric
pub fn xae_mac_derived_p(s: String, am: XaeStrSet, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else if al_truthy({
        let c = al_at(s, i);
        (!(((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 122)) || ((c >= 65) && (c <= 90))))
    }) {
        if am.contains_key((&s[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) {
            true
        } else {
            xae_mac_derived_p(s, am, al_wrap((i + 1)), n)
        }
    } else {
        xae_mac_derived_p(s, am, al_wrap((i + 1)), n)
    }
}

/// Audits macro expansion output, rejecting emitted __xa_/__xam_ internals and forged/colliding __mg_ gensyms; returns updated global gensym map.
pub fn xae_mac_chk_out_loop(stk: Vec<Val>, args: Val, mid: Val, am: Val, dids: XaeStrList, gm: HashMap<String, Val>) -> HashMap<String, Val> {
    if stk.is_none() {
        gm
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let s = string_downcase(x.to_string());
            if (((s.len() >= 5) &&
                    ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")) ||
                ((s.len() >= 6) &&
                    ((&s[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_"))) {
                xae_raise(concat("Macro output cannot emit internal symbol ", x.to_string()))
            } else if ((s.len() >= 7) &&
                ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__mg_")) {
                let id = xae_mac_mgid_loop(s, 5, s.len(), 0);
                if (id < 0) {
                    xae_mac_chk_out_loop(rem, args, mid, am, dids, gm)
                } else if (id == mid) {
                    xae_mac_chk_out_loop(rem, args, mid, am, dids, map_put(gm, s, mid))
                } else {
                    let am2 = if numberp(am) {
                        xae_mac_ids_put(dids, xae_mac_mg_collect(vec![args], HashMap::new()))
                    } else {
                        am
                    };
                    if am2.contains_key(s) {
                        xae_mac_chk_out_loop(rem, args, mid, am2, dids, gm)
                    } else if (al_truthy(xae_mac_derived_p(s, am2, 7, s.len())) &&
                        al_truthy({
                            let ow = gm.get(s);
                            (ow.is_none() || (ow == mid))
                        })) {
                        xae_mac_chk_out_loop(rem, args, mid, am2, dids, map_put(gm, s, mid))
                    } else {
                        xae_raise(concat("Macro output cannot emit reserved gensym symbol ", x.to_string()))
                    }
                }
            } else {
                xae_mac_chk_out_loop(rem, args, mid, am, dids, gm)
            }
        } else if pairp(x) {
            if (symbolp(head(x)) &&
                al_truthy({
                    let sh = string_downcase(head(x).to_string());
                    ((sh == "__xa_vec_lit") || (!xae_shielded_bi_alias_name(sh).is_none()))
                })) {
                xae_mac_chk_out_loop(cons(tail(x), rem), args, mid, am, dids, gm)
            } else {
                xae_mac_chk_out_loop(cons(head(x), cons(tail(x), rem)), args, mid, am, dids, gm)
            }
        } else if vecp(x) {
            xae_mac_chk_out_loop(xae_push_vec_work(x, al_wrap((x.len() - 1)), rem), args, mid, am, dids, gm)
        } else {
            xae_mac_chk_out_loop(rem, args, mid, am, dids, gm)
        }
    }
}

/// Verifies user source code contains no forbidden __xam_ internal macro symbols.
pub fn xae_mac_chk_no_xam(stk: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            if al_truthy(xae_mac_xam_pfx_p(x.to_string())) {
                xae_raise(concat("Forbidden internal macro symbol in user code: ", x.to_string()))
            } else {
                xae_mac_chk_no_xam(rem)
            }
        } else if pairp(x) {
            xae_mac_chk_no_xam(cons(head(x), cons(tail(x), rem)))
        } else if vecp(x) {
            xae_mac_chk_no_xam(xae_push_vec_work(x, al_wrap((x.len() - 1)), rem))
        } else {
            xae_mac_chk_no_xam(rem)
        }
    }
}

/// Parses defmacro fixed and &rest/dotted parameters, rejecting reserved, internal, and duplicate names.
pub fn xae_mac_parse_params(ps: Val, seen: Val, fixed: Val, mname: Val) -> Val {
    if ps.is_none() {
        cons(reverse(fixed), None)
    } else if symbolp(ps) {
        let pn = string_downcase(ps.to_string());
        if ((pn == "nil") ||
            (pn == "t") ||
            (pn == "&rest") ||
            al_truthy(xae_mac_xam_pfx_p(pn)) ||
            al_truthy(xae_pv_bad_bind_p(pn, None))) {
            xae_raise(concat("Invalid defmacro rest parameter in ", mname))
        } else if seen.contains_key(pn) {
            xae_raise(concat("Duplicate defmacro parameter ", pn, " in ", mname))
        } else {
            cons(reverse(fixed), ps)
        }
    } else if pairp(ps) {
        let p = head(ps);
        let tl = tail(ps);
        if (symbolp(p).is_none() || p.is_none() || al_eq(p, true)) {
            xae_raise(concat("Invalid defmacro parameter in ", mname))
        } else {
            let pn = string_downcase(p.to_string());
            if (pn == "&rest") {
                if ((!pairp(tl)) ||
                    (!tail(tl).is_none()) ||
                    (!symbolp(head(tl))) ||
                    head(tl).is_none() ||
                    al_eq(head(tl), true)) {
                    xae_raise(concat("Malformed &rest parameter in defmacro ", mname))
                } else {
                    let rn = string_downcase(head(tl).to_string());
                    if ((rn == "&rest") || al_truthy(xae_mac_xam_pfx_p(rn)) || al_truthy(xae_pv_bad_bind_p(rn, None))) {
                        xae_raise(concat("Invalid &rest parameter name in defmacro ", mname))
                    } else if seen.contains_key(rn) {
                        xae_raise(concat("Duplicate defmacro parameter ", rn, " in ", mname))
                    } else {
                        cons(reverse(fixed), head(tl))
                    }
                }
            } else if (al_truthy(xae_mac_xam_pfx_p(pn)) || al_truthy(xae_pv_bad_bind_p(pn, None))) {
                xae_raise(concat("Invalid defmacro parameter ", pn, " in ", mname))
            } else if seen.contains_key(pn) {
                xae_raise(concat("Duplicate defmacro parameter ", pn, " in ", mname))
            } else {
                xae_mac_parse_params(tl, map_put(seen, pn, true), cons(p, fixed), mname)
            }
        }
    } else {
        xae_raise(concat("Malformed parameter list in defmacro ", mname))
    }
}

/// Rewrites auto-gensym foo# symbols inside quasiquoted vectors within a defmacro body.
pub fn xae_mac_rw_gs_vec(v: Val, i: Val, n: Val, depth: Val, acc: Val) -> Val {
    if (i >= n) {
        apply(vec, reverse(acc))
    } else {
        xae_mac_rw_gs_vec(v, al_wrap((i + 1)), n, depth, cons(xae_mac_rw_gs(al_at(v, i), true, depth), acc))
    }
}

/// Rewrites depth-0 quasiquoted foo# symbols into ,(sym (cat "__mg_" (str __xam_mid) "_foo")) hygiene forms.
pub fn xae_mac_rw_gs(form: Val, in_qq: Val, depth: Val) -> Val {
    if symbolp(form) {
        if (al_truthy(in_qq) && (depth == 0)) {
            let st = form.to_string();
            let n = st.len();
            if ((n >= 2) && (al_at(st, al_wrap((n - 1))) == 35)) {
                vec![
                    sym("unquote"),
                    vec![
                        sym("sym"),
                        vec![
                            sym("cat"),
                            "__mg_",
                            vec![sym("str"), sym("__xam_mid")],
                            concat("_", (&st[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                        ]
                    ]
                ]
            } else {
                form
            }
        } else {
            form
        }
    } else if vecp(form) {
        if al_truthy(in_qq) {
            xae_mac_rw_gs_vec(form, 0, form.len(), depth, None)
        } else {
            form
        }
    } else if (!pairp(form)) {
        form
    } else {
        let hd = head(form);
        let tl = tail(form);
        if (!al_truthy(in_qq)) {
            if (symbolp(hd) &&
                al_truthy({
                    let hn = string_downcase(hd.to_string());
                    ((hn == "quote") || (hn == "__xa_vec_lit"))
                })) {
                form
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tl) &&
                tail(tl).is_none()) {
                vec![hd, xae_mac_rw_gs(head(tl), true, 0)]
            } else {
                cons(xae_mac_rw_gs(hd, None, 0), xae_mac_rw_gs(tl, None, 0))
            }
        } else if (symbolp(hd) &&
            al_truthy({
                let hn = string_downcase(hd.to_string());
                ((hn == "unquote") || (hn == "unquote-splicing"))
            }) &&
            pairp(tl) &&
            tail(tl).is_none()) {
            if (depth == 0) {
                vec![hd, xae_mac_rw_gs(head(tl), None, 0)]
            } else {
                vec![hd, xae_mac_rw_gs(head(tl), true, al_wrap((depth - 1)))]
            }
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            vec![hd, xae_mac_rw_gs(head(tl), true, al_wrap((depth + 1)))]
        } else {
            cons(xae_mac_rw_gs(hd, true, depth), xae_mac_rw_gs(tl, true, depth))
        }
    }
}

/// Parses the numeric expansion id from a __mg_<id>_... symbol while scanning macro definitions and inputs.
pub fn xae_mac_parse_mg_id(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        -1
    } else {
        let c = al_at(s, i);
        if (c == 95) {
            if (i > 5) {
                acc
            } else {
                -1
            }
        } else if ((c >= 48) && (c <= 57)) {
            xae_mac_parse_mg_id(s, al_wrap((i + 1)), n, ((acc * 10) + al_wrap((c - 48))))
        } else {
            -1
        }
    }
}

/// Collects all pre-existing __mg_<id>_... symbol names embedded in a defmacro's own definition body.
pub fn xae_mac_mg_ids(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let s = string_downcase(x.to_string());
            let n = s.len();
            let v = if ((n > 6) &&
                    ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__mg_")) {
                xae_mac_parse_mg_id(s, 5, n, 0)
            } else {
                -1
            };
            xae_mac_mg_ids(rem, (if (v >= 0) { cons(s, acc) } else { acc }))
        } else if pairp(x) {
            xae_mac_mg_ids(cons(head(x), cons(tail(x), rem)), acc)
        } else if vecp(x) {
            xae_mac_mg_ids(xae_push_vec_work(x, al_wrap((x.len() - 1)), rem), acc)
        } else {
            xae_mac_mg_ids(rem, acc)
        }
    }
}

/// Finds the highest __mg_<id>_... expansion id already present in source so fresh gensym ids never collide.
pub fn xae_mac_max_mg(stk: Val, best: Val) -> Val {
    if stk.is_none() {
        best
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let s = string_downcase(x.to_string());
            let n = s.len();
            if ((n > 6) &&
                ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__mg_")) {
                let v = xae_mac_parse_mg_id(s, 5, n, 0);
                xae_mac_max_mg(rem, (if (v > best) { v } else { best }))
            } else {
                xae_mac_max_mg(rem, best)
            }
        } else if pairp(x) {
            xae_mac_max_mg(cons(head(x), cons(tail(x), rem)), best)
        } else if vecp(x) {
            xae_mac_max_mg(xae_push_vec_work(x, al_wrap((x.len() - 1)), rem), best)
        } else {
            xae_mac_max_mg(rem, best)
        }
    }
}

/// Checks whether any depth-0 unquote hole inside a quasiquoted vector references a macro in mset.
pub fn xae_mac_uses_code_qq_vec(v: Val, i: Val, n: Val, depth: Val, mset: Val, lex: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(xae_mac_uses_code_qq(al_at(v, i), depth, mset, lex)) {
        true
    } else {
        xae_mac_uses_code_qq_vec(v, al_wrap((i + 1)), n, depth, mset, lex)
    }
}

/// Walks a quasiquote template to detect unshadowed macro references inside evaluated unquote holes.
pub fn xae_mac_uses_code_qq(form: Val, depth: Val, mset: Val, lex: Val) -> Val {
    if vecp(form) {
        xae_mac_uses_code_qq_vec(form, 0, form.len(), depth, mset, lex)
    } else if (!pairp(form)) {
        None
    } else {
        let hd = head(form);
        let tl = tail(form);
        if (symbolp(hd) &&
            al_truthy({
                let hn = string_downcase(hd.to_string());
                ((hn == "unquote") || (hn == "unquote-splicing"))
            }) &&
            pairp(tl) &&
            tail(tl).is_none()) {
            if (depth == 0) {
                xae_mac_uses_code(vec![cons(head(tl), lex)], mset)
            } else {
                xae_mac_uses_code_qq(head(tl), al_wrap((depth - 1)), mset, lex)
            }
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            xae_mac_uses_code_qq(head(tl), al_wrap((depth + 1)), mset, lex)
        } else {
            al_or(xae_mac_uses_code_qq(hd, depth, mset, lex), || xae_mac_uses_code_qq(tl, depth, mset, lex))
        }
    }
}

/// Pushes each sub-expression paired with the current lexical map onto the macro-usage search work stack.
pub fn xae_mac_push_lex(xs: Val, lex: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xae_mac_push_lex(tail(xs), lex, cons(cons(head(xs), lex), stk))
    } else {
        cons(cons(xs, lex), stk)
    }
}

/// Pushes let/let*/par-let initializers with appropriate shadowing maps onto the macro-usage work stack.
pub fn xae_mac_uses_let_bnds(bnds: Val, lex: Val, blex: Val, is_star: Val, stk: Val) -> Val {
    if (!pairp(bnds)) {
        cons(stk, blex)
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b)) && tail(tail(b)).is_none()) {
            xae_mac_uses_let_bnds(tail(bnds), lex, xae_mac_bind_one(head(b), blex), is_star, cons(cons(head(tail(b)), (if al_truthy(is_star) { blex } else { lex })), stk))
        } else {
            let nb = (if pairp(b) { xae_mac_bind_one(head(b), blex) } else { xae_mac_bind_one(b, blex) });
            xae_mac_uses_let_bnds(tail(bnds), lex, nb, is_star, stk)
        }
    }
}

/// Pushes case clause bodies (skipping literal keys) onto the macro-usage work stack.
pub fn xae_mac_uses_case_cls(cls: Val, lex: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        stk
    } else {
        let cl = head(cls);
        xae_mac_uses_case_cls(tail(cls), lex, (if pairp(cl) { xae_mac_push_lex(tail(cl), lex, stk) } else { stk }))
    }
}

/// Pushes match/recv-match arm bodies (and :after timeouts) with pattern-bound shadowing onto the work stack.
pub fn xae_mac_uses_match_cls(cls: Val, isrecv: Val, lex: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        stk
    } else {
        let cl = head(cls);
        if (!pairp(cl)) {
            xae_mac_uses_match_cls(tail(cls), isrecv, lex, stk)
        } else {
            let pat = head(cl);
            let crem = tail(cl);
            if (al_truthy(isrecv) &&
                pairp(pat) &&
                symbolp(head(pat)) &&
                (string_downcase(head(pat).to_string()) == ":after") &&
                pairp(tail(pat))) {
                xae_mac_uses_match_cls(tail(cls), isrecv, lex, cons(cons(head(tail(pat)), lex), xae_mac_push_lex(crem, lex, stk)))
            } else {
                let nlex = xae_mac_clause_pat_lex(pat, lex);
                xae_mac_uses_match_cls(tail(cls), isrecv, lex, xae_mac_push_lex(crem, nlex, stk))
            }
        }
    }
}

/// Scope-aware check testing whether an AST contains any unshadowed reference to a macro in mset.
pub fn xae_mac_uses_code(stk: Val, mset: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let x = head(it);
        let lex = tail(it);
        if symbolp(x) {
            let sn = string_downcase(x.to_string());
            if (mset.contains_key(sn) && (!lex.contains_key(sn))) {
                true
            } else {
                xae_mac_uses_code(rem, mset)
            }
        } else if (!pairp(x)) {
            xae_mac_uses_code(rem, mset)
        } else if (!symbolp(head(x))) {
            xae_mac_uses_code(xae_mac_push_lex(x, lex, rem), mset)
        } else {
            let hd = head(x);
            let tl = tail(x);
            let hn = string_downcase(head(x).to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xae_mac_uses_code(rem, mset)
            } else if ((hn == "quasiquote") && pairp(tl) && tail(tl).is_none()) {
                if al_truthy(xae_mac_uses_code_qq(head(tl), 0, mset, lex)) {
                    true
                } else {
                    xae_mac_uses_code(rem, mset)
                }
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) && pairp(tl)) {
                let pr = xae_mac_uses_let_bnds(head(tl), lex, lex, (hn == "let*"), rem);
                xae_mac_uses_code(xae_mac_push_lex(tail(tl), tail(pr), head(pr)), mset)
            } else if (((hn == "mv-let") || (hn == "bind")) && pairp(tl) && pairp(tail(tl))) {
                let nlex = xae_mac_bind_ps(head(tl), lex);
                xae_mac_uses_code(cons(cons(head(tail(tl)), lex), xae_mac_push_lex(tail(tail(tl)), nlex, rem)), mset)
            } else if ((hn == "lambda") && pairp(tl)) {
                xae_mac_uses_code(xae_mac_push_lex(tail(tl), xae_mac_bind_ps(head(tl), lex), rem), mset)
            } else if ((hn == "case") && pairp(tl)) {
                xae_mac_uses_code(cons(cons(head(tl), lex), xae_mac_uses_case_cls(tail(tl), lex, rem)), mset)
            } else if ((hn == "match") && pairp(tl)) {
                xae_mac_uses_code(cons(cons(head(tl), lex), xae_mac_uses_match_cls(tail(tl), None, lex, rem)), mset)
            } else if (hn == "recv-match") {
                xae_mac_uses_code(xae_mac_uses_match_cls(tl, true, lex, rem), mset)
            } else {
                xae_mac_uses_code(cons(cons(hd, lex), xae_mac_push_lex(tl, lex, rem)), mset)
            }
        }
    }
}

/// Fast syntactic pre-check testing whether any symbol in an AST matches a registered macro name.
pub fn xae_mac_uses_any(stk: Vec<Val>, mset: XaeStrSet) -> bool {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            if mset.contains_key(string_downcase(x.to_string())) {
                true
            } else {
                xae_mac_uses_any(rem, mset)
            }
        } else if pairp(x) {
            xae_mac_uses_any(cons(head(x), cons(tail(x), rem)), mset)
        } else if vecp(x) {
            xae_mac_uses_any(xae_push_vec_work(x, al_wrap((x.len() - 1)), rem), mset)
        } else {
            xae_mac_uses_any(rem, mset)
        }
    }
}

/// Pre-scans top-level defmacro forms to validate names, purity, uniqueness, and parameters before expansion.
pub fn xae_mac_collect_set(forms: Vec<Val>, acc: XaeStrSet) -> XaeStrSet {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "defmacro")) {
            if ((!al_truthy(xae_proper_list_p(f))) ||
                (xae_proper_list_len_loop(f, 0) < 4) ||
                (!symbolp(head(tail(f))))) {
                xae_raise("Malformed defmacro")
            } else {
                let mn = string_downcase(head(tail(f)).to_string());
                let body = tail(tail(tail(f)));
                if al_truthy(xae_mac_reserved_p(mn)) {
                    xae_raise(concat("Cannot define defmacro with reserved name: ", mn))
                } else if acc.contains_key(mn) {
                    xae_raise(concat("Duplicate defmacro: ", mn))
                } else if (pairp(tail(body)) && al_truthy(xae_mac_cap_spec_p(head(body)))) {
                    xae_raise(concat("defmacro must be pure; capability annotations are not allowed on ", mn))
                } else {
                    let _p = xae_mac_parse_params(nth(2, f), HashMap::new(), None, mn);
                    xae_mac_collect_set(tail(forms), map_put(acc, mn, true))
                }
            }
        } else {
            xae_mac_collect_set(tail(forms), acc)
        }
    }
}

/// Binds macro call arguments to fixed parameters and an optional &rest parameter, raising on arity mismatch.
pub fn xae_mac_bind_args(fixed: Val, rest_sym: Val, args: Val, lenv: Val, mname: Val) -> Val {
    if fixed.is_none() {
        if rest_sym.is_none() {
            if args.is_none() {
                lenv
            } else {
                xae_raise(concat("Macro ", mname, " arity mismatch"))
            }
        } else {
            cons(cons(rest_sym, args), lenv)
        }
    } else if (!pairp(args)) {
        xae_raise(concat("Macro ", mname, " expects more arguments"))
    } else {
        xae_mac_bind_args(tail(fixed), rest_sym, tail(args), cons(cons(head(fixed), head(args)), lenv), mname)
    }
}

/// Executes one defmacro invocation in the sandboxed macro env with a fresh __xam_mid and audits its output against gm.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_apply(mrec: Val, args: Val, mid: Val, menv: Val, gm: Val) -> Val {
    let mname = al_at(mrec, 0);
    let fixed = al_at(mrec, 1);
    let rest_sym = al_at(mrec, 2);
    let body = al_at(mrec, 3);
    let lenv0 = vec![cons(sym("__xam_mid"), mid)];
    let nargs = xae_proper_list_len_loop(args, 0);
    let nfix = xae_proper_list_len_loop(fixed, 0);
    let _arity = (if (nargs < 0) { true } else { (if (rest_sym.is_none() && (!(nargs == nfix))) { xae_raise(concat("Macro ", mname, " expects ", nfix.to_string(), " arg(s)")) } else { (if ((!rest_sym.is_none()) && (nargs < nfix)) { xae_raise(concat("Macro ", mname, " expects at least ", nfix.to_string(), " arg(s)")) } else { true }) }) });
    let lenv = xae_mac_bind_args(fixed, rest_sym, args, lenv0, mname);
    let (res, _ng) = xae_eval_nt(body, lenv, menv);
    let gm2 = xae_mac_chk_out_loop(vec![res], args, mid, 0, al_vec_get_or(mrec, 4, None), gm);
    (res, gm2)
}

/// Macro-expands a list of expressions left-to-right, threading the gensym counter and total expansion budget.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_list(xs: Val, mmap: Val, lex: Val, mid: Val, tot: Val, menv: Val, acc: Val) -> Val {
    if xs.is_none() {
        (reverse(acc), mid, tot)
    } else {
        let (v, m1, t1) = xae_mac_exp_expr(head(xs), mmap, lex, 0, mid, tot, menv);
        xae_mac_exp_list(tail(xs), mmap, lex, m1, t1, menv, cons(v, acc))
    }
}

/// Macro-expands unquote holes inside a quasiquoted vector literal.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_qq_vec(v: Val, i: Val, n: Val, depth: Val, mmap: Val, lex: Val, mid: Val, tot: Val, menv: Val, acc: Val) -> Val {
    if (i >= n) {
        (apply(vec, reverse(acc)), mid, tot)
    } else {
        let (ev, m1, t1) = xae_mac_exp_qq(al_at(v, i), depth, mmap, lex, mid, tot, menv);
        xae_mac_exp_qq_vec(v, al_wrap((i + 1)), n, depth, mmap, lex, m1, t1, menv, cons(ev, acc))
    }
}

/// Macro-expands only depth-0 unquote/unquote-splicing holes inside quasiquote templates.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_qq(form: Val, depth: Val, mmap: Val, lex: Val, mid: Val, tot: Val, menv: Val) -> Val {
    if vecp(form) {
        xae_mac_exp_qq_vec(form, 0, form.len(), depth, mmap, lex, mid, tot, menv, None)
    } else if (!pairp(form)) {
        (form, mid, tot)
    } else {
        let hd = head(form);
        let tl = tail(form);
        if (symbolp(hd) &&
            al_truthy({
                let hn = string_downcase(hd.to_string());
                ((hn == "unquote") || (hn == "unquote-splicing"))
            }) &&
            pairp(tl) &&
            tail(tl).is_none()) {
            if (depth == 0) {
                let (v, m1, t1) = xae_mac_exp_expr(head(tl), mmap, lex, 0, mid, tot, menv);
                (vec![hd, v], m1, t1)
            } else {
                let (v, m1, t1) = xae_mac_exp_qq(head(tl), al_wrap((depth - 1)), mmap, lex, mid, tot, menv);
                (vec![hd, v], m1, t1)
            }
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            let (v, m1, t1) = xae_mac_exp_qq(head(tl), al_wrap((depth + 1)), mmap, lex, mid, tot, menv);
            (vec![hd, v], m1, t1)
        } else {
            let (a, m1, t1) = xae_mac_exp_qq(hd, depth, mmap, lex, mid, tot, menv);
            let (d, m2, t2) = xae_mac_exp_qq(tl, depth, mmap, lex, m1, t1, menv);
            (cons(a, d), m2, t2)
        }
    }
}

/// Macro-expands let/let*/par-let initializers while tracking sequential vs parallel lexical shadowing of macros.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_let_bnds(bnds: Val, mmap: Val, lex: Val, blex: Val, is_star: Val, mid: Val, tot: Val, menv: Val, acc: Val) -> Val {
    if (!pairp(bnds)) {
        (reverse(acc), blex, mid, tot)
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b)) && tail(tail(b)).is_none()) {
            let (v, m1, t1) = xae_mac_exp_expr(head(tail(b)), mmap, (if al_truthy(is_star) { blex } else { lex }), 0, mid, tot, menv);
            xae_mac_exp_let_bnds(tail(bnds), mmap, lex, xae_mac_bind_one(head(b), blex), is_star, m1, t1, menv, cons(vec![head(b), v], acc))
        } else if (pairp(b) && tail(b).is_none()) {
            xae_mac_exp_let_bnds(tail(bnds), mmap, lex, xae_mac_bind_one(head(b), blex), is_star, mid, tot, menv, cons(b, acc))
        } else if symbolp(b) {
            xae_mac_exp_let_bnds(tail(bnds), mmap, lex, xae_mac_bind_one(b, blex), is_star, mid, tot, menv, cons(b, acc))
        } else {
            xae_mac_exp_let_bnds(tail(bnds), mmap, lex, blex, is_star, mid, tot, menv, cons(b, acc))
        }
    }
}

/// Macro-expands test and body forms across all clauses of a cond expression.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_cond(cls: Val, mmap: Val, lex: Val, mid: Val, tot: Val, menv: Val, acc: Val) -> Val {
    if (!pairp(cls)) {
        (reverse(acc), mid, tot)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            let (ncl, m1, t1) = xae_mac_exp_list(cl, mmap, lex, mid, tot, menv, None);
            xae_mac_exp_cond(tail(cls), mmap, lex, m1, t1, menv, cons(ncl, acc))
        } else {
            xae_mac_exp_cond(tail(cls), mmap, lex, mid, tot, menv, cons(cl, acc))
        }
    }
}

/// Macro-expands body expressions of case clauses while leaving datum keys unexpanded.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_case(cls: Val, mmap: Val, lex: Val, mid: Val, tot: Val, menv: Val, acc: Val) -> Val {
    if (!pairp(cls)) {
        (reverse(acc), mid, tot)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            let (nb, m1, t1) = xae_mac_exp_list(tail(cl), mmap, lex, mid, tot, menv, None);
            xae_mac_exp_case(tail(cls), mmap, lex, m1, t1, menv, cons(cons(head(cl), nb), acc))
        } else {
            xae_mac_exp_case(tail(cls), mmap, lex, mid, tot, menv, cons(cl, acc))
        }
    }
}

/// Pushes all elements (and dotted tail) of a pattern list onto the pattern-binder extraction stack.
pub fn xae_mac_push_any(xs: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xae_mac_push_any(tail(xs), cons(head(xs), stk))
    } else {
        cons(xs, stk)
    }
}

/// Extracts pattern-bound variable names into the lexical map so macro calls shadowed by match vars are skipped; a
/// nested `else` binds like any name (a bare top-level `else` head is handled by `xae-mac-clause-pat-lex`).
pub fn xae_mac_pat_lex(stk: Val, lex: Val) -> Val {
    if stk.is_none() {
        lex
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if (p.is_none() || al_eq(p, true) || numberp(p) || stringp(p)) {
            xae_mac_pat_lex(rem, lex)
        } else if symbolp(p) {
            let s = string_downcase(p.to_string());
            if (s == "_") {
                xae_mac_pat_lex(rem, lex)
            } else {
                xae_mac_pat_lex(rem, map_put(lex, s, true))
            }
        } else if pairp(p) {
            if (symbolp(head(p)) && (al_eq(head(p), sym("quote")) || al_eq(head(p), sym("__xa_vec_lit")))) {
                xae_mac_pat_lex(rem, lex)
            } else {
                xae_mac_pat_lex(xae_mac_push_any(tail(p), rem), lex)
            }
        } else {
            xae_mac_pat_lex(rem, lex)
        }
    }
}

/// Shadowing scope of one clause pattern: a bare top-level `else` catch-all binds nothing, mirroring the compiler.
pub fn xae_mac_clause_pat_lex(pat: Val, lex: Val) -> Val {
    if (symbolp(pat) && (!pat.is_none()) && (string_downcase(pat.to_string()) == "else")) {
        lex
    } else {
        xae_mac_pat_lex(vec![pat], lex)
    }
}

/// Macro-expands match/recv-match guards, bodies, and :after timeouts under per-arm pattern-bound scopes.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_match(cls: Val, isrecv: Val, mmap: Val, lex: Val, mid: Val, tot: Val, menv: Val, acc: Val) -> Val {
    if (!pairp(cls)) {
        (reverse(acc), mid, tot)
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && pairp(tail(cl)))) {
            xae_mac_exp_match(tail(cls), isrecv, mmap, lex, mid, tot, menv, cons(cl, acc))
        } else {
            let pat = head(cl);
            let crem = tail(cl);
            if (al_truthy(isrecv) &&
                pairp(pat) &&
                symbolp(head(pat)) &&
                (string_downcase(head(pat).to_string()) == ":after") &&
                pairp(tail(pat))) {
                let (nt, m1, t1) = xae_mac_exp_expr(head(tail(pat)), mmap, lex, 0, mid, tot, menv);
                let (nb, m2, t2) = xae_mac_exp_list(crem, mmap, lex, m1, t1, menv, None);
                xae_mac_exp_match(tail(cls), isrecv, mmap, lex, m2, t2, menv, cons(cons(vec![head(pat), nt], nb), acc))
            } else {
                let nlex = xae_mac_clause_pat_lex(pat, lex);
                if (symbolp(head(crem)) &&
                    (string_downcase(head(crem).to_string()) == ":when") &&
                    pairp(tail(crem)) &&
                    pairp(tail(tail(crem)))) {
                    let (ng, m1, t1) = xae_mac_exp_expr(head(tail(crem)), mmap, nlex, 0, mid, tot, menv);
                    let (nb, m2, t2) = xae_mac_exp_list(tail(tail(crem)), mmap, nlex, m1, t1, menv, None);
                    xae_mac_exp_match(tail(cls), isrecv, mmap, lex, m2, t2, menv, cons(cons(pat, cons(head(crem), cons(ng, nb))), acc))
                } else {
                    let (nb, m1, t1) = xae_mac_exp_list(crem, mmap, nlex, mid, tot, menv, None);
                    xae_mac_exp_match(tail(cls), isrecv, mmap, lex, m1, t1, menv, cons(cons(pat, nb), acc))
                }
            }
        }
    }
}

/// Macro-expands ->> pipeline steps: expands arguments for symbol-headed steps and head+arguments for compound-headed steps.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_tsteps(sts: Val, mmap: Val, lex: Val, mid: Val, tot: Val, menv: Val, acc: Val) -> Val {
    if (!pairp(sts)) {
        (reverse(acc), mid, tot)
    } else {
        let st = head(sts);
        if (pairp(st) && symbolp(head(st))) {
            let (na, m1, t1) = xae_mac_exp_list(tail(st), mmap, lex, mid, tot, menv, None);
            xae_mac_exp_tsteps(tail(sts), mmap, lex, m1, t1, menv, cons(cons(head(st), na), acc))
        } else if (pairp(st) && pairp(head(st)) && al_truthy(xae_proper_list_p(st))) {
            let (ns, m1, t1) = xae_mac_exp_list(st, mmap, lex, mid, tot, menv, None);
            xae_mac_exp_tsteps(tail(sts), mmap, lex, m1, t1, menv, cons(ns, acc))
        } else {
            xae_mac_exp_tsteps(tail(sts), mmap, lex, mid, tot, menv, cons(st, acc))
        }
    }
}

/// Core recursive macro expander enforcing lexical shadowing, depth limit (256), and total count limit (200,000).
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_expr(expr: Val, mmap: Val, lex: Val, step: Val, mid: Val, tot: Val, menv: Val) -> Val {
    if (!pairp(expr)) {
        (expr, mid, tot)
    } else if ((step == 0) && (!(al_truthy(xae_mac_uses_any(vec![expr], mmap))))) {
        (expr, mid, tot)
    } else if (!al_truthy(xae_proper_list_p(expr))) {
        if (symbolp(head(expr)) &&
            al_truthy({
                let hn = string_downcase(head(expr).to_string());
                (mmap.contains_key(hn) && (!lex.contains_key(hn)))
            })) {
            xae_raise(concat("Malformed macro call: improper argument list in ", head(expr).to_string()))
        } else {
            (expr, mid, tot)
        }
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if (!symbolp(hd)) {
            xae_mac_exp_list(expr, mmap, lex, mid, tot, menv, None)
        } else {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                (expr, mid, tot)
            } else if ((hn == "quasiquote") && pairp(args) && tail(args).is_none()) {
                let (v, m1, t1) = xae_mac_exp_qq(head(args), 0, mmap, lex, mid, tot, menv);
                (vec![hd, v], m1, t1)
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) && pairp(args)) {
                let (nb, blex, m1, t1) = xae_mac_exp_let_bnds(head(args), mmap, lex, lex, (hn == "let*"), mid, tot, menv, None);
                let (nbody, m2, t2) = xae_mac_exp_list(tail(args), mmap, blex, m1, t1, menv, None);
                (cons(hd, cons(nb, nbody)), m2, t2)
            } else if (((hn == "bind") || (hn == "mv-let")) && pairp(args) && pairp(tail(args))) {
                let (np, m1, t1) = xae_mac_exp_expr(head(tail(args)), mmap, lex, 0, mid, tot, menv);
                let (nbody, m2, t2) = xae_mac_exp_list(tail(tail(args)), mmap, xae_mac_bind_ps(head(args), lex), m1, t1, menv, None);
                (cons(hd, cons(head(args), cons(np, nbody))), m2, t2)
            } else if ((hn == "lambda") && pairp(args)) {
                let (nbody, m1, t1) = xae_mac_exp_list(tail(args), mmap, xae_mac_bind_ps(head(args), lex), mid, tot, menv, None);
                (cons(hd, cons(head(args), nbody)), m1, t1)
            } else if (hn == "cond") {
                let (ncls, m1, t1) = xae_mac_exp_cond(args, mmap, lex, mid, tot, menv, None);
                (cons(hd, ncls), m1, t1)
            } else if ((hn == "case") && pairp(args)) {
                let (nk, m1, t1) = xae_mac_exp_expr(head(args), mmap, lex, 0, mid, tot, menv);
                let (ncls, m2, t2) = xae_mac_exp_case(tail(args), mmap, lex, m1, t1, menv, None);
                (cons(hd, cons(nk, ncls)), m2, t2)
            } else if ((hn == "match") && pairp(args)) {
                let (ns, m1, t1) = xae_mac_exp_expr(head(args), mmap, lex, 0, mid, tot, menv);
                let (ncls, m2, t2) = xae_mac_exp_match(tail(args), None, mmap, lex, m1, t1, menv, None);
                (cons(hd, cons(ns, ncls)), m2, t2)
            } else if (hn == "recv-match") {
                let (ncls, m1, t1) = xae_mac_exp_match(args, true, mmap, lex, mid, tot, menv, None);
                (cons(hd, ncls), m1, t1)
            } else if ((hn == "->>") && pairp(args)) {
                let (nf, m1, t1) = xae_mac_exp_expr(head(args), mmap, lex, 0, mid, tot, menv);
                let (nsts, m2, t2) = xae_mac_exp_tsteps(tail(args), mmap, lex, m1, t1, menv, None);
                (cons(hd, cons(nf, nsts)), m2, t2)
            } else if (mmap.contains_key(hn) && (!lex.contains_key(hn))) {
                if (step >= 256) {
                    xae_raise(concat("Macro expansion depth limit exceeded in ", hn))
                } else if (head(tot) >= 200000) {
                    xae_raise("Macro expansion count limit exceeded")
                } else {
                    let (ex, gm2) = xae_mac_apply(mmap.get(hn), args, mid, menv, tail(tot));
                    xae_mac_exp_expr(ex, mmap, lex, al_wrap((step + 1)), (mid + 1), cons(al_wrap((head(tot) + 1)), gm2), menv)
                }
            } else {
                let (na, m1, t1) = xae_mac_exp_list(args, mmap, lex, mid, tot, menv, None);
                (cons(hd, na), m1, t1)
            }
        }
    }
}

/// Repeatedly expands a top-level macro call until its head is no longer a macro, enforcing depth/count limits.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_top_mac(f: Val, mmap: Val, step: Val, mid: Val, tot: Val, menv: Val) -> Val {
    if (pairp(f) && symbolp(head(f)) && mmap.contains_key(string_downcase(head(f).to_string()))) {
        let hn = string_downcase(head(f).to_string());
        if (!al_truthy(xae_proper_list_p(f))) {
            xae_raise(concat("Malformed macro call in ", hn))
        } else if (step >= 256) {
            xae_raise(concat("Macro expansion depth limit exceeded in ", hn))
        } else if (head(tot) >= 200000) {
            xae_raise("Macro expansion count limit exceeded")
        } else {
            let (ex, gm2) = xae_mac_apply(mmap.get(hn), tail(f), mid, menv, tail(tot));
            xae_mac_exp_top_mac(ex, mmap, al_wrap((step + 1)), (mid + 1), cons(al_wrap((head(tot) + 1)), gm2), menv)
        }
    } else {
        (f, mid, tot)
    }
}

/// Macro-expands inline refinement predicates on typed (name type pred) parameters.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_params(ps: Val, mmap: Val, lex: Val, mid: Val, tot: Val, menv: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        (reverse(acc), mid, tot)
    } else {
        let p = head(ps);
        if (pairp(p) && (xae_proper_list_len_loop(p, 0) == 3)) {
            let (np, m1, t1) = xae_mac_exp_expr(nth(2, p), mmap, lex, 0, mid, tot, menv);
            xae_mac_exp_params(tail(ps), mmap, lex, m1, t1, menv, cons(vec![head(p), head(tail(p)), np], acc))
        } else {
            xae_mac_exp_params(tail(ps), mmap, lex, mid, tot, menv, cons(p, acc))
        }
    }
}

/// Re-wraps macro-expanded forms emitted inside a module body with __xa_mod_top ownership tags.
pub fn xae_mac_wrap_mtop_onto(own: Val, xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xae_mac_wrap_mtop_onto(own, tail(xs), cons(vec![sym("__xa_mod_top"), own, head(xs)], acc))
    }
}

/// Expands top-level forms (splicing progn outputs, rejecting emitted modules, and expanding defs/laws).
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_exp_top_loop(todo: Val, mmap: Val, mid: Val, tot: Val, menv: Val, acc: Val) -> Val {
    if todo.is_none() {
        (reverse(acc), mid, tot)
    } else {
        let f = head(todo);
        let rem = tail(todo);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "module") {
                xae_raise("Macro expansion cannot emit (module ...) declarations")
            } else if (hn == "defmacro") {
                if (pairp(tail(f)) &&
                    symbolp(head(tail(f))) &&
                    mmap.contains_key(string_downcase(head(tail(f)).to_string()))) {
                    xae_mac_exp_top_loop(rem, mmap, mid, tot, menv, acc)
                } else if (al_truthy(xae_mac_uses_any(vec![f], mmap)) && (xae_proper_list_len_loop(f, 0) >= 4)) {
                    let mlex = xae_mac_bind_ps(nth(2, f), HashMap::new());
                    let (nb, m1, t1) = xae_mac_exp_list(tail(tail(tail(f))), mmap, mlex, mid, tot, menv, None);
                    xae_mac_exp_top_loop(rem, mmap, m1, t1, menv, cons(cons(head(f), cons(head(tail(f)), cons(nth(2, f), nb))), acc))
                } else {
                    xae_mac_exp_top_loop(rem, mmap, mid, tot, menv, cons(f, acc))
                }
            } else if mmap.contains_key(hn) {
                let (ef, m1, t1) = xae_mac_exp_top_mac(f, mmap, 0, mid, tot, menv);
                if (pairp(ef) &&
                    symbolp(head(ef)) &&
                    (string_downcase(head(ef).to_string()) == "progn") &&
                    al_truthy(xae_proper_list_p(ef))) {
                    xae_mac_exp_top_loop(append(tail(ef), rem), mmap, m1, t1, menv, acc)
                } else {
                    xae_mac_exp_top_loop(cons(ef, rem), mmap, m1, t1, menv, acc)
                }
            } else if ((hn == "progn") && al_truthy(xae_proper_list_p(f))) {
                xae_mac_exp_top_loop(append(tail(f), rem), mmap, mid, tot, menv, acc)
            } else if ((hn == "struct") ||
                (hn == "defstruct") ||
                (hn == "data") ||
                (hn == "type") ||
                (hn == "export")) {
                xae_mac_exp_top_loop(rem, mmap, mid, tot, menv, cons(f, acc))
            } else if (!(al_truthy(xae_mac_uses_any(vec![f], mmap)))) {
                xae_mac_exp_top_loop(rem, mmap, mid, tot, menv, cons(f, acc))
            } else if ((hn == "__xa_mod_top") && (xae_proper_list_len_loop(f, 0) == 3)) {
                let own = head(tail(f));
                let inn = nth(2, f);
                let (eout, m1, t1) = xae_mac_exp_top_loop(vec![inn], mmap, mid, tot, menv, None);
                xae_mac_exp_top_loop(rem, mmap, m1, t1, menv, xae_mac_wrap_mtop_onto(own, eout, acc))
            } else if (((hn == "law") || (hn == "bidi-law") || (hn == "verify-theorem")) &&
                (xae_proper_list_len_loop(f, 0) == 5)) {
                let lex = xae_mac_bind_ps(nth(2, f), HashMap::new());
                let (e1, m1, t1) = xae_mac_exp_expr(nth(3, f), mmap, lex, 0, mid, tot, menv);
                let (e2, m2, t2) = xae_mac_exp_expr(nth(4, f), mmap, lex, 0, m1, t1, menv);
                xae_mac_exp_top_loop(rem, mmap, m2, t2, menv, cons(vec![head(f), head(tail(f)), nth(2, f), e1, e2], acc))
            } else if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                pairp(tail(f)) &&
                pairp(tail(tail(f))) &&
                pairp(tail(tail(tail(f))))) {
                let ps = nth(2, f);
                let lex = xae_mac_bind_ps(ps, HashMap::new());
                let after = tail(tail(tail(f)));
                let has_ret = (
                    pairp(after) &&
                    (
                        symbolp(head(after)) &&
                        (
                            (string_downcase(head(after).to_string()) == "->") &&
                            (pairp(tail(after)) && pairp(tail(tail(after))))
                        )
                    )
                );
                let after1 = (if al_truthy(has_ret) { tail(tail(after)) } else { after });
                let has_cap = if pairp(after1) {
                    (if pairp(tail(after1)) { xae_mac_cap_spec_p(head(after1)) } else { None })
                } else {
                    None
                };
                let body = (if al_truthy(has_cap) { tail(after1) } else { after1 });
                let (nps, m0, t0) = xae_mac_exp_params(ps, mmap, lex, mid, tot, menv, None);
                let (nret, m1, t1) = if (al_truthy(has_ret) &&
        pairp(head(tail(after))) &&
        (xae_proper_list_len_loop(head(tail(after)), 0) == 2) &&
        pairp(head(tail(head(tail(after)))))) {
    {
        let (rp, mr, tr) = xae_mac_exp_expr(head(tail(head(tail(after)))), mmap, map_put(lex, "result", true), 0, m0, t0, menv);
        (vec![head(head(tail(after))), rp], mr, tr)
    }
} else {
    ((if al_truthy(has_ret) { head(tail(after)) } else { None }), m0, t0)
};
                let (nb, m2, t2) = xae_mac_exp_list(body, mmap, lex, m1, t1, menv, None);
                let wcap = (if al_truthy(has_cap) { cons(head(after1), nb) } else { nb });
                let wret = (if al_truthy(has_ret) { cons(head(after), cons(nret, wcap)) } else { wcap });
                let nf = cons(head(f), cons(head(tail(f)), cons(nps, wret)));
                xae_mac_exp_top_loop(rem, mmap, m2, t2, menv, cons(nf, acc))
            } else {
                let (ef, m1, t1) = xae_mac_exp_expr(f, mmap, HashMap::new(), 0, mid, tot, menv);
                xae_mac_exp_top_loop(rem, mmap, m1, t1, menv, cons(ef, acc))
            }
        } else {
            xae_mac_exp_top_loop(rem, mmap, mid, tot, menv, cons(f, acc))
        }
    }
}

/// Checks whether a def/defun carries a capability annotation so impure helpers are excluded from the macro env.
pub fn xae_mac_def_has_cap_p(f: Val) -> Val {
    let after = tail(tail(tail(f)));
    let has_ret = (
        pairp(after) &&
        (
            symbolp(head(after)) &&
            (
                (string_downcase(head(after).to_string()) == "->") &&
                (pairp(tail(after)) && pairp(tail(tail(after))))
            )
        )
    );
    let after1 = (if al_truthy(has_ret) { tail(tail(after)) } else { after });
    if pairp(after1) {
        (if pairp(tail(after1)) { xae_mac_cap_spec_p(head(after1)) } else { None })
    } else {
        None
    }
}

/// Single pass marking helper functions as blocked if they reference any currently blocked macro or helper.
pub fn xae_mac_blocked_pass(forms: Val, blocked: Val, changed: Val) -> Val {
    if forms.is_none() {
        cons(blocked, changed)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f)) && (!xae_def_hdr_name(head(tail(f))).is_none())) {
            let hn = string_downcase(head(f).to_string());
            if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                pairp(tail(tail(f))) &&
                pairp(tail(tail(tail(f))))) {
                let nm = string_downcase(xae_def_hdr_name(head(tail(f))).to_string());
                let hlex = xae_mac_bind_ps(nth(2, f), HashMap::new());
                if ((!blocked.contains_key(nm)) &&
                    al_truthy(xae_mac_uses_code(xae_mac_push_lex(tail(tail(tail(f))), hlex, None), blocked))) {
                    xae_mac_blocked_pass(tail(forms), map_put(blocked, nm, true), true)
                } else {
                    xae_mac_blocked_pass(tail(forms), blocked, changed)
                }
            } else {
                xae_mac_blocked_pass(tail(forms), blocked, changed)
            }
        } else {
            xae_mac_blocked_pass(tail(forms), blocked, changed)
        }
    }
}

/// Computes the transitive closure of definitions depending on active macros so wave expansion orders dependencies.
pub fn xae_mac_blocked_closure(forms: Val, blocked: Val) -> Val {
    let r = xae_mac_blocked_pass(forms, blocked, None);
    if al_truthy(tail(r)) {
        xae_mac_blocked_closure(forms, head(r))
    } else {
        head(r)
    }
}

/// Evaluates a pure helper or type form into the sandboxed macro env, skipping forms that depend on unexpanded macro types.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_try_eval(f: Val, menv: Val) -> Val {
    let res = catch_return(|| {
        let (_v, ng) = xae_eval(f, menv);
        cons(xae_ok_sentinel, ng)
    });
    if (pairp(res) && al_eq(head(res), xae_ok_sentinel)) {
        tail(res)
    } else {
        menv
    }
}

/// Registers unblocked defmacros and evaluates unblocked pure helpers/types into the sandboxed macro environment.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_prep_wave(forms: Val, blocked: Val, menv: Val, mmap: Val) -> Val {
    if forms.is_none() {
        (menv, mmap)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "defmacro") {
                let mname = string_downcase(head(tail(f)).to_string());
                let raw_body = tail(tail(tail(f)));
                let body0 = (if tail(raw_body).is_none() { head(raw_body) } else { cons(sym("progn"), raw_body) });
                let mlex = xae_mac_bind_ps(nth(2, f), HashMap::new());
                if al_truthy(xae_mac_uses_code(vec![cons(body0, mlex)], blocked)) {
                    xae_mac_prep_wave(tail(forms), blocked, menv, mmap)
                } else {
                    let _nx = xae_mac_chk_no_xam(vec![f]);
                    let ps = xae_mac_parse_params(nth(2, f), HashMap::new(), None, mname);
                    let body1 = xae_mac_rw_gs(body0, None, 0);
                    xae_mac_prep_wave(tail(forms), blocked, menv, map_put(mmap, mname, vec![mname, head(ps), tail(ps), body1, xae_mac_mg_ids(vec![body0], None)]))
                }
            } else if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
                let fnm = (if pairp(tail(f)) { xae_def_hdr_name(head(tail(f))) } else { None });
                let nm = (if (!fnm.is_none()) { string_downcase(fnm.to_string()) } else { "" });
                if (al_truthy(xae_mac_xam_pfx_p(nm)) ||
                    al_truthy(xae_mac_def_has_cap_p(f)) ||
                    (pairp(tail(tail(f))) &&
                        pairp(tail(tail(tail(f)))) &&
                        al_truthy(xae_mac_uses_code(xae_mac_push_lex(tail(tail(tail(f))), xae_mac_bind_ps(nth(2, f), HashMap::new()), None), blocked)))) {
                    xae_mac_prep_wave(tail(forms), blocked, menv, mmap)
                } else {
                    xae_mac_prep_wave(tail(forms), blocked, xae_mac_try_eval(f, menv), mmap)
                }
            } else if ((hn == "struct") || (hn == "defstruct") || (hn == "data") || (hn == "type")) {
                if al_truthy(xae_mac_uses_code(vec![cons(f, HashMap::new())], blocked)) {
                    xae_mac_prep_wave(tail(forms), blocked, menv, mmap)
                } else {
                    xae_mac_prep_wave(tail(forms), blocked, xae_mac_try_eval(f, menv), mmap)
                }
            } else {
                xae_mac_prep_wave(tail(forms), blocked, menv, mmap)
            }
        } else {
            xae_mac_prep_wave(tail(forms), blocked, menv, mmap)
        }
    }
}

/// Rejects programs that define the same symbol as both a function and a defmacro.
pub fn xae_mac_chk_fn_clash(forms: Val, mset: Val) -> Val {
    if (!pairp(forms)) {
        true
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f)) && (!xae_def_hdr_name(head(tail(f))).is_none())) {
            let hn = string_downcase(head(f).to_string());
            let nm = string_downcase(xae_def_hdr_name(head(tail(f))).to_string());
            if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                mset.contains_key(nm)) {
                xae_raise(concat("Name defined as both a function and a macro: ", nm))
            } else {
                xae_mac_chk_fn_clash(tail(forms), mset)
            }
        } else {
            xae_mac_chk_fn_clash(tail(forms), mset)
        }
    }
}

/// Iterates multi-wave macro expansion (up to 16 meta-passes) until no defmacro forms remain or a cycle is detected.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_mac_run_waves(forms: Val, start_id: Val, pass_num: Val) -> Val {
    if (!al_truthy(xae_has_defmacro_p(forms))) {
        forms
    } else if (pass_num >= 16) {
        xae_raise("Macro expansion meta-pass limit exceeded (max 16)")
    } else {
        let all_mset = xae_mac_collect_set(forms, HashMap::new());
        let _clash = xae_mac_chk_fn_clash(forms, all_mset);
        let blocked = xae_mac_blocked_closure(forms, all_mset);
        let menv0 = xae_make_pure_env();
        let menv1 = xae_genv_with_structs(menv0, xae_prescan_type_decls_soft(forms, xae_genv_structs(menv0)));
        let (menv, mmap) = xae_mac_prep_wave(forms, blocked, menv1, HashMap::new());
        if (mmap.len() == 0) {
            xae_raise("Macro dependency cycle: no defmacro can expand without another active defmacro")
        } else {
            let (nforms, nid, _tot) = xae_mac_exp_top_loop(forms, mmap, start_id, cons(0, xae_mac_mg_collect(vec![forms], HashMap::new())), menv, None);
            xae_mac_run_waves(nforms, nid, al_wrap((pass_num + 1)))
        }
    }
}

/// Pre-macro privacy audit checking that no form (including defmacro bodies) references another module's private symbols.
pub fn xae_mod_chk_all_privs_pre(forms: Val, privmap: Val) -> Val {
    if ((privmap.len() == 0) || forms.is_none()) {
        true
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "__xa_mod_top") &&
                pairp(tail(f)) &&
                pairp(tail(tail(f))) &&
                tail(tail(tail(f))).is_none()) {
                xae_mod_chk_priv_stk(vec![nth(2, f)], privmap, head(tail(f)));
                xae_mod_chk_all_privs_pre(tail(forms), privmap)
            } else if (((hn == "def") ||
                    (hn == "defun") ||
                    (hn == "def-") ||
                    (hn == "defun-local") ||
                    (hn == "defmacro")) &&
                pairp(tail(f)) &&
                (!xae_def_hdr_name(head(tail(f))).is_none())) {
                xae_mod_chk_priv_stk(tail(tail(f)), privmap, xae_mod_priv_of_fn(xae_def_hdr_name(head(tail(f))).to_string()));
                xae_mod_chk_all_privs_pre(tail(forms), privmap)
            } else if ((hn == "type") && pairp(tail(f)) && (!xae_def_hdr_name(head(tail(f))).is_none())) {
                xae_mod_chk_priv_stk(tail(tail(f)), privmap, xae_mod_priv_of_fn(xae_def_hdr_name(head(tail(f))).to_string()));
                xae_mod_chk_all_privs_pre(tail(forms), privmap)
            } else if ((hn == "struct") || (hn == "defstruct") || (hn == "data")) {
                xae_mod_chk_all_privs_pre(tail(forms), privmap)
            } else {
                xae_mod_chk_priv_stk(vec![f], privmap, None);
                xae_mod_chk_all_privs_pre(tail(forms), privmap)
            }
        } else {
            xae_mod_chk_priv_stk(vec![f], privmap, None);
            xae_mod_chk_all_privs_pre(tail(forms), privmap)
        }
    }
}

/// Normalize f64 literals in code position -> (quote <f64>) before macro expansion
/// (matching the compiler's xa-norm-vec-lits AST view while keeping vecp as vecp).
/// Iteratively scans an AST to check whether any f64 literal is present before running normalization.
pub fn xae_nfl_has_f64(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        if pairp(x) {
            xae_nfl_has_f64(cons(head(x), cons(tail(x), tail(stk))))
        } else if vecp(x) {
            xae_nfl_has_f64(xae_push_vec_work(x, al_wrap((x.len() - 1)), tail(stk)))
        } else if f64p(x) {
            true
        } else {
            xae_nfl_has_f64(tail(stk))
        }
    }
}

/// Pushes vector elements in index order paired with their normalization mode onto the iterative f64-literal stack.
pub fn xae_nfl_push_vec_elems(v: Val, i: Val, mode: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        xae_nfl_push_vec_elems(v, al_wrap((i - 1)), mode, cons(cons(mode, al_at(v, i)), acc))
    }
}

/// Collects pair-chain elements in reverse order for iterative f64-literal AST traversal.
pub fn xae_nfl_rev_kids(x: Val, acc: Val) -> Val {
    if pairp(x) {
        xae_nfl_rev_kids(tail(x), cons(head(x), acc))
    } else {
        acc
    }
}

/// Pushes reversed list children onto the f64-literal normalization stack with distinct modes for positions 0, 1, and >=2.
pub fn xae_nfl_pk3(rev: Val, i: Val, ma: Val, mb: Val, mc: Val, stk: Val) -> Val {
    if rev.is_none() {
        stk
    } else {
        xae_nfl_pk3(tail(rev), al_wrap((i - 1)), ma, mb, mc, cons(cons((if (i == 0) { ma } else { (if (i == 1) { mb } else { mc }) }), head(rev)), stk))
    }
}

/// Counts cons cells along the spine of a possibly improper list for iterative f64-literal reconstruction.
pub fn xae_nfl_list_len(x: Val, n: Val) -> Val {
    if pairp(x) {
        xae_nfl_list_len(tail(x), al_wrap((n + 1)))
    } else {
        n
    }
}

/// Returns the terminating tail (nil or dotted cdr) of a pair chain for f64-literal reconstruction.
pub fn xae_nfl_list_tail(x: Val) -> Val {
    if pairp(x) {
        xae_nfl_list_tail(tail(x))
    } else {
        x
    }
}

/// Pops n reconstructed child values from a value stack onto a target tail (list or dotted atom).
pub fn xae_nfl_pop_n(n: i64, vals: Vec<Val>, acc: Val) -> (Val, Val) {
    if (n == 0) {
        cons(acc, vals)
    } else {
        xae_nfl_pop_n(al_wrap((n - 1)), tail(vals), cons(head(vals), acc))
    }
}

/// Wraps an f64 literal as (quote x) in code position, leaves it bare in quoted data, and rejects it as a case key.
pub fn xae_nfl_f64_atom(kind: Val, x: Val) -> Val {
    if (kind == 4) {
        x
    } else if (kind == 6) {
        xae_raise("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)")
    } else {
        vec![sym("quote"), x]
    }
}

/// Keeps case-key rejection mode inside vectors while treating all other vector contents as quoted data.
pub fn xae_nfl_vec_mode(kind: Val) -> Val {
    if (kind == 6) {
        kind
    } else {
        4
    }
}

/// Selects child traversal modes (code, quoted data, case clause, case key) based on parent mode and head symbol.
pub fn xae_nfl_modes(kind: Val, hn: Val) -> Val {
    if (kind == 4) {
        vec![4, 4, 4]
    } else if (kind == 6) {
        vec![6, 6, 6]
    } else if (kind == 5) {
        vec![6, 1, 1]
    } else if (hn == "quote") {
        vec![1, 4, 4]
    } else if (hn == "case") {
        vec![1, 1, 5]
    } else if (hn == "__xa_vec_lit") {
        vec![4, 4, 4]
    } else {
        vec![1, 1, 1]
    }
}

/// Expands a pair node into child work items and a reconstruction frame on the iterative f64-literal normalizer stack.
pub fn xae_nfl_visit_pair(kind: Val, x: Val, stk: Val, vals: Val) -> Val {
    let n = xae_nfl_list_len(x, 0);
    let tl = xae_nfl_list_tail(x);
    let hn = (if symbolp(head(x)) { string_downcase(head(x).to_string()) } else { "" });
    let md = xae_nfl_modes(kind, hn);
    let stk1 = if ((!tl.is_none()) && ((kind == 4) || ((kind == 6) && f64p(tl)))) {
        cons(cons(nth(2, md), tl), cons(cons(7, n), stk))
    } else {
        cons(cons(2, cons(n, tl)), stk)
    };
    xae_nfl_loop(xae_nfl_pk3(xae_nfl_rev_kids(x, None), al_wrap((n - 1)), head(md), nth(1, md), nth(2, md), stk1), vals)
}

/// Dispatches a single node (pair, vector, f64, or other atom) during iterative f64-literal normalization.
pub fn xae_nfl_visit(kind: Val, x: Val, stk: Val, vals: Val) -> Val {
    if pairp(x) {
        xae_nfl_visit_pair(kind, x, stk, vals)
    } else if vecp(x) {
        let n = x.len();
        xae_nfl_loop(xae_nfl_push_vec_elems(x, al_wrap((n - 1)), xae_nfl_vec_mode(kind), cons(cons(3, n), stk)), vals)
    } else if f64p(x) {
        xae_nfl_loop(stk, cons(xae_nfl_f64_atom(kind, x), vals))
    } else {
        xae_nfl_loop(stk, cons(x, vals))
    }
}

/// Iterative stack machine normalizing code-position f64 literals to (quote <f64>) and rejecting float case keys.
pub fn xae_nfl_loop(stk: Val, vals: Val) -> Val {
    if stk.is_none() {
        head(vals)
    } else {
        let fr = head(stk);
        let kind = head(fr);
        let x = tail(fr);
        if (kind == 2) {
            let pr = xae_nfl_pop_n(head(x), vals, tail(x));
            xae_nfl_loop(tail(stk), cons(head(pr), tail(pr)))
        } else if (kind == 3) {
            let pr = xae_nfl_pop_n(x, vals, None);
            xae_nfl_loop(tail(stk), cons(apply(vec, head(pr)), tail(pr)))
        } else if (kind == 7) {
            let pr = xae_nfl_pop_n(x, tail(vals), head(vals));
            xae_nfl_loop(tail(stk), cons(head(pr), tail(pr)))
        } else {
            xae_nfl_visit(kind, x, tail(stk), vals)
        }
    }
}

/// Fast-path entry normalizing code-position f64 literals only when the program actually contains an f64 value.
pub fn xae_norm_f64_lits(forms: Val) -> Val {
    if al_truthy(xae_nfl_has_f64(vec![forms])) {
        xae_nfl_loop(vec![cons(1, forms)], None)
    } else {
        forms
    }
}

/// macro-time helper copies only serve the macro expansion: drop them from the expanded program
pub fn xae_mh_copy_form_p(f: Val) -> Val {
    let fnm = if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
        xae_def_hdr_name(head(tail(f)))
    } else {
        None
    };
    if (!fnm.is_none()) {
        if al_truthy({
                let hn = string_downcase(head(f).to_string());
                ((hn == "def") || ((hn == "defun") || ((hn == "def-") || (hn == "defun-local"))))
            }) {
            (string_find(string_downcase(fnm.to_string()), "/__xa_mh_", 0) >= 0)
        } else {
            None
        }
    } else {
        None
    }
}

/// Strips temporary /__xa_mh_* macro-time helper copies out of the form list after macro expansion completes.
pub fn xae_mh_strip_loop(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else if al_truthy(xae_mh_copy_form_p(head(forms))) {
        xae_mh_strip_loop(tail(forms), acc)
    } else {
        xae_mh_strip_loop(tail(forms), cons(head(forms), acc))
    }
}

/// Full program pipeline: normalize f64 lits, prevalidate, expand modules & macros, enforce privacy, prescan types, and eval.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_eval_program(forms0: Val, genv: Val) -> Val {
    let forms = xae_norm_f64_lits(forms0);
    let _nxam = (if al_truthy(xae_has_defmacro_p(forms)) { xae_mac_chk_no_xam(forms) } else { true });
    let hasmac = xae_has_defmacro_p(forms);
    let _pv0 = (if al_truthy(hasmac) { xae_pvi_forms(forms) } else { xae_prevalidate(forms) });
    let hasm = xae_mod_has_forms_p(forms);
    let mpr = if al_truthy(hasm) {
        xae_expand_modules_with_privs(forms)
    } else {
        cons(forms, HashMap::new())
    };
    let expanded0 = head(mpr);
    let privmap = tail(mpr);
    let _pchk0 = (if al_truthy(hasm) { xae_mod_chk_all_privs_pre(expanded0, privmap) } else { true });
    let expanded1 = if al_truthy(xae_has_defmacro_p(expanded0)) {
        xae_mac_run_waves(expanded0, (xae_mac_max_mg(vec![expanded0], 0) + 1), 0)
    } else {
        expanded0
    };
    let expanded = if al_truthy(hasm) {
        xae_mod_enforce_privs_loop(xae_mh_strip_loop(expanded1, None), privmap, None)
    } else {
        expanded1
    };
    let _pv1 = (if al_truthy(hasmac) { xae_prevalidate(expanded) } else { true });
    let smap1 = xae_prescan_type_decls_loop(expanded, xae_genv_structs(genv));
    let _tchk = xae_validate_top_types(expanded, smap1);
    let g1 = xae_genv_with_structs(genv, smap1);
    xae_eval_forms_loop(expanded, g1, None)
}

/// Builtin handler for xa-jit-call evaluating forms in a fresh isolated env and invoking only a newly defined user closure.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_b_xa_jit_call(args: Val, genv: Val) -> Val {
    xae_arity3(args, "xa-jit-call");
    let forms = head(args);
    let fn_name = xae_expect_str(head(tail(args)), "xa-jit-call");
    let call_args = nth(2, args);
    xae_check_proper_list(forms, "xa-jit-call");
    xae_check_proper_list(call_args, "xa-jit-call");
    let jit_env0 = xae_genv_with_nest_try(xae_genv_with_try_depth(xae_make_env(), xae_genv_try_depth(genv)), xae_genv_nest_try(genv));
    let fn_sym = string_to_symbol(fn_name);
    let bm0 = xae_genv_bindings(jit_env0);
    let pre_val = al_map_get_or(bm0, fn_sym, xae_ok_sentinel);
    let (_res, jit_env1) = xae_eval_program(forms, jit_env0);
    let bm1 = xae_genv_bindings(jit_env1);
    if (!bm1.contains_key(fn_sym)) {
        xae_raise(concat("Unknown user function in xa-jit-call: ", fn_name))
    } else {
        let fn_ = bm1.get(fn_sym);
        if (al_eq(fn_, pre_val) ||
            (!al_truthy(functionp(fn_))) ||
            (!(al_eq(al_at(fn_(), 0), sym("xae-clo"))))) {
            xae_raise(concat("Unknown user function in xa-jit-call: ", fn_name))
        } else {
            let (cres, _jit_env2) = xae_apply_tail(fn_, call_args, jit_env1);
            xae_single(cres)
        }
    }
}

/// Builtin handler for sys-exec validating a non-empty string argv list and string stdin before executing.
// !caps: !exec
pub fn xae_b_sys_exec(args: Val, genv: Val) -> Val {
    xae_arity2(args, "sys-exec");
    let argv = head(args);
    let stdin_s = xae_expect_str(head(tail(args)), "sys-exec");
    if (!pairp(argv)) {
        xae_raise("sys-exec expects non-empty argv list")
    } else {
        xae_check_str_list(argv, "sys-exec");
        sys_exec(argv, stdin_s)
    }
}

/// Builtin handler for proc-spawn delegating argv validation to the host runtime so every error message (Expected pair,
/// Expected string, NUL byte, >256 args) is byte-identical to the compiled backends.
// !caps: !exec
pub fn xae_b_proc_spawn(args: Val, genv: Val) -> Val {
    proc_spawn(xae_arity1(args, "proc-spawn"))
}

/// Builtin handler for proc-write delegating to the host runtime, which validates the handle before the data argument
/// exactly like the compiled backends (binary-safe string write, or nil to close the child's stdin).
// !caps: !exec
pub fn xae_b_proc_write(args: Val, genv: Val) -> Val {
    xae_arity2(args, "proc-write");
    proc_write(head(args), head(tail(args)))
}

/// Builtin handler for proc-read-line reading one dynamic newline-delimited line from child stdout.
// !caps: !exec
pub fn xae_b_proc_read_line(args: Val, genv: Val) -> Val {
    let h = xae_arity1(args, "proc-read-line");
    proc_read_line(h)
}

/// Builtin handler for proc-wait closing stdin, draining stdout to EOF, reaping the child, and returning normalized exit status.
// !caps: !exec
pub fn xae_b_proc_wait(args: Val, genv: Val) -> Val {
    let h = xae_arity1(args, "proc-wait");
    proc_wait(h)
}

/// Sequentially evaluates pmap over a proper list under the non-tail task barrier, preserving compiled error parity.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_pmap_loop(fn_: Val, xs: Val, genv: Val, acc: Val) -> Val {
    if xs.is_none() {
        (reverse(acc), genv)
    } else if pairp(xs) {
        let (v, ng) = xae_apply_task_nt(fn_, vec![head(xs)], genv);
        xae_pmap_loop(fn_, tail(xs), ng, cons(v, acc))
    } else {
        xae_raise("pmap expects proper list")
    }
}

/// Builtin handler for pmap validating a callable function (excluding futures) and mapping over a proper list.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_b_pmap(args: Val, genv: Val) -> Val {
    xae_arity2(args, "pmap");
    let fn_ = head(args);
    let xs = head(tail(args));
    if ((!al_truthy(functionp(fn_))) || al_truthy(xae_futurep(fn_))) {
        xae_raise("Not callable")
    } else {
        xae_pmap_loop(fn_, xs, genv, None)
    }
}

/// Builtin handler for force evaluating a future thunk under the task barrier and memoizing the result by future id.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_b_force(args: Val, genv: Val) -> Val {
    let f = xae_arity1(args, "force");
    if al_truthy(xae_futurep(f)) {
        let desc = f();
        let thunk = al_at(desc, 1);
        let fid = al_vec_get_or(desc, 2, -1);
        let fc = xae_genv_fcache(genv);
        let cmap = tail(fc);
        if ((fid >= 0) && cmap.contains_key(fid)) {
            (cmap.get(fid), genv)
        } else {
            let (v, ng) = xae_apply_task(thunk, None, genv);
            let sv = xae_single(v);
            let fc2 = xae_genv_fcache(ng);
            let ng2 = if (fid >= 0) {
                xae_genv_with_fcache(ng, cons(head(fc2), map_put(tail(fc2), fid, sv)))
            } else {
                ng
            };
            (sv, ng2)
        }
    } else {
        xae_raise(concat("force expects future, got ", xae_format_sexp(f)))
    }
}

/// Maps a callable across vector elements under the task barrier, returning a new immutable vector.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_pmap_vec_loop(fn_: Val, v: Val, i: Val, n: Val, genv: Val, acc: Val) -> Val {
    if (i >= n) {
        (apply(vec, reverse(acc)), genv)
    } else {
        let (val, ng) = xae_apply_task(fn_, vec![al_at(v, i)], genv);
        xae_pmap_vec_loop(fn_, v, al_wrap((i + 1)), n, ng, cons(xae_single(val), acc))
    }
}

/// Builtin handler for pmap-vec validating callable and vector arguments before running task-isolated mapping.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_b_pmap_vec(args: Val, genv: Val) -> Val {
    xae_arity2(args, "pmap-vec");
    let fn_ = head(args);
    let v = xae_expect_vec(head(tail(args)), "pmap-vec");
    if ((!al_truthy(functionp(fn_))) || al_truthy(xae_futurep(fn_))) {
        xae_raise("Not callable")
    } else {
        xae_pmap_vec_loop(fn_, v, 0, v.len(), genv, None)
    }
}

/// Evaluates one pfold element by applying fn then combine under the task barrier.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_pfold_step(fn_: Val, combine: Val, el: Val, acc: Val, genv: Val) -> Val {
    let (mapped, ng1) = xae_apply_task(fn_, vec![el], genv);
    let (nacc, ng2) = xae_apply_task(combine, vec![acc, xae_single(mapped)], ng1);
    (xae_single(nacc), ng2)
}

/// Folds a proper list left-to-right with xae-pfold-step under the task barrier.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_pfold_list_loop(fn_: Val, combine: Val, xs: Val, acc: Val, genv: Val) -> Val {
    if xs.is_none() {
        (acc, genv)
    } else if pairp(xs) {
        let (nacc, ng) = xae_pfold_step(fn_, combine, head(xs), acc, genv);
        xae_pfold_list_loop(fn_, combine, tail(xs), nacc, ng)
    } else {
        xae_raise("pfold expects proper list")
    }
}

/// Reads element i from a generic or packed typed vector (vec, i64, f64, f32, i32, u8) for pfold.
pub fn xae_pfold_elem(coll: Val, kind: Val, i: Val) -> Val {
    let __xar_case_k = kind;
    if __xar_case_k == sym("vec") {
        al_at(coll, i)
    } else if __xar_case_k == sym("i64") {
        al_vec_ref(coll, i)
    } else if __xar_case_k == sym("f64") {
        al_vec_ref(coll, i)
    } else if __xar_case_k == sym("f32") {
        al_vec_ref(coll, i)
    } else if __xar_case_k == sym("i32") {
        al_vec_ref(coll, i)
    } else {
        al_vec_ref(coll, i)
    }
}

/// Folds a contiguous chunk [i, n) of an indexed collection using xae-pfold-step.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_pfold_idx_loop(fn_: Val, combine: Val, coll: Val, kind: Val, i: Val, n: Val, acc: Val, genv: Val) -> Val {
    if (i >= n) {
        (acc, genv)
    } else {
        let (nacc, ng) = xae_pfold_step(fn_, combine, xae_pfold_elem(coll, kind, i), acc, genv);
        xae_pfold_idx_loop(fn_, combine, coll, kind, al_wrap((i + 1)), n, nacc, ng)
    }
}

/// Computes the chunk count floor(n/32) clamped to [1, 4096], matching the compiled runtime's pfold reduction tree.
pub fn xae_pfold_k(n: Val) -> Val {
    let k = al_div(n, 32);
    if (k < 1) {
        1
    } else if (k > 4096) {
        4096
    } else {
        k
    }
}

/// Reduces chunks independently from init and merges chunk totals with combine to mirror compiled pfold associativity.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_pfold_chunks(fn_: Val, combine: Val, init: Val, coll: Val, kind: Val, n: Val, k: Val, j: Val, lo: Val, total: Val, genv: Val) -> Val {
    if (j >= k) {
        (total, genv)
    } else {
        let hi = al_div(((j + 1) * n), k);
        let (r, g1) = xae_pfold_idx_loop(fn_, combine, coll, kind, lo, hi, init, genv);
        if (j == 0) {
            xae_pfold_chunks(fn_, combine, init, coll, kind, n, k, (j + 1), hi, r, g1)
        } else {
            let (nt, g2) = xae_apply_task(combine, vec![total, xae_single(r)], g1);
            xae_pfold_chunks(fn_, combine, init, coll, kind, n, k, (j + 1), hi, xae_single(nt), g2)
        }
    }
}

/// Dispatches chunked pfold reduction over an indexed collection, returning init directly when empty.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_pfold_run(fn_: Val, combine: Val, init: Val, coll: Val, kind: Val, n: Val, genv: Val) -> Val {
    if (n <= 0) {
        (init, genv)
    } else {
        xae_pfold_chunks(fn_, combine, init, coll, kind, n, xae_pfold_k(n), 0, 0, None, genv)
    }
}

/// Builtin handler for pfold validating callables and dispatching across vec, packed vectors, and proper lists.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_b_pfold(args: Val, genv: Val) -> Val {
    xae_arity4(args, "pfold");
    let fn_ = head(args);
    let combine = head(tail(args));
    let init = nth(2, args);
    let coll = nth(3, args);
    if ((!al_truthy(functionp(fn_))) || al_truthy(xae_futurep(fn_))) {
        xae_raise("Not callable")
    } else if ((!al_truthy(functionp(combine))) || al_truthy(xae_futurep(combine))) {
        xae_raise("Not callable")
    } else if vecp(coll) {
        xae_pfold_run(fn_, combine, init, coll, sym("vec"), coll.len(), genv)
    } else if i64_vecp(coll) {
        xae_pfold_run(fn_, combine, init, coll, sym("i64"), coll.len(), genv)
    } else if f32_vecp(coll) {
        xae_pfold_run(fn_, combine, init, coll, sym("f32"), coll.len(), genv)
    } else if i32_vecp(coll) {
        xae_pfold_run(fn_, combine, init, coll, sym("i32"), coll.len(), genv)
    } else if u8_vecp(coll) {
        xae_pfold_run(fn_, combine, init, coll, sym("u8"), coll.len(), genv)
    } else if f64_vecp(coll) {
        xae_pfold_run(fn_, combine, init, coll, sym("f64"), coll.len(), genv)
    } else if (coll.is_none() || pairp(coll)) {
        xae_check_proper_list(coll, "pfold");
        xae_pfold_run(fn_, combine, init, apply(vec, coll), sym("vec"), coll.len(), genv)
    } else {
        xae_raise(concat("pfold expects vec, packed vec, or proper list, got ", xae_format_sexp(coll)))
    }
}

/// Scan only after native-style fixnum checks (scanner positions are clamped, not bounds-checked).
pub fn xae_b_byte_scan(args: Val, name: Val, op: Val) -> Val {
    xae_arity2(args, name);
    let s = xae_expect_str(head(args), name);
    let i = head(tail(args));
    if (numberp(i) && al_truthy(xae_fix61p(i))) {
        op(s, i)
    } else {
        xae_raise("Index out of bounds")
    }
}

/// Dispatch the ASCII-whitespace scanner with native offset errors.
pub fn xae_b_bytes_skip_ws(args: Val, genv: Val) -> Val {
    xae_b_byte_scan(args, "bytes-skip-ws", bytes_skip_ws)
}

/// Dispatch the atom-delimiter scanner with native offset errors.
pub fn xae_b_bytes_scan_atom(args: Val, genv: Val) -> Val {
    xae_b_byte_scan(args, "bytes-scan-atom", bytes_scan_atom)
}

/// Check both fixnum arguments before searching; a valid fixnum needle is masked to a byte.
pub fn xae_b_bytes_find_byte(args: Val, genv: Val) -> Val {
    xae_arity3(args, "bytes-find-byte");
    let s = xae_expect_str(head(args), "bytes-find-byte");
    let i = head(tail(args));
    let b = nth(2, args);
    if (numberp(i) && al_truthy(xae_fix61p(i)) && numberp(b) && al_truthy(xae_fix61p(b))) {
        bytes_find_byte(s, i, b)
    } else {
        xae_raise("Index out of bounds")
    }
}

/// Builtin handler for slice validating string/slice bounds (0 <= start <= end <= len) before creating a sub-slice.
pub fn xae_b_slice(args: Val, genv: Val) -> Val {
    xae_arity3(args, "slice");
    let src = head(args);
    let n = (if stringp(src) { src.len() } else { (if al_truthy(slicep(src)) { src.len() } else { xae_raise("Expected string") }) });
    let st = xae_expect_int(head(tail(args)), "slice");
    let en = xae_expect_int(nth(2, args), "slice");
    if ((st < 0) || (st > en) || (en > n)) {
        xae_raise("Index out of bounds")
    } else {
        (&src[st..en] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Builtin handler for slice-eq comparing byte contents of any combination of strings and slices.
pub fn xae_b_slice_eq(args: Val, genv: Val) -> Val {
    xae_arity2(args, "slice-eq");
    let a = head(args);
    let b = head(tail(args));
    if ((stringp(a) || al_truthy(slicep(a))) && (stringp(b) || al_truthy(slicep(b)))) {
        slice_eq(a, b)
    } else {
        xae_raise("Expected string")
    }
}

/// Validates that a value is a proper list of cons pairs for map-from-pairs.
pub fn xae_check_alist(xs: Val, who: Val) -> Val {
    if xs.is_none() {
        true
    } else if (pairp(xs) && pairp(head(xs))) {
        xae_check_alist(tail(xs), who)
    } else {
        xae_raise(concat(who, ": expected proper list of pairs"))
    }
}

/// Builtin handler for map-from-pairs returning an empty map for non-list inputs and validating alists otherwise.
pub fn xae_b_map_from_pairs(args: Val, genv: Val) -> Val {
    let ps = xae_arity1(args, "map-from-pairs");
    if (ps.is_none() || pairp(ps)) {
        xae_check_alist(ps, "map-from-pairs");
        map_from_pairs(ps)
    } else {
        HashMap::new()
    }
}

/// Validates a proper list of f64 or integer values for f64-vec-from-list.
pub fn xae_check_f64num_list(xs: Val, who: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xae_expect_f64num(head(xs), who);
        xae_check_f64num_list(tail(xs), who)
    } else {
        xae_raise("Expected pair")
    }
}

/// Validates that a builtin argument is a packed f64-vec.
pub fn xae_expect_f64vec(v: Val, name: Val) -> Val {
    if f64_vecp(v) {
        v
    } else {
        xae_raise(concat("f64-vec operation expects an f64-vec, got ", xae_type_name(v)))
    }
}

/// Builtin handler for f64-vec-from-list checking numeric list elements before constructing a packed f64-vec.
pub fn xae_b_f64_vec_from_list(args: Val, genv: Val) -> Val {
    let xs = xae_arity1(args, "f64-vec-from-list");
    xae_check_f64num_list(xs, "f64-vec-from-list");
    xs.clone()
}

/// Builtin handler for f64-vec-axpy verifying scalar f64 and matching vector lengths before computing a*x + y.
pub fn xae_b_f64_vec_axpy(args: Val, genv: Val) -> Val {
    xae_arity3(args, "f64-vec-axpy");
    let a = xae_expect_f64(head(args), "f64-vec-axpy");
    let x = xae_expect_f64vec(head(tail(args)), "f64-vec-axpy");
    let y = xae_expect_f64vec(head(tail(tail(args))), "f64-vec-axpy");
    if (!(x.len() == y.len())) {
        xae_raise("Index out of bounds")
    } else {
        f64_vec_axpy(a, x, y)
    }
}

/// Validates that a builtin argument is a packed i64-vec.
pub fn xae_expect_i64vec(v: Val, name: Val) -> Val {
    if i64_vecp(v) {
        v
    } else {
        xae_raise(concat("i64-vec operation expects an i64-vec, got ", xae_type_name(v)))
    }
}

/// Checks a packed i64 lane before calling the native builtin, preserving its integer error.
pub fn xae_expect_i64_elem(v: Val) -> Val {
    if al_truthy(xae_fix64p(v)) {
        v
    } else {
        xae_raise("Expected integer")
    }
}

/// Validates a proper list of signed 64-bit integers for i64-vec-from-list.
pub fn xae_check_i64_list(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        xae_expect_i64_elem(head(xs));
        xae_check_i64_list(tail(xs))
    } else {
        xae_raise("Expected pair")
    }
}

/// Builtin handler for i64-vec-make enforcing size 0..33554432 and a signed 64-bit fill value.
pub fn xae_b_i64_vec_make(args: Val, genv: Val) -> Val {
    xae_arity2(args, "i64-vec-make");
    let n = xae_expect_idx(head(args), "i64-vec-make");
    if ((n < 0) || (n > 33554432)) {
        xae_raise("Vector size out of range (valid sizes are 0 to 33554432 elements)")
    } else {
        let fill = xae_expect_i64_elem(head(tail(args)));
        vec![fill; (n) as usize]
    }
}

/// Builtin handler for i64-vec-from-list checking signed 64-bit elements before constructing a packed i64-vec.
pub fn xae_b_i64_vec_from_list(args: Val, genv: Val) -> Val {
    let xs = xae_arity1(args, "i64-vec-from-list");
    xae_check_i64_list(xs);
    xs.clone()
}

/// Builtin handler for i64-vec-set supporting negative fixnum indices and signed 64-bit elements.
pub fn xae_b_i64_vec_set(args: Val, genv: Val) -> Val {
    xae_arity3(args, "i64-vec-set");
    let v = xae_expect_i64vec(head(args), "i64-vec-set");
    let idx = xae_expect_idx(head(tail(args)), "i64-vec-set");
    let n = v.len();
    let ridx = (if (idx < 0) { (idx + n) } else { idx });
    if ((ridx < 0) || (ridx >= n)) {
        xae_raise("Index out of bounds")
    } else {
        let val = xae_expect_i64_elem(nth(2, args));
        i64_vec_set(v, ridx, val)
    }
}

/// Validates that a builtin argument is a packed f32-vec.
pub fn xae_expect_f32vec(v: Val, name: Val) -> Val {
    if f32_vecp(v) {
        v
    } else {
        xae_raise(concat("f32-vec operation expects an f32-vec, got ", xae_type_name(v)))
    }
}

/// Validates that a builtin argument is a packed i32-vec.
pub fn xae_expect_i32vec(v: Val, name: Val) -> Val {
    if i32_vecp(v) {
        v
    } else {
        xae_raise(concat("i32-vec operation expects an i32-vec, got ", xae_type_name(v)))
    }
}

/// Validates that a builtin argument is a packed u8-vec.
pub fn xae_expect_u8vec(v: Val, name: Val) -> Val {
    if u8_vecp(v) {
        v
    } else {
        xae_raise(concat("u8-vec operation expects a u8-vec, got ", xae_type_name(v)))
    }
}

/// Validates that a value is an integer within signed 32-bit range (-2^31..2^31-1).
pub fn xae_expect_i32(v: Val, name: Val) -> Val {
    let n = xae_expect_int(v, name);
    if ((n >= -2147483648) && (n <= 2147483647)) {
        n
    } else {
        xae_raise("i32 element out of range (expected -2147483648..2147483647)")
    }
}

/// Validates that a value is an integer within unsigned byte range (0..255).
pub fn xae_expect_u8(v: Val, name: Val) -> Val {
    let n = xae_expect_int(v, name);
    if ((n >= 0) && (n <= 255)) {
        n
    } else {
        xae_raise("u8 element out of range (expected 0..255)")
    }
}

/// Validates a proper list of i32 elements within the 134,217,724-element i32-vec cap.
pub fn xae_check_i32_list(xs: Val, who: Val, cnt: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if (cnt >= 134217724) {
            xae_raise(concat(who, ": list exceeds max i32-vec length"))
        } else {
            xae_expect_i32(head(xs), who);
            xae_check_i32_list(tail(xs), who, (cnt + 1))
        }
    } else {
        xae_raise("Expected pair")
    }
}

/// Validates a proper list of u8 bytes within the 268,435,456-element u8-vec cap.
pub fn xae_check_u8_list(xs: Val, who: Val, cnt: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if (cnt >= 268435456) {
            xae_raise(concat(who, ": list exceeds max u8-vec length"))
        } else {
            xae_expect_u8(head(xs), who);
            xae_check_u8_list(tail(xs), who, (cnt + 1))
        }
    } else {
        xae_raise("Expected pair")
    }
}

/// Validates a proper list of numeric f32 elements within the 134,217,724-element f32-vec cap.
pub fn xae_check_f32_list(xs: Val, who: Val, cnt: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if (cnt >= 134217724) {
            xae_raise(concat(who, ": list exceeds max f32-vec length"))
        } else {
            xae_expect_f64num(head(xs), who);
            xae_check_f32_list(tail(xs), who, (cnt + 1))
        }
    } else {
        xae_raise("Expected pair")
    }
}

/// Builtin handler for f32-vec-make enforcing size 0..134217724 and numeric fill value.
pub fn xae_b_f32_vec_make(args: Val, genv: Val) -> Val {
    xae_arity2(args, "f32-vec-make");
    let n = xae_expect_idx(head(args), "f32-vec-make");
    if ((n < 0) || (n > 134217724)) {
        xae_raise("Vector size out of range (valid sizes are 0 to 134217724 elements)")
    } else {
        let fill = xae_expect_f64num(head(tail(args)), "f32-vec-make");
        vec![fill; (n) as usize]
    }
}

/// Builtin handler for f32-vec-from-list checking list length and element types before building an f32-vec.
pub fn xae_b_f32_vec_from_list(args: Val, genv: Val) -> Val {
    let xs = xae_arity1(args, "f32-vec-from-list");
    xae_check_f32_list(xs, "f32-vec-from-list", 0);
    xs.clone()
}

/// Builtin handler for i32-vec-make enforcing size 0..134217724 and signed 32-bit fill value.
pub fn xae_b_i32_vec_make(args: Val, genv: Val) -> Val {
    xae_arity2(args, "i32-vec-make");
    let n = xae_expect_idx(head(args), "i32-vec-make");
    if ((n < 0) || (n > 134217724)) {
        xae_raise("Vector size out of range (valid sizes are 0 to 134217724 elements)")
    } else {
        let fill = xae_expect_i32(head(tail(args)), "i32-vec-make");
        vec![fill; (n) as usize]
    }
}

/// Builtin handler for i32-vec-from-list checking list length and i32 element range before building an i32-vec.
pub fn xae_b_i32_vec_from_list(args: Val, genv: Val) -> Val {
    let xs = xae_arity1(args, "i32-vec-from-list");
    xae_check_i32_list(xs, "i32-vec-from-list", 0);
    xs.clone()
}

/// i32-vec-dot is exact (mathematical integer, BigInt when needed).
pub fn xae_i32_dot_loop(a: Val, b: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xae_i32_dot_loop(a, b, al_wrap((i + 1)), n, (acc + (al_vec_ref(a, i) * al_vec_ref(b, i))))
    }
}

/// Builtin handler for i32-vec-dot checking equal lengths and computing an exact arbitrary-precision dot product.
pub fn xae_b_i32_vec_dot(args: Val, genv: Val) -> Val {
    xae_arity2(args, "i32-vec-dot");
    let a = xae_expect_i32vec(head(args), "i32-vec-dot");
    let b = xae_expect_i32vec(head(tail(args)), "i32-vec-dot");
    if (!(a.len() == b.len())) {
        xae_raise("Index out of bounds")
    } else {
        xae_i32_dot_loop(a, b, 0, a.len(), 0)
    }
}

/// Builtin handler for u8-vec-make enforcing size 0..268435456 and byte fill value in 0..255.
pub fn xae_b_u8_vec_make(args: Val, genv: Val) -> Val {
    xae_arity2(args, "u8-vec-make");
    let n = xae_expect_idx(head(args), "u8-vec-make");
    if ((n < 0) || (n > 268435456)) {
        xae_raise("Vector size out of range (valid sizes are 0 to 268435456 elements)")
    } else {
        let fill = xae_expect_u8(head(tail(args)), "u8-vec-make");
        vec![fill; (n) as usize]
    }
}

/// Builtin handler for u8-vec-from-list checking list length and byte element range before building a u8-vec.
pub fn xae_b_u8_vec_from_list(args: Val, genv: Val) -> Val {
    let xs = xae_arity1(args, "u8-vec-from-list");
    xae_check_u8_list(xs, "u8-vec-from-list", 0);
    xs.clone()
}

/// Builtin handler for u8-vec-find checking target byte range and start offset in 0..len before scanning.
pub fn xae_b_u8_vec_find(args: Val, genv: Val) -> Val {
    xae_arity3(args, "u8-vec-find");
    let v = xae_expect_u8vec(head(args), "u8-vec-find");
    let b = xae_expect_u8(head(tail(args)), "u8-vec-find");
    let st = xae_expect_int(nth(2, args), "u8-vec-find");
    let n = v.len();
    if ((st < 0) || (st > n)) {
        xae_raise("Index out of bounds")
    } else {
        u8_vec_find(v, b, st)
    }
}

/// Builtin handler for f64 converting an integer, f64, or numeric string into an IEEE-754 f64.
pub fn xae_b_f64(args: Val, genv: Val) -> Val {
    let v = xae_arity1(args, "f64");
    if (numberp(v) || f64p(v) || stringp(v)) {
        f64(v)
    } else {
        xae_raise("Expected integer")
    }
}

/// Validates that a builtin argument is a persistent vector (pvec), raising a nonl error matching AOT.
pub fn xae_expect_pvec(v: Val, name: Val) -> Val {
    if al_truthy(pvecp(v)) {
        v
    } else {
        xae_raise_nonl(concat(name, ": expected pvec"))
    }
}

/// Private stdlib twin of `pvecp` (reserved by the compiler; lib/result.aln calls it so user overrides cannot hijack it).
pub fn xae_b_xa_pvec_ok_p(args: Val, genv: Val) -> Val {
    xae_b_pvecp(args, genv)
}

/// Private stdlib twin of `pvec-len` used by lib/result.aln (same checks and messages as the public builtin).
pub fn xae_b_xa_pvec_len(args: Val, genv: Val) -> Val {
    xae_b_pvec_len(args, genv)
}

/// Private stdlib twin of `pvec-ref` used by lib/result.aln (same checks and messages as the public builtin).
pub fn xae_b_xa_pvec_ref(args: Val, genv: Val) -> Val {
    xae_b_pvec_ref(args, genv)
}

/// Builds a persistent map from flat alternating key/value arguments, raising on odd argument counts.
pub fn xae_map_kv_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if tail(xs).is_none() {
        xae_raise("map expects even number of key/value arguments")
    } else {
        xae_map_kv_loop(tail(tail(xs)), map_put(acc, head(xs), head(tail(xs))))
    }
}

/// Builtin handler for variadic (map k1 v1 ...) map construction.
pub fn xae_b_map(args: Val, genv: Val) -> Val {
    xae_map_kv_loop(args, HashMap::new())
}

/// Builtin handler for polymorphic len across nil, strings, vecs, packed vecs, maps, slices, pvecs, and lists.
pub fn xae_b_len(args: Val, genv: Val) -> Val {
    let x = xae_arity1(args, "len");
    if x.is_none() {
        0
    } else if stringp(x) {
        x.len()
    } else if vecp(x) {
        x.len()
    } else if i64_vecp(x) {
        x.len()
    } else if f64_vecp(x) {
        x.len()
    } else if f32_vecp(x) {
        x.len()
    } else if i32_vecp(x) {
        x.len()
    } else if u8_vecp(x) {
        x.len()
    } else if mapp(x) {
        x.len()
    } else if al_truthy(slicep(x)) {
        x.len()
    } else if al_truthy(pvecp(x)) {
        pvec_len(x)
    } else if pairp(x) {
        x.len()
    } else {
        xae_raise(concat("len expects str, vec, map, slice, or list, got ", xae_type_name(x)))
    }
}

/// Builtin handler for polymorphic at dispatching indexed access across vecs, packed vecs, pvecs, slices, strings, and lists.
pub fn xae_b_at(args: Val, genv: Val) -> Val {
    xae_arity2(args, "at");
    let seq = head(args);
    if vecp(seq) {
        xae_b_vec_ref(args, genv)
    } else if i64_vecp(seq) {
        xae_b_i64_vec_ref(args, genv)
    } else if f64_vecp(seq) {
        xae_b_f64_vec_ref(args, genv)
    } else if f32_vecp(seq) {
        xae_b_f32_vec_ref(args, genv)
    } else if i32_vecp(seq) {
        xae_b_i32_vec_ref(args, genv)
    } else if u8_vecp(seq) {
        xae_b_u8_vec_ref(args, genv)
    } else if al_truthy(pvecp(seq)) {
        xae_b_pvec_ref(args, genv)
    } else if al_truthy(slicep(seq)) {
        xae_b_slice_ref(args, genv)
    } else if stringp(seq) {
        xae_b_char_code_at(args, genv)
    } else if (pairp(seq) || seq.is_none()) {
        let idx = xae_expect_idx(head(tail(args)), "at");
        if (idx < 0) {
            None
        } else {
            xae_nth_walk(idx, seq)
        }
    } else {
        xae_raise(concat("at expects str, list, vec, typed vec, or slice, got ", xae_type_name(seq)))
    }
}

/// Builtin handler for polymorphic put dispatching functional update across maps, vecs, packed vecs, and pvecs.
pub fn xae_b_put(args: Val, genv: Val) -> Val {
    xae_arity3(args, "put");
    let col = head(args);
    if mapp(col) {
        map_put(col, head(tail(args)), nth(2, args))
    } else if vecp(col) {
        xae_b_vec_set(args, genv)
    } else if i64_vecp(col) {
        xae_b_i64_vec_set(args, genv)
    } else if f32_vecp(col) {
        xae_b_f32_vec_set(args, genv)
    } else if i32_vecp(col) {
        xae_b_i32_vec_set(args, genv)
    } else if u8_vecp(col) {
        xae_b_u8_vec_set(args, genv)
    } else if al_truthy(pvecp(col)) {
        xae_b_pvec_set(args, genv)
    } else if f64_vecp(col) {
        xae_b_f64_vec_set(args, genv)
    } else {
        xae_raise(concat("put expects vec, typed vec, f64-vec, or map, got ", xae_type_name(col)))
    }
}

/// Builtin handler for polymorphic str converting atoms directly and falling back to xae-format-sexp for containers.
pub fn xae_b_str(args: Val, genv: Val) -> Val {
    let x = xae_arity1(args, "str");
    if stringp(x) {
        x
    } else if x.is_none() {
        "nil"
    } else if al_eq(x, true) {
        "t"
    } else if symbolp(x) {
        x.to_string()
    } else if numberp(x) {
        x.to_string()
    } else if f64p(x) {
        x.to_string()
    } else if al_truthy(slicep(x)) {
        x.to_string()
    } else {
        xae_format_sexp(x)
    }
}

/// Builtin handler for sym interning a symbol from a symbol, string, or byte slice.
pub fn xae_b_sym(args: Val, genv: Val) -> Val {
    let x = xae_arity1(args, "sym");
    if symbolp(x) {
        x
    } else if stringp(x) {
        string_to_symbol(x)
    } else if al_truthy(slicep(x)) {
        string_to_symbol(x)
    } else {
        xae_raise(concat("sym expects str, sym, or slice, got ", xae_type_name(x)))
    }
}

/// Builtin handler for int converting integers, f64s, or lenient decimal strings into integers.
pub fn xae_b_int(args: Val, genv: Val) -> Val {
    let x = xae_arity1(args, "int");
    if numberp(x) {
        x
    } else if f64p(x) {
        (x as i64)
    } else if stringp(x) {
        (x as i64)
    } else {
        xae_raise(concat("int expects integer, str, or f64, got ", xae_type_name(x)))
    }
}

/// Builtin handler for byte aliasing 2-arg char-code-at string byte indexing.
pub fn xae_b_byte(args: Val, genv: Val) -> Val {
    xae_arity2(args, "byte");
    xae_b_char_code_at(args, genv)
}

/// Builtin handler for 3-arg map-get-or / get-or returning the stored value (including nil) when present or default otherwise.
pub fn xae_b_map_get_or(args: Val, genv: Val) -> Val {
    xae_arity3(args, "map-get-or");
    let m = head(args);
    let k = head(tail(args));
    let default = nth(2, args);
    if (!mapp(m)) {
        xae_raise_nonl("map-get-or: expected map")
    } else {
        al_map_get_or(m, k, default)
    }
}

/// Builtin handler for 3-arg vec-get-or supporting negative indices and returning default when out of bounds.
pub fn xae_b_vec_get_or(args: Val, genv: Val) -> Val {
    xae_arity3(args, "vec-get-or");
    let v = head(args);
    let i = head(tail(args));
    let default = nth(2, args);
    if (!vecp(v)) {
        xae_raise_nonl("vec-get-or: expected vec")
    } else if (!numberp(i)) {
        xae_raise_nonl("vec-get-or: expected integer index")
    } else {
        al_vec_get_or(v, i, default)
    }
}

/// Builtin handler for 3-arg pvec-get-or supporting negative indices and returning default when out of bounds.
pub fn xae_b_pvec_get_or(args: Val, genv: Val) -> Val {
    xae_arity3(args, "pvec-get-or");
    let v = head(args);
    let i = head(tail(args));
    let default = nth(2, args);
    if (!al_truthy(pvecp(v))) {
        xae_raise_nonl("pvec-get-or: expected pvec")
    } else if (!numberp(i)) {
        xae_raise_nonl("pvec-get-or: expected integer index")
    } else {
        al_vec_get_or(v, i, default)
    }
}

/// Builtin handler for 2-arg list-head-or returning car on pairs, default on nil, or raising on non-lists.
pub fn xae_b_list_head_or(args: Val, genv: Val) -> Val {
    xae_arity2(args, "list-head-or");
    let xs = head(args);
    let default = head(tail(args));
    if pairp(xs) {
        head(xs)
    } else if xs.is_none() {
        default
    } else {
        xae_raise_nonl("list-head-or: expected list")
    }
}

/// Probes once whether the host compiled runtime supports native nested xa-try (1 yes, -1 no).
// !caps: !try
pub fn xae_probe_native_nest_try() -> Val {
    let p = xa_try(
        (|| {
            xa_try(
                (|| {
                    true
                })
            )
        })
    );
    if (vecp(p) &&
        al_eq(al_at(p, 0), sym("ok")) &&
        vecp(al_at(p, 1)) &&
        al_eq(al_at(al_at(p, 1), 0), sym("ok"))) {
        1
    } else {
        -1
    }
}

/// (xa-try thunk) -> #(ok v) | #(err msg); catches evaluator errors and native
/// runtime errors alike (used for batch differential testing). Nestable both
/// before and after native nestable xa-try lands.
/// Translates native xa-try + catch-return envelopes into #(ok v) or #(err msg) with AOT newline parity and state restoration.
pub fn xae_try_unwrap(r: Val, genv: Val) -> Val {
    let d0 = xae_genv_depth(genv);
    let c0 = xae_genv_chk(genv);
    let b0 = xae_genv_barrier(genv);
    let td0 = xae_genv_try_depth(genv);
    if al_eq(al_at(r, 0), sym("ok")) {
        let res = al_at(r, 1);
        if (vecp(res) && (res.len() == 3) && al_eq(al_at(res, 0), xae_ok_sentinel)) {
            (vec![sym("ok"), al_at(res, 1)], xae_genv_with_try_depth(xae_genv_with_barrier(xae_genv_with_chk(xae_genv_with_depth(al_at(res, 2), d0), c0), b0), td0))
        } else if (pairp(res) && al_eq(head(res), xae_err_sentinel)) {
            (vec![sym("err"), (if vecp(tail(res)) { al_at(tail(res), 1) } else { concat(tail(res), "\n") })], genv)
        } else if (vecp(res) && (res.len() == 3) && al_eq(al_at(res, 0), xae_ret_sentinel)) {
            (vec![sym("err"), "return-val outside catch-return\n"], genv)
        } else {
            return res;
        }
    } else {
        (r, genv)
    }
}

/// Builtin handler for nestable xa-try catching both evaluator-raised and native runtime errors into #(ok v) or #(err msg).
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_b_xa_try(args: Val, genv: Val) -> Val {
    let f = xae_arity1(args, "xa-try");
    if ((!al_truthy(functionp(f))) || al_truthy(xae_futurep(f))) {
        xae_raise("xa-try expects a 0-arg function")
    } else {
        let td = xae_genv_try_depth(genv);
        let nc0 = xae_genv_nest_try(genv);
        let nc = (if ((td == 0) && (nc0 == 0)) { xae_probe_native_nest_try() } else { nc0 });
        let g0 = (if (nc == nc0) { genv } else { xae_genv_with_nest_try(genv, nc) });
        let igenv = xae_genv_with_try_depth(xae_genv_with_barrier(g0, None), al_wrap((td + 1)));
        if ((td > 0) && (!(nc == 1))) {
            xae_try_unwrap(vec![
                sym("ok"),
                catch_return(|| {
                    let (v, ng) = xae_apply_nt(f, None, igenv);
                    vec![xae_ok_sentinel, v, ng]
                })
            ], g0)
        } else {
            xae_try_unwrap(xa_try(
                (|| {
                    catch_return(|| {
                        let (v, ng) = xae_apply_nt(f, None, igenv);
                        vec![xae_ok_sentinel, v, ng]
                    })
                })
            ), g0)
        }
    }
}

/// Second-stage pure builtin case dispatcher covering fixnum ops, slices, packed vectors, f64, pvec, and 1-token aliases.
pub fn xae_dispatch_pure_2(bname: Val, arg_vals: Val, genv: Val) -> Val {
    let __xar_case_k = bname;
    if __xar_case_k == sym("fx+") {
        xae_b_fx_add(arg_vals, genv)
    } else if __xar_case_k == sym("fx-") {
        xae_b_fx_sub(arg_vals, genv)
    } else if __xar_case_k == sym("fx*") {
        xae_b_fx_mul(arg_vals, genv)
    } else if __xar_case_k == sym("fx/") {
        xae_b_fx_div(arg_vals, genv)
    } else if __xar_case_k == sym("fxmod") {
        xae_b_fx_mod(arg_vals, genv)
    } else if __xar_case_k == sym("fx<") {
        xae_b_fx_lt(arg_vals, genv)
    } else if __xar_case_k == sym("fx>") {
        xae_b_fx_gt(arg_vals, genv)
    } else if __xar_case_k == sym("fx<=") {
        xae_b_fx_le(arg_vals, genv)
    } else if __xar_case_k == sym("fx>=") {
        xae_b_fx_ge(arg_vals, genv)
    } else if __xar_case_k == sym("fx=") {
        xae_b_fx_eq(arg_vals, genv)
    } else if __xar_case_k == sym("fxand") {
        xae_b_fxand(arg_vals, genv)
    } else if __xar_case_k == sym("fxor") {
        xae_b_fxor(arg_vals, genv)
    } else if __xar_case_k == sym("fxxor") {
        xae_b_fxxor(arg_vals, genv)
    } else if __xar_case_k == sym("fxshl") {
        xae_b_fxshl(arg_vals, genv)
    } else if __xar_case_k == sym("fxshr") {
        xae_b_fxshr(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-skip-ws") {
        xae_b_bytes_skip_ws(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-scan-atom") {
        xae_b_bytes_scan_atom(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-find-byte") {
        xae_b_bytes_find_byte(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-i64-at") {
        xae_b_bytes_i64_at(arg_vals, genv)
    } else if __xar_case_k == sym("slice") {
        xae_b_slice(arg_vals, genv)
    } else if __xar_case_k == sym("slicep") {
        xae_b_slicep(arg_vals, genv)
    } else if __xar_case_k == sym("slice-len") {
        xae_b_slice_len(arg_vals, genv)
    } else if __xar_case_k == sym("slice-ref") {
        xae_b_slice_ref(arg_vals, genv)
    } else if __xar_case_k == sym("slice-to-string") {
        xae_b_slice_to_string(arg_vals, genv)
    } else if __xar_case_k == sym("slice-to-symbol") {
        xae_b_slice_to_symbol(arg_vals, genv)
    } else if __xar_case_k == sym("slice-eq") {
        xae_b_slice_eq(arg_vals, genv)
    } else if __xar_case_k == sym("map-from-pairs") {
        xae_b_map_from_pairs(arg_vals, genv)
    } else if __xar_case_k == sym("map-merge") {
        xae_b_map_merge(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vec-from-list") {
        xae_b_f64_vec_from_list(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vec-len") {
        xae_b_f64_vec_len(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vec-ref") {
        xae_b_f64_vec_ref(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vec-set") {
        xae_b_f64_vec_set(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vec-dot") {
        xae_b_f64_vec_dot(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vec-add") {
        xae_b_f64_vec_add(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vec-mul") {
        xae_b_f64_vec_mul(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vec-scale") {
        xae_b_f64_vec_scale(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vec-sum") {
        xae_b_f64_vec_sum(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vecp") {
        xae_b_f64_vecp(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vec-axpy") {
        xae_b_f64_vec_axpy(arg_vals, genv)
    } else if __xar_case_k == sym("i64-vec-make") {
        xae_b_i64_vec_make(arg_vals, genv)
    } else if __xar_case_k == sym("i64-vec-from-list") {
        xae_b_i64_vec_from_list(arg_vals, genv)
    } else if __xar_case_k == sym("i64-vec-len") {
        xae_b_i64_vec_len(arg_vals, genv)
    } else if __xar_case_k == sym("i64-vec-ref") {
        xae_b_i64_vec_ref(arg_vals, genv)
    } else if __xar_case_k == sym("i64-vec-set") {
        xae_b_i64_vec_set(arg_vals, genv)
    } else if __xar_case_k == sym("i64-vec-sum") {
        xae_b_i64_vec_sum(arg_vals, genv)
    } else if __xar_case_k == sym("i64-vecp") {
        xae_b_i64_vecp(arg_vals, genv)
    } else if __xar_case_k == sym("f32-vec-make") {
        xae_b_f32_vec_make(arg_vals, genv)
    } else if __xar_case_k == sym("f32-vec-from-list") {
        xae_b_f32_vec_from_list(arg_vals, genv)
    } else if __xar_case_k == sym("f32-vecp") {
        xae_b_f32_vecp(arg_vals, genv)
    } else if __xar_case_k == sym("f32-vec-len") {
        xae_b_f32_vec_len(arg_vals, genv)
    } else if __xar_case_k == sym("f32-vec-ref") {
        xae_b_f32_vec_ref(arg_vals, genv)
    } else if __xar_case_k == sym("f32-vec-set") {
        xae_b_f32_vec_set(arg_vals, genv)
    } else if __xar_case_k == sym("f32-vec-dot") {
        xae_b_f32_vec_dot(arg_vals, genv)
    } else if __xar_case_k == sym("f32-vec-add") {
        xae_b_f32_vec_add(arg_vals, genv)
    } else if __xar_case_k == sym("f32-vec-scale") {
        xae_b_f32_vec_scale(arg_vals, genv)
    } else if __xar_case_k == sym("f32-vec-sum") {
        xae_b_f32_vec_sum(arg_vals, genv)
    } else if __xar_case_k == sym("i32-vec-make") {
        xae_b_i32_vec_make(arg_vals, genv)
    } else if __xar_case_k == sym("i32-vec-from-list") {
        xae_b_i32_vec_from_list(arg_vals, genv)
    } else if __xar_case_k == sym("i32-vecp") {
        xae_b_i32_vecp(arg_vals, genv)
    } else if __xar_case_k == sym("i32-vec-len") {
        xae_b_i32_vec_len(arg_vals, genv)
    } else if __xar_case_k == sym("i32-vec-ref") {
        xae_b_i32_vec_ref(arg_vals, genv)
    } else if __xar_case_k == sym("i32-vec-set") {
        xae_b_i32_vec_set(arg_vals, genv)
    } else if __xar_case_k == sym("i32-vec-add") {
        xae_b_i32_vec_add(arg_vals, genv)
    } else if __xar_case_k == sym("i32-vec-dot") {
        xae_b_i32_vec_dot(arg_vals, genv)
    } else if __xar_case_k == sym("i32-vec-sum") {
        xae_b_i32_vec_sum(arg_vals, genv)
    } else if __xar_case_k == sym("u8-vec-make") {
        xae_b_u8_vec_make(arg_vals, genv)
    } else if __xar_case_k == sym("u8-vec-from-list") {
        xae_b_u8_vec_from_list(arg_vals, genv)
    } else if __xar_case_k == sym("u8-vecp") {
        xae_b_u8_vecp(arg_vals, genv)
    } else if __xar_case_k == sym("u8-vec-len") {
        xae_b_u8_vec_len(arg_vals, genv)
    } else if __xar_case_k == sym("u8-vec-ref") {
        xae_b_u8_vec_ref(arg_vals, genv)
    } else if __xar_case_k == sym("u8-vec-set") {
        xae_b_u8_vec_set(arg_vals, genv)
    } else if __xar_case_k == sym("u8-vec-find") {
        xae_b_u8_vec_find(arg_vals, genv)
    } else if __xar_case_k == sym("u8-vec-sum") {
        xae_b_u8_vec_sum(arg_vals, genv)
    } else if __xar_case_k == sym("f64") {
        xae_b_f64(arg_vals, genv)
    } else if __xar_case_k == sym("f64->int") {
        xae_b_f64_to_int(arg_vals, genv)
    } else if __xar_case_k == sym("f64->str") {
        xae_b_f64_to_str(arg_vals, genv)
    } else if __xar_case_k == sym("f64p") {
        xae_b_f64p(arg_vals, genv)
    } else if __xar_case_k == sym("f64+") {
        xae_b_f64_add(arg_vals, genv)
    } else if __xar_case_k == sym("f64-") {
        xae_b_f64_sub(arg_vals, genv)
    } else if __xar_case_k == sym("f64*") {
        xae_b_f64_mul(arg_vals, genv)
    } else if __xar_case_k == sym("f64/") {
        xae_b_f64_div(arg_vals, genv)
    } else if __xar_case_k == sym("f64sqrt") {
        xae_b_f64sqrt(arg_vals, genv)
    } else if __xar_case_k == sym("f64<") {
        xae_b_f64_lt(arg_vals, genv)
    } else if __xar_case_k == sym("f64>") {
        xae_b_f64_gt(arg_vals, genv)
    } else if __xar_case_k == sym("f64=") {
        xae_b_f64_eq(arg_vals, genv)
    } else if __xar_case_k == sym("pvec-empty") {
        xae_b_pvec_empty(arg_vals, genv)
    } else if __xar_case_k == sym("pvecp") {
        xae_b_pvecp(arg_vals, genv)
    } else if __xar_case_k == sym("pvec-len") {
        xae_b_pvec_len(arg_vals, genv)
    } else if __xar_case_k == sym("pvec-ref") {
        xae_b_pvec_ref(arg_vals, genv)
    } else if __xar_case_k == sym("pvec-set") {
        xae_b_pvec_set(arg_vals, genv)
    } else if __xar_case_k == sym("pvec-push") {
        xae_b_pvec_push(arg_vals, genv)
    } else if __xar_case_k == sym("xa-pvec-ok-p") {
        xae_b_xa_pvec_ok_p(arg_vals, genv)
    } else if __xar_case_k == sym("xa-pvec-len") {
        xae_b_xa_pvec_len(arg_vals, genv)
    } else if __xar_case_k == sym("xa-pvec-ref") {
        xae_b_xa_pvec_ref(arg_vals, genv)
    } else if __xar_case_k == sym("map") {
        xae_b_map(arg_vals, genv)
    } else if __xar_case_k == sym("len") {
        xae_b_len(arg_vals, genv)
    } else if __xar_case_k == sym("at") {
        xae_b_at(arg_vals, genv)
    } else if __xar_case_k == sym("put") {
        xae_b_put(arg_vals, genv)
    } else if __xar_case_k == sym("str") {
        xae_b_str(arg_vals, genv)
    } else if __xar_case_k == sym("sym") {
        xae_b_sym(arg_vals, genv)
    } else if __xar_case_k == sym("int") {
        xae_b_int(arg_vals, genv)
    } else if __xar_case_k == sym("cat") {
        xae_b_string_append(arg_vals, genv)
    } else if __xar_case_k == sym("sub") {
        xae_b_substring(arg_vals, genv)
    } else if __xar_case_k == sym("byte") {
        xae_b_byte(arg_vals, genv)
    } else if __xar_case_k == sym("get") {
        xae_b_map_get(arg_vals, genv)
    } else if __xar_case_k == sym("has") {
        xae_b_map_has(arg_vals, genv)
    } else if __xar_case_k == sym("del") {
        xae_b_map_del(arg_vals, genv)
    } else if __xar_case_k == sym("map-get-or") {
        xae_b_map_get_or(arg_vals, genv)
    } else if __xar_case_k == sym("get-or") {
        xae_b_map_get_or(arg_vals, genv)
    } else if __xar_case_k == sym("vec-get-or") {
        xae_b_vec_get_or(arg_vals, genv)
    } else if __xar_case_k == sym("pvec-get-or") {
        xae_b_pvec_get_or(arg_vals, genv)
    } else if __xar_case_k == sym("list-head-or") {
        xae_b_list_head_or(arg_vals, genv)
    } else if __xar_case_k == sym("try-parse-lisp") {
        xae_b_try_parse_lisp(arg_vals, genv)
    } else if __xar_case_k == sym("xa-std-parse-lisp-try") {
        xae_b_xa_std_parse_lisp_try(arg_vals, genv)
    } else if __xar_case_k == sym("futurep") {
        xae_b_futurep(arg_vals, genv)
    } else {
        xae_raise(concat("Unknown builtin: ", bname.to_string()))
    }
}

/// First-stage pure builtin case dispatcher covering pairs, arithmetic, strings, vecs, maps, bytes, and formatting.
pub fn xae_dispatch_pure_1(bname: Val, arg_vals: Val, genv: Val) -> Val {
    let __xar_case_k = bname;
    if __xar_case_k == sym("cons") {
        xae_b_cons(arg_vals, genv)
    } else if __xar_case_k == sym("car") {
        xae_b_car(arg_vals, genv)
    } else if __xar_case_k == sym("cdr") {
        xae_b_cdr(arg_vals, genv)
    } else if __xar_case_k == sym("cadr") {
        xae_b_cadr(arg_vals, genv)
    } else if __xar_case_k == sym("cddr") {
        xae_b_cddr(arg_vals, genv)
    } else if __xar_case_k == sym("caar") {
        xae_b_caar(arg_vals, genv)
    } else if __xar_case_k == sym("cdar") {
        xae_b_cdar(arg_vals, genv)
    } else if __xar_case_k == sym("list") {
        xae_b_list(arg_vals, genv)
    } else if __xar_case_k == sym("null") {
        xae_b_null(arg_vals, genv)
    } else if __xar_case_k == sym("not") {
        xae_b_not(arg_vals, genv)
    } else if __xar_case_k == sym("pairp") {
        xae_b_pairp(arg_vals, genv)
    } else if __xar_case_k == sym("symbolp") {
        xae_b_symbolp(arg_vals, genv)
    } else if __xar_case_k == sym("stringp") {
        xae_b_stringp(arg_vals, genv)
    } else if __xar_case_k == sym("numberp") {
        xae_b_numberp(arg_vals, genv)
    } else if __xar_case_k == sym("functionp") {
        xae_b_functionp(arg_vals, genv)
    } else if __xar_case_k == sym("eq") {
        xae_b_eq(arg_vals, genv)
    } else if __xar_case_k == sym("equal") {
        xae_b_equal(arg_vals, genv)
    } else if __xar_case_k == sym("append") {
        xae_b_append(arg_vals, genv)
    } else if __xar_case_k == sym("reverse") {
        xae_b_reverse(arg_vals, genv)
    } else if __xar_case_k == sym("length") {
        xae_b_length(arg_vals, genv)
    } else if __xar_case_k == sym("nth") {
        xae_b_nth(arg_vals, genv)
    } else if __xar_case_k == sym("elt") {
        xae_b_elt(arg_vals, genv)
    } else if __xar_case_k == sym("assoc") {
        xae_b_assoc(arg_vals, genv)
    } else if __xar_case_k == sym("member") {
        xae_b_member(arg_vals, genv)
    } else if __xar_case_k == sym("+") {
        xae_b_add(arg_vals, genv)
    } else if __xar_case_k == sym("-") {
        xae_b_sub(arg_vals, genv)
    } else if __xar_case_k == sym("*") {
        xae_b_mul(arg_vals, genv)
    } else if __xar_case_k == sym("/") {
        xae_b_div(arg_vals, genv)
    } else if __xar_case_k == sym("mod") {
        xae_b_mod(arg_vals, genv)
    } else if __xar_case_k == sym("<") {
        xae_b_lt(arg_vals, genv)
    } else if __xar_case_k == sym(">") {
        xae_b_gt(arg_vals, genv)
    } else if __xar_case_k == sym("<=") {
        xae_b_le(arg_vals, genv)
    } else if __xar_case_k == sym(">=") {
        xae_b_ge(arg_vals, genv)
    } else if __xar_case_k == sym("=") {
        xae_b_num_eq(arg_vals, genv)
    } else if __xar_case_k == sym("string-length") {
        xae_b_string_length(arg_vals, genv)
    } else if __xar_case_k == sym("string-ref") {
        xae_b_string_ref(arg_vals, genv)
    } else if __xar_case_k == sym("substring") {
        xae_b_substring(arg_vals, genv)
    } else if __xar_case_k == sym("string-append") {
        xae_b_string_append(arg_vals, genv)
    } else if __xar_case_k == sym("string-downcase") {
        xae_b_string_downcase(arg_vals, genv)
    } else if __xar_case_k == sym("sha256") {
        xae_b_sha256(arg_vals, genv)
    } else if __xar_case_k == sym("hmac-sha256") {
        xae_b_hmac_sha256(arg_vals, genv)
    } else if __xar_case_k == sym("char-code") {
        xae_b_char_code(arg_vals, genv)
    } else if __xar_case_k == sym("string-to-symbol") {
        xae_b_string_to_symbol(arg_vals, genv)
    } else if __xar_case_k == sym("symbol-to-string") {
        xae_b_symbol_to_string(arg_vals, genv)
    } else if __xar_case_k == sym("string-to-number") {
        xae_b_string_to_number(arg_vals, genv)
    } else if __xar_case_k == sym("number-to-string") {
        xae_b_number_to_string(arg_vals, genv)
    } else if __xar_case_k == sym("format-sexp") {
        xae_b_format_sexp(arg_vals, genv)
    } else if __xar_case_k == sym("format-program") {
        xae_b_format_program(arg_vals, genv)
    } else if __xar_case_k == sym("parse-lisp") {
        xae_b_parse_lisp(arg_vals, genv)
    } else if __xar_case_k == sym("error") {
        xae_b_error(arg_vals, genv)
    } else if __xar_case_k == sym("vec") {
        xae_b_vec(arg_vals, genv)
    } else if __xar_case_k == sym("vec-ref") {
        xae_b_vec_ref(arg_vals, genv)
    } else if __xar_case_k == sym("vec-set") {
        xae_b_vec_set(arg_vals, genv)
    } else if __xar_case_k == sym("vec-len") {
        xae_b_vec_len(arg_vals, genv)
    } else if __xar_case_k == sym("vecp") {
        xae_b_vecp(arg_vals, genv)
    } else if __xar_case_k == sym("make-map") {
        xae_b_make_map(arg_vals, genv)
    } else if __xar_case_k == sym("map-get") {
        xae_b_map_get(arg_vals, genv)
    } else if __xar_case_k == sym("map-put") {
        xae_b_map_put(arg_vals, genv)
    } else if __xar_case_k == sym("map-del") {
        xae_b_map_del(arg_vals, genv)
    } else if __xar_case_k == sym("map-has") {
        xae_b_map_has(arg_vals, genv)
    } else if __xar_case_k == sym("map-len") {
        xae_b_map_len(arg_vals, genv)
    } else if __xar_case_k == sym("map-keys") {
        xae_b_map_keys(arg_vals, genv)
    } else if __xar_case_k == sym("mapp") {
        xae_b_mapp(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-byte") {
        xae_b_bytes_byte(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-u32") {
        xae_b_bytes_u32(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-u64") {
        xae_b_bytes_u64(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-concat") {
        xae_b_bytes_concat(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-patch-u32") {
        xae_b_bytes_patch_u32(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-u32-at") {
        xae_b_bytes_u32_at(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-u64-at") {
        xae_b_bytes_u64_at(arg_vals, genv)
    } else if __xar_case_k == sym("char-code-at") {
        xae_b_char_code_at(arg_vals, genv)
    } else if __xar_case_k == sym("string-eq-at") {
        xae_b_string_eq_at(arg_vals, genv)
    } else if __xar_case_k == sym("string-find") {
        xae_b_string_find(arg_vals, genv)
    } else if __xar_case_k == sym("string-join") {
        xae_b_string_join(arg_vals, genv)
    } else if __xar_case_k == sym("pidp") {
        xae_b_pidp(arg_vals, genv)
    } else {
        xae_dispatch_pure_2(bname, arg_vals, genv)
    }
}

/// Top-level builtin dispatcher handling effectful, state-threading, and higher-order builtins before pure fallback.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_dispatch_builtin(bname: Val, arg_vals: Val, genv: Val) -> Val {
    let __xar_case_k = bname;
    if __xar_case_k == sym("funcall") {
        xae_b_funcall(arg_vals, genv)
    } else if __xar_case_k == sym("apply") {
        xae_b_apply(arg_vals, genv)
    } else if __xar_case_k == sym("read-file") {
        (xae_b_read_file(arg_vals, genv), genv)
    } else if __xar_case_k == sym("mmap-file") {
        (xae_b_read_file(arg_vals, genv), genv)
    } else if __xar_case_k == sym("write-file") {
        (xae_b_write_file(arg_vals, genv), genv)
    } else if __xar_case_k == sym("write-stdout") {
        (xae_b_write_stdout(arg_vals, genv), genv)
    } else if __xar_case_k == sym("append-file") {
        (xae_b_append_file(arg_vals, genv), genv)
    } else if __xar_case_k == sym("read-line") {
        (xae_b_read_line(arg_vals, genv), genv)
    } else if __xar_case_k == sym("cli-args") {
        (xae_b_cli_args(arg_vals, genv), genv)
    } else if __xar_case_k == sym("print") {
        (xae_b_print(arg_vals, genv), genv)
    } else if __xar_case_k == sym("print-err") {
        (xae_b_print_err(arg_vals, genv), genv)
    } else if __xar_case_k == sym("bytes-write-file") {
        (xae_b_bytes_write_file(arg_vals, genv), genv)
    } else if __xar_case_k == sym("spawn") {
        (xae_b_spawn(arg_vals, genv), genv)
    } else if __xar_case_k == sym("self") {
        (xae_b_self(arg_vals, genv), genv)
    } else if __xar_case_k == sym("make-pid") {
        (xae_b_make_pid(arg_vals, genv), genv)
    } else if __xar_case_k == sym("send") {
        (xae_b_send(arg_vals, genv), genv)
    } else if __xar_case_k == sym("recv") {
        xae_b_recv(arg_vals, genv)
    } else if __xar_case_k == sym("recv-timeout") {
        xae_b_recv_timeout(arg_vals, genv)
    } else if __xar_case_k == sym("monitor") {
        (xae_b_monitor(arg_vals, genv), genv)
    } else if __xar_case_k == sym("node-listen") {
        xae_b_node_listen(arg_vals, genv)
    } else if __xar_case_k == sym("node-connect") {
        xae_b_node_connect(arg_vals, genv)
    } else if __xar_case_k == sym("xa-jit-call") {
        (xae_b_xa_jit_call(arg_vals, genv), genv)
    } else if __xar_case_k == sym("sys-argv") {
        (xae_b_sys_argv(arg_vals, genv), genv)
    } else if __xar_case_k == sym("sys-stat") {
        (xae_b_sys_stat(arg_vals, genv), genv)
    } else if __xar_case_k == sym("sys-lstat") {
        (xae_b_sys_lstat(arg_vals, genv), genv)
    } else if __xar_case_k == sym("sys-readlink") {
        (xae_b_sys_readlink(arg_vals, genv), genv)
    } else if __xar_case_k == sym("sys-getcwd") {
        (xae_b_sys_getcwd(arg_vals, genv), genv)
    } else if __xar_case_k == sym("sys-mkdir") {
        (xae_b_sys_mkdir(arg_vals, genv), genv)
    } else if __xar_case_k == sym("sys-rename") {
        (xae_b_sys_rename(arg_vals, genv), genv)
    } else if __xar_case_k == sym("sys-unlink") {
        (xae_b_sys_unlink(arg_vals, genv), genv)
    } else if __xar_case_k == sym("sys-time-ns") {
        (xae_b_sys_time_ns(arg_vals, genv), genv)
    } else if __xar_case_k == sym("sys-readdir") {
        (xae_b_sys_readdir(arg_vals, genv), genv)
    } else if __xar_case_k == sym("sys-exec") {
        (xae_b_sys_exec(arg_vals, genv), genv)
    } else if __xar_case_k == sym("proc-spawn") {
        (xae_b_proc_spawn(arg_vals, genv), genv)
    } else if __xar_case_k == sym("proc-write") {
        (xae_b_proc_write(arg_vals, genv), genv)
    } else if __xar_case_k == sym("proc-read-line") {
        (xae_b_proc_read_line(arg_vals, genv), genv)
    } else if __xar_case_k == sym("proc-wait") {
        (xae_b_proc_wait(arg_vals, genv), genv)
    } else if __xar_case_k == sym("pmap") {
        xae_b_pmap(arg_vals, genv)
    } else if __xar_case_k == sym("xa-try") {
        xae_b_xa_try(arg_vals, genv)
    } else if __xar_case_k == sym("pmap-vec") {
        xae_b_pmap_vec(arg_vals, genv)
    } else if __xar_case_k == sym("pfold") {
        xae_b_pfold(arg_vals, genv)
    } else if __xar_case_k == sym("force") {
        xae_b_force(arg_vals, genv)
    } else {
        (xae_dispatch_pure_1(bname, arg_vals, genv), genv)
    }
}

/// Registers a list of builtin symbol names as descriptor closures in the global binding map.
pub fn xae_reg_builtins(m: XaeSymMap, specs: XaeSymList) -> XaeSymMap {
    if specs.is_none() {
        m
    } else {
        let sym_2 = head(specs);
        xae_reg_builtins(map_put(m, sym_2, xae_make_builtin(sym_2)), tail(specs))
    }
}

/// Constructs a fresh full evaluator genv populated with all 115+ builtins and child-actor flag.
pub fn xae_make_env_ex(is_child: bool) -> Vec<Val> {
    let m0 = HashMap::new();
    let m1 = xae_reg_builtins(m0, vec![
        sym("cons"),
        sym("car"),
        sym("cdr"),
        sym("cadr"),
        sym("cddr"),
        sym("caar"),
        sym("cdar"),
        sym("list"),
        sym("null"),
        sym("not"),
        sym("pairp"),
        sym("symbolp"),
        sym("stringp"),
        sym("numberp"),
        sym("functionp"),
        sym("eq"),
        sym("equal"),
        sym("append"),
        sym("reverse"),
        sym("length"),
        sym("nth"),
        sym("elt"),
        sym("assoc"),
        sym("member"),
        sym("+"),
        sym("-"),
        sym("*"),
        sym("/"),
        sym("mod"),
        sym("<"),
        sym(">"),
        sym("<="),
        sym(">="),
        sym("="),
        sym("string-length"),
        sym("string-ref"),
        sym("substring"),
        sym("string-append"),
        sym("string-downcase"),
        sym("sha256"),
        sym("hmac-sha256"),
        sym("char-code"),
        sym("string-to-symbol"),
        sym("symbol-to-string"),
        sym("string-to-number"),
        sym("number-to-string"),
        sym("funcall"),
        sym("apply"),
        sym("read-file"),
        sym("mmap-file"),
        sym("write-file"),
        sym("write-stdout"),
        sym("append-file"),
        sym("read-line"),
        sym("cli-args"),
        sym("format-sexp"),
        sym("format-program"),
        sym("parse-lisp"),
        sym("print"),
        sym("print-err"),
        sym("error")
    ]);
    let m2 = xae_reg_builtins(m1, vec![
        sym("vec"),
        sym("vec-ref"),
        sym("vec-set"),
        sym("vec-len"),
        sym("vecp"),
        sym("make-map"),
        sym("map-get"),
        sym("map-put"),
        sym("map-del"),
        sym("map-has"),
        sym("map-len"),
        sym("map-keys"),
        sym("mapp"),
        sym("bytes-byte"),
        sym("bytes-u32"),
        sym("bytes-u64"),
        sym("bytes-concat"),
        sym("bytes-patch-u32"),
        sym("bytes-write-file"),
        sym("bytes-u32-at"),
        sym("bytes-u64-at"),
        sym("char-code-at"),
        sym("string-eq-at"),
        sym("string-find"),
        sym("string-join"),
        sym("fx+"),
        sym("fx-"),
        sym("fx*"),
        sym("fx/"),
        sym("fxmod"),
        sym("fx<"),
        sym("fx>"),
        sym("fx<="),
        sym("fx>="),
        sym("fx="),
        sym("fxand"),
        sym("fxor"),
        sym("fxxor"),
        sym("fxshl"),
        sym("fxshr"),
        sym("spawn"),
        sym("self"),
        sym("pidp"),
        sym("make-pid"),
        sym("send"),
        sym("recv"),
        sym("recv-timeout"),
        sym("monitor"),
        sym("node-listen"),
        sym("node-connect"),
        sym("xa-jit-call"),
        sym("sys-argv"),
        sym("sys-stat"),
        sym("sys-lstat"),
        sym("sys-readlink"),
        sym("sys-getcwd"),
        sym("sys-mkdir"),
        sym("sys-rename"),
        sym("sys-unlink"),
        sym("sys-time-ns"),
        sym("sys-readdir"),
        sym("sys-exec"),
        sym("proc-spawn"),
        sym("proc-write"),
        sym("proc-read-line"),
        sym("proc-wait"),
        sym("pmap"),
        sym("pmap-vec"),
        sym("pfold"),
        sym("force"),
        sym("futurep"),
        sym("bytes-skip-ws"),
        sym("bytes-scan-atom"),
        sym("bytes-find-byte"),
        sym("bytes-i64-at"),
        sym("slice"),
        sym("slicep"),
        sym("slice-len"),
        sym("slice-ref"),
        sym("slice-to-string"),
        sym("slice-to-symbol"),
        sym("slice-eq"),
        sym("map-from-pairs"),
        sym("map-merge"),
        sym("f64-vec-from-list"),
        sym("f64-vec-len"),
        sym("f64-vec-ref"),
        sym("f64-vec-set"),
        sym("f64-vec-dot"),
        sym("f64-vec-add"),
        sym("f64-vec-mul"),
        sym("f64-vec-scale"),
        sym("f64-vec-sum"),
        sym("f64-vecp"),
        sym("f64-vec-axpy"),
        sym("i64-vec-make"),
        sym("i64-vec-from-list"),
        sym("i64-vec-len"),
        sym("i64-vec-ref"),
        sym("i64-vec-set"),
        sym("i64-vec-sum"),
        sym("i64-vecp"),
        sym("f32-vec-make"),
        sym("f32-vec-from-list"),
        sym("f32-vecp"),
        sym("f32-vec-len"),
        sym("f32-vec-ref"),
        sym("f32-vec-set"),
        sym("f32-vec-dot"),
        sym("f32-vec-add"),
        sym("f32-vec-scale"),
        sym("f32-vec-sum"),
        sym("i32-vec-make"),
        sym("i32-vec-from-list"),
        sym("i32-vecp"),
        sym("i32-vec-len"),
        sym("i32-vec-ref"),
        sym("i32-vec-set"),
        sym("i32-vec-add"),
        sym("i32-vec-dot"),
        sym("i32-vec-sum"),
        sym("u8-vec-make"),
        sym("u8-vec-from-list"),
        sym("u8-vecp"),
        sym("u8-vec-len"),
        sym("u8-vec-ref"),
        sym("u8-vec-set"),
        sym("u8-vec-find"),
        sym("u8-vec-sum"),
        sym("f64"),
        sym("f64->int"),
        sym("f64->str"),
        sym("f64p"),
        sym("f64+"),
        sym("f64-"),
        sym("f64*"),
        sym("f64/"),
        sym("f64sqrt"),
        sym("f64<"),
        sym("f64>"),
        sym("f64="),
        sym("pvec-empty"),
        sym("pvecp"),
        sym("pvec-len"),
        sym("pvec-ref"),
        sym("pvec-set"),
        sym("pvec-push"),
        sym("xa-pvec-ok-p"),
        sym("xa-pvec-len"),
        sym("xa-pvec-ref"),
        sym("xa-std-parse-lisp-try"),
        sym("map"),
        sym("len"),
        sym("at"),
        sym("put"),
        sym("str"),
        sym("sym"),
        sym("int"),
        sym("cat"),
        sym("sub"),
        sym("byte"),
        sym("xa-try"),
        sym("get"),
        sym("has"),
        sym("del"),
        sym("map-get-or"),
        sym("get-or"),
        sym("vec-get-or"),
        sym("pvec-get-or"),
        sym("list-head-or"),
        sym("try-parse-lisp")
    ]);
    vec![
        m2,
        0,
        HashMap::new(),
        HashMap::new(),
        is_child,
        HashMap::new(),
        None,
        cons(sym("env-id"), is_child),
        0,
        None,
        None,
        cons(0, HashMap::new()),
        None,
        0,
        0,
        0,
        0
    ]
}

/// Removes a list of keys from a map (used to strip impure builtins from macro environments).
pub fn xae_del_syms<K, V>(m: HashMap<K, V>, syms: Vec<K>) -> HashMap<K, V> {
    if syms.is_none() {
        m
    } else {
        xae_del_syms(map_del(m, head(syms)), tail(syms))
    }
}

/// Constructs a sandboxed pure evaluator environment for macro expansion by stripping all IO/FS/net/actor/JIT builtins.
pub fn xae_make_pure_env() -> Vec<Val> {
    let env = xae_make_env_ex(None);
    let bm = xae_del_syms(xae_genv_bindings(env), vec![
        sym("read-file"),
        sym("mmap-file"),
        sym("write-file"),
        sym("write-stdout"),
        sym("append-file"),
        sym("read-line"),
        sym("cli-args"),
        sym("print"),
        sym("print-err"),
        sym("bytes-write-file"),
        sym("spawn"),
        sym("self"),
        sym("make-pid"),
        sym("send"),
        sym("recv"),
        sym("recv-timeout"),
        sym("monitor"),
        sym("node-listen"),
        sym("node-connect"),
        sym("xa-jit-call"),
        sym("sys-argv"),
        sym("sys-stat"),
        sym("sys-lstat"),
        sym("sys-readlink"),
        sym("sys-getcwd"),
        sym("sys-mkdir"),
        sym("sys-rename"),
        sym("sys-unlink"),
        sym("sys-time-ns"),
        sym("sys-readdir"),
        sym("sys-exec"),
        sym("proc-spawn"),
        sym("proc-write"),
        sym("proc-read-line"),
        sym("proc-wait"),
        sym("xa-try")
    ]);
    map_put(xae_genv_with_bindings(env, bm), 7, cons(sym("pure-env"), None))
}

/// Constructs a fresh top-level evaluator environment with default (non-contract-checking) settings.
pub fn xae_make_env() -> Vec<Val> {
    xae_make_env_ex(None)
}

/// Contracts (requires/ensures/decreases/refinements) are only checked when
/// enabled (CLI --check-contracts), matching the compiled default.
pub fn xae_make_env_ct() -> Vec<Val> {
    xae_genv_with_ctr(xae_make_env_ex(None), true)
}

/// Returns (values ok-p val-or-err new-genv).
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_try_run_ex(src: String, genv: Vec<Val>) -> Val {
    let res = catch_return(|| {
        let forms = xae_parse_lisp(src);
        let (v, ng) = xae_eval_program(forms, genv);
        vec![xae_ok_sentinel, v, ng]
    });
    if (vecp(res) && (res.len() == 3) && al_eq(al_at(res, 0), xae_ok_sentinel)) {
        (true, al_at(res, 1), al_at(res, 2))
    } else if (pairp(res) && al_eq(head(res), xae_err_sentinel)) {
        (None, xae_err_text(tail(res)), genv)
    } else {
        (None, "Uncaught return-val outside catch-return", genv)
    }
}

/// Returns (cons t value) on success, or (cons nil err-msg) on interpreter error.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_try_run(src: String, genv: Vec<Val>) -> XaeTryRes {
    let (ok, v, _ng) = xae_try_run_ex(src, genv);
    cons(ok, v)
}

/// Invokes a named global function with pre-parsed args inside catch-return, returning (t . val) or (nil . err).
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_try_call(genv: Vec<Val>, fn_name: String, call_args: Vec<Val>) -> XaeTryRes {
    let res = catch_return(|| {
        let fn_ = xae_env_lookup(string_to_symbol(fn_name), None, genv);
        let (v, _ng) = xae_apply_tail(fn_, call_args, genv);
        cons(xae_ok_sentinel, xae_single(v))
    });
    if (pairp(res) && al_eq(head(res), xae_ok_sentinel)) {
        cons(true, tail(res))
    } else if (pairp(res) && al_eq(head(res), xae_err_sentinel)) {
        cons(None, xae_err_text(tail(res)))
    } else {
        cons(None, "Uncaught return-val outside catch-return")
    }
}

/// Parses the CLI --args string and validates it is a single proper list S-expression.
pub fn xae_try_parse_args(args_str: String) -> XaeTryRes {
    let res = catch_return(|| {
        let forms = xae_parse_lisp(args_str);
        if (pairp(forms) && tail(forms).is_none()) {
            let al = head(forms);
            xae_check_proper_list(al, "cli --args");
            cons(xae_ok_sentinel, al)
        } else {
            xae_raise("--args must be a single proper list S-expression")
        }
    });
    if (pairp(res) && al_eq(head(res), xae_ok_sentinel)) {
        cons(true, tail(res))
    } else {
        cons(None, xae_err_text(tail(res)))
    }
}

/// Self-test assertion comparing an actual value against expected via equal and printing diagnostic details on mismatch.
// !caps: !io
pub fn xae_assert_ok(label: Val, got: Val, exp: Val) -> Val {
    if (got == exp) {
        true
    } else {
        print("FAIL", label, "GOT:", xae_format_sexp(got), "EXP:", xae_format_sexp(exp));
        None
    }
}

/// Self-test helper evaluating Alien source in genv, asserting expected value, and returning (values ok-p new-genv).
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_assert_run_ex(label: Val, src: Val, exp: Val, genv: Val) -> Val {
    let (ok, v, ng) = xae_try_run_ex(src, genv);
    if al_truthy(ok) {
        (xae_assert_ok(label, v, exp), ng)
    } else {
        print("FAIL", label, "UNEXPECTED ERROR:", v);
        (None, ng)
    }
}

/// Self-test helper evaluating Alien source in genv and asserting the resulting value equals expected.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_assert_run(label: Val, src: Val, exp: Val, genv: Val) -> Val {
    let (ok, _ng) = xae_assert_run_ex(label, src, exp, genv);
    ok
}

/// Self-test helper asserting that evaluating Alien source raises an interpreter error.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_assert_err(label: Val, src: Val, genv: Val) -> Val {
    let r = xae_try_run(src, genv);
    if head(r).is_none() {
        true
    } else {
        print("FAIL", label, "EXPECTED ERROR, GOT:", xae_format_sexp(tail(r)));
        None
    }
}

/// Suite 1: Flat Immutable Vectors (vec)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_vec() -> Val {
    let env = xae_make_env();
    if al_truthy(xae_assert_run("vec-main", "(let* ((v0 #())\n                (v1 #(1 2 3))\n                (v2 (vec 1 2 3))\n                (v3 (vec-set v1 1 99))\n                (v4 (vec-set v1 -1 77))\n                (nested #(1 (a #(2 3)) \"hi\")))\n           (list\n             (vecp v0) (vecp v1) (vecp '(1 2)) (vecp nil)\n             (if v0 'truthy 'falsy)\n             (vec-len v0) (vec-len v1)\n             (length v1) (elt v1 1) (elt v1 -1)\n             (vec-ref v1 0) (vec-ref v1 2) (vec-ref v1 -1) (vec-ref v1 -3)\n             (vec-ref v3 1) (vec-ref v1 1)\n             (vec-ref v4 2) (vec-ref v1 2)\n             (equal v1 v2) (eq v1 v2) (eq v1 v1)\n             (equal nested (vec 1 (list 'a (vec 2 3)) \"hi\"))\n             (equal '#(a b) (vec 'a 'b))\n             (format-sexp v0)\n             (format-sexp v1)\n             (format-sexp nested)\n             (format-sexp (list v0 v1))\n             (format-sexp (cons v1 v0))\n             (car (cdr (assoc #(1 2) (list (list #(1 2) 'found) (list #(3 4) 'other)))))\n             (not (null (member #(2 3) (list #(1 2) #(2 3)))))))", vec![
            true,
            true,
            None,
            None,
            sym("truthy"),
            0,
            3,
            3,
            2,
            3,
            1,
            3,
            3,
            1,
            99,
            2,
            77,
            3,
            true,
            None,
            true,
            true,
            true,
            "#()",
            "#(1 2 3)",
            "#(1 (a #(2 3)) \"hi\")",
            "(#() #(1 2 3))",
            "(#(1 2 3) . #())",
            sym("found"),
            true
        ], env)) {
        if al_truthy(xae_assert_err("generated builtin is not source syntax", "(__xae_b_vec-set (vec 1) 0 9)", env)) {
            if al_truthy(xae_assert_err("macro cannot emit a generated builtin", "(defmacro bad () (list (sym \"__xae_b_vec-set\") '(vec 1) 0 9)) (bad)", env)) {
                if al_truthy(xae_assert_ok("vec-quote-fmt", xae_format_sexp(head(xae_parse_lisp("'#(1 2 #(3))"))), "'#(1 2 #(3))")) {
                    if al_truthy(xae_assert_run("vec-quote-eval", "'#(1 2 #(3))", vec![1, 2, vec![3]], xae_make_env())) {
                        if al_truthy(xae_assert_err("vec-oob-pos", "(vec-ref #(1 2) 2)", xae_make_env())) {
                            if al_truthy(xae_assert_err("vec-oob-neg", "(vec-ref #(1 2) -3)", xae_make_env())) {
                                if al_truthy(xae_assert_err("vec-nonvec", "(vec-ref '(1 2) 0)", xae_make_env())) {
                                    if al_truthy(xae_assert_err("vec-set-empty", "(vec-set #() 0 1)", xae_make_env())) {
                                        if al_truthy(xae_assert_err("vec-len-nonvec", "(vec-len '(1 2))", xae_make_env())) {
                                            if al_truthy(xae_assert_err("vec-dotted", "#(1 . 2)", xae_make_env())) {
                                                xae_assert_err("vec-unclosed", "#(1 2", xae_make_env())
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
    } else {
        None
    }
}

/// Suite 2: Multiple Return Values (mv)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_mv() -> Val {
    let env = xae_make_env();
    let (ok1, env1) = xae_assert_run_ex("mv-main", "(defun divmod (a b) (values (/ a b) (mod a b)))\n         (defun quad (x) (values x (+ x 1) (+ x 2) (+ x 3)))\n         (defun tail-chain (flag x)\n           (if flag\n             (let ((y (+ x 10)))\n               (let* ((z (+ y 5)))\n                 (progn\n                   (+ 1 1)\n                   (cond\n                     ((= x 0) (values 0 0 0))\n                     (t (mv-let (q r) (divmod z 4) (values q r (+ q r))))))))\n             (values -1 -2 -3)))\n         (defun tco-mv (n acc)\n           (if (= n 0)\n             (values n acc (+ acc 1))\n             (tco-mv (- n 1) (+ acc n))))\n         (defun catch-mv (k)\n           (catch-return\n             (if (= k 1) (return-val (values 11 22 33)) nil)\n             (values 44 55 66)))\n         (list\n           (mv-let (q r) (divmod 17 5) (list q r))\n           (mv-let (a b c d) (quad 10) (list a b c d))\n           (mv-let (a b) (values) (list a b))\n           (mv-let (a b c) (values 42) (list a b c))\n           (mv-let (a b) (quad 10) (list a b))\n           (mv-let (a b c d e) (divmod 7 3) (list a b c d e))\n           (mv-let (a b) 99 (list a b))\n           (mv-let () (divmod 9 2) 'discarded)\n           (+ (divmod 17 5) 10)\n           (let ((x (divmod 17 5))) x)\n           (if (values nil 123) 'bad 'good)\n           (if (values 1 nil) 'good 'bad)\n           ((lambda (s) s) (values 88 99))\n           (and (values 1 nil) (values 2 3))\n           (or (values nil 5) (values 7 8))\n           (mv-let (a b c) (tail-chain t 5) (list a b c))\n           (mv-let (a b c) (tail-chain nil 5) (list a b c))\n           (mv-let (a b c) (funcall (lambda (k) (values k (* k 2) (* k 3))) 4) (list a b c))\n           (mv-let (q r) (apply divmod '(23 6)) (list q r))\n           (mv-let (x y z) (catch-mv 1) (list x y z))\n           (mv-let (x y z) (catch-mv 0) (list x y z))\n           (mv-let (z s s1) (tco-mv 20000 0) (list z s s1))\n           (let ((x 1)) (let ((x (values 2 3)) (y x)) (list x y)))\n           (let* ((x 1) (y (values (+ x 1) 3)) (x y)) (list x y))\n           (let ((x 1)) (par-let ((x (values 2 3)) (y x)) (list x y))))", vec![
    vec![3, 2],
    vec![10, 11, 12, 13],
    vec![None, None],
    vec![42, None, None],
    vec![10, 11],
    vec![2, 1, None, None, None],
    vec![99, None],
    sym("discarded"),
    13,
    3,
    sym("good"),
    sym("good"),
    88,
    2,
    7,
    vec![5, 0, 5],
    vec![-1, -2, -3],
    vec![4, 8, 12],
    vec![3, 5],
    vec![11, 22, 33],
    vec![44, 55, 66],
    vec![0, 200010000, 200010001],
    vec![2, 1],
    vec![2, 2],
    vec![2, 1]
], env);
    if al_truthy(ok1) {
        if al_truthy(xae_assert_run("mv-top", "(values 101 202 303)", 101, xae_make_env())) {
            if al_truthy(xae_assert_run("mv-empty", "(values)", None, xae_make_env())) {
                {
                    let c = xae_try_call(env1, "divmod", vec![17, 5]);
                    (if al_truthy(head(c)) { xae_assert_ok("mv-call", tail(c), 3) } else { None })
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

/// Suite 3: 61-Bit Signed Fixnum & Bitwise (fx)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_fx() -> Val {
    let max61 = 1152921504606846975;
    let min61 = -1152921504606846976;
    if al_truthy(xae_assert_run("fx-main", "(list\n           (fx+ 10 25)\n           (fx+ 1152921504606846975 1)\n           (fx- -1152921504606846976 1)\n           (fx- 42)\n           (fx- -1152921504606846976)\n           (fx* 1152921504606846975 2)\n           (fx/ -7 2)\n           (fxmod -7 2)\n           (fx/ 7 -2)\n           (fxmod 7 -2)\n           (fx< -5 3) (fx< 3 -5)\n           (fx> 5 3) (fx> 3 5)\n           (fx<= 3 3) (fx<= 4 3)\n           (fx>= 3 3) (fx>= 2 3)\n           (fx= 7 7) (fx= 7 8)\n           (fxand -1 255)\n           (fxand 12 10)\n           (fxor 12 10)\n           (fxxor 12 10)\n           (fxxor -1 0)\n           (fxshl 1 60)\n           (fxshl 1 61)\n           (fxshl 1 64)\n           (fxshr -16 2)\n           (fxshr -1 60)\n           (fxshr -1152921504606846976 60)\n           (fxshr 1152921504606846975 59)\n           (funcall fx- 19)\n           (funcall fx- 19 7))", vec![
            35,
            min61,
            max61,
            -42,
            min61,
            -2,
            -4,
            1,
            -4,
            -1,
            true,
            None,
            true,
            None,
            true,
            None,
            true,
            None,
            true,
            None,
            255,
            8,
            14,
            6,
            -1,
            min61,
            0,
            1,
            -4,
            -1,
            -1,
            1,
            -19,
            12
        ], xae_make_env())) {
        if al_truthy(xae_assert_err("fx-div0", "(fx/ 1 0)", xae_make_env())) {
            if al_truthy(xae_assert_err("fx-mod0", "(fxmod 1 0)", xae_make_env())) {
                xae_assert_err("fx-badtype", "(fx+ \"a\" 1)", xae_make_env())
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

/// Suite 4: Dispatch Special Form (case)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_case() -> Val {
    xae_assert_run("case-main", "(defun bump (x) (send (self) 'key-eval) x)\n     (let ((r1 (case (bump 2) ((1) 'one) ((2 3) 'two-or-three) (else 'other)))\n           (eval-count (if (and (equal (recv-timeout 0) '(ok . key-eval)) (null (recv-timeout 0))) 1 0))\n           (r2 (case 'beta ((alpha) 1) ((beta gamma) 2) (t 3)))\n           (r3 (case \"hi\" ((\"lo\") 10) ((\"mid\" \"hi\") 20) (else 30)))\n           (r4 (case 999 ((1 2) 'a) (else 'fallback-else)))\n           (r5 (case 999 ((1 2) 'a) (t 'fallback-t)))\n           (r6 (case 999 ((1 2) 'a) ((3 4) 'b)))\n           (r7 (case #(1 2) ((#(1 2)) 'vec-hit) (else 'miss)))\n           (r8 (case 't (((1) 2) 'no) ((t) 'matched-t-sym) (else 'miss)))\n           (r9 (mv-let (a b) (case 1 ((1) (values 10 20)) (else (values 0 0))) (list a b)))\n           (r10 (case nil (() 'empty-list-no-match) ((nil) 'matched-nil) (else 'miss)))\n           (r11 (case 0 (0 'single-zero) (1 'single-one) (else 'miss))))\n       (list eval-count r1 r2 r3 r4 r5 r6 r7 r8 r9 r10 r11))", vec![
        1,
        sym("two-or-three"),
        2,
        20,
        sym("fallback-else"),
        sym("fallback-t"),
        None,
        sym("vec-hit"),
        sym("matched-t-sym"),
        vec![10, 20],
        sym("matched-nil"),
        sym("single-zero")
    ], xae_make_env())
}

/// Suite 5: Pure Immutable Persistent Maps (pmap)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_pmap() -> Val {
    if al_truthy(xae_assert_run("pmap-main", "(let* ((m0 (make-map))\n              (m1 (map-put m0 42 \"forty-two\"))\n              (m2 (map-put m1 \"str-key\" 100))\n              (m3 (map-put m2 'sym-key 'sym-val))\n              (m4 (map-put m3 (list 1 2) 'pair-val))\n              (m5 (map-put m4 #(3 4) 'vec-val))\n              (m6 (map-put m5 'nil-val-key nil))\n              (m7 (map-put m6 (list 1 2) 'pair-val-2))\n              (m8 (map-del m7 'sym-key))\n              (m9 (map-del m8 'sym-key))\n              (branch-a (map-put m1 'k 'a))\n              (branch-b (map-put m1 'k 'b))\n              (ord1 (map-put (map-put (map-put (make-map) 'a 1) 'b 2) #(9) '(x y)))\n              (ord2 (map-del (map-put (map-put (map-put (map-put (make-map) #(9) '(x y)) 'b 2) 'tmp 99) 'a 1) 'tmp))\n              (outer (map-put (make-map) ord1 'found-map-key))\n              (pid-map (map-put (make-map) (make-pid 2 7) 'pid-val))\n              (ks (map-keys m8)))\n         (list\n           (mapp m0) (mapp nil) (mapp '(1 2)) (if m0 'truthy 'falsy)\n           (format-sexp m0) (format-sexp m6) (format-sexp (list m8))\n           (map-len m0) (map-has m0 42)\n           (map-len m1) (map-get m1 \"str-key\")\n           (map-get m6 (list 1 2)) (map-get m7 (list 1 2))\n           (map-get branch-a 'k) (map-get branch-b 'k) (map-has m1 'k)\n           (map-get m7 42)\n           (map-get m7 \"str-key\")\n           (map-get m7 (vec 3 4))\n           (map-has m7 'nil-val-key) (map-get m7 'nil-val-key)\n           (map-has m7 'absent) (map-get m7 'absent)\n           (map-len m7) (map-len m8) (map-len m9)\n           (map-has m7 'sym-key) (map-has m8 'sym-key)\n           (length ks) (not (null (member #(3 4) ks)))\n           (equal ord1 ord2)\n           (equal branch-a branch-b)\n           (map-get outer ord2)\n           (map-get pid-map (make-pid 2 7))))", vec![
            true,
            None,
            None,
            sym("truthy"),
            "#<map:0>",
            "#<map:6>",
            "(#<map:5>)",
            0,
            None,
            1,
            None,
            sym("pair-val"),
            sym("pair-val-2"),
            sym("a"),
            sym("b"),
            None,
            "forty-two",
            100,
            sym("vec-val"),
            true,
            None,
            None,
            None,
            6,
            5,
            5,
            true,
            None,
            5,
            true,
            true,
            None,
            sym("found-map-key"),
            sym("pid-val")
        ], xae_make_env())) {
        if al_truthy(xae_assert_run("pmap-stress", "(defun pmap-put-loop (m i n)\n         (if (fx>= i n) m\n           (pmap-put-loop (map-put m (list 'k i) (fx* i i)) (fx+ i 1) n)))\n       (defun pmap-del-loop (m j n)\n         (if (fx>= j n) m\n           (pmap-del-loop (map-del m (list 'k (fx* j 2))) (fx+ j 1) n)))\n       (let* ((snap (pmap-put-loop (make-map) 0 500))\n              (m (pmap-del-loop snap 0 250)))\n         (list (map-len snap) (map-len m)\n               (map-get snap '(k 0)) (map-has m '(k 0))\n               (map-get snap '(k 498)) (map-has m '(k 498))\n               (map-get m '(k 499)) (map-get snap '(k 499))\n               (length (map-keys m))))", vec![500, 250, 0, None, 248004, None, 249001, 249001, 250], xae_make_env())) {
            if al_truthy(xae_assert_err("pmap-badtype", "(map-get '(1) 'a)", xae_make_env())) {
                if al_truthy(xae_assert_err("pmap-no-tbl", "(make-tbl)", xae_make_env())) {
                    xae_assert_err("pmap-no-tblp", "(tblp nil)", xae_make_env())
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

/// Suite 6: Pure Immutable Byte Operations (bytes)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_bytes() -> Val {
    let tmp = concat("/tmp/xae_bytes_", sys_time_ns().to_string(), ".bin");
    let code = concat("(let* ((orig (bytes-concat (list (bytes-byte 127) \"ELF\" (bytes-u32 0) (bytes-u64 72623859790382856))))\n                         (patched (bytes-patch-u32 orig 4 -1))\n                         (w (bytes-write-file patched \"", tmp, "\" 493))\n                         (st (sys-stat \"", tmp, "\"))\n                         (raw (read-file \"", tmp, "\"))\n                         (code (bytes-concat (list (bytes-byte 72) (bytes-byte 137) (bytes-byte 229) (bytes-byte 195))))\n                         (raw-c3a9 (bytes-concat (list (bytes-byte 195) (bytes-byte 169)))))\n                    (list\n                      (string-length orig)\n                      (string-length patched)\n                      (char-code-at orig 4) (char-code-at orig 7)\n                      (char-code-at patched 4) (char-code-at patched 7)\n                      (equal orig patched)\n                      (bytes-u32-at orig 4)\n                      (bytes-u32-at patched 4)\n                      (bytes-u64-at patched 8)\n                      (equal raw patched)\n                      (fxand (nth 2 st) 511)\n                      (string-length code) (char-code-at code 0) (char-code-at code 3)\n                      (string-length raw-c3a9) (char-code-at raw-c3a9 0) (char-code-at raw-c3a9 1)\n                      (bytes-concat nil)\n                      w))");
    let ok = if al_truthy(xae_assert_run("bytes-main", code, vec![
            16,
            16,
            0,
            0,
            255,
            255,
            None,
            0,
            4294967295,
            72623859790382856,
            true,
            493,
            4,
            72,
            195,
            2,
            195,
            169,
            "",
            true
        ], xae_make_env())) {
        if al_truthy(xae_assert_err("bytes-patch-short", "(bytes-patch-u32 \"abc\" 0 1)", xae_make_env())) {
            if al_truthy(xae_assert_err("bytes-patch-neg", "(bytes-patch-u32 \"abcd\" -1 1)", xae_make_env())) {
                if al_truthy(xae_assert_err("bytes-patch-oob", "(bytes-patch-u32 \"abcd\" 1 1)", xae_make_env())) {
                    if al_truthy(xae_assert_err("bytes-u32at-oob", "(bytes-u32-at \"abc\" 0)", xae_make_env())) {
                        if al_truthy(xae_assert_err("bytes-u64at-oob", "(bytes-u64-at \"abcdefg\" 0)", xae_make_env())) {
                            if al_truthy(xae_assert_err("bytes-no-buf", "(make-buf)", xae_make_env())) {
                                xae_assert_err("bytes-no-bufp", "(bufp nil)", xae_make_env())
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
        } else {
            None
        }
    } else {
        None
    };
    sys_unlink(tmp);
    ok
}

/// Suite 7: Zero-Alloc String Builtins (str)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_str() -> Val {
    if al_truthy(xae_assert_run("str-main", "(list\n         (char-code-at \"ABC\" 0)\n         (char-code-at \"ABC\" 2)\n         (char-code-at \"ABC\" -1)\n         (char-code-at \"ABC\" -3)\n         (string-eq-at \"hello world\" 0 \"hello\")\n         (string-eq-at \"hello world\" 6 \"world\")\n         (string-eq-at \"hello world\" 6 \"worlds\")\n         (string-eq-at \"hello world\" -1 \"h\")\n         (string-eq-at \"hello\" 5 \"\")\n         (string-eq-at \"hello\" 6 \"\")\n         (string-find \"abracadabra\" \"abra\" 0)\n         (string-find \"abracadabra\" \"abra\" 1)\n         (string-find \"abracadabra\" \"abra\" -10)\n         (string-find \"abracadabra\" \"xyz\" 0)\n         (string-find \"abracadabra\" \"abra\" 8)\n         (string-join '(\"a\" \"b\" \"c\") \"-\")\n         (string-join '(\"solo\") \",\")\n         (string-join nil \",\"))", vec![65, 67, 67, 65, true, true, None, None, true, None, 0, 7, 0, -1, -1, "a-b-c", "solo", ""], xae_make_env())) {
        if al_truthy(xae_assert_err("str-oob-pos", "(char-code-at \"ab\" 2)", xae_make_env())) {
            xae_assert_err("str-oob-neg", "(char-code-at \"ab\" -3)", xae_make_env())
        } else {
            None
        }
    } else {
        None
    }
}

/// Suite 8: Visibility Special Forms (vis)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_vis() -> Val {
    let env = xae_make_env();
    let (ok1, env1) = xae_assert_run_ex("vis-main", "(export public-fn another-fn)\n         (defun-local secret-helper (x) (+ x 100))\n         (defun public-fn (x) (secret-helper (* x 2)))\n         (list (export foo bar) (public-fn 7) (secret-helper 5))", vec![None, 114, 105], env);
    if al_truthy(ok1) {
        {
            let c1 = xae_try_call(env1, "public-fn", vec![10]);
            let c2 = xae_try_call(env1, "secret-helper", vec![10]);
            if al_truthy(head(c1)) {
                if al_truthy(xae_assert_ok("vis-c1", tail(c1), 120)) {
                    (if al_truthy(head(c2)) { xae_assert_ok("vis-c2", tail(c2), 110) } else { None })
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

/// Suite 9: In-Process JIT Builtin (jit)
/// Self-test helper asserting that evaluating source fails with an error message containing an expected substring.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_assert_err_msg(label: Val, src: Val, substr: Val, genv: Val) -> Val {
    let r = xae_try_run(src, genv);
    if (head(r).is_none() && stringp(tail(r)) && (string_find(tail(r), substr, 0) >= 0)) {
        true
    } else {
        print("FAIL", label, "EXPECTED ERR CONTAINING:", substr, "GOT:", xae_format_sexp(r));
        None
    }
}

/// Suite 9 self-test verifying xa-jit-call isolation, nested JIT calls, and rejection of host builtins/defvar.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_jit() -> Val {
    if al_truthy(xae_assert_run("jit-main", "(defun outer-val () 999)\n       (let* ((prog '((defun outer-val () 1)\n                      (defun-local helper (a b) (fx+ a b))\n                      (export entry)\n                      (defun entry (v k)\n                        (mv-let (x y) (values (vec-ref v 0) (helper (vec-ref v 1) k))\n                          (let ((m (map-put (make-map) 'sum (fx+ x y))))\n                            (list x y (outer-val) (map-get m 'sum)))))))\n              (jit-res (xa-jit-call prog \"entry\" (list #(10 20) 5)))\n              (nested-jit (xa-jit-call\n                            '((defun run (n)\n                                (xa-jit-call '((defun sq (z) (* z z))) \"sq\" (list n))))\n                            \"run\"\n                            '(9)))\n              (sym-arg-jit (xa-jit-call '((defun id (x) x)) \"id\" '(hello))))\n         (list jit-res (outer-val) nested-jit sym-arg-jit))", vec![vec![10, 25, 1, 35], 999, 81, sym("hello")], xae_make_env())) {
        if al_truthy(xae_assert_err_msg("jit-no-host-sys-exec", "(xa-jit-call '() \"sys-exec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))", "Unknown user function in xa-jit-call", xae_make_env())) {
            if al_truthy(xae_assert_err_msg("jit-no-host-read-file", "(xa-jit-call '() \"read-file\" '(\"/etc/passwd\"))", "Unknown user function in xa-jit-call", xae_make_env())) {
                if al_truthy(xae_assert_err_msg("jit-no-host-write-file", "(xa-jit-call '() \"write-file\" '(\"/tmp/xae_pwn_blocked\" \"x\"))", "Unknown user function in xa-jit-call", xae_make_env())) {
                    if al_truthy(xae_assert_err_msg("jit-no-defvar", "(xa-jit-call '((defvar myexec sys-exec)) \"myexec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))", "Pure error", xae_make_env())) {
                        xae_assert_err_msg("jit-unknown-user-fn", "(xa-jit-call '((defun foo (x) x)) \"bar\" '(1))", "Unknown user function in xa-jit-call", xae_make_env())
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

/// Suite 10: Erlang-Style Multicore Actors (actor)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_actor() -> Val {
    let env = xae_make_env();
    if al_truthy(xae_assert_run("actor-main", "(defun worker-sq (reply-to tag n)\n           (send reply-to (list tag (self) (map-put (make-map) 'sq (fx* n n)))))\n         (defun waiter-normal (parent)\n           (send parent (cons 'ready (self)))\n           (let ((cmd (recv)))\n             (send parent (cons 'done cmd))))\n         (defun waiter-crash (parent)\n           (send parent (cons 'ready-crash (self)))\n           (recv)\n           (error \"intentional-actor-crash\"))\n         (defun collect-sq (cnt acc)\n           (if (fx>= cnt 4)\n             acc\n             (let ((msg (recv)))\n               (collect-sq (fx+ cnt 1)\n                 (map-put acc (car msg) (map-get (car (cdr (cdr msg))) 'sq))))))\n         (let* ((me (self))\n                (p-manual (make-pid 0 1))\n                (p-other (make-pid 3 42))\n                (s1 (send me 'ping))\n                (r1 (recv))\n                (s2 (send me nil))\n                (r2 (recv-timeout 500))\n                (s3 (send me 123))\n                (r3 (recv-timeout 500))\n                (r-to (recv-timeout 15))\n                (w1 (spawn worker-sq (list me 'w1 3)))\n                (w2 (spawn worker-sq (list me 'w2 4)))\n                (w3 (spawn worker-sq (list me 'w3 5)))\n                (w4 (spawn worker-sq (list me 'w4 6)))\n                (acc (collect-sq 0 (make-map))))\n           (let* ((pn (spawn waiter-normal (list me)))\n                  (rdy-n (recv))\n                  (m-ok-n (monitor pn)))\n             (send pn 'go)\n             (let* ((done-n (recv))\n                    (down-n (recv))\n                    (pe (spawn waiter-crash (list me)))\n                    (rdy-e (recv))\n                    (m-ok-e (monitor pe)))\n               (send pe 'boom)\n               (let* ((down-e (recv))\n                      (m-ok-dead (monitor pn))\n                      (down-dead (recv))\n                      (ghost (make-pid 0 9999))\n                      (m-ok-ghost (monitor ghost))\n                      (down-ghost (recv)))\n                 (list\n                   (pidp me) (pidp nil) (if me 'truthy 'falsy)\n                   (equal me p-manual) (equal me p-other)\n                   (format-sexp me) (format-sexp p-other)\n                   s1 r1 s2 r2 s3 r3 (format-sexp r3) r-to\n                   (map-get acc 'w1) (map-get acc 'w2) (map-get acc 'w3) (map-get acc 'w4)\n                   (equal (cdr rdy-n) pn) m-ok-n done-n\n                   (equal down-n (list 'down pn 'normal))\n                   (equal (cdr rdy-e) pe) m-ok-e\n                   (equal down-e (list 'down pe 'error))\n                   m-ok-dead (equal down-dead (list 'down pn 'noproc))\n                   m-ok-ghost (equal down-ghost (list 'down ghost 'noproc)))))))", vec![
            true,
            None,
            sym("truthy"),
            true,
            None,
            "#<pid:0.1>",
            "#<pid:3.42>",
            sym("ping"),
            sym("ping"),
            None,
            cons(sym("ok"), None),
            123,
            cons(sym("ok"), 123),
            "(ok . 123)",
            None,
            9,
            16,
            25,
            36,
            true,
            true,
            cons(sym("done"), sym("go")),
            true,
            true,
            true,
            true,
            true,
            true,
            true,
            true
        ], env)) {
        if al_truthy(xae_assert_err("actor-send-clo", "(send (self) (lambda (x) x))", env)) {
            if al_truthy(xae_assert_err("actor-send-nest", "(send (self) (list 1 (vec (lambda (x) x))))", env)) {
                if al_truthy(xae_assert_err("actor-send-map", "(send (self) (map-put (make-map) 'f (lambda (x) x)))", env)) {
                    if al_truthy(xae_assert_err("actor-spawn-clo", "(spawn (lambda (x) x) (list (lambda (y) y)))", env)) {
                        xae_assert_err("actor-spawn-bad", "(spawn 123 nil)", env)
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

/// Suite 11: Real 2-Process Loopback TCP Distributed Messaging (dist)
/// Needs env ALIEN_NODE_COOKIE (>= 16 bytes, `make test` generates one); the child process inherits it via sys-exec.
/// Helper worker executed in child OS process via `--dist-node2 <p1> <p2> <echo-lid>`
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_run_dist_node2(p1_str: Val, p2_str: Val, elid_str: Val) -> Val {
    let env2 = xae_make_env();
    let code = concat("(let* ((ok-l (node-listen 2 ", p2_str, "))\n                         (ok-c (node-connect 1 \"127.0.0.1\" ", p1_str, "))\n                         (raw-bin (bytes-concat (list (bytes-u32 -1) (bytes-byte 195) (bytes-byte 169))))\n                         (pm (map-put (map-put (make-map) 'k1 #(10 20)) \"bin\" raw-bin))\n                         (payload (list 'hello 1000000000000000000000123456789 nil (cons 'dot 99) pm (self) \"dist-utf8-ok\"))\n                         (target-main (make-pid 1 1))\n                         (target-echo (make-pid 1 ", elid_str, ")))\n                    (send target-main (list 'ready-n2 (self) ", p2_str, "))\n                    (let ((ack (recv-timeout 5000)))\n                      (send target-echo (cons (self) payload))\n                      (send target-main (list 'direct-hi (self) 777))\n                      (let ((reply (recv-timeout 5000)))\n                        (list ok-l ok-c (format-sexp (self)) (car ack)\n                              (car reply) (car (cdr reply))\n                              (equal (car (cdr (cdr (cdr reply)))) payload)\n                              (string-length (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\"))\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 4)\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 5)))))");
    let r = xae_try_run(code, env2);
    let err_unconn = xae_try_run("(send (make-pid 99 1) 'nope)", env2);
    if (al_truthy(head(r)) &&
        head(err_unconn).is_none() &&
        (tail(r) == vec![true, true, "#<pid:2.1>", sym("ok"), sym("ok"), sym("echo-from"), true, 6, 195, 169])) {
        print("DIST_NODE2_PASS");
        0
    } else {
        print("DIST_NODE2_FAIL", xae_format_sexp(r), xae_format_sexp(err_unconn));
        1
    }
}

/// Helper actor thread invoking the evaluator binary with --dist-node2 via sys-exec and reporting its result to parent.
// !caps: (!exec !actors)
pub fn xae_dist_child_runner(parent: Val, exe: Val, p1_s: Val, p2_s: Val, elid_s: Val) -> Val {
    let res = sys_exec(vec![exe, "--dist-node2", p1_s, p2_s, elid_s], "");
    send(parent, cons(sym("child-done"), res))
}

/// Ports are chosen below the kernel ephemeral range (32768-60999) so outgoing
/// connections cannot steal them; a bind collision is retried on a fresh port pair.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_dist() -> Val {
    xae_test_dist_try(3)
}

/// Retries Suite 11 distributed loopback TCP tests up to left times on fresh non-ephemeral port pairs.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_dist_try(left: Val) -> Val {
    if al_truthy(xae_test_dist_at(al_wrap((19000 + al_mod((sys_time_ns() >> 7), 990))))) {
        true
    } else if (left > 1) {
        xae_test_dist_try(al_wrap((left - 1)))
    } else {
        None
    }
}

/// Executes one 2-process loopback TCP actor round-trip test using ports base and base+1.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_dist_at(base: Val) -> Val {
    let exe = head(sys_argv());
    let p1 = base;
    let p2 = al_wrap((base + 1));
    let p1_s = p1.to_string();
    let p2_s = p2.to_string();
    let env1 = xae_make_env();
    let (init_ok, init_val, env2) = xae_try_run_ex(concat("(defun remote-echo ()\n             (let ((msg (recv)))\n               (let ((reply-to (car msg))\n                     (payload (cdr msg)))\n                 (send reply-to (list 'echo-from (self) payload)))))\n           (let* ((ok-l (node-listen 1 ", p1_s, "))\n                  (me1 (self))\n                  (echo-pid (spawn remote-echo nil)))\n             (list ok-l (format-sexp me1) echo-pid))"), env1);
    if (!al_truthy(init_ok)) {
        print("FAIL dist-init", init_val);
        None
    } else {
        let ok_l = nth(0, init_val);
        let me1_s = nth(1, init_val);
        let echo_pid = nth(2, init_val);
        let elid_s = xae_pid_local_id(echo_pid).to_string();
        let driver = spawn(xae_dist_child_runner, vec![self_(), exe, p1_s, p2_s, elid_s]);
        let (n2_ok, n2_val, env3) = xae_try_run_ex("(let ((m1 (recv-timeout 5000)))\n                 (if (and (pairp m1) (pairp (cdr m1)) (eq (car (cdr m1)) 'ready-n2))\n                   (let* ((rpid (nth 1 (cdr m1)))\n                          (rport (nth 2 (cdr m1)))\n                          (ok-c (node-connect 2 \"127.0.0.1\" rport)))\n                     (send rpid 'go-n2)\n                     (let ((direct (recv-timeout 5000)))\n                       (list ok-c direct)))\n                   (list 'bad-m1 m1)))", env2);
        let child_msg = recv_timeout(5000);
        let c_ok = (
            pairp(child_msg) &&
            (pairp(tail(child_msg)) && al_eq(head(tail(child_msg)), sym("child-done")))
        );
        let c_res = (if al_truthy(c_ok) { tail(tail(child_msg)) } else { None });
        let c_rc = (if al_truthy(c_ok) { nth(0, c_res) } else { -1 });
        let c_out = (if al_truthy(c_ok) { nth(1, c_res) } else { "" });
        if al_truthy(xae_assert_ok("dist-ok-l", ok_l, true)) {
            if al_truthy(xae_assert_ok("dist-me1", me1_s, "#<pid:1.1>")) {
                if al_truthy(xae_assert_ok("dist-n1-rx", (if al_truthy(n2_ok) { n2_val } else { None }), vec![true, cons(sym("ok"), vec![sym("direct-hi"), make_pid(2, 1), 777])])) {
                    if al_truthy(xae_assert_ok("dist-child-rc", c_rc, 0)) {
                        if al_truthy(xae_assert_ok("dist-child-out", (string_find(c_out, "DIST_NODE2_PASS", 0) >= 0), true)) {
                            xae_assert_err("dist-unconn", "(send (make-pid 99 1) 'nope)", env3)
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

/// Suite 12: OS Builtins (sys)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_sys() -> Val {
    let dir = concat("/tmp/xae_sys_", sys_time_ns().to_string());
    let f1 = concat(dir, "/alpha.txt");
    let f2 = concat(dir, "/beta.txt");
    let code = concat("(let* ((av (sys-argv))\n                         (t0 (sys-time-ns))\n                         (mk (sys-mkdir \"", dir, "\"))\n                         (st-d (sys-stat \"", dir, "\"))\n                         (wf (write-file \"", f1, "\" \"hello-sys\"))\n                         (st-f (sys-stat \"", f1, "\"))\n                         (rd1 (sys-readdir \"", dir, "\"))\n                         (rn (sys-rename \"", f1, "\" \"", f2, "\"))\n                         (st-old (sys-stat \"", f1, "\"))\n                         (st-new (sys-stat \"", f2, "\"))\n                         (rd2 (sys-readdir \"", dir, "\"))\n                         (ex (sys-exec '(\"/bin/cat\") \"pipe-ok\"))\n                         (ul (sys-unlink \"", f2, "\"))\n                         (st-gone (sys-stat \"", f2, "\"))\n                         (t1 (sys-time-ns)))\n                    (list\n                      (and (pairp av) (stringp (car av)))\n                      mk\n                      (nth 3 st-d)\n                      wf\n                      (nth 0 st-f)\n                      (nth 3 st-f)\n                      (not (null (member \"alpha.txt\" rd1)))\n                      rn\n                      st-old\n                      (nth 0 st-new)\n                      (not (null (member \"beta.txt\" rd2)))\n                      ex\n                      ul\n                      st-gone\n                      (>= t1 t0)))");
    let ok = xae_assert_run("sys-main", code, vec![
        true,
        true,
        true,
        true,
        9,
        None,
        true,
        true,
        None,
        9,
        true,
        vec![0, "pipe-ok", ""],
        true,
        None,
        true
    ], xae_make_env());
    sys_unlink(f1);
    sys_unlink(f2);
    sys_exec(vec!["/bin/rmdir", dir], "");
    ok
}

/// Suite 13: Wave 1-3 Builtins, pvec, defstruct, match & sequential pmap (v2)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_v2() -> Val {
    if al_truthy(xae_assert_run("v2-main", "(defstruct xpt x y)\n       (defstruct tpt (x i64) (y i64))\n       (defstruct tbox (val i64))\n       (defstruct lpt (a b))\n       (defun typed-add ((x i64) (y i64)) -> i64 (+ x y))\n       (defun-local typed-scale ((p tpt) (k i64)) -> i64 (fx* (tpt-x p) k))\n       (defun msum (xs acc)\n         (match xs\n           (nil acc)\n           ((cons h tl) (msum tl (fx+ acc h)))))\n       (let* ((sl (slice (slice \"xxFooBarzz\" 2 8) 3 6))\n              (mp (map-from-pairs '((a . 1) (b . 2))))\n              (mm (map-merge mp (map-from-pairs '((b . 9) (c . 3)))))\n              (va (f64-vec-from-list (list (f64 \"1.5\") 2)))\n              (vb (f64-vec-from-list '(4 5)))\n              (pv (pvec-push (pvec-push (pvec-empty) 10) 20))\n              (pv2 (pvec-set pv 0 99))\n              (pt (make-xpt 3 4))\n              (tp (make-tpt 5 6))\n              (tb (make-tbox 42))\n              (lp (make-lpt 8 9)))\n         (list\n           (bytes-skip-ws \"  \\tfoo\" 0)\n           (bytes-scan-atom \"foo(bar)\" 0)\n           (bytes-find-byte \"hello\" 0 108)\n           (bytes-find-byte \"hello\" 0 122)\n           (bytes-i64-at (bytes-u64 -7) 0)\n           (slicep sl) (slice-len sl) (slice-ref sl -1)\n           (slice-to-string sl) (slice-to-symbol sl) (slice-eq sl \"Bar\")\n           (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)\n           (f64p (f64 1)) (f64->int (f64 \"3.9\")) (f64->str (f64sqrt (f64 \"2.25\")))\n           (f64->str (f64/ (f64- (f64* (f64+ (f64 1) (f64 2)) (f64 3)) (f64 1)) (f64 4)))\n           (f64< (f64 1) (f64 2)) (f64> (f64 2) (f64 1)) (f64= (f64 2) (f64 \"2.0\"))\n           (f64-vec-len va) (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-dot va vb))\n           (pvecp pv) (pvec-len pv) (pvec-ref pv 0) (pvec-ref pv2 0) (pvec-ref pv2 -1)\n           (pmap (lambda (x) (fx* x x)) '(1 2 3 4))\n           (xpt-p pt) (xpt-x (xpt-with-x pt 7))\n           (tpt-p tp) (tpt-y tp) (tbox-p tb) (tbox-val tb) (lpt-p lp) (lpt-b lp)\n           (typed-add 10 20) (typed-scale tp 3)\n           (match pt ((xpt a b) (fx+ a b)) (_ 0))\n           (msum '(1 2 3 4 5) 0)))", vec![
            3,
            3,
            2,
            -1,
            -7,
            true,
            3,
            114,
            "Bar",
            sym("bar"),
            true,
            1,
            9,
            3,
            true,
            3,
            "1.5",
            "2.0",
            true,
            true,
            true,
            2,
            "1.5",
            "16.0",
            true,
            2,
            10,
            99,
            20,
            vec![1, 4, 9, 16],
            true,
            7,
            true,
            6,
            true,
            42,
            true,
            9,
            30,
            15,
            7,
            15
        ], xae_make_env())) {
        if al_truthy(xae_assert_run("v2-short-syntax", "(struct dpt (x i64) (y i64))\n       (def dadd ((a i64) (b i64)) -> i64 (+ a b))\n       (def- dmul2 (x) (* x 2))\n       (bind (q r) (values 7 8)\n         (let* ((dp (make-dpt q r))\n                (m0 (map 'a 10 'b 20))\n                (m1 (put m0 'c 30))\n                (m2 (del m1 'a))\n                (v0 (put #(1 2 3) 1 99))\n                (sl (slice \"hello\" 1 4)))\n           (list\n             (dpt-p dp) (dpt-x (dpt-with-x dp 9)) (dadd (dpt-x dp) (dpt-y dp)) (dmul2 6)\n             (len (map)) (len m0) (get m0 'a) (has m0 'b) (get m1 'c) (has m2 'a)\n             (at v0 1) (at v0 -1)\n             (len \"hello\") (len #(1 2 3 4)) (len '(1 2)) (len nil) (len sl)\n             (at \"hello\" 1) (at \"hello\" -1) (at '(10 20 30) 1) (at sl 0)\n             (str 42) (str (f64 \"1.5\")) (str 'abc) (str \"hi\") (str sl)\n             (sym \"foo\") (sym sl) (sym 'bar)\n             (int \"42\") (int (f64 \"3.9\")) (int 7)\n             (cat \"ab\" \"cd\") (sub \"abcdef\" 1 4) (byte \"ABC\" 1) (byte \"ABC\" -1)\n             (str (+ (f64 \"1.5\") (f64 \"2.5\")))\n             (str (- (f64 \"5.0\") (f64 \"1.5\")))\n             (str (f64- (f64 \"0.0\") (f64 \"2.5\")))\n             (str (* (f64 \"2.0\") (f64 \"3.5\")))\n             (str (/ (f64 \"7.0\") (f64 \"2.0\")))\n             (< (f64 \"1.5\") (f64 \"2.5\"))\n             (> (f64 \"2.5\") (f64 \"1.5\"))\n             (= (f64 \"2.0\") (f64 2)))))", vec![
                true,
                9,
                15,
                12,
                0,
                2,
                10,
                true,
                30,
                None,
                99,
                3,
                5,
                4,
                2,
                0,
                3,
                101,
                111,
                20,
                101,
                "42",
                "1.5",
                "abc",
                "hi",
                "ell",
                sym("foo"),
                sym("ell"),
                sym("bar"),
                42,
                3,
                7,
                "abcd",
                "bcd",
                66,
                67,
                "4.0",
                "3.5",
                "-2.5",
                "7.0",
                "3.5",
                true,
                true,
                true
            ], xae_make_env())) {
            if al_truthy(xae_assert_run("v2-contracts-and-wave1", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def abs-val ((x i64)) -> i64\n         (ensures (>= result 0))\n         (if (< x 0) (- 0 x) x))\n       (let* ((iv0 (i64-vec-make 3 10))\n              (iv1 (i64-vec-from-list '(1 2 3 4)))\n              (iv2 (i64-vec-set iv0 1 25))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (fv-add (f64-vec-add fv1 fv2))\n              (fv-mul (f64-vec-mul fv1 fv2))\n              (fv-sc (f64-vec-scale fv1 (f64 \"2.0\")))\n              (fv-set (f64-vec-set fv1 1 5))\n              (fv-put (put fv1 -1 9)))\n         (list\n           (clamp 5 1 10) (clamp -3 1 10) (clamp 99 1 10)\n           (abs-val -7) (abs-val 4)\n           (i64-vecp iv0) (i64-vecp '(1 2))\n           (i64-vec-len iv0) (i64-vec-ref iv2 1) (i64-vec-ref iv0 1) (i64-vec-ref iv1 -1)\n           (i64-vec-sum iv1) (i64-vec-sum iv2)\n           (len iv1) (at iv1 2) (i64-vec-ref (put iv1 0 99) 0)\n           (f64->str (f64-vec-sum fv-add))\n           (f64->str (f64-vec-sum fv-mul))\n           (f64->str (f64-vec-sum fv-sc))\n           (f64->str (f64-vec-sum fv-set))\n           (f64->str (f64-vec-ref fv-put 1))))", vec![
                    5,
                    1,
                    10,
                    7,
                    4,
                    true,
                    None,
                    3,
                    25,
                    10,
                    4,
                    10,
                    45,
                    4,
                    3,
                    99,
                    "10.0",
                    "13.0",
                    "8.0",
                    "6.5",
                    "9.0"
                ], xae_make_env())) {
                if al_truthy(xae_assert_err("v2-contract-requires-err", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (clamp 5 10 1)", xae_make_env_ct())) {
                    if al_truthy(xae_assert_run("v2-contract-off-by-default", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def bad-dec ((n i64)) -> i64 (decreases n) n)\n       (def pos ((x i64 (> x 0))) -> (i64 (> result 0)) (- x 5))\n       (list (clamp 5 10 1) (bad-dec -1) (pos 1))", vec![10, -1, -4], xae_make_env())) {
                        if al_truthy(xae_assert_err("v2-contract-ensures-err", "(def bad-abs ((x i64)) -> i64\n         (ensures (>= result 0))\n         x)\n       (bad-abs -5)", xae_make_env_ct())) {
                            if al_truthy(xae_assert_run("v2-data-decreases-axpy", "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n       (def eval-expr ((e Expr)) -> i64\n         (match e\n           ((Lit n) n)\n           ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n       (def sum-to ((n i64)) -> i64\n         (requires (>= n 0))\n         (decreases n)\n         (ensures (>= result 0))\n         (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n       (let* ((e (Add (Lit 10) (Add (Lit 20) (Lit 12))))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (ax (f64-vec-axpy (f64 \"2.0\") fv1 fv2)))\n         (list\n           (expr-p e) (expr-p (Lit 1)) (expr-p #(1 2))\n           (lit-p (Lit 5)) (add-p (Lit 5)) (add-p e)\n           (lit-n (Lit 7)) (lit-n (add-a e))\n           (eval-expr e)\n           (sum-to 5)\n           (f64->str (f64-vec-sum ax))\n           (mmap-file \"/dev/null\")))", vec![true, true, None, true, None, true, 7, 10, 42, 15, "14.0", ""], xae_make_env())) {
                                if al_truthy(xae_assert_err("v2-contract-decreases-err", "(def bad-dec ((n i64)) -> i64\n         (decreases n)\n         n)\n       (bad-dec -1)", xae_make_env_ct())) {
                                    if al_truthy(xae_assert_run("v2-adt-0field-match", "(data Opt (None) (Some (val i64)))\n       (def opt-or ((o Opt) (d i64)) -> i64\n         (match o (None d) ((Some v) v)))\n       (list (opt-or (Some 42) 77) (opt-or (None) 77))", vec![42, 77], xae_make_env())) {
                                        if al_truthy(xae_assert_err("v2-match-dup-pvar", "(match (cons 1 2) ((cons x x) x))", xae_make_env())) {
                                            if al_truthy(xae_assert_err("v2-match-dup-or-pvar", "(match (cons 1 2) ((cons (or x y) x) x))", xae_make_env())) {
                                                if al_truthy(xae_assert_run("v2-match-valid-or-pvar", "(match (cons 7 2) ((or (cons x 1) (cons x 2)) x) (_ 0))", 7, xae_make_env())) {
                                                    if al_truthy(xae_assert_err("v2-data-dup-variant", "(data Dup (A) (A))", xae_make_env())) {
                                                        if al_truthy(xae_assert_err("v2-data-dup-variant-case", "(data DupCase (Foo) (foo))", xae_make_env())) {
                                                            if al_truthy(xae_assert_err("v2-data-redef-same-name", "(data Redef (R1)) (data Redef (R2))", xae_make_env())) {
                                                                if al_truthy(xae_assert_run("v2-adt-top-t-wildcard-vs-nested", "(data FlagBox (FB (v any)) (FBEmpty))\n       (list\n         (match (FB 42) ((FBEmpty) 1) (t 2))\n         (match (FB nil) ((FB t) 1) (t 2))\n         (match (FB t) ((FB t) 1) (t 2))\n         (match 5 (t 1) (_ 2)))", vec![2, 2, 1, 2], xae_make_env())) {
                                                                    if al_truthy(xae_assert_err("v2-data-hash-collision", "(data aaaa (V1)) (data dlbz (V2))", xae_make_env())) {
                                                                        xae_assert_err("v2-data-over-64-variants", "(data TooMany\n         v0 v1 v2 v3 v4 v5 v6 v7 v8 v9\n         v10 v11 v12 v13 v14 v15 v16 v17 v18 v19\n         v20 v21 v22 v23 v24 v25 v26 v27 v28 v29\n         v30 v31 v32 v33 v34 v35 v36 v37 v38 v39\n         v40 v41 v42 v43 v44 v45 v46 v47 v48 v49\n         v50 v51 v52 v53 v54 v55 v56 v57 v58 v59\n         v60 v61 v62 v63 v64)", xae_make_env())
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Suite 14: Sprint 2-4 Parity (27 packed vecs, !T, !caps, with-arena, generics, refinements, :when, recv-match, module/import)
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_sprint234() -> Val {
    if al_truthy(xae_assert_run("sp234-packed-vecs", "(let* ((fv0 (f32-vec-make 3 (f64 \"1.5\")))\n              (fv1 (f32-vec-from-list (list 2 (f64 \"3.5\") -1)))\n              (fv2 (f32-vec-set fv1 -1 (f64 \"4.0\")))\n              (fva (f32-vec-add fv0 fv2))\n              (fvs (f32-vec-scale fv1 (f64 \"2.0\")))\n              (iv0 (i32-vec-make 2 2147483647))\n              (iv1 (i32-vec-from-list '(1 2)))\n              (iv-wrap (i32-vec-add iv0 iv1))\n              (iv-big (i32-vec-from-list '(2147483647 2147483647)))\n              (iv-d1 (i32-vec-from-list '(46341 46341)))\n              (iv-set (i32-vec-set iv1 -1 -5))\n              (uv0 (u8-vec-make 4 65))\n              (uv1 (u8-vec-from-list '(10 65 200 65 255)))\n              (uv2 (u8-vec-set uv1 -1 0)))\n         (list\n           (f32-vecp fv0) (f32-vecp uv0) (f32-vec-len fv0)\n           (f64->str (f32-vec-ref fv0 1)) (f64->str (f32-vec-ref fv2 -1))\n           (f64->str (f32-vec-ref fv1 2))\n           (f64->str (f32-vec-dot fv0 fv2))\n           (f64->str (f32-vec-sum fva))\n           (f64->str (f32-vec-sum fvs))\n           (i32-vecp iv0) (i32-vec-len iv-wrap)\n           (i32-vec-ref iv-wrap 0) (i32-vec-ref iv-wrap -1)\n           (i32-vec-ref iv-set 1)\n           (i32-vec-sum iv-big)\n           (i32-vec-dot iv-d1 iv-d1)\n           (u8-vecp uv1) (u8-vec-len uv1)\n           (u8-vec-ref uv1 -1) (u8-vec-ref uv2 4)\n           (u8-vec-find uv1 65 0) (u8-vec-find uv1 65 2) (u8-vec-find uv1 99 0)\n           (u8-vec-sum uv1)\n           (len fv0) (len iv1) (len uv1)\n           (f64->str (at fv1 1)) (at iv-set -1) (at uv1 2)\n           (i32-vec-ref (put iv1 0 77) 0) (u8-vec-ref (put uv2 0 123) 0)\n           (equal (f32-vec-from-list '(1 2)) (f32-vec-from-list '(1 2)))\n           (equal (i32-vec-from-list '(1 2)) (i32-vec-from-list '(1 3)))\n           (equal (u8-vec-from-list '(1 2)) (u8-vec-from-list '(1 2)))\n           (progn (send (self) (list fv0 iv1 uv1))\n                  (let ((m (recv)))\n                    (list (f32-vecp (nth 0 m)) (i32-vec-sum (nth 1 m)) (u8-vec-sum (nth 2 m)))))))", vec![
            true,
            None,
            3,
            "1.5",
            "4.0",
            "-1.0",
            "14.25",
            "14.0",
            "9.0",
            true,
            2,
            -2147483648,
            -2147483647,
            -5,
            4294967294,
            4294976562,
            true,
            5,
            255,
            0,
            1,
            3,
            -1,
            595,
            3,
            2,
            5,
            "3.5",
            -5,
            200,
            77,
            123,
            true,
            None,
            true,
            vec![true, 3, 595]
        ], xae_make_env())) {
        if al_truthy(xae_assert_err("sp234-u8-find-neg", "(u8-vec-find (u8-vec-from-list '(1 2)) 1 -1)", xae_make_env())) {
            if al_truthy(xae_assert_err("sp234-u8-find-oob", "(u8-vec-find (u8-vec-from-list '(1 2)) 1 3)", xae_make_env())) {
                if al_truthy(xae_assert_err("sp234-u8-oob-val", "(u8-vec-make 2 256)", xae_make_env())) {
                    if al_truthy(xae_assert_err("sp234-i32-oob-val", "(i32-vec-from-list '(2147483648))", xae_make_env())) {
                        if al_truthy(xae_assert_err("sp234-f32-len-mis", "(f32-vec-dot (f32-vec-make 2 1) (f32-vec-make 3 1))", xae_make_env())) {
                            if al_truthy(xae_assert_run("sp234-arena-caps-gen-ref-when", "(data (Option a) (None) (Some (val a)))\n       (data (Result a e) (Ok (val a)) (Err (err e)))\n       (struct (Box a) (val a))\n       (def mk-pos ((x i64 (> x 0))) -> (i64 (> result 0))\n         (+ x 1))\n       (def safe-opt ((o (Option i64))) -> ((Option i64) (some-p result)) (!io !fs-ro)\n         o)\n       (def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n         (funcall f x))\n       (def fall ((o (Option i64))) -> i64\n         (match o\n           ((Some v) :when (> v 10) v)\n           ((Some v) (+ v 100))\n           (None -1)))\n       (def var-fall ((x i64)) -> i64\n         (match x\n           (n :when (> n 5) (* n 2))\n           (_ 0)))\n       (with-arena\n         (let (((v !f32-vec) (f32-vec-make 2 3))\n               ((bx (Box (Option i64))) (make-box (Some 12))))\n           (list\n             (mk-pos 4)\n             (some-val (safe-opt (box-val bx)))\n             (fall (box-val bx))\n             (fall (Some 3))\n             (fall (None))\n             (var-fall 7)\n             (var-fall 3)\n             (ok-p (Ok 1)) (err-p (Err \"e\"))\n             (box-p bx) (f64->int (f32-vec-sum v)))))", vec![5, 12, 12, 103, -1, 14, 0, true, true, true, 6], xae_make_env())) {
                                if al_truthy(xae_assert_err("sp234-bad-param-ref", "(def mk-pos ((x i64 (> x 0))) -> i64 x) (mk-pos 0)", xae_make_env_ct())) {
                                    if al_truthy(xae_assert_err("sp234-bad-ret-ref", "(def mk-bad ((x i64)) -> (i64 (> result 0)) (- x 10)) (mk-bad 5)", xae_make_env_ct())) {
                                        if al_truthy(xae_assert_err("sp234-bad-cap", "(def f (x) (!pure !io) x)", xae_make_env())) {
                                            if al_truthy(xae_assert_err("sp234-reject-pure-cap", "(def f (x) !pure x)", xae_make_env())) {
                                                if al_truthy(xae_assert_err("sp234-reject-defvar", "(defvar g 1)", xae_make_env())) {
                                                    if al_truthy(xae_assert_err("sp234-reject-setq", "(let ((x 1)) (setq x 2))", xae_make_env())) {
                                                        if al_truthy(xae_assert_err("sp234-reject-while", "(while nil 1)", xae_make_env())) {
                                                            if al_truthy(xae_assert_run("sp234-accept-dyn-cap", "(def f (g x) (!io !dyn) (funcall g x)) (f (lambda (u) (+ u 1)) 41)", 42, xae_make_env())) {
                                                                if al_truthy(xae_assert_err("sp234-bad-bang", "(def f ((x !i64)) x)", xae_make_env())) {
                                                                    if al_truthy(xae_assert_run("sp234-bigint-str-idx-and-arena-depth", "(def arena-n (n) (if (= n 0) 7 (with-arena (arena-n (- n 1)))))\n       (def arena-esc (n) (if (= n 0) (return-val 9) (with-arena (arena-esc (- n 1)))))\n       (list\n         (xa-try (lambda () (string-ref \"abc\" 18446744073709551616)))\n         (xa-try (lambda () (char-code-at \"abc\" -9223372036854775809)))\n         (arena-n 64)\n         (xa-try (lambda () (arena-n 65)))\n         (catch-return (arena-esc 40))\n         (arena-n 64))", vec![
                                                                            vec![sym("err"), "Expected integer\n"],
                                                                            vec![sym("err"), "Expected integer\n"],
                                                                            7,
                                                                            vec![sym("err"), "with-arena nesting depth exceeded"],
                                                                            9,
                                                                            7
                                                                        ], xae_make_env())) {
                                                                        if al_truthy(xae_assert_run("sp234-recv-match", "(data Msg (Ping (n i64)) (Pong (s str)))\n       (defun sender (p)\n         (send p (Pong \"hi\"))\n         (send p (Ping 42)))\n       (let ((me (self)))\n         (send me 1)\n         (send me 20)\n         (send me 3)\n         (let* ((a (recv-match\n                     (n :when (> n 10) n)))\n                (b (recv-match\n                     ((:after 0) 'empty)))\n                (c (recv-match\n                     (x :when (< x 5) (* x 10))\n                     ((:after 0) 'none)))\n                (d (recv-timeout 100)))\n           (spawn sender (list me))\n           (let* ((p1 (recv-match\n                        ((Ping v) :when (> v 10) v)\n                        ((:after 2000) -1)))\n                  (s1 (recv-match\n                        ((Pong s) s)\n                        ((:after 2000) \"miss\"))))\n             (list a b c d p1 s1))))", vec![20, sym("empty"), 10, cons(sym("ok"), 3), 42, "hi"], xae_make_env())) {
                                                                            if al_truthy(xae_assert_run("sp234-module-import", "(module Core\n         (export Pair make-pair pair-a Option None Some box-it Box make-box box-val)\n         (data (Option a) (None) (Some (val a)))\n         (struct (Box a) (val a))\n         (struct Pair (a i64) (b i64))\n         (def box-it ((x i64)) -> (Box i64) (make-box x)))\n       (module Use\n         (export run-use)\n         (import Core :only (make-pair pair-a Some None box-it box-val) :as c)\n         (import Core)\n         (def run-use ((k i64)) -> i64\n           (let* ((p (c/make-pair k 9))\n                  (bx (c/box-it (c/pair-a p)))\n                  (o (Some (box-val bx))))\n             (match o\n               ((Some v) :when (> v 0) v)\n               ((Some _) 0)\n               (None -1)))))\n       (import Use :as u)\n       (list (u/run-use 7) (u/run-use -2))", vec![7, 0], xae_make_env())) {
                                                                                if al_truthy(xae_assert_err("sp234-mod-unexported", "(module A (export pub) (def priv () 1) (def pub () (priv)))\n       (module B (import A) (def f () (A/priv)))", xae_make_env())) {
                                                                                    if al_truthy(xae_assert_run("sp234-parlet-future-pmapvec-pfold", "(module ParMod\n         (export compute)\n         (def compute ((x i64)) -> (list any)\n           (par-let (((x i64) (+ x 10))\n                     (y x))\n             (let* ((f1 (future (+ x y)))\n                    (f2 (future (+ x y)))\n                    (flazy (future (/ 1 0)))\n                    (v (pmap-vec (lambda (n) (* n 2)) #(1 2 3)))\n                    (f64s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\")))))\n                    (f32s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f32-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))))\n               (list\n                 (+ x y)\n                 (futurep f1)\n                 (futurep flazy)\n                 (futurep 42)\n                 (functionp f1)\n                 (vecp f1)\n                 (format-sexp f1)\n                 (equal f1 f1)\n                 (equal f1 f2)\n                 (force f1)\n                 (force f1)\n                 (pfold (lambda (k) k) (lambda (a b) (cons b a)) nil '(1 2 3))\n                 (pfold (lambda (k) (+ k 1)) (lambda (a b) (+ a b)) 0 v)\n                 (pfold (lambda (k) k) (lambda (a b) (- a b)) 100 (i64-vec-from-list '(10 20 30)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (i32-vec-from-list '(4 5)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (u8-vec-from-list '(1 2 3)))\n                 (f64->str f64s)\n                 (f64->str f32s))))))\n       (import ParMod :only (compute))\n       (list (let ((f (future (/ 1 0)))) 42) (compute 5))", vec![
                                                                                            42,
                                                                                            vec![
                                                                                                20,
                                                                                                true,
                                                                                                true,
                                                                                                None,
                                                                                                None,
                                                                                                None,
                                                                                                "#<future>",
                                                                                                true,
                                                                                                None,
                                                                                                20,
                                                                                                20,
                                                                                                vec![3, 2, 1],
                                                                                                15,
                                                                                                40,
                                                                                                9,
                                                                                                6,
                                                                                                "4.0",
                                                                                                "4.0"
                                                                                            ]
                                                                                        ], xae_make_env())) {
                                                                                        if al_truthy(xae_assert_err("sp234-force-non-future", "(force 42)", xae_make_env())) {
                                                                                            if al_truthy(xae_assert_err("sp234-force-lazy-err", "(let ((f (future (/ 1 0)))) (force f))", xae_make_env())) {
                                                                                                if al_truthy(xae_assert_err("sp234-call-future", "((future 1))", xae_make_env())) {
                                                                                                    if al_truthy(xae_assert_err("sp234-pmapvec-non-vec", "(pmap-vec (lambda (x) x) '(1 2))", xae_make_env())) {
                                                                                                        if al_truthy(xae_assert_err("sp234-pfold-dotted", "(pfold (lambda (x) x) + 0 '(1 . 2))", xae_make_env())) {
                                                                                                            if al_truthy(xae_assert_run("sp234-future-memo", "(let ((f (future (vec 1 2)))) (eq (force f) (force f)))", true, xae_make_env())) {
                                                                                                                if al_truthy(xae_assert_err("sp234-future-send-reject", "(send (self) (future 42))", xae_make_env())) {
                                                                                                                    if al_truthy(xae_assert_run("sp234-future-spawn-capture", "(let ((me (self)) (f (future 42))) (spawn (lambda () (send me (force f))) nil) (recv))", 42, xae_make_env())) {
                                                                                                                        if al_truthy(xae_assert_err("sp234-parlet-dup", "(par-let ((x 1) (x 2)) x)", xae_make_env())) {
                                                                                                                            xae_assert_err("sp234-let-dup", "(let ((x 1) (x 2)) x)", xae_make_env())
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

/// Dispatches a single built-in self-test suite by short name across all 15 verification suites.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_run_suite_by_name(nm: Val) -> Val {
    if (nm == "vec") {
        xae_test_vec()
    } else if (nm == "mv") {
        xae_test_mv()
    } else if (nm == "fx") {
        xae_test_fx()
    } else if (nm == "case") {
        xae_test_case()
    } else if (nm == "pmap") {
        xae_test_pmap()
    } else if (nm == "bytes") {
        xae_test_bytes()
    } else if (nm == "str") {
        xae_test_str()
    } else if (nm == "vis") {
        xae_test_vis()
    } else if (nm == "jit") {
        xae_test_jit()
    } else if (nm == "actor") {
        xae_test_actor()
    } else if (nm == "dist") {
        xae_test_dist()
    } else if (nm == "sys") {
        xae_test_sys()
    } else if (nm == "v2") {
        xae_test_v2()
    } else if (nm == "sprint234") {
        xae_test_sprint234()
    } else if (nm == "parity") {
        xae_test_parity()
    } else {
        None
    }
}

/// An error (or return-val unwinding) must not leave stale recursion-depth /
/// pending-return-check state behind in a reused environment.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_parity_state_reuse() -> Val {
    let (ok, _v, env) = xae_try_run_ex("(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (def tt ((n i64)) -> i64 (if (= n 0) 0 (+ 1 (tt (- n 1)))))", xae_make_env());
    if al_truthy(ok) {
        if al_truthy(xae_assert_err("par-state-1", "(deep 1000000)", env)) {
            if al_truthy(xae_assert_err("par-state-2", "(tt 1000000)", env)) {
                if al_truthy(xae_assert_err("par-state-3", "(tt \"x\")", env)) {
                    xae_assert_run("par-state-4", "(list (deep 3000) (tt 3000) (catch-return (+ 1 (return-val 5))))", vec![3000, 3000, 5], env)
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

/// Suite 15: compiled-runtime parity regressions (reference evaluator must agree with AOT)
/// Error-message wording parity with the compiled runtime (DF-7 / DF-11 / apply limit / arity / string-append).
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_parity_error_wording() -> Val {
    xae_assert_run("par-err-wording", "(def id (x) x)\n     (def two (a b) (+ a b))\n     (def ti ((x i64)) (+ x 1))\n     (def il (n acc) (if (<= n 0) acc (il (- n 1) (cons n acc))))\n     (def rt-msg (e) (if (and (vecp e) (eq (at e 0) 'err)) (at e 1) e))\n     (list\n       (rt-msg (xa-try (lambda () (parse-lisp (id nil)))))\n       (rt-msg (xa-try (lambda () (apply two (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply (lambda (x) x) 1 (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply (id car) (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply string-append (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (apply cat (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (apply append (il 1 nil) (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (string-append (id 5) \"a\"))))\n       (rt-msg (xa-try (lambda () (cat (id 5)))))\n       (rt-msg (xa-try (lambda () (funcall (id two) 1))))\n       (rt-msg (xa-try (lambda () (funcall (id two) 1 2 3))))\n       (rt-msg (xa-try (lambda () (funcall (lambda (a) a)))))\n       (rt-msg (xa-try (lambda () ((id (lambda (a) a)) 1 2))))\n       (rt-msg (xa-try (lambda () (apply (id two) (cons 1 2)))))\n       (rt-msg (xa-try (lambda () ((id 5) 1))))\n       (rt-msg (xa-try (lambda () (ti (id \"s\")))))\n       (rt-msg (xa-try (lambda () (vec-ref (vec 1 2) (id 5)))))\n       (rt-msg (xa-try (lambda () (+ 1 (id \"a\")))))\n       (rt-msg (xa-try (lambda () (map-get (id 5) 1))))\n       (rt-msg (xa-try (lambda () (i64-vec-make (id -1) 0))))\n       (rt-msg (xa-try (lambda () (u8-vec-make (id 999999999) 0))))\n       (rt-msg (xa-try (lambda () (i64-vec-ref (id (vec 1)) 0))))\n       (rt-msg (xa-try (lambda () (f64-vec-sum (id 5)))))\n       (rt-msg (xa-try (lambda () (u8-vec-ref (id \"s\") 0))))\n       (rt-msg (xa-try (lambda () (f64-vec-scale (f64-vec-from-list (list 1.5)) (id 2)))))\n       (rt-msg (xa-try (lambda () (f64-vec-axpy (id \"s\") (f64-vec-from-list (list 1.5)) (f64-vec-from-list (list 1.5))))))\n       (rt-msg (xa-try (lambda () (len (id 5)))))\n       (rt-msg (xa-try (lambda () (error \"user boom\")))))", vec![
        "Expected string\n",
        "Arity mismatch: apply of two with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
        "Arity mismatch: apply of function with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
        "Arity mismatch: apply of function with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
        "string-append expects strings, got integer\n",
        "string-append expects strings, got integer\n",
        "append expects lists, got integer\n",
        "Expected string\n",
        "Expected string\n",
        "Arity mismatch: two expects 2 arguments, got 1\n",
        "Arity mismatch: two expects 2 arguments, got 3\n",
        "Arity mismatch: function expects 1 argument, got 0\n",
        "Arity mismatch: function expects 1 argument, got 2\n",
        "apply expects a proper list as its last argument, got integer\n",
        "Not callable\n",
        "Type error: expected i64, got string\n",
        "Index out of bounds\n",
        "Expected integer\n",
        "Expected map\n",
        "Vector size out of range (valid sizes are 0 to 33554432 elements)\n",
        "Vector size out of range (valid sizes are 0 to 268435456 elements)\n",
        "i64-vec operation expects an i64-vec, got vec\n",
        "f64-vec operation expects an f64-vec, got integer\n",
        "u8-vec operation expects a u8-vec, got string\n",
        "expected an f64 value, got integer\n",
        "expected an f64 value, got string\n",
        "len expects str, vec, map, slice, or list, got integer\n",
        "user boom"
    ], xae_make_env())
}

/// Protect the runtime twins across def/struct/data/defmacro spellings, including mixed-case generic headers.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_reserved_twins() -> Val {
    let env = xae_make_env();
    if al_truthy(xae_assert_err_msg("reserved-pvec-p", "(def xa-pvec-ok-p (x) nil)", "Reserved internal name: xa-pvec-ok-p", env)) {
        if al_truthy(xae_assert_err_msg("reserved-pvec-len", "(defun xa-pvec-len (x) nil)", "Reserved internal name: xa-pvec-len", env)) {
            if al_truthy(xae_assert_err_msg("reserved-pvec-ref", "(def- xa-pvec-ref (x i) nil)", "Reserved internal name: xa-pvec-ref", env)) {
                if al_truthy(xae_assert_err_msg("reserved-parse", "(defun-local (|XA-Std-Parse-Lisp-Try| a) ((x a)) x)", "Reserved internal name:", env)) {
                    if al_truthy(xae_assert_err_msg("reserved-data-parse", "(data Fake (xa-std-parse-lisp-try (x any)))", "Reserved internal name: xa-std-parse-lisp-try", env)) {
                        if al_truthy(xae_assert_err_msg("reserved-data-pvec-len", "(data Fake (xa-pvec-len (x any)))", "Reserved internal name: xa-pvec-len", env)) {
                            if al_truthy(xae_assert_err_msg("reserved-data-pvec-pred", "(data xa-pvec-ok (V))", "Reserved internal name: xa-pvec-ok-p", env)) {
                                if al_truthy(xae_assert_err_msg("reserved-data-var-pred", "(data Fake (xa-pvec-ok (x any)))", "Reserved internal name: xa-pvec-ok-p", env)) {
                                    if al_truthy(xae_assert_err_msg("reserved-data-field-acc", "(data Fake (xa-pvec (ref any)))", "Reserved internal name: xa-pvec-ref", env)) {
                                        if al_truthy(xae_assert_err_msg("reserved-struct-pred", "(struct xa-pvec-ok (v i64))", "Reserved internal name: xa-pvec-ok-p", env)) {
                                            if al_truthy(xae_assert_err_msg("reserved-struct-pvec-acc", "(struct xa-pvec (len i64) (ref i64))", "Reserved internal name: xa-pvec-len", env)) {
                                                if al_truthy(xae_assert_err_msg("reserved-struct-parse-acc", "(struct xa-std-parse-lisp (try i64))", "Reserved internal name: xa-std-parse-lisp-try", env)) {
                                                    if al_truthy(xae_assert_err_msg("reserved-defmacro-pvec", "(defmacro xa-pvec-len (x) 999) (xa-pvec-len (pvec-empty))", "reserved name", env)) {
                                                        xae_assert_run("public-pvec-override", "(def pvec-len (pv) 987) (list (pvec-len (pvec-empty)) (xa-pvec-len (pvec-empty)))", vec![987, 0], env)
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

/// Suite 15 self-test covering compiled-runtime parity: non-list tolerance, lenient int, BigInt indices, typed guards, TCO, macros, and error wording.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_test_parity() -> Val {
    if al_truthy(xae_test_reserved_twins()) {
        if al_truthy(xae_assert_run("par-seq-nonlist", "(list (at \"abc\" 0) (at \"abc\" -1) (at (list 1 2 3) -1) (at (list 1 2 3) 1) (length (cons 1 2)) (length 5) (length \"abc\") (length nil) (append 1 (list 2)) (append (cons 1 2) (list 3)) (reverse (cons 1 2)) (reverse 5) (char-code \"\") (char-code \"A\") (len (cons 1 2)))", vec![97, 99, None, 2, 1, 0, 3, 0, vec![2], vec![1, 3], vec![1], None, 0, 65, 1], xae_make_env())) {
            if al_truthy(xae_assert_run("par-int-lenient", "(list (int \"12\") (int \"abc\") (int \"\") (int \"12abc\") (int \" 12\") (int \"-\") (int \"1.5\") (int \"+5\") (int \"-0\") (int \"00012\") (int \"--5\") (int \"99999999999999999999999\") (int \"-123456789012345678901234567890x\") (string-to-number \"12\") (string-to-number \"abc\") (string-to-number \"-5\") (string-to-number \"+5\") (string-to-number \"1e3\") (string-to-number \"\"))", vec![
                    12,
                    0,
                    0,
                    12,
                    12,
                    0,
                    1,
                    5,
                    0,
                    12,
                    0,
                    bigint("99999999999999999999999"),
                    bigint("-123456789012345678901234567890"),
                    12,
                    0,
                    -5,
                    5,
                    1,
                    0
                ], xae_make_env())) {
                if al_truthy(xae_assert_run("par-lenient-lists", "(list (f64->str 1) (f64->int 7) (f64-vec-ref (f64-vec-from-list (list 1 2 3)) -1) (mapp (map-from-pairs 5)) (eq \"ab\" \"ab\") (eq 100000000000000000000 100000000000000000000) (eq (cat \"a\" \"b\") \"ab\"))", vec!["1.0", 7, f64("3.0"), true, true, true, None], xae_make_env())) {
                    if al_truthy(xae_assert_err("par-df10-bytes-concat-nonlist", "(bytes-concat 5)", xae_make_env())) {
                        if al_truthy(xae_assert_err("par-df10-bytes-concat-improper", "(bytes-concat (cons \"a\" 5))", xae_make_env())) {
                            if al_truthy(xae_assert_err("par-df10-string-join-nonlist", "(string-join 5 \",\")", xae_make_env())) {
                                if al_truthy(xae_assert_err("par-df10-string-join-improper", "(string-join (cons \"a\" 5) \",\")", xae_make_env())) {
                                    if al_truthy(xae_assert_err("par-df10-slice-eq-nonstring-a", "(slice-eq 1 \"a\")", xae_make_env())) {
                                        if al_truthy(xae_assert_err("par-df10-slice-eq-nonstring-b", "(slice-eq \"a\" 1)", xae_make_env())) {
                                            if al_truthy(xae_assert_err("par-bigidx-nth", "(nth 100000000000000000000 (list 1 2))", xae_make_env())) {
                                                if al_truthy(xae_assert_err("par-bigidx-sub", "(sub \"hello\" 0 100000000000000000000)", xae_make_env())) {
                                                    if al_truthy(xae_assert_err("par-bigidx-substring", "(substring \"hello\" 100000000000000000000 2)", xae_make_env())) {
                                                        if al_truthy(xae_assert_err("par-bigidx-string-find", "(string-find \"hello\" \"l\" 100000000000000000000)", xae_make_env())) {
                                                            if al_truthy(xae_assert_err("par-bigidx-elt", "(elt (list 1) 100000000000000000000)", xae_make_env())) {
                                                                if al_truthy(xae_assert_err("par-bigidx-at", "(at (list 1) 100000000000000000000)", xae_make_env())) {
                                                                    if al_truthy(xae_assert_err("par-bigidx-fx+", "(fx+ 1 100000000000000000000)", xae_make_env())) {
                                                                        if al_truthy(xae_assert_err("par-bigidx-fxshl-dynamic", "(let ((n 100000000000000000000)) (fxshl 1 n))", xae_make_env())) {
                                                                            if al_truthy(xae_assert_run("par-bigidx-fxshl-literal-masked", "(fxshl 1 100000000000000000003)", 8, xae_make_env())) {
                                                                                if al_truthy(xae_assert_run("par-bigidx-fxshr-literal-neg-masked", "(fxshr -1024 -100000000000000000001)", -1, xae_make_env())) {
                                                                                    if al_truthy(xae_assert_err("par-bigidx-fx<", "(fx< 0 100000000000000000000)", xae_make_env())) {
                                                                                        if al_truthy(xae_assert_err("par-bigidx-bytes-find-byte", "(bytes-find-byte \"hello\" 100000000000000000000 1)", xae_make_env())) {
                                                                                            if al_truthy(xae_assert_err("par-bigidx-bytes-skip-ws", "(bytes-skip-ws \"hello\" 100000000000000000000)", xae_make_env())) {
                                                                                                if al_truthy(xae_assert_err("par-f64-vec-scale-int", "(f64-vec-scale (f64-vec-from-list (list (f64 1))) 5)", xae_make_env())) {
                                                                                                    if al_truthy(xae_assert_err("par-f64-vec-axpy-int", "(f64-vec-axpy 1 (f64-vec-from-list (list (f64 1))) (f64-vec-from-list (list (f64 1))))", xae_make_env())) {
                                                                                                        if al_truthy(xae_assert_run("par-i32-dot-exact", "(list (i32-vec-dot (i32-vec-from-list (list 2147483647 2147483647 2147483647)) (i32-vec-from-list (list 2147483647 2147483647 2147483647))) (i32-vec-dot (i32-vec-from-list (list -2147483648 -2147483648)) (i32-vec-from-list (list -2147483648 -2147483648))))", vec![bigint("13835058042397261827"), bigint("9223372036854775808")], xae_make_env())) {
                                                                                                            if al_truthy(xae_assert_run("par-typed-ok", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (list (lit-n (Lit 5)) (lit-n (add-l (Add (Lit 1) (Lit 2)))) (nm-s (Nm \"a\")) (fl-f (Fl (f64 2))) (ls-x (Ls nil)) (ls-x (Ls (list 1))) (pt-x (make-pt 3 \"a\")) (pt-s (pt-with-s (make-pt 3 \"a\") \"b\")) (iq-a (make-iq 1152921504606846976)) (fv-v (make-fv (f64-vec-from-list nil))) (zero-p (Zero)))", vec![5, 1, "a", f64("2.0"), None, vec![1], 3, "b", 1152921504606846976, None.clone(), true], xae_make_env())) {
                                                                                                                if al_truthy(xae_assert_err("par-typed-data-ctor-str", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id \"s\"))", xae_make_env())) {
                                                                                                                    if al_truthy(xae_assert_err("par-typed-data-ctor-nil", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id nil))", xae_make_env())) {
                                                                                                                        if al_truthy(xae_assert_err("par-typed-data-ctor-big", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id 1152921504606846976))", xae_make_env())) {
                                                                                                                            if al_truthy(xae_assert_err("par-typed-data-ctor-nested", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Add (Lit 1) (id 2))", xae_make_env())) {
                                                                                                                                if al_truthy(xae_assert_err("par-typed-data-ctor-str-field", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Nm (id 5))", xae_make_env())) {
                                                                                                                                    if al_truthy(xae_assert_err("par-typed-data-ctor-f64", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Fl (id 5))", xae_make_env())) {
                                                                                                                                        if al_truthy(xae_assert_err("par-typed-data-ctor-list", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Ls (id 1))", xae_make_env())) {
                                                                                                                                            if al_truthy(xae_assert_err("par-typed-struct-ctor", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-pt (id \"x\") \"a\")", xae_make_env())) {
                                                                                                                                                if al_truthy(xae_assert_err("par-typed-struct-ctor2", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-pt 1 (id 2))", xae_make_env())) {
                                                                                                                                                    if al_truthy(xae_assert_err("par-typed-struct-with", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-with-x (make-pt 1 \"a\") (id \"z\"))", xae_make_env())) {
                                                                                                                                                        if al_truthy(xae_assert_err("par-typed-raw-i64-big", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-iq (id 100000000000000000000))", xae_make_env())) {
                                                                                                                                                            if al_truthy(xae_assert_err("par-typed-f64vec-field", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-fv (id \"hello\"))", xae_make_env())) {
                                                                                                                                                                if al_truthy(xae_assert_err("par-typed-forged-accessor", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (lit-n (id (vec-set (Lit 5) 1 \"evil\")))", xae_make_env())) {
                                                                                                                                                                    if al_truthy(xae_assert_err("par-typed-forged-add", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (add-l (id (vec-set (Add (Lit 1) (Lit 2)) 1 5)))", xae_make_env())) {
                                                                                                                                                                        if al_truthy(xae_assert_err("par-typed-forged-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-x (id (vec-set (make-pt 1 \"a\") 1 \"evil\")))", xae_make_env())) {
                                                                                                                                                                            if al_truthy(xae_assert_err("par-typed-wrong-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-x (id (Lit 1)))", xae_make_env())) {
                                                                                                                                                                                if al_truthy(xae_assert_err("par-typed-wrong-data", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (lit-n (id 5))", xae_make_env())) {
                                                                                                                                                                                    if al_truthy(xae_assert_err("par-typed-param", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f1 ((x i64)) x) (f1 (id \"a\"))", xae_make_env())) {
                                                                                                                                                                                        if al_truthy(xae_assert_err("par-typed-param-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f2 ((p Pt)) 1) (f2 (id (Lit 1)))", xae_make_env())) {
                                                                                                                                                                                            if al_truthy(xae_assert_err("par-typed-param-data", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f3 ((e Expr)) 1) (f3 (id nil))", xae_make_env())) {
                                                                                                                                                                                                if al_truthy(xae_assert_err("par-typed-return", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f4 (x) -> i64 x) (f4 (id \"a\"))", xae_make_env())) {
                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-typed-return-tail", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f5 (x) -> i64 (f6 x)) (def f6 (x) -> str x) (f5 (id 5))", xae_make_env())) {
                                                                                                                                                                                                        if al_truthy(xae_assert_run("par-typed-match-unchecked", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (list (match (id (vec-set (Lit 5) 1 \"evil\")) ((Lit n) n) (_ 0)) (let ((p (id 7))) p))", vec!["evil", 7], xae_make_env())) {
                                                                                                                                                                                                            if al_truthy(xae_assert_run("par-typed-tco", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def lp ((n i64) (acc i64)) -> i64 (if (= n 0) acc (lp (- n 1) (+ acc 1)))) (def ev1 ((n i64)) -> i64 (if (= n 0) 0 (od1 (- n 1)))) (def od1 ((n i64)) -> i64 (if (= n 0) 1 (ev1 (- n 1)))) (list (lp 300000 0) (ev1 300001))", vec![300000, 1], xae_make_env())) {
                                                                                                                                                                                                                if al_truthy(xae_assert_run("par-deep-ok", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 3000)", 3000, xae_make_env())) {
                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-deep-overflow", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 1000000)", xae_make_env())) {
                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-unary-sub-f64", "(- (f64 \"1.5\"))", xae_make_env())) {
                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-if-extra-args", "(if t 1 2 3)", xae_make_env())) {
                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-deep-overflow-let", "(def deep (n) (if (= n 0) 0 (let ((r (deep (- n 1)))) (+ r 1)))) (deep 1000000)", xae_make_env())) {
                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-deep-overflow-typed", "(def deep ((n i64)) -> i64 (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 1000000)", xae_make_env())) {
                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-deep-overflow-pmap", "(def deep (n) (if (= n 0) 0 (+ 1 (car (pmap deep (list (- n 1))))))) (deep 1000000)", xae_make_env())) {
                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("par-deep-recovers", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (list (vec-ref (xa-try (lambda () (deep 1000000))) 0) (deep 100))", vec![sym("err"), 100], xae_make_env())) {
                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("par-xa-try", "(list (vec-ref (xa-try (lambda () (car 5))) 0) (xa-try (lambda () 7)) (vec-ref (xa-try (lambda () (vec-ref (vec 1) 5))) 0) (vec-ref (xa-try (lambda () (nth 100000000000000000000 (list 1)))) 0))", vec![sym("err"), vec![sym("ok"), 7], sym("err"), sym("err")], xae_make_env())) {
                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-mod-9seg", "(module a.b.c.d.e.f.g.h.i (export f) (def f () 1))", xae_make_env())) {
                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-mac-vec-out-mtop", "(defmacro bad () (vec (sym \"__xa_mod_top\"))) (bad)", xae_make_env())) {
                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-mac-vec-out-vlit", "(defmacro bad2 () (vec (sym \"__xa_vec_lit\"))) (bad2)", xae_make_env())) {
                                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("par-mac-vec-rw-gs", "(defmacro m (v) `(let ((a# 10)) (list #(a# ,v) a#))) (let ((r (m 20))) (list (vecp (car r)) (symbolp (vec-ref (car r) 0)) (not (equal (vec-ref (car r) 0) 'a#)) (vec-ref (car r) 1) (cadr r)))", vec![true, true, true, 20, 10], xae_make_env())) {
                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_run("par-mac-max-mg-bigint", "(defmacro m () `(let ((a# 99)) (list 'a# a#))) (let ((__mg_1000000000000000_a 42) (v #(__mg_1000000000000000_a)) (r (m))) (list __mg_1000000000000000_a (not (eq (car r) (vec-ref v 0))) (cadr r)))", vec![42, true, 99], xae_make_env())) {
                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("par-mac-uses-code-qq-vec", "(defmacro m1 (x) `(+ ,x 1)) (defmacro m2 (y) `#(,(m1 y))) (m2 41)", vec![42], xae_make_env())) {
                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("par-mac-uses-any-vec", "(defmacro inc (x) `(+ ,x 1)) `#(1 ,(inc 41) ,@(list (inc 2)))", vec![1, 42, 3], xae_make_env())) {
                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("par-mod-rw-qq-vec", "(module m (export f) (def- h () 42) (def f () `#(,(h)))) (import m) (m/f)", vec![42], xae_make_env())) {
                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-preval-unused-mac", "(defmacro unused () __xa_raw_i64_ref) 42", xae_make_env())) {
                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-preval-drop-mac", "(defmacro drop (x) 42) (drop __xa_raw_i64_ref)", xae_make_env())) {
                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-preval-qq-vec", "(defmacro id (x) x) `#(,__xa_raw_i64_ref)", xae_make_env())) {
                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-preval-def-xam", "(def __xam_bad () 1) 42", xae_make_env())) {
                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-preval-defminus-xam", "(def- __xam_bad () 1) 42", xae_make_env())) {
                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-preval-vec-xam", "(defmacro id (x) x) #(__xam_bad)", xae_make_env())) {
                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-mac-param-quote", "(defmacro m (quote) 1) 42", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-mac-param-rest-quote", "(defmacro m (&rest quote) 1) 42", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-mac-param-dot-quote", "(defmacro m (a . quote) 1) 42", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("par-mac-f64-ast", "(defmacro m (x) (f64p x)) (list (m 2.0) (m '2.0))", vec![None, None], xae_make_env())) {
                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("par-qq-f64", "(list (f64p (car `(2.0))) (f64p (car `(,2.0))) (f64p (vec-ref `#(2.0) 0)))", vec![None, true, true], xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("par-stdlib-get-or", "(let ((m (map 'a 1 'b nil)) (v #(10 20 30)) (pv (pvec-push (pvec-push (pvec-empty) 7) 8)))\n         (list\n           (map-get-or m 'a 99)\n           (map-get-or m 'b 99)\n           (map-get-or m 'c 99)\n           (get-or m 'a 99)\n           (get-or m 'b 99)\n           (get-or m 'c 99)\n           (vec-get-or v 0 -1)\n           (vec-get-or v -1 -1)\n           (vec-get-or v 3 -1)\n           (vec-get-or v -4 -1)\n           (vec-get-or v 100000000000000000000 -1)\n           (vec-get-or #() 0 -1)\n           (pvec-get-or pv 0 -1)\n           (pvec-get-or pv -1 -1)\n           (pvec-get-or pv 2 -1)\n           (pvec-get-or pv -3 -1)\n           (pvec-get-or (pvec-empty) 0 -1)\n           (list-head-or '(5 6) -1)\n           (list-head-or nil -1)\n           (list-head-or (cons 9 10) -1)\n           (try-parse-lisp \"(+ 1 2) 3\")\n           (vec-ref (try-parse-lisp \"(1 2\") 0)))", vec![
                                                                                                                                                                                                                                                                                                                                        1,
                                                                                                                                                                                                                                                                                                                                        None,
                                                                                                                                                                                                                                                                                                                                        99,
                                                                                                                                                                                                                                                                                                                                        1,
                                                                                                                                                                                                                                                                                                                                        None,
                                                                                                                                                                                                                                                                                                                                        99,
                                                                                                                                                                                                                                                                                                                                        10,
                                                                                                                                                                                                                                                                                                                                        30,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        7,
                                                                                                                                                                                                                                                                                                                                        8,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        5,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        9,
                                                                                                                                                                                                                                                                                                                                        vec![sym("ok"), vec![vec![sym("+"), 1, 2], 3]],
                                                                                                                                                                                                                                                                                                                                        sym("err")
                                                                                                                                                                                                                                                                                                                                    ], xae_make_pure_env())) {
                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_run("par-stdlib-get-or-errs", "(list\n         (xa-try (lambda () (map-get-or 5 'a 0)))\n         (xa-try (lambda () (get-or 5 'a 0)))\n         (xa-try (lambda () (vec-get-or '(1) 0 0)))\n         (xa-try (lambda () (vec-get-or #(1) \"x\" 0)))\n         (xa-try (lambda () (pvec-get-or #(1) 0 0)))\n         (xa-try (lambda () (pvec-get-or (pvec-empty) \"x\" 0)))\n         (xa-try (lambda () (list-head-or 42 0)))\n         (xa-try (lambda () (try-parse-lisp 123)))\n         (equal (vec-ref (try-parse-lisp \"(a b\") 1)\n                (vec-ref (xa-try (lambda () (parse-lisp \"(a b\"))) 1)))", vec![
                                                                                                                                                                                                                                                                                                                                            vec![sym("err"), "map-get-or: expected map"],
                                                                                                                                                                                                                                                                                                                                            vec![sym("err"), "map-get-or: expected map"],
                                                                                                                                                                                                                                                                                                                                            vec![sym("err"), "vec-get-or: expected vec"],
                                                                                                                                                                                                                                                                                                                                            vec![sym("err"), "vec-get-or: expected integer index"],
                                                                                                                                                                                                                                                                                                                                            vec![sym("err"), "pvec-get-or: expected pvec"],
                                                                                                                                                                                                                                                                                                                                            vec![sym("err"), "pvec-get-or: expected integer index"],
                                                                                                                                                                                                                                                                                                                                            vec![sym("err"), "list-head-or: expected list"],
                                                                                                                                                                                                                                                                                                                                            vec![sym("err"), "Expected string\n"],
                                                                                                                                                                                                                                                                                                                                            true
                                                                                                                                                                                                                                                                                                                                        ], xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("par-xa-try-nested", "(list\n         (xa-try (lambda () (xa-try (lambda () (error \"inner\")))))\n         (xa-try (lambda () (xa-try (lambda () (xa-try (lambda () 42))))))\n         (xa-try (lambda ()\n                   (let ((r1 (xa-try (lambda () (error \"e1\"))))\n                         (r2 (xa-try (lambda () 7))))\n                     (list r1 r2))))\n         (xa-try (lambda ()\n                   (let ((_ (xa-try (lambda () 1))))\n                     (error \"outer\"))))\n         (catch-return\n           (xa-try (lambda ()\n                     (xa-try (lambda () (return-val 99)))))))", vec![
                                                                                                                                                                                                                                                                                                                                                vec![sym("ok"), vec![sym("err"), "inner"]],
                                                                                                                                                                                                                                                                                                                                                vec![sym("ok"), vec![sym("ok"), vec![sym("ok"), 42]]],
                                                                                                                                                                                                                                                                                                                                                vec![sym("ok"), vec![vec![sym("err"), "e1"], vec![sym("ok"), 7]]],
                                                                                                                                                                                                                                                                                                                                                vec![sym("err"), "outer"],
                                                                                                                                                                                                                                                                                                                                                vec![sym("ok"), vec![sym("err"), "return-val outside catch-return\n"]]
                                                                                                                                                                                                                                                                                                                                            ], xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("par-param-containers", "(struct Box (vs (vec i64)) (pv (pvec i64)) (mp (map str i64)) (pr (pair str i64)) (ls (list i64)))\n       (data Cont (CV (v (!vec i64))) (CM (m (!map str i64))) (CP (pv (pvec i64))))\n       (def f-uv ((v (!vec i64))) -> (!vec i64) (vec-set v 0 99))\n       (def f-um ((m (!map str i64))) -> (!map str i64) (map-put m \"k\" 7))\n       (def f-pv ((p (pvec i64))) -> (pvec i64) (pvec-push p 5))\n       (def f-ls ((xs (list i64)) (pr (pair str i64))) -> (pair str i64) (cons (car pr) (list-head-or xs 0)))\n       (let* (((v (!vec i64)) #(1 2))\n              ((m (!map str i64)) (map \"a\" 1))\n              ((p (pvec i64)) (pvec-push (pvec-empty) 3))\n              (b (make-box v p m (cons \"x\" 4) '(10 20))))\n         (list (vec-ref (f-uv v) 0)\n               (map-get (f-um m) \"k\")\n               (pvec-len (f-pv p))\n               (f-ls (box-ls b) (box-pr b))\n               (cv-p (CV v))\n               (cm-p (CM m))\n               (cp-p (CP p))))", vec![99, 7, 2, cons("x", 10), true, true, true], xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-param-container-bad-uv", "(def f ((v (!vec i64))) -> (!vec i64) v) (f '(1 2))", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-param-container-bad-um", "(def f ((m (!map str i64))) -> (!map str i64) m) (f #(1))", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-param-container-bad-pv", "(def f ((p (pvec i64))) -> (pvec i64) p) (f #(1 2))", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-param-container-bad-bang-list", "(def f ((xs (!list i64))) xs) (f '(1))", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-param-container-bad-arity-uvec", "(def f ((v (!vec i64 str))) v) (f #(1 2))", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-param-container-bad-arity-umap", "(def f ((m (!map i64))) m) (f (map 'a 1))", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-param-container-bad-bang-i64vec", "(def f ((v (!i64-vec i64))) v) (f \"bad\")", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-param-container-bad-arity-vec", "(def f ((v (vec i64 str))) v) (f #(1 2))", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-param-container-bad-arity-map", "(struct S (m (map i64))) 1", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-param-function-type-check", "(def f ((g (function (i64) i64))) g) (f 123)", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("par-mod-mac-map-get-or-default", "(module M\n         (def helper (x) (+ x 10))\n         (def- mk (x) `(helper ,x))\n         (defmacro m1 (x) (map-get-or (map 'a 1) 'missing `(helper ,x)))\n         (defmacro m2 (x) (get-or (map 'a 1) 'missing (mk x)))\n         (export helper m1 m2))\n       (import M :only (m1 m2))\n       (list (m1 5) (m2 7))", vec![15, 17], xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("par-xa-try-nested-jit-call", "(xa-try (lambda ()\n         (xa-jit-call '((def f () !try (xa-try (lambda () (error \"inner\"))))) \"f\" nil)))", vec![sym("ok"), vec![sym("err"), "inner"]], xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_parity_state_reuse()) {
                                                                                                                                                                                                                                                                                                                                                                                                    (if al_truthy(xae_parity_error_wording()) { xae_parity_wave2_typing() } else { None })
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
    } else {
        None
    }
}

/// Verifies Wave 2 Haskell-style typing parity: generic fn tparams, scoped tparams, type aliases, cycles, modules, and fn types.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_parity_wave2_typing() -> Val {
    if al_truthy(xae_assert_run("w2-generic-defs", "(def (swap a b) ((p (pair a b))) -> (pair b a)\n         (let (((fst a) (car p))\n               ((snd b) (cdr p)))\n           (cons snd fst)))\n       (def- (id a) ((x a)) -> a x)\n       (defun (wrap-pair a b) ((x a) (y b)) -> (pair a b) (cons x y))\n       (defun-local (second-of a b) ((p (pair a b))) -> b (cdr p))\n       (list\n         (swap (cons 1 \"hi\"))\n         (id 42)\n         (id \"ok\")\n         (wrap-pair 'k 9)\n         (second-of (cons \"a\" 7)))", vec![cons("hi", 1), 42, "ok", cons(sym("k"), 9), 7], xae_make_env())) {
        if al_truthy(xae_assert_err("w2-generic-swap-param-guard", "(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n       (swap 42)", xae_make_env())) {
            if al_truthy(xae_assert_err_msg("w2-tparam-no-leak-param", "(def (fn1 a) ((x a)) -> a x)\n       (def fn2 ((x a)) -> a x)\n       (fn2 1)", "Type error:", xae_make_env())) {
                if al_truthy(xae_assert_err_msg("w2-tparam-no-leak-ret", "(def (fn1 a) ((x a)) -> a x)\n       (def fn2 (x) -> a x)\n       (fn2 1)", "Type error:", xae_make_env())) {
                    if al_truthy(xae_assert_err_msg("w2-tparam-no-leak-body-let", "(def (fn1 a) ((x a)) -> a (let (((y a) x)) y))\n       (def fn2 (x) (let (((y a) x)) y))\n       (fn1 1)", "Type error:", xae_make_env())) {
                        if al_truthy(xae_assert_err_msg("w2-tparam-unbound-in-own-let", "(def (fn1 a) ((x a)) -> a (let (((y b) x)) y))\n       (fn1 1)", "Type error:", xae_make_env())) {
                            if al_truthy(xae_assert_err_msg("w2-tparam-no-leak-top-let", "(def (fn1 a) ((x a)) -> a x)\n       (let (((y a) 1)) y)", "Type error:", xae_make_env())) {
                                if al_truthy(xae_assert_err_msg("w2-bad-hdr-empty", "(def (f) (x) x)", "Type error:", xae_make_env())) {
                                    if al_truthy(xae_assert_err_msg("w2-bad-hdr-dup", "(def (f a a) ((x a)) x)", "Type error:", xae_make_env())) {
                                        if al_truthy(xae_assert_err_msg("w2-bad-hdr-dup-case", "(def (f a A) ((x a)) x)", "Type error:", xae_make_env())) {
                                            if al_truthy(xae_assert_err_msg("w2-bad-hdr-builtin-i64", "(def (f i64) ((x i64)) x)", "Type error:", xae_make_env())) {
                                                if al_truthy(xae_assert_err_msg("w2-bad-hdr-builtin-type", "(def (f type) ((x type)) x)", "Type error:", xae_make_env())) {
                                                    if al_truthy(xae_assert_err_msg("w2-bad-hdr-bang", "(def (f !vec) (x) x)", "Type error:", xae_make_env())) {
                                                        if al_truthy(xae_assert_err_msg("w2-bad-hdr-slash", "(def (f m/a) (x) x)", "Type error:", xae_make_env())) {
                                                            if al_truthy(xae_assert_err_msg("w2-bad-hdr-nonsym", "(def (f 123) (x) x)", "Type error:", xae_make_env())) {
                                                                if al_truthy(xae_assert_err_msg("w2-bad-hdr-improper", "(def (f a . b) (x) x)", "Type error:", xae_make_env())) {
                                                                    if al_truthy(xae_assert_run("w2-type-alias-noop", "(type Score i64)", None, xae_make_env())) {
                                                                        if al_truthy(xae_assert_run("w2-type-aliases-core", "(type Score i64)\n       (type Env (map str Score))\n       (type (Table v) (map str v))\n       (type (Pair2 a) (pair a a))\n       (type Quad (Pair2 (Pair2 Score)))\n       (type (Multi a b) (values a b))\n       (struct Record (hi Score) (env Env))\n       (data Entry (EScore (s Score)) (EEmpty))\n       (def add-score ((a Score) (b Score)) -> Score (+ a b))\n       (def (tbl-get v) ((t (Table v)) (k str)) -> v (map-get t k))\n       (def (mk-pair2 a) ((x a)) -> (Pair2 a) (cons x x))\n       (def (dup2 a) ((x a)) -> (Multi a a) (values x x))\n       (let* (((e Env) (map \"x\" 10))\n              ((q Quad) (cons (cons 1 2) (cons 3 4)))\n              (r (make-record 99 e))\n              (en (EScore 7)))\n         (bind (u v) (dup2 5)\n           (list (add-score 3 4)\n                 (tbl-get e \"x\")\n                 (mk-pair2 8)\n                 (car (car q))\n                 (record-hi r)\n                 (escore-s en)\n                 (+ u v))))", vec![7, 10, cons(8, 8), 1, 99, 7, 10], xae_make_env())) {
                                                                            if al_truthy(xae_assert_err_msg("w2-alias-param-guard", "(type Score i64)\n       (def inc-score ((s Score)) -> Score (+ s 1))\n       (inc-score \"bad\")", "Type error: expected i64", xae_make_env())) {
                                                                                if al_truthy(xae_assert_err_msg("w2-alias-ret-guard", "(type Score i64)\n       (def bad-ret (x) -> Score x)\n       (bad-ret \"nope\")", "Type error: expected i64", xae_make_env())) {
                                                                                    if al_truthy(xae_assert_err("w2-alias-env-param-guard", "(type Env (map str i64))\n       (def f ((e Env)) -> Env e)\n       (f '(1 2))", xae_make_env())) {
                                                                                        if al_truthy(xae_assert_err_msg("w2-alias-struct-field-guard", "(type Score i64)\n       (struct S (x Score))\n       (make-s \"bad\")", "Type error: expected i64", xae_make_env())) {
                                                                                            if al_truthy(xae_assert_err_msg("w2-alias-data-field-guard", "(type Score i64)\n       (data D (DS (x Score)))\n       (DS \"bad\")", "Type error: expected i64", xae_make_env())) {
                                                                                                if al_truthy(xae_assert_err_msg("w2-alias-cycle-direct", "(type Loop (list Loop))\n       1", "Type error: cyclic type alias", xae_make_env())) {
                                                                                                    if al_truthy(xae_assert_err_msg("w2-alias-cycle-self", "(type A A)\n       1", "Type error: cyclic type alias", xae_make_env())) {
                                                                                                        if al_truthy(xae_assert_err_msg("w2-alias-cycle-mutual", "(type A (vec B))\n       (type B (map str A))\n       1", "Type error: cyclic type alias", xae_make_env())) {
                                                                                                            if al_truthy(xae_assert_err_msg("w2-alias-cycle-param", "(type (F a) (G a))\n       (type (G b) (pair b (F b)))\n       1", "Type error: cyclic type alias", xae_make_env())) {
                                                                                                                if al_truthy(xae_assert_err_msg("w2-alias-arity-too-many", "(type (Table v) (map str v))\n       (def f ((t (Table i64 str))) t)\n       1", "Type error:", xae_make_env())) {
                                                                                                                    if al_truthy(xae_assert_err_msg("w2-alias-arity-bare", "(type (Table v) (map str v))\n       (def f ((t Table)) t)\n       1", "Type error:", xae_make_env())) {
                                                                                                                        if al_truthy(xae_assert_err_msg("w2-alias-arity-on-zero", "(type Score i64)\n       (def f ((s (Score i64))) s)\n       1", "Type error:", xae_make_env())) {
                                                                                                                            if al_truthy(xae_assert_err_msg("w2-alias-unbound-rhs", "(type (Bad a) (pair a b))\n       1", "Type error:", xae_make_env())) {
                                                                                                                                if al_truthy(xae_assert_err_msg("w2-alias-malformed-arity", "(type OnlyName)\n       1", "Type error:", xae_make_env())) {
                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-alias-empty-tparams", "(type (Bad) i64)\n       1", "Type error:", xae_make_env())) {
                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-alias-builtin-name", "(type i64 str)\n       1", "Type error:", xae_make_env())) {
                                                                                                                                            if al_truthy(xae_assert_run("w2-module-aliases-and-generic-defs", "(module M\n         (export Env Table Score swap put-tbl bump)\n         (type PrivInt i64)\n         (type Score PrivInt)\n         (type Env (map str Score))\n         (type (Table v) (map str v))\n         (def (swap a b) ((p (pair a b))) -> (pair b a)\n           (cons (cdr p) (car p)))\n         (def (put-tbl v) ((t (Table v)) (k str) (x v)) -> (Table v)\n           (map-put t k x))\n         (def bump ((s PrivInt)) -> Score (+ s 1)))\n       (import M :as m)\n       (import M :only (Env swap))\n       (def read-env ((e m/Env) (k str)) -> m/Score (map-get e k))\n       (let* (((e Env) (m/put-tbl (map) \"a\" 10))\n              (sw1 (m/swap (cons 1 \"x\")))\n              (sw2 (swap (cons \"y\" 2))))\n         (list (read-env e \"a\") (m/bump 41) sw1 sw2))", vec![10, 42, cons("x", 1), cons(2, "y")], xae_make_env())) {
                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-module-alias-guard", "(module M\n         (export Score bump)\n         (type Score i64)\n         (def bump ((s Score)) -> Score (+ s 1)))\n       (import M :as m)\n       (m/bump \"bad\")", "Type error: expected i64", xae_make_env())) {
                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-module-private-alias-blocked", "(module M\n         (export pub)\n         (type Priv i64)\n         (def pub () 1))\n       (import M :as m)\n       (def f ((x m/Priv)) x)\n       1", "Module error:", xae_make_env())) {
                                                                                                                                                        if al_truthy(xae_assert_run("w2-fn-types-with-tparams-and-aliases", "(type Score i64)\n       (type (Mapper a b) (fn (a) b))\n       (type (Thunk a) (fn () a))\n       (def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b (f x))\n       (def (apply-mapper a b) ((f (Mapper a b)) (x a)) -> b (f x))\n       (def (run-thunk a) ((f (fn () a))) -> a (f))\n       (def (run-thunk-alias a) ((f (Thunk a))) -> a (f))\n       (def (combine a b c) ((f (fn (a b) c)) (x a) (y b)) -> c (f x y))\n       (def apply-nested ((f (fn ((pair Score str)) (list Score))) (p (pair Score str))) -> (list Score)\n         (f p))\n       (list\n         (apply-fn (lambda (n) (+ n 1)) 41)\n         (apply-mapper (lambda (s) (len s)) \"hello\")\n         (run-thunk (lambda () 99))\n         (run-thunk-alias (lambda () \"ok\"))\n         (combine (lambda (x y) (cons y x)) 1 \"a\")\n         (apply-nested (lambda (p) (list (car p) (+ (car p) 1))) (cons 10 \"k\")))", vec![42, 5, 99, "ok", cons("a", 1), vec![10, 11]], xae_make_env())) {
                                                                                                                                                            if al_truthy(xae_assert_err("w2-fn-type-param-guard", "(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b (f x))\n       (apply-fn 123 1)", xae_make_env())) {
                                                                                                                                                                if al_truthy(xae_assert_err("w2-fn-thunk-param-guard", "(def (run-thunk a) ((f (fn () a))) -> a (f))\n       (run-thunk 123)", xae_make_env())) {
                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-fn-type-malformed-noparen", "(def f ((g (fn i64 i64))) g)\n       1", "Type error:", xae_make_env())) {
                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-fn-type-malformed-arity", "(def f ((g (fn (i64)))) g)\n       1", "Type error:", xae_make_env())) {
                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m5-nested-bang-uvec-umap", "(def f ((v (!vec (!map str i64)))) v) 1", "Type error:", xae_make_env())) {
                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m5-nested-bang-vec-uvec", "(def f ((v (vec (!vec i64)))) v) 1", "Type error:", xae_make_env())) {
                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m5-nested-bang-vec-bare", "(def f ((v (vec !vec))) v) 1", "Type error:", xae_make_env())) {
                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m5-nested-bang-let", "(let (((v (vec !vec)) #(1))) v)", "Type error:", xae_make_env())) {
                                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m5-nested-bang-via-alias", "(type UVec (!vec i64)) (def f ((xs (list UVec))) xs) 1", "Type error:", xae_make_env())) {
                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m5-container-arg-int", "(def f ((v (vec 1))) v) 1", "Type error:", xae_make_env())) {
                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m5-container-arg-str", "(def f ((xs (list \"foo\"))) xs) 1", "Type error:", xae_make_env())) {
                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m5-container-arg-values", "(def f ((v (vec values))) v) 1", "Type error:", xae_make_env())) {
                                                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m5-container-arg-wild", "(def f ((xs (list _))) xs) 1", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m5-container-arg-nil", "(def f ((p (pair nil i64))) p) 1", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m5-container-arg-t", "(def f ((v (vec t))) v) 1", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m5-ret-vec-bogus", "(def f () -> (vec (Bogus)) #(1)) (f)", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m5-ret-vec-bad-arity", "(def f () -> (vec (vec i64 str)) #(1)) (f)", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m5-ret-pvec-bogus", "(def f () -> (pvec (Bogus)) (pvec-empty)) (f)", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m5-ret-uvec-bogus", "(def f () -> (!vec (Bogus)) #(1)) (f)", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m5-mod-ret-vec-bogus", "(module M (export f) (def f () -> (vec (Bogus)) #(1))) (import M) (M/f)", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("w2-m5-ret-refinement-still-works", "(def f ((x i64)) -> (list (= x 5)) (list x))\n       (def g () -> (vec (> (vec-len result) 0)) #(1 2))\n       (list (f 5) (vec-len (g)))", vec![vec![5], 2], xae_make_env_ct())) {
                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("w2-m5-ret-refinement-enforced", "(def f ((x i64)) -> (list (= x 5)) (list x)) (f 6)", xae_make_env_ct())) {
                                                                                                                                                                                                                                                    if al_truthy(xae_assert_run("w2-macro-emitted-alias", "(defmacro mk-alias (n ty) `(type ,n ,ty))\n       (mk-alias Score i64)\n       (def (id a) ((x a)) -> a x)\n       (def f ((s Score)) -> Score (+ (id s) 1))\n       (f 41)", 42, xae_make_env())) {
                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("w2-h1-tparam-named-result", "(struct (Box a) (val a))\n       (def (f result) ((x (Box (vec result)))) -> (Box (vec result)) x)\n       (def (g result) ((x (list result))) -> (list result) x)\n       (list (vec-ref (box-val (f (make-box #(10 20)))) 1) (car (g '(7 8))))", vec![20, 7], xae_make_env_ct())) {
                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("w2-h1-mod-tparam-named-result", "(module M\n         (export Box make-box box-val f g)\n         (struct (Box a) (val a))\n         (def (f result) ((x (Box (vec result)))) -> (Box (vec result)) x)\n         (def (g result) ((x (list result))) -> (list result) x))\n       (import M)\n       (list (vec-ref (box-val (f (make-box #(3 4)))) 0) (cadr (g '(5 6))))", vec![3, 6], xae_make_env_ct())) {
                                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("w2-h2-mod-macro-generic-def-hygiene", "(module M\n         (export Score helper mk-swap)\n         (type Score i64)\n         (type a str)\n         (def helper ((x i64)) -> i64 (+ x 1))\n         (defmacro mk-swap (nm)\n           `(def (,nm a b) ((p (pair a b)) (s Score)) -> (pair b Score)\n              (let (((fst a) (car p))\n                    ((snd b) (cdr p))\n                    ((n Score) (helper s)))\n                (cons snd n)))))\n       (import M :only (mk-swap))\n       (mk-swap do-swap)\n       (do-swap (cons 99 \"ok\") 41)", cons("ok", 42), xae_make_env())) {
                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-h2-mod-macro-generic-def-alias-guard", "(module M\n         (export Score helper mk-swap)\n         (type Score i64)\n         (def helper ((x i64)) -> i64 (+ x 1))\n         (defmacro mk-swap (nm)\n           `(def (,nm a b) ((p (pair a b)) (s Score)) -> (pair b Score)\n              (cons (cdr p) (helper s)))))\n       (import M :only (mk-swap))\n       (mk-swap do-swap)\n       (do-swap (cons 1 \"ok\") \"bad\")", "Type error: expected i64", xae_make_env())) {
                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m1-ret-map-bogus", "(def f () -> (map (Bogus)) (map)) (f)", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m1-ret-pair-bogus", "(def f () -> (pair (Bogus)) (cons 1 2)) (f)", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m1-ret-umap-bogus", "(def f () -> (!map (Bogus)) (map)) (f)", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m1-mod-ret-map-bogus", "(module M (export f) (def f () -> (map (Bogus)) (map))) (import M) (M/f)", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("w2-m1-ret-map-refinement-ok", "(def f () -> (map (> (len result) 0)) (map \"k\" 1)) (map-get (f) \"k\")", 1, xae_make_env_ct())) {
                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("w2-m1-ret-map-refinement-enforced", "(def f () -> (map (> (len result) 0)) (map)) (f)", xae_make_env_ct())) {
                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m2-nontop-type-in-def", "(def f () (type Bad i64) 1) (f)", "Unbound symbol: type", xae_make_env())) {
                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m2-nontop-type-in-let", "(let ((x 1)) (type Bad i64) x)", "Unbound symbol: type", xae_make_env())) {
                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m2-nontop-type-in-mod-def", "(module M (export f) (def f () (type Bad i64) 1)) (import M) (M/f)", "Unbound symbol: type", xae_make_env())) {
                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("w2-m2-def-and-shadow-type-ok", "(type Score i64)\n       (def type ((x Score)) -> Score (+ x 1))\n       (def f () -> (list i64)\n         (list (type 10)\n               (->> 10 type)\n               (let ((type (lambda (a b) (+ a b)))) (type 10 20))))\n       (f)", vec![11, 11, 30], xae_make_env())) {
                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("w2-m2-mod-def-type-ok", "(module M\n         (export type call-t)\n         (def type ((x i64)) -> i64 (+ x 1))\n         (def call-t () -> i64 (type 10)))\n       (import M)\n       (+ (M/call-t) (M/type 20))", 32, xae_make_env())) {
                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m2-progn-struct-type-collision", "(progn (struct Foo (x i64)) (type Foo str)) 1", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("w2-m2-progn-top-type-ok", "(progn (type Score i64) (let (((x Score) 42)) x))", 42, xae_make_env())) {
                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m3-cond-def-clause-type", "(let ((def t)) (cond (def (let (((y UnknownType) 1)) y))))", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m3-qq-vec-unquote-type", "`#(,(let (((y UnknownType) 1)) y))", "Type error:", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_run("w2-m3-qq-vec-generic-tparam-ok", "(def (f a) ((x a)) `#(,(let (((y a) x)) y))) (f 7)", vec![7], xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("w2-l1-ret-pred-f64-le-ge", "(def f64<= (a b) (or (f64< a b) (f64= a b)))\n       (def f64>= (a b) (or (f64> a b) (f64= a b)))\n       (def f () -> (list (f64<= (f64 1) (f64 2))) '(1))\n       (def g () -> (list (f64>= (f64 2) (f64 1))) '(2))\n       (list (car (f)) (car (g)))", vec![1, 2], xae_make_env_ct())) {
                                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("w2-l1-ret-pred-f64-le-enforced", "(def f64<= (a b) (or (f64< a b) (f64= a b)))\n       (def f () -> (list (f64<= (f64 3) (f64 2))) '(1))\n       (f)", xae_make_env_ct())) {
                                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-alias-exp-blowup-budget", "(type (D0 a) (pair a a))\n       (type (D1 a) (D0 (D0 a)))\n       (type (D2 a) (D1 (D1 a)))\n       (type (D3 a) (D2 (D2 a)))\n       (type (D4 a) (D3 (D3 a)))\n       (type (D5 a) (D4 (D4 a)))\n       (def f ((x (D5 i64))) x)\n       1", "Type error: type alias expansion limit exceeded", xae_make_env())) {
                                                                                                                                                                                                                                                                                                                                                    xae_assert_run("thread-compound-head-macro-parity", "(defmacro add10 (x) `(+ ,x 10))\n       (defmacro get-adder (k) `(lambda (x) (+ ,k x)))\n       (list\n         (->> 1 ((lambda (a b) (add10 (+ a b))) (add10 2)))\n         (->> 10 ((get-adder 5))))", vec![23, 15], xae_make_env())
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

/// Runs the list of self-test suite names, tallying passes and failures and printing the aggregate summary.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_run_all_suites(suites: XaeStrList, passed: XaeStrList, failed: XaeStrList) -> i64 {
    if suites.is_none() {
        if failed.is_none() {
            print(concat("xa_eval_ext self-test PASS (15/15 suites: ", string_join(reverse(passed), ", "), ")"));
            0
        } else {
            print(concat("xa_eval_ext self-test FAIL (failed: ", string_join(reverse(failed), ", "), ")"));
            1
        }
    } else {
        let nm = head(suites);
        let ok = xae_run_suite_by_name(nm);
        if al_truthy(ok) {
            xae_run_all_suites(tail(suites), cons(nm, passed), failed)
        } else {
            xae_run_all_suites(tail(suites), passed, cons(nm, failed))
        }
    }
}

/// Runs all 15 built-in reference-evaluator verification suites for CLI --self-test.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_run_self_test() -> i64 {
    xae_run_all_suites(vec![
        "vec",
        "mv",
        "fx",
        "case",
        "pmap",
        "bytes",
        "str",
        "vis",
        "jit",
        "actor",
        "dist",
        "sys",
        "v2",
        "sprint234",
        "parity"
    ], None, None)
}

/// Parse flags once so a path or argument that spells --check-contracts stays data.
pub fn xae_cli_parse(argv: XaeStrList, mode: Val, eval_file: Val, call_fn: Val, args_str: Val, raw_flag: bool, eval_expr: Val, dist_args: Val, contracts: bool) -> Vec<Val> {
    if argv.is_none() {
        vec![mode, eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, contracts]
    } else {
        let a = head(argv);
        let rem = tail(argv);
        if (a == "--") {
            vec![mode, eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, contracts]
        } else if ((a == "--gc-size") || (a == "--gc-thresh")) {
            if pairp(rem) {
                xae_cli_parse(tail(rem), mode, eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, contracts)
            } else {
                vec![sym("err"), concat("Missing value for ", a)]
            }
        } else if ((a == "--gc-stats") || (a == "--profile")) {
            xae_cli_parse(rem, mode, eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, contracts)
        } else if (a == "--check-contracts") {
            xae_cli_parse(rem, mode, eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, true)
        } else if ((a == "--help") || (a == "-h")) {
            vec![sym("help")]
        } else if (a == "--self-test") {
            xae_cli_parse(rem, sym("self-test"), eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, contracts)
        } else if (a == "--raw") {
            xae_cli_parse(rem, mode, eval_file, call_fn, args_str, true, eval_expr, dist_args, contracts)
        } else if (a == "--eval-file") {
            if pairp(rem) {
                xae_cli_parse(tail(rem), sym("eval-file"), head(rem), call_fn, args_str, raw_flag, eval_expr, dist_args, contracts)
            } else {
                vec![sym("err"), "Missing path for --eval-file"]
            }
        } else if (a == "--call") {
            if pairp(rem) {
                xae_cli_parse(tail(rem), mode, eval_file, head(rem), args_str, raw_flag, eval_expr, dist_args, contracts)
            } else {
                vec![sym("err"), "Missing fn for --call"]
            }
        } else if (a == "--args") {
            if pairp(rem) {
                xae_cli_parse(tail(rem), mode, eval_file, call_fn, head(rem), raw_flag, eval_expr, dist_args, contracts)
            } else {
                vec![sym("err"), "Missing sexp for --args"]
            }
        } else if (a == "--eval") {
            if pairp(rem) {
                xae_cli_parse(tail(rem), sym("eval-expr"), eval_file, call_fn, args_str, raw_flag, head(rem), dist_args, contracts)
            } else {
                vec![sym("err"), "Missing expr for --eval"]
            }
        } else if (a == "--dist-node2") {
            if (pairp(rem) && pairp(tail(rem)) && pairp(tail(tail(rem)))) {
                xae_cli_parse(tail(tail(tail(rem))), sym("dist-node2"), eval_file, call_fn, args_str, raw_flag, eval_expr, vec![head(rem), head(tail(rem)), nth(2, rem)], contracts)
            } else {
                vec![sym("err"), "Missing args for --dist-node2"]
            }
        } else {
            vec![sym("err"), concat("Unknown CLI option: ", a)]
        }
    }
}

/// Prints an evaluation result either raw (for strings under --raw) or formatted via xae-format-sexp.
// !caps: !io
pub fn xae_print_result(val: Val, raw_flag: Val) -> Val {
    if (al_truthy(raw_flag) && stringp(val)) {
        print(val)
    } else {
        print(xae_format_sexp(val))
    }
}

/// Loads and evaluates a source file from disk, optionally invoking --call with parsed --args, and returns a process exit code.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_cli_eval_file(path: Val, call_fn: Val, args_str: Val, raw_flag: Val, contracts: bool) -> Val {
    if sys_stat(path).is_none() {
        print("Error: file not found:", path);
        1
    } else {
        let src = read_file(path);
        let env = (if al_truthy(contracts) { xae_make_env_ct() } else { xae_make_env() });
        let (load_ok, load_val, env1) = xae_try_run_ex(src, env);
        if (!al_truthy(load_ok)) {
            print("LispError:", load_val);
            1
        } else if call_fn.is_none() {
            xae_print_result(load_val, raw_flag);
            0
        } else {
            let parsed_a = (if args_str.is_none() { cons(true, None) } else { xae_try_parse_args(args_str) });
            if (!al_truthy(head(parsed_a))) {
                print("LispError:", tail(parsed_a));
                1
            } else {
                let call_r = xae_try_call(env1, call_fn, tail(parsed_a));
                if (!al_truthy(head(call_r))) {
                    print("LispError:", tail(call_r));
                    1
                } else {
                    xae_print_result(tail(call_r), raw_flag);
                    0
                }
            }
        }
    }
}

/// Evaluates an inline --eval expression string (honoring --check-contracts and --raw) and returns a process exit code.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_cli_eval_expr(src: Val, raw_flag: Val, contracts: bool) -> Val {
    let env = (if al_truthy(contracts) { xae_make_env_ct() } else { xae_make_env() });
    let r = xae_try_run(src, env);
    if al_truthy(head(r)) {
        xae_print_result(tail(r), raw_flag);
        0
    } else {
        print("LispError:", tail(r));
        1
    }
}

/// Returns the canonical CLI usage line for alien-eval.
pub fn xae_usage_line() -> String {
    "Usage: alien-eval --self-test | --eval-file <path> [--call <fn>] [--args <sexp>] [--raw] [--check-contracts] | --eval <expr> [--raw] [--check-contracts] | --help"
}

/// Standalone CLI entry point for alien-eval dispatching self-test, file/expr evaluation, distributed test worker, and help.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xa_cli_main() -> Val {
    let cfg = xae_cli_parse(tail(sys_argv()), None, None, None, None, None, None, None, None);
    let mode = al_at(cfg, 0);
    if al_eq(mode, sym("self-test")) {
        xae_run_self_test()
    } else if al_eq(mode, sym("eval-file")) {
        xae_cli_eval_file(al_at(cfg, 1), al_at(cfg, 2), al_at(cfg, 3), al_at(cfg, 4), al_at(cfg, 7))
    } else if al_eq(mode, sym("eval-expr")) {
        xae_cli_eval_expr(al_at(cfg, 5), al_at(cfg, 4), al_at(cfg, 7))
    } else if al_eq(mode, sym("dist-node2")) {
        let da = al_at(cfg, 6);
        xae_run_dist_node2(nth(0, da), nth(1, da), nth(2, da))
    } else if al_eq(mode, sym("err")) {
        print("Error:", al_at(cfg, 1));
        1
    } else if al_eq(mode, sym("help")) {
        print(xae_usage_line());
        0
    } else {
        print(xae_usage_line());
        1
    }
}

pub fn al_toplevel() {
    xae_def_b(xae_b_cons, "cons", cons, any, any);
    xae_def_b(xae_b_null, "null", null, any);
    xae_def_b(xae_b_not, "not", not, any);
    xae_def_b(xae_b_pairp, "pairp", pairp, any);
    xae_def_b(xae_b_symbolp, "symbolp", symbolp, any);
    xae_def_b(xae_b_stringp, "stringp", stringp, any);
    xae_def_b(xae_b_numberp, "numberp", numberp, any);
    xae_def_b(xae_b_eq, "eq", eq, any, any);
    xae_def_b(xae_b_equal, "equal", equal, any, any);
    xae_def_b(xae_b_reverse, "reverse", reverse, any);
    xae_def_b(xae_b_length, "length", length, any);
    xae_def_b(xae_b_assoc, "assoc", assoc, any, any);
    xae_def_b(xae_b_member, "member", member, any, any);
    xae_def_b(xae_b_le, "<=", _lt__eq_, int, int);
    xae_def_b(xae_b_ge, ">=", _gt__eq_, int, int);
    xae_def_b(xae_b_string_length, "string-length", len, str);
    xae_def_b_ref(xae_b_string_ref, "string-ref", str, idx, len, string_ref);
    xae_def_b(xae_b_substring, "substring", sub, str, idx, idx);
    xae_def_b(xae_b_sha256, "sha256", sha256, str);
    xae_def_b(xae_b_hmac_sha256, "hmac-sha256", hmac_sha256, str, str);
    xae_def_b(xae_b_string_downcase, "string-downcase", string_downcase, str);
    xae_def_b(xae_b_char_code, "char-code", char_code, str);
    xae_def_b(xae_b_string_to_symbol, "string-to-symbol", sym, str);
    xae_def_b(xae_b_string_to_number, "string-to-number", int, str);
    xae_def_b(xae_b_number_to_string, "number-to-string", str, int);
    xae_def_b_ref(xae_b_char_code_at, "char-code-at", str, idx, len, at);
    xae_def_b_cap(xae_b_write_file, "write-file", _bangfs, write_file, str, str);
    xae_def_b_cap(xae_b_write_stdout, "write-stdout", _bangio, write_stdout, str);
    xae_def_b_cap(xae_b_append_file, "append-file", _bangfs, append_file, str, str);
    xae_def_b_cap(xae_b_read_line, "read-line", _bangio, read_line);
    xae_def_b_cap(xae_b_cli_args, "cli-args", _bangio, cli_args);
    xae_def_b(xae_b_format_sexp, "format-sexp", xae_format_sexp, any);
    xae_def_b(xae_b_format_program, "format-program", xae_format_program, any);
    xae_def_b_ref(xae_b_vec_ref, "vec-ref", vec, int, len, at);
    xae_def_b_set(xae_b_vec_set, "vec-set", vec, any, len, put);
    xae_def_b(xae_b_vec_len, "vec-len", len, vec);
    xae_def_b(xae_b_vecp, "vecp", vecp, any);
    xae_def_b(xae_b_make_map, "make-map", map);
    xae_def_b(xae_b_map_get, "map-get", get, map, any);
    xae_def_b(xae_b_map_put, "map-put", put, map, any, any);
    xae_def_b(xae_b_map_del, "map-del", del, map, any);
    xae_def_b(xae_b_map_has, "map-has", has, map, any);
    xae_def_b(xae_b_map_len, "map-len", len, map);
    xae_def_b(xae_b_map_keys, "map-keys", map_keys, map);
    xae_def_b(xae_b_mapp, "mapp", mapp, any);
    xae_def_b(xae_b_bytes_byte, "bytes-byte", bytes_byte, int);
    xae_def_b(xae_b_bytes_u32, "bytes-u32", bytes_u32, int);
    xae_def_b(xae_b_bytes_u64, "bytes-u64", bytes_u64, int);
    xae_def_b_cap(xae_b_bytes_write_file, "bytes-write-file", _bangfs, bytes_write_file, str, str, idx);
    xae_def_b_bytes_at(xae_b_bytes_u32_at, "bytes-u32-at", 4, bytes_u32_at);
    xae_def_b_bytes_at(xae_b_bytes_u64_at, "bytes-u64-at", 8, bytes_u64_at);
    xae_def_b(xae_b_fx_add, "fx+", fx_plus_, idx, idx);
    xae_def_b(xae_b_fx_mul, "fx*", fx_star_, idx, idx);
    xae_def_b(xae_b_fx_lt, "fx<", fx_lt_, idx, idx);
    xae_def_b(xae_b_fx_gt, "fx>", fx_gt_, idx, idx);
    xae_def_b(xae_b_fx_le, "fx<=", fx_lt__eq_, idx, idx);
    xae_def_b(xae_b_fx_ge, "fx>=", fx_gt__eq_, idx, idx);
    xae_def_b(xae_b_fx_eq, "fx=", fx_eq_, idx, idx);
    xae_def_b(xae_b_fxand, "fxand", fxand, idx, idx);
    xae_def_b(xae_b_fxor, "fxor", fxor, idx, idx);
    xae_def_b(xae_b_fxxor, "fxxor", fxxor, idx, idx);
    xae_def_b(xae_b_fxshl, "fxshl", fxshl, idx, idx);
    xae_def_b(xae_b_fxshr, "fxshr", fxshr, idx, idx);
    xae_def_b_cap(xae_b_self, "self", _bangactors, self_);
    xae_def_b(xae_b_pidp, "pidp", pidp, any);
    xae_def_b_cap(xae_b_monitor, "monitor", _bangactors, monitor, pid);
    xae_def_b_cap(xae_b_sys_argv, "sys-argv", _bangio, sys_argv);
    xae_def_b_cap(xae_b_sys_stat, "sys-stat", _bangfs_ro, sys_stat, str);
    xae_def_b_cap(xae_b_sys_lstat, "sys-lstat", _bangfs_ro, sys_lstat, str);
    xae_def_b_cap(xae_b_sys_readlink, "sys-readlink", _bangfs_ro, sys_readlink, str);
    xae_def_b_cap(xae_b_sys_getcwd, "sys-getcwd", _bangfs_ro, sys_getcwd);
    xae_def_b_cap(xae_b_sys_mkdir, "sys-mkdir", _bangfs, sys_mkdir, str);
    xae_def_b_cap(xae_b_sys_rename, "sys-rename", _bangfs, sys_rename, str, str);
    xae_def_b_cap(xae_b_sys_unlink, "sys-unlink", _bangfs, sys_unlink, str);
    xae_def_b_cap(xae_b_sys_time_ns, "sys-time-ns", _bangio, sys_time_ns);
    xae_def_b_cap(xae_b_sys_readdir, "sys-readdir", _bangfs_ro, sys_readdir, str);
    xae_def_b(xae_b_futurep, "futurep", xae_futurep, any);
    xae_def_b_bytes_at(xae_b_bytes_i64_at, "bytes-i64-at", 8, bytes_i64_at);
    xae_def_b(xae_b_slicep, "slicep", slicep, any);
    xae_def_b(xae_b_slice_len, "slice-len", len, slice);
    xae_def_b_ref(xae_b_slice_ref, "slice-ref", slice, int, len, at);
    xae_def_b(xae_b_slice_to_string, "slice-to-string", str, slice);
    xae_def_b(xae_b_slice_to_symbol, "slice-to-symbol", sym, slice);
    xae_def_b(xae_b_map_merge, "map-merge", map_merge, map, map);
    xae_def_b(xae_b_f64_vecp, "f64-vecp", f64_vecp, any);
    xae_def_b(xae_b_f64_vec_len, "f64-vec-len", f64_vec_len, f64vec);
    xae_def_b_ref(xae_b_f64_vec_ref, "f64-vec-ref", f64vec, idx, f64_vec_len, f64_vec_ref);
    xae_def_b_set(xae_b_f64_vec_set, "f64-vec-set", f64vec, f64num_f64, f64_vec_len, f64_vec_set);
    xae_def_b_veclen2(xae_b_f64_vec_dot, "f64-vec-dot", f64vec, f64_vec_len, f64_vec_dot);
    xae_def_b_veclen2(xae_b_f64_vec_add, "f64-vec-add", f64vec, f64_vec_len, f64_vec_add);
    xae_def_b_veclen2(xae_b_f64_vec_mul, "f64-vec-mul", f64vec, f64_vec_len, f64_vec_mul);
    xae_def_b(xae_b_f64_vec_scale, "f64-vec-scale", f64_vec_scale, f64vec, f64);
    xae_def_b(xae_b_f64_vec_sum, "f64-vec-sum", f64_vec_sum, f64vec);
    xae_def_b(xae_b_i64_vecp, "i64-vecp", i64_vecp, any);
    xae_def_b(xae_b_i64_vec_len, "i64-vec-len", i64_vec_len, i64vec);
    xae_def_b_ref(xae_b_i64_vec_ref, "i64-vec-ref", i64vec, int, i64_vec_len, i64_vec_ref);
    xae_def_b(xae_b_i64_vec_sum, "i64-vec-sum", i64_vec_sum, i64vec);
    xae_def_b(xae_b_f32_vecp, "f32-vecp", f32_vecp, any);
    xae_def_b(xae_b_f32_vec_len, "f32-vec-len", f32_vec_len, f32vec);
    xae_def_b_ref(xae_b_f32_vec_ref, "f32-vec-ref", f32vec, int, f32_vec_len, f32_vec_ref);
    xae_def_b_set(xae_b_f32_vec_set, "f32-vec-set", f32vec, f64num, f32_vec_len, f32_vec_set);
    xae_def_b_veclen2(xae_b_f32_vec_dot, "f32-vec-dot", f32vec, f32_vec_len, f32_vec_dot);
    xae_def_b_veclen2(xae_b_f32_vec_add, "f32-vec-add", f32vec, f32_vec_len, f32_vec_add);
    xae_def_b(xae_b_f32_vec_scale, "f32-vec-scale", f32_vec_scale, f32vec, f64num);
    xae_def_b(xae_b_f32_vec_sum, "f32-vec-sum", f32_vec_sum, f32vec);
    xae_def_b(xae_b_i32_vecp, "i32-vecp", i32_vecp, any);
    xae_def_b(xae_b_i32_vec_len, "i32-vec-len", i32_vec_len, i32vec);
    xae_def_b_ref(xae_b_i32_vec_ref, "i32-vec-ref", i32vec, int, i32_vec_len, i32_vec_ref);
    xae_def_b_set(xae_b_i32_vec_set, "i32-vec-set", i32vec, i32, i32_vec_len, i32_vec_set);
    xae_def_b_veclen2(xae_b_i32_vec_add, "i32-vec-add", i32vec, i32_vec_len, i32_vec_add);
    xae_def_b(xae_b_i32_vec_sum, "i32-vec-sum", i32_vec_sum, i32vec);
    xae_def_b(xae_b_u8_vecp, "u8-vecp", u8_vecp, any);
    xae_def_b(xae_b_u8_vec_len, "u8-vec-len", u8_vec_len, u8vec);
    xae_def_b_ref(xae_b_u8_vec_ref, "u8-vec-ref", u8vec, int, u8_vec_len, u8_vec_ref);
    xae_def_b_set(xae_b_u8_vec_set, "u8-vec-set", u8vec, u8, u8_vec_len, u8_vec_set);
    xae_def_b(xae_b_u8_vec_sum, "u8-vec-sum", u8_vec_sum, u8vec);
    xae_def_b(xae_b_f64_to_int, "f64->int", f64_to_int, f64num);
    xae_def_b(xae_b_f64_to_str, "f64->str", f64_to_str, f64num);
    xae_def_b(xae_b_f64p, "f64p", f64p, any);
    xae_def_b(xae_b_f64_add, "f64+", f64_plus_, f64num, f64num);
    xae_def_b(xae_b_f64_sub, "f64-", f64_, f64num, f64num);
    xae_def_b(xae_b_f64_mul, "f64*", f64_star_, f64num, f64num);
    xae_def_b(xae_b_f64_div, "f64/", f64_div_, f64num, f64num);
    xae_def_b(xae_b_f64sqrt, "f64sqrt", f64sqrt, f64num);
    xae_def_b(xae_b_f64_lt, "f64<", f64_lt_, f64num, f64num);
    xae_def_b(xae_b_f64_gt, "f64>", f64_gt_, f64num, f64num);
    xae_def_b(xae_b_f64_eq, "f64=", f64_eq_, f64num, f64num);
    xae_def_b(xae_b_pvec_empty, "pvec-empty", pvec_empty);
    xae_def_b(xae_b_pvecp, "pvecp", pvecp, any);
    xae_def_b(xae_b_pvec_len, "pvec-len", pvec_len, pvec);
    xae_def_b_ref(xae_b_pvec_ref, "pvec-ref", pvec, int, pvec_len, pvec_ref);
    xae_def_b_set(xae_b_pvec_set, "pvec-set", pvec, any, pvec_len, pvec_set);
    xae_def_b(xae_b_pvec_push, "pvec-push", pvec_push, pvec, any);
}

