# [Alien pure view (python) | 1 fns, 0 structs | 0 effectful]
from __future__ import annotations

# Check one verified AArch64 MIR entry `fent` (instruction vector `imap`, liveness CFG `cfg` or nil) against the cold
# safepoint rules, given the dump's AIR-L module `lmod`: (values ok msg). The stub accepts every entry.
def xav_a64_csp_check(fent: list[Any], imap, cfg, lmod) -> tuple[bool, str]:
    return (True, "OK")

