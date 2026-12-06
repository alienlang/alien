// [Alien pure view (rust) | 166 fns, 3 structs | 54 effectful]
// effects: spawn=3
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;
pub fn al_int_add(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_add(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_sub(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_sub(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_mul(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_mul(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
// Alien `num` is any number: an exact integer or an f64; mixing the two in arithmetic or a comparison panics,
// as Alien raises a type error.
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum AlienNum {
    Int(AlienInt),
    F64(f64),
}
impl From<i32> for AlienNum {
    fn from(x: i32) -> Self {
        AlienNum::Int(x as AlienInt)
    }
}
impl From<i64> for AlienNum {
    fn from(x: i64) -> Self {
        AlienNum::Int(x as AlienInt)
    }
}
impl From<i128> for AlienNum {
    fn from(x: i128) -> Self {
        AlienNum::Int(x)
    }
}
impl From<f64> for AlienNum {
    fn from(x: f64) -> Self {
        AlienNum::F64(x)
    }
}
impl PartialOrd for AlienNum {
    fn partial_cmp(&self, o: &Self) -> Option<std::cmp::Ordering> {
        match (self, o) {
            (AlienNum::Int(a), AlienNum::Int(b)) => a.partial_cmp(b),
            (AlienNum::F64(a), AlienNum::F64(b)) => a.partial_cmp(b),
            _ => panic!("Alien num comparison: cannot mix int and f64"),
        }
    }
}
impl std::fmt::Display for AlienNum {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            AlienNum::Int(v) => write!(f, "{}", v),
            AlienNum::F64(v) => write!(f, "{:?}", v),
        }
    }
}
pub fn al_num_from<T: Into<AlienNum>>(x: T) -> AlienNum {
    x.into()
}
pub fn al_num_arith(a: AlienNum, b: AlienNum, op: char) -> AlienNum {
    match (a, b) {
        (AlienNum::Int(x), AlienNum::Int(y)) => AlienNum::Int(match op { '+' => al_int_add(x, y), '-' => al_int_sub(x, y), _ => al_int_mul(x, y) }),
        (AlienNum::F64(x), AlienNum::F64(y)) => AlienNum::F64(match op { '+' => x + y, '-' => x - y, _ => x * y }),
        _ => panic!("Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)"),
    }
}
pub fn al_num_add(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '+')
}
impl std::ops::Add for AlienNum {
    type Output = AlienNum;
    fn add(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '+')
    }
}
pub fn al_num_sub(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '-')
}
impl std::ops::Sub for AlienNum {
    type Output = AlienNum;
    fn sub(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '-')
    }
}
pub fn al_num_mul(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '*')
}
impl std::ops::Mul for AlienNum {
    type Output = AlienNum;
    fn mul(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '*')
    }
}

// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_tls {
    // export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-gcm-encrypt, aes128-gcm-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-close, acr-tls-close-notify, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

    use acr_net::*;

    use acr_tls_crypto::*;

    use acr_tls_asn1::*;

    use acr_tls_msg::*;

    /// Match a host against SAN identities, falling back to CN only when SAN is absent.
    pub fn acr_tls_hostname_match(host: String, san_names: Vec<String>, common_name: String, san_present: bool) -> bool {
        x509_hostname_match(host, san_names, common_name, san_present)
    }

    /// Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
    pub fn acr_tls_parse_pem(pem: String) -> Vec<String> {
        pem_parse_certs(pem)
    }

    /// Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
    // !caps: (!fs-ro !try)
    pub fn acr_tls_load_system_ca() -> String {
        pem_load_system_ca()
    }

    /// Emit n carry passes over the ten radix-2^25.5 limbs v0..v9 (26 bits for even limbs, 25 for odd; the carry out
    /// of v9 folds into v0 as 2^255 = 19 mod p), then one more v0 -> v1 carry, and pack the limbs into a Field vector.
    // macro
    pub fn fp_reduce_passes(n: Val) -> Val {
        let limb = (|i| {
            string_to_symbol(concat("v", i.to_string()))
        });
        let width = (|i| {
            if (al_mod(i, 2) == 0) {
                26
            } else {
                25
            }
        });
        let mask = (|i| {
            if (al_mod(i, 2) == 0) {
                67108863
            } else {
                33554431
            }
        });
        let add_pass = (|self_, i, acc| {
            if (i >= 10) {
                cons(vec![sym("v0"), vec![sym("fx+"), sym("v0"), vec![sym("fx*"), sym("c"), 19]]], acc)
            } else {
                let v = limb(i);
                let acc1 = (if (i == 0) { acc } else { cons(vec![v, vec![sym("fx+"), v, sym("c")]], acc) });
                let acc2 = cons(vec![sym("c"), vec![sym("fxshr"), v, width(i)]], acc1);
                let acc3 = cons(vec![v, vec![sym("fxand"), v, mask(i)]], acc2);
                self_(self_, (i + 1), acc3)
            }
        });
        let passes = (|self_, p, acc| {
            if (p >= n) {
                acc
            } else {
                self_(self_, (p + 1), add_pass(add_pass, 0, acc))
            }
        });
        let tail_2 = vec![
            vec![sym("v0"), vec![sym("fxand"), sym("v0"), 67108863]],
            vec![sym("v1"), vec![sym("fx+"), sym("v1"), vec![sym("fxshr"), sym("v0"), 26]]]
        ];
        let limbs = (|self_, i, acc| {
            if (i < 0) {
                acc
            } else {
                self_(self_, (i - 1), cons(limb(i), acc))
            }
        });
        let bnds = reverse(
            cons(
                vec![
                    vec![sym("r"), vec![sym("!i64-vec"), 10]],
                    vec![sym("i64-vec-from-list"), cons(sym("list"), limbs(limbs, 9, None))]
                ],
                append(tail_2, passes(passes, 0, None))
            )
        );
        vec![sym("let*"), bnds, sym("r")]
    }

    /// Emit a 10-limb fp-reduce call applying binary op to corresponding limbs of a and b.
    // macro
    pub fn fp_binop_reduce(op: Val, a: Val, b: Val) -> Val {
        let go = (|self_, i, acc| {
            if (i < 0) {
                cons(sym("fp-reduce"), acc)
            } else {
                self_(self_, (i - 1), cons(vec![op, vec![sym("i64-vec-ref"), a, i], vec![sym("i64-vec-ref"), b, i]], acc))
            }
        });
        go(go, 9, None)
    }

    /// Emit a 10-limb fp-reduce call of a - b + 4p, whose limbs (each at least the matching limb of a reduced b)
    /// keep every intermediate limb nonnegative.
    // macro
    pub fn fp_sub_reduce(a: Val, b: Val) -> Val {
        let go = (|self_, i, acc| {
            if (i < 0) {
                cons(sym("fp-reduce"), acc)
            } else {
                self_(self_, (i - 1), cons(
                    vec![
                        sym("fx+"),
                        vec![sym("fx-"), vec![sym("i64-vec-ref"), a, i], vec![sym("i64-vec-ref"), b, i]],
                        (if (i == 0) { 268435380 } else { (if (al_mod(i, 2) == 0) { 268435452 } else { 134217724 }) })
                    ],
                    acc
                ))
            }
        });
        go(go, 9, None)
    }

    /// Emit a 10-limb fp-reduce call scaling each limb of a by constant or scalar k.
    // macro
    pub fn fp_scale_reduce(a: Val, k: Val) -> Val {
        let go = (|self_, i, acc| {
            if (i < 0) {
                cons(sym("fp-reduce"), acc)
            } else {
                self_(self_, (i - 1), cons(vec![sym("fx*"), k, vec![sym("i64-vec-ref"), a, i]], acc))
            }
        });
        go(go, 9, None)
    }

    /// Emit a 10-limb masked selection packed into a Field vector.
    // macro
    pub fn fp_select_limbs(a: Val, b: Val, mask: Val) -> Val {
        let go = (|self_, i, acc| {
            if (i < 0) {
                vec![sym("i64-vec-from-list"), cons(sym("list"), acc)]
            } else {
                self_(self_, (i - 1), cons(vec![sym("fp-select-limb"), a, b, mask, i], acc))
            }
        });
        go(go, 9, None)
    }

    /// Emit the unrolled radix-2^25.5 product. Coefficient k sums a[i]*b[j] over i+j = k plus 19*a[i]*b[j] over
    /// i+j = k+10, doubling a[i] when i and j are both odd (two odd limb weights overshoot their sum by one bit);
    /// 19*b[j] and 2*a[i] are computed once.
    // macro
    pub fn fp_mul_body(a: Val, b: Val) -> Val {
        let lsym = (|pfx, i| {
            string_to_symbol(concat(pfx, i.to_string()))
        });
        let sum_fold = (|self_, acc, xs| {
            if xs.is_none() {
                acc
            } else {
                self_(self_, vec![sym("fx+"), acc, head(xs)], tail(xs))
            }
        });
        let sum_list = (|xs| {
            sum_fold(sum_fold, head(xs), tail(xs))
        });
        let term = (|i, j| {
            vec![
                sym("fx*"),
                (if ((al_mod(i, 2) == 1) && (al_mod(j, 2) == 1)) { lsym("a2_", i) } else { lsym("a", i) }),
                (if ((i + j) >= 10) { lsym("b19_", j) } else { lsym("b", j) })
            ]
        });
        let terms = (|self_, k, i, acc| {
            if (i > 9) {
                reverse(acc)
            } else {
                self_(self_, k, (i + 1), cons(term(i, al_mod(((k - i) + 10), 10)), acc))
            }
        });
        let coeffs = (|self_, k, acc| {
            if (k < 0) {
                acc
            } else {
                self_(self_, (k - 1), cons(sum_list(terms(terms, k, 0, None)), acc))
            }
        });
        let loads = (|self_, i, acc| {
            if (i < 0) {
                acc
            } else {
                self_(self_, (i - 1), cons(
                    vec![lsym("a", i), vec![sym("i64-vec-ref"), a, i]],
                    cons(vec![lsym("b", i), vec![sym("i64-vec-ref"), b, i]], acc)
                ))
            }
        });
        let scaled = (|self_, i, acc| {
            if (i > 9) {
                acc
            } else {
                self_(self_, (i + 1), append(
                    acc,
                    cons(
                        vec![lsym("b19_", i), vec![sym("fx*"), 19, lsym("b", i)]],
                        if (al_mod(i, 2) == 1) {
                            vec![vec![lsym("a2_", i), vec![sym("fx*"), 2, lsym("a", i)]]]
                        } else {
                            None
                        }
                    )
                ))
            }
        });
        let bnds = scaled(scaled, 1, loads(loads, 9, None));
        vec![sym("let*"), bnds, cons(sym("fp-reduce"), coeffs(coeffs, 9, None))]
    }

    /// Emit the unrolled radix-2^25.5 square: each pair i < j counts twice, odd-odd pairs double again and pairs with
    /// i+j >= 10 fold by 19 (so 55 limb products instead of 100).
    // macro
    pub fn fp_square_body(a: Val) -> Val {
        let asym = (|i| {
            string_to_symbol(concat("a", i.to_string()))
        });
        let sum_fold = (|self_, acc, xs| {
            if xs.is_none() {
                acc
            } else {
                self_(self_, vec![sym("fx+"), acc, head(xs)], tail(xs))
            }
        });
        let sum_list = (|xs| {
            sum_fold(sum_fold, head(xs), tail(xs))
        });
        let loads = (|self_, i, acc| {
            if (i < 0) {
                acc
            } else {
                self_(self_, (i - 1), cons(vec![asym(i), vec![sym("i64-vec-ref"), a, i]], acc))
            }
        });
        let term = (|i, j| {
            let f = ((if (i < j) { 2 } else { 1 }) * (if ((al_mod(i, 2) == 1) && (al_mod(j, 2) == 1)) { 2 } else { 1 }) * (if ((i + j) >= 10) { 19 } else { 1 }));
            let prod = vec![sym("fx*"), asym(i), asym(j)];
            if (f == 1) {
                prod
            } else {
                vec![sym("fx*"), f, prod]
            }
        });
        let pairs = (|self_, k, i, acc| {
            if (i > 9) {
                reverse(acc)
            } else {
                let j = al_mod(((k - i) + 10), 10);
                self_(self_, k, (i + 1), (if (i <= j) { cons(term(i, j), acc) } else { acc }))
            }
        });
        let coeffs = (|self_, k, acc| {
            if (k < 0) {
                acc
            } else {
                self_(self_, (k - 1), cons(sum_list(pairs(pairs, k, 0, None)), acc))
            }
        });
        vec![sym("let*"), loads(loads, 9, None), cons(sym("fp-reduce"), coeffs(coeffs, 9, None))]
    }

    /// Carry ten nonnegative limb sums once through every limb (folding 2^255 -> 19) and once more from limb 0 into
    /// limb 1, then materialize one Field vector. Each limb ends within its width except limb 1, which may exceed
    /// 2^25 by less than 2^13; with such inputs every product coefficient stays below 125*2^52 < 2^59, inside the
    /// signed 61-bit fixnum range.
    // local
    fn fp_reduce(v0: i64, v1: i64, v2: i64, v3: i64, v4: i64, v5: i64, v6: i64, v7: i64, v8: i64, v9: i64) -> Field {
        fp_reduce_passes(1)
    }

    /// Add two field elements modulo p.
    // local
    fn fp_add(a: Field, b: Field) -> Field {
        fp_binop_reduce(fx_plus_, a, b)
    }

    /// Subtract two field elements modulo p (adding 4p keeps every limb nonnegative).
    // local
    fn fp_sub(a: Field, b: Field) -> Field {
        fp_sub_reduce(a, b)
    }

    /// Reduced schoolbook product of two reduced elements (see fp-reduce for the coefficient bound).
    // local
    fn fp_mul(a: Field, b: Field) -> Field {
        fp_mul_body(a, b)
    }

    /// Multiply by the public Montgomery coefficient without a full convolution.
    // local
    fn fp_scale(a: Field, k: i64) -> Field {
        fp_scale_reduce(a, k)
    }

    /// Keep the first coordinate for bit zero or the second for bit one, with a mask rather than a branch on
    /// an X25519 scalar bit.
    // local
    fn fp_select(a: Field, b: Field, bit: i64) -> Field {
        let mask = al_wrap((-bit));
        let r: [i64; 10] = fp_select_limbs(a, b, mask);
        r
    }

    /// Square in radix 2^25.5 with a fixed access pattern; the coefficient bound matches fp-mul.
    // local
    fn fp_square(a: Field) -> Field {
        fp_square_body(a)
    }

    /// Repeated squares over a fixed field exponent or addition-chain segment.
    // local
    fn fp_squares(a: Field, count: i64) -> Field {
        if (count == 0) {
            a
        } else {
            fp_squares(fp_square(a), al_wrap((count - 1)))
        }
    }

    /// Compute z^(2^250-1) and z^11, the common chain for inversion and the Ed25519 square root.
    // local
    fn fp_chain250(z: Field) -> (Field, Field) {
        let z2 = fp_square(z);
        let z8 = fp_squares(z2, 2);
        let z9 = fp_mul(z, z8);
        let z11 = fp_mul(z2, z9);
        let p5 = fp_mul(fp_square(z11), z9);
        let p10 = fp_mul(fp_squares(p5, 5), p5);
        let p20 = fp_mul(fp_squares(p10, 10), p10);
        let p40 = fp_mul(fp_squares(p20, 20), p20);
        let p50 = fp_mul(fp_squares(p40, 10), p10);
        let p100 = fp_mul(fp_squares(p50, 50), p50);
        let p200 = fp_mul(fp_squares(p100, 100), p100);
        let p250 = fp_mul(fp_squares(p200, 50), p50);
        cons(p250, z11)
    }

    /// Invert with the fixed exponent p-2. Zero maps to zero for the X25519 ladder.
    // local
    fn fp_inv(z: Field) -> Field {
        let chain = fp_chain250(z);
        fp_mul(fp_squares(head(chain), 5), tail(chain))
    }

    /// Advance the RFC 7748 Montgomery ladder in projective coordinates.
    /// The ladder uses fixed-width field operations and masked swaps on every scalar bit.
    // local
    fn x25519_ladder(scalar: String, u: Field, i: i64, x2: Field, z2: Field, x3: Field, z3: Field, swap: i64) -> String {
        if (i < 0) {
            let x = fp_select(x2, x3, swap);
            let z = fp_select(z2, z3, swap);
            fp_to_bytes(fp_mul(x, fp_inv(z)))
        } else {
            let bit = scalar_bit(scalar, i);
            let s = (swap ^ bit);
            let nx2 = fp_select(x2, x3, s);
            let nz2 = fp_select(z2, z3, s);
            let nx3 = fp_select(x3, x2, s);
            let nz3 = fp_select(z3, z2, s);
            let a = fp_add(nx2, nz2);
            let aa = fp_square(a);
            let b = fp_sub(nx2, nz2);
            let bb = fp_square(b);
            let e = fp_sub(aa, bb);
            let c = fp_add(nx3, nz3);
            let d = fp_sub(nx3, nz3);
            let da = fp_mul(d, a);
            let cb = fp_mul(c, b);
            let sum_2 = fp_add(da, cb);
            let diff = fp_sub(da, cb);
            x25519_ladder(scalar, u, al_wrap((i - 1)), fp_mul(aa, bb), fp_mul(e, fp_add(aa, fp_scale(e, 121665))), fp_square(sum_2), fp_mul(u, fp_square(diff)), bit)
        }
    }

    /// Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
    pub fn x25519_scalarmult(k: String, u: String) -> String {
        if ((!(k.len() == 32)) || (!(u.len() == 32))) {
            panic!("{}", "X25519 requires 32-byte inputs");
        } else {
            let coord = fp_load(u);
            x25519_ladder(x25519_clamp_scalar(k), coord, 254, fp_small(1), fp_small(0), coord, fp_small(1), 0)
        }
    }

    /// X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the fixed-base
    /// comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
    pub fn x25519_base(k: String) -> String {
        if (!(k.len() == 32)) {
            panic!("{}", "X25519 requires 32-byte inputs");
        } else {
            let pt = ed_scalarmult_base(x25519_clamp_scalar(k));
            let y = nth(1, pt);
            let z = nth(2, pt);
            fp_to_bytes(fp_mul(fp_add(z, y), fp_inv(fp_sub(z, y))))
        }
    }

    /// Emit 20-round unrolled ChaCha20 keystream XOR into flat let* locals so state stays in registers.
    // macro
    pub fn chacha20_unrolled_xor64(key: Val, ctr: Val, nonce: Val, data: Val, off: Val) -> Val {
        let xsym = (|i| {
            string_to_symbol(concat("x", i.to_string()))
        });
        let rot32 = (|v, l, r| {
            vec![
                sym("fxand"),
                vec![sym("fxor"), vec![sym("fxshl"), v, l], vec![sym("fxshr"), v, r]],
                4294967295
            ]
        });
        let qr_step = (|a, b, d, l, r, acc| {
            cons(
                vec![d, rot32(d, l, r)],
                cons(
                    vec![d, vec![sym("fxxor"), d, a]],
                    cons(vec![a, vec![sym("fxand"), vec![sym("fx+"), a, b], 4294967295]], acc)
                )
            )
        });
        let qr = (|ia, ib, ic, id, acc| {
            let a = xsym(ia);
            let b = xsym(ib);
            let c = xsym(ic);
            let d = xsym(id);
            qr_step(c, d, b, 7, 25, qr_step(a, b, d, 8, 24, qr_step(c, d, b, 12, 20, qr_step(a, b, d, 16, 16, acc))))
        });
        let dr = (|acc| {
            qr(3, 4, 9, 14, qr(2, 7, 8, 13, qr(1, 6, 11, 12, qr(0, 5, 10, 15, qr(3, 7, 11, 15, qr(2, 6, 10, 14, qr(1, 5, 9, 13, qr(0, 4, 8, 12, acc))))))))
        });
        let rounds = (|self_, n, acc| {
            if (n <= 0) {
                acc
            } else {
                self_(self_, (n - 1), dr(acc))
            }
        });
        let init_bnds = vec![
            vec![sym("k0"), vec![sym("bytes-u32-at"), key, 0]],
            vec![sym("k1"), vec![sym("bytes-u32-at"), key, 4]],
            vec![sym("k2"), vec![sym("bytes-u32-at"), key, 8]],
            vec![sym("k3"), vec![sym("bytes-u32-at"), key, 12]],
            vec![sym("k4"), vec![sym("bytes-u32-at"), key, 16]],
            vec![sym("k5"), vec![sym("bytes-u32-at"), key, 20]],
            vec![sym("k6"), vec![sym("bytes-u32-at"), key, 24]],
            vec![sym("k7"), vec![sym("bytes-u32-at"), key, 28]],
            vec![sym("n0"), vec![sym("bytes-u32-at"), nonce, 0]],
            vec![sym("n1"), vec![sym("bytes-u32-at"), nonce, 4]],
            vec![sym("n2"), vec![sym("bytes-u32-at"), nonce, 8]],
            vec![sym("x0"), 1634760805],
            vec![sym("x1"), 857760878],
            vec![sym("x2"), 2036477234],
            vec![sym("x3"), 1797285236],
            vec![sym("x4"), sym("k0")],
            vec![sym("x5"), sym("k1")],
            vec![sym("x6"), sym("k2")],
            vec![sym("x7"), sym("k3")],
            vec![sym("x8"), sym("k4")],
            vec![sym("x9"), sym("k5")],
            vec![sym("x10"), sym("k6")],
            vec![sym("x11"), sym("k7")],
            vec![sym("x12"), ctr],
            vec![sym("x13"), sym("n0")],
            vec![sym("x14"), sym("n1")],
            vec![sym("x15"), sym("n2")]
        ];
        let inits = vec![
            1634760805,
            857760878,
            2036477234,
            1797285236,
            sym("k0"),
            sym("k1"),
            sym("k2"),
            sym("k3"),
            sym("k4"),
            sym("k5"),
            sym("k6"),
            sym("k7"),
            ctr,
            sym("n0"),
            sym("n1"),
            sym("n2")
        ];
        let out_words = (|self_, i, ys, acc| {
            if ys.is_none() {
                cons(sym("cat"), reverse(acc))
            } else {
                let pos = (if (i == 0) { off } else { vec![sym("fx+"), off, (i * 4)] });
                self_(self_, (i + 1), tail(ys), cons(
                    vec![
                        sym("bytes-u32"),
                        vec![sym("fxxor"), vec![sym("fx+"), xsym(i), head(ys)], vec![sym("bytes-u32-at"), data, pos]]
                    ],
                    acc
                ))
            }
        });
        let all_bnds = reverse(rounds(rounds, 10, reverse(init_bnds)));
        vec![sym("let*"), all_bnds, out_words(out_words, 0, inits, None)]
    }

    /// XOR the 64 bytes at data[off..off+64) with the keystream block for counter ctr. All twenty rounds
    /// are unrolled at compile time into flat locals so the state stays in registers/frame.
    // local
    fn chacha20_xor64(key: String, ctr: i64, nonce: String, data: String, off: i64) -> String {
        chacha20_unrolled_xor64(key, ctr, nonce, data, off)
    }

    /// Produce a block after the caller has checked key, nonce and counter bounds.
    // local
    fn chacha20_block_core(key: String, counter: i64, nonce: String) -> String {
        chacha20_xor64(key, counter, nonce, zero_bytes(64), 0)
    }

    /// Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter.
    // local
    fn chacha20_inputs_ok(key: String, ctr: i64, nonce: String, n: i64) -> bool {
        (
            (key.len() == 32) &&
            (
                (nonce.len() == 12) &&
                ((ctr >= 0) && ((ctr <= 4294967295) && (n <= ((4294967296 - ctr) * 64))))
            )
        )
    }

    /// Produce one 64-byte ChaCha20 block; reject invalid inputs before doing word arithmetic.
    pub fn chacha20_block(key: String, counter: i64, nonce: String) -> String {
        if al_truthy(&(chacha20_inputs_ok(key, counter, nonce, 64))) {
            chacha20_block_core(key, counter, nonce)
        } else {
            panic!("{}", "Invalid ChaCha20 key, nonce or counter");
        }
    }

    /// Encrypt/decrypt data[off..end) in place-read 64-byte blocks, one output string per block, joined once.
    /// Only a final partial block slices its input and keystream.
    // local
    fn chacha20_stream(key: String, ctr: i64, nonce: String, data: String, off: i64, end: i64, acc: Vec<String>) -> String {
        let rem = al_wrap((end - off));
        if (rem <= 0) {
            bytes_concat(reverse(acc))
        } else if (rem >= 64) {
            chacha20_stream(key, al_wrap((ctr + 1)), nonce, data, al_wrap((off + 64)), end, cons(chacha20_xor64(key, ctr, nonce, data, off), acc))
        } else {
            bytes_concat(
                reverse(
                    cons(
                        bytes_xor(
                            (&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                            (&(chacha20_block_core(key, ctr, nonce))[0..rem] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        ),
                        acc
                    )
                )
            )
        }
    }

    /// Encrypt/decrypt a stream without ever reusing block counter zero on overflow.
    pub fn chacha20_encrypt(key: String, counter: i64, nonce: String, plaintext: String) -> String {
        if al_truthy(&(chacha20_inputs_ok(key, counter, nonce, plaintext.len()))) {
            chacha20_stream(key, counter, nonce, plaintext, 0, plaintext.len(), None)
        } else {
            panic!("{}", "Invalid ChaCha20 key, nonce or counter range");
        }
    }

    /// Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s.
    // local
    fn poly1305_finish(key: String, h0: i64, h1: i64, h2: i64, h3: i64, h4: i64) -> String {
        let mask = 67108863;
        let h2_2 = al_wrap((h2 + (h1 >> 26)));
        let h1_2 = (h1 & mask);
        let h3_2 = al_wrap((h3 + (h2_2 >> 26)));
        let h2_3 = (h2_2 & mask);
        let h4_2 = al_wrap((h4 + (h3_2 >> 26)));
        let h3_3 = (h3_2 & mask);
        let h0_2 = al_wrap((h0 + al_wrap(((h4_2 >> 26) * 5))));
        let h4_3 = (h4_2 & mask);
        let h1_3 = al_wrap((h1_2 + (h0_2 >> 26)));
        let h0_3 = (h0_2 & mask);
        let g0 = al_wrap((h0_3 + 5));
        let g1 = al_wrap((h1_3 + (g0 >> 26)));
        let g2 = al_wrap((h2_3 + (g1 >> 26)));
        let g3 = al_wrap((h3_3 + (g2 >> 26)));
        let g4 = al_wrap((al_wrap((h4_3 + (g3 >> 26))) - 67108864));
        let keep = (g4 >> 26);
        let reduce = (keep ^ -1);
        let h0_4 = ((h0_3 & keep) | ((g0 & mask) & reduce));
        let h1_4 = ((h1_3 & keep) | ((g1 & mask) & reduce));
        let h2_4 = ((h2_3 & keep) | ((g2 & mask) & reduce));
        let h3_4 = ((h3_3 & keep) | ((g3 & mask) & reduce));
        let h4_4 = ((h4_3 & keep) | (g4 & reduce));
        let f0 = al_wrap((u32((h0_4 | al_wrap((h1_4 << 26)))) + bytes_u32_at(key, 16)));
        let f1 = al_wrap((al_wrap((u32(((h1_4 >> 6) | al_wrap((h2_4 << 20)))) + bytes_u32_at(key, 20))) + (f0 >> 32)));
        let f2 = al_wrap((al_wrap((u32(((h2_4 >> 12) | al_wrap((h3_4 << 14)))) + bytes_u32_at(key, 24))) + (f1 >> 32)));
        let f3 = al_wrap((al_wrap((u32(((h3_4 >> 18) | al_wrap((h4_4 << 8)))) + bytes_u32_at(key, 28))) + (f2 >> 32)));
        concat(bytes_u32(f0), bytes_u32(f1), bytes_u32(f2), bytes_u32(f3))
    }

    /// Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. Absorbs msg[i..n),
    /// then each (bytes . end) segment, reading full blocks in place. A short final block gets the 0x01
    /// terminator, or in padded mode (the RFC 8439 AEAD layout) zero fill as a full 16-byte block.
    // local
    fn poly1305_loop(key: String, msg: String, i: i64, n: i64, segs: Vec<(String, i64)>, padded: bool, r0: i64, r1: i64, r2: i64, r3: i64, r4: i64, h0: i64, h1: i64, h2: i64, h3: i64, h4: i64) -> String {
        let remaining = al_wrap((n - i));
        if (remaining > 0) {
            let mask = 67108863;
            let full = (if al_truthy(&(padded)) { padded } else { (remaining >= 16) });
            let block = (if (remaining >= 16) { msg } else { (if al_truthy(&(padded)) { concat((&msg[i..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), zero_bytes(16)) } else { concat((&msg[i..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_u64(1), bytes_u64(0)) }) });
            let off = (if (remaining >= 16) { i } else { 0 });
            let hibit = (if al_truthy(&(full)) { 16777216 } else { 0 });
            let h0_2 = al_wrap((h0 + (bytes_u32_at(block, off) & mask)));
            let h1_2 = al_wrap((h1 + ((bytes_u32_at(block, al_wrap((off + 3))) >> 2) & mask)));
            let h2_2 = al_wrap((h2 + ((bytes_u32_at(block, al_wrap((off + 6))) >> 4) & mask)));
            let h3_2 = al_wrap((h3 + ((bytes_u32_at(block, al_wrap((off + 9))) >> 6) & mask)));
            let h4_2 = al_wrap((h4 + al_wrap(((bytes_u32_at(block, al_wrap((off + 12))) >> 8) + hibit))));
            let s1 = al_wrap((r1 * 5));
            let s2 = al_wrap((r2 * 5));
            let s3 = al_wrap((r3 * 5));
            let s4 = al_wrap((r4 * 5));
            let d0 = al_wrap((al_wrap((al_wrap((h0_2 * r0)) + al_wrap((h1_2 * s4)))) + al_wrap((al_wrap((h2_2 * s3)) + al_wrap((al_wrap((h3_2 * s2)) + al_wrap((h4_2 * s1))))))));
            let d1 = al_wrap((al_wrap((al_wrap((h0_2 * r1)) + al_wrap((h1_2 * r0)))) + al_wrap((al_wrap((h2_2 * s4)) + al_wrap((al_wrap((h3_2 * s3)) + al_wrap((h4_2 * s2))))))));
            let d2 = al_wrap((al_wrap((al_wrap((h0_2 * r2)) + al_wrap((h1_2 * r1)))) + al_wrap((al_wrap((h2_2 * r0)) + al_wrap((al_wrap((h3_2 * s4)) + al_wrap((h4_2 * s3))))))));
            let d3 = al_wrap((al_wrap((al_wrap((h0_2 * r3)) + al_wrap((h1_2 * r2)))) + al_wrap((al_wrap((h2_2 * r1)) + al_wrap((al_wrap((h3_2 * r0)) + al_wrap((h4_2 * s4))))))));
            let d4 = al_wrap((al_wrap((al_wrap((h0_2 * r4)) + al_wrap((h1_2 * r3)))) + al_wrap((al_wrap((h2_2 * r2)) + al_wrap((al_wrap((h3_2 * r1)) + al_wrap((h4_2 * r0))))))));
            let d1_2 = al_wrap((d1 + (d0 >> 26)));
            let d2_2 = al_wrap((d2 + (d1_2 >> 26)));
            let d3_2 = al_wrap((d3 + (d2_2 >> 26)));
            let d4_2 = al_wrap((d4 + (d3_2 >> 26)));
            let a0 = al_wrap(((d0 & mask) + al_wrap(((d4_2 >> 26) * 5))));
            poly1305_loop(key, msg, al_wrap((i + 16)), n, segs, padded, r0, r1, r2, r3, r4, (a0 & mask), al_wrap(((d1_2 & mask) + (a0 >> 26))), (d2_2 & mask), (d3_2 & mask), (d4_2 & mask))
        } else if segs.is_none() {
            poly1305_finish(key, h0, h1, h2, h3, h4)
        } else {
            let seg = head(segs);
            poly1305_loop(key, head(seg), 0, tail(seg), tail(segs), padded, r0, r1, r2, r3, r4, h0, h1, h2, h3, h4)
        }
    }

    /// Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs.
    // local
    fn poly1305_run(key: String, msg: String, n: i64, segs: Vec<(String, i64)>, padded: bool) -> String {
        poly1305_loop(key, msg, 0, n, segs, padded, (bytes_u32_at(key, 0) & 67108863), ((bytes_u32_at(key, 3) >> 2) & 67108611), ((bytes_u32_at(key, 6) >> 4) & 67092735), ((bytes_u32_at(key, 9) >> 6) & 66076671), ((bytes_u32_at(key, 12) >> 8) & 1048575), 0, 0, 0, 0, 0)
    }

    /// Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
    pub fn poly1305_mac(key: String, msg: String) -> String {
        if (!(key.len() == 32)) {
            panic!("{}", "Poly1305 requires a 32-byte key");
        } else {
            poly1305_run(key, msg, msg.len(), None, None)
        }
    }

    /// RFC 8439 2.8 tag over pad16(aad) || pad16(ct[0..ct-len)) || len(aad) || len(ct), absorbing every part
    /// in place instead of first concatenating the whole construction.
    // local
    fn aead_tag(poly_key: String, aad: String, ct: String, ct_len: i64) -> String {
        poly1305_run(poly_key, aad, aad.len(), vec![cons(ct, ct_len), cons(concat(bytes_u64(aad.len()), bytes_u64(ct_len)), 16)], true)
    }

    /// AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
    pub fn aead_encrypt(key: String, nonce: String, aad: String, plaintext: String) -> String {
        let poly_key = (&(chacha20_block(key, 0, nonce))[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let ct = chacha20_encrypt(key, 1, nonce, plaintext);
        concat(ct, aead_tag(poly_key, aad, ct, ct.len()))
    }

    /// AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. The tag is checked in constant
    /// time over the ciphertext prefix in place, before any plaintext is produced.
    pub fn aead_decrypt(key: String, nonce: String, aad: String, ciphertext_tag: String) -> Option<String> {
        let total = ciphertext_tag.len();
        if ((total < 16) || (!(al_truthy(&(chacha20_inputs_ok(key, 1, nonce, al_wrap((total - 16)))))))) {
            None
        } else {
            let ct_len = al_wrap((total - 16));
            let poly_key = (&(chacha20_block(key, 0, nonce))[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let expected = aead_tag(poly_key, aad, ciphertext_tag, ct_len);
            if al_truthy(&(bytes_ct_eq(
                (&ciphertext_tag[ct_len..total] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                expected
            ))) {
                chacha20_stream(key, 1, nonce, ciphertext_tag, 0, ct_len, None)
            } else {
                None
            }
        }
    }

    /// Concatenate 16 byte values into one S-box row.
    // local
    fn bytes16(a: i64, b: i64, c: i64, d: i64, e: i64, f: i64, g: i64, h: i64, i: i64, j: i64, k: i64, l: i64, m: i64, n: i64, o: i64, p: i64) -> String {
        concat(bytes_byte(a), bytes_byte(b), bytes_byte(c), bytes_byte(d), bytes_byte(e), bytes_byte(f), bytes_byte(g), bytes_byte(h), bytes_byte(i), bytes_byte(j), bytes_byte(k), bytes_byte(l), bytes_byte(m), bytes_byte(n), bytes_byte(o), bytes_byte(p))
    }

    /// FIPS 197 forward S-box (SubBytes lookup table), indexed by the input byte.
    // local
    fn aes_sbox() -> String {
        bytes_concat(
            vec![
                bytes16(99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118),
                bytes16(202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192),
                bytes16(183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21),
                bytes16(4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117),
                bytes16(9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132),
                bytes16(83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207),
                bytes16(208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168),
                bytes16(81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210),
                bytes16(205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115),
                bytes16(96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219),
                bytes16(224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121),
                bytes16(231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8),
                bytes16(186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138),
                bytes16(112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158),
                bytes16(225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223),
                bytes16(140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22)
            ]
        )
    }

    /// GF(2^8) doubling modulo the AES polynomial x^8+x^4+x^3+x+1, branch-free in the input byte.
    // local
    fn aes_xtime(a: i64) -> i64 {
        ((al_wrap((a << 1)) & 255) ^ (27 & al_wrap((0 - (a >> 7)))))
    }

    /// Eleven AES-128 round keys as 44 little-endian 32-bit words.
    pub type AesKeys = Vec<i64>;

    /// S-box lookup of byte (w >> sh), placed back at bit sh. Bounds-checked byte indexing into the table.
    // local
    fn aes_sub_shift(sbox: String, a: i64, b: i64, c: i64, d: i64) -> i64 {
        ((al_at(sbox, (a & 255)) | al_wrap((al_at(sbox, ((b >> 8) & 255)) << 8))) | (al_wrap((al_at(sbox, ((c >> 16) & 255)) << 16)) | al_wrap((al_at(sbox, (d >> 24)) << 24))))
    }

    /// MixColumns of one little-endian packed column u, then AddRoundKey rk.
    // local
    fn aes_mix_column(u: i64, rk: i64) -> i64 {
        let r1 = (((u >> 8) | al_wrap((u << 24))) & 4294967295);
        let t0 = (u ^ r1);
        let xt = (al_wrap(((t0 & 2139062143) << 1)) ^ al_wrap((((t0 >> 7) & 16843009) * 27)));
        let r2 = (((t0 >> 16) | al_wrap((t0 << 16))) & 4294967295);
        ((xt ^ r1) ^ (r2 ^ rk))
    }

    /// FIPS 197 5.2 key expansion in little-endian words, carrying the previous four words: RotWord is a
    /// one-byte right rotation and Rcon lands in the low byte. Branches depend only on the public index.
    // local
    fn aes128_expand(sbox: String, i: i64, rcon: i64, w0: i64, w1: i64, w2: i64, w3: i64, acc: Vec<i64>) -> Vec<i64> {
        if (i == 44) {
            reverse(acc)
        } else {
            let word0 = ((i & 3) == 0);
            let rot = ((w3 >> 8) | al_wrap(((w3 & 255) << 24)));
            let w = if al_truthy(&(word0)) {
                ((w0 ^ rcon) ^ aes_sub_shift(sbox, rot, rot, rot, rot))
            } else {
                (w0 ^ w3)
            };
            aes128_expand(sbox, al_wrap((i + 1)), (if al_truthy(&(word0)) { aes_xtime(rcon) } else { rcon }), w1, w2, w3, w, cons(w, acc))
        }
    }

    /// Load the 16-byte key as round key 0 and expand the remaining ten round keys into one packed vector.
    // local
    fn aes128_key_schedule(sbox: String, key: String) -> AesKeys {
        let k0 = bytes_u32_at(key, 0);
        let k1 = bytes_u32_at(key, 4);
        let k2 = bytes_u32_at(key, 8);
        let k3 = bytes_u32_at(key, 12);
        let ks = (aes128_expand(sbox, 4, 1, k0, k1, k2, k3, vec![k3, k2, k1, k0])).clone();
        ks
    }

    /// Emit 10-round unrolled AES-128 encryption and XOR with data[off..off+16) in flat let* locals.
    // macro
    pub fn aes128_unrolled_xor(sbox: Val, ks: Val, w0: Val, w1: Val, w2: Val, w3: Val, data: Val, off: Val) -> Val {
        let add_round = (|r, acc| {
            let base = (r * 4);
            cons(
                vec![sym("s3"), sym("t3")],
                cons(
                    vec![sym("s2"), sym("t2")],
                    cons(
                        vec![sym("s1"), sym("t1")],
                        cons(
                            vec![sym("s0"), sym("t0")],
                            cons(
                                vec![
                                    sym("t3"),
                                    vec![
                                        sym("aes-mix-column"),
                                        vec![sym("aes-sub-shift"), sbox, sym("s3"), sym("s0"), sym("s1"), sym("s2")],
                                        vec![sym("i64-vec-ref"), ks, (base + 3)]
                                    ]
                                ],
                                cons(
                                    vec![
                                        sym("t2"),
                                        vec![
                                            sym("aes-mix-column"),
                                            vec![sym("aes-sub-shift"), sbox, sym("s2"), sym("s3"), sym("s0"), sym("s1")],
                                            vec![sym("i64-vec-ref"), ks, (base + 2)]
                                        ]
                                    ],
                                    cons(
                                        vec![
                                            sym("t1"),
                                            vec![
                                                sym("aes-mix-column"),
                                                vec![sym("aes-sub-shift"), sbox, sym("s1"), sym("s2"), sym("s3"), sym("s0")],
                                                vec![sym("i64-vec-ref"), ks, (base + 1)]
                                            ]
                                        ],
                                        cons(
                                            vec![
                                                sym("t0"),
                                                vec![
                                                    sym("aes-mix-column"),
                                                    vec![sym("aes-sub-shift"), sbox, sym("s0"), sym("s1"), sym("s2"), sym("s3")],
                                                    vec![sym("i64-vec-ref"), ks, base]
                                                ]
                                            ],
                                            acc
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        });
        let rounds = (|self_, r, acc| {
            if (r >= 10) {
                acc
            } else {
                self_(self_, (r + 1), add_round(r, acc))
            }
        });
        let init = vec![
            vec![sym("s3"), vec![sym("fxxor"), w3, vec![sym("i64-vec-ref"), ks, 3]]],
            vec![sym("s2"), vec![sym("fxxor"), w2, vec![sym("i64-vec-ref"), ks, 2]]],
            vec![sym("s1"), vec![sym("fxxor"), w1, vec![sym("i64-vec-ref"), ks, 1]]],
            vec![sym("s0"), vec![sym("fxxor"), w0, vec![sym("i64-vec-ref"), ks, 0]]]
        ];
        let final_word = (|a, b, c, d, ki, byte_off| {
            let pos = (if (byte_off == 0) { off } else { vec![sym("fx+"), off, byte_off] });
            vec![
                sym("bytes-u32"),
                vec![
                    sym("fxxor"),
                    vec![sym("fxxor"), vec![sym("aes-sub-shift"), sbox, a, b, c, d], vec![sym("i64-vec-ref"), ks, ki]],
                    vec![sym("bytes-u32-at"), data, pos]
                ]
            ]
        });
        vec![
            sym("let*"),
            reverse(rounds(rounds, 1, init)),
            vec![
                sym("cat"),
                final_word(sym("s0"), sym("s1"), sym("s2"), sym("s3"), 40, 0),
                final_word(sym("s1"), sym("s2"), sym("s3"), sym("s0"), 41, 4),
                final_word(sym("s2"), sym("s3"), sym("s0"), sym("s1"), 42, 8),
                final_word(sym("s3"), sym("s0"), sym("s1"), sym("s2"), 43, 12)
            ]
        ]
    }

    /// Encrypt the little-endian input words w0..w3 under ks and XOR the result with data[off..off+16).
    /// All ten rounds are unrolled at compile time into flat locals so state stays in registers.
    // local
    fn aes_xor_block(sbox: String, ks: AesKeys, w0: i64, w1: i64, w2: i64, w3: i64, data: String, off: i64) -> String {
        aes128_unrolled_xor(sbox, ks, w0, w1, w2, w3, data, off)
    }

    /// Encrypt one 16-byte block.
    // local
    fn aes128_block(sbox: String, ks: AesKeys, input: String) -> String {
        aes_xor_block(sbox, ks, bytes_u32_at(input, 0), bytes_u32_at(input, 4), bytes_u32_at(input, 8), bytes_u32_at(input, 12), zero_bytes(16), 0)
    }

    /// Reverse the byte order of a 32-bit word, converting between little-endian loads and GHASH lanes.
    // local
    fn bswap32(v: i64) -> i64 {
        ((al_wrap(((v & 255) << 24)) | al_wrap(((v & 65280) << 8))) | (((v >> 8) & 65280) | (v >> 24)))
    }

    /// XOR two 16-byte blocks in four 32-bit lanes.
    // local
    fn block16_xor(a: String, b: String) -> String {
        concat(bytes_u32((bytes_u32_at(a, 0) ^ bytes_u32_at(b, 0))), bytes_u32((bytes_u32_at(a, 4) ^ bytes_u32_at(b, 4))), bytes_u32((bytes_u32_at(a, 8) ^ bytes_u32_at(b, 8))), bytes_u32((bytes_u32_at(a, 12) ^ bytes_u32_at(b, 12))))
    }

    /// Carry-less 32x16-bit product (48 bits) of x (split into 3 bit classes mod 3) and y. Branch-free.
    // local
    fn clmul_32x16(xa: i64, xb: i64, xc: i64, y: i64) -> i64 {
        let ya = (y & 37449);
        let yb = (y & 9362);
        let yc = (y & 18724);
        (((((al_wrap((xa * ya)) ^ al_wrap((xb * yc))) ^ al_wrap((xc * yb))) & 40210710958665) | (((al_wrap((xa * yb)) ^ al_wrap((xb * ya))) ^ al_wrap((xc * yc))) & 80421421917330)) | (((al_wrap((xa * yc)) ^ al_wrap((xb * yb))) ^ al_wrap((xc * ya))) & 160842843834660))
    }

    /// Right shift of a 128-bit value by s, for the word whose next higher word is hi.
    // local
    fn shr128_word(hi: i64, lo: i64, s: i64) -> i64 {
        (((lo >> (s & 63)) | al_wrap((hi << (al_wrap((32 - s)) & 63)))) & 4294967295)
    }

    /// Emit branch-free Karatsuba GF(2^128) multiplication of (y xor block) * h into z0..z3, then evaluate body.
    // macro
    pub fn ghash_karatsuba_step(data: Val, off: Val, y0: Val, y1: Val, y2: Val, y3: Val, h0: Val, h1: Val, h2: Val, h3: Val, body: Val) -> Val {
        let psym = (|pfx, name| {
            string_to_symbol(concat(pfx, name))
        });
        let clmul32 = (|pfx, x_expr, y_expr, out0, out1, acc| {
            let vx = psym(pfx, "_x");
            let vy = psym(pfx, "_y");
            let xa = psym(pfx, "_xa");
            let xb = psym(pfx, "_xb");
            let xc = psym(pfx, "_xc");
            let rl = psym(pfx, "_rl");
            let rh = psym(pfx, "_rh");
            cons(
                vec![out1, vec![sym("fxxor"), vec![sym("fxshr"), rh, 16], vec![sym("fxshr"), rl, 32]]],
                cons(
                    vec![out0, vec![sym("fxand"), vec![sym("fxxor"), rl, vec![sym("fxshl"), rh, 16]], 4294967295]],
                    cons(
                        vec![rh, vec![sym("clmul-32x16"), xa, xb, xc, vec![sym("fxshr"), vy, 16]]],
                        cons(
                            vec![rl, vec![sym("clmul-32x16"), xa, xb, xc, vec![sym("fxand"), vy, 65535]]],
                            cons(
                                vec![xc, vec![sym("fxand"), vx, 613566756]],
                                cons(
                                    vec![xb, vec![sym("fxand"), vx, 2454267026]],
                                    cons(
                                        vec![xa, vec![sym("fxand"), vx, 1227133513]],
                                        cons(vec![vy, y_expr], cons(vec![vx, x_expr], acc))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        });
        let clmul64 = (|pfx, u1_e, u0_e, v1_e, v0_e, acc| {
            let u1 = psym(pfx, "_u1");
            let u0 = psym(pfx, "_u0");
            let v1 = psym(pfx, "_v1");
            let v0 = psym(pfx, "_v0");
            let l0 = psym(pfx, "_l0");
            let l1 = psym(pfx, "_l1");
            let hh0 = psym(pfx, "_h0");
            let hh1 = psym(pfx, "_h1");
            let m0 = psym(pfx, "_m0");
            let m1 = psym(pfx, "_m1");
            let acc0 = cons(vec![v0, v0_e], cons(vec![v1, v1_e], cons(vec![u0, u0_e], cons(vec![u1, u1_e], acc))));
            let acc1 = clmul32(concat(pfx, "_l"), u0, v0, l0, l1, acc0);
            let acc2 = clmul32(concat(pfx, "_h"), u1, v1, hh0, hh1, acc1);
            let acc3 = clmul32(concat(pfx, "_m"), vec![sym("fxxor"), u0, u1], vec![sym("fxxor"), v0, v1], m0, m1, acc2);
            cons(
                vec![psym(pfx, "0"), l0],
                cons(
                    vec![psym(pfx, "1"), vec![sym("fxxor"), l1, vec![sym("fxxor"), m0, vec![sym("fxxor"), l0, hh0]]]],
                    cons(
                        vec![psym(pfx, "2"), vec![sym("fxxor"), hh0, vec![sym("fxxor"), m1, vec![sym("fxxor"), l1, hh1]]]],
                        cons(vec![psym(pfx, "3"), hh1], acc3)
                    )
                )
            )
        });
        let init = vec![
            vec![
                sym("a3"),
                vec![
                    sym("fxxor"),
                    y3,
                    vec![sym("bswap32"), vec![sym("bytes-u32-at"), data, vec![sym("fx+"), off, 12]]]
                ]
            ],
            vec![
                sym("a2"),
                vec![
                    sym("fxxor"),
                    y2,
                    vec![sym("bswap32"), vec![sym("bytes-u32-at"), data, vec![sym("fx+"), off, 8]]]
                ]
            ],
            vec![
                sym("a1"),
                vec![
                    sym("fxxor"),
                    y1,
                    vec![sym("bswap32"), vec![sym("bytes-u32-at"), data, vec![sym("fx+"), off, 4]]]
                ]
            ],
            vec![sym("a0"), vec![sym("fxxor"), y0, vec![sym("bswap32"), vec![sym("bytes-u32-at"), data, off]]]]
        ];
        let after_muls = clmul64("pm", vec![sym("fxxor"), sym("a0"), sym("a2")], vec![sym("fxxor"), sym("a1"), sym("a3")], vec![sym("fxxor"), h0, h2], vec![sym("fxxor"), h1, h3], clmul64("ph", sym("a0"), sym("a1"), h0, h1, clmul64("pl", sym("a2"), sym("a3"), h2, h3, init)));
        let shr_mix = (|hi, lo| {
            vec![
                sym("fxxor"),
                vec![sym("fxxor"), lo, vec![sym("shr128-word"), hi, lo, 1]],
                vec![sym("fxxor"), vec![sym("shr128-word"), hi, lo, 2], vec![sym("shr128-word"), hi, lo, 7]]
            ]
        });
        let reduce_bnds = vec![
            vec![
                sym("p2"),
                vec![
                    sym("fxxor"),
                    sym("pl2"),
                    vec![sym("fxxor"), sym("pm0"), vec![sym("fxxor"), sym("pl0"), sym("ph0")]]
                ]
            ],
            vec![
                sym("p3"),
                vec![
                    sym("fxxor"),
                    sym("pl3"),
                    vec![sym("fxxor"), sym("pm1"), vec![sym("fxxor"), sym("pl1"), sym("ph1")]]
                ]
            ],
            vec![
                sym("p4"),
                vec![
                    sym("fxxor"),
                    sym("ph0"),
                    vec![sym("fxxor"), sym("pm2"), vec![sym("fxxor"), sym("pl2"), sym("ph2")]]
                ]
            ],
            vec![
                sym("p5"),
                vec![
                    sym("fxxor"),
                    sym("ph1"),
                    vec![sym("fxxor"), sym("pm3"), vec![sym("fxxor"), sym("pl3"), sym("ph3")]]
                ]
            ],
            vec![sym("d0"), vec![sym("fxand"), vec![sym("fxshl"), sym("pl0"), 1], 4294967295]],
            vec![
                sym("d1"),
                vec![
                    sym("fxand"),
                    vec![sym("fxor"), vec![sym("fxshl"), sym("pl1"), 1], vec![sym("fxshr"), sym("pl0"), 31]],
                    4294967295
                ]
            ],
            vec![
                sym("d2"),
                vec![
                    sym("fxand"),
                    vec![sym("fxor"), vec![sym("fxshl"), sym("p2"), 1], vec![sym("fxshr"), sym("pl1"), 31]],
                    4294967295
                ]
            ],
            vec![
                sym("d3"),
                vec![
                    sym("fxand"),
                    vec![sym("fxor"), vec![sym("fxshl"), sym("p3"), 1], vec![sym("fxshr"), sym("p2"), 31]],
                    4294967295
                ]
            ],
            vec![
                sym("e3"),
                vec![
                    sym("fxand"),
                    vec![
                        sym("fxxor"),
                        vec![sym("fxxor"), vec![sym("fxshl"), sym("d0"), 31], vec![sym("fxshl"), sym("d0"), 30]],
                        vec![sym("fxshl"), sym("d0"), 25]
                    ],
                    4294967295
                ]
            ],
            vec![
                sym("f0"),
                vec![
                    sym("fxxor"),
                    vec![sym("fxxor"), sym("e3"), vec![sym("fxshr"), sym("e3"), 1]],
                    vec![sym("fxxor"), vec![sym("fxshr"), sym("e3"), 2], vec![sym("fxshr"), sym("e3"), 7]]
                ]
            ],
            vec![
                sym("z0"),
                vec![
                    sym("fxxor"),
                    vec![
                        sym("fxxor"),
                        vec![
                            sym("fxand"),
                            vec![sym("fxor"), vec![sym("fxshl"), sym("ph3"), 1], vec![sym("fxshr"), sym("ph2"), 31]],
                            4294967295
                        ],
                        sym("f0")
                    ],
                    vec![
                        sym("fxxor"),
                        vec![sym("fxxor"), sym("d3"), vec![sym("fxshr"), sym("d3"), 1]],
                        vec![sym("fxxor"), vec![sym("fxshr"), sym("d3"), 2], vec![sym("fxshr"), sym("d3"), 7]]
                    ]
                ]
            ],
            vec![
                sym("z1"),
                vec![
                    sym("fxxor"),
                    vec![
                        sym("fxand"),
                        vec![sym("fxor"), vec![sym("fxshl"), sym("ph2"), 1], vec![sym("fxshr"), sym("p5"), 31]],
                        4294967295
                    ],
                    shr_mix(sym("d3"), sym("d2"))
                ]
            ],
            vec![
                sym("z2"),
                vec![
                    sym("fxxor"),
                    vec![
                        sym("fxand"),
                        vec![sym("fxor"), vec![sym("fxshl"), sym("p5"), 1], vec![sym("fxshr"), sym("p4"), 31]],
                        4294967295
                    ],
                    shr_mix(sym("d2"), sym("d1"))
                ]
            ],
            vec![
                sym("z3"),
                vec![
                    sym("fxxor"),
                    vec![
                        sym("fxand"),
                        vec![sym("fxor"), vec![sym("fxshl"), sym("p4"), 1], vec![sym("fxshr"), sym("p3"), 31]],
                        4294967295
                    ],
                    shr_mix(sym("d1"), sym("d0"))
                ]
            ]
        ];
        vec![sym("let*"), append(reverse(after_muls), reduce_bnds), body]
    }

    /// Absorb data[off..end), then each (bytes . end) segment, into the GHASH state y0..y3 with hash subkey
    /// h0..h3, using branch-free table-free Karatsuba carry-less multiplication unrolled at compile time.
    // local
    fn ghash_loop(data: String, off: i64, end: i64, segs: Vec<(String, i64)>, h0: i64, h1: i64, h2: i64, h3: i64, y0: i64, y1: i64, y2: i64, y3: i64) -> String {
        let rem = al_wrap((end - off));
        if (rem >= 16) {
            ghash_karatsuba_step(data, off, y0, y1, y2, y3, h0, h1, h2, h3, ghash_loop(data, al_wrap((off + 16)), end, segs, h0, h1, h2, h3, z0, z1, z2, z3))
        } else if (rem > 0) {
            ghash_loop(concat((&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), zero_bytes(al_wrap((16 - rem)))), 0, 16, segs, h0, h1, h2, h3, y0, y1, y2, y3)
        } else if segs.is_none() {
            concat(bytes_u32(bswap32(y0)), bytes_u32(bswap32(y1)), bytes_u32(bswap32(y2)), bytes_u32(bswap32(y3)))
        } else {
            let seg = head(segs);
            ghash_loop(head(seg), 0, tail(seg), tail(segs), h0, h1, h2, h3, y0, y1, y2, y3)
        }
    }

    /// Encode a byte length as the 64-bit big-endian bit count used by the GHASH length block.
    // local
    fn ghash_bit_length(n: i64) -> String {
        concat(bytes_u32_be((n >> 29)), bytes_u32_be((al_wrap((n << 3)) & 4294967295)))
    }

    /// GHASH_H(A, C) over the AAD, the ciphertext prefix ct[0..ct-len) and their bit lengths.
    // local
    fn ghash(h: String, aad: String, ct: String, ct_len: i64) -> String {
        ghash_loop(aad, 0, aad.len(), vec![cons(ct, ct_len), cons(concat(ghash_bit_length(aad.len()), ghash_bit_length(ct_len)), 16)], bswap32(bytes_u32_at(h, 0)), bswap32(bytes_u32_at(h, 4)), bswap32(bytes_u32_at(h, 8)), bswap32(bytes_u32_at(h, 12)), 0, 0, 0, 0)
    }

    /// CTR keystream XOR over data[off..end) from counter block nonce||ctr (n0..n2 are the nonce words),
    /// incrementing only the low 32 bits (inc32). Only a final partial block slices its input.
    // local
    fn aes_gcm_ctr(sbox: String, ks: AesKeys, n0: i64, n1: i64, n2: i64, data: String, off: i64, end: i64, ctr: i64, acc: Vec<String>) -> String {
        let rem = al_wrap((end - off));
        if (rem <= 0) {
            bytes_concat(reverse(acc))
        } else if (rem >= 16) {
            aes_gcm_ctr(sbox, ks, n0, n1, n2, data, al_wrap((off + 16)), end, (al_wrap((ctr + 1)) & 4294967295), cons(aes_xor_block(sbox, ks, n0, n1, n2, bswap32(ctr), data, off), acc))
        } else {
            bytes_concat(
                reverse(
                    cons(
                        bytes_xor(
                            (&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                            (&(aes_xor_block(sbox, ks, n0, n1, n2, bswap32(ctr), zero_bytes(16), 0))[0..rem] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        ),
                        acc
                    )
                )
            )
        }
    }

    /// Tag for ciphertext ct[0..ct-len): GHASH xor E(K, J0) with J0 = nonce||1 for 96-bit nonces.
    // local
    fn aes_gcm_tag(sbox: String, ks: AesKeys, nonce: String, aad: String, ct: String, ct_len: i64) -> String {
        block16_xor(ghash(aes128_block(sbox, ks, zero_bytes(16)), aad, ct, ct_len), aes128_block(sbox, ks, concat((&nonce[0..12] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_u32_be(1))))
    }

    /// Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
    // local
    fn aes_gcm_inputs_ok(key: String, nonce: String, n: i64) -> bool {
        ((key.len() == 16) && ((nonce.len() == 12) && ((n >= 0) && (n <= 68719476704))))
    }

    /// AES-128-GCM encrypt: returns ciphertext || 16-byte tag; errors on a bad key or nonce length.
    pub fn aes128_gcm_encrypt(key: String, nonce: String, aad: String, plaintext: String) -> String {
        if (!(al_truthy(&(aes_gcm_inputs_ok(key, nonce, plaintext.len()))))) {
            panic!("{}", "AES-128-GCM requires a 16-byte key and a 12-byte nonce");
        } else {
            let sbox = aes_sbox();
            let ks = aes128_key_schedule(sbox, key);
            let ct = aes_gcm_ctr(sbox, ks, bytes_u32_at(nonce, 0), bytes_u32_at(nonce, 4), bytes_u32_at(nonce, 8), plaintext, 0, plaintext.len(), 2, None);
            concat(ct, aes_gcm_tag(sbox, ks, nonce, aad, ct, ct.len()))
        }
    }

    /// AES-128-GCM decrypt: returns plaintext, or nil on malformed input or a tag mismatch (checked in
    /// constant time over the ciphertext prefix in place, before any plaintext is produced).
    pub fn aes128_gcm_decrypt(key: String, nonce: String, aad: String, ciphertext_tag: String) -> Option<String> {
        let total = ciphertext_tag.len();
        if ((total < 16) || (!(al_truthy(&(aes_gcm_inputs_ok(key, nonce, al_wrap((total - 16)))))))) {
            None
        } else {
            let ct_len = al_wrap((total - 16));
            let sbox = aes_sbox();
            let ks = aes128_key_schedule(sbox, key);
            if al_truthy(&(bytes_ct_eq(
                (&ciphertext_tag[ct_len..total] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                aes_gcm_tag(sbox, ks, nonce, aad, ciphertext_tag, ct_len)
            ))) {
                aes_gcm_ctr(sbox, ks, bytes_u32_at(nonce, 0), bytes_u32_at(nonce, 4), bytes_u32_at(nonce, 8), ciphertext_tag, 0, ct_len, 2, None)
            } else {
                None
            }
        }
    }

    /// Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305.
    // local
    fn tls_aead_encrypt(key: String, nonce: String, aad: String, plaintext: String) -> String {
        if (key.len() == 16) {
            aes128_gcm_encrypt(key, nonce, aad, plaintext)
        } else {
            aead_encrypt(key, nonce, aad, plaintext)
        }
    }

    /// Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
    // local
    fn tls_aead_decrypt(key: String, nonce: String, aad: String, ct: String) -> Option<String> {
        if (key.len() == 16) {
            aes128_gcm_decrypt(key, nonce, aad, ct)
        } else {
            aead_decrypt(key, nonce, aad, ct)
        }
    }

    /// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
    pub fn hkdf_extract(salt: String, ikm: String) -> String {
        hkdf_extract_impl(salt, ikm)
    }

    /// Expand up to 255 SHA-256 blocks as required by RFC 5869.
    pub fn hkdf_expand(prk: String, info: String, length: i64) -> String {
        hkdf_expand_impl(prk, info, length)
    }

    /// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
    pub fn hkdf_expand_label(secret: String, label: String, context: String, length: i64) -> String {
        hkdf_expand_label_impl(secret, label, context, length)
    }

    /// Derive-Secret for TLS 1.3 key schedule.
    pub fn derive_secret(secret: String, label: String, messages: String) -> String {
        derive_secret_impl(secret, label, messages)
    }

    /// Compute the raw, 64-byte SHA-512 digest.
    pub fn sha512(msg: String) -> String {
        sha512_impl(msg)
    }

    /// Compute v^((p-5)/8) using 251 squares and 11 general products.
    // local
    fn ed_pow22523(v: Field) -> Field {
        fp_mul(fp_squares(head(fp_chain250(v)), 2), v)
    }

    /// Ed25519 base point in extended coordinates (x, y, z, t).
    // local
    fn ed_b() -> Vec<Field> {
        vec![ed_bx(), ed_by(), fp_small(1), fp_mul(ed_bx(), ed_by())]
    }

    /// Ed25519 extended point addition.
    // local
    fn ed_point_add(p1: Vec<Field>, p2: Vec<Field>) -> Vec<Field> {
        let x1 = nth(0, p1);
        let y1 = nth(1, p1);
        let z1 = nth(2, p1);
        let t1 = nth(3, p1);
        let x2 = nth(0, p2);
        let y2 = nth(1, p2);
        let z2 = nth(2, p2);
        let t2 = nth(3, p2);
        let a = fp_mul(fp_sub(y1, x1), fp_sub(y2, x2));
        let b = fp_mul(fp_add(y1, x1), fp_add(y2, x2));
        let c = fp_mul(ed_d2(), fp_mul(t1, t2));
        let zz = fp_mul(z1, z2);
        let dd = fp_add(zz, zz);
        let e = fp_sub(b, a);
        let f = fp_sub(dd, c);
        let g = fp_add(dd, c);
        let hv = fp_add(b, a);
        let x3 = fp_mul(e, f);
        let y3 = fp_mul(g, hv);
        let t3 = fp_mul(e, hv);
        let z3 = fp_mul(f, g);
        vec![x3, y3, z3, t3]
    }

    /// Double an extended Edwards point (a = -1) using four squares and four products.
    // local
    fn ed_point_double(p: Vec<Field>) -> Vec<Field> {
        let x = nth(0, p);
        let y = nth(1, p);
        let z = nth(2, p);
        let a = fp_square(x);
        let b = fp_square(y);
        let z2 = fp_square(z);
        let c = fp_add(z2, z2);
        let d = fp_sub(fp_small(0), a);
        let e = fp_sub(fp_sub(fp_square(fp_add(x, y)), a), b);
        let g = fp_add(d, b);
        let f = fp_sub(g, c);
        let h = fp_sub(d, b);
        vec![fp_mul(e, f), fp_mul(g, h), fp_mul(f, g), fp_mul(e, h)]
    }

    /// Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry.
    // local
    fn ed_table_fill(tbl: [i64; 640], p: Vec<Field>, prev: Vec<Field>, j: i64) -> [i64; 640] {
        if (j == 16) {
            tbl
        } else {
            let cur = (if (j == 2) { ed_point_double(p) } else { ed_point_add(prev, p) });
            let tbl_2: [i64; 640] = ed_table_store(tbl, cur, al_wrap((j * 40)), 0);
            ed_table_fill(tbl_2, p, cur, al_wrap((j + 1)))
        }
    }

    /// Precompute [0]P..[15]P as one 640-limb table for the radix-16 fixed-window multiplication.
    // local
    fn ed_table(p: Vec<Field>) -> [i64; 640] {
        let tbl: [i64; 640] = ed_table_store(vec![0; (640) as usize], ed_identity(), 0, 0);
        let tbl_2: [i64; 640] = ed_table_store(tbl, p, 40, 0);
        ed_table_fill(tbl_2, p, p, 2)
    }

    /// Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar.
    // local
    fn ed_window_loop(scalar: String, tbl: [i64; 640], secret: bool, w: i64, acc: Vec<Field>) -> Vec<Field> {
        if (w < 0) {
            acc
        } else {
            let d = ((al_at(scalar, (w >> 1)) >> (al_wrap(((w & 1) << 2)) & 63)) & 15);
            let acc_2 = ed_point_double(ed_point_double(ed_point_double(ed_point_double(acc))));
            ed_window_loop(scalar, tbl, secret, al_wrap((w - 1)), ed_point_add(acc_2, ed_table_entry(tbl, d, secret)))
        }
    }

    /// Multiply by a 32-byte little-endian scalar; secret scalars run the same operations for every value.
    // local
    fn ed_scalarmult(scalar: String, tbl: [i64; 640], secret: bool) -> Vec<Field> {
        ed_window_loop(scalar, tbl, secret, 63, ed_identity())
    }

    /// Add a comb entry (Niels y+x, y-x, 2dxy with z = 1) to an extended point in seven products. A negative digit
    /// swaps y+x with y-x and negates 2dxy under masks, so the sign never selects a branch.
    // local
    fn ed_comb_madd(p: Vec<Field>, entry: (Vec<Field>, i64)) -> Vec<Field> {
        let n = head(entry);
        let neg = tail(entry);
        let ypx = nth(0, n);
        let ymx = nth(1, n);
        let t2d = nth(2, n);
        let qp = fp_select(ypx, ymx, neg);
        let qm = fp_select(ymx, ypx, neg);
        let qt = fp_select(t2d, fp_sub(fp_small(0), t2d), neg);
        let x1 = nth(0, p);
        let y1 = nth(1, p);
        let z1 = nth(2, p);
        let a = fp_mul(fp_sub(y1, x1), qm);
        let b = fp_mul(fp_add(y1, x1), qp);
        let c = fp_mul(nth(3, p), qt);
        let dd = fp_add(z1, z1);
        let e = fp_sub(b, a);
        let f = fp_sub(dd, c);
        let g = fp_add(dd, c);
        let h = fp_add(b, a);
        vec![fp_mul(e, f), fp_mul(g, h), fp_mul(f, g), fp_mul(e, h)]
    }

    /// Add the comb entries of digits i, i+2, .. 63 (row i/2 each) to acc.
    // local
    fn ed_comb_loop(e: [i64; 64], i: i64, acc: Vec<Field>) -> Vec<Field> {
        if (i > 63) {
            acc
        } else {
            ed_comb_loop(e, al_wrap((i + 2)), ed_comb_madd(acc, ed_comb_entry((i >> 1), al_vec_ref(e, i))))
        }
    }

    /// Fixed-base [s]B for a 32-byte scalar below 2^255 from the precomputed comb: the odd digits, four doublings,
    /// then the even digits (64 masked lookups and mixed additions, no secret-dependent branch or index).
    // local
    fn ed_scalarmult_base(s: String) -> Vec<Field> {
        let e = ed_comb_digits(s);
        let odd = ed_comb_loop(e, 1, ed_identity());
        ed_comb_loop(e, 0, ed_point_double(ed_point_double(ed_point_double(ed_point_double(odd)))))
    }

    /// The masked and direct table walks and the fixed-base comb must agree, including the all-ones digit and
    /// [L]B = identity.
    // local
    fn ed_window_self_check() -> bool {
        let tbl = ed_table(ed_b());
        let k = concat(bytes_u64(-1), bytes_u64(81985529216486895), zero_bytes(15), bytes_byte(15));
        let k2 = concat(bytes_u64(-1), bytes_u64(-1), bytes_u64(-1), bytes_u64(9223372036854775807));
        let lb = decimal_to_le32("7237005577332262213973186563042994240857116359379907606001950938285454250989");
        let kb = ed_encode_point(ed_scalarmult(k, tbl, true));
        (
            (kb == ed_encode_point(ed_scalarmult(k, tbl, None))) &&
            (
                (kb == ed_encode_point(ed_scalarmult_base(k))) &&
                (
                    (ed_encode_point(ed_scalarmult(k2, tbl, None)) == ed_encode_point(ed_scalarmult_base(k2))) &&
                    (
                        (ed_encode_point(ed_scalarmult(lb, tbl, true)) == ed_encode_point(ed_identity())) &&
                        (ed_encode_point(ed_scalarmult_base(lb)) == ed_encode_point(ed_identity()))
                    )
                )
            )
        )
    }

    /// ed-decode-point accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
    /// y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
    /// or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
    // local
    fn ed_decode_self_check() -> bool {
        (
            (!(ed_decode_point(concat(bytes_byte(3), zero_bytes(31)))).is_none()) &&
            ed_decode_point(decimal_to_le32("57896044618658097711785492504343953926634992332820282019728792003956564819952")).is_none()
        )
    }

    /// Encode Ed25519 point to 32 bytes.
    // local
    fn ed_encode_point(pt: Vec<Field>) -> String {
        let x = nth(0, pt);
        let y = nth(1, pt);
        let z = nth(2, pt);
        let zi = fp_inv(z);
        let xn = fp_to_bytes(fp_mul(x, zi));
        let yn = fp_mul(y, zi);
        let enc = fp_to_bytes(yn);
        if ((al_at(xn, 0) & 1) == 1) {
            concat((&enc[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(enc, 31) | 128)))
        } else {
            enc
        }
    }

    /// Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding.
    // local
    fn ed_decode_point(s: String) -> P {
        let result = {
            let raw_y = concat((&s[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(s, 31) & 127)));
            let y = fp_load(raw_y);
            let x_sign = (al_at(s, 31) & 128);
            if (!(raw_y == fp_to_bytes(y))) {
                None
            } else {
                let y2 = fp_mul(y, y);
                let num = fp_sub(y2, fp_small(1));
                let den = fp_add(fp_mul(ed_d(), y2), fp_small(1));
                let v2 = fp_mul(den, den);
                let v3 = fp_mul(v2, den);
                let v7 = fp_mul(fp_mul(v3, v3), den);
                let x = fp_mul(fp_mul(num, v3), ed_pow22523(fp_mul(num, v7)));
                let check = fp_mul(den, fp_mul(x, x));
                let x_2 = (if al_truthy(&(fp_eq(check, num))) { x } else { (if al_truthy(&(fp_eq(check, fp_sub(fp_small(0), num)))) { fp_mul(x, ed_sqrt_minus_one()) } else { None }) });
                if x_2.is_none() {
                    None
                } else if (al_truthy(&(fp_eq(x_2, fp_small(0)))) && (!(x_sign == 0))) {
                    None
                } else {
                    let x_3 = (if (((al_at(fp_to_bytes(x_2), 0) & 1) == 0) && (!(x_sign == 0))) { fp_sub(fp_small(0), x_2) } else { (if (((al_at(fp_to_bytes(x_2), 0) & 1) == 1) && (x_sign == 0)) { fp_sub(fp_small(0), x_2) } else { x_2 }) });
                    vec![x_3, y, fp_small(1), fp_mul(x_3, y)]
                }
            }
        };
        debug_assert!(al_truthy(&(vec![field])));
        result
    }

    /// Compute Ed25519 public key from seed with the constant-time base-point multiplication.
    // local
    fn ed25519_pubkey(seed: String) -> String {
        let expanded = ed_expand_secret(seed);
        let a = head(expanded);
        ed_encode_point(ed_scalarmult_base(a))
    }

    /// Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed.
    pub fn ed25519_sign(seed: String, msg: String) -> String {
        if (!(seed.len() == 32)) {
            panic!("{}", "Ed25519 requires a 32-byte seed");
        } else {
            ed_sign_core(seed, None, msg)
        }
    }

    /// Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
    /// (pub given), which saves one of the two secret scalar multiplications per signature. Both use one base-point
    /// table and the masked fixed-window lookup, so no table read depends on a key bit.
    // local
    fn ed_sign_core(seed: String, pub_: Option<String>, msg: String) -> String {
        let expanded = ed_expand_secret(seed);
        let a = head(expanded);
        let prefix = tail(expanded);
        let pub__2 = (if pub_.is_none() { ed_encode_point(ed_scalarmult_base(a)) } else { pub_ });
        let r_hash = sha512(concat(prefix, msg));
        let r_sc = ed_hash_to_scalar(r_hash);
        let r_enc = ed_encode_point(ed_scalarmult_base(r_sc));
        let k_hash = sha512(concat(r_enc, pub__2, msg));
        let k = ed_hash_to_scalar(k_hash);
        let sv = decimal_to_le32((al_mod(((le32_decimal(r_sc) as i64) + ((le32_decimal(k) as i64) * (le32_decimal(a) as i64))), compile_error!("Alien integer literal 7237005577332262213973186563042994240857116359379907606001950938285454250989 exceeds the Rust view's i128 range"))).to_string());
        concat(r_enc, sv)
    }

    /// Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding.
    // local
    fn ed_small_order(p: Vec<Field>) -> bool {
        let q = ed_point_double(p);
        let q_2 = ed_point_double(q);
        let q_3 = ed_point_double(q_2);
        if al_truthy(&(fp_eq(nth(0, q_3), fp_small(0)))) {
            fp_eq(nth(1, q_3), nth(2, q_3))
        } else {
            None
        }
    }

    /// Compare two extended points projectively without computing two field inverses.
    // local
    fn ed_point_eq(a: Vec<Field>, b: Vec<Field>) -> bool {
        let az = nth(2, a);
        let bz = nth(2, b);
        if al_truthy(&(fp_eq(fp_mul(nth(0, a), bz), fp_mul(nth(0, b), az)))) {
            fp_eq(fp_mul(nth(1, a), bz), fp_mul(nth(1, b), az))
        } else {
            None
        }
    }

    /// Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
    pub fn ed25519_verify(pub_: String, msg: String, sig: String) -> bool {
        if ((!(pub_.len() == 32)) || (!(sig.len() == 64))) {
            None
        } else {
            let sv = (&sig[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if ((le32_decimal(sv) as i64) >= compile_error!("Alien integer literal 7237005577332262213973186563042994240857116359379907606001950938285454250989 exceeds the Rust view's i128 range")) {
                None
            } else {
                let r_bytes = (&sig[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let r = ed_decode_point(r_bytes);
                let a = ed_decode_point(pub_);
                if (r.is_none() ||
                    a.is_none() ||
                    al_truthy(&(ed_small_order(r))) ||
                    al_truthy(&(ed_small_order(a)))) {
                    None
                } else {
                    let k = ed_hash_to_scalar(sha512(concat(r_bytes, pub_, msg)));
                    let sb = ed_scalarmult_base(sv);
                    let ka = ed_scalarmult(k, ed_table(a), None);
                    ed_point_eq(sb, ed_point_add(r, ka))
                }
            }
        }
    }

    /// Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
    pub fn ecdsa_p256_verify(public_key: String, msg: String, signature: String) -> bool {
        ecdsa_p256_verify_impl(public_key, msg, signature)
    }

    /// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
    pub fn ecdsa_p256_public_key(private_key: String) -> Option<String> {
        ecdsa_p256_public_key_impl(private_key)
    }

    /// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
    /// outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
    pub fn ecdsa_p256_sign(private_key: String, msg: String) -> Option<String> {
        ecdsa_p256_sign_impl(private_key, msg)
    }

    /// Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
    /// (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
    pub fn acr_tls_parse_ec_key(pem: String) -> Option<(Symbol, String)> {
        pem_parse_ec_key(pem)
    }

    /// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
    pub fn rsa_pss_sha256_verify(modulus: String, exponent: i64, msg: String, signature: String) -> bool {
        rsa_pss_sha256_verify_impl(modulus, exponent, msg, signature)
    }

    /// Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
    pub fn rsa_pkcs1_sha256_verify(modulus: String, exponent: i64, msg: String, signature: String) -> bool {
        rsa_pkcs1_sha256_verify_impl(modulus, exponent, msg, signature)
    }

    /// Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
    // !caps: !fs-ro
    pub fn acr_tls_self_signed_cert() -> (String, String) {
        let seed = random32();
        let pub_ = ed25519_pubkey(seed);
        let version = der_wrap(160, der_wrap(2, bytes_byte(2)));
        let serial = der_wrap(2, bytes_byte(1));
        let sig_alg = der_seq(ed25519_oid());
        let cn_oid = concat(bytes_byte(85), bytes_byte(4), bytes_byte(3));
        let issuer = der_seq(der_wrap(49, der_seq(concat(der_wrap(6, cn_oid), der_wrap(12, "alien")))));
        let validity = der_seq(concat(der_wrap(23, "240101000000Z"), der_wrap(23, "340101000000Z")));
        let spki = der_seq(concat(der_seq(ed25519_oid()), der_bitstring(pub_)));
        let tbs = der_seq(concat(version, serial, sig_alg, issuer, validity, issuer, spki));
        let sig = ed25519_sign(seed, tbs);
        let cert = der_seq(concat(tbs, sig_alg, der_bitstring(sig)));
        cons(cert, seed)
    }

    /// Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite, the ALPN protocol
    /// ("" for none), the authenticated peer leaf DER ("" when none), and ciphertext read ahead past the last record
    /// (unread bytes of rbuf from offset roff).
    pub struct TLSConnMeta {
        pub update_owed: bool,
        pub cipher: i64,
        pub alpn: String,
        pub peer_cert: String,
        pub rbuf: String,
        pub roff: i64,
    }

    pub fn make_tlsconnmeta(update_owed: bool, cipher: i64, alpn: String, peer_cert: String, rbuf: String, roff: i64) -> TLSConnMeta {
        TLSConnMeta { update_owed, cipher, alpn, peer_cert, rbuf, roff }
    }

    /// Opaque application traffic state; use only the latest returned state for each socket. It keeps
    /// both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
    /// interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
    /// The handshake reads exact records, so a fresh connection holds no read-ahead; acr-tls-read keeps what it reads
    /// ahead in the metadata. lib/acr_grpc_tls.aln splits a connection without its metadata, which lib/acr_grpc.aln does
    /// right after the handshake; a split after acr-tls-read would drop read-ahead and fail closed on the next record.
    pub struct TLSConnection {
        pub fd: i64,
        pub client: bool,
        pub c_key: String,
        pub c_iv: String,
        pub s_key: String,
        pub s_iv: String,
        pub c_seq: Word64,
        pub s_seq: Word64,
        pub c_secret: String,
        pub s_secret: String,
        pub meta: TLSConnMeta,
    }

    pub fn make_tlsconnection(fd: i64, client: bool, c_key: String, c_iv: String, s_key: String, s_iv: String, c_seq: Word64, s_seq: Word64, c_secret: String, s_secret: String, meta: TLSConnMeta) -> TLSConnection {
        TLSConnection { fd, client, c_key, c_iv, s_key, s_iv, c_seq, s_seq, c_secret, s_secret, meta }
    }

    /// Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
    /// server preference order, client trust anchors (non-empty requests a client certificate), whether a
    /// client certificate is mandatory, and an optional single permitted suite (0 accepts the client's order).
    pub struct TLSServerCfg {
        pub chain: Vec<String>,
        pub key: String,
        pub key_kind: Symbol,
        pub alpn: Vec<String>,
        pub client_roots: Vec<X509certificate>,
        pub require_client: bool,
        pub cipher_pref: i64,
    }

    pub fn make_tlsservercfg(chain: Vec<String>, key: String, key_kind: Symbol, alpn: Vec<String>, client_roots: Vec<X509certificate>, require_client: bool, cipher_pref: i64) -> TLSServerCfg {
        TLSServerCfg { chain, key, key_kind, alpn, client_roots, require_client, cipher_pref }
    }

    /// Encrypt a bounded TLSInnerPlaintext and authenticate the exact outer header.
    // local
    // !caps: !io
    fn tls_write_enc(fd: i64, key: String, iv: String, seq: Word64, ct: i64, body: String) -> Option<i64> {
        if ((!al_truthy(&(tls_seq_ok(seq)))) || (body.len() > 16384)) {
            None
        } else {
            let inner = concat(body, bytes_byte(ct));
            let aad = tls_header(23, al_wrap((inner.len() + 16)));
            let encrypted = tls_aead_encrypt(key, tls_nonce(iv, seq), aad, inner);
            acr_tcp_write(fd, concat(aad, encrypted), 10000)
        }
    }

    /// Authenticate and decode one encrypted record, including its exact wire header.
    /// Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
    /// tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
    // local
    fn tls_decrypt_record(rec: Tlsrecord, key: String, iv: String, seq: Word64) -> Option<(i64, String)> {
        if ((!(al_at(rec, 0) == 23)) || (!al_truthy(&(tls_seq_ok(seq))))) {
            None
        } else {
            let inner = tls_aead_decrypt(key, tls_nonce(iv, seq), al_at(rec, 1), al_at(rec, 2));
            if (inner.is_none() || (inner.len() > 16624)) {
                None
            } else {
                tls_strip_inner(inner, al_wrap((inner.len() - 1)))
            }
        }
    }

    /// Read one handshake fragment under the current traffic keys (empty key means plaintext).
    /// When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
    // local
    // !caps: !io
    fn tls_read_hs_fragment(fd: i64, deadline: i64, key: String, iv: String, seq: Word64, allow_ccs: bool) -> P {
        let result = {
            let rec = tls_read_record(fd, deadline);
            if rec.is_none() {
                None
            } else if (al_truthy(&(allow_ccs)) && al_truthy(&(tls_dummy_ccs(rec)))) {
                tls_read_hs_fragment(fd, deadline, key, iv, seq, None)
            } else if (key == "") {
                if (al_at(rec, 0) == 22) {
                    cons(seq, al_at(rec, 2))
                } else {
                    None
                }
            } else {
                let dec = tls_decrypt_record(rec, key, iv, seq);
                if ((!dec.is_none()) && (head(dec) == 22)) {
                    cons(tls_seq_next(seq), tail(dec))
                } else {
                    None
                }
            }
        };
        debug_assert!(al_truthy(&(pair(word64, str))));
        result
    }

    /// Gather a known-length handshake body, copying all fragments only once at completion.
    /// Disallows interleaved CCS records mid-message.
    // local
    // !caps: !io
    fn tls_gather_hs(fd: i64, deadline: i64, key: String, iv: String, seq: Word64, want: i64, acc: Vec<String>) -> Option<Tlshandshake> {
        let part = tls_read_hs_fragment(fd, deadline, key, iv, seq, None);
        if part.is_none() {
            None
        } else {
            let seq_2 = head(part);
            let body = tail(part);
            let n = body.len();
            if (n < want) {
                tls_gather_hs(fd, deadline, key, iv, seq_2, al_wrap((want - n)), cons(body, acc))
            } else {
                vec![
                    bytes_concat(reverse(cons((&body[0..want] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))),
                    (&body[want..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    seq_2
                ]
            }
        }
    }

    /// Reassemble one expected message across record boundaries before deadline, with a 256 KiB message cap.
    /// Only allows a single dummy CCS before the first byte of the expected message.
    // local
    // !caps: !io
    fn tls_read_hs(fd: i64, deadline: i64, key: String, iv: String, seq: Word64, buf: String, expected_type: i64, allow_ccs: bool) -> Option<Tlshandshake> {
        let n = buf.len();
        if ((n > 0) && (!(al_truthy(&(tls_hs_type_ok(al_at(buf, 0), expected_type)))))) {
            None
        } else if (n < 4) {
            let part = tls_read_hs_fragment(fd, deadline, key, iv, seq, (if al_truthy(&(allow_ccs)) { (n == 0) } else { None }));
            if part.is_none() {
                None
            } else {
                tls_read_hs(fd, deadline, key, iv, head(part), concat(buf, tail(part)), expected_type, None)
            }
        } else {
            let end = al_wrap((4 + u24_be_at(buf, 1)));
            if (end > 262144) {
                None
            } else if (n >= end) {
                vec![
                    (&buf[0..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    (&buf[end..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    seq
                ]
            } else {
                tls_gather_hs(fd, deadline, key, iv, seq, al_wrap((end - n)), vec![buf])
            }
        }
    }

    /// Send a handshake message in one or more encrypted TLS records, returning the next sequence.
    // local
    // !caps: !io
    fn tls_write_hs(fd: i64, key: String, iv: String, seq: Word64, msg: String, off: i64) -> Option<Word64> {
        if (off == msg.len()) {
            seq
        } else {
            let end = tls_chunk_end(msg, off);
            if (tls_write_enc(fd, key, iv, seq, 22, (&msg[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))).is_none() {
                None
            } else {
                tls_write_hs(fd, key, iv, tls_seq_next(seq), msg, end)
            }
        }
    }

    /// Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes.
    // local
    fn tls_shared_secret(priv_: String, peer: String) -> Option<String> {
        let shared = x25519_scalarmult(priv_, peer);
        if al_truthy(&(bytes_ct_eq(shared, zero_key()))) {
            None
        } else {
            shared
        }
    }

    /// Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
    /// Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
    /// post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
    /// X.509 extension DER, identity matching and the certificate validity window.
    pub fn acr_tls_self_check() -> bool {
        let last = make_word64(4294967295, 4294967294);
        let spent = tls_seq_next(last);
        let carry = tls_seq_next(make_word64(0, 4294967295));
        let pad = concat(bytes_byte(0), "abc", bytes_byte(23), zero_bytes(5));
        let inner = tls_strip_inner(pad, al_wrap((pad.len() - 1)));
        let full = tls_strip_inner(concat(zero_bytes(16384), bytes_byte(23), zero_bytes(239)), 16623);
        let priv_ = concat("abcd", zero_bytes(28));
        if al_truthy(&(tls_record_header_ok(tls_header(22, 16384)))) {
            if (!(al_truthy(&(tls_record_header_ok(tls_header(22, 16385)))))) {
                if al_truthy(&(tls_record_header_ok(tls_header(23, 16640)))) {
                    if (!(al_truthy(&(tls_record_header_ok(tls_header(23, 16641)))))) {
                        if (!(al_truthy(&(tls_record_header_ok(tls_header(23, 16)))))) {
                            if al_truthy(&(tls_seq_ok(last))) {
                                if (!al_truthy(&(tls_seq_ok(spent)))) {
                                    if (word64_be(carry) == concat(bytes_u32_be(1), bytes_u32_be(0))) {
                                        if (!inner.is_none()) {
                                            if (head(inner) == 23) {
                                                if (tail(inner) == concat(bytes_byte(0), "abc")) {
                                                    if (tls_strip_inner(zero_bytes(16), 15)).is_none() {
                                                        if (tls_strip_inner(bytes_byte(20), 0)).is_none() {
                                                            if (!full.is_none()) {
                                                                if (head(full) == 23) {
                                                                    if (tail(full).len() == 16384) {
                                                                        if (tls_strip_inner(concat(zero_bytes(16385), bytes_byte(23)), 16385)).is_none() {
                                                                            if (tls_shared_secret(priv_, zero_key())).is_none() {
                                                                                if (tls_shared_secret(priv_, concat(bytes_byte(1), zero_bytes(31)))).is_none() {
                                                                                    if (tls_hrr_random() == sha256("HelloRetryRequest")) {
                                                                                        if al_truthy(&(ed_window_self_check())) {
                                                                                            if al_truthy(&(ed_decode_self_check())) {
                                                                                                if al_truthy(&(tls_post_hs_self_check())) {
                                                                                                    if al_truthy(&(https_self_check())) {
                                                                                                        if al_truthy(&(tls_cert_msg_self_check())) {
                                                                                                            (if al_truthy(&(tls_aes_alpn_self_check())) { x509_self_check() } else { None })
                                                                                                        } else {
                                                                                                            None
                                                                                                        }
                                                                                                    } else {
                                                                                                        None
                                                                                                    }
                                                                                                } else {
                                                                                                    None
                                                                                                }
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules.
    // local
    fn tls_aes_alpn_self_check() -> bool {
        let k = zero_bytes(16);
        let iv = zero_bytes(12);
        let tc1 = aes128_gcm_encrypt(k, iv, "", "");
        let tc2 = aes128_gcm_encrypt(k, iv, "", zero_bytes(16));
        let bad = concat((&tc2[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(tc2, 31) ^ 1)));
        let wire = tls_alpn_wire(vec!["h2", "http/1.1"], None);
        if (tc1 == be_words(1491270862, 4202573921, 914300247, 2766619994)) {
            if (tc2 == concat(be_words(59300558, 1622582162, 4079534777, 1907555960), be_words(2876131284, 753669053, 4114245554, 307740127))) {
                if (aes128_gcm_decrypt(k, iv, "", tc2) == zero_bytes(16)) {
                    if (aes128_gcm_decrypt(k, iv, "", bad)).is_none() {
                        if (aes128_gcm_decrypt(k, iv, "x", tc2)).is_none() {
                            if al_truthy(&(tls_alpn_csv_ok("", 0))) {
                                if al_truthy(&(tls_alpn_csv_ok("h2,http/1.1", 0))) {
                                    if (!(al_truthy(&(tls_alpn_csv_ok(",h2", 0))))) {
                                        if (!(al_truthy(&(tls_alpn_csv_ok("h2,", 0))))) {
                                            if (!(al_truthy(&(tls_alpn_csv_ok("a,,b", 0))))) {
                                                if (tls_alpn_csv("h2,http/1.1", 0, None) == vec!["h2", "http/1.1"]) {
                                                    if (tls_alpn_parse(concat(bytes_u16_be(wire.len()), wire)) == vec!["h2", "http/1.1"]) {
                                                        if (tls_alpn_parse(concat(bytes_u16_be(3), bytes_byte(0), "h2"))).is_none() {
                                                            if (tls_alpn_parse(concat(bytes_u16_be(3), bytes_byte(3), "h2"))).is_none() {
                                                                if tls_alpn_parse(bytes_u16_be(0)).is_none() {
                                                                    if (tls_alpn_select(vec!["h2", "http/1.1"], vec!["http/1.1", "h2"]) == "h2") {
                                                                        if (tls_alpn_select(vec!["h2"], vec!["http/1.1"]) == "") {
                                                                            tls_negotiation_self_check()
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519 or
    /// ECDSA-P256-SHA256; nil when the signing key is unusable.
    // local
    fn tls_build_cv(key: String, kind: Symbol, th: String, client: bool) -> Option<String> {
        let ctx = tls_cv_context(th, client);
        let sig = (if al_eq(kind, sym("p256")) { ecdsa_p256_sign(key, ctx) } else { (if (key.len() == 32) { ed25519_sign(key, ctx) } else { (if (key.len() == 64) { ed_sign_core((&key[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&key[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ctx) } else { None }) }) });
        if sig.is_none() {
            None
        } else {
            let body = concat(bytes_u16_be(tls_key_scheme(kind)), bytes_u16_be(sig.len()), sig);
            concat(bytes_byte(15), bytes_u24_be(body.len()), body)
        }
    }

    /// Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
    /// Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
    /// timeout-ms bounds the TCP connect and the whole handshake together, not each record read.
    // local
    // !caps: (!io !fs-ro)
    fn tls_connect_impl(host: String, port: i64, cfg: Tlsclientcfg, timeout_ms: i64) -> Option<TLSConnection> {
        if (al_truthy(&(tlsclientcfg_require_ca(cfg))) &&
            ((!al_truthy(&(https_wire_atom_p(tlsclientcfg_sni(cfg))))) ||
                (tlsclientcfg_ca_pem(cfg) == "") ||
                (x509_parse_roots(acr_tls_parse_pem(tlsclientcfg_ca_pem(cfg)), None)).is_none())) {
            None
        } else {
            let deadline = tls_deadline(timeout_ms);
            let fd = acr_tcp_connect(host, port, timeout_ms);
            if fd.is_none() {
                None
            } else {
                let rnd = random32_pair();
                let priv_ = head(rnd);
                let pub_ = x25519_base(priv_);
                let ch = tls_build_client_hello(
                    tail(rnd),
                    pub_,
                    tlsclientcfg_sni(cfg),
                    tlsclientcfg_ciphers(cfg),
                    tlsclientcfg_alpn(cfg)
                );
                let wr = tls_write_record(fd, 22, ch);
                let rec = if wr.is_none() {
                    None
                } else {
                    tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 2, None)
                };
                if (rec.is_none() || (!(al_at(rec, 1) == ""))) {
                    tls_abort(fd)
                } else {
                    let sh = al_at(rec, 0);
                    let parsed = tls_parse_server_hello(sh, tlsclientcfg_ciphers(cfg));
                    if parsed.is_none() {
                        tls_abort(fd)
                    } else {
                        let shared = tls_shared_secret(priv_, tail(parsed));
                        let cipher = head(parsed);
                        if shared.is_none() {
                            tls_abort(fd)
                        } else {
                            let tr = concat(ch, sh);
                            let hk = tls13_derive_hs_secrets(shared, sha256(tr), tls_cipher_key_len(cipher));
                            tls_client_process_hs(fd, hk, tr, cfg, deadline, cipher)
                        }
                    }
                }
            }
        }
    }

    /// Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
    /// Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect_pinned(host: String, port: i64, expected_pub: String, timeout_ms: i64) -> Option<TLSConnection> {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            tls_connect_impl(host, port, tls_client_cfg(host, expected_pub, "", None), timeout_ms)
        }
    }

    /// Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
    /// Use acr-tls-connect-pinned when authenticating a specific server identity.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect(host: String, port: i64, timeout_ms: i64) -> Option<TLSConnection> {
        tls_connect_impl(host, port, tls_client_cfg(host, "", "", None), timeout_ms)
    }

    /// Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
    /// Always fails closed when the CA bundle is empty or contains no usable trust anchors.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect_ca(host: String, port: i64, sni: String, ca_pem_or_path: String) -> Option<TLSConnection> {
        if (!al_truthy(&(https_wire_atom_p(sni)))) {
            None
        } else {
            let pem = x509_load_ca_argument(ca_pem_or_path);
            tls_connect_impl(host, port, tls_client_cfg(sni, "", pem, true), 15000)
        }
    }

    /// Connect with an options map (all values strings): 'ca-pem (PEM or path; when set the server chain and
    /// sni are verified, failing closed), 'pin (32-byte Ed25519 key), 'alpn ("h2,http/1.1"), 'cipher-pref
    /// ("aes128gcm" or "chacha20"), 'timeout-ms, and the client identity options of tls-client-identity.
    /// Invalid options return nil before connecting.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect_opts(host: String, port: i64, sni: String, opts: HashMap<Symbol, String>) -> Option<TLSConnection> {
        let ca_arg = al_map_get_or(opts, sym("ca-pem"), "");
        let pin = al_map_get_or(opts, sym("pin"), "");
        let alpn_s = al_map_get_or(opts, sym("alpn"), "");
        let suites = tls_client_suites(al_map_get_or(opts, sym("cipher-pref"), ""));
        let timeout = tls_opt_ms(opts, sym("timeout-ms"), 15000);
        let ident = tls_client_identity(opts);
        if (suites.is_none() ||
            ident.is_none() ||
            (timeout < 0) ||
            (!(al_truthy(&(tls_alpn_csv_ok(alpn_s, 0))))) ||
            (!((pin == "") || (pin.len() == 32))) ||
            ((!(ca_arg == "")) && (!al_truthy(&(https_wire_atom_p(sni)))))) {
            None
        } else {
            let pem = (if (ca_arg == "") { "" } else { x509_load_ca_argument(ca_arg) });
            let has_id = (!(al_eq(head(head(ident)), sym("none"))));
            let cfg = make_tlsclientcfg(
                sni,
                pin,
                pem,
                (!(ca_arg == "")),
                suites,
                tls_alpn_csv(alpn_s, 0, None),
                (if al_truthy(&(has_id)) { tail(ident) } else { None }),
                (if al_truthy(&(has_id)) { tail(head(ident)) } else { "" }),
                (if al_truthy(&(has_id)) { head(head(ident)) } else { sym("none") })
            );
            tls_connect_impl(host, port, cfg, timeout)
        }
    }

    /// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
    pub fn acr_tls_cert_pubkey(cert_der: String) -> Option<String> {
        x509_cert_pubkey(cert_der)
    }

    /// Verify one certificate signature with the issuer public key.
    // local
    fn x509_verify_signature(cert: X509certificate, issuer: X509certificate) -> bool {
        let key = x509certificate_public_key(issuer);
        let kind = x509certificate_sig_alg(cert);
        let msg = x509certificate_tbs(cert);
        let sig = x509certificate_signature(cert);
        if (al_eq(kind, sym("ed25519")) && al_eq(x509publickey_kind(key), sym("ed25519"))) {
            ed25519_verify(x509publickey_key(key), msg, sig)
        } else if (al_eq(kind, sym("ecdsa-sha256")) && al_eq(x509publickey_kind(key), sym("p256"))) {
            ecdsa_p256_verify(x509publickey_key(key), msg, sig)
        } else if (al_eq(kind, sym("rsa-sha256")) && al_eq(x509publickey_kind(key), sym("rsa"))) {
            rsa_pkcs1_sha256_verify(x509publickey_key(key), x509publickey_exponent(key), msg, sig)
        } else if (al_eq(kind, sym("rsa-pss-sha256")) && al_eq(x509publickey_kind(key), sym("rsa"))) {
            rsa_pss_sha256_verify(x509publickey_key(key), x509publickey_exponent(key), msg, sig)
        } else {
            None
        }
    }

    /// Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
    /// enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
    // local
    fn x509_try_roots(cert: X509certificate, roots: Vec<X509certificate>, now: i64, ca_below: i64, client_auth: bool, budget: i64) -> X509pathres {
        if roots.is_none() {
            make_x509pathres(None, budget)
        } else if (budget <= 0) {
            make_x509pathres(None, 0)
        } else if ((!(al_truthy(&(x509_eku_permits(head(roots), client_auth))))) ||
            (!(al_truthy(&(x509_issuer_eligible(cert, head(roots), now, ca_below)))))) {
            x509_try_roots(cert, tail(roots), now, ca_below, client_auth, budget)
        } else if al_truthy(&(x509_verify_signature(cert, head(roots)))) {
            make_x509pathres(true, al_wrap((budget - 1)))
        } else {
            x509_try_roots(cert, tail(roots), now, ca_below, client_auth, al_wrap((budget - 1)))
        }
    }

    /// Try every matching intermediate candidate in cands and continue path building toward roots; each
    /// intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
    /// from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
    /// is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
    /// rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
    /// or renewed intermediate sharing a subject and key with a rejected one is still tried.
    // local
    fn x509_try_intermediates(cert: X509certificate, cands: Vec<X509certificate>, all_inter: Vec<X509certificate>, roots: Vec<X509certificate>, now: i64, ca_below: i64, depth: i64, client_auth: bool, budget: i64) -> X509pathres {
        if cands.is_none() {
            make_x509pathres(None, budget)
        } else if (budget <= 0) {
            make_x509pathres(None, 0)
        } else {
            let cand = head(cands);
            if ((!(al_truthy(&(x509_eku_permits(cand, client_auth))))) ||
                (!(al_truthy(&(x509_issuer_eligible(cert, cand, now, ca_below)))))) {
                x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, budget)
            } else if (!(al_truthy(&(x509_verify_signature(cert, cand))))) {
                x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, al_wrap((budget - 1)))
            } else {
                let deeper = x509_validate_path_loop(cand, x509_without(all_inter, cand, None), roots, now, al_wrap((ca_below + 1)), al_wrap((depth + 1)), client_auth, al_wrap((budget - 1)));
                if al_truthy(&(x509pathres_ok(deeper))) {
                    deeper
                } else {
                    x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, x509pathres_budget(deeper))
                }
            }
        }
    }

    /// Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
    /// constraints, bounded by the depth limit and the shared signature-verification budget.
    // local
    fn x509_validate_path_loop(cert: X509certificate, intermediates: Vec<X509certificate>, roots: Vec<X509certificate>, now: i64, ca_below: i64, depth: i64, client_auth: bool, budget: i64) -> X509pathres {
        if ((depth > 16) || (budget <= 0)) {
            make_x509pathres(None, (if (budget <= 0) { 0 } else { budget }))
        } else {
            let r = x509_try_roots(cert, roots, now, ca_below, client_auth, budget);
            if al_truthy(&(x509pathres_ok(r))) {
                r
            } else {
                x509_try_intermediates(cert, intermediates, intermediates, roots, now, ca_below, depth, client_auth, x509pathres_budget(r))
            }
        }
    }

    /// Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
    /// spending at most x509-max-sig-checks signature verifications on the whole search.
    // local
    fn x509_validate_chain(chain: Vec<X509certificate>, roots: Vec<X509certificate>, hostname: String, now: i64) -> bool {
        if (!chain.is_none()) {
            if (!roots.is_none()) {
                if (now >= 0) {
                    if (chain.len() <= tls_max_peer_chain()) {
                        {
                            let leaf = head(chain);
                            if al_truthy(&(x509_time_valid(leaf, now))) {
                                if al_truthy(&(x509_leaf_usage_ok(leaf, None))) {
                                    if al_truthy(&(x509_endpoint_match(
                                            hostname,
                                            x509certificate_san_dns_names(leaf),
                                            x509certificate_san_ip_names(leaf),
                                            x509certificate_common_name(leaf),
                                            x509certificate_san_present(leaf)
                                        ))) {
                                        x509pathres_ok(x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0, None, x509_max_sig_checks()))
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
    /// and a path to one client trust anchor whose intermediates also permit clientAuth.
    // local
    fn x509_validate_client_chain(chain: Vec<X509certificate>, roots: Vec<X509certificate>, now: i64) -> bool {
        if (!chain.is_none()) {
            if (!roots.is_none()) {
                if (now >= 0) {
                    if (chain.len() <= tls_max_peer_chain()) {
                        {
                            let leaf = head(chain);
                            if al_truthy(&(x509_time_valid(leaf, now))) {
                                if al_truthy(&(x509_leaf_usage_ok(leaf, true))) {
                                    x509pathres_ok(x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0, true, x509_max_sig_checks()))
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Parse and verify a supported TLS 1.3 CertificateVerify signature over the transcript, using the client
    /// context when client is true (mTLS) and the server context otherwise.
    // local
    fn tls_verify_cv(msg: String, cert_pub: X509publickey, transcript: String, client: bool) -> bool {
        if (msg.len() < 8) {
            None
        } else {
            let scheme = u16_be_at(msg, 4);
            let sig_len = u16_be_at(msg, 6);
            if (!(msg.len() == al_wrap((8 + sig_len)))) {
                None
            } else {
                let sig = (&msg[8..al_wrap((8 + sig_len))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let ctx = tls_cv_context(sha256(transcript), client);
                if ((scheme == 2055) && al_eq(x509publickey_kind(cert_pub), sym("ed25519")) && (sig_len == 64)) {
                    ed25519_verify(x509publickey_key(cert_pub), ctx, sig)
                } else if ((scheme == 1027) && al_eq(x509publickey_kind(cert_pub), sym("p256"))) {
                    ecdsa_p256_verify(x509publickey_key(cert_pub), ctx, sig)
                } else if ((scheme == 2052) && al_eq(x509publickey_kind(cert_pub), sym("rsa"))) {
                    rsa_pss_sha256_verify(x509publickey_key(cert_pub), x509publickey_exponent(cert_pub), ctx, sig)
                } else {
                    None
                }
            }
        }
    }

    /// Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
    /// in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
    /// Each complete message is hashed once, regardless of where records split or coalesce it.
    /// Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
    /// alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
    /// and peer the server leaf DER.
    // local
    // !caps: (!io !fs-ro)
    fn tls_client_flight(fd: i64, hk: HashMap<Symbol, String>, tr: String, cfg: Tlsclientcfg, deadline: i64, expected: i64, seq: Word64, buf: String, pub_: X509publickey, cipher: i64, alpn: String, creq: String, peer: String) -> Option<TLSConnection> {
        let allow_ccs = ((expected == 8) && ((word64_hi(seq) == 0) && ((word64_lo(seq) == 0) && (buf == ""))));
        let part = tls_read_hs(fd, deadline, hk.get(sym("s-key")), hk.get(sym("s-iv")), seq, buf, expected, allow_ccs);
        if part.is_none() {
            tls_abort(fd)
        } else {
            let msg = al_at(part, 0);
            let rest = al_at(part, 1);
            let next = al_at(part, 2);
            if (expected == 8) {
                let ext = tls_ext_at(msg, 4);
                let sel = (if ext.is_none() { None } else { tls_ee_alpn(ext, tlsclientcfg_alpn(cfg)) });
                if sel.is_none() {
                    tls_abort(fd)
                } else {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, 1311, next, rest, pub_, cipher, sel, creq, peer)
                }
            } else if (al_at(msg, 0) == 13) {
                let algs = tls_parse_cert_request(msg);
                if algs.is_none() {
                    tls_abort(fd)
                } else {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, 11, next, rest, pub_, cipher, alpn, algs, peer)
                }
            } else if (al_at(msg, 0) == 11) {
                let require_ca = tlsclientcfg_require_ca(cfg);
                let pin = tlsclientcfg_pin(cfg);
                let ders0 = tls_extract_cert_chain(msg);
                let ders = (if (ders0.is_none() || (ders0.len() > tls_max_peer_chain())) { None } else { ders0 });
                let ed_key = (if ders.is_none() { None } else { tls_extract_cert_ed25519_pub(head(ders)) });
                let fast_key = (if ed_key.is_none() { None } else { make_x509publickey(sym("ed25519"), ed_key, 0) });
                let chain = if (al_truthy(&(require_ca)) || fast_key.is_none()) {
                    (if ders.is_none() { None } else { x509_parse_list(ders, None) })
                } else {
                    None
                };
                let leaf = (if chain.is_none() { None } else { head(chain) });
                let key = if fast_key.is_none() {
                    (if leaf.is_none() { None } else { x509certificate_public_key(leaf) })
                } else {
                    fast_key
                };
                let roots = if (!al_truthy(&(require_ca))) {
                    None
                } else {
                    x509_parse_roots(acr_tls_parse_pem(tlsclientcfg_ca_pem(cfg)), None)
                };
                let trusted = if (!al_truthy(&(require_ca))) {
                    true
                } else {
                    if (!roots.is_none()) {
                        x509_validate_chain(chain, roots, tlsclientcfg_sni(cfg), x509_now_seconds())
                    } else {
                        None
                    }
                };
                let pinned = if (pin == "") {
                    true
                } else {
                    if (!key.is_none()) {
                        if al_eq(x509publickey_kind(key), sym("ed25519")) {
                            bytes_ct_eq(x509publickey_key(key), pin)
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                };
                if (key.is_none() || (!al_truthy(&(trusted))) || (!al_truthy(&(pinned)))) {
                    tls_abort(fd)
                } else {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, 15, next, rest, key, cipher, alpn, creq, head(ders))
                }
            } else if (expected == 15) {
                if al_truthy(&(tls_verify_cv(msg, pub_, tr, None))) {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, 20, next, rest, pub_, cipher, alpn, creq, peer)
                } else {
                    tls_abort(fd)
                }
            } else if (expected == 20) {
                if ((rest == "") && al_truthy(&(tls_finished_ok(msg, hk.get(sym("s-hs")), sha256(tr))))) {
                    tls_client_send_finished(fd, hk, cfg, concat(tr, msg), cipher, alpn, creq, peer)
                } else {
                    tls_abort(fd)
                }
            } else {
                tls_abort(fd)
            }
        }
    }

    /// Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
    // local
    // !caps: (!io !fs-ro)
    fn tls_client_process_hs(fd: i64, hk: HashMap<Symbol, String>, tr: String, cfg: Tlsclientcfg, deadline: i64, cipher: i64) -> Option<TLSConnection> {
        tls_client_flight(fd, hk, tr, cfg, deadline, 8, tls_seq_zero(), "", make_x509publickey(sym("none"), "", 0), cipher, "", "", "")
    }

    /// Install application traffic keys and secrets only after the expected Finished is verified.
    // local
    fn tls_app_connection(fd: i64, ak: HashMap<Symbol, String>, client: bool, cipher: i64, alpn: String, peer: String) -> TLSConnection {
        make_tlsconnection(
            fd,
            client,
            ak.get(sym("c-key")),
            ak.get(sym("c-iv")),
            ak.get(sym("s-key")),
            ak.get(sym("s-iv")),
            tls_seq_zero(),
            tls_seq_zero(),
            ak.get(sym("c-ap")),
            ak.get(sym("s-ap")),
            make_tlsconnmeta(None, cipher, alpn, peer, "", 0)
        )
    }

    /// Send the client's second flight, then install application keys derived from the transcript through
    /// server Finished (tr). After a CertificateRequest it first sends Certificate (empty when no identity is
    /// configured or the server did not offer this key's scheme) and, with a certificate, CertificateVerify.
    // local
    // !caps: !io
    fn tls_client_send_finished(fd: i64, hk: HashMap<Symbol, String>, cfg: Tlsclientcfg, tr: String, cipher: i64, alpn: String, creq: String, peer: String) -> Option<TLSConnection> {
        let kind = tlsclientcfg_key_kind(cfg);
        let asked = (!(creq == ""));
        let use_cert = if al_truthy(&(asked)) {
            if (!tlsclientcfg_cert_chain(cfg).is_none()) {
                tls_id_offered(creq, 2, tls_key_scheme(kind))
            } else {
                None
            }
        } else {
            None
        };
        let cert_msg = (if (!al_truthy(&(asked))) { "" } else { (if al_truthy(&(use_cert)) { tls_build_cert(tlsclientcfg_cert_chain(cfg)) } else { tls_build_cert(None) }) });
        let tr2 = concat(tr, cert_msg);
        let cv = if al_truthy(&(use_cert)) {
            tls_build_cv(tlsclientcfg_key(cfg), kind, sha256(tr2), true)
        } else {
            ""
        };
        if cv.is_none() {
            tls_abort(fd)
        } else {
            let ck = hk.get(sym("c-key"));
            let civ = hk.get(sym("c-iv"));
            let fin = tls_build_finished(hk.get(sym("c-hs")), sha256(concat(tr2, cv)));
            let s1 = tls_write_hs(fd, ck, civ, tls_seq_zero(), cert_msg, 0);
            let s2 = (if s1.is_none() { None } else { tls_write_hs(fd, ck, civ, s1, cv, 0) });
            let s3 = (if s2.is_none() { None } else { tls_write_hs(fd, ck, civ, s2, fin, 0) });
            if s3.is_none() {
                tls_abort(fd)
            } else {
                tls_app_connection(fd, tls13_derive_app_secrets(hk.get(sym("hs-secret")), sha256(tr), tls_cipher_key_len(cipher)), true, cipher, alpn, peer)
            }
        }
    }

    /// Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
    // local
    fn tls_server_cfg(cert_der: String, seed: String) -> TLSServerCfg {
        make_tlsservercfg(vec![cert_der], seed, sym("ed25519"), None, None, None, 0)
    }

    /// Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
    /// timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept(lfd: i64, cert_der: String, priv_seed: String, timeout_ms: i64) -> Option<TLSConnection> {
        let fd = acr_tcp_accept(lfd, timeout_ms);
        if fd.is_none() {
            None
        } else {
            tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(timeout_ms))
        }
    }

    /// Accept with an options map (all values strings): 'key-kind ("ed25519" default, or "p256" with a
    /// 32-byte scalar from acr-tls-parse-ec-key), 'alpn (server preference, "h2,http/1.1"), 'cipher-pref
    /// ("aes128gcm" or "chacha20" to permit only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
    /// CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
    /// clients without a certificate; needs 'client-ca-pem). Invalid options return nil without accepting.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept_opts(lfd: i64, cert_der: String, key: String, opts: HashMap<Symbol, String>) -> Option<TLSConnection> {
        let cfg = acr_tls_server_cfg_opts(cert_der, key, opts);
        let timeout = tls_opt_ms(opts, sym("timeout-ms"), 10000);
        if (cfg.is_none() || (timeout < 0)) {
            None
        } else {
            let fd = acr_tcp_accept(lfd, timeout);
            if fd.is_none() {
                None
            } else {
                tls_server_hs(fd, cfg, tls_deadline(timeout))
            }
        }
    }

    /// Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
    /// client CA roots, required client certificate, and a well-formed 'timeout-ms) for reuse across many
    /// acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_server_cfg_opts(cert_der: String, key: String, opts: HashMap<Symbol, String>) -> Option<TLSServerCfg> {
        let kind_s = al_map_get_or(opts, sym("key-kind"), "ed25519");
        let kind = (if (kind_s == "p256") { sym("p256") } else { (if (kind_s == "ed25519") { sym("ed25519") } else { sym("none") }) });
        let alpn_s = al_map_get_or(opts, sym("alpn"), "");
        let ca_arg = al_map_get_or(opts, sym("client-ca-pem"), "");
        let roots = if (ca_arg == "") {
            None
        } else {
            x509_parse_roots(acr_tls_parse_pem(x509_load_ca_argument(ca_arg)), None)
        };
        let required = tls_opt_flag(opts, sym("require-client-cert"));
        let pref = tls_server_suite(al_map_get_or(opts, sym("cipher-pref"), ""));
        let timeout = tls_opt_ms(opts, sym("timeout-ms"), 10000);
        if (al_eq(kind, sym("none")) ||
            (!(key.len() == 32)) ||
            (al_eq(kind, sym("p256")) && (!al_truthy(&(p256_scalar_ok(key))))) ||
            (cert_der == "") ||
            (!(al_truthy(&(tls_alpn_csv_ok(alpn_s, 0))))) ||
            (pref < 0) ||
            (timeout < 0) ||
            ((!(ca_arg == "")) && roots.is_none()) ||
            (al_truthy(&(required)) && roots.is_none())) {
            None
        } else {
            make_tlsservercfg(
                vec![cert_der],
                (if al_eq(kind, sym("ed25519")) { concat(key, ed25519_pubkey(key)) } else { key }),
                kind,
                tls_alpn_csv(alpn_s, 0, None),
                roots,
                required,
                pref
            )
        }
    }

    /// A server key is a 32-byte Ed25519 seed or P-256 scalar, or an Ed25519 seed followed by its public key as
    /// acr-tls-server-cfg-opts stores it, so each handshake signs with one scalar multiplication.
    // local
    fn tls_server_key_ok(cfg: TLSServerCfg) -> bool {
        let n = tlsservercfg_key(cfg).len();
        ((n == 32) || ((n == 64) && al_eq(tlsservercfg_key_kind(cfg), sym("ed25519"))))
    }

    /// Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
    /// accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
    /// timeout-ms bounds the whole handshake; on failure the socket is closed and nil returned.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept_fd_opts(fd: i64, cfg: TLSServerCfg, timeout_ms: i64) -> Option<TLSConnection> {
        tls_server_hs(fd, cfg, tls_deadline(timeout_ms))
    }

    /// Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
    /// configured one if offered), provided it offers this key's signature scheme and, when both sides list
    /// ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
    // local
    fn tls_server_pick(hello: Tlshello, cfg: TLSServerCfg) -> i64 {
        let suites = al_at(hello, 2);
        let pref = tlsservercfg_cipher_pref(cfg);
        let cipher = (if (pref == 0) { head(suites) } else { (if al_truthy(&(i64_member(pref, suites))) { pref } else { 0 }) });
        let salpn = tlsservercfg_alpn(cfg);
        let calpn = al_at(hello, 3);
        if ((cipher == 0) ||
            (!(al_truthy(&(tls_id_offered(al_at(hello, 4), 2, tls_key_scheme(tlsservercfg_key_kind(cfg)))))))) {
            0
        } else if ((!salpn.is_none()) && (!calpn.is_none()) && (tls_alpn_select(salpn, calpn) == "")) {
            0
        } else {
            cipher
        }
    }

    /// Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
    /// so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
    /// the socket is closed and nil returned.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept_fd(fd: i64, cert_der: String, priv_seed: String, timeout_ms: i64) -> Option<TLSConnection> {
        tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(timeout_ms))
    }

    /// Reassemble and validate ClientHello before deriving keys or writing the server flight. A hello that
    /// supports X25519 without sending its share gets exactly one HelloRetryRequest (RFC 8446 4.1.1).
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_hs(fd: i64, cfg: TLSServerCfg, deadline: i64) -> Option<TLSConnection> {
        let rec = tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 1, None);
        if (rec.is_none() ||
            (!(al_at(rec, 1) == "")) ||
            (tls_build_cert(tlsservercfg_chain(cfg)).len() > 262144) ||
            (!al_truthy(&(tls_server_key_ok(cfg))))) {
            tls_abort(fd)
        } else {
            let ch = al_at(rec, 0);
            let hello = tls_parse_client_hello(ch);
            if hello.is_none() {
                tls_abort(fd)
            } else {
                let cipher = tls_server_pick(hello, cfg);
                if (cipher == 0) {
                    tls_abort(fd)
                } else if (al_at(hello, 0) == "") {
                    tls_server_retry(fd, cfg, deadline, ch, hello, cipher)
                } else {
                    tls_server_hello(fd, cfg, deadline, ch, hello, cipher, None)
                }
            }
        }
    }

    /// Send HelloRetryRequest (plus the compatibility CCS), then require the second ClientHello to carry an
    /// X25519 share, the same session ID and the retry's suite. The transcript restarts with message_hash(ClientHello1).
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_retry(fd: i64, cfg: TLSServerCfg, deadline: i64, ch1: String, hello1: Tlshello, cipher: i64) -> Option<TLSConnection> {
        let sid = al_at(hello1, 1);
        let hrr = tls_build_hrr(sid, cipher);
        let sent = (
            (!(tls_write_record(fd, 22, hrr)).is_none()) &&
            ((sid == "") || (!(tls_write_record(fd, 20, bytes_byte(1))).is_none()))
        );
        let rec = if al_truthy(&(sent)) {
            tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 1, true)
        } else {
            None
        };
        if (rec.is_none() || (!(al_at(rec, 1) == ""))) {
            tls_abort(fd)
        } else {
            let ch2 = al_at(rec, 0);
            let hello = tls_parse_client_hello(ch2);
            if hello.is_none() {
                tls_abort(fd)
            } else if ((al_at(hello, 0) == "") ||
                (!(al_at(hello, 1) == sid)) ||
                (tls_server_pick(hello, cfg) == 0) ||
                (!(al_truthy(&(i64_member(cipher, al_at(hello, 2))))))) {
                tls_abort(fd)
            } else {
                tls_server_hello(fd, cfg, deadline, concat(bytes_byte(254), bytes_u24_be(32), sha256(ch1), hrr, ch2), hello, cipher, true)
            }
        }
    }

    /// Answer with ServerHello after the transcript prefix, sending the compatibility CCS once (unless a
    /// retry already did) for a nonempty legacy session ID, then write the encrypted server flight.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_hello(fd: i64, cfg: TLSServerCfg, deadline: i64, prefix: String, hello: Tlshello, cipher: i64, ccs_sent: bool) -> Option<TLSConnection> {
        let rnd = random32_pair();
        let priv_ = head(rnd);
        let shared = tls_shared_secret(priv_, al_at(hello, 0));
        let sid = al_at(hello, 1);
        if shared.is_none() {
            tls_abort(fd)
        } else {
            let sh = tls_build_server_hello(tail(rnd), x25519_base(priv_), sid, cipher);
            let tr = concat(prefix, sh);
            let hk = tls13_derive_hs_secrets(shared, sha256(tr), tls_cipher_key_len(cipher));
            if ((tls_write_record(fd, 22, sh)).is_none() ||
                ((!al_truthy(&(ccs_sent))) &&
                    (!(sid == "")) &&
                    (tls_write_record(fd, 20, bytes_byte(1))).is_none())) {
                tls_abort(fd)
            } else {
                tls_server_send_flight(fd, cfg, hk, tr, deadline, cipher, tls_alpn_select(tlsservercfg_alpn(cfg), al_at(hello, 3)))
            }
        }
    }

    /// Write EncryptedExtensions, CertificateRequest (when client roots are configured), Certificate,
    /// CertificateVerify and Finished, splitting large messages without resetting their sequence number.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_send_flight(fd: i64, cfg: TLSServerCfg, hk: HashMap<Symbol, String>, tr: String, deadline: i64, cipher: i64, alpn: String) -> Option<TLSConnection> {
        let sk = hk.get(sym("s-key"));
        let iv = hk.get(sym("s-iv"));
        let ee = tls_build_ee(alpn);
        let cr = (if tlsservercfg_client_roots(cfg).is_none() { "" } else { tls_build_cert_request() });
        let cert = tls_build_cert(tlsservercfg_chain(cfg));
        let tr_2 = concat(tr, ee, cr, cert);
        let cv = tls_build_cv(tlsservercfg_key(cfg), tlsservercfg_key_kind(cfg), sha256(tr_2), None);
        if cv.is_none() {
            tls_abort(fd)
        } else {
            let tr_3 = concat(tr_2, cv);
            let fin = tls_build_finished(hk.get(sym("s-hs")), sha256(tr_3));
            let seq = tls_write_hs(fd, sk, iv, tls_seq_zero(), ee, 0);
            let seq_2 = (if seq.is_none() { None } else { tls_write_hs(fd, sk, iv, seq, cr, 0) });
            let seq_3 = (if seq_2.is_none() { None } else { tls_write_hs(fd, sk, iv, seq_2, cert, 0) });
            let seq_4 = (if seq_3.is_none() { None } else { tls_write_hs(fd, sk, iv, seq_3, cv, 0) });
            let seq_5 = (if seq_4.is_none() { None } else { tls_write_hs(fd, sk, iv, seq_4, fin, 0) });
            if seq_5.is_none() {
                tls_abort(fd)
            } else {
                tls_server_read_fin(fd, cfg, hk, concat(tr_3, fin), deadline, cipher, alpn)
            }
        }
    }

    /// Read the client's second flight. Without client authentication only Finished is expected; otherwise
    /// Certificate comes first, and an empty one is accepted only when a client certificate is optional.
    /// tr runs through server Finished and keys the application secrets.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_read_fin(fd: i64, cfg: TLSServerCfg, hk: HashMap<Symbol, String>, tr: String, deadline: i64, cipher: i64, alpn: String) -> Option<TLSConnection> {
        if tlsservercfg_client_roots(cfg).is_none() {
            tls_server_client_fin(fd, hk, tr, tr, deadline, tls_seq_zero(), "", true, cipher, alpn, "")
        } else {
            let cm = tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), tls_seq_zero(), "", 11, true);
            if cm.is_none() {
                tls_abort(fd)
            } else if al_truthy(&(tls_empty_cert_msg(al_at(cm, 0)))) {
                if al_truthy(&(tlsservercfg_require_client(cfg))) {
                    tls_abort(fd)
                } else {
                    tls_server_client_fin(fd, hk, tr, concat(tr, al_at(cm, 0)), deadline, al_at(cm, 2), al_at(cm, 1), None, cipher, alpn, "")
                }
            } else {
                tls_server_client_cert(fd, cfg, hk, tr, deadline, cm, cipher, alpn)
            }
        }
    }

    /// Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
    /// CertificateVerify must sign the transcript through that Certificate with the client context.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_client_cert(fd: i64, cfg: TLSServerCfg, hk: HashMap<Symbol, String>, tr: String, deadline: i64, cm: Tlshandshake, cipher: i64, alpn: String) -> Option<TLSConnection> {
        let msg = al_at(cm, 0);
        let ders = tls_extract_cert_chain(msg);
        let chain = if (ders.is_none() || (ders.len() > tls_max_client_chain())) {
            None
        } else {
            x509_parse_list(ders, None)
        };
        let trusted = if (!chain.is_none()) {
            x509_validate_client_chain(chain, tlsservercfg_client_roots(cfg), x509_now_seconds())
        } else {
            None
        };
        if (!al_truthy(&(trusted))) {
            tls_abort(fd)
        } else {
            let tr2 = concat(tr, msg);
            let cv = tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), al_at(cm, 2), al_at(cm, 1), 15, None);
            if (cv.is_none() ||
                (!(al_truthy(&(tls_verify_cv(al_at(cv, 0), x509certificate_public_key(head(chain)), tr2, true)))))) {
                tls_abort(fd)
            } else {
                tls_server_client_fin(fd, hk, tr, concat(tr2, al_at(cv, 0)), deadline, al_at(cv, 2), al_at(cv, 1), None, cipher, alpn, head(ders))
            }
        }
    }

    /// Verify the reassembled client Finished over ftr (the transcript through the client's last message),
    /// then derive application keys from tr (through server Finished).
    // local
    // !caps: !io
    fn tls_server_client_fin(fd: i64, hk: HashMap<Symbol, String>, tr: String, ftr: String, deadline: i64, seq: Word64, buf: String, allow_ccs: bool, cipher: i64, alpn: String, peer: String) -> Option<TLSConnection> {
        let fin = tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), seq, buf, 20, allow_ccs);
        if ((!fin.is_none()) &&
            (al_at(fin, 1) == "") &&
            al_truthy(&(tls_finished_ok(al_at(fin, 0), hk.get(sym("c-hs")), sha256(ftr))))) {
            tls_app_connection(fd, tls13_derive_app_secrets(hk.get(sym("hs-secret")), sha256(tr), tls_cipher_key_len(cipher)), None, cipher, alpn, peer)
        } else {
            tls_abort(fd)
        }
    }

    /// Whether this side still owes the peer its own KeyUpdate.
    // local
    fn tls_update_owed(c: TLSConnection) -> bool {
        tlsconnmeta_update_owed(tlsconnection_meta(c))
    }

    /// Copy the state with one direction's traffic secret, key, IV and sequence replaced.
    // local
    fn tls_set_dir(c: TLSConnection, client_dir: bool, secret: String, key: String, iv: String, seq: Word64, owed: bool) -> TLSConnection {
        make_tlsconnection(
            tlsconnection_fd(c),
            tlsconnection_client(c),
            (if al_truthy(&(client_dir)) { key } else { tlsconnection_c_key(c) }),
            (if al_truthy(&(client_dir)) { iv } else { tlsconnection_c_iv(c) }),
            (if al_truthy(&(client_dir)) { tlsconnection_s_key(c) } else { key }),
            (if al_truthy(&(client_dir)) { tlsconnection_s_iv(c) } else { iv }),
            (if al_truthy(&(client_dir)) { seq } else { tlsconnection_c_seq(c) }),
            (if al_truthy(&(client_dir)) { tlsconnection_s_seq(c) } else { seq }),
            (if al_truthy(&(client_dir)) { secret } else { tlsconnection_c_secret(c) }),
            (if al_truthy(&(client_dir)) { tlsconnection_s_secret(c) } else { secret }),
            tlsconnmeta_with_update_owed(tlsconnection_meta(c), owed)
        )
    }

    /// Copy the state with one current direction's record sequence advanced.
    // local
    fn tls_update_seq(c: TLSConnection, client_dir: bool, seq: Word64) -> TLSConnection {
        tls_set_dir(c, client_dir, (if al_truthy(&(client_dir)) { tlsconnection_c_secret(c) } else { tlsconnection_s_secret(c) }), (if al_truthy(&(client_dir)) { tlsconnection_c_key(c) } else { tlsconnection_s_key(c) }), (if al_truthy(&(client_dir)) { tlsconnection_c_iv(c) } else { tlsconnection_s_iv(c) }), seq, tls_update_owed(c))
    }

    /// RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor, restart its
    /// sequence at zero, and record whether this side now owes the peer a KeyUpdate.
    // local
    fn tls_rotate(c: TLSConnection, client_dir: bool, owed: bool) -> TLSConnection {
        let next = hkdf_expand_label((if al_truthy(&(client_dir)) { tlsconnection_c_secret(c) } else { tlsconnection_s_secret(c) }), "traffic upd", "", 32);
        tls_set_dir(c, client_dir, next, hkdf_expand_label(next, "key", "", tls_cipher_key_len(acr_tls_cipher(c))), hkdf_expand_label(next, "iv", "", 12), tls_seq_zero(), owed)
    }

    /// This endpoint's write sequence (the client direction for a client).
    // local
    fn tls_write_seq(c: TLSConnection) -> Word64 {
        if al_truthy(&(tlsconnection_client(c))) {
            tlsconnection_c_seq(c)
        } else {
            tlsconnection_s_seq(c)
        }
    }

    /// Send KeyUpdate under the current write key, then switch this side's sending keys (RFC 8446 4.6.3).
    // local
    // !caps: !io
    fn tls_send_key_update(c: TLSConnection, request: bool) -> Option<TLSConnection> {
        let client = tlsconnection_client(c);
        let seq = tls_write_seq(c);
        if ((!al_truthy(&(tls_seq_ok(seq)))) ||
            (tls_write_enc(tlsconnection_fd(c), (if al_truthy(&(client)) { tlsconnection_c_key(c) } else { tlsconnection_s_key(c) }), (if al_truthy(&(client)) { tlsconnection_c_iv(c) } else { tlsconnection_s_iv(c) }), seq, 22, concat(bytes_byte(24), bytes_u24_be(1), bytes_byte((if al_truthy(&(request)) { 1 } else { 0 }))))).is_none()) {
            None
        } else {
            tls_rotate(c, client, None)
        }
    }

    /// Write application records without wrapping or resetting the current key's sequence.
    // local
    // !caps: !io
    fn tls_write_loop(conn: TLSConnection, key: String, iv: String, data: String, off: i64, seq: Word64) -> Option<TLSConnection> {
        if (off >= data.len()) {
            tls_update_seq(conn, tlsconnection_client(conn), seq)
        } else {
            let fd = tlsconnection_fd(conn);
            let end = tls_chunk_end(data, off);
            let wr = tls_write_enc(fd, key, iv, seq, 23, (&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if wr.is_none() {
                tls_abort(fd)
            } else {
                tls_write_loop(conn, key, iv, data, end, tls_seq_next(seq))
            }
        }
    }

    /// Write application data, first sending any KeyUpdate the peer requested.
    /// Use only the returned state; nil is terminal and already closes the socket.
    // !caps: !io
    pub fn acr_tls_write(conn: TLSConnection, data: String) -> Option<TLSConnection> {
        let c = (if al_truthy(&(tls_update_owed(conn))) { tls_send_key_update(conn, None) } else { conn });
        if (c.is_none() || (!al_truthy(&(tls_seq_ok(tls_write_seq(c)))))) {
            tls_abort(tlsconnection_fd(conn))
        } else {
            let client = tlsconnection_client(c);
            tls_write_loop(c, (if al_truthy(&(client)) { tlsconnection_c_key(c) } else { tlsconnection_s_key(c) }), (if al_truthy(&(client)) { tlsconnection_c_iv(c) } else { tlsconnection_s_iv(c) }), data, 0, tls_write_seq(c))
        }
    }

    /// Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
    /// Use only the returned state; nil is terminal and already closes the socket.
    // !caps: !io
    pub fn acr_tls_key_update(conn: TLSConnection, request_peer: bool) -> Option<TLSConnection> {
        let c = tls_send_key_update(conn, request_peer);
        if c.is_none() {
            tls_abort(tlsconnection_fd(conn))
        } else {
            c
        }
    }

    /// Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
    /// with nothing held (it changes keys); it installs the peer's next secret, and update_requested makes
    /// this side owe its own KeyUpdate before its next application data.
    // local
    fn tls_ph_apply(c: TLSConnection, msgs: Vec<String>, aligned: bool) -> Option<TLSConnection> {
        if msgs.is_none() {
            c
        } else {
            let m = head(msgs);
            if (al_at(m, 0) == 4) {
                if al_truthy(&(tls_ticket_ok(m))) {
                    tls_ph_apply(c, tail(msgs), aligned)
                } else {
                    None
                }
            } else if ((al_at(m, 0) == 24) && al_truthy(&(aligned)) && tail(msgs).is_none() && (al_at(m, 4) <= 1)) {
                tls_rotate(c, (!al_truthy(&(tlsconnection_client(c)))), al_or(tls_update_owed(c), || (al_at(m, 4) == 1)))
            } else {
                None
            }
        }
    }

    /// Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
    /// reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
    /// budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
    // local
    // !caps: !io
    fn tls_read_loop<R>(conn: TLSConnection, deadline: i64, pend: Vec<String>, have: i64, want: i64, budget: i64) -> Option<(TLSConnection, R)> {
        let client = tlsconnection_client(conn);
        let seq = (if al_truthy(&(client)) { tlsconnection_s_seq(conn) } else { tlsconnection_c_seq(conn) });
        if ((budget <= 0) || (!al_truthy(&(tls_seq_ok(seq))))) {
            None
        } else {
            let m = tlsconnection_meta(conn);
            let rr = tls_buf_record(tlsconnection_fd(conn), tlsconnmeta_rbuf(m), tlsconnmeta_roff(m), deadline);
            let rec = (if rr.is_none() { None } else { al_at(rr, 0) });
            let dec = if rec.is_none() {
                None
            } else {
                tls_decrypt_record(rec, (if al_truthy(&(client)) { tlsconnection_s_key(conn) } else { tlsconnection_c_key(conn) }), (if al_truthy(&(client)) { tlsconnection_s_iv(conn) } else { tlsconnection_c_iv(conn) }), seq)
            };
            if dec.is_none() {
                None
            } else {
                let ct = head(dec);
                let body = tail(dec);
                let c1 = tls_update_seq(conn, (!al_truthy(&(client))), tls_seq_next(seq));
                let m1 = tlsconnmeta_with_rbuf(tlsconnection_meta(c1), (if rr.is_none() { "" } else { al_at(rr, 1) }));
                let next = tlsconnection_with_meta(
                    c1,
                    tlsconnmeta_with_roff(m1, (if rr.is_none() { 0 } else { al_at(rr, 2) }))
                );
                if (ct == 22) {
                    let sp = tls_ph_split(body, 0, pend, have, want, None, client);
                    if sp.is_none() {
                        None
                    } else {
                        let c2 = tls_ph_apply(next, al_at(sp, 0), (al_at(sp, 2) == 0));
                        if c2.is_none() {
                            None
                        } else {
                            tls_read_loop(c2, deadline, al_at(sp, 1), al_at(sp, 2), al_at(sp, 3), al_wrap((budget - 1)))
                        }
                    }
                } else if (!(have == 0)) {
                    None
                } else if ((ct == 23) ||
                    ((ct == 21) && (body.len() == 2) && (al_at(body, 0) == 1) && (al_at(body, 1) == 0))) {
                    cons(next, (if (ct == 23) { body } else { sym("eof") }))
                } else {
                    None
                }
            }
        }
    }

    /// Join socket reads (newest first in acc) until have reaches need, sharing one deadline; nil on EOF, error or
    /// timeout (acr-tls-read's nil is terminal, so bytes read before it are dropped as the exact reader dropped them).
    /// A read asks for 4 KiB, the runtime's stack-buffer size, or for the missing bytes plus 4 KiB.
    // local
    // !caps: !io
    fn tls_fill_loop(fd: i64, have: i64, need: i64, deadline: i64, acc: Vec<String>) -> Option<String> {
        if (have >= need) {
            if tail(acc).is_none() {
                head(acc)
            } else {
                bytes_concat(reverse(acc))
            }
        } else {
            let miss = al_wrap((need - have));
            let c = acr_tcp_read_opt(
                fd,
                (if (miss > 4096) { al_wrap((miss + 4096)) } else { 4096 }),
                tls_ms_left(deadline)
            );
            if (c.is_none() || (c.len() == 0)) {
                None
            } else {
                tls_fill_loop(fd, al_wrap((have + c.len())), need, deadline, cons(c, acc))
            }
        }
    }

    /// Read-ahead buffer buf extended to at least need bytes.
    // local
    // !caps: !io
    fn tls_fill(fd: i64, buf: String, need: i64, deadline: i64) -> Option<String> {
        if (buf.len() >= need) {
            buf
        } else if (buf.len() == 0) {
            tls_fill_loop(fd, 0, need, deadline, None)
        } else {
            tls_fill_loop(fd, buf.len(), need, deadline, vec![buf])
        }
    }

    /// The read-ahead bytes buf[off..] extended to at least need bytes (from offset 0 once anything is read).
    // local
    // !caps: !io
    fn tls_fill_at(fd: i64, buf: String, off: i64, need: i64, deadline: i64) -> Option<String> {
        tls_fill(fd, if (off == 0) {
            buf
        } else {
            (&buf[off..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }, need, deadline)
    }

    /// Slice one bounded record out of the read-ahead bytes buf[off..], reading only what is missing, and return it with
    /// the buffer and offset of the bytes after it: queued small records cost one socket read between them instead of
    /// two per record, and slicing never copies the unread tail.
    // local
    // !caps: !io
    fn tls_buf_record(fd: i64, buf: String, off: i64, deadline: i64) -> P {
        let result = {
            let ok5 = (al_wrap((buf.len() - off)) >= 5);
            let b0 = (if al_truthy(&(ok5)) { buf } else { tls_fill_at(fd, buf, off, 5, deadline) });
            let b: String = (if b0.is_none() { "" } else { b0 });
            let o = (if al_truthy(&(ok5)) { off } else { 0 });
            let hdr = if b0.is_none() {
                ""
            } else {
                (&b[o..al_wrap((o + 5))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            };
            if (!al_truthy(&(tls_record_header_ok(hdr)))) {
                None
            } else {
                let n = al_wrap((5 + u16_be_at(hdr, 3)));
                let okb = (al_wrap((b.len() - o)) >= n);
                let all = (if al_truthy(&(okb)) { b } else { tls_fill_at(fd, b, o, n, deadline) });
                let o2 = (if al_truthy(&(okb)) { o } else { 0 });
                let end = al_wrap((o2 + n));
                if all.is_none() {
                    None
                } else if (end == all.len()) {
                    vec![
                        vec![
                            al_at(hdr, 0),
                            hdr,
                            (&all[al_wrap((o2 + 5))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        ],
                        "",
                        0
                    ]
                } else {
                    vec![
                        vec![
                            al_at(hdr, 0),
                            hdr,
                            (&all[al_wrap((o2 + 5))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        ],
                        all,
                        end
                    ]
                }
            }
        };
        debug_assert!(al_truthy(&(tuple(tlsrecord, str, i64))));
        result
    }

    /// Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
    /// its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
    // local
    fn tls_post_hs_self_check() -> bool {
        let sec = zero_bytes(32);
        let iv = zero_bytes(12);
        let conn = make_tlsconnection(
            -1,
            true,
            sec,
            iv,
            sec,
            iv,
            tls_seq_zero(),
            make_word64(0, 7),
            sec,
            sec,
            make_tlsconnmeta(None, 4867, "", "", "", 0)
        );
        let ku = concat(bytes_byte(24), bytes_u24_be(1), bytes_byte(1));
        let nst = concat(bytes_byte(4), bytes_u24_be(15), bytes_u32_be(3600), bytes_u32_be(0), bytes_byte(1), "a", bytes_u16_be(1), "b", bytes_u16_be(0));
        let both = tls_ph_split(concat(nst, ku), 0, None, 0, -1, None, true);
        let rot = (if both.is_none() { None } else { tls_ph_apply(conn, al_at(both, 0), (al_at(both, 2) == 0)) });
        let half = tls_ph_split(
            (&ku[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            0,
            None,
            0,
            -1,
            None,
            true
        );
        let rest = if half.is_none() {
            None
        } else {
            tls_ph_split(
                (&ku[2..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                0,
                al_at(half, 1),
                al_at(half, 2),
                al_at(half, 3),
                None,
                true
            )
        };
        let late = tls_ph_split(concat(ku, nst), 0, None, 0, -1, None, true);
        if (!rot.is_none()) {
            if al_truthy(&(tls_update_owed(rot))) {
                (
                    (tlsconnection_s_secret(rot) == hkdf_expand_label(sec, "traffic upd", "", 32)) &&
                    (
                        (word64_be(tlsconnection_s_seq(rot)) == word64_be(tls_seq_zero())) &&
                        (
                            (tlsconnection_c_secret(rot) == sec) &&
                            (
                                (!half.is_none()) &&
                                (
                                    (al_at(half, 0)).is_none() &&
                                    (
                                        (al_at(half, 2) == 2) &&
                                        (
                                            (!rest.is_none()) &&
                                            (
                                                ((al_at(rest, 0)).len() == 1) &&
                                                (
                                                    (al_at(rest, 2) == 0) &&
                                                    (
                                                        (!late.is_none()) &&
                                                        (
                                                            (tls_ph_apply(conn, al_at(late, 0), true)).is_none() &&
                                                            (
                                                                (tls_ph_apply(conn, vec![concat(bytes_byte(24), bytes_u24_be(1), bytes_byte(2))], true)).is_none() &&
                                                                (
                                                                    (tls_ph_split(nst, 0, None, 0, -1, None, None)).is_none() &&
                                                                    (
                                                                        (tls_ph_split(concat(bytes_byte(13), bytes_u24_be(1), bytes_byte(0)), 0, None, 0, -1, None, true)).is_none() &&
                                                                        (tls_ph_split(concat(bytes_byte(24), bytes_u24_be(2), bytes_u16_be(0)), 0, None, 0, -1, None, true)).is_none()
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
    /// timeout-ms bounds the whole call. nil is terminal, including timeout; the caller must close the socket.
    // !caps: !io
    pub fn acr_tls_read<R>(conn: TLSConnection, timeout_ms: i64) -> Option<(TLSConnection, R)> {
        tls_read_loop(conn, tls_deadline(timeout_ms), None, 0, -1, 32)
    }

    /// Send close_notify when the write sequence is still usable but keep the socket open, so a server can drain
    /// pipelined input before closing (RFC 9112 9.6). Returns whether the alert was written; conn is spent either way.
    // !caps: !io
    pub fn acr_tls_close_notify(conn: TLSConnection) -> bool {
        let client = tlsconnection_client(conn);
        (!(tls_write_enc(tlsconnection_fd(conn), (if al_truthy(&(client)) { tlsconnection_c_key(conn) } else { tlsconnection_s_key(conn) }), (if al_truthy(&(client)) { tlsconnection_c_iv(conn) } else { tlsconnection_s_iv(conn) }), tls_write_seq(conn), 21, bytes_u16_be(256))).is_none())
    }

    /// Send close_notify when the write sequence is still usable, then release the socket once.
    // !caps: !io
    pub fn acr_tls_close(conn: TLSConnection) -> bool {
        let fd = tlsconnection_fd(conn);
        acr_tls_close_notify(conn);
        acr_tcp_close(fd)
    }

    /// Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256) or 4867 (TLS_CHACHA20_POLY1305_SHA256).
    pub fn acr_tls_cipher(conn: TLSConnection) -> i64 {
        tlsconnmeta_cipher(tlsconnection_meta(conn))
    }

    /// Negotiated ALPN protocol, or "" when none was agreed.
    pub fn acr_tls_alpn(conn: TLSConnection) -> String {
        tlsconnmeta_alpn(tlsconnection_meta(conn))
    }

    /// Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response.
    pub fn acr_tls_update_owed(conn: TLSConnection) -> bool {
        tls_update_owed(conn)
    }

    /// DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
    /// verified client certificate on an mTLS server connection, or "" when the peer sent none.
    pub fn acr_tls_peer_cert(conn: TLSConnection) -> String {
        tlsconnmeta_peer_cert(tlsconnection_meta(conn))
    }

    /// Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn https_conn_actor<R>(fd: i64, cert_der: String, priv_seed: String, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>, reaper: Pid<Tlshttpsreapermsg>) -> bool {
        acr_https_handle_conn(fd, cert_der, priv_seed, handler);
        {
            let me: Pid<Httpsworkermsg> = self_();
            send(reaper, cons(sym("closed"), cons(me, None)));
        }
        true
    }

    /// Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
    /// killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
    /// After 'stop it exits once every worker has finished.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn https_reaper<R>(cert_der: String, priv_seed: String, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>, active: HashMap<Pid<Httpsworkermsg>, i64>, stopping: bool) -> bool {
        if (al_truthy(&(stopping)) && (active.len() == 0)) {
            true
        } else {
            let msg = recv();
            if (pairp(msg) && al_eq(head(msg), sym("accept"))) {
                let fd = nth(1, msg);
                let me: Pid<Tlshttpsreapermsg> = self_();
                let w: Pid<Httpsworkermsg> = spawn(
                    (|| {
                        https_conn_actor(fd, cert_der, priv_seed, handler, me)
                    }),
                    None
                );
                monitor(w);
                https_reaper(cert_der, priv_seed, handler, map_put(active, w, fd), stopping)
            } else if (pairp(msg) &&
                (al_eq(head(msg), sym("closed")) || al_eq(head(msg), sym("down"))) &&
                active.contains_key(nth(1, msg))) {
                if al_eq(head(msg), sym("down")) {
                    acr_tcp_close(active.get(nth(1, msg)));
                }
                https_reaper(cert_der, priv_seed, handler, map_del(active, nth(1, msg)), stopping)
            } else if al_eq(msg, sym("stop")) {
                https_reaper(cert_der, priv_seed, handler, active, true)
            } else {
                https_reaper(cert_der, priv_seed, handler, active, stopping)
            }
        }
    }

    /// Start HTTPS with a handler receiving :method, :path, :query and :body strings.
    /// The returned listener handle supplies the bound port and supports stop.
    // !caps: (!io !fs-ro !actors !e)
    pub fn acr_https_start<R>(port: i64, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>, cert_der: String, priv_seed: String) -> HashMap<Symbol, i64> {
        let lr = acr_tcp_listen(port);
        if lr.is_none() {
            panic!("{}", "acr-https-start: cannot listen");
        } else {
            let lfd = head(lr);
            let actual_port = tail(lr);
            let parent = self_();
            let reaper = spawn(
                (|| {
                    https_reaper(cert_der, priv_seed, handler, HashMap::new(), None)
                }),
                None
            );
            let srv_pid = spawn(
                (|| {
                    send(parent, vec![sym("ready"), actual_port]);
                    acr_https_accept_loop(lfd, reaper)
                }),
                None
            );
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    panic!("{}", "acr-https-start timeout");
                }
                Some(__xar_m) => {
                    if (is_pair(__xar_m) && (head(__xar_m) == sym("ready")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                        let p = head(tail(__xar_m));
                        HashMap::from([(sym("lfd"), lfd), (sym("port"), p)])
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Get HTTPS server port.
    pub fn acr_https_port(handle: HashMap<Symbol, i64>) -> i64 {
        handle.get(sym("port"))
    }

    /// Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper.
    // !caps: (!io !actors)
    pub fn acr_https_stop(handle: HashMap<Symbol, i64>) -> bool {
        acr_tcp_close(handle.get(sym("lfd")));
        true
    }

    /// Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
    /// Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
    /// Application Data records are tolerated, so an empty-record peer fails fast.
    // local
    // !caps: !io
    fn acr_https_read_req_loop(conn: TLSConnection, deadline: i64, acc: Httpacc, max_len: i64, rem_empty: i64) -> Option<(TLSConnection, String)> {
        if (httpacc_want(acc) == -2) {
            cons(conn, http_acc_bytes(acc))
        } else if ((httpacc_want(acc) >= 0) && (httpacc_total(acc) >= httpacc_want(acc))) {
            cons(
                conn,
                (&http_acc_bytes(acc)[0..httpacc_want(acc)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else {
            let rd = acr_tls_read(conn, tls_ms_left(deadline));
            if (rd.is_none() || al_eq(tail(rd), sym("eof"))) {
                None
            } else if (tail(rd).len() == 0) {
                if (rem_empty <= 0) {
                    None
                } else {
                    acr_https_read_req_loop(head(rd), deadline, acc, max_len, al_wrap((rem_empty - 1)))
                }
            } else {
                let next = http_acc_push(acc, tail(rd), max_len);
                if next.is_none() {
                    None
                } else {
                    acr_https_read_req_loop(head(rd), deadline, next, max_len, 16)
                }
            }
        }
    }

    /// Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn acr_https_handle_conn<R>(fd: i64, cert_der: String, priv_seed: String, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>) -> bool {
        let conn = tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(10000));
        if conn.is_none() {
            None
        } else {
            let rd = acr_https_read_req_loop(conn, tls_deadline(30000), http_acc_new(), 4194304, 16);
            if rd.is_none() {
                acr_tcp_close(tlsconnection_fd(conn))
            } else {
                let conn2 = head(rd);
                let resp_wire = build_http_resp(call_http_handler(handler, tail(rd)));
                let conn3 = acr_tls_write(conn2, resp_wire);
                if conn3.is_none() {
                    None
                } else {
                    acr_tls_close(conn3)
                }
            }
        }
    }

    /// Make HTTPS GET request (unpinned).
    // !caps: (!io !fs-ro)
    pub fn acr_https_get(host: String, port: i64, path: String) -> Option<String> {
        acr_https_request(host, port, "GET", path, "", 10000)
    }

    /// Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
    // !caps: (!io !fs-ro)
    pub fn acr_https_get_pinned(host: String, port: i64, path: String, expected_pub: String) -> Option<String> {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            acr_https_request_impl(host, port, "GET", path, "", expected_pub, 10000)
        }
    }

    /// Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity.
    // !caps: (!io !fs-ro)
    pub fn acr_https_get_ca(host: String, port: i64, path: String, ca_pem_or_path: String) -> Option<String> {
        acr_https_request_ca(host, port, host, "GET", path, "", ca_pem_or_path, 10000)
    }

    /// Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
    /// linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
    // local
    // !caps: !io
    fn acr_https_read_loop(conn: TLSConnection, deadline: i64, acc: Httpacc, max_len: i64, rem_empty: i64) -> Option<(TLSConnection, String)> {
        if ((httpacc_want(acc) >= 0) && (httpacc_total(acc) >= httpacc_want(acc))) {
            cons(conn, http_acc_bytes(acc))
        } else {
            let rd = acr_tls_read(conn, tls_ms_left(deadline));
            if rd.is_none() {
                None
            } else if al_eq(tail(rd), sym("eof")) {
                cons(head(rd), http_acc_bytes(acc))
            } else if (tail(rd).len() == 0) {
                if (rem_empty <= 0) {
                    None
                } else {
                    acr_https_read_loop(head(rd), deadline, acc, max_len, al_wrap((rem_empty - 1)))
                }
            } else {
                let next = http_acc_push(acc, tail(rd), max_len);
                if next.is_none() {
                    None
                } else {
                    acr_https_read_loop(head(rd), deadline, next, max_len, 16)
                }
            }
        }
    }

    /// Internal HTTPS request implementation with optional Ed25519 pubkey pinning. timeout-ms bounds the
    /// whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
    // local
    // !caps: (!io !fs-ro)
    fn acr_https_request_impl(host: String, port: i64, method: String, path: String, body: String, pin_pub: String, timeout_ms: i64) -> Option<String> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        if (!(al_truthy(&(https_wire_atom_p(host))) &&
            al_truthy(&(https_wire_atom_p(method))) &&
            al_truthy(&(https_wire_atom_p(req_path))))) {
            None
        } else {
            let deadline = tls_deadline(timeout_ms);
            let conn = if (pin_pub.len() > 0) {
                acr_tls_connect_pinned(host, port, pin_pub, timeout_ms)
            } else {
                acr_tls_connect(host, port, timeout_ms)
            };
            acr_https_request_connection(conn, host, method, req_path, body, deadline)
        }
    }

    /// Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline.
    // local
    // !caps: !io
    fn acr_https_request_connection(conn: Option<TLSConnection>, host: String, method: String, path: String, body: String, deadline: i64) -> Option<String> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        if (conn.is_none() ||
            (!(al_truthy(&(https_wire_atom_p(host))) &&
                al_truthy(&(https_wire_atom_p(method))) &&
                al_truthy(&(https_wire_atom_p(req_path)))))) {
            if conn.is_none() {
                None
            } else {
                let _ = acr_tcp_close(tlsconnection_fd(conn));
                None
            }
        } else {
            let req = concat(method, " ", req_path, " HTTP/1.1\r\n", "Host: ", host, "\r\n", "Content-Length: ", number_to_string(body.len()), "\r\n", "Connection: close\r\n\r\n", body);
            let conn2 = acr_tls_write(conn, req);
            if conn2.is_none() {
                None
            } else {
                let rd_result = acr_https_read_loop(conn2, deadline, http_acc_new(), 4194304, 16);
                if rd_result.is_none() {
                    let _ = acr_tcp_close(tlsconnection_fd(conn2));
                    None
                } else {
                    let conn3 = head(rd_result);
                    let resp = tail(rd_result);
                    acr_tls_close(conn3);
                    let bs = find_http_body_start(resp, 0);
                    if (bs < 0) {
                        None
                    } else {
                        let cl = parse_http_content_length(resp, 0, bs, -2);
                        let got_body = (&resp[bs..resp.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                        if (cl == -1) {
                            None
                        } else if ((cl >= 0) && (!(got_body.len() == cl))) {
                            None
                        } else {
                            got_body
                        }
                    }
                }
            }
        }
    }

    /// Make HTTPS request (unpinned). Returns verified response body or nil.
    // !caps: (!io !fs-ro)
    pub fn acr_https_request(host: String, port: i64, method: String, path: String, body: String, timeout_ms: i64) -> Option<String> {
        acr_https_request_impl(host, port, method, path, body, "", timeout_ms)
    }

    /// Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
    // !caps: (!io !fs-ro)
    pub fn acr_https_request_pinned(host: String, port: i64, method: String, path: String, body: String, expected_pub: String, timeout_ms: i64) -> Option<String> {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            acr_https_request_impl(host, port, method, path, body, expected_pub, timeout_ms)
        }
    }

    /// Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
    /// Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
    // !caps: (!io !fs-ro)
    pub fn acr_https_request_ca(host: String, port: i64, sni: String, method: String, path: String, body: String, ca_pem_or_path: String, timeout_ms: i64) -> Option<String> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        if (!(al_truthy(&(https_wire_atom_p(host))) &&
            al_truthy(&(https_wire_atom_p(sni))) &&
            al_truthy(&(https_wire_atom_p(method))) &&
            al_truthy(&(https_wire_atom_p(req_path))))) {
            None
        } else {
            let deadline = tls_deadline(timeout_ms);
            let pem = x509_load_ca_argument(ca_pem_or_path);
            acr_https_request_connection(tls_connect_impl(host, port, tls_client_cfg(sni, "", pem, true), timeout_ms), https_host_header(sni), method, req_path, body, deadline)
        }
    }

}

