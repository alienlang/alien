// [Alien pure view (js) | 11 fns, 0 structs | 11 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}

// module acr_tls_vault

// import acr_tls

// import crypto_secret as cs

// export: acr-tls-ticket-vault-new, acr-tls-ticket-vault-from, acr-tls-server-cfg-vault, acr-tls-ticket-vault-take, acr-tls-ticket-vault-opts, acr-tls-scrub-ticket!, acr-tls-ephemeral-vault-new, acr-tls-connect-vault, acr-tls-secrets-vault, acr-tls-scrub-conn!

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

/** Fresh single-use 32-byte ephemeral handshake seed from the OS CSPRNG in a best-effort mlock'ed SecretBuf. */
/** @caps (!ffi !fs-ro) @returns {cs.Secretbuf} */
function acr_tls_vault__acrTlsEphemeralVaultNew() {
  return cs.secretLockBang(cs.secretRandom(32n));
}

/**
 * acr-tls-connect-opts with the ephemeral X25519 / ML-KEM-768 shares and hello random derived from the vaulted
 * 32-byte seed; the vault is retired (wiped, still mapped, rejected by live accessors) before the connect.
 */
/** @param {string} host @param {bigint} port @param {string} sni @param {ReadonlyMap<string, string>} opts @param {cs.Secretbuf} vault @caps (!io !fs-ro !ffi) @returns {(Tlsconnection | null)} */
function acr_tls_vault__acrTlsConnectVault(host, port, sni, opts, vault) {
  const seed = cs.secretToBytes(vault);
  if ((!(al_len(seed) === 32n))) {
    throw new Error("acr_tls_vault: ephemeral seed vault must hold 32 bytes");
  } else {
    const _r = cs.secretRetireBang(vault);
    return acrTlsConnectOpts(host, port, sni, mapPut(opts, sym("ephemeral-seed"), seed));
  }
}

/**
 * SecretBuf with the connection's client and server application traffic secrets and resumption secret
 * (c-secret || s-secret || res-secret, each Hash.length bytes) for key exporters; the handle is unchanged.
 */
/** @param {Tlsconnection} conn @caps (!ffi !fs-ro) @returns {cs.Secretbuf} */
function acr_tls_vault__acrTlsSecretsVault(conn) {
  return cs.secretLockBang(cs.secretFromBytes(acrTlsSessionSecrets(conn)));
}

/** Wipe, audit and unmap every vault in vs (live or retired), each exactly once. */
// local
/** @param {readonly cs.Secretbuf[]} vs @caps !ffi @returns {boolean} */
function acr_tls_vault__scrubVaults(vs) {
  if ((vs === null)) {
    return true;
  } else if (al_truthy(cs.secretRetiredP(head(vs)))) {
    const _u = cs.secretUnmapBang(head(vs));
    return acr_tls_vault__scrubVaults(tail(vs));
  } else {
    const _f = cs.secretFreeBang(head(vs));
    return acr_tls_vault__scrubVaults(tail(vs));
  }
}

/**
 * Handshake completion or close: scrub every vault in vs (ephemeral seeds, exported secrets, tickets), then
 * return the acr-tls-scrub copy of conn for the caller to rebind.
 */
/** @param {Tlsconnection} conn @param {readonly cs.Secretbuf[]} vs @caps !ffi @returns {Tlsconnection} */
function acr_tls_vault__acrTlsScrubConnBang(conn, vs) {
  const _v = acr_tls_vault__scrubVaults(vs);
  return acrTlsScrub(conn);
}

