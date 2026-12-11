// [Alien pure view (js) | 42 fns, 4 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_tls_asn1

// export: hostname-ip-literal, x509-endpoint-match, x509-hostname-match, pem-parse-certs, pem-load-system-ca, pem-parse-ec-key, x509-self-check, x509publickey, make-x509publickey, x509publickey-kind, x509publickey-key, x509publickey-exponent, x509certificate, x509certificate-tbs, x509certificate-sig-alg, x509certificate-signature, x509certificate-common-name, x509certificate-san-dns-names, x509certificate-san-ip-names, x509certificate-san-present, x509certificate-public-key, tls-extract-cert-ed25519-pub, x509-cert-pubkey, decimal-at, x509-now-seconds, x509-time-valid, x509pathres, make-x509pathres, x509pathres-ok, x509pathres-budget, x509-max-sig-checks, x509-issuer-eligible, x509-eku-permits, x509-without, x509-leaf-usage-ok, x509-parse-list, x509-parse-roots, x509-load-ca-argument, tls-extract-leaf-cert, tls-extract-cert-chain, x509extensions

// import acr_net

// import acr_tls_crypto

// import result as r

// import pem as pem

// import x509 as x509

// import x509_crypto as xcrypto

// import x509_ext as xext

// import x509_pqc as pqc

/** Parse an IPv4 or IPv6 literal (allowing RFC 3986 brackets around IPv6) into 4 or 16 raw bytes, or nil. */
// local
/** @param {string} s @returns {(string | null)} */
function acr_tls_asn1__parseIpLiteral(s) {
  const n = al_len(s);
  if (((n >= 2n) && (al_at(s, 0n) === 91n) && (al_at(s, al_wrap((n - 1n))) === 93n))) {
    const __xar_m = xext.x509ParseIpBytes(al_sub(s, 1n, al_wrap((n - 1n))));
    if (false) {
      if ((al_len(raw) === 16n)) {
        return raw;
      } else {
        return null;
      }
    }
    if (false) {
      return null;
    }
    return null;
  } else {
    const __xar_m = xext.x509ParseIpBytes(s);
    if (false) {
      return raw;
    }
    if (false) {
      return null;
    }
    return null;
  }
}

/** Return true when s is an IPv4 or IPv6 literal (including bracketed IPv6). */
/** @param {string} s @returns {boolean} */
function acr_tls_asn1__hostnameIpLiteral(s) {
  return al_bool((!(acr_tls_asn1__parseIpLiteral(s) === null)));
}

/** Match one RFC 6125 IP identity by canonical 4- or 16-byte equality. */
// local
/** @param {string} host @param {string} pattern @returns {boolean} */
function acr_tls_asn1__hostnameIpPatternMatch(host, pattern) {
  const hb = acr_tls_asn1__parseIpLiteral(host);
  const pb = acr_tls_asn1__parseIpLiteral(pattern);
  return (al_bool((!(hb === null))) && (al_bool((!(pb === null))) && al_equal(hb, pb)));
}

/** Match a DNS host against any presented dNSName SAN identity via x509_ext. */
// local
/** @param {string} host @param {readonly string[]} names @returns {boolean} */
function acr_tls_asn1__hostnameDnsAnyMatch(host, names) {
  return (
    (!(names === null))
      ? al_or(
        xext.x509MatchHostname(head(names), host),
        () => acr_tls_asn1__hostnameDnsAnyMatch(host, tail(names))
      )
      : null
  );
}

/** Match an IP literal against any presented iPAddress SAN identity. */
// local
/** @param {string} host @param {readonly string[]} names @returns {boolean} */
function acr_tls_asn1__hostnameIpAnyMatch(host, names) {
  return (
    (!(names === null))
      ? al_or(
        acr_tls_asn1__hostnameIpPatternMatch(host, head(names)),
        () => acr_tls_asn1__hostnameIpAnyMatch(host, tail(names))
      )
      : null
  );
}

/** Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4. */
/** @param {string} host @param {readonly string[]} sanDns @param {readonly string[]} sanIps @param {string} commonName @param {boolean} sanPresent @returns {boolean} */
function acr_tls_asn1__x509EndpointMatch(host, sanDns, sanIps, commonName, sanPresent) {
  if (al_truthy(acr_tls_asn1__hostnameIpLiteral(host))) {
    return acr_tls_asn1__hostnameIpAnyMatch(host, sanIps);
  } else if (al_truthy(sanPresent)) {
    return acr_tls_asn1__hostnameDnsAnyMatch(host, sanDns);
  } else {
    return xext.x509MatchHostname(commonName, host);
  }
}

/** Match a host against SAN identities, falling back to CN only when SAN is absent. */
/** @param {string} host @param {readonly string[]} sanNames @param {string} commonName @param {boolean} sanPresent @returns {boolean} */
function acr_tls_asn1__x509HostnameMatch(host, sanNames, commonName, sanPresent) {
  if (al_truthy(acr_tls_asn1__hostnameIpLiteral(host))) {
    return (al_truthy(sanPresent) ? acr_tls_asn1__hostnameIpAnyMatch(host, sanNames) : null);
  } else if (al_truthy(sanPresent)) {
    return acr_tls_asn1__hostnameDnsAnyMatch(host, sanNames);
  } else {
    return xext.x509MatchHostname(commonName, host);
  }
}

/** Collect DER bytes of all CERTIFICATE blocks from decoded PEM blocks in order. */
// local
/** @param {readonly pem.Pemblock[]} blks @param {readonly string[]} acc @returns {readonly string[]} */
function acr_tls_asn1__collectCertBlocks(blks, acc) {
  if ((blks === null)) {
    return reverse(acc);
  } else if (al_equal(pem.pemblockLabel(head(blks)), "CERTIFICATE")) {
    return acr_tls_asn1__collectCertBlocks(tail(blks), cons(pem.pemblockBytes(head(blks)), acc));
  } else {
    return acr_tls_asn1__collectCertBlocks(tail(blks), acc);
  }
}

/** Extract every CERTIFICATE PEM block into raw DER byte strings (empty list on malformed PEM). */
/** @param {string} pemText @returns {readonly string[]} */
function acr_tls_asn1__pemParseCerts(pemText) {
  const __xar_m = pem.pemDecodeAll(pemText);
  if (false) {
    return acr_tls_asn1__collectCertBlocks(blks, null);
  }
  if (false) {
    return null;
  }
  return null;
}

/** Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths. */
/** @caps (!fs-ro !try) @returns {string} */
function acr_tls_asn1__pemLoadSystemCa() {
  const first = xaTry(
    (() => {
      return readFile("/etc/ssl/certs/ca-certificates.crt");
    })
  );
  if (al_eq(al_at(first, 0n), sym("ok"))) {
    return al_at(first, 1n);
  } else {
    const second = xaTry(
      (() => {
        return readFile("/etc/pki/tls/certs/ca-bundle.crt");
      })
    );
    if (al_eq(al_at(second, 0n), sym("ok"))) {
      return al_at(second, 1n);
    } else {
      return "";
    }
  }
}

/** Convert a parsed x509/X509PrivateKey into the TLS key pair ('p256/'ed25519/'mldsaNN . raw-secret). */
// local
/** @param {x509.X509privatekey} k @returns {([string, string] | null)} */
function acr_tls_asn1__mapPrivateKey(k) {
  const __xar_m = k;
  if (false) {
    return cons(sym("p256"), d);
  }
  if (false) {
    return cons(sym("ed25519"), seed);
  }
  if (false) {
    if ((al_len(pqc.mldsaprivkeySeed(mk)) === 32n)) {
      return cons(pqc.mldsaKind(pqc.mldsaprivkeyLevel(mk)), pqc.mldsaprivkeySeed(mk));
    } else {
      return null;
    }
  }
  if (false) {
    return null;
  }
  return null;
}

/** Find the first PEM block matching label (for multi-block bundles containing certs + key). */
// local
/** @param {readonly pem.Pemblock[]} blks @param {string} label @returns {(pem.Pemblock | null)} */
function acr_tls_asn1__findPemBlock(blks, label) {
  if ((blks === null)) {
    return null;
  } else if (al_equal(pem.pemblockLabel(head(blks)), label)) {
    return head(blks);
  } else {
    return acr_tls_asn1__findPemBlock(tail(blks), label);
  }
}

/** Parse a single PEM block through x509/pkcs8-parse-pem, rejecting encrypted/legacy headers. */
// local
/** @param {(pem.Pemblock | null)} blk @returns {([string, string] | null)} */
function acr_tls_asn1__parseKeyBlock(blk) {
  if (((blk === null) || (!(pem.pemblockHeaders(blk) === null)))) {
    return null;
  } else {
    const __xar_m = pem.pemEncode(pem.pemblockLabel(blk), pem.pemblockBytes(blk));
    if (false) {
      return null;
    }
    if (false) {
      const __xar_m_2 = x509.pkcs8ParsePem(onePem);
      if (false) {
        return acr_tls_asn1__mapPrivateKey(k);
      }
      if (false) {
        return null;
      }
      return null;
    }
    return null;
  }
}

/**
 * Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
 * (P-256, Ed25519 or seed-bearing ML-DSA). Returns (cons 'p256 d), (cons 'ed25519 seed) or
 * (cons 'mldsa44/'mldsa65/'mldsa87 seed), or nil for anything else.
 */
/** @param {string} pemText @returns {([string, string] | null)} */
function acr_tls_asn1__pemParseEcKey(pemText) {
  const __xar_m = pem.pemDecodeAll(pemText);
  if (false) {
    return null;
  }
  if (false) {
    const ec = acr_tls_asn1__findPemBlock(blks, "EC PRIVATE KEY");
    if ((!(ec === null))) {
      return acr_tls_asn1__parseKeyBlock(ec);
    } else {
      return acr_tls_asn1__parseKeyBlock(acr_tls_asn1__findPemBlock(blks, "PRIVATE KEY"));
    }
  }
  return null;
}

/** Public-key material decoded from SubjectPublicKeyInfo. */
class AcrTlsAsn1__X509PublicKey {
  constructor(kind, key, exponent) {
    this.kind = kind;
    this.key = key;
    this.exponent = exponent;
    Object.freeze(this);
  }
}

/** Parsed extension summary exposed for TLS self-checks and adapter compatibility. */
class AcrTlsAsn1__X509Extensions {
  constructor(sanDnsNames, sanIpNames, sanPresent, isCa, pathLen, keyUsagePresent, keyCertSign, digitalSignature, ekuServerAuth, ekuClientAuth) {
    this.sanDnsNames = sanDnsNames;
    this.sanIpNames = sanIpNames;
    this.sanPresent = sanPresent;
    this.isCa = isCa;
    this.pathLen = pathLen;
    this.keyUsagePresent = keyUsagePresent;
    this.keyCertSign = keyCertSign;
    this.digitalSignature = digitalSignature;
    this.ekuServerAuth = ekuServerAuth;
    this.ekuClientAuth = ekuClientAuth;
    Object.freeze(this);
  }
}

/** Parsed certificate fields required by TLS path and endpoint validation. */
class AcrTlsAsn1__X509Certificate {
  constructor(der, tbs, sigAlg, signature, issuer, subject, notBefore, notAfter, commonName, sanDnsNames, sanIpNames, sanPresent, isCa, pathLen, keyUsagePresent, keyCertSign, digitalSignature, ekuServerAuth, publicKey, ekuClientAuth) {
    this.der = der;
    this.tbs = tbs;
    this.sigAlg = sigAlg;
    this.signature = signature;
    this.issuer = issuer;
    this.subject = subject;
    this.notBefore = notBefore;
    this.notAfter = notAfter;
    this.commonName = commonName;
    this.sanDnsNames = sanDnsNames;
    this.sanIpNames = sanIpNames;
    this.sanPresent = sanPresent;
    this.isCa = isCa;
    this.pathLen = pathLen;
    this.keyUsagePresent = keyUsagePresent;
    this.keyCertSign = keyCertSign;
    this.digitalSignature = digitalSignature;
    this.ekuServerAuth = ekuServerAuth;
    this.publicKey = publicKey;
    this.ekuClientAuth = ekuClientAuth;
    Object.freeze(this);
  }
}

/** Map x509_ext SigAlg into the TLS certificate signature algorithm symbol (requiring SHA-256 PSS params). */
// local
/** @param {xext.Sigalg} sa @returns {(string | null)} */
function acr_tls_asn1__mapSigAlg(sa) {
  const k = xext.sigalgKind(sa);
  if ((al_eq(k, sym("ed25519")) ||
    al_eq(k, sym("ecdsa-sha256")) ||
    al_eq(k, sym("rsa-sha256")) ||
    al_eq(k, sym("mldsa44")) ||
    al_eq(k, sym("mldsa65")) ||
    al_eq(k, sym("mldsa87")))) {
    return k;
  } else if (al_eq(k, sym("rsa-pss"))) {
    const pp = xext.sigalgPss(sa);
    if (((!(pp === null)) &&
      al_eq(xext.pssparamsHashAlg(pp), sym("sha256")) &&
      al_eq(xext.pssparamsMgfHash(pp), sym("sha256")) &&
      (xext.pssparamsSaltLen(pp) === 32n))) {
      return sym("rsa-pss-sha256");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Convert a positive BigInt modulus into big-endian bytes of exact byte width nlen. */
// local
/** @param {bigint} n @param {bigint} bits @returns {(string | null)} */
function acr_tls_asn1__rsaModBytes(n, bits) {
  const nb = al_wrap(al_div(al_wrap((bits + 7n)), 8n));
  if (((nb < 256n) || (nb > 512n))) {
    return null;
  } else {
    const __xar_m = xcrypto.uintToBytesBe(n, nb);
    if (false) {
      return null;
    }
    if (false) {
      if (((al_len(raw) === nb) && (al_at(raw, 0n) >= 128n))) {
        return raw;
      } else {
        return null;
      }
    }
    return null;
  }
}

/** Map x509_ext X509PublicKey into TLS X509PublicKey, enforcing uncompressed P-256 and 2048..4096-bit RSA. */
// local
/** @param {xext.X509publickey} pk @returns {(AcrTlsAsn1__X509PublicKey | null)} */
function acr_tls_asn1__mapSpki(pk) {
  const __xar_m = pk;
  if (false) {
    if ((al_len(k) === 32n)) {
      return acr_tls_asn1__makeX509publickey(sym("ed25519"), k, 0n);
    } else {
      return null;
    }
  }
  if (false) {
    if ((al_eq(curve, sym("p256")) && (!(p256DecodePublic(pt) === null)))) {
      return acr_tls_asn1__makeX509publickey(sym("p256"), pt, 0n);
    } else {
      return null;
    }
  }
  if (false) {
    if (((e < 3n) || (e > 4294967295n))) {
      return null;
    } else {
      const ei = f64ToInt(f64(e));
      const nb = acr_tls_asn1__rsaModBytes(n, bits);
      if (((nb === null) || ((ei & 1n) === 0n))) {
        return null;
      } else {
        return acr_tls_asn1__makeX509publickey(sym("rsa"), nb, ei);
      }
    }
  }
  if (false) {
    return null;
  }
  if (false) {
    if ((al_len(k) === pqc.mldsaPkLen(lvl))) {
      return acr_tls_asn1__makeX509publickey(pqc.mldsaKind(lvl), k, 0n);
    } else {
      return null;
    }
  }
  if (false) {
    return null;
  }
  return null;
}

/** True when oid appears in eku-oids (or oid-eku-any is present). */
// local
/** @param {readonly string[]} oids @param {string} want @returns {boolean} */
function acr_tls_asn1__ekuHasOid(oids, want) {
  if ((oids === null)) {
    return null;
  } else if ((al_equal(head(oids), want) || al_equal(head(oids), xext.oidEkuAny()))) {
    return true;
  } else {
    return acr_tls_asn1__ekuHasOid(tail(oids), want);
  }
}

/** Fail closed on any critical extension that acr_tls does not enforce (only BC, KU, EKU, SAN are enforced). */
// local
/** @param {readonly xext.Rawextension[]} exts @returns {boolean} */
function acr_tls_asn1__hasUnhandledCriticalExt(exts) {
  if ((exts === null)) {
    return null;
  } else {
    const e = head(exts);
    const oid = xext.rawextensionOid(e);
    if ((al_truthy(xext.rawextensionCriticalP(e)) &&
      (!(al_equal(oid, xext.oidExtBasicConstraints()) ||
        al_equal(oid, xext.oidExtKeyUsage()) ||
        al_equal(oid, xext.oidExtEku()) ||
        al_equal(oid, xext.oidExtSan()))))) {
      return true;
    } else {
      return acr_tls_asn1__hasUnhandledCriticalExt(tail(exts));
    }
  }
}

/** Parse an X.509 DER certificate via lib/x509.aln and project it into X509Certificate. */
// local
/** @param {string} der @returns {(AcrTlsAsn1__X509Certificate | null)} */
function acr_tls_asn1__x509ParseCertificate(der) {
  const __xar_m = x509.x509ParseDer(der);
  if (false) {
    return null;
  }
  if (false) {
    const kind = acr_tls_asn1__mapSigAlg(xext.x509certSigAlg(c));
    const key = acr_tls_asn1__mapSpki(xext.x509certSpki(c));
    const nb = xext.x509certNotBeforeUnix(c);
    const na = xext.x509certNotAfterUnix(c);
    const ext = xext.x509certExtensions(c);
    const nc = xext.x509extensionsNameConstraints(ext);
    const mldsaKuBad = (() => {
      const __xar_m_2 = xext.x509certSpki(c);
      if (false) {
        return (
          al_truthy(xext.x509extensionsHasKeyUsageP(ext))
            ? al_bool((!al_truthy(pqc.mldsaKuAllowedP(xext.x509extensionsKeyUsageBits(ext)))))
            : null
        );
      }
      return null;
    })();
    if (((kind === null) ||
      (key === null) ||
      (nb < 0n) ||
      (na < 0n) ||
      (nb > na) ||
      al_truthy(mldsaKuBad) ||
      al_truthy(xext.nameconstraintsPresentP(nc)) ||
      al_truthy(acr_tls_asn1__hasUnhandledCriticalExt(xext.x509extensionsAllExtensions(ext))))) {
      return null;
    } else {
      const san = xext.x509extensionsSan(ext);
      const bc = xext.x509extensionsBasicConstraints(ext);
      const ekus = xext.x509extensionsEkuOids(ext);
      const ekuAny = al_bool((ekus === null));
      const cnOpt = xext.x509NameCn(xext.x509certSubject(c));
      return acr_tls_asn1__makeX509certificate(
        der,
        xext.x509certTbsDer(c),
        kind,
        xext.x509certSigBytes(c),
        xext.x509nameRawDer(xext.x509certIssuer(c)),
        xext.x509nameRawDer(xext.x509certSubject(c)),
        nb,
        na,
        ((cnOpt === null) ? "" : cnOpt),
        xext.subjectaltnameDnsNames(san),
        xext.subjectaltnameIpStrings(san),
        xext.subjectaltnamePresentP(san),
        xext.basicconstraintsCaP(bc),
        (al_truthy(xext.basicconstraintsHasPathLenP(bc)) ? xext.basicconstraintsPathLen(bc) : -1n),
        xext.x509extensionsHasKeyUsageP(ext),
        xext.x509HasKeyUsageP(c, xext.kuKeyCertSign()),
        xext.x509HasKeyUsageP(c, xext.kuDigitalSignature()),
        (al_truthy(ekuAny) ? ekuAny : acr_tls_asn1__ekuHasOid(ekus, xext.oidEkuServerAuth())),
        key,
        (al_truthy(ekuAny) ? ekuAny : acr_tls_asn1__ekuHasOid(ekus, xext.oidEkuClientAuth()))
      );
    }
  }
  return null;
}

/** Extract Ed25519 32-byte public key structurally from an X.509 DER certificate via lib/x509.aln. */
/** @param {string} certDer @returns {(string | null)} */
function acr_tls_asn1__tlsExtractCertEd25519Pub(certDer) {
  const __xar_m = x509.x509ParseDer(certDer);
  if (false) {
    return null;
  }
  if (false) {
    const __xar_m_2 = xext.x509certSpki(c);
    if (false) {
      if ((al_len(k) === 32n)) {
        return k;
      } else {
        return null;
      }
    }
    return null;
  }
  return null;
}

/** Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil). */
/** @param {string} certDer @returns {(string | null)} */
function acr_tls_asn1__x509CertPubkey(certDer) {
  return acr_tls_asn1__tlsExtractCertEd25519Pub(certDer);
}

/** Wrap a raw BasicConstraints extnValue byte list inside an Extensions SEQUENCE and parse via x509_ext. */
// local
/** @param {readonly bigint[]} bytes @param {readonly string[]} acc @returns {(xext.Basicconstraints | null)} */
function acr_tls_asn1__x509BcProbe(bytes, acc) {
  if ((bytes === null)) {
    const val = bytesConcat(reverse(acc));
    const ext = (bytesByte(48n) + bytesByte(al_wrap((7n + al_len(val)))) + bytesByte(6n) + bytesByte(3n) + bytesByte(85n) + bytesByte(29n) + bytesByte(19n) + bytesByte(4n) + bytesByte(al_len(val)) + val);
    const seq = (bytesByte(48n) + bytesByte(al_len(ext)) + ext);
    const __xar_m = xext.parseExtensionsDer(seq, 0n, al_len(seq), xext.x509DefaultLimits(), true);
    if (false) {
      return xext.x509extensionsBasicConstraints(ex);
    }
    if (false) {
      return null;
    }
    return null;
  } else {
    return acr_tls_asn1__x509BcProbe(tail(bytes), cons(bytesByte(head(bytes)), acc));
  }
}

/** A CA certificate stub valid from nb through na, for validity-window checks. */
// local
/** @param {bigint} nb @param {bigint} na @returns {AcrTlsAsn1__X509Certificate} */
function acr_tls_asn1__x509WindowCert(nb, na) {
  return acr_tls_asn1__makeX509certificate(
    "",
    "",
    sym("none"),
    "",
    "",
    "",
    nb,
    na,
    "",
    null,
    null,
    null,
    true,
    -1n,
    null,
    null,
    null,
    true,
    acr_tls_asn1__makeX509publickey(sym("none"), "", 0n),
    true
  );
}

/**
 * Regression checks for strict BasicConstraints DER, RFC 6125 DNS identities, dotted-quad IPv6 literals and the
 * certificate validity window under the trailing epoch clock.
 */
/** @returns {boolean} */
function acr_tls_asn1__x509SelfCheck() {
  const empty = acr_tls_asn1__x509BcProbe([48n, 0n], null);
  const ca = acr_tls_asn1__x509BcProbe([48n, 3n, 1n, 1n, 255n], null);
  const ca0 = acr_tls_asn1__x509BcProbe([48n, 6n, 1n, 1n, 255n, 2n, 1n, 0n], null);
  const v6 = acr_tls_asn1__parseIpLiteral("::ffff:127.0.0.1");
  return (
    (!(empty === null))
      ? (
        (!al_truthy(xext.basicconstraintsCaP(empty)))
          ? (
            (!al_truthy(xext.basicconstraintsHasPathLenP(empty)))
              ? (
                (!(ca === null))
                  ? (
                    al_truthy(xext.basicconstraintsCaP(ca))
                      ? (
                        (!al_truthy(xext.basicconstraintsHasPathLenP(ca)))
                          ? (
                            (!(ca0 === null))
                              ? (
                                al_truthy(xext.basicconstraintsCaP(ca0))
                                  ? (
                                    al_truthy(xext.basicconstraintsHasPathLenP(ca0))
                                      ? (
                                        (xext.basicconstraintsPathLen(ca0) === 0n)
                                          ? (
                                            (acr_tls_asn1__x509BcProbe([48n, 2n, 255n, 255n], null) === null)
                                              ? (
                                                (acr_tls_asn1__x509BcProbe([48n, 3n, 1n, 1n, 1n], null) === null)
                                                  ? (
                                                    (acr_tls_asn1__x509BcProbe([48n, 4n, 1n, 2n, 255n, 255n], null) === null)
                                                      ? (
                                                        (acr_tls_asn1__x509BcProbe([48n, 5n, 1n, 1n, 255n, 255n, 255n], null) === null)
                                                          ? (
                                                            (acr_tls_asn1__x509BcProbe([48n, 8n, 1n, 1n, 255n, 2n, 1n, 0n, 5n, 0n], null) === null)
                                                              ? (
                                                                (acr_tls_asn1__x509BcProbe([48n, 3n, 4n, 1n, 0n], null) === null)
                                                                  ? (
                                                                    (!(al_truthy(xext.x509MatchHostname("*.com.", "bank.com."))))
                                                                      ? (
                                                                        (!(al_truthy(xext.x509MatchHostname("*.com", "bank.com"))))
                                                                          ? (
                                                                            (!(al_truthy(xext.x509MatchHostname("*..com", "a..com"))))
                                                                              ? (
                                                                                (!(al_truthy(xext.x509MatchHostname("*.*.com", "a.b.com"))))
                                                                                  ? (
                                                                                    (!(al_truthy(xext.x509MatchHostname("127.0.0.1.", "127.0.0.1."))))
                                                                                      ? (
                                                                                        (!(al_truthy(xext.x509MatchHostname("www.example.com", "www.example.com.."))))
                                                                                          ? (
                                                                                            al_truthy(xext.x509MatchHostname("www.example.com", "www.example.com."))
                                                                                              ? (
                                                                                                al_truthy(xext.x509MatchHostname("*.example.com.", "a.example.com"))
                                                                                                  ? (
                                                                                                    (!(v6 === null))
                                                                                                      ? (
                                                                                                        al_equal(v6, acr_tls_asn1__parseIpLiteral("0:0:0:0:0:ffff:7f00:1"))
                                                                                                          ? (
                                                                                                            (!(acr_tls_asn1__parseIpLiteral("[::1.2.3.4]") === null))
                                                                                                              ? (
                                                                                                                al_equal(acr_tls_asn1__parseIpLiteral("[::1.2.3.4]"), acr_tls_asn1__parseIpLiteral("::102:304"))
                                                                                                                  ? (
                                                                                                                    (acr_tls_asn1__parseIpLiteral("::ffff:127.0.0.256") === null)
                                                                                                                      ? (
                                                                                                                        (acr_tls_asn1__parseIpLiteral("1:2:3:4:5:6:7:1.2.3.4") === null)
                                                                                                                          ? (
                                                                                                                            (acr_tls_asn1__parseIpLiteral("::ffff:1.2.3.4:5") === null)
                                                                                                                              ? (
                                                                                                                                (acr_tls_asn1__parseIpLiteral("[1.2.3.4]") === null)
                                                                                                                                  ? (
                                                                                                                                    al_truthy(acr_tls_asn1__x509IssuerValid(acr_tls_asn1__x509WindowCert(1001n, 2000n), 1000n))
                                                                                                                                      ? (
                                                                                                                                        (!(al_truthy(acr_tls_asn1__x509IssuerValid(acr_tls_asn1__x509WindowCert(1002n, 2000n), 1000n))))
                                                                                                                                          ? (
                                                                                                                                            al_truthy(acr_tls_asn1__x509IssuerValid(acr_tls_asn1__x509WindowCert(0n, 1000n), 1000n))
                                                                                                                                              ? al_bool((!(al_truthy(acr_tls_asn1__x509IssuerValid(acr_tls_asn1__x509WindowCert(0n, 999n), 1000n)))))
                                                                                                                                              : null
                                                                                                                                          )
                                                                                                                                          : null
                                                                                                                                      )
                                                                                                                                      : null
                                                                                                                                  )
                                                                                                                                  : null
                                                                                                                              )
                                                                                                                              : null
                                                                                                                          )
                                                                                                                          : null
                                                                                                                      )
                                                                                                                      : null
                                                                                                                  )
                                                                                                                  : null
                                                                                                              )
                                                                                                              : null
                                                                                                          )
                                                                                                          : null
                                                                                                      )
                                                                                                      : null
                                                                                                  )
                                                                                                  : null
                                                                                              )
                                                                                              : null
                                                                                          )
                                                                                          : null
                                                                                      )
                                                                                      : null
                                                                                  )
                                                                                  : null
                                                                              )
                                                                              : null
                                                                          )
                                                                          : null
                                                                      )
                                                                      : null
                                                                  )
                                                                  : null
                                                              )
                                                              : null
                                                          )
                                                          : null
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Parse a decimal integer beginning at off, stopping at the first nondigit. */
/** @param {string} s @param {bigint} off @param {bigint} v @returns {bigint} */
function acr_tls_asn1__decimalAt(s, off, v) {
  if ((off >= al_len(s))) {
    return v;
  } else {
    const c = al_at(s, off);
    if (((c >= 48n) && (c <= 57n))) {
      return acr_tls_asn1__decimalAt(s, al_wrap((off + 1n)), al_wrap((al_wrap((v * 10n)) + al_wrap((c - 48n)))));
    } else {
      return v;
    }
  }
}

/**
 * Obtain current Unix epoch seconds via CLOCK_REALTIME (Linux vDSO under --acr, clock_gettime / OS PAL elsewhere);
 * returns -1 on error so certificate and ticket validity checks fail closed.
 */
/** @caps !io @returns {bigint} */
function acr_tls_asn1__x509NowSeconds() {
  return sysWallSeconds();
}

/** Whole seconds of slack for cross-process certificate issuance within the same clock tick. */
// local
/** @returns {bigint} */
function acr_tls_asn1__x509ClockSlack() {
  return 1n;
}

/**
 * Return t if now is a valid non-negative Unix timestamp and cert's validity period contains [now, now + slack]
 * (notAfter keeps the strict lower bound). Negative clock error sentinel (-1) fails closed even for notBefore == 0.
 */
/** @param {AcrTlsAsn1__X509Certificate} cert @param {bigint} now @returns {boolean} */
function acr_tls_asn1__x509TimeValid(cert, now) {
  return (
    al_bool((now >= 0n)) &&
    (
      al_bool((al_wrap((now + acr_tls_asn1__x509ClockSlack())) >= acr_tls_asn1__x509certificateNotBefore(cert))) &&
      al_bool((now <= acr_tls_asn1__x509certificateNotAfter(cert)))
    )
  );
}

/** Require current validity and CA/keyCertSign constraints for an issuing certificate. */
// local
/** @param {AcrTlsAsn1__X509Certificate} cert @param {bigint} now @returns {boolean} */
function acr_tls_asn1__x509IssuerValid(cert, now) {
  return (
    al_truthy(acr_tls_asn1__x509TimeValid(cert, now))
      ? (
        al_truthy(acr_tls_asn1__x509certificateIsCa(cert))
          ? (
            (!al_truthy(acr_tls_asn1__x509certificateKeyUsagePresent(cert)))
              ? true
              : acr_tls_asn1__x509certificateKeyCertSign(cert)
          )
          : null
      )
      : null
  );
}

/**
 * Outcome of one path search: ok when a trusted path was found, budget the signature-verification
 * allowance left, so an exhaustive search can never cost more checks than it started with.
 */
class AcrTlsAsn1__X509PathRes {
  constructor(ok, budget) {
    this.ok = ok;
    this.budget = budget;
    Object.freeze(this);
  }
}

/**
 * Signature verifications one chain validation may spend in total (matching Go's crypto/x509 budget).
 * Colliding CA candidates would otherwise make path building factorial in the chain length.
 */
/** @returns {bigint} */
function acr_tls_asn1__x509MaxSigChecks() {
  return 100n;
}

/** Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint. */
/** @param {AcrTlsAsn1__X509Certificate} cert @param {AcrTlsAsn1__X509Certificate} issuer @param {bigint} now @param {bigint} caBelow @returns {boolean} */
function acr_tls_asn1__x509IssuerEligible(cert, issuer, now, caBelow) {
  return (
    al_equal(acr_tls_asn1__x509certificateIssuer(cert), acr_tls_asn1__x509certificateSubject(issuer))
      ? (
        al_truthy(acr_tls_asn1__x509IssuerValid(issuer, now))
          ? (
            al_bool((acr_tls_asn1__x509certificatePathLen(issuer) < 0n)) ||
            al_bool((caBelow <= acr_tls_asn1__x509certificatePathLen(issuer)))
          )
          : null
      )
      : null
  );
}

/** EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent). */
/** @param {AcrTlsAsn1__X509Certificate} cert @param {boolean} clientAuth @returns {boolean} */
function acr_tls_asn1__x509EkuPermits(cert, clientAuth) {
  if (al_truthy(clientAuth)) {
    return acr_tls_asn1__x509certificateEkuClientAuth(cert);
  } else {
    return acr_tls_asn1__x509certificateEkuServerAuth(cert);
  }
}

/** Drop every intermediate whose DER equals used, so a path never revisits a certificate. */
/** @param {readonly AcrTlsAsn1__X509Certificate[]} certs @param {AcrTlsAsn1__X509Certificate} used @param {readonly AcrTlsAsn1__X509Certificate[]} acc @returns {readonly AcrTlsAsn1__X509Certificate[]} */
function acr_tls_asn1__x509Without(certs, used, acc) {
  if ((certs === null)) {
    return reverse(acc);
  } else if (al_equal(acr_tls_asn1__x509certificateDer(head(certs)), acr_tls_asn1__x509certificateDer(used))) {
    return acr_tls_asn1__x509Without(tail(certs), used, acc);
  } else {
    return acr_tls_asn1__x509Without(tail(certs), used, cons(head(certs), acc));
  }
}

/** Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present. */
/** @param {AcrTlsAsn1__X509Certificate} cert @param {boolean} clientAuth @returns {boolean} */
function acr_tls_asn1__x509LeafUsageOk(cert, clientAuth) {
  return (
    al_truthy((
      (!al_truthy(acr_tls_asn1__x509certificateKeyUsagePresent(cert)))
        ? true
        : acr_tls_asn1__x509certificateDigitalSignature(cert)
    ))
      ? acr_tls_asn1__x509EkuPermits(cert, clientAuth)
      : null
  );
}

/** Parse all certificates in a DER list, failing closed if any is malformed. */
/** @param {readonly string[]} ders @param {readonly AcrTlsAsn1__X509Certificate[]} acc @returns {(readonly AcrTlsAsn1__X509Certificate[] | null)} */
function acr_tls_asn1__x509ParseList(ders, acc) {
  if ((ders === null)) {
    return reverse(acc);
  } else {
    const cert = acr_tls_asn1__x509ParseCertificate(head(ders));
    if ((cert === null)) {
      return null;
    } else {
      return acr_tls_asn1__x509ParseList(tail(ders), cons(cert, acc));
    }
  }
}

/** Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms. */
/** @param {readonly string[]} ders @param {readonly AcrTlsAsn1__X509Certificate[]} acc @returns {readonly AcrTlsAsn1__X509Certificate[]} */
function acr_tls_asn1__x509ParseRoots(ders, acc) {
  if ((ders === null)) {
    return reverse(acc);
  } else {
    const cert = acr_tls_asn1__x509ParseCertificate(head(ders));
    return acr_tls_asn1__x509ParseRoots(tail(ders), ((cert === null) ? acc : cons(cert, acc)));
  }
}

/** Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path. */
/** @param {string} pemOrPath @caps !fs-ro @returns {string} */
function acr_tls_asn1__x509LoadCaArgument(pemOrPath) {
  if ((al_len(pemOrPath) === 0n)) {
    return "";
  } else if ((stringFind(pemOrPath, "-----BEGIN CERTIFICATE-----", 0n) >= 0n)) {
    return pemOrPath;
  } else {
    return readFile(pemOrPath);
  }
}

/**
 * Check each CertificateEntry length without treating the chain as PKI trust. This client requests
 * no status_request or SCT, so any CertificateEntry extension is unsolicited and rejected (RFC 8446 4.4.2).
 */
// local
/** @param {string} msg @param {bigint} i @param {bigint} end @returns {boolean} */
function acr_tls_asn1__tlsCertEntriesOk(msg, i, end) {
  if ((i === end)) {
    return true;
  } else if ((al_wrap((i + 5n)) > end)) {
    return null;
  } else {
    const n = u24BeAt(msg, i);
    const ext = al_wrap((al_wrap((i + 3n)) + n));
    const off = al_wrap((ext + 2n));
    return (
      (n > 0n)
        ? (
          (off <= end)
            ? ((u16BeAt(msg, ext) === 0n) ? acr_tls_asn1__tlsCertEntriesOk(msg, off, end) : null)
            : null
        )
        : null
    );
  }
}

/** Extract leaf DER only from a well-framed server Certificate with an empty request context. */
/** @param {string} msg @returns {(string | null)} */
function acr_tls_asn1__tlsExtractLeafCert(msg) {
  const n = al_len(msg);
  if (((n >= 14n) &&
    (al_at(msg, 4n) === 0n) &&
    (u24BeAt(msg, 5n) === al_wrap((n - 8n))) &&
    al_truthy(acr_tls_asn1__tlsCertEntriesOk(msg, 8n, n)))) {
    return al_sub(msg, 11n, al_wrap((11n + u24BeAt(msg, 8n))));
  } else {
    return null;
  }
}

/** Collect every DER certificate from a validated TLS Certificate list. */
// local
/** @param {string} msg @param {bigint} i @param {bigint} end @param {readonly string[]} acc @returns {readonly string[]} */
function acr_tls_asn1__tlsCertListLoop(msg, i, end, acc) {
  if ((i === end)) {
    return reverse(acc);
  } else {
    const n = u24BeAt(msg, i);
    const certEnd = al_wrap((al_wrap((i + 3n)) + n));
    const next = al_wrap((al_wrap((certEnd + 2n)) + u16BeAt(msg, certEnd)));
    return acr_tls_asn1__tlsCertListLoop(msg, next, end, cons(al_sub(msg, al_wrap((i + 3n)), certEnd), acc));
  }
}

/** Extract a complete, nonempty DER chain from a framed TLS Certificate message. */
/** @param {string} msg @returns {(readonly string[] | null)} */
function acr_tls_asn1__tlsExtractCertChain(msg) {
  const n = al_len(msg);
  if (((n >= 14n) &&
    (al_at(msg, 4n) === 0n) &&
    (u24BeAt(msg, 5n) === al_wrap((n - 8n))) &&
    al_truthy(acr_tls_asn1__tlsCertEntriesOk(msg, 8n, n)))) {
    const out = acr_tls_asn1__tlsCertListLoop(msg, 8n, n, null);
    if ((out === null)) {
      return null;
    } else {
      return out;
    }
  } else {
    return null;
  }
}

