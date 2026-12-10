# [Alien pure view (python) | 1 fns, 0 structs | 1 effectful]
# effects: sys-exec=1, io=1
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# module result_io

import result

# export: try-result, try-read-file, try-mmap-file, try-write-file, try-sys-exec

# Captures runtime errors from a 0-argument thunk into Result, propagating the thunk's effects without !dyn.
# !caps: (!try !e)
def result_io__try_result[A](thunk: Callable[[], A]) -> Result[A, str]:
    return from_try(xa_try((lambda : thunk())))

# Reads a file into Ok string content or Err message without aborting on I/O failure (caller needs !fs-ro !try);
# the typed bindings keep the old function's `(str) -> (Result str str)` static checks.
# macro
def result_io__try_read_file(path):
    return [sym("let"), [[[sym("rio-path#"), sym("str")], path]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("str"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), None, sym("->"), sym("str"), [sym("read-file"), sym("rio-path#")]]]]]], sym("rio-res#")]]

# Reads a GC-managed mmap-file snapshot into Ok string content or Err message on failure (caller needs !fs-ro !try).
# macro
def result_io__try_mmap_file(path):
    return [sym("let"), [[[sym("rio-path#"), sym("str")], path]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("str"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), None, sym("->"), sym("str"), [sym("mmap-file"), sym("rio-path#")]]]]]], sym("rio-res#")]]

# Writes string data to a file, returning Ok t on success or Err message on I/O failure (caller needs !fs-rw !try).
# macro
def result_io__try_write_file(path, data):
    return [sym("let"), [[[sym("rio-path#"), sym("str")], path], [[sym("rio-data#"), sym("str")], data]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("bool"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), None, sym("->"), sym("bool"), [sym("write-file"), sym("rio-path#"), sym("rio-data#")]]]]]], sym("rio-res#")]]

# Executes an external command and wraps its (exit-code stdout stderr) in Ok, even for a nonzero
# exit status (including 127 on failed execve). Returns Err only when sys-exec raises (!exec !try).
# macro
def result_io__try_sys_exec(argv, stdin_str):
    return [sym("let"), [[[sym("rio-argv#"), [sym("list"), sym("str")]], argv], [[sym("rio-stdin#"), sym("str")], stdin_str]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("list"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), None, sym("->"), sym("list"), [sym("sys-exec"), sym("rio-argv#"), sym("rio-stdin#")]]]]]], sym("rio-res#")]]

