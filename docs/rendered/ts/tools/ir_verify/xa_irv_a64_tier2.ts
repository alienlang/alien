// [Alien pure view (ts) | 1 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.

/**
 * Check one verified AArch64 MIR entry `fent` (instruction vector `imap`, liveness CFG `cfg` or nil) against the Tier-2
 * argument rules, given the dump's AIR-L module `lmod`: (values ok msg). The stub accepts every entry.
 */
export function xavA64Tier2Check(fent: readonly unknown[], imap: unknown, cfg: unknown, lmod: unknown): [boolean, string] {
  return [true, "OK"];
}

