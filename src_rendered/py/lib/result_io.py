# [Alien pure view (python) | 4 fns, 0 structs | 4 effectful]
# effects: sys-exec=1, io=1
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

# Reads a file into Ok string content or Err message without aborting on I/O failure.
# !caps: (!fs-ro !try)
def result_io__try_read_file(path: str) -> Result[str, str]:
    return from_try(xa_try((lambda : read_file(path))))

# Memory-maps a file read-only into Ok string content or Err message on failure.
# !caps: (!fs-ro !try)
def result_io__try_mmap_file(path: str) -> Result[str, str]:
    return from_try(xa_try((lambda : mmap_file(path))))

# Writes string data to a file, returning Ok t on success or Err message on I/O failure.
# !caps: (!fs-rw !try)
def result_io__try_write_file(path: str, data: str) -> Result[bool, str]:
    return from_try(xa_try((lambda : write_file(path, data))))

# Executes an external command, returning Ok (exit-code stdout stderr) or Err on spawn/arg failure.
# !caps: (!exec !try)
def result_io__try_sys_exec(argv: list[str], stdin_str: str) -> Result[list[Any], str]:
    return from_try(xa_try((lambda : sys_exec(argv, stdin_str))))

