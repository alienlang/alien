// [Alien pure view (ts) | 42 fns, 4 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as acr_net from "./acr_net";

import * as acr_tls_crypto from "./acr_tls_crypto";

import * as r from "./result";

import * as pem from "./pem";

import * as x509 from "./x509";

import * as xcrypto from "./x509_crypto";

import * as xext from "./x509_ext";

import * as pqc from "./x509_pqc";

export namespace acr_tls_asn1 {
  // export: hostname-ip-literal, x509-endpoint-match, x509-hostname-match, pem-parse-certs, pem-load-system-ca, pem-parse-ec-key, x509-self-check, x509publickey, make-x509publickey, x509publickey-kind, x509publickey-key, x509publickey-exponent, x509certificate, x509certificate-tbs, x509certificate-sig-alg, x509certificate-signature, x509certificate-common-name, x509certificate-san-dns-names, x509certificate-san-ip-names, x509certificate-san-present, x509certificate-public-key, tls-extract-cert-ed25519-pub, x509-cert-pubkey, decimal-at, x509-now-seconds, x509-time-valid, x509pathres, make-x509pathres, x509pathres-ok, x509pathres-budget, x509-max-sig-checks, x509-issuer-eligible, x509-eku-permits, x509-without, x509-leaf-usage-ok, x509-parse-list, x509-parse-roots, x509-load-ca-argument, tls-extract-leaf-cert, tls-extract-cert-chain, x509extensions

  /** Parse an IPv4 or IPv6 literal (allowing RFC 3986 brackets around IPv6) into 4 or 16 raw bytes, or nil. */
  // local
  function parseIpLiteral(s: string): string | null {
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
  export function hostnameIpLiteral(s: string): boolean {
    return al_bool((!(parseIpLiteral(s) === null)));
  }

  /** Match one RFC 6125 IP identity by canonical 4- or 16-byte equality. */
  // local
  function hostnameIpPatternMatch(host: string, pattern: string): boolean {
    const hb = parseIpLiteral(host);
    const pb = parseIpLiteral(pattern);
    return (al_bool((!(hb === null))) && (al_bool((!(pb === null))) && al_equal(hb, pb)));
  }

  /** Match a DNS host against any presented dNSName SAN identity via x509_ext. */
  // local
  function hostnameDnsAnyMatch(host: string, names: readonly string[]): boolean {
    return (
      (!(names === null))
        ? al_or(xext.x509MatchHostname(head(names), host), () => hostnameDnsAnyMatch(host, tail(names)))
        : null
    );
  }

  /** Match an IP literal against any presented iPAddress SAN identity. */
  // local
  function hostnameIpAnyMatch(host: string, names: readonly string[]): boolean {
    return (
      (!(names === null))
        ? al_or(hostnameIpPatternMatch(host, head(names)), () => hostnameIpAnyMatch(host, tail(names)))
        : null
    );
  }

  /** Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4. */
  export function x509EndpointMatch(host: string, sanDns: readonly string[], sanIps: readonly string[], commonName: string, sanPresent: boolean): boolean {
    if (al_truthy(hostnameIpLiteral(host))) {
      return hostnameIpAnyMatch(host, sanIps);
    } else if (al_truthy(sanPresent)) {
      return hostnameDnsAnyMatch(host, sanDns);
    } else {
      return xext.x509MatchHostname(commonName, host);
    }
  }

  /** Match a host against SAN identities, falling back to CN only when SAN is absent. */
  export function x509HostnameMatch(host: string, sanNames: readonly string[], commonName: string, sanPresent: boolean): boolean {
    if (al_truthy(hostnameIpLiteral(host))) {
      return (al_truthy(sanPresent) ? hostnameIpAnyMatch(host, sanNames) : null);
    } else if (al_truthy(sanPresent)) {
      return hostnameDnsAnyMatch(host, sanNames);
    } else {
      return xext.x509MatchHostname(commonName, host);
    }
  }

  /** Collect DER bytes of all CERTIFICATE blocks from decoded PEM blocks in order. */
  // local
  function collectCertBlocks(blks: readonly pem.Pemblock[], acc: readonly string[]): readonly string[] {
    if ((blks === null)) {
      return reverse(acc);
    } else if (al_equal(pem.pemblockLabel(head(blks)), "CERTIFICATE")) {
      return collectCertBlocks(tail(blks), cons(pem.pemblockBytes(head(blks)), acc));
    } else {
      return collectCertBlocks(tail(blks), acc);
    }
  }

  /** Extract every CERTIFICATE PEM block into raw DER byte strings (empty list on malformed PEM). */
  export function pemParseCerts(pemText: string): readonly string[] {
    const __xar_m = pem.pemDecodeAll(pemText);
    if (false) {
      return collectCertBlocks(blks, null);
    }
    if (false) {
      return null;
    }
    return null;
  }

  /** Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths. */
  /** @caps (!fs-ro !try) */
  export function pemLoadSystemCa(): string {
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
  function mapPrivateKey(k: x509.X509privatekey): [string, string] | null {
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
  function findPemBlock(blks: readonly pem.Pemblock[], label: string): pem.Pemblock | null {
    if ((blks === null)) {
      return null;
    } else if (al_equal(pem.pemblockLabel(head(blks)), label)) {
      return head(blks);
    } else {
      return findPemBlock(tail(blks), label);
    }
  }

  /** Parse a single PEM block through x509/pkcs8-parse-pem, rejecting encrypted/legacy headers. */
  // local
  function parseKeyBlock(blk: pem.Pemblock | null): [string, string] | null {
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
          return mapPrivateKey(k);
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
  export function pemParseEcKey(pemText: string): [string, string] | null {
    const __xar_m = pem.pemDecodeAll(pemText);
    if (false) {
      return null;
    }
    if (false) {
      const ec = findPemBlock(blks, "EC PRIVATE KEY");
      if ((!(ec === null))) {
        return parseKeyBlock(ec);
      } else {
        return parseKeyBlock(findPemBlock(blks, "PRIVATE KEY"));
      }
    }
    return null;
  }

  /** Public-key material decoded from SubjectPublicKeyInfo. */
  export interface X509PublicKey {
    readonly kind: string;
    readonly key: string;
    readonly exponent: bigint;
  }

  /** Parsed extension summary exposed for TLS self-checks and adapter compatibility. */
  export interface X509Extensions {
    readonly sanDnsNames: readonly string[];
    readonly sanIpNames: readonly string[];
    readonly sanPresent: boolean;
    readonly isCa: boolean;
    readonly pathLen: bigint;
    readonly keyUsagePresent: boolean;
    readonly keyCertSign: boolean;
    readonly digitalSignature: boolean;
    readonly ekuServerAuth: boolean;
    readonly ekuClientAuth: boolean;
  }

  /** Parsed certificate fields required by TLS path and endpoint validation. */
  export interface X509Certificate {
    readonly der: string;
    readonly tbs: string;
    readonly sigAlg: string;
    readonly signature: string;
    readonly issuer: string;
    readonly subject: string;
    readonly notBefore: bigint;
    readonly notAfter: bigint;
    readonly commonName: string;
    readonly sanDnsNames: readonly string[];
    readonly sanIpNames: readonly string[];
    readonly sanPresent: boolean;
    readonly isCa: boolean;
    readonly pathLen: bigint;
    readonly keyUsagePresent: boolean;
    readonly keyCertSign: boolean;
    readonly digitalSignature: boolean;
    readonly ekuServerAuth: boolean;
    readonly publicKey: X509PublicKey;
    readonly ekuClientAuth: boolean;
  }

  /** Map x509_ext SigAlg into the TLS certificate signature algorithm symbol (requiring SHA-256 PSS params). */
  // local
  function mapSigAlg(sa: xext.Sigalg): string | null {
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
  function rsaModBytes(n: bigint, bits: bigint): string | null {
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
  function mapSpki(pk: xext.X509publickey): X509PublicKey | null {
    const __xar_m = pk;
    if (false) {
      if ((al_len(k) === 32n)) {
        return makeX509publickey(sym("ed25519"), k, 0n);
      } else {
        return null;
      }
    }
    if (false) {
      if ((al_eq(curve, sym("p256")) && (!(p256DecodePublic(pt) === null)))) {
        return makeX509publickey(sym("p256"), pt, 0n);
      } else {
        return null;
      }
    }
    if (false) {
      if (((e < 3n) || (e > 4294967295n))) {
        return null;
      } else {
        const ei = f64ToInt(f64(e));
        const nb = rsaModBytes(n, bits);
        if (((nb === null) || ((ei & 1n) === 0n))) {
          return null;
        } else {
          return makeX509publickey(sym("rsa"), nb, ei);
        }
      }
    }
    if (false) {
      return null;
    }
    if (false) {
      if ((al_len(k) === pqc.mldsaPkLen(lvl))) {
        return makeX509publickey(pqc.mldsaKind(lvl), k, 0n);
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
  function ekuHasOid(oids: readonly string[], want: string): boolean {
    if ((oids === null)) {
      return null;
    } else if ((al_equal(head(oids), want) || al_equal(head(oids), xext.oidEkuAny()))) {
      return true;
    } else {
      return ekuHasOid(tail(oids), want);
    }
  }

  /** Fail closed on any critical extension that acr_tls does not enforce (only BC, KU, EKU, SAN are enforced). */
  // local
  function hasUnhandledCriticalExt(exts: readonly xext.Rawextension[]): boolean {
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
        return hasUnhandledCriticalExt(tail(exts));
      }
    }
  }

  /** Parse an X.509 DER certificate via lib/x509.aln and project it into X509Certificate. */
  // local
  function x509ParseCertificate(der: string): X509Certificate | null {
    const __xar_m = x509.x509ParseDer(der);
    if (false) {
      return null;
    }
    if (false) {
      const kind = mapSigAlg(xext.x509certSigAlg(c));
      const key = mapSpki(xext.x509certSpki(c));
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
        al_truthy(hasUnhandledCriticalExt(xext.x509extensionsAllExtensions(ext))))) {
        return null;
      } else {
        const san = xext.x509extensionsSan(ext);
        const bc = xext.x509extensionsBasicConstraints(ext);
        const ekus = xext.x509extensionsEkuOids(ext);
        const ekuAny = al_bool((ekus === null));
        const cnOpt = xext.x509NameCn(xext.x509certSubject(c));
        return makeX509certificate(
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
          (al_truthy(ekuAny) ? ekuAny : ekuHasOid(ekus, xext.oidEkuServerAuth())),
          key,
          (al_truthy(ekuAny) ? ekuAny : ekuHasOid(ekus, xext.oidEkuClientAuth()))
        );
      }
    }
    return null;
  }

  /** Extract Ed25519 32-byte public key structurally from an X.509 DER certificate via lib/x509.aln. */
  export function tlsExtractCertEd25519Pub(certDer: string): string | null {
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
  export function x509CertPubkey(certDer: string): string | null {
    return tlsExtractCertEd25519Pub(certDer);
  }

  /** Wrap a raw BasicConstraints extnValue byte list inside an Extensions SEQUENCE and parse via x509_ext. */
  // local
  function x509BcProbe(bytes: readonly bigint[], acc: readonly string[]): xext.Basicconstraints | null {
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
      return x509BcProbe(tail(bytes), cons(bytesByte(head(bytes)), acc));
    }
  }

  /** A CA certificate stub valid from nb through na, for validity-window checks. */
  // local
  function x509WindowCert(nb: bigint, na: bigint): X509Certificate {
    return makeX509certificate(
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
      makeX509publickey(sym("none"), "", 0n),
      true
    );
  }

  /**
   * Regression checks for strict BasicConstraints DER, RFC 6125 DNS identities, dotted-quad IPv6 literals and the
   * certificate validity window under the trailing epoch clock.
   */
  export function x509SelfCheck(): boolean {
    const empty = x509BcProbe([48n, 0n], null);
    const ca = x509BcProbe([48n, 3n, 1n, 1n, 255n], null);
    const ca0 = x509BcProbe([48n, 6n, 1n, 1n, 255n, 2n, 1n, 0n], null);
    const v6 = parseIpLiteral("::ffff:127.0.0.1");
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
                                              (x509BcProbe([48n, 2n, 255n, 255n], null) === null)
                                                ? (
                                                  (x509BcProbe([48n, 3n, 1n, 1n, 1n], null) === null)
                                                    ? (
                                                      (x509BcProbe([48n, 4n, 1n, 2n, 255n, 255n], null) === null)
                                                        ? (
                                                          (x509BcProbe([48n, 5n, 1n, 1n, 255n, 255n, 255n], null) === null)
                                                            ? (
                                                              (x509BcProbe([48n, 8n, 1n, 1n, 255n, 2n, 1n, 0n, 5n, 0n], null) === null)
                                                                ? (
                                                                  (x509BcProbe([48n, 3n, 4n, 1n, 0n], null) === null)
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
                                                                                                          al_equal(v6, parseIpLiteral("0:0:0:0:0:ffff:7f00:1"))
                                                                                                            ? (
                                                                                                              (!(parseIpLiteral("[::1.2.3.4]") === null))
                                                                                                                ? (
                                                                                                                  al_equal(parseIpLiteral("[::1.2.3.4]"), parseIpLiteral("::102:304"))
                                                                                                                    ? (
                                                                                                                      (parseIpLiteral("::ffff:127.0.0.256") === null)
                                                                                                                        ? (
                                                                                                                          (parseIpLiteral("1:2:3:4:5:6:7:1.2.3.4") === null)
                                                                                                                            ? (
                                                                                                                              (parseIpLiteral("::ffff:1.2.3.4:5") === null)
                                                                                                                                ? (
                                                                                                                                  (parseIpLiteral("[1.2.3.4]") === null)
                                                                                                                                    ? (
                                                                                                                                      al_truthy(x509IssuerValid(x509WindowCert(1001n, 2000n), 1000n))
                                                                                                                                        ? (
                                                                                                                                          (!(al_truthy(x509IssuerValid(x509WindowCert(1002n, 2000n), 1000n))))
                                                                                                                                            ? (
                                                                                                                                              al_truthy(x509IssuerValid(x509WindowCert(0n, 1000n), 1000n))
                                                                                                                                                ? al_bool((!(al_truthy(x509IssuerValid(x509WindowCert(0n, 999n), 1000n)))))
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
  export function decimalAt(s: string, off: bigint, v: bigint): bigint {
    if ((off >= al_len(s))) {
      return v;
    } else {
      const c = al_at(s, off);
      if (((c >= 48n) && (c <= 57n))) {
        return decimalAt(s, al_wrap((off + 1n)), al_wrap((al_wrap((v * 10n)) + al_wrap((c - 48n)))));
      } else {
        return v;
      }
    }
  }

  /**
   * Obtain current Unix epoch seconds via CLOCK_REALTIME (Linux vDSO under --acr, clock_gettime / OS PAL elsewhere);
   * returns -1 on error so certificate and ticket validity checks fail closed.
   */
  /** @caps !io */
  export function x509NowSeconds(): bigint {
    return sysWallSeconds();
  }

  /** Whole seconds of slack for cross-process certificate issuance within the same clock tick. */
  // local
  function x509ClockSlack(): bigint {
    return 1n;
  }

  /**
   * Return t if now is a valid non-negative Unix timestamp and cert's validity period contains [now, now + slack]
   * (notAfter keeps the strict lower bound). Negative clock error sentinel (-1) fails closed even for notBefore == 0.
   */
  export function x509TimeValid(cert: X509Certificate, now: bigint): boolean {
    return (
      al_bool((now >= 0n)) &&
      (
        al_bool((al_wrap((now + x509ClockSlack())) >= x509certificateNotBefore(cert))) &&
        al_bool((now <= x509certificateNotAfter(cert)))
      )
    );
  }

  /** Require current validity and CA/keyCertSign constraints for an issuing certificate. */
  // local
  function x509IssuerValid(cert: X509Certificate, now: bigint): boolean {
    return (
      al_truthy(x509TimeValid(cert, now))
        ? (
          al_truthy(x509certificateIsCa(cert))
            ? ((!al_truthy(x509certificateKeyUsagePresent(cert))) ? true : x509certificateKeyCertSign(cert))
            : null
        )
        : null
    );
  }

  /**
   * Outcome of one path search: ok when a trusted path was found, budget the signature-verification
   * allowance left, so an exhaustive search can never cost more checks than it started with.
   */
  export interface X509PathRes {
    readonly ok: boolean;
    readonly budget: bigint;
  }

  /**
   * Signature verifications one chain validation may spend in total (matching Go's crypto/x509 budget).
   * Colliding CA candidates would otherwise make path building factorial in the chain length.
   */
  export function x509MaxSigChecks(): bigint {
    return 100n;
  }

  /** Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint. */
  export function x509IssuerEligible(cert: X509Certificate, issuer: X509Certificate, now: bigint, caBelow: bigint): boolean {
    return (
      al_equal(x509certificateIssuer(cert), x509certificateSubject(issuer))
        ? (
          al_truthy(x509IssuerValid(issuer, now))
            ? (
              al_bool((x509certificatePathLen(issuer) < 0n)) ||
              al_bool((caBelow <= x509certificatePathLen(issuer)))
            )
            : null
        )
        : null
    );
  }

  /** EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent). */
  export function x509EkuPermits(cert: X509Certificate, clientAuth: boolean): boolean {
    if (al_truthy(clientAuth)) {
      return x509certificateEkuClientAuth(cert);
    } else {
      return x509certificateEkuServerAuth(cert);
    }
  }

  /** Drop every intermediate whose DER equals used, so a path never revisits a certificate. */
  export function x509Without(certs: readonly X509Certificate[], used: X509Certificate, acc: readonly X509Certificate[]): readonly X509Certificate[] {
    if ((certs === null)) {
      return reverse(acc);
    } else if (al_equal(x509certificateDer(head(certs)), x509certificateDer(used))) {
      return x509Without(tail(certs), used, acc);
    } else {
      return x509Without(tail(certs), used, cons(head(certs), acc));
    }
  }

  /** Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present. */
  export function x509LeafUsageOk(cert: X509Certificate, clientAuth: boolean): boolean {
    return (
      al_truthy((
        (!al_truthy(x509certificateKeyUsagePresent(cert)))
          ? true
          : x509certificateDigitalSignature(cert)
      ))
        ? x509EkuPermits(cert, clientAuth)
        : null
    );
  }

  /** Parse all certificates in a DER list, failing closed if any is malformed. */
  export function x509ParseList(ders: readonly string[], acc: readonly X509Certificate[]): readonly X509Certificate[] | null {
    if ((ders === null)) {
      return reverse(acc);
    } else {
      const cert = x509ParseCertificate(head(ders));
      if ((cert === null)) {
        return null;
      } else {
        return x509ParseList(tail(ders), cons(cert, acc));
      }
    }
  }

  /** Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms. */
  export function x509ParseRoots(ders: readonly string[], acc: readonly X509Certificate[]): readonly X509Certificate[] {
    if ((ders === null)) {
      return reverse(acc);
    } else {
      const cert = x509ParseCertificate(head(ders));
      return x509ParseRoots(tail(ders), ((cert === null) ? acc : cons(cert, acc)));
    }
  }

  /** Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path. */
  /** @caps !fs-ro */
  export function x509LoadCaArgument(pemOrPath: string): string {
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
  function tlsCertEntriesOk(msg: string, i: bigint, end: bigint): boolean {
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
          ? ((off <= end) ? ((u16BeAt(msg, ext) === 0n) ? tlsCertEntriesOk(msg, off, end) : null) : null)
          : null
      );
    }
  }

  /** Extract leaf DER only from a well-framed server Certificate with an empty request context. */
  export function tlsExtractLeafCert(msg: string): string | null {
    const n = al_len(msg);
    if (((n >= 14n) &&
      (al_at(msg, 4n) === 0n) &&
      (u24BeAt(msg, 5n) === al_wrap((n - 8n))) &&
      al_truthy(tlsCertEntriesOk(msg, 8n, n)))) {
      return al_sub(msg, 11n, al_wrap((11n + u24BeAt(msg, 8n))));
    } else {
      return null;
    }
  }

  /** Collect every DER certificate from a validated TLS Certificate list. */
  // local
  function tlsCertListLoop(msg: string, i: bigint, end: bigint, acc: readonly string[]): readonly string[] {
    if ((i === end)) {
      return reverse(acc);
    } else {
      const n = u24BeAt(msg, i);
      const certEnd = al_wrap((al_wrap((i + 3n)) + n));
      const next = al_wrap((al_wrap((certEnd + 2n)) + u16BeAt(msg, certEnd)));
      return tlsCertListLoop(msg, next, end, cons(al_sub(msg, al_wrap((i + 3n)), certEnd), acc));
    }
  }

  /** Extract a complete, nonempty DER chain from a framed TLS Certificate message. */
  export function tlsExtractCertChain(msg: string): readonly string[] | null {
    const n = al_len(msg);
    if (((n >= 14n) &&
      (al_at(msg, 4n) === 0n) &&
      (u24BeAt(msg, 5n) === al_wrap((n - 8n))) &&
      al_truthy(tlsCertEntriesOk(msg, 8n, n)))) {
      const out = tlsCertListLoop(msg, 8n, n, null);
      if ((out === null)) {
        return null;
      } else {
        return out;
      }
    } else {
      return null;
    }
  }

}

