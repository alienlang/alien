// [Alien pure view (rust) | 1 fns, 0 structs | 0 effectful]

/// Check one verified AArch64 MIR entry `fent` (instruction vector `imap`, liveness CFG `cfg` or nil) against the cold
/// safepoint rules, given the dump's AIR-L module `lmod`: (values ok msg). The stub accepts every entry.
pub fn xav_a64_csp_check(fent: Vec<Val>, imap: Val, cfg: Val, lmod: Val) -> (bool, String) {
    (true, "OK")
}

