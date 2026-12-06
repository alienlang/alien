// [Alien pure view (js) | 6 fns, 0 structs | 6 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}

// module acr_tls_vault

// import acr_tls

// import exp.crypto_secret as cs

// export: acr-tls-ticket-vault-new, acr-tls-ticket-vault-from, acr-tls-server-cfg-vault, acr-tls-ticket-vault-take, acr-tls-ticket-vault-opts, acr-tls-scrub-ticket!

/** Fresh 32-byte server ticket encryption key drawn from the OS CSPRNG into a SecretBuf. */
/** @caps (!ffi !fs-ro) @returns {cs.Secretbuf} */
function acr_tls_vault__acrTlsTicketVaultNew() {
  return cs.secretRandom(32n);
}

/** SecretBuf holding a copy of a caller-supplied ticket key or passphrase (the caller's str is not wiped). */
/** @param {string} raw @caps (!ffi !fs-ro) @returns {cs.Secretbuf} */
function acr_tls_vault__acrTlsTicketVaultFrom(raw) {
  if ((al_len(raw) === 0n)) {
    throw new Error("acr_tls_vault: ticket key must be nonempty");
  } else {
    return cs.secretFromBytes(raw);
  }
}

/** acr-tls-server-cfg-opts with 'ticket-key taken from the vault (session tickets enabled under that key). */
/** @param {string} certDer @param {string} key @param {ReadonlyMap<string, string>} opts @param {cs.Secretbuf} vault @caps (!io !fs-ro !ffi) @returns {(Tlsservercfg | null)} */
function acr_tls_vault__acrTlsServerCfgVault(certDer, key, opts, vault) {
  return acrTlsServerCfgOpts(certDer, key, mapPut(opts, sym("ticket-key"), cs.secretToBytes(vault)));
}

/** Move the connection's latest serialized resumption ticket into a SecretBuf; nil when none was received. */
/** @param {Tlsconnection} conn @caps (!ffi !fs-ro) @returns {(cs.Secretbuf | null)} */
function acr_tls_vault__acrTlsTicketVaultTake(conn) {
  const t0 = acrTlsTakeTicket(conn);
  if ((al_len(t0) === 0n)) {
    return null;
  } else {
    return cs.secretFromBytes(t0);
  }
}

/** Client connect options with 'session-ticket set from a vaulted ticket (for acr-tls-connect-opts). */
/** @param {ReadonlyMap<string, string>} opts @param {cs.Secretbuf} vault @caps !ffi @returns {ReadonlyMap<string, string>} */
function acr_tls_vault__acrTlsTicketVaultOpts(opts, vault) {
  return mapPut(opts, sym("session-ticket"), cs.secretToBytes(vault));
}

/** Wipe (DSE-immune ffi-zeroize!), audit and unmap a vaulted ticket key or ticket; returns t. */
/** @param {cs.Secretbuf} vault @caps !ffi @returns {boolean} */
function acr_tls_vault__acrTlsScrubTicketBang(vault) {
  return cs.secretFreeBang(vault);
}

