// [Alien pure view (ts) | 6 fns, 0 structs | 5 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}

import * as q from "./acr_quic";

import * as qc from "./acr_quic_crypto";

import * as cs from "./crypto_secret";

export namespace acr_quic_pqc {
  // export: quic-mldsa-server-config, quic-new-mldsa-server-config, quic-secret-vault, quic-ku-vault-next!, quic-vault-packet-keys, quic-vault-scrub-all!

  /**
   * Server QuicConfig for a FIPS 204 ML-DSA-level (44, 65, 87) identity from the 32-byte seed xi, with the
   * quic-server-config defaults (30 s idle, 1 MiB / 256 KiB windows, 100 streams); nil for a bad level or seed.
   * Its quicconfig-pub is the ML-DSA public key clients pin.
   */
  export function quicMldsaServerConfig(level: bigint, xi: string, alpn: string): q.Quicconfig | null {
    const c = ((al_len(xi) === 32n) ? qc.quicMldsaCert(level, xi) : null);
    if ((c === null)) {
      return null;
    } else {
      return q.makeQuicconfig(
        qc.quicMldsaIdBlob(level, xi, head(c)),
        tail(c),
        alpn,
        0n,
        30000n,
        1048576n,
        262144n,
        100n
      );
    }
  }

  /** quic-mldsa-server-config with a fresh seed from the OS CSPRNG. */
  /** @caps !fs-ro */
  export function quicNewMldsaServerConfig(level: bigint, alpn: string): q.Quicconfig | null {
    return quicMldsaServerConfig(level, cs.csprngBytes(32n), alpn);
  }

  /**
   * Best-effort mlock'ed SecretBuf holding a copy of a 32-byte (SHA-256) or 48-byte (SHA-384) 1-RTT traffic secret;
   * the caller's str is not wiped.
   */
  /** @caps (!ffi !fs-ro) */
  export function quicSecretVault(secret: string): cs.Secretbuf {
    if (al_truthy(qc.quicSecretLenOk(secret))) {
      return cs.secretLockBang(cs.secretFromBytes(secret));
    } else {
      throw new Error("acr_quic_pqc: 1-RTT traffic secret must be 32 or 48 bytes");
    }
  }

  /**
   * RFC 9001 Section 6.1 key update of a vaulted secret: the next-phase secret (same length and hash) in a new
   * vault, after the previous phase is wiped, audited and unmapped; only the returned handle stays valid.
   */
  /** @caps (!ffi !fs-ro) */
  export function quicKuVaultNextBang(v: cs.Secretbuf): cs.Secretbuf {
    const nx = quicSecretVault(cs.secretWithBytes(
      v,
      ((b: string) => {
        return qc.quicKuSecret(b);
      })
    ));
    const _f = cs.secretFreeBang(v);
    return nx;
  }

  /** RFC 9001 Section 5.1 packet protection material (key iv hp) of a vaulted secret for cipher. */
  /** @caps !ffi */
  export function quicVaultPacketKeys(cipher: bigint, v: cs.Secretbuf): readonly string[] {
    return cs.secretWithBytes(
      v,
      ((b: string) => {
        return qc.quicPacketKeys(cipher, b);
      })
    );
  }

  /** Connection teardown: wipe, audit and unmap every vaulted secret; returns t. */
  /** @caps !ffi */
  export function quicVaultScrubAllBang(vs: readonly cs.Secretbuf[]): boolean {
    return cs.secretFreeAllBang(vs);
  }

}

