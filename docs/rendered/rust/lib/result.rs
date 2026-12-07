// [Alien pure view (rust) | 17 fns, 2 structs | 6 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }

pub mod result {
    // export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-err, option-unwrap-or, option-map, option-and-then, option-or, result-unwrap-or, result-map, result-map-err, result-and-then, result-or-else, result-to-option, option-to-result, map-get-opt, vec-get-opt, pvec-get-opt, list-head-opt, from-try, parse-lisp-result

    /// Optional value ADT representing either absence (`None`) or a present payload (`Some`).
    #[derive(Debug, Clone, PartialEq)]
    pub enum Option<A> {
        None,
        Some(A),
    }

    /// Fallible outcome ADT representing either a success value (`Ok`) or an error payload (`Err`).
    #[derive(Debug, Clone, PartialEq)]
    pub enum Result<Ok, Err> {
        Ok(Ok),
        Err(Err),
    }

    /// Extracts the payload from Some or yields the fallback on None without raising.
    pub fn option_unwrap_or<A>(o: Option<A>, default: A) -> A {
        match o {
            result::Option::None => {
                default
            }
            result::Option::Some(v) => {
                v
            }
        }
    }

    /// Transforms a Some payload with a unary function (propagating its effects) while preserving None.
    // !caps: !e
    pub fn option_map<A, B>(o: Option<A>, f: impl Fn(A) -> B) -> Option<B> {
        match o {
            result::Option::None => {
                result::Option::None
            }
            result::Option::Some(v) => {
                result::Option::Some(f(v))
            }
        }
    }

    /// Chains a fallible Option-returning step over Some (propagating its effects), short-circuiting on None.
    // !caps: !e
    pub fn option_and_then<A, B>(o: Option<A>, f: impl Fn(A) -> Option<B>) -> Option<B> {
        match o {
            result::Option::None => {
                result::Option::None
            }
            result::Option::Some(v) => {
                f(v)
            }
        }
    }

    /// Returns the primary Option when present, falling back to an alternative Option on None.
    pub fn option_or<A>(o: Option<A>, alt: Option<A>) -> Option<A> {
        match o {
            result::Option::None => {
                alt
            }
            result::Option::Some(_) => {
                o
            }
        }
    }

    /// Extracts the payload from Ok or yields the fallback on Err without raising.
    pub fn result_unwrap_or<Ok, Err>(r: Result<Ok, Err>, default: Ok) -> Ok {
        match r {
            result::Result::Ok(v) => {
                v
            }
            result::Result::Err(_) => {
                default
            }
        }
    }

    /// Transforms an Ok payload with a unary function (propagating its effects) while re-wrapping Err unchanged.
    // !caps: !e
    pub fn result_map<Ok, Ok2, Err>(r: Result<Ok, Err>, f: impl Fn(Ok) -> Ok2) -> Result<Ok2, Err> {
        match r {
            result::Result::Ok(v) => {
                result::Result::Ok(f(v))
            }
            result::Result::Err(e) => {
                result::Result::Err(e)
            }
        }
    }

    /// Transforms an Err payload with a unary function (propagating its effects) while re-wrapping Ok unchanged.
    // !caps: !e
    pub fn result_map_err<Ok, Err, Err2>(r: Result<Ok, Err>, f: impl Fn(Err) -> Err2) -> Result<Ok, Err2> {
        match r {
            result::Result::Ok(v) => {
                result::Result::Ok(v)
            }
            result::Result::Err(e) => {
                result::Result::Err(f(e))
            }
        }
    }

    /// Chains a fallible Result-returning step over Ok (propagating its effects), short-circuiting and re-wrapping Err.
    // !caps: !e
    pub fn result_and_then<Ok, Ok2, Err>(r: Result<Ok, Err>, f: impl Fn(Ok) -> Result<Ok2, Err>) -> Result<Ok2, Err> {
        match r {
            result::Result::Ok(v) => {
                f(v)
            }
            result::Result::Err(e) => {
                result::Result::Err(e)
            }
        }
    }

    /// Recovers from Err with an effect-polymorphic callback, preserving a successful payload unchanged.
    // !caps: !e
    pub fn result_or_else<Ok, Err, Err2>(r: Result<Ok, Err>, f: impl Fn(Err) -> Result<Ok, Err2>) -> Result<Ok, Err2> {
        match r {
            result::Result::Ok(v) => {
                result::Result::Ok(v)
            }
            result::Result::Err(e) => {
                f(e)
            }
        }
    }

    /// Converts Ok to Some and discards any Err payload as None.
    pub fn result_to_option<Ok, Err>(r: Result<Ok, Err>) -> Option<Ok> {
        match r {
            result::Result::Ok(v) => {
                result::Option::Some(v)
            }
            result::Result::Err(_e) => {
                result::Option::None
            }
        }
    }

    /// Promotes an Option into a Result, supplying the given error value when absent.
    pub fn option_to_result<A, Err>(o: Option<A>, e: Err) -> Result<A, Err> {
        match o {
            result::Option::None => {
                result::Result::Err(e)
            }
            result::Option::Some(v) => {
                result::Result::Ok(v)
            }
        }
    }

    /// Safe map lookup returning Some even when the stored value is nil, or None if absent;
    /// uses one HAMT lookup on the common non-nil hit path and re-probes only on nil.
    pub fn map_get_opt<K, V>(m: HashMap<K, V>, key: K) -> Option<V> {
        let val = m.get(key);
        if ((!val.is_none()) || m.contains_key(key)) {
            result::Option::Some(val)
        } else {
            result::Option::None
        }
    }

    /// Checks a generic index without narrowing exact BigInts to fixnums at the function boundary.
    pub fn vec_get_opt<A, Index>(v: Vec<A>, i: Index) -> Option<A> {
        if numberp(i).is_none() {
            panic!("{}", "vec-get-opt: expected integer index");
        } else {
            let n = v.len();
            let pos = (i as i64);
            let idx = (if (pos < 0) { (pos + n) } else { pos });
            if ((idx < 0) || (idx >= n)) {
                result::Option::None
            } else {
                result::Option::Some(al_vec_ref(v, idx))
            }
        }
    }

    /// Safe persistent-vector lookup supporting negative and BigInt indices; errors on non-integer index.
    /// Calls the stdlib's private xa-pvec-len / xa-pvec-ref so a user pvec-len / pvec-ref override cannot hijack it.
    pub fn pvec_get_opt<A, Index>(pv: Vec<A>, i: Index) -> Option<A> {
        if numberp(i).is_none() {
            panic!("{}", "pvec-get-opt: expected integer index");
        } else {
            let n = xa_pvec_len(pv);
            let pos = (i as i64);
            let idx = (if (pos < 0) { (pos + n) } else { pos });
            if ((idx < 0) || (idx >= n)) {
                result::Option::None
            } else {
                result::Option::Some(xa_pvec_ref(pv, idx))
            }
        }
    }

    /// Safe list head extraction returning Some on pairs (including nil car) and None on nil.
    pub fn list_head_opt<A>(xs: Vec<A>) -> Option<A> {
        if pairp(xs) {
            result::Option::Some(head(xs))
        } else {
            result::Option::None
        }
    }

    /// Adapts a runtime #(ok v) / #(err msg) try-vector into Result, returning Err on malformed inputs.
    /// The input stays an unconstrained type parameter so any runtime value still reaches the Err path
    /// instead of a parameter type guard, and the Ok payload type b is chosen by the caller's context.
    pub fn from_try<A, B>(r: A) -> Result<B, String> {
        if (vecp(r) && (r.len() == 2)) {
            let tag = r[0];
            if al_eq(tag, sym("ok")) {
                let k = 1;
                result::Result::Ok(al_vec_ref(vec![0, r[1]], k))
            } else if al_eq(tag, sym("err")) {
                let payload = r[1];
                result::Result::Err((if stringp(payload) { payload } else { format_sexp(payload) }))
            } else {
                result::Result::Err("from-try: invalid try result")
            }
        } else {
            result::Result::Err("from-try: invalid try result")
        }
    }

    /// Pure S-expression parser returning Ok forms or Err message without requiring !try; calls the stdlib's
    /// private reader core so a user try-parse-lisp override cannot hijack it. The form payload stays generic.
    pub fn parse_lisp_result<A>(src: String) -> Result<A, String> {
        from_try(xa_std_parse_lisp_try(src))
    }

}

