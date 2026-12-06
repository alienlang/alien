// [Alien pure view (ts) | 6 fns, 0 structs | 6 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}

import * as acr_tls from "./acr_tls";

import * as cs from "./exp/crypto_secret";

export namespace acr_tls_vault {
  // export: acr-tls-ticket-vault-new, acr-tls-ticket-vault-from, acr-tls-server-cfg-vault, acr-tls-ticket-vault-take, acr-tls-ticket-vault-opts, acr-tls-scrub-ticket!

  /** Fresh 32-byte server ticket encryption key drawn from the OS CSPRNG into a SecretBuf. */
  /** @caps (!ffi !fs-ro) */
  export function acrTlsTicketVaultNew(): cs.Secretbuf {
    return cs.secretRandom(32n);
  }

  /** SecretBuf holding a copy of a caller-supplied ticket key or passphrase (the caller's str is not wiped). */
  /** @caps (!ffi !fs-ro) */
  export function acrTlsTicketVaultFrom(raw: string): cs.Secretbuf {
    if ((al_len(raw) === 0n)) {
      throw new Error("acr_tls_vault: ticket key must be nonempty");
    } else {
      return cs.secretFromBytes(raw);
    }
  }

  /** acr-tls-server-cfg-opts with 'ticket-key taken from the vault (session tickets enabled under that key). */
  /** @caps (!io !fs-ro !ffi) */
  export function acrTlsServerCfgVault(certDer: string, key: string, opts: ReadonlyMap<string, string>, vault: cs.Secretbuf): Tlsservercfg | null {
    return acrTlsServerCfgOpts(certDer, key, mapPut(opts, sym("ticket-key"), cs.secretToBytes(vault)));
  }

  /** Move the connection's latest serialized resumption ticket into a SecretBuf; nil when none was received. */
  /** @caps (!ffi !fs-ro) */
  export function acrTlsTicketVaultTake(conn: Tlsconnection): cs.Secretbuf | null {
    const t0 = acrTlsTakeTicket(conn);
    if ((al_len(t0) === 0n)) {
      return null;
    } else {
      return cs.secretFromBytes(t0);
    }
  }

  /** Client connect options with 'session-ticket set from a vaulted ticket (for acr-tls-connect-opts). */
  /** @caps !ffi */
  export function acrTlsTicketVaultOpts(opts: ReadonlyMap<string, string>, vault: cs.Secretbuf): ReadonlyMap<string, string> {
    return mapPut(opts, sym("session-ticket"), cs.secretToBytes(vault));
  }

  /** Wipe (DSE-immune ffi-zeroize!), audit and unmap a vaulted ticket key or ticket; returns t. */
  /** @caps !ffi */
  export function acrTlsScrubTicketBang(vault: cs.Secretbuf): boolean {
    return cs.secretFreeBang(vault);
  }

}

