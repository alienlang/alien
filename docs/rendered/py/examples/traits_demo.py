# [Alien pure view (python) | 41 fns, 3 structs | 3 effectful]
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
S = TypeVar("S")
from typing import Protocol
from typing import TypeVar
A = TypeVar("A")
B = TypeVar("B")
C = TypeVar("C")
Elem = TypeVar("Elem")
from typing import Annotated, Any
def map_put(m, k, v): return {**m, k: v}
def cons(a, b): return (a, b)
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_str(x): return "nil" if x is None or x is False else ("t" if x is True else str(x))  # str: nil and t keep their Alien spelling, never None or True
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d

# Named record ordered by points first and tag second, showing traits over a user struct type.
@dataclass(frozen=True)
class Score:
    tag: str
    pts: int

# Total order over one type: cmp returns a negative, zero, or positive i64 like strcmp.
# Alien trait Ord: statically monomorphized, zero runtime dispatch.
class Ord[A](Protocol):
    def cmp(self, x: A, y: A) -> int: ...

# Rendering of one type to a stable, human-readable string.
# Alien trait Show: statically monomorphized, zero runtime dispatch.
class Show[A](Protocol):
    def show(self, x: A) -> str: ...

# Three-way integer comparison normalized to -1/0/1, contracted so callers may rely on the sign
# alone and never on a subtraction that could overflow the 61-bit fixnum range.
# local
def i64_cmp(x: int, y: int) -> int:
    if (x < y):
        result = -1
    elif (x > y):
        result = 1
    else:
        result = 0
    assert ((result >= -1) and (result <= 1)), "ensures"
    return result

def ord_i64_cmp(x: int, y: int) -> int:
    return i64_cmp(x, y)

# Alien impl (Ord i64)
class Ord_i64:
    cmp = staticmethod(ord_i64_cmp)

def show_i64_show(x: int) -> str:
    return al_str(x)

# Alien impl (Show i64)
class Show_i64:
    show = staticmethod(show_i64_show)

# Compares two strings byte by byte from index i, the loop behind the (Ord str) impl.
# local
def str_cmp_at(x: str, y: str, i: int) -> int:
    # decreases: (al_len(x) - i)
    assert ((i >= 0) and (i <= al_len(x))), "requires"
    if ((i >= al_len(x)) and (i >= al_len(y))):
        return 0
    elif (i >= al_len(x)):
        return -1
    elif (i >= al_len(y)):
        return 1
    elif (al_at(x, i) < al_at(y, i)):
        return -1
    elif (al_at(x, i) > al_at(y, i)):
        return 1
    else:
        return str_cmp_at(x, y, (i + 1))

def ord_str_cmp(x: str, y: str) -> int:
    return str_cmp_at(x, y, 0)

# Alien impl (Ord str)
class Ord_str:
    cmp = staticmethod(ord_str_cmp)

def show_str_show(x: str) -> str:
    return x

# Alien impl (Show str)
class Show_str:
    show = staticmethod(show_str_show)

def ord_score_cmp(x: Score, y: Score) -> int:
    d = cmp(score_pts(x), score_pts(y))
    if al_num_eq(d, 0):
        return cmp(score_tag(x), score_tag(y))
    else:
        return d

# Alien impl (Ord score)
class Ord_score:
    cmp = staticmethod(ord_score_cmp)

# Alien resolves this trait method statically; this view forwards to the impls.
def cmp(x, y):
    if isinstance(x, int) and not isinstance(x, bool):
        return ord_i64_cmp(x, y)
    if isinstance(x, str):
        return ord_str_cmp(x, y)
    return ord_score_cmp(x, y)

def show_score_show(x: Score) -> str:
    return (score_tag(x) + ":" + al_str(score_pts(x)))

# Alien impl (Show score)
class Show_score:
    show = staticmethod(show_score_show)

# Alien resolves this trait method statically; this view forwards to the impls.
def show(x):
    if isinstance(x, int) and not isinstance(x, bool):
        return show_i64_show(x)
    if isinstance(x, str):
        return show_str_show(x)
    return show_score_show(x)

# Reverses one element list onto acc in a single tail-recursive pass, the loop every worker shares.
# local
def rev_onto[A](xs: list[A], acc: list[A]) -> list[A]:
    if (xs is None):
        return acc
    else:
        return rev_onto(tail(xs), cons(head(xs), acc))

# Reverses a list of runs, the same loop one level up, so each merge pass can rebuild in input order.
# local
def rev_runs[A](runs: list[list[A]], acc: list[list[A]]) -> list[list[A]]:
    if (runs is None):
        return acc
    else:
        return rev_runs(tail(runs), cons(head(runs), acc))

# Merges two Ord-sorted lists into one, accumulating in reverse to stay tail recursive and stable.
# local
def merge_onto[A: Ord](xs: list[A], ys: list[A], acc: list[A]) -> list[A]:
    if (xs is None):
        return rev_onto(acc, ys)
    elif (ys is None):
        return rev_onto(acc, xs)
    elif (cmp(head(xs), head(ys)) <= 0):
        return merge_onto(tail(xs), ys, cons(head(xs), acc))
    else:
        return merge_onto(xs, tail(ys), cons(head(ys), acc))

# Wraps one element as a one-element run, the base case every bottom-up merge starts from.
# local
def one_run[A](x: A) -> list[A]:
    return [x]

# Seeds the bottom-up sort with one single-element run per input element, in input order.
# local
def singletons[A](xs: list[A], acc: list[list[A]]) -> list[list[A]]:
    if (xs is None):
        return rev_runs(acc, None)
    else:
        return singletons(tail(xs), cons(one_run(head(xs)), acc))

# Merges adjacent run pairs once, halving the run count while preserving stability.
# local
def merge_pass[A: Ord](runs: list[list[A]], acc: list[list[A]]) -> list[list[A]]:
    if (runs is None):
        return rev_runs(acc, None)
    elif (tail(runs) is None):
        return merge_pass(tail(runs), cons(merge_onto(head(runs), None, None), acc))
    else:
        return merge_pass(tail(tail(runs)), cons(merge_onto(head(runs), head(tail(runs)), None), acc))

# Repeats merge passes until a single run remains, giving O(n log n) merges in O(1) stack.
# local
def merge_rounds[A: Ord](runs: list[list[A]]) -> list[A]:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return merge_rounds(merge_pass(runs, None))

# Stable bottom-up merge sort for any Ord type, specialized per element type with no dispatch.
def merge_sort[A: Ord](xs: list[A]) -> list[A]:
    return merge_rounds(singletons(xs, None))

# Clamps x into the inclusive lo..hi window of any Ord type, returning one of its three arguments.
def clamp[A: Ord](x: A, lo: A, hi: A) -> A:
    if (cmp(x, lo) < 0):
        result = lo
    elif (cmp(x, hi) > 0):
        result = hi
    else:
        result = x
    assert (al_equal(result, x) or al_equal(result, lo) or al_equal(result, hi)), "ensures"
    return result

# Applies an effect-annotated transform to every element, preserving order and the caller's effect.
# local
# !caps: !e
def map_onto[A](f: Callable[[A], A], xs: list[A], acc: list[A]) -> list[A]:
    if (xs is None):
        return rev_onto(acc, None)
    else:
        return map_onto(f, tail(xs), cons(f(head(xs)), acc))

# Sorts first, then maps: one constrained generic that is generic in its element type and its effect.
# !caps: !e
def map_sorted[A: Ord](f: Callable[[A], A], xs: list[A]) -> list[A]:
    return map_onto(f, merge_sort(xs), None)

# Joins shown elements with commas, the tail-recursive worker behind render.
# local
def show_onto[A: Show](xs: list[A], acc: str) -> str:
    if (xs is None):
        return acc
    else:
        return show_onto(tail(xs), (show(head(xs)) if al_equal(acc, "") else (acc + "," + show(head(xs)))))

# Renders any Show list as a single comma-separated line, so every demo row prints identically.
def render[A: Show](xs: list[A]) -> str:
    return show_onto(xs, "")

# Doubles a score's points, the pure transform passed to map-sorted at the Score instance.
# local
def double_pts(s: Score) -> Score:
    return make_score(score_tag(s), (2 * score_pts(s)))

# Integer sample carrying duplicates and negatives, declared so its element type is inferable.
# local
def nums() -> list[int]:
    return [42, -7, 13, 0, 13, 99, -7]

# String sample carrying a duplicate and a shared prefix, to exercise lexicographic byte order.
# local
def fruits() -> list[str]:
    return ["pear", "fig", "apple", "fig", "quince"]

# Score roster whose ties on points are broken by tag, exercising both impls of the struct type.
# local
def roster() -> list[Score]:
    return [make_score("mu", 30), make_score("alpha", 12), make_score("zeta", 30), make_score("beta", 7)]

# Structural record with an optional :note key, checked statically on map literals and updates.
type ScoreRec = Annotated[dict[_AlSym, Any], "record \":note\"?: str, :pts i64, :tag str"]

# Multi-parameter conversion trait resolved at compile time from argument and expected types.
# Alien trait Convert: statically monomorphized, zero runtime dispatch.
class Convert(Protocol[A, B]):
    def convert(self, x: A) -> B: ...

def convert_i64_str_convert(x: int) -> str:
    return al_str(x)

# Alien impl (Convert i64 str)
class Convert_i64_str(Convert[int, str]):
    convert = staticmethod(convert_i64_str_convert)

def convert_score_str_convert(x: Score) -> str:
    return (score_tag(x) + "=" + al_str(score_pts(x)))

# Alien impl (Convert score str)
class Convert_score_str(Convert[Score, str]):
    convert = staticmethod(convert_score_str_convert)

# Renders a ScoreRec structural record, including its optional :note when present.
# local
def format_rec(x: ScoreRec) -> str:
    note = al_map_get_or(x, sym(":note"), "")
    if al_equal(note, ""):
        return (x.get(sym(":tag")) + ":" + al_str(x.get(sym(":pts"))))
    else:
        return (x.get(sym(":tag")) + ":" + al_str(x.get(sym(":pts"))) + "[" + note + "]")

# Sequence trait with an associated element type Elem, avoiding extra type parameters on callers.
# Alien trait Seq: statically monomorphized, zero runtime dispatch.
class Seq(Protocol[C, Elem]):
    def seq_head(self, xs: C) -> Elem | None: ...
    def seq_len(self, xs: C) -> int: ...

def seq_list_seq_head[A](xs: list[A]) -> A | None:
    if (xs is None):
        return None
    else:
        return head(xs)

def seq_list_seq_len[A](xs: list[A]) -> int:
    return al_len(xs)

# Alien impl (Seq (list a))
class Seq_list[A]:
    seq_head = staticmethod(seq_list_seq_head)
    seq_len = staticmethod(seq_list_seq_len)

def seq_str_seq_head(xs: str) -> int | None:
    if al_num_eq(al_len(xs), 0):
        return None
    else:
        return al_at(xs, 0)

def seq_str_seq_len(xs: str) -> int:
    return al_len(xs)

# Alien impl (Seq str)
class Seq_str(Seq[str, int]):
    seq_head = staticmethod(seq_str_seq_head)
    seq_len = staticmethod(seq_str_seq_len)

# Returns the leading element of any Seq container, falling back to default d when empty.
def first_or[C, ElemC](__xar_w0: Seq[C, ElemC], xs: C, d: ElemC) -> ElemC:
    h = __xar_w0.seq_head(xs)
    if (h is None):
        return d
    else:
        return h

# Row-polymorphic updater that replaces :tag while preserving every other key of the caller's record.
def with_tag(rec: Annotated[dict[Any, Any], "record :tag str open"], tag: str) -> Annotated[dict[Any, Any], "record :tag str open"]:
    return map_put(rec, sym(":tag"), tag)

# Key-value source whose lookups perform effect !e: each impl binds !e, to !pure for an in-memory map or
# to a capability for an effectful source (the !fs-ro FileStore of examples/traits_fs_demo.aln).
# Alien trait Store: statically monomorphized, zero runtime dispatch.
# Effects: !e
class Store[S](Protocol):
    def store_get(self, x: S, k: str) -> str | None: ...

# Pure in-memory store.
@dataclass(frozen=True)
class MemStore:
    m: dict[str, str]

# Overlay store: a pure top map consulted before a base store of any type and any effects.
@dataclass(frozen=True)
class Layered(Generic[S]):
    top: dict[str, str]
    base: S

def store_memstore_store_get(x: MemStore, k: str) -> str | None:
    return memstore_m(x).get(k)

# Alien impl (Store memstore)
class Store_memstore:
    store_get = staticmethod(store_memstore_store_get)

def store_layered_s_store_get[S: Store](x: Layered[S], k: str) -> str | None:
    h = layered_top(x).get(k)
    if al_truthy(h):
        return h
    else:
        return store_get(layered_base(x), k)

# Alien impl (Store layered-s) requires S: Store
class Store_layered_s[S: Store]:
    store_get = staticmethod(store_layered_s_store_get)

# Alien resolves this trait method statically; this view forwards to the impls.
def store_get(x, k):
    if isinstance(x, MemStore):
        return store_memstore_store_get(x, k)
    return store_layered_s_store_get(x, k)

# Effect-polymorphic lookup with a default: each specialization takes its store's effects, so the pure
# instances below run under --caps none and an effectful store requires its capability at the caller.
# !caps: !e
def fetch_or[A: Store](st: A, k: str, d: str) -> str:
    v = store_get(st, k)
    if al_truthy(v):
        return v
    else:
        return d

# Joins a heterogeneous list of (dyn Show) trait objects, each dispatched through its own pack's vtable.
# local
def show_dyns(xs: list[Show], acc: str) -> str:
    if (xs is None):
        return acc
    else:
        return show_dyns(tail(xs), (lambda s: (s if al_equal(acc, "") else (acc + "," + s)))(show(head(xs))))

# First store in a (dyn Store) chain holding k, or d; one loop serves packs of different concrete types.
# local
def dyn_fetch(xs: list[Store], k: str, d: str) -> str:
    if (xs is None):
        return d
    else:
        v = store_get(head(xs), k)
        if al_truthy(v):
            return v
        else:
            return dyn_fetch(tail(xs), k, d)

# The Wave-T18B rows: effect-polymorphic lookups on a pure and a layered store, then the same Show and
# Store traits used as runtime trait objects over heterogeneous element types.
# local
def t18b_rows() -> list[str]:
    mem: MemStore = make_memstore({"lang": "alien", "ed": "mem"})
    layered: Layered[MemStore] = make_layered({"ed": "top"}, mem)
    shows: list[Show] = [42, "fig", make_score("mu", 30)]
    chain: list[Store] = [layered, mem]
    return [
        ("fetch=" + fetch_or(mem, "lang", "?") + "/" + fetch_or(layered, "ed", "?") + "/" + fetch_or(layered, "zz", "-")),
        ("dyn=" + show_dyns(shows, "")),
        ("chain=" + dyn_fetch(chain, "ed", "-") + "/" + dyn_fetch(chain, "lang", "-") + "/" + dyn_fetch(chain, "zz", "-"))
    ]

# One generic sort, one generic clamp, an effect-polymorphic map, and the Wave-T15 and Wave-T18B demos.
def main() -> list[str]:
    clamped_i64: list[int] = [clamp(42, 0, 10), clamp(-7, 0, 10), clamp(5, 0, 10)]
    clamped_str: list[str] = [clamp("pear", "fig", "kiwi"), clamp("ant", "fig", "kiwi")]
    clamped_score: list[Score] = [clamp(make_score("mu", 30), make_score("beta", 7), make_score("alpha", 12))]
    rec0: ScoreRec = {sym(":tag"): "omega", sym(":pts"): 42}
    rec1: ScoreRec = with_tag(map_put(rec0, sym(":note"), "top"), "prime")
    conv_n: str = Convert_i64_str.convert(42)
    conv_s: str = Convert_score_str.convert(make_score("omega", 42))
    lead: Score = first_or(Seq_list, merge_sort(roster()), make_score("none", 0))
    lead_byte = first_or(Seq_str, "Alien", 0)
    return append(
        [
            render(merge_sort(nums())),
            render(merge_sort(fruits())),
            render(merge_sort(roster())),
            render(clamped_i64),
            render(clamped_str),
            render(clamped_score),
            render(map_sorted(double_pts, roster())),
            (conv_n + "/" + conv_s),
            format_rec(rec1),
            (show(lead) + "/" + al_str(Seq_list.seq_len(roster()))),
            ("b0=" + al_str(lead_byte) + "/len=" + al_str(Seq_str.seq_len("Alien")))
        ],
        t18b_rows()
    )

