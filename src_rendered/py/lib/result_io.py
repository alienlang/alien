# [Alien pure view (python) | 0 fns, 0 structs | 0 effectful]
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

# Captures runtime errors from a thunk into Result; expanded directly over xa-try so inline
# effectful lambdas check against caller caps without creating escaping effectful closures.
# macro
def result_io__try_result(thunk):
    return [sym("from-try"), [sym("xa-try"), thunk]]

# Reads a file into Ok string content or Err message without aborting on I/O failure (caller needs !fs-ro !try);
# the typed bindings keep the old function's `(str) -> (Result str str)` static checks.
# macro
def result_io__try_read_file(path):
    return [sym("let"), [[[sym("rio-path#"), sym("str")], path]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("str"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), None, [sym("read-file"), sym("rio-path#")]]]]]], sym("rio-res#")]]

# Memory-maps a file read-only into Ok string content or Err message on failure (caller needs !fs-ro !try).
# macro
def result_io__try_mmap_file(path):
    return [sym("let"), [[[sym("rio-path#"), sym("str")], path]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("str"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), None, [sym("mmap-file"), sym("rio-path#")]]]]]], sym("rio-res#")]]

# Writes string data to a file, returning Ok t on success or Err message on I/O failure (caller needs !fs-rw !try).
# macro
def result_io__try_write_file(path, data):
    return [sym("let"), [[[sym("rio-path#"), sym("str")], path], [[sym("rio-data#"), sym("str")], data]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("bool"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), None, [sym("write-file"), sym("rio-path#"), sym("rio-data#")]]]]]], sym("rio-res#")]]

# Executes an external command, returning Ok (exit-code stdout stderr) or Err on spawn/arg failure
# (caller needs !exec !try).
# macro
def result_io__try_sys_exec(argv, stdin_str):
    return [sym("let"), [[[sym("rio-argv#"), [sym("list"), sym("str")]], argv], [[sym("rio-stdin#"), sym("str")], stdin_str]], [sym("let"), [[[sym("rio-res#"), [sym("result"), sym("list"), sym("str")]], [sym("from-try"), [sym("xa-try"), [sym("lambda"), None, [sym("sys-exec"), sym("rio-argv#"), sym("rio-stdin#")]]]]]], sym("rio-res#")]]

