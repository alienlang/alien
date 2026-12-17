# [Alien pure view (python) | 6 fns, 2 structs | 4 effectful]
from __future__ import annotations
from dataclasses import dataclass
from typing import Protocol
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Key-value source whose lookups perform effect !e, bound by each impl.
# Alien trait Store: statically monomorphized, zero runtime dispatch.
# Effects: !e
class Store[S](Protocol):
    def store_get(self, x: S, k: str) -> str | None: ...

# Pure in-memory store.
@dataclass(frozen=True)
class MemStore:
    m: dict[str, str]

# Read-only directory store: key k names the file dir/k.
@dataclass(frozen=True)
class FileStore:
    dir: str

def store_memstore_store_get(x: MemStore, k: str) -> str | None:
    return memstore_m(x).get(k)

# Alien impl (Store memstore)
class Store_memstore:
    store_get = staticmethod(store_memstore_store_get)

# Drops one trailing newline, so a one-line file reads as its bare value.
# local
def chomp(s: str) -> str:
    if ((al_len(s) > 0) and al_num_eq(al_at(s, al_wrap((al_len(s) - 1))), 10)):
        return al_sub(s, 0, al_wrap((al_len(s) - 1)))
    else:
        return s

# !caps: !fs-ro
def store_filestore_store_get(x: FileStore, k: str) -> str | None:
    path = (filestore_dir(x) + "/" + k)
    if al_truthy(sys_stat(path)):
        return chomp(read_file(path))
    else:
        return None

# Alien impl (Store filestore)
class Store_filestore:
    store_get = staticmethod(store_filestore_store_get)

# Alien resolves this trait method statically; this view forwards to the impls.
def store_get(x, k):
    if isinstance(x, MemStore):
        return store_memstore_store_get(x, k)
    return store_filestore_store_get(x, k)

# Effect-polymorphic lookup with a default: pure for MemStore, !fs-ro for FileStore.
# !caps: !e
def fetch_or[A: Store](st: A, k: str, d: str) -> str:
    v = store_get(st, k)
    if al_truthy(v):
        return v
    else:
        return d

# First store in a (dyn (Store !fs-ro)) chain holding k, or d; each call is charged !fs-ro.
# local
# !caps: !fs-ro
def dyn_fetch(xs: list[Store], k: str, d: str) -> str:
    if (xs is None):
        return d
    else:
        v = store_get(head(xs), k)
        if al_truthy(v):
            return v
        else:
            return dyn_fetch(tail(xs), k, d)

# Pure and !fs-ro lookups, then one heterogeneous trait-object chain over both instances.
# !caps: !fs-ro
def main() -> list[str]:
    mem: MemStore = make_memstore({"ostype": "mem-first", "lang": "alien"})
    disk: FileStore = make_filestore("/proc/sys/kernel")
    chain: list[Store] = [disk, mem]
    return [
        ("mem=" + fetch_or(mem, "lang", "?")),
        ("disk=" + fetch_or(disk, "ostype", "?") + "/" + fetch_or(disk, "no-such-key", "-")),
        ("chain=" + dyn_fetch(chain, "ostype", "-") + "/" + dyn_fetch(chain, "lang", "-") + "/" + dyn_fetch(chain, "zz", "-"))
    ]

