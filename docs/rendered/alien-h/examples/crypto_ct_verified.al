//! examples/crypto_ct_verified.aln -- Application crypto whose constant-time behavior the compiler checks
//!
//! An API server verifies request MACs and picks between a primary and a fallback key. Both run on secrets, so a
//! timing leak would hand an attacker the key one byte at a time. `alien-ir-verify --ct-check` taints the secret
//! parameters and proves that no secret reaches a branch, memory index, division, variable shift or allocation
//! length, on target-independent AIR-L (Level A) and on the final post-RA x86-64 or AArch64 machine IR (Level B).
//!
//! Run (pure, no capabilities):
//!   build/alien --strict-types --caps none --file examples/crypto_ct_verified.aln --run main
//! Verify every `;; ct-check:` annotated def below (one CI line per target; nonzero exit on any violation):
//!   build/alien-ir-verify --file examples/crypto_ct_verified.aln --ct-check-all
//!   build/alien-ir-verify --arch aarch64 --file examples/crypto_ct_verified.aln --ct-check-all
//! Watch the verifier catch the early-exit leak at both levels (exit 1, "class: secret branch" plus a fix hint):
//!   build/alien-ir-verify --file examples/crypto_ct_verified.aln --ct-check insecure-early-exit-eq:0s,1s
//!
//! Spec syntax: `<fn>:<i,j,...>` lists the secret parameter positions; the suffix `s` marks a string with secret
//! bytes (public length) and `x` a secret fixnum. `;; ct-check: <i,j,...>` in a def's docblock is the same spec for
//! `--ct-check-all`; `;; ct-declassify` lets a helper's final verdict depend on secrets (the returned boolean).

/// Fold the XOR of every byte pair into diff, so the loop never exits early on a mismatch; the trip count
/// depends only on the public length.
/// ct-declassify
fn `bytes-ct-eq-loop`(a: str, b: str, i: i64, n: i64, diff: i64) -> bool {
  if `fx>=`(i, n) { `fx=`(diff, 0) } else {
    `bytes-ct-eq-loop`(a, b, `fx+`(i, 1), n, diff | byte(a, i) ^ byte(b, i))
  }
}

/// Constant-time byte-string equality: lengths are public, contents are compared without early exit.
/// ct-check: 0s,1s
pub fn `bytes-ct-eq`(a: str, b: str) -> bool { `fx=`(len(a), len(b)) && `bytes-ct-eq-loop`(a, b, 0, len(a), 0) }

/// Check a request tag against HMAC-SHA256(key, body) in constant time; key, body and tag may all be secret.
/// ct-check: 0s,1s,2s
pub fn `verify-api-hmac`(key: str, body: str, tag: str) -> bool { `bytes-ct-eq`(`hmac-sha256`(key, body), tag) }

/// Append b ^ (mask & (a ^ b)) for bytes i..n: every byte of both keys is read whatever the mask.
fn `select-loop`(mask: i64, a: str, b: str, i: i64, n: i64, sb: !strbuf) -> !strbuf {
  if `fx>=`(i, n) { sb } else {
    let_par { xb = byte(b, i) } {
      `select-loop`(mask, a, b, `fx+`(i, 1), n, `strbuf-push-byte!`(sb, xb ^ mask & (byte(a, i) ^ xb)))
    }
  }
}

/// Pick the primary key when use-primary is 1 and the fallback key when it is 0, with no secret branch or index:
/// the bit becomes an all-ones or all-zero mask. Both keys have the same public length.
/// ct-check: 0x,1s,2s
pub fn `select-fallback-key`(`use-primary`: i64, primary: str, fallback: str) -> str {
  let_par { n = len(fallback) } {
    if `fx=`(len(primary), n) {
      `strbuf-to-str`(`select-loop`(`fx-`(0, `use-primary` & 1), primary, fallback, 0, n, `strbuf-new`(n)))
    } else { error("select-fallback-key: key length mismatch") }
  }
}

/// INSECURE, kept as a counterexample. It returns the same answers as bytes-ct-eq but stops at the first differing
/// byte, so its running time tells an attacker how many leading tag bytes are right. alien-ir-verify --ct-check
/// insecure-early-exit-eq:0s,1s rejects it at Level A (br on the byte compare) and Level B (jcc / b.cond on secret
/// flags) on both targets. Do not annotate it with `ct-check:`.
pub fn `insecure-early-exit-eq`(a: str, b: str, i: i64, n: i64) -> bool {
  cond {
    `fx>=`(i, n) => t,
    !`fx=`(byte(a, i), byte(b, i)) => nil,
    t => `insecure-early-exit-eq`(a, b, `fx+`(i, 1), n),
  }
}

/// One "name=ok" line, or "name=FAIL" when a self-check does not hold.
fn check(name: str, ok: bool) -> str { cat(name, if ok { "=ok" } else { "=FAIL" }) }

/// Pure demo driver: RFC 4231 test case 2 MAC verification, a forged tag, key selection and the leaky compare.
pub fn main() -> str {
  let key = "Jefe";
  let body = "what do ya want for nothing?";
  let tag = `hmac-sha256`(key, body);
  let forged = cat(sub(tag, 0, 31), sub(tag, 0, 1));
  let k1 = "primary-key-0123456789abcdef0123";
  let k2 = "fallback-key-0123456789abcdef012";
  `string-join`(list(check("rfc4231-tc2", `fx=`(len(tag), 32) && `fx=`(`bytes-u32be-at`(tag, 0), 1541194054)), check("verify-good", `verify-api-hmac`(key, body, tag)), check("reject-forged", !`verify-api-hmac`(key, body, forged)), check("select-primary", `select-fallback-key`(1, k1, k2) == k1), check("select-fallback", `select-fallback-key`(0, k1, k2) == k2), check("leaky-same-answer", `insecure-early-exit-eq`(tag, forged, 0, 32) == `bytes-ct-eq`(tag, forged))), " ")
}
