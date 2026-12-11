// [Alien pure view (go) | 42 fns, 4 structs | 3 effectful]
package acr_tls_asn1

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case int:
		return int64(v)
	case float64:
		return int64(v)
	case string:
		var n int64
		neg := false
		i := 0
		if i < len(v) && v[i] == '-' { neg = true; i++ }
		for ; i < len(v) && v[i] >= '0' && v[i] <= '9'; i++ { n = n*10 + int64(v[i]-'0') }
		if neg { return -n }
		return n
	default:
		return 0
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alSliceHeadOpt[T any](xs []T) *T {
	if len(xs) == 0 { return nil }
	v := xs[0]
	return &v
}

// Alien `int` is an exact integer; this Go view spells it as 64-bit AlInt: int arithmetic is checked and
// panics past the int64 range, and an integer literal beyond it is a compile error.
type AlInt = int64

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

// Parse an IPv4 or IPv6 literal (allowing RFC 3986 brackets around IPv6) into 4 or 16 raw bytes, or nil.
// local
func parseIpLiteral(s string) *string {
	n := alLen(s)
	if ((n >= 2) && (alAt(s, 0) == 91) && (alAt(s, alWrap((n - 1))) == 93)) {
		_ = xext.x509ParseIpBytes(alSub(s, 1, alWrap((n - 1))))
		if false {
			if (alLen(raw) == 16) {
				return raw
			} else {
				panic("non-exhaustive")
			}
		}
		if false {
			return nil
		}
		panic("non-exhaustive")
	} else {
		_ = xext.x509ParseIpBytes(s)
		if false {
			return raw
		}
		if false {
			return nil
		}
		panic("non-exhaustive")
	}
}

// Return true when s is an IPv4 or IPv6 literal (including bracketed IPv6).
func hostnameIpLiteral(s string) bool {
	return (!(parseIpLiteral(s) == nil))
}

// Match one RFC 6125 IP identity by canonical 4- or 16-byte equality.
// local
func hostnameIpPatternMatch(host string, pattern string) bool {
	hb := parseIpLiteral(host)
	pb := parseIpLiteral(pattern)
	return ((!(hb == nil)) && (!(pb == nil)) && alEqual(hb, pb))
}

// Match a DNS host against any presented dNSName SAN identity via x509_ext.
// local
func hostnameDnsAnyMatch(host string, names []string) bool {
	return ((!(names == nil)) &&
		(alTruthy(xext.x509MatchHostname(alHead(names), host)) ||
			alTruthy(hostnameDnsAnyMatch(host, alTail(names)))))
}

// Match an IP literal against any presented iPAddress SAN identity.
// local
func hostnameIpAnyMatch(host string, names []string) bool {
	return ((!(names == nil)) &&
		(alTruthy(hostnameIpPatternMatch(host, alHead(names))) ||
			alTruthy(hostnameIpAnyMatch(host, alTail(names)))))
}

// Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4.
func x509EndpointMatch(host string, sanDns []string, sanIps []string, commonName string, sanPresent bool) bool {
	if alTruthy(hostnameIpLiteral(host)) {
		return hostnameIpAnyMatch(host, sanIps)
	} else if alTruthy(sanPresent) {
		return hostnameDnsAnyMatch(host, sanDns)
	} else {
		return xext.x509MatchHostname(commonName, host)
	}
}

// Match a host against SAN identities, falling back to CN only when SAN is absent.
func x509HostnameMatch(host string, sanNames []string, commonName string, sanPresent bool) bool {
	if alTruthy(hostnameIpLiteral(host)) {
		return (alTruthy(sanPresent) && alTruthy(hostnameIpAnyMatch(host, sanNames)))
	} else if alTruthy(sanPresent) {
		return hostnameDnsAnyMatch(host, sanNames)
	} else {
		return xext.x509MatchHostname(commonName, host)
	}
}

// Collect DER bytes of all CERTIFICATE blocks from decoded PEM blocks in order.
// local
func collectCertBlocks(blks []pem.Pemblock, acc []string) []string {
	if (blks == nil) {
		return reverse(acc)
	} else if alEqual(pem.pemblockLabel(alHead(blks)), "CERTIFICATE") {
		return collectCertBlocks(alTail(blks), alCons(pem.pemblockBytes(alHead(blks)), acc))
	} else {
		return collectCertBlocks(alTail(blks), acc)
	}
}

// Extract every CERTIFICATE PEM block into raw DER byte strings (empty list on malformed PEM).
func pemParseCerts(pemText string) []string {
	_ = pem.pemDecodeAll(pemText)
	if false {
		return collectCertBlocks(blks, nil)
	}
	if false {
		return nil
	}
	panic("non-exhaustive")
}

// Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
// !caps: (!fs-ro !try)
func pemLoadSystemCa() string {
	first := xaTry(
		func() any {
			return readFile("/etc/ssl/certs/ca-certificates.crt")
		},
	)
	if alEq(alAt(first, 0), alSym("ok")) {
		return alAt(first, 1)
	} else {
		second := xaTry(
			func() any {
				return readFile("/etc/pki/tls/certs/ca-bundle.crt")
			},
		)
		if alEq(alAt(second, 0), alSym("ok")) {
			return alAt(second, 1)
		} else {
			return ""
		}
	}
}

// Convert a parsed x509/X509PrivateKey into the TLS key pair ('p256/'ed25519/'mldsaNN . raw-secret).
// local
func mapPrivateKey(k x509.X509privatekey) *struct{ Head AlSym; Tail string } {
	_ = k
	if false {
		return alCons(alSym("p256"), d)
	}
	if false {
		return alCons(alSym("ed25519"), seed)
	}
	if false {
		if (alLen(pqc.mldsaprivkeySeed(mk)) == 32) {
			return alCons(pqc.mldsaKind(pqc.mldsaprivkeyLevel(mk)), pqc.mldsaprivkeySeed(mk))
		} else {
			panic("non-exhaustive")
		}
	}
	if false {
		return nil
	}
	panic("non-exhaustive")
}

// Find the first PEM block matching label (for multi-block bundles containing certs + key).
// local
func findPemBlock(blks []pem.Pemblock, label string) *pem.Pemblock {
	if (blks == nil) {
		return nil
	} else if alEqual(pem.pemblockLabel(alHead(blks)), label) {
		return alSliceHeadOpt(blks)
	} else {
		return findPemBlock(alTail(blks), label)
	}
}

// Parse a single PEM block through x509/pkcs8-parse-pem, rejecting encrypted/legacy headers.
// local
func parseKeyBlock(blk *pem.Pemblock) *struct{ Head AlSym; Tail string } {
	if ((blk == nil) || (!(pem.pemblockHeaders(blk) == nil))) {
		return nil
	} else {
		_ = pem.pemEncode(pem.pemblockLabel(blk), pem.pemblockBytes(blk))
		if false {
			return nil
		}
		if false {
			_ = x509.pkcs8ParsePem(onePem)
			if false {
				return mapPrivateKey(k)
			}
			if false {
				return nil
			}
			panic("non-exhaustive")
		}
		panic("non-exhaustive")
	}
}

// Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
// (P-256, Ed25519 or seed-bearing ML-DSA). Returns (cons 'p256 d), (cons 'ed25519 seed) or
// (cons 'mldsa44/'mldsa65/'mldsa87 seed), or nil for anything else.
func pemParseEcKey(pemText string) *struct{ Head AlSym; Tail string } {
	_ = pem.pemDecodeAll(pemText)
	if false {
		return nil
	}
	if false {
		ec := findPemBlock(blks, "EC PRIVATE KEY")
		if (!(ec == nil)) {
			return parseKeyBlock(ec)
		} else {
			return parseKeyBlock(findPemBlock(blks, "PRIVATE KEY"))
		}
	}
	panic("non-exhaustive")
}

// Public-key material decoded from SubjectPublicKeyInfo.
type X509PublicKey struct {
	Kind AlSym
	Key string
	Exponent int64
}

func makeX509publickey(kind AlSym, key string, exponent int64) X509PublicKey {
	return X509PublicKey{Kind: kind, Key: key, Exponent: exponent}
}

// Parsed extension summary exposed for TLS self-checks and adapter compatibility.
type X509Extensions struct {
	SanDnsNames []string
	SanIpNames []string
	SanPresent bool
	IsCa bool
	PathLen int64
	KeyUsagePresent bool
	KeyCertSign bool
	DigitalSignature bool
	EkuServerAuth bool
	EkuClientAuth bool
}

func makeX509extensions(sanDnsNames []string, sanIpNames []string, sanPresent bool, isCa bool, pathLen int64, keyUsagePresent bool, keyCertSign bool, digitalSignature bool, ekuServerAuth bool, ekuClientAuth bool) X509Extensions {
	return X509Extensions{SanDnsNames: sanDnsNames, SanIpNames: sanIpNames, SanPresent: sanPresent, IsCa: isCa, PathLen: pathLen, KeyUsagePresent: keyUsagePresent, KeyCertSign: keyCertSign, DigitalSignature: digitalSignature, EkuServerAuth: ekuServerAuth, EkuClientAuth: ekuClientAuth}
}

// Parsed certificate fields required by TLS path and endpoint validation.
type X509Certificate struct {
	Der string
	Tbs string
	SigAlg AlSym
	Signature string
	Issuer string
	Subject string
	NotBefore int64
	NotAfter int64
	CommonName string
	SanDnsNames []string
	SanIpNames []string
	SanPresent bool
	IsCa bool
	PathLen int64
	KeyUsagePresent bool
	KeyCertSign bool
	DigitalSignature bool
	EkuServerAuth bool
	PublicKey X509PublicKey
	EkuClientAuth bool
}

func makeX509certificate(der string, tbs string, sigAlg AlSym, signature string, issuer string, subject string, notBefore int64, notAfter int64, commonName string, sanDnsNames []string, sanIpNames []string, sanPresent bool, isCa bool, pathLen int64, keyUsagePresent bool, keyCertSign bool, digitalSignature bool, ekuServerAuth bool, publicKey X509PublicKey, ekuClientAuth bool) X509Certificate {
	return X509Certificate{Der: der, Tbs: tbs, SigAlg: sigAlg, Signature: signature, Issuer: issuer, Subject: subject, NotBefore: notBefore, NotAfter: notAfter, CommonName: commonName, SanDnsNames: sanDnsNames, SanIpNames: sanIpNames, SanPresent: sanPresent, IsCa: isCa, PathLen: pathLen, KeyUsagePresent: keyUsagePresent, KeyCertSign: keyCertSign, DigitalSignature: digitalSignature, EkuServerAuth: ekuServerAuth, PublicKey: publicKey, EkuClientAuth: ekuClientAuth}
}

// Map x509_ext SigAlg into the TLS certificate signature algorithm symbol (requiring SHA-256 PSS params).
// local
func mapSigAlg(sa xext.Sigalg) *AlSym {
	k := xext.sigalgKind(sa)
	if (alEq(k, alSym("ed25519")) ||
		alEq(k, alSym("ecdsa-sha256")) ||
		alEq(k, alSym("rsa-sha256")) ||
		alEq(k, alSym("mldsa44")) ||
		alEq(k, alSym("mldsa65")) ||
		alEq(k, alSym("mldsa87"))) {
		return k
	} else if alEq(k, alSym("rsa-pss")) {
		pp := xext.sigalgPss(sa)
		if ((!(pp == nil)) &&
			alEq(xext.pssparamsHashAlg(pp), alSym("sha256")) &&
			alEq(xext.pssparamsMgfHash(pp), alSym("sha256")) &&
			(xext.pssparamsSaltLen(pp) == 32)) {
			return alSym("rsa-pss-sha256")
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Convert a positive BigInt modulus into big-endian bytes of exact byte width nlen.
// local
func rsaModBytes(n AlInt, bits int64) *string {
	nb := alWrap(alDiv(alWrap((bits + 7)), 8))
	if ((nb < 256) || (nb > 512)) {
		return nil
	} else {
		_ = xcrypto.uintToBytesBe(n, nb)
		if false {
			return nil
		}
		if false {
			if ((alLen(raw) == nb) && (alAt(raw, 0) >= 128)) {
				return raw
			} else {
				panic("non-exhaustive")
			}
		}
		panic("non-exhaustive")
	}
}

// Map x509_ext X509PublicKey into TLS X509PublicKey, enforcing uncompressed P-256 and 2048..4096-bit RSA.
// local
func mapSpki(pk xext.X509publickey) *X509PublicKey {
	_ = pk
	if false {
		if (alLen(k) == 32) {
			return makeX509publickey(alSym("ed25519"), k, 0)
		} else {
			panic("non-exhaustive")
		}
	}
	if false {
		if (alEq(curve, alSym("p256")) && (!(p256DecodePublic(pt) == nil))) {
			return makeX509publickey(alSym("p256"), pt, 0)
		} else {
			panic("non-exhaustive")
		}
	}
	if false {
		if ((e < 3) || (e > 4294967295)) {
			return nil
		} else {
			ei := alInt(f64(e))
			nb := rsaModBytes(n, bits)
			if ((nb == nil) || ((ei & 1) == 0)) {
				return nil
			} else {
				return makeX509publickey(alSym("rsa"), nb, ei)
			}
		}
	}
	if false {
		return nil
	}
	if false {
		if (alLen(k) == pqc.mldsaPkLen(lvl)) {
			return makeX509publickey(pqc.mldsaKind(lvl), k, 0)
		} else {
			panic("non-exhaustive")
		}
	}
	if false {
		return nil
	}
	panic("non-exhaustive")
}

// True when oid appears in eku-oids (or oid-eku-any is present).
// local
func ekuHasOid(oids []string, want string) bool {
	if (oids == nil) {
		return nil
	} else if (alEqual(alHead(oids), want) || alEqual(alHead(oids), xext.oidEkuAny())) {
		return true
	} else {
		return ekuHasOid(alTail(oids), want)
	}
}

// Fail closed on any critical extension that acr_tls does not enforce (only BC, KU, EKU, SAN are enforced).
// local
func hasUnhandledCriticalExt(exts []xext.Rawextension) bool {
	if (exts == nil) {
		return nil
	} else {
		e := alHead(exts)
		oid := xext.rawextensionOid(e)
		if (alTruthy(xext.rawextensionCriticalP(e)) &&
			(!(alEqual(oid, xext.oidExtBasicConstraints()) ||
				alEqual(oid, xext.oidExtKeyUsage()) ||
				alEqual(oid, xext.oidExtEku()) ||
				alEqual(oid, xext.oidExtSan())))) {
			return true
		} else {
			return hasUnhandledCriticalExt(alTail(exts))
		}
	}
}

// Parse an X.509 DER certificate via lib/x509.aln and project it into X509Certificate.
// local
func x509ParseCertificate(der string) *X509Certificate {
	_ = x509.x509ParseDer(der)
	if false {
		return nil
	}
	if false {
		kind := mapSigAlg(xext.x509certSigAlg(c))
		key := mapSpki(xext.x509certSpki(c))
		nb := xext.x509certNotBeforeUnix(c)
		na := xext.x509certNotAfterUnix(c)
		ext := xext.x509certExtensions(c)
		nc := xext.x509extensionsNameConstraints(ext)
		mldsaKuBad := func() any {
			_ = xext.x509certSpki(c)
			if false {
				return alAnd(
					xext.x509extensionsHasKeyUsageP(ext),
					func() any {
						return (!alTruthy(pqc.mldsaKuAllowedP(xext.x509extensionsKeyUsageBits(ext))))
					},
				)
			}
			return nil
		}()
		if ((kind == nil) ||
			(key == nil) ||
			(nb < 0) ||
			(na < 0) ||
			(nb > na) ||
			alTruthy(mldsaKuBad) ||
			alTruthy(xext.nameconstraintsPresentP(nc)) ||
			alTruthy(hasUnhandledCriticalExt(xext.x509extensionsAllExtensions(ext)))) {
			return nil
		} else {
			san := xext.x509extensionsSan(ext)
			bc := xext.x509extensionsBasicConstraints(ext)
			ekus := xext.x509extensionsEkuOids(ext)
			ekuAny := (ekus == nil)
			cnOpt := xext.x509NameCn(xext.x509certSubject(c))
			return makeX509certificate(
				der,
				xext.x509certTbsDer(c),
				kind,
				xext.x509certSigBytes(c),
				xext.x509nameRawDer(xext.x509certIssuer(c)),
				xext.x509nameRawDer(xext.x509certSubject(c)),
				nb,
				na,
				func() any { if (cnOpt == nil) { return "" }; return cnOpt }(),
				xext.subjectaltnameDnsNames(san),
				xext.subjectaltnameIpStrings(san),
				xext.subjectaltnamePresentP(san),
				xext.basicconstraintsCaP(bc),
				func() any { if alTruthy(xext.basicconstraintsHasPathLenP(bc)) { return xext.basicconstraintsPathLen(bc) }; return -1 }(),
				xext.x509extensionsHasKeyUsageP(ext),
				xext.x509HasKeyUsageP(c, xext.kuKeyCertSign()),
				xext.x509HasKeyUsageP(c, xext.kuDigitalSignature()),
				alOr(ekuAny, func() any { return ekuHasOid(ekus, xext.oidEkuServerAuth()) }),
				key,
				alOr(ekuAny, func() any { return ekuHasOid(ekus, xext.oidEkuClientAuth()) }),
			)
		}
	}
	panic("non-exhaustive")
}

// Extract Ed25519 32-byte public key structurally from an X.509 DER certificate via lib/x509.aln.
func tlsExtractCertEd25519Pub(certDer string) *string {
	_ = x509.x509ParseDer(certDer)
	if false {
		return nil
	}
	if false {
		_ = xext.x509certSpki(c)
		if false {
			if (alLen(k) == 32) {
				return k
			} else {
				panic("non-exhaustive")
			}
		}
		return nil
	}
	panic("non-exhaustive")
}

// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
func x509CertPubkey(certDer string) *string {
	return tlsExtractCertEd25519Pub(certDer)
}

// Wrap a raw BasicConstraints extnValue byte list inside an Extensions SEQUENCE and parse via x509_ext.
// local
func x509BcProbe(bytes []int64, acc []string) *xext.Basicconstraints {
	if (bytes == nil) {
		val := bytesConcat(reverse(acc))
		ext := alCat(bytesByte(48), bytesByte(alWrap((7 + alLen(val)))), bytesByte(6), bytesByte(3), bytesByte(85), bytesByte(29), bytesByte(19), bytesByte(4), bytesByte(alLen(val)), val)
		seq := alCat(bytesByte(48), bytesByte(alLen(ext)), ext)
		_ = xext.parseExtensionsDer(seq, 0, alLen(seq), xext.x509DefaultLimits(), true)
		if false {
			return xext.x509extensionsBasicConstraints(ex)
		}
		if false {
			return nil
		}
		panic("non-exhaustive")
	} else {
		return x509BcProbe(alTail(bytes), alCons(bytesByte(alHead(bytes)), acc))
	}
}

// A CA certificate stub valid from nb through na, for validity-window checks.
// local
func x509WindowCert(nb int64, na int64) X509Certificate {
	return makeX509certificate(
		"",
		"",
		alSym("none"),
		"",
		"",
		"",
		nb,
		na,
		"",
		nil,
		nil,
		nil,
		true,
		-1,
		nil,
		nil,
		nil,
		true,
		makeX509publickey(alSym("none"), "", 0),
		true,
	)
}

// Regression checks for strict BasicConstraints DER, RFC 6125 DNS identities, dotted-quad IPv6 literals and the
// certificate validity window under the trailing epoch clock.
func x509SelfCheck() bool {
	empty := x509BcProbe([]any{48, 0}, nil)
	ca := x509BcProbe([]any{48, 3, 1, 1, 255}, nil)
	ca0 := x509BcProbe([]any{48, 6, 1, 1, 255, 2, 1, 0}, nil)
	v6 := parseIpLiteral("::ffff:127.0.0.1")
	return ((!(empty == nil)) &&
		(!alTruthy(xext.basicconstraintsCaP(empty))) &&
		(!alTruthy(xext.basicconstraintsHasPathLenP(empty))) &&
		(!(ca == nil)) &&
		alTruthy(xext.basicconstraintsCaP(ca)) &&
		(!alTruthy(xext.basicconstraintsHasPathLenP(ca))) &&
		(!(ca0 == nil)) &&
		alTruthy(xext.basicconstraintsCaP(ca0)) &&
		alTruthy(xext.basicconstraintsHasPathLenP(ca0)) &&
		(xext.basicconstraintsPathLen(ca0) == 0) &&
		(x509BcProbe([]any{48, 2, 255, 255}, nil) == nil) &&
		(x509BcProbe([]any{48, 3, 1, 1, 1}, nil) == nil) &&
		(x509BcProbe([]any{48, 4, 1, 2, 255, 255}, nil) == nil) &&
		(x509BcProbe([]any{48, 5, 1, 1, 255, 255, 255}, nil) == nil) &&
		(x509BcProbe([]any{48, 8, 1, 1, 255, 2, 1, 0, 5, 0}, nil) == nil) &&
		(x509BcProbe([]any{48, 3, 4, 1, 0}, nil) == nil) &&
		(!(alTruthy(xext.x509MatchHostname("*.com.", "bank.com.")))) &&
		(!(alTruthy(xext.x509MatchHostname("*.com", "bank.com")))) &&
		(!(alTruthy(xext.x509MatchHostname("*..com", "a..com")))) &&
		(!(alTruthy(xext.x509MatchHostname("*.*.com", "a.b.com")))) &&
		(!(alTruthy(xext.x509MatchHostname("127.0.0.1.", "127.0.0.1.")))) &&
		(!(alTruthy(xext.x509MatchHostname("www.example.com", "www.example.com..")))) &&
		alTruthy(xext.x509MatchHostname("www.example.com", "www.example.com.")) &&
		alTruthy(xext.x509MatchHostname("*.example.com.", "a.example.com")) &&
		(!(v6 == nil)) &&
		alEqual(v6, parseIpLiteral("0:0:0:0:0:ffff:7f00:1")) &&
		(!(parseIpLiteral("[::1.2.3.4]") == nil)) &&
		alEqual(parseIpLiteral("[::1.2.3.4]"), parseIpLiteral("::102:304")) &&
		(parseIpLiteral("::ffff:127.0.0.256") == nil) &&
		(parseIpLiteral("1:2:3:4:5:6:7:1.2.3.4") == nil) &&
		(parseIpLiteral("::ffff:1.2.3.4:5") == nil) &&
		(parseIpLiteral("[1.2.3.4]") == nil) &&
		alTruthy(x509IssuerValid(x509WindowCert(1001, 2000), 1000)) &&
		(!(alTruthy(x509IssuerValid(x509WindowCert(1002, 2000), 1000)))) &&
		alTruthy(x509IssuerValid(x509WindowCert(0, 1000), 1000)) &&
		(!(alTruthy(x509IssuerValid(x509WindowCert(0, 999), 1000)))))
}

// Parse a decimal integer beginning at off, stopping at the first nondigit.
func decimalAt(s string, off int64, v int64) int64 {
	if (off >= alLen(s)) {
		return v
	} else {
		c := alAt(s, off)
		if ((c >= 48) && (c <= 57)) {
			return decimalAt(s, alWrap((off + 1)), alWrap((alWrap((v * 10)) + alWrap((c - 48)))))
		} else {
			return v
		}
	}
}

// Obtain current Unix epoch seconds via CLOCK_REALTIME (Linux vDSO under --acr, clock_gettime / OS PAL elsewhere);
// returns -1 on error so certificate and ticket validity checks fail closed.
// !caps: !io
func x509NowSeconds() int64 {
	return sysWallSeconds()
}

// Whole seconds of slack for cross-process certificate issuance within the same clock tick.
// local
func x509ClockSlack() int64 {
	return 1
}

// Return t if now is a valid non-negative Unix timestamp and cert's validity period contains [now, now + slack]
// (notAfter keeps the strict lower bound). Negative clock error sentinel (-1) fails closed even for notBefore == 0.
func x509TimeValid(cert X509Certificate, now int64) bool {
	return ((now >= 0) &&
		(alWrap((now + x509ClockSlack())) >= x509certificateNotBefore(cert)) &&
		(now <= x509certificateNotAfter(cert)))
}

// Require current validity and CA/keyCertSign constraints for an issuing certificate.
// local
func x509IssuerValid(cert X509Certificate, now int64) bool {
	return (alTruthy(x509TimeValid(cert, now)) &&
		alTruthy(x509certificateIsCa(cert)) &&
		((!alTruthy(x509certificateKeyUsagePresent(cert))) ||
			alTruthy(x509certificateKeyCertSign(cert))))
}

// Outcome of one path search: ok when a trusted path was found, budget the signature-verification
// allowance left, so an exhaustive search can never cost more checks than it started with.
type X509PathRes struct {
	Ok bool
	Budget int64
}

func makeX509pathres(ok bool, budget int64) X509PathRes {
	return X509PathRes{Ok: ok, Budget: budget}
}

// Signature verifications one chain validation may spend in total (matching Go's crypto/x509 budget).
// Colliding CA candidates would otherwise make path building factorial in the chain length.
func x509MaxSigChecks() int64 {
	return 100
}

// Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint.
func x509IssuerEligible(cert X509Certificate, issuer X509Certificate, now int64, caBelow int64) bool {
	return (alEqual(x509certificateIssuer(cert), x509certificateSubject(issuer)) &&
		alTruthy(x509IssuerValid(issuer, now)) &&
		((x509certificatePathLen(issuer) < 0) || (caBelow <= x509certificatePathLen(issuer))))
}

// EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent).
func x509EkuPermits(cert X509Certificate, clientAuth bool) bool {
	if alTruthy(clientAuth) {
		return x509certificateEkuClientAuth(cert)
	} else {
		return x509certificateEkuServerAuth(cert)
	}
}

// Drop every intermediate whose DER equals used, so a path never revisits a certificate.
func x509Without(certs []X509Certificate, used X509Certificate, acc []X509Certificate) []X509Certificate {
	if (certs == nil) {
		return reverse(acc)
	} else if alEqual(x509certificateDer(alHead(certs)), x509certificateDer(used)) {
		return x509Without(alTail(certs), used, acc)
	} else {
		return x509Without(alTail(certs), used, alCons(alHead(certs), acc))
	}
}

// Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present.
func x509LeafUsageOk(cert X509Certificate, clientAuth bool) bool {
	return (((!alTruthy(x509certificateKeyUsagePresent(cert))) ||
			alTruthy(x509certificateDigitalSignature(cert))) &&
		alTruthy(x509EkuPermits(cert, clientAuth)))
}

// Parse all certificates in a DER list, failing closed if any is malformed.
func x509ParseList(ders []string, acc []X509Certificate) *[]X509Certificate {
	if (ders == nil) {
		return reverse(acc)
	} else {
		cert := x509ParseCertificate(alHead(ders))
		if (cert == nil) {
			return nil
		} else {
			return x509ParseList(alTail(ders), alCons(cert, acc))
		}
	}
}

// Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms.
func x509ParseRoots(ders []string, acc []X509Certificate) []X509Certificate {
	if (ders == nil) {
		return reverse(acc)
	} else {
		cert := x509ParseCertificate(alHead(ders))
		return x509ParseRoots(
			alTail(ders),
			func() any { if (cert == nil) { return acc }; return alCons(cert, acc) }(),
		)
	}
}

// Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path.
// !caps: !fs-ro
func x509LoadCaArgument(pemOrPath string) string {
	if (alLen(pemOrPath) == 0) {
		return ""
	} else if (stringFind(pemOrPath, "-----BEGIN CERTIFICATE-----", 0) >= 0) {
		return pemOrPath
	} else {
		return readFile(pemOrPath)
	}
}

// Check each CertificateEntry length without treating the chain as PKI trust. This client requests
// no status_request or SCT, so any CertificateEntry extension is unsolicited and rejected (RFC 8446 4.4.2).
// local
func tlsCertEntriesOk(msg string, i int64, end int64) bool {
	if (i == end) {
		return true
	} else if (alWrap((i + 5)) > end) {
		return nil
	} else {
		n := u24BeAt(msg, i)
		ext := alWrap((alWrap((i + 3)) + n))
		off := alWrap((ext + 2))
		return ((n > 0) &&
			(off <= end) &&
			(u16BeAt(msg, ext) == 0) &&
			alTruthy(tlsCertEntriesOk(msg, off, end)))
	}
}

// Extract leaf DER only from a well-framed server Certificate with an empty request context.
func tlsExtractLeafCert(msg string) *string {
	n := alLen(msg)
	if ((n >= 14) &&
		(alAt(msg, 4) == 0) &&
		(u24BeAt(msg, 5) == alWrap((n - 8))) &&
		alTruthy(tlsCertEntriesOk(msg, 8, n))) {
		return alSub(msg, 11, alWrap((11 + u24BeAt(msg, 8))))
	} else {
		panic("non-exhaustive")
	}
}

// Collect every DER certificate from a validated TLS Certificate list.
// local
func tlsCertListLoop(msg string, i int64, end int64, acc []string) []string {
	if (i == end) {
		return reverse(acc)
	} else {
		n := u24BeAt(msg, i)
		certEnd := alWrap((alWrap((i + 3)) + n))
		next := alWrap((alWrap((certEnd + 2)) + u16BeAt(msg, certEnd)))
		return tlsCertListLoop(msg, next, end, alCons(alSub(msg, alWrap((i + 3)), certEnd), acc))
	}
}

// Extract a complete, nonempty DER chain from a framed TLS Certificate message.
func tlsExtractCertChain(msg string) *[]string {
	n := alLen(msg)
	if ((n >= 14) &&
		(alAt(msg, 4) == 0) &&
		(u24BeAt(msg, 5) == alWrap((n - 8))) &&
		alTruthy(tlsCertEntriesOk(msg, 8, n))) {
		out := tlsCertListLoop(msg, 8, n, nil)
		if (out == nil) {
			return nil
		} else {
			return out
		}
	} else {
		panic("non-exhaustive")
	}
}

