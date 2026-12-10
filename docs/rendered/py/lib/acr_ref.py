# [Alien pure view (python) | 2 fns, 0 structs | 2 effectful]
from __future__ import annotations

# Process-local request references for code that uses the ACR actor runtime.
# module acr_ref

# export: acr-make-ref

# ACR rewrites this effectful stub. Stock builds return nil without needing a new builtin.
# local
# !caps: !actors
def acr_ref____acr_rt_make_ref() -> int | None:
    self()
    return None

# Allocate a positive reference unique to this process, or nil on the stock runtime.
# !caps: !actors
def acr_ref__acr_make_ref() -> int | None:
    return acr_ref____acr_rt_make_ref()

