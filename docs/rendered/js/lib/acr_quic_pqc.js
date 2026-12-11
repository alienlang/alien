// [Alien pure view (js) | 6 fns, 0 structs | 5 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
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

// module acr_quic_pqc

// import acr_quic as q

// import acr_quic_crypto as qc

// import crypto_secret as cs

// export: quic-mldsa-server-config, quic-new-mldsa-server-config, quic-secret-vault, quic-ku-vault-next!, quic-vault-packet-keys, quic-vault-scrub-all!

/**
 * Server QuicConfig for a FIPS 204 ML-DSA-level (44, 65, 87) identity from the 32-byte seed xi, with the
 * quic-server-config defaults (30 s idle, 1 MiB / 256 KiB windows, 100 streams); nil for a bad level or seed.
 * Its quicconfig-pub is the ML-DSA public key clients pin.
 */
/** @param {bigint} level @param {string} xi @param {string} alpn @returns {(q.Quicconfig | null)} */
function acr_quic_pqc__quicMldsaServerConfig(level, xi, alpn) {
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
/** @param {bigint} level @param {string} alpn @caps !fs-ro @returns {(q.Quicconfig | null)} */
function acr_quic_pqc__quicNewMldsaServerConfig(level, alpn) {
  return acr_quic_pqc__quicMldsaServerConfig(level, cs.csprngBytes(32n), alpn);
}

/**
 * Best-effort mlock'ed SecretBuf holding a copy of a 32-byte (SHA-256) or 48-byte (SHA-384) 1-RTT traffic secret;
 * the caller's str is not wiped.
 */
/** @param {string} secret @caps (!ffi !fs-ro) @returns {cs.Secretbuf} */
function acr_quic_pqc__quicSecretVault(secret) {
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
/** @param {cs.Secretbuf} v @caps (!ffi !fs-ro) @returns {cs.Secretbuf} */
function acr_quic_pqc__quicKuVaultNextBang(v) {
  const nx = acr_quic_pqc__quicSecretVault(cs.secretWithBytes(
    v,
    ((b) => {
      return qc.quicKuSecret(b);
    })
  ));
  const _f = cs.secretFreeBang(v);
  return nx;
}

/** RFC 9001 Section 5.1 packet protection material (key iv hp) of a vaulted secret for cipher. */
/** @param {bigint} cipher @param {cs.Secretbuf} v @caps !ffi @returns {readonly string[]} */
function acr_quic_pqc__quicVaultPacketKeys(cipher, v) {
  return cs.secretWithBytes(
    v,
    ((b) => {
      return qc.quicPacketKeys(cipher, b);
    })
  );
}

/** Connection teardown: wipe, audit and unmap every vaulted secret; returns t. */
/** @param {readonly cs.Secretbuf[]} vs @caps !ffi @returns {boolean} */
function acr_quic_pqc__quicVaultScrubAllBang(vs) {
  return cs.secretFreeAllBang(vs);
}

