# [Alien pure view (python) | 42 fns, 4 structs | 3 effectful]
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_tls_asn1

# export: hostname-ip-literal, x509-endpoint-match, x509-hostname-match, pem-parse-certs, pem-load-system-ca, pem-parse-ec-key, x509-self-check, x509publickey, make-x509publickey, x509publickey-kind, x509publickey-key, x509publickey-exponent, x509certificate, x509certificate-tbs, x509certificate-sig-alg, x509certificate-signature, x509certificate-common-name, x509certificate-san-dns-names, x509certificate-san-ip-names, x509certificate-san-present, x509certificate-public-key, tls-extract-cert-ed25519-pub, x509-cert-pubkey, decimal-at, x509-now-seconds, x509-time-valid, x509pathres, make-x509pathres, x509pathres-ok, x509pathres-budget, x509-max-sig-checks, x509-issuer-eligible, x509-eku-permits, x509-without, x509-leaf-usage-ok, x509-parse-list, x509-parse-roots, x509-load-ca-argument, tls-extract-leaf-cert, tls-extract-cert-chain, x509extensions

import acr_net

import acr_tls_crypto

import result as r

import pem as pem

import x509 as x509

import x509_crypto as xcrypto

import x509_ext as xext

import x509_pqc as pqc

# Parse an IPv4 or IPv6 literal (allowing RFC 3986 brackets around IPv6) into 4 or 16 raw bytes, or nil.
# local
def acr_tls_asn1__parse_ip_literal(s: str) -> str | None:
    n = al_len(s)
    if ((n >= 2) and al_num_eq(al_at(s, 0), 91) and al_num_eq(al_at(s, al_wrap((n - 1))), 93)):
        __xar_m = xext.x509_parse_ip_bytes(al_sub(s, 1, al_wrap((n - 1))))
        if False:
            if al_num_eq(al_len(raw), 16):
                return raw
            else:
                return None
        elif False:
            return None
        else:
            return None
    else:
        __xar_m = xext.x509_parse_ip_bytes(s)
        if False:
            return raw
        elif False:
            return None
        else:
            return None

# Return true when s is an IPv4 or IPv6 literal (including bracketed IPv6).
def acr_tls_asn1__hostname_ip_literal(s: str) -> bool:
    return al_bool((not (acr_tls_asn1__parse_ip_literal(s) is None)))

# Match one RFC 6125 IP identity by canonical 4- or 16-byte equality.
# local
def acr_tls_asn1__hostname_ip_pattern_match(host: str, pattern: str) -> bool:
    hb = acr_tls_asn1__parse_ip_literal(host)
    pb = acr_tls_asn1__parse_ip_literal(pattern)
    return (al_bool((not (hb is None))) and (al_bool((not (pb is None))) and al_equal(hb, pb)))

# Match a DNS host against any presented dNSName SAN identity via x509_ext.
# local
def acr_tls_asn1__hostname_dns_any_match(host: str, names: list[str]) -> bool:
    return (
        al_or(
            xext.x509_match_hostname(head(names), host),
            lambda: acr_tls_asn1__hostname_dns_any_match(host, tail(names))
        )
        if (not (names is None))
        else None
    )

# Match an IP literal against any presented iPAddress SAN identity.
# local
def acr_tls_asn1__hostname_ip_any_match(host: str, names: list[str]) -> bool:
    return (
        al_or(
            acr_tls_asn1__hostname_ip_pattern_match(host, head(names)),
            lambda: acr_tls_asn1__hostname_ip_any_match(host, tail(names))
        )
        if (not (names is None))
        else None
    )

# Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4.
def acr_tls_asn1__x509_endpoint_match(host: str, san_dns: list[str], san_ips: list[str], common_name: str, san_present: bool) -> bool:
    if al_truthy(acr_tls_asn1__hostname_ip_literal(host)):
        return acr_tls_asn1__hostname_ip_any_match(host, san_ips)
    elif al_truthy(san_present):
        return acr_tls_asn1__hostname_dns_any_match(host, san_dns)
    else:
        return xext.x509_match_hostname(common_name, host)

# Match a host against SAN identities, falling back to CN only when SAN is absent.
def acr_tls_asn1__x509_hostname_match(host: str, san_names: list[str], common_name: str, san_present: bool) -> bool:
    if al_truthy(acr_tls_asn1__hostname_ip_literal(host)):
        return (acr_tls_asn1__hostname_ip_any_match(host, san_names) if al_truthy(san_present) else None)
    elif al_truthy(san_present):
        return acr_tls_asn1__hostname_dns_any_match(host, san_names)
    else:
        return xext.x509_match_hostname(common_name, host)

# Collect DER bytes of all CERTIFICATE blocks from decoded PEM blocks in order.
# local
def acr_tls_asn1__collect_cert_blocks(blks: list[pem.Pemblock], acc: list[str]) -> list[str]:
    if (blks is None):
        return reverse(acc)
    elif al_equal(pem.pemblock_label(head(blks)), "CERTIFICATE"):
        return acr_tls_asn1__collect_cert_blocks(tail(blks), cons(pem.pemblock_bytes(head(blks)), acc))
    else:
        return acr_tls_asn1__collect_cert_blocks(tail(blks), acc)

# Extract every CERTIFICATE PEM block into raw DER byte strings (empty list on malformed PEM).
def acr_tls_asn1__pem_parse_certs(pem_text: str) -> list[str]:
    __xar_m = pem.pem_decode_all(pem_text)
    if False:
        return acr_tls_asn1__collect_cert_blocks(blks, None)
    elif False:
        return None
    else:
        return None

# Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
# !caps: (!fs-ro !try)
def acr_tls_asn1__pem_load_system_ca() -> str:
    first = xa_try((lambda : read_file("/etc/ssl/certs/ca-certificates.crt")))
    if al_eq(al_at(first, 0), sym("ok")):
        return al_at(first, 1)
    else:
        second = xa_try((lambda : read_file("/etc/pki/tls/certs/ca-bundle.crt")))
        if al_eq(al_at(second, 0), sym("ok")):
            return al_at(second, 1)
        else:
            return ""

# Convert a parsed x509/X509PrivateKey into the TLS key pair ('p256/'ed25519/'mldsaNN . raw-secret).
# local
def acr_tls_asn1__map_private_key(k: x509.X509privatekey) -> tuple[str, str] | None:
    __xar_m = k
    if False:
        return cons(sym("p256"), d)
    elif False:
        return cons(sym("ed25519"), seed)
    elif False:
        if al_num_eq(al_len(pqc.mldsaprivkey_seed(mk)), 32):
            return cons(pqc.mldsa_kind(pqc.mldsaprivkey_level(mk)), pqc.mldsaprivkey_seed(mk))
        else:
            return None
    elif False:
        return None
    else:
        return None

# Find the first PEM block matching label (for multi-block bundles containing certs + key).
# local
def acr_tls_asn1__find_pem_block(blks: list[pem.Pemblock], label: str) -> pem.Pemblock | None:
    if (blks is None):
        return None
    elif al_equal(pem.pemblock_label(head(blks)), label):
        return head(blks)
    else:
        return acr_tls_asn1__find_pem_block(tail(blks), label)

# Parse a single PEM block through x509/pkcs8-parse-pem, rejecting encrypted/legacy headers.
# local
def acr_tls_asn1__parse_key_block(blk: pem.Pemblock | None) -> tuple[str, str] | None:
    if ((blk is None) or (not (pem.pemblock_headers(blk) is None))):
        return None
    else:
        __xar_m = pem.pem_encode(pem.pemblock_label(blk), pem.pemblock_bytes(blk))
        if False:
            return None
        elif False:
            __xar_m_2 = x509.pkcs8_parse_pem(one_pem)
            if False:
                return acr_tls_asn1__map_private_key(k)
            elif False:
                return None
            else:
                return None
        else:
            return None

# Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
# (P-256, Ed25519 or seed-bearing ML-DSA). Returns (cons 'p256 d), (cons 'ed25519 seed) or
# (cons 'mldsa44/'mldsa65/'mldsa87 seed), or nil for anything else.
def acr_tls_asn1__pem_parse_ec_key(pem_text: str) -> tuple[str, str] | None:
    __xar_m = pem.pem_decode_all(pem_text)
    if False:
        return None
    elif False:
        ec = acr_tls_asn1__find_pem_block(blks, "EC PRIVATE KEY")
        if (not (ec is None)):
            return acr_tls_asn1__parse_key_block(ec)
        else:
            return acr_tls_asn1__parse_key_block(acr_tls_asn1__find_pem_block(blks, "PRIVATE KEY"))
    else:
        return None

# Public-key material decoded from SubjectPublicKeyInfo.
@dataclass(frozen=True)
class AcrTlsAsn1__X509PublicKey:
    kind: str
    key: str
    exponent: int

# Parsed extension summary exposed for TLS self-checks and adapter compatibility.
@dataclass(frozen=True)
class AcrTlsAsn1__X509Extensions:
    san_dns_names: list[str]
    san_ip_names: list[str]
    san_present: bool
    is_ca: bool
    path_len: int
    key_usage_present: bool
    key_cert_sign: bool
    digital_signature: bool
    eku_server_auth: bool
    eku_client_auth: bool

# Parsed certificate fields required by TLS path and endpoint validation.
@dataclass(frozen=True)
class AcrTlsAsn1__X509Certificate:
    der: str
    tbs: str
    sig_alg: str
    signature: str
    issuer: str
    subject: str
    not_before: int
    not_after: int
    common_name: str
    san_dns_names: list[str]
    san_ip_names: list[str]
    san_present: bool
    is_ca: bool
    path_len: int
    key_usage_present: bool
    key_cert_sign: bool
    digital_signature: bool
    eku_server_auth: bool
    public_key: AcrTlsAsn1__X509PublicKey
    eku_client_auth: bool

# Map x509_ext SigAlg into the TLS certificate signature algorithm symbol (requiring SHA-256 PSS params).
# local
def acr_tls_asn1__map_sig_alg(sa: xext.Sigalg) -> str | None:
    k = xext.sigalg_kind(sa)
    if (al_eq(k, sym("ed25519")) or
        al_eq(k, sym("ecdsa-sha256")) or
        al_eq(k, sym("rsa-sha256")) or
        al_eq(k, sym("mldsa44")) or
        al_eq(k, sym("mldsa65")) or
        al_eq(k, sym("mldsa87"))):
        return k
    elif al_eq(k, sym("rsa-pss")):
        pp = xext.sigalg_pss(sa)
        if ((not (pp is None)) and
            al_eq(xext.pssparams_hash_alg(pp), sym("sha256")) and
            al_eq(xext.pssparams_mgf_hash(pp), sym("sha256")) and
            al_num_eq(xext.pssparams_salt_len(pp), 32)):
            return sym("rsa-pss-sha256")
        else:
            return None
    else:
        return None

# Convert a positive BigInt modulus into big-endian bytes of exact byte width nlen.
# local
def acr_tls_asn1__rsa_mod_bytes(n: int, bits: int) -> str | None:
    nb = al_wrap((al_wrap((bits + 7)) // 8))
    if ((nb < 256) or (nb > 512)):
        return None
    else:
        __xar_m = xcrypto.uint_to_bytes_be(n, nb)
        if False:
            return None
        elif False:
            if (al_num_eq(al_len(raw), nb) and (al_at(raw, 0) >= 128)):
                return raw
            else:
                return None
        else:
            return None

# Map x509_ext X509PublicKey into TLS X509PublicKey, enforcing uncompressed P-256 and 2048..4096-bit RSA.
# local
def acr_tls_asn1__map_spki(pk: xext.X509publickey) -> AcrTlsAsn1__X509PublicKey | None:
    __xar_m = pk
    if False:
        if al_num_eq(al_len(k), 32):
            return acr_tls_asn1__make_x509publickey(sym("ed25519"), k, 0)
        else:
            return None
    elif False:
        if (al_eq(curve, sym("p256")) and (not (p256_decode_public(pt) is None))):
            return acr_tls_asn1__make_x509publickey(sym("p256"), pt, 0)
        else:
            return None
    elif False:
        if ((e < 3) or (e > 4294967295)):
            return None
        else:
            ei = f64_to_int(f64(e))
            nb = acr_tls_asn1__rsa_mod_bytes(n, bits)
            if ((nb is None) or al_num_eq((ei & 1), 0)):
                return None
            else:
                return acr_tls_asn1__make_x509publickey(sym("rsa"), nb, ei)
    elif False:
        return None
    elif False:
        if al_num_eq(al_len(k), pqc.mldsa_pk_len(lvl)):
            return acr_tls_asn1__make_x509publickey(pqc.mldsa_kind(lvl), k, 0)
        else:
            return None
    elif False:
        return None
    else:
        return None

# True when oid appears in eku-oids (or oid-eku-any is present).
# local
def acr_tls_asn1__eku_has_oid(oids: list[str], want: str) -> bool:
    if (oids is None):
        return None
    elif (al_equal(head(oids), want) or al_equal(head(oids), xext.oid_eku_any())):
        return True
    else:
        return acr_tls_asn1__eku_has_oid(tail(oids), want)

# Fail closed on any critical extension that acr_tls does not enforce (only BC, KU, EKU, SAN are enforced).
# local
def acr_tls_asn1__has_unhandled_critical_ext(exts: list[xext.Rawextension]) -> bool:
    if (exts is None):
        return None
    else:
        e = head(exts)
        oid = xext.rawextension_oid(e)
        if (al_truthy(xext.rawextension_critical_p(e)) and
            (not (al_equal(oid, xext.oid_ext_basic_constraints()) or
                al_equal(oid, xext.oid_ext_key_usage()) or
                al_equal(oid, xext.oid_ext_eku()) or
                al_equal(oid, xext.oid_ext_san())))):
            return True
        else:
            return acr_tls_asn1__has_unhandled_critical_ext(tail(exts))

# Parse an X.509 DER certificate via lib/x509.aln and project it into X509Certificate.
# local
def acr_tls_asn1__x509_parse_certificate(der: str) -> AcrTlsAsn1__X509Certificate | None:
    __xar_m = x509.x509_parse_der(der)
    if False:
        return None
    elif False:
        kind = acr_tls_asn1__map_sig_alg(xext.x509cert_sig_alg(c))
        key = acr_tls_asn1__map_spki(xext.x509cert_spki(c))
        nb = xext.x509cert_not_before_unix(c)
        na = xext.x509cert_not_after_unix(c)
        ext = xext.x509cert_extensions(c)
        nc = xext.x509extensions_name_constraints(ext)
        mldsa_ku_bad = (lambda __xar_m_2: (
            (
                al_bool((not al_truthy(pqc.mldsa_ku_allowed_p(xext.x509extensions_key_usage_bits(ext)))))
                if al_truthy(xext.x509extensions_has_key_usage_p(ext))
                else None
            )
            if False
            else None
        ))(xext.x509cert_spki(c))
        if ((kind is None) or
            (key is None) or
            (nb < 0) or
            (na < 0) or
            (nb > na) or
            al_truthy(mldsa_ku_bad) or
            al_truthy(xext.nameconstraints_present_p(nc)) or
            al_truthy(acr_tls_asn1__has_unhandled_critical_ext(xext.x509extensions_all_extensions(ext)))):
            return None
        else:
            san = xext.x509extensions_san(ext)
            bc = xext.x509extensions_basic_constraints(ext)
            ekus = xext.x509extensions_eku_oids(ext)
            eku_any = al_bool((ekus is None))
            cn_opt = xext.x509_name_cn(xext.x509cert_subject(c))
            return acr_tls_asn1__make_x509certificate(
                der,
                xext.x509cert_tbs_der(c),
                kind,
                xext.x509cert_sig_bytes(c),
                xext.x509name_raw_der(xext.x509cert_issuer(c)),
                xext.x509name_raw_der(xext.x509cert_subject(c)),
                nb,
                na,
                ("" if (cn_opt is None) else cn_opt),
                xext.subjectaltname_dns_names(san),
                xext.subjectaltname_ip_strings(san),
                xext.subjectaltname_present_p(san),
                xext.basicconstraints_ca_p(bc),
                (
                    xext.basicconstraints_path_len(bc)
                    if al_truthy(xext.basicconstraints_has_path_len_p(bc))
                    else -1
                ),
                xext.x509extensions_has_key_usage_p(ext),
                xext.x509_has_key_usage_p(c, xext.ku_key_cert_sign()),
                xext.x509_has_key_usage_p(c, xext.ku_digital_signature()),
                (eku_any if al_truthy(eku_any) else acr_tls_asn1__eku_has_oid(ekus, xext.oid_eku_server_auth())),
                key,
                (eku_any if al_truthy(eku_any) else acr_tls_asn1__eku_has_oid(ekus, xext.oid_eku_client_auth()))
            )
    else:
        return None

# Extract Ed25519 32-byte public key structurally from an X.509 DER certificate via lib/x509.aln.
def acr_tls_asn1__tls_extract_cert_ed25519_pub(cert_der: str) -> str | None:
    __xar_m = x509.x509_parse_der(cert_der)
    if False:
        return None
    elif False:
        __xar_m_2 = xext.x509cert_spki(c)
        if False:
            if al_num_eq(al_len(k), 32):
                return k
            else:
                return None
        else:
            return None
    else:
        return None

# Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
def acr_tls_asn1__x509_cert_pubkey(cert_der: str) -> str | None:
    return acr_tls_asn1__tls_extract_cert_ed25519_pub(cert_der)

# Wrap a raw BasicConstraints extnValue byte list inside an Extensions SEQUENCE and parse via x509_ext.
# local
def acr_tls_asn1__x509_bc_probe(bytes: list[int], acc: list[str]) -> xext.Basicconstraints | None:
    if (bytes is None):
        val = bytes_concat(reverse(acc))
        ext = (bytes_byte(48) + bytes_byte(al_wrap((7 + al_len(val)))) + bytes_byte(6) + bytes_byte(3) + bytes_byte(85) + bytes_byte(29) + bytes_byte(19) + bytes_byte(4) + bytes_byte(al_len(val)) + val)
        seq = (bytes_byte(48) + bytes_byte(al_len(ext)) + ext)
        __xar_m = xext.parse_extensions_der(seq, 0, al_len(seq), xext.x509_default_limits(), True)
        if False:
            return xext.x509extensions_basic_constraints(ex)
        elif False:
            return None
        else:
            return None
    else:
        return acr_tls_asn1__x509_bc_probe(tail(bytes), cons(bytes_byte(head(bytes)), acc))

# A CA certificate stub valid from nb through na, for validity-window checks.
# local
def acr_tls_asn1__x509_window_cert(nb: int, na: int) -> AcrTlsAsn1__X509Certificate:
    return acr_tls_asn1__make_x509certificate(
        "",
        "",
        sym("none"),
        "",
        "",
        "",
        nb,
        na,
        "",
        None,
        None,
        None,
        True,
        -1,
        None,
        None,
        None,
        True,
        acr_tls_asn1__make_x509publickey(sym("none"), "", 0),
        True
    )

# Regression checks for strict BasicConstraints DER, RFC 6125 DNS identities, dotted-quad IPv6 literals and the
# certificate validity window under the trailing epoch clock.
def acr_tls_asn1__x509_self_check() -> bool:
    empty = acr_tls_asn1__x509_bc_probe([48, 0], None)
    ca = acr_tls_asn1__x509_bc_probe([48, 3, 1, 1, 255], None)
    ca0 = acr_tls_asn1__x509_bc_probe([48, 6, 1, 1, 255, 2, 1, 0], None)
    v6 = acr_tls_asn1__parse_ip_literal("::ffff:127.0.0.1")
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            (
                                                                                                                                                al_bool((not al_truthy(acr_tls_asn1__x509_issuer_valid(acr_tls_asn1__x509_window_cert(0, 999), 1000))))
                                                                                                                                                if al_truthy(acr_tls_asn1__x509_issuer_valid(acr_tls_asn1__x509_window_cert(0, 1000), 1000))
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if (not al_truthy(acr_tls_asn1__x509_issuer_valid(acr_tls_asn1__x509_window_cert(1002, 2000), 1000)))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_truthy(acr_tls_asn1__x509_issuer_valid(acr_tls_asn1__x509_window_cert(1001, 2000), 1000))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if (acr_tls_asn1__parse_ip_literal("[1.2.3.4]") is None)
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if (acr_tls_asn1__parse_ip_literal("::ffff:1.2.3.4:5") is None)
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if (acr_tls_asn1__parse_ip_literal("1:2:3:4:5:6:7:1.2.3.4") is None)
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if (acr_tls_asn1__parse_ip_literal("::ffff:127.0.0.256") is None)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_equal(acr_tls_asn1__parse_ip_literal("[::1.2.3.4]"), acr_tls_asn1__parse_ip_literal("::102:304"))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if (not (acr_tls_asn1__parse_ip_literal("[::1.2.3.4]") is None))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_equal(v6, acr_tls_asn1__parse_ip_literal("0:0:0:0:0:ffff:7f00:1"))
                                                                                                            else None
                                                                                                        )
                                                                                                        if (not (v6 is None))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xext.x509_match_hostname("*.example.com.", "a.example.com"))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xext.x509_match_hostname("www.example.com", "www.example.com."))
                                                                                                else None
                                                                                            )
                                                                                            if (not al_truthy(xext.x509_match_hostname("www.example.com", "www.example.com..")))
                                                                                            else None
                                                                                        )
                                                                                        if (not al_truthy(xext.x509_match_hostname("127.0.0.1.", "127.0.0.1.")))
                                                                                        else None
                                                                                    )
                                                                                    if (not al_truthy(xext.x509_match_hostname("*.*.com", "a.b.com")))
                                                                                    else None
                                                                                )
                                                                                if (not al_truthy(xext.x509_match_hostname("*..com", "a..com")))
                                                                                else None
                                                                            )
                                                                            if (not al_truthy(xext.x509_match_hostname("*.com", "bank.com")))
                                                                            else None
                                                                        )
                                                                        if (not al_truthy(xext.x509_match_hostname("*.com.", "bank.com.")))
                                                                        else None
                                                                    )
                                                                    if (acr_tls_asn1__x509_bc_probe([48, 3, 4, 1, 0], None) is None)
                                                                    else None
                                                                )
                                                                if (acr_tls_asn1__x509_bc_probe([48, 8, 1, 1, 255, 2, 1, 0, 5, 0], None) is None)
                                                                else None
                                                            )
                                                            if (acr_tls_asn1__x509_bc_probe([48, 5, 1, 1, 255, 255, 255], None) is None)
                                                            else None
                                                        )
                                                        if (acr_tls_asn1__x509_bc_probe([48, 4, 1, 2, 255, 255], None) is None)
                                                        else None
                                                    )
                                                    if (acr_tls_asn1__x509_bc_probe([48, 3, 1, 1, 1], None) is None)
                                                    else None
                                                )
                                                if (acr_tls_asn1__x509_bc_probe([48, 2, 255, 255], None) is None)
                                                else None
                                            )
                                            if al_num_eq(xext.basicconstraints_path_len(ca0), 0)
                                            else None
                                        )
                                        if al_truthy(xext.basicconstraints_has_path_len_p(ca0))
                                        else None
                                    )
                                    if al_truthy(xext.basicconstraints_ca_p(ca0))
                                    else None
                                )
                                if (not (ca0 is None))
                                else None
                            )
                            if (not al_truthy(xext.basicconstraints_has_path_len_p(ca)))
                            else None
                        )
                        if al_truthy(xext.basicconstraints_ca_p(ca))
                        else None
                    )
                    if (not (ca is None))
                    else None
                )
                if (not al_truthy(xext.basicconstraints_has_path_len_p(empty)))
                else None
            )
            if (not al_truthy(xext.basicconstraints_ca_p(empty)))
            else None
        )
        if (not (empty is None))
        else None
    )

# Parse a decimal integer beginning at off, stopping at the first nondigit.
def acr_tls_asn1__decimal_at(s: str, off: int, v: int) -> int:
    if (off >= al_len(s)):
        return v
    else:
        c = al_at(s, off)
        if ((c >= 48) and (c <= 57)):
            return acr_tls_asn1__decimal_at(s, al_wrap((off + 1)), al_wrap((al_wrap((v * 10)) + al_wrap((c - 48)))))
        else:
            return v

# Obtain current Unix epoch seconds via CLOCK_REALTIME (Linux vDSO under --acr, clock_gettime / OS PAL elsewhere);
# returns -1 on error so certificate and ticket validity checks fail closed.
# !caps: !io
def acr_tls_asn1__x509_now_seconds() -> int:
    return sys_wall_seconds()

# Whole seconds of slack for cross-process certificate issuance within the same clock tick.
# local
def acr_tls_asn1__x509_clock_slack() -> int:
    return 1

# Return t if now is a valid non-negative Unix timestamp and cert's validity period contains [now, now + slack]
# (notAfter keeps the strict lower bound). Negative clock error sentinel (-1) fails closed even for notBefore == 0.
def acr_tls_asn1__x509_time_valid(cert: AcrTlsAsn1__X509Certificate, now: int) -> bool:
    return (
        al_bool((now >= 0)) and
        (
            al_bool((al_wrap((now + acr_tls_asn1__x509_clock_slack())) >= acr_tls_asn1__x509certificate_not_before(cert))) and
            al_bool((now <= acr_tls_asn1__x509certificate_not_after(cert)))
        )
    )

# Require current validity and CA/keyCertSign constraints for an issuing certificate.
# local
def acr_tls_asn1__x509_issuer_valid(cert: AcrTlsAsn1__X509Certificate, now: int) -> bool:
    return (
        (
            (
                True
                if (not al_truthy(acr_tls_asn1__x509certificate_key_usage_present(cert)))
                else acr_tls_asn1__x509certificate_key_cert_sign(cert)
            )
            if al_truthy(acr_tls_asn1__x509certificate_is_ca(cert))
            else None
        )
        if al_truthy(acr_tls_asn1__x509_time_valid(cert, now))
        else None
    )

# Outcome of one path search: ok when a trusted path was found, budget the signature-verification
# allowance left, so an exhaustive search can never cost more checks than it started with.
@dataclass(frozen=True)
class AcrTlsAsn1__X509PathRes:
    ok: bool
    budget: int

# Signature verifications one chain validation may spend in total (matching Go's crypto/x509 budget).
# Colliding CA candidates would otherwise make path building factorial in the chain length.
def acr_tls_asn1__x509_max_sig_checks() -> int:
    return 100

# Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint.
def acr_tls_asn1__x509_issuer_eligible(cert: AcrTlsAsn1__X509Certificate, issuer: AcrTlsAsn1__X509Certificate, now: int, ca_below: int) -> bool:
    return (
        (
            (
                al_bool((acr_tls_asn1__x509certificate_path_len(issuer) < 0)) or
                al_bool((ca_below <= acr_tls_asn1__x509certificate_path_len(issuer)))
            )
            if al_truthy(acr_tls_asn1__x509_issuer_valid(issuer, now))
            else None
        )
        if al_equal(acr_tls_asn1__x509certificate_issuer(cert), acr_tls_asn1__x509certificate_subject(issuer))
        else None
    )

# EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent).
def acr_tls_asn1__x509_eku_permits(cert: AcrTlsAsn1__X509Certificate, client_auth: bool) -> bool:
    if al_truthy(client_auth):
        return acr_tls_asn1__x509certificate_eku_client_auth(cert)
    else:
        return acr_tls_asn1__x509certificate_eku_server_auth(cert)

# Drop every intermediate whose DER equals used, so a path never revisits a certificate.
def acr_tls_asn1__x509_without(certs: list[AcrTlsAsn1__X509Certificate], used: AcrTlsAsn1__X509Certificate, acc: list[AcrTlsAsn1__X509Certificate]) -> list[AcrTlsAsn1__X509Certificate]:
    if (certs is None):
        return reverse(acc)
    elif al_equal(acr_tls_asn1__x509certificate_der(head(certs)), acr_tls_asn1__x509certificate_der(used)):
        return acr_tls_asn1__x509_without(tail(certs), used, acc)
    else:
        return acr_tls_asn1__x509_without(tail(certs), used, cons(head(certs), acc))

# Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present.
def acr_tls_asn1__x509_leaf_usage_ok(cert: AcrTlsAsn1__X509Certificate, client_auth: bool) -> bool:
    return (
        acr_tls_asn1__x509_eku_permits(cert, client_auth)
        if al_truthy((
            True
            if (not al_truthy(acr_tls_asn1__x509certificate_key_usage_present(cert)))
            else acr_tls_asn1__x509certificate_digital_signature(cert)
        ))
        else None
    )

# Parse all certificates in a DER list, failing closed if any is malformed.
def acr_tls_asn1__x509_parse_list(ders: list[str], acc: list[AcrTlsAsn1__X509Certificate]) -> list[AcrTlsAsn1__X509Certificate] | None:
    if (ders is None):
        return reverse(acc)
    else:
        cert = acr_tls_asn1__x509_parse_certificate(head(ders))
        if (cert is None):
            return None
        else:
            return acr_tls_asn1__x509_parse_list(tail(ders), cons(cert, acc))

# Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms.
def acr_tls_asn1__x509_parse_roots(ders: list[str], acc: list[AcrTlsAsn1__X509Certificate]) -> list[AcrTlsAsn1__X509Certificate]:
    if (ders is None):
        return reverse(acc)
    else:
        cert = acr_tls_asn1__x509_parse_certificate(head(ders))
        return acr_tls_asn1__x509_parse_roots(tail(ders), (acc if (cert is None) else cons(cert, acc)))

# Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path.
# !caps: !fs-ro
def acr_tls_asn1__x509_load_ca_argument(pem_or_path: str) -> str:
    if al_num_eq(al_len(pem_or_path), 0):
        return ""
    elif (string_find(pem_or_path, "-----BEGIN CERTIFICATE-----", 0) >= 0):
        return pem_or_path
    else:
        return read_file(pem_or_path)

# Check each CertificateEntry length without treating the chain as PKI trust. This client requests
# no status_request or SCT, so any CertificateEntry extension is unsolicited and rejected (RFC 8446 4.4.2).
# local
def acr_tls_asn1__tls_cert_entries_ok(msg: str, i: int, end: int) -> bool:
    if al_num_eq(i, end):
        return True
    elif (al_wrap((i + 5)) > end):
        return None
    else:
        n = u24_be_at(msg, i)
        ext = al_wrap((al_wrap((i + 3)) + n))
        off = al_wrap((ext + 2))
        return (
            (
                (
                    acr_tls_asn1__tls_cert_entries_ok(msg, off, end)
                    if al_num_eq(u16_be_at(msg, ext), 0)
                    else None
                )
                if (off <= end)
                else None
            )
            if (n > 0)
            else None
        )

# Extract leaf DER only from a well-framed server Certificate with an empty request context.
def acr_tls_asn1__tls_extract_leaf_cert(msg: str) -> str | None:
    n = al_len(msg)
    if ((n >= 14) and
        al_num_eq(al_at(msg, 4), 0) and
        al_num_eq(u24_be_at(msg, 5), al_wrap((n - 8))) and
        al_truthy(acr_tls_asn1__tls_cert_entries_ok(msg, 8, n))):
        return al_sub(msg, 11, al_wrap((11 + u24_be_at(msg, 8))))
    else:
        return None

# Collect every DER certificate from a validated TLS Certificate list.
# local
def acr_tls_asn1__tls_cert_list_loop(msg: str, i: int, end: int, acc: list[str]) -> list[str]:
    if al_num_eq(i, end):
        return reverse(acc)
    else:
        n = u24_be_at(msg, i)
        cert_end = al_wrap((al_wrap((i + 3)) + n))
        next = al_wrap((al_wrap((cert_end + 2)) + u16_be_at(msg, cert_end)))
        return acr_tls_asn1__tls_cert_list_loop(msg, next, end, cons(al_sub(msg, al_wrap((i + 3)), cert_end), acc))

# Extract a complete, nonempty DER chain from a framed TLS Certificate message.
def acr_tls_asn1__tls_extract_cert_chain(msg: str) -> list[str] | None:
    n = al_len(msg)
    if ((n >= 14) and
        al_num_eq(al_at(msg, 4), 0) and
        al_num_eq(u24_be_at(msg, 5), al_wrap((n - 8))) and
        al_truthy(acr_tls_asn1__tls_cert_entries_ok(msg, 8, n))):
        out = acr_tls_asn1__tls_cert_list_loop(msg, 8, n, None)
        if (out is None):
            return None
        else:
            return out
    else:
        return None

