# [Alien pure view (python) | 17 fns, 2 structs | 6 effectful]
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
A = TypeVar("A")
Err = TypeVar("Err")
Ok = TypeVar("Ok")
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
    if type(x) is int: return x
    if type(x) is float:
        if x != x or x == float("inf") or x == float("-inf"): raise ValueError("int of a non-finite float")
        return int(x)
    if type(x) is str:
        i, n = 0, len(x)
        while i < n and x[i] in " \t\n\r": i += 1
        j = i + 1 if i < n and x[i] in "+-" else i
        k = j
        while k < n and "0" <= x[k] <= "9": k += 1
        return int(x[i:k]) if k > j else 0
    raise TypeError("int: unsupported operand")
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error

# module result

# export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-err, option-unwrap-or, option-map, option-and-then, option-or, result-unwrap-or, result-map, result-map-err, result-and-then, result-or-else, result-to-option, option-to-result, map-get-opt, vec-get-opt, pvec-get-opt, list-head-opt, from-try, parse-lisp-result

# Optional value ADT representing either absence (`None`) or a present payload (`Some`).
@dataclass(frozen=True)
class Result__None(Generic[A]):
    pass

@dataclass(frozen=True)
class Result__Some(Generic[A]):
    val: A

Result__Option = Result__None[A] | Result__Some[A]

# Fallible outcome ADT representing either a success value (`Ok`) or an error payload (`Err`).
@dataclass(frozen=True)
class Result__Ok(Generic[Ok, Err]):
    val: Ok

@dataclass(frozen=True)
class Result__Err(Generic[Ok, Err]):
    err: Err

Result__Result = Result__Ok[Ok, Err] | Result__Err[Ok, Err]

# Extracts the payload from Some or yields the fallback on None without raising.
def result__option_unwrap_or[A](o: Result__Option[A], default: A) -> A:
    match o:
        case Result__None():
            return default
        case Result__Some(v):
            return v

# Transforms a Some payload with a unary function (propagating its effects) while preserving None.
# !caps: !e
def result__option_map[A, B](o: Result__Option[A], f: Callable[[A], B]) -> Result__Option[B]:
    match o:
        case Result__None():
            return Result__None()
        case Result__Some(v):
            return Result__Some(f(v))

# Chains a fallible Option-returning step over Some (propagating its effects), short-circuiting on None.
# !caps: !e
def result__option_and_then[A, B](o: Result__Option[A], f: Callable[[A], Result__Option[B]]) -> Result__Option[B]:
    match o:
        case Result__None():
            return Result__None()
        case Result__Some(v):
            return f(v)

# Returns the primary Option when present, falling back to an alternative Option on None.
def result__option_or[A](o: Result__Option[A], alt: Result__Option[A]) -> Result__Option[A]:
    match o:
        case Result__None():
            return alt
        case Result__Some(_):
            return o

# Extracts the payload from Ok or yields the fallback on Err without raising.
def result__result_unwrap_or[Ok, Err](r: Result__Result[Ok, Err], default: Ok) -> Ok:
    match r:
        case Result__Ok(v):
            return v
        case Result__Err(_):
            return default

# Transforms an Ok payload with a unary function (propagating its effects) while re-wrapping Err unchanged.
# !caps: !e
def result__result_map[Ok, Ok2, Err](r: Result__Result[Ok, Err], f: Callable[[Ok], Ok2]) -> Result__Result[Ok2, Err]:
    match r:
        case Result__Ok(v):
            return Result__Ok(f(v))
        case Result__Err(e):
            return Result__Err(e)

# Transforms an Err payload with a unary function (propagating its effects) while re-wrapping Ok unchanged.
# !caps: !e
def result__result_map_err[Ok, Err, Err2](r: Result__Result[Ok, Err], f: Callable[[Err], Err2]) -> Result__Result[Ok, Err2]:
    match r:
        case Result__Ok(v):
            return Result__Ok(v)
        case Result__Err(e):
            return Result__Err(f(e))

# Chains a fallible Result-returning step over Ok (propagating its effects), short-circuiting and re-wrapping Err.
# !caps: !e
def result__result_and_then[Ok, Ok2, Err](r: Result__Result[Ok, Err], f: Callable[[Ok], Result__Result[Ok2, Err]]) -> Result__Result[Ok2, Err]:
    match r:
        case Result__Ok(v):
            return f(v)
        case Result__Err(e):
            return Result__Err(e)

# Recovers from Err with an effect-polymorphic callback, preserving a successful payload unchanged.
# !caps: !e
def result__result_or_else[Ok, Err, Err2](r: Result__Result[Ok, Err], f: Callable[[Err], Result__Result[Ok, Err2]]) -> Result__Result[Ok, Err2]:
    match r:
        case Result__Ok(v):
            return Result__Ok(v)
        case Result__Err(e):
            return f(e)

# Converts Ok to Some and discards any Err payload as None.
def result__result_to_option[Ok, Err](r: Result__Result[Ok, Err]) -> Result__Option[Ok]:
    match r:
        case Result__Ok(v):
            return Result__Some(v)
        case Result__Err(_e):
            return Result__None()

# Promotes an Option into a Result, supplying the given error value when absent.
def result__option_to_result[A, Err](o: Result__Option[A], e: Err) -> Result__Result[A, Err]:
    match o:
        case Result__None():
            return Result__Err(e)
        case Result__Some(v):
            return Result__Ok(v)

# Safe map lookup returning Some even when the stored value is nil, or None if absent;
# uses one HAMT lookup on the common non-nil hit path and re-probes only on nil.
def result__map_get_opt[K, V](m: dict[K, V], key: K) -> Result__Option[V]:
    val = m.get(key)
    if ((not (val is None)) or (key in m)):
        return Result__Some(val)
    else:
        return Result__None()

# Checks a generic index without narrowing exact BigInts to fixnums at the function boundary.
def result__vec_get_opt[A, Index](v: list[A], i: Index) -> Result__Option[A]:
    if (numberp(i) is None):
        raise RuntimeError("vec-get-opt: expected integer index")
    else:
        n = al_len(v)
        pos = al_int(i)
        idx = ((pos + n) if (pos < 0) else pos)
        if ((idx < 0) or (idx >= n)):
            return Result__None()
        else:
            return Result__Some(al_vec_ref(v, idx))

# Safe persistent-vector lookup supporting negative and BigInt indices; errors on non-integer index.
# Calls the stdlib's private xa-pvec-len / xa-pvec-ref so a user pvec-len / pvec-ref override cannot hijack it.
def result__pvec_get_opt[A, Index](pv: list[A], i: Index) -> Result__Option[A]:
    if (numberp(i) is None):
        raise RuntimeError("pvec-get-opt: expected integer index")
    else:
        n = xa_pvec_len(pv)
        pos = al_int(i)
        idx = ((pos + n) if (pos < 0) else pos)
        if ((idx < 0) or (idx >= n)):
            return Result__None()
        else:
            return Result__Some(xa_pvec_ref(pv, idx))

# Safe list head extraction returning Some on pairs (including nil car) and None on nil.
def result__list_head_opt[A](xs: list[A]) -> Result__Option[A]:
    if pairp(xs):
        return Result__Some(head(xs))
    else:
        return Result__None()

# Adapts a runtime #(ok v) / #(err msg) try-vector into Result, returning Err on malformed inputs.
# The input stays an unconstrained type parameter so any runtime value still reaches the Err path
# instead of a parameter type guard, and the Ok payload type b is chosen by the caller's context.
def result__from_try[A, B](r: A) -> Result__Result[B, str]:
    if (vecp(r) and al_num_eq(al_len(r), 2)):
        tag = r[0]
        if al_eq(tag, sym("ok")):
            k = 1
            return Result__Ok(al_vec_ref([0, r[1]], k))
        elif al_eq(tag, sym("err")):
            payload = r[1]
            return Result__Err((payload if stringp(payload) else format_sexp(payload)))
        else:
            return Result__Err("from-try: invalid try result")
    else:
        return Result__Err("from-try: invalid try result")

# Pure S-expression parser returning Ok forms or Err message without requiring !try; calls the stdlib's
# private reader core so a user try-parse-lisp override cannot hijack it. The form payload stays generic.
def result__parse_lisp_result[A](src: str) -> Result__Result[A, str]:
    return result__from_try(xa_std_parse_lisp_try(src))

