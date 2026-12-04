// [Alien pure view (rust) | 150 fns, 0 structs | 34 effectful]
// effects: spawn=2
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_tls {
    // export: x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-accept, acr-tls-read, acr-tls-write, acr-tls-close, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-request, acr-https-request-pinned

    use acr_net::*;

    /// Tail-recursive constant-time byte-string comparison helper.
    // local
    fn bytes_ct_eq_loop(a: String, b: String, i: i64, n: i64, diff: i64) -> bool {
        if (i >= n) {
            (diff == 0)
        } else {
            bytes_ct_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))
        }
    }

    /// Constant-time byte-string equality comparison for MAC/Finished verification.
    // local
    fn bytes_ct_eq(a: String, b: String) -> bool {
        let na = a.len();
        let nb = b.len();
        if (!(na == nb)) {
            None
        } else {
            bytes_ct_eq_loop(a, b, 0, na, 0)
        }
    }

    /// Convert integer to decimal string.
    // local
    fn number_to_string(n: Val) -> Val {
        n.to_string()
    }

    /// Tail-recursive binary exponentiation helper (BigInt-safe).
    // local
    fn expt_loop(b: Val, e: Val, acc: Val) -> Val {
        if (e == 0) {
            acc
        } else {
            expt_loop((b * b), al_div(e, 2), (if (al_mod(e, 2) == 1) { (acc * b) } else { acc }))
        }
    }

    /// Compute integer power b^e (BigInt-safe).
    // local
    fn expt(b: Val, e: Val) -> Val {
        expt_loop(b, e, 1)
    }

    /// Tail-recursive helper converting a list of byte ints into single-byte strings.
    // local
    fn bytes_from_list_loop(lst: Val, acc: Val) -> Val {
        if lst.is_none() {
            bytes_concat(reverse(acc))
        } else {
            bytes_from_list_loop(tail(lst), cons(bytes_byte(head(lst)), acc))
        }
    }

    /// Build a byte string from a list of byte integers.
    // local
    fn bytes_from_list(lst: Val) -> Val {
        bytes_from_list_loop(lst, None)
    }

    /// Tail-recursive helper gathering random bytes from kernel CSPRNG.
    // local
    // !caps: !fs-ro
    fn random_bytes_loop(n: i64, ctr: i64, acc: String) -> Val {
        if (acc.len() >= n) {
            (&acc[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            let u = read_file("/proc/sys/kernel/random/uuid");
            let chunk = sha256(concat(u, ":", ctr.to_string()));
            random_bytes_loop(n, al_wrap((ctr + 1)), concat(acc, chunk))
        }
    }

    /// Return n bytes of cryptographic randomness using kernel CSPRNG with zero forks.
    // local
    // !caps: !fs-ro
    fn random_bytes(n: i64) -> Val {
        random_bytes_loop(n, 0, "")
    }

    /// XOR two equal-length byte strings.
    // local
    fn bytes_xor(a: String, b: String) -> Val {
        let n = a.len();
        bytes_from_list({
            let __nl = (|__nl, i, acc| {
                if (i >= n) {
                    reverse(acc)
                } else {
                    __nl(__nl, al_wrap((i + 1)), cons((al_at(a, i) ^ al_at(b, i)), acc))
                }
            });
            __nl(__nl, 0, None)
        })
    }

    /// Encode 16-bit big-endian.
    // local
    fn bytes_u16_be(v: i64) -> Val {
        concat(bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255)))
    }

    /// Encode 24-bit big-endian.
    // local
    fn bytes_u24_be(v: i64) -> Val {
        concat(bytes_byte(((v >> 16) & 255)), bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255)))
    }

    /// Encode 64-bit big-endian.
    // local
    fn bytes_u64_be(v: i64) -> Val {
        concat(bytes_byte(((v >> 56) & 255)), bytes_byte(((v >> 48) & 255)), bytes_byte(((v >> 40) & 255)), bytes_byte(((v >> 32) & 255)), bytes_byte(((v >> 24) & 255)), bytes_byte(((v >> 16) & 255)), bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255)))
    }

    /// Read 16-bit big-endian from string.
    // local
    fn u16_be_at(s: String, i: i64) -> Val {
        (al_wrap((al_at(s, i) << 8)) | al_at(s, al_wrap((i + 1))))
    }

    /// Read 24-bit big-endian from string.
    // local
    fn u24_be_at(s: String, i: i64) -> Val {
        (al_wrap((al_at(s, i) << 16)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | al_at(s, al_wrap((i + 2)))))
    }

    /// Encode BigInt as 32-byte little-endian string.
    // local
    fn bigint_to_bytes32(n: Val) -> Val {
        bytes_from_list({
            let __nl = (|__nl, i, v, acc| {
                if (i >= 32) {
                    reverse(acc)
                } else {
                    __nl(__nl, al_wrap((i + 1)), al_div(v, 256), cons(((al_mod(v, 256)) as i64), acc))
                }
            });
            __nl(__nl, 0, n, None)
        })
    }

    /// Decode 32-byte little-endian string to BigInt.
    // local
    fn bytes32_to_bigint(s: String) -> Val {
        let __nl = (|__nl, i, acc| {
            if (i < 0) {
                acc
            } else {
                __nl(__nl, al_wrap((i - 1)), ((acc * 256) + al_at(s, i)))
            }
        });
        __nl(__nl, 31, 0)
    }

    /// Mask to 32 bits.
    // local
    fn u32(x: Val) -> Val {
        (x & 4294967295)
    }

    /// Wrapping 32-bit add.
    // local
    fn u32_plus_(a: Val, b: Val) -> Val {
        u32(al_wrap((a + b)))
    }

    /// 32-bit left rotate.
    // local
    fn u32_rotl(v: i64, n: i64) -> Val {
        u32((al_wrap((v << (n & 63))) | ((v & 4294967295) >> (al_wrap((32 - n)) & 63))))
    }

    /// Make n zero bytes.
    // local
    fn zero_bytes(n: i64) -> Val {
        bytes_from_list({
            let __nl = (|__nl, i, acc| {
                if (i >= n) {
                    reverse(acc)
                } else {
                    __nl(__nl, al_wrap((i + 1)), cons(0, acc))
                }
            });
            __nl(__nl, 0, None)
        })
    }

    /// Curve25519 prime p = 2^255 - 19.
    // local
    fn x25519_p() -> Val {
        bigint("57896044618658097711785492504343953926634992332820282019728792003956564819949")
    }

    /// Montgomery ladder constant a24 = 121665.
    // local
    fn x25519_a24() -> Val {
        121665
    }

    /// Modular add mod p.
    // local
    fn fp_add(a: Val, b: Val) -> Val {
        al_mod((a + b), x25519_p())
    }

    /// Modular sub mod p.
    // local
    fn fp_sub(a: Val, b: Val) -> Val {
        al_mod(((a - b) + x25519_p()), x25519_p())
    }

    /// Modular mul mod p.
    // local
    fn fp_mul(a: Val, b: Val) -> Val {
        al_mod((a * b), x25519_p())
    }

    /// Modular exponentiation (square-and-multiply).
    // local
    fn fp_pow(base: Val, exp_val: Val) -> Val {
        let __nl = (|__nl, b, e, acc| {
            if (e == 0) {
                acc
            } else {
                __nl(__nl, fp_mul(b, b), al_div(e, 2), (if (al_mod(e, 2) == 1) { fp_mul(acc, b) } else { acc }))
            }
        });
        __nl(__nl, al_mod(base, x25519_p()), exp_val, 1)
    }

    /// Modular inverse via Fermat (z^(p-2) mod p).
    // local
    fn fp_inv(z: Val) -> Val {
        fp_pow(z, (x25519_p() - 2))
    }

    /// Clamp X25519 scalar per RFC 7748.
    // local
    fn x25519_clamp_scalar(k: String) -> Val {
        let b0 = (al_at(k, 0) & 248);
        let b31 = ((al_at(k, 31) & 127) | 64);
        let clamped = concat(bytes_byte(b0), (&k[1..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte(b31));
        bytes32_to_bigint(clamped)
    }

    /// X25519 Montgomery ladder scalar multiplication returning 32 bytes (RFC 7748 §5 masks bit 255 of u).
    pub fn x25519_scalarmult(k: String, u: String) -> Val {
        let scalar = x25519_clamp_scalar(k);
        let u_masked = concat((&u[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(u, 31) & 127)));
        let u_val = al_mod(bytes32_to_bigint(u_masked), x25519_p());
        let __nl = (|__nl, i, x2, z2, x3, z3, swap| {
            if (i < 0) {
                let rx2 = (if (swap == 1) { x3 } else { x2 });
                let rz2 = (if (swap == 1) { z3 } else { z2 });
                bigint_to_bytes32(fp_mul(rx2, fp_inv(rz2)))
            } else {
                let bit = ((al_mod(al_div(scalar, expt(2, i)), 2)) as i64);
                let s = (swap ^ bit);
                let nx2 = (if (s == 1) { x3 } else { x2 });
                let nz2 = (if (s == 1) { z3 } else { z2 });
                let nx3 = (if (s == 1) { x2 } else { x3 });
                let nz3 = (if (s == 1) { z2 } else { z3 });
                let a = fp_add(nx2, nz2);
                let aa = fp_mul(a, a);
                let b = fp_sub(nx2, nz2);
                let bb = fp_mul(b, b);
                let e = fp_sub(aa, bb);
                let c = fp_add(nx3, nz3);
                let d = fp_sub(nx3, nz3);
                let da = fp_mul(d, a);
                let cb = fp_mul(c, b);
                let rx3 = fp_mul(fp_add(da, cb), fp_add(da, cb));
                let rz3 = fp_mul(u_val, fp_mul(fp_sub(da, cb), fp_sub(da, cb)));
                let rx2 = fp_mul(aa, bb);
                let rz2 = fp_mul(e, fp_add(aa, fp_mul(x25519_a24(), e)));
                __nl(__nl, al_wrap((i - 1)), rx2, rz2, rx3, rz3, bit)
            }
        });
        __nl(__nl, 254, 1, 0, u_val, 1, 0)
    }

    /// X25519 base-point multiplication (u = 9).
    pub fn x25519_base(k: String) -> Val {
        let base9 = concat(bytes_byte(9), zero_bytes(31));
        x25519_scalarmult(k, base9)
    }

    /// ChaCha20 quarter-round on 4 state words.
    // local
    fn qr(a: i64, b: i64, c: i64, d: i64) -> Val {
        let a_2 = u32_plus_(a, b);
        let d_2 = u32_rotl((d ^ a_2), 16);
        let c_2 = u32_plus_(c, d_2);
        let b_2 = u32_rotl((b ^ c_2), 12);
        let a_3 = u32_plus_(a_2, b_2);
        let d_3 = u32_rotl((d_2 ^ a_3), 8);
        let c_3 = u32_plus_(c_2, d_3);
        let b_3 = u32_rotl((b_2 ^ c_3), 7);
        vec![a_3, b_3, c_3, d_3]
    }

    /// Initialize ChaCha20 state from key(32), nonce(12), counter.
    // local
    fn chacha20_init_state(key: String, counter: i64, nonce: String) -> Val {
        vec![
            1634760805,
            857760878,
            2036477234,
            1797285236,
            bytes_u32_at(key, 0),
            bytes_u32_at(key, 4),
            bytes_u32_at(key, 8),
            bytes_u32_at(key, 12),
            bytes_u32_at(key, 16),
            bytes_u32_at(key, 20),
            bytes_u32_at(key, 24),
            bytes_u32_at(key, 28),
            counter,
            bytes_u32_at(nonce, 0),
            bytes_u32_at(nonce, 4),
            bytes_u32_at(nonce, 8)
        ]
    }

    /// Apply a quarter-round to 4 positions in a 16-word state vec.
    // local
    fn qr_state(s: Vec<Val>, a: i64, b: i64, c: i64, d: i64) -> Val {
        let q = qr(al_at(s, a), al_at(s, b), al_at(s, c), al_at(s, d));
        map_put(map_put(map_put(map_put(s, a, nth(0, q)), b, nth(1, q)), c, nth(2, q)), d, nth(3, q))
    }

    /// Apply 20 rounds (10 double-rounds) of ChaCha20.
    // local
    fn chacha20_rounds(st: Vec<Val>) -> Val {
        let __nl = (|__nl, r, s| {
            if (r >= 10) {
                s
            } else {
                let s_2 = qr_state(s, 0, 4, 8, 12);
                let s_3 = qr_state(s_2, 1, 5, 9, 13);
                let s_4 = qr_state(s_3, 2, 6, 10, 14);
                let s_5 = qr_state(s_4, 3, 7, 11, 15);
                let s_6 = qr_state(s_5, 0, 5, 10, 15);
                let s_7 = qr_state(s_6, 1, 6, 11, 12);
                let s_8 = qr_state(s_7, 2, 7, 8, 13);
                let s_9 = qr_state(s_8, 3, 4, 9, 14);
                __nl(__nl, al_wrap((r + 1)), s_9)
            }
        });
        __nl(__nl, 0, st)
    }

    /// Produce 64-byte ChaCha20 block.
    pub fn chacha20_block(key: String, counter: i64, nonce: String) -> Val {
        let init = chacha20_init_state(key, counter, nonce);
        let mixed = chacha20_rounds(init);
        bytes_concat(
            {
                let __nl = (|__nl, i, acc| {
                    if (i >= 16) {
                        reverse(acc)
                    } else {
                        __nl(__nl, al_wrap((i + 1)), cons(bytes_u32(u32_plus_(al_at(init, i), al_at(mixed, i))), acc))
                    }
                });
                __nl(__nl, 0, None)
            }
        )
    }

    /// Encrypt/decrypt with ChaCha20 stream cipher.
    pub fn chacha20_encrypt(key: String, counter: i64, nonce: String, plaintext: String) -> Val {
        let n = plaintext.len();
        let __nl = (|__nl, i, ctr, acc| {
            if (i >= n) {
                bytes_concat(reverse(acc))
            } else {
                let block = chacha20_block(key, ctr, nonce);
                let remaining = al_wrap((n - i));
                let chunk_len = (if (remaining > 64) { 64 } else { remaining });
                let pt_chunk = (&plaintext[i..al_wrap((i + chunk_len))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let ks_chunk = (&block[0..chunk_len] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let ct_chunk = bytes_xor(pt_chunk, ks_chunk);
                __nl(__nl, al_wrap((i + 64)), al_wrap((ctr + 1)), cons(ct_chunk, acc))
            }
        });
        __nl(__nl, 0, counter, None)
    }

    /// Poly1305 prime p = 2^130 - 5.
    // local
    fn poly1305_p() -> Val {
        bigint("1361129467683753853853498429727072845819")
    }

    /// Clamp Poly1305 r value per RFC 8439.
    // local
    fn poly1305_clamp(r_bytes: String) -> Val {
        let b0 = al_at(r_bytes, 0);
        let b1 = al_at(r_bytes, 1);
        let b2 = al_at(r_bytes, 2);
        let b3 = (al_at(r_bytes, 3) & 15);
        let b4 = (al_at(r_bytes, 4) & 252);
        let b5 = al_at(r_bytes, 5);
        let b6 = al_at(r_bytes, 6);
        let b7 = (al_at(r_bytes, 7) & 15);
        let b8 = (al_at(r_bytes, 8) & 252);
        let b9 = al_at(r_bytes, 9);
        let b10 = al_at(r_bytes, 10);
        let b11 = (al_at(r_bytes, 11) & 15);
        let b12 = (al_at(r_bytes, 12) & 252);
        let b13 = al_at(r_bytes, 13);
        let b14 = al_at(r_bytes, 14);
        let b15 = (al_at(r_bytes, 15) & 15);
        let clamped = concat(bytes_byte(b0), bytes_byte(b1), bytes_byte(b2), bytes_byte(b3), bytes_byte(b4), bytes_byte(b5), bytes_byte(b6), bytes_byte(b7), bytes_byte(b8), bytes_byte(b9), bytes_byte(b10), bytes_byte(b11), bytes_byte(b12), bytes_byte(b13), bytes_byte(b14), bytes_byte(b15));
        bytes32_to_bigint(concat(clamped, zero_bytes(16)))
    }

    /// Compute Poly1305 MAC (16 bytes) over msg with one-time key (32 bytes).
    pub fn poly1305_mac(key: String, msg: String) -> Val {
        let r = poly1305_clamp((&key[0..16] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let s = bytes32_to_bigint(concat((&key[16..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */), zero_bytes(16)));
        let n = msg.len();
        let __nl = (|__nl, i, acc| {
            if (i >= n) {
                let final_ = al_mod((acc + s), expt(2, 128));
                (&bigint_to_bytes32(final_)[0..16] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                let remaining = al_wrap((n - i));
                let chunk_len = (if (remaining > 16) { 16 } else { remaining });
                let chunk = (&msg[i..al_wrap((i + chunk_len))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let block_bytes = concat(chunk, bytes_byte(1));
                let block_val = bytes32_to_bigint(concat(block_bytes, zero_bytes(al_wrap((31 - chunk_len)))));
                let acc_2 = al_mod(((acc + block_val) * r), poly1305_p());
                __nl(__nl, al_wrap((i + 16)), acc_2)
            }
        });
        __nl(__nl, 0, 0)
    }

    /// Pad to 16-byte boundary.
    // local
    fn aead_pad16(data: String) -> Val {
        let rem = al_mod(data.len(), 16);
        if (rem == 0) {
            ""
        } else {
            zero_bytes(al_wrap((16 - (rem as i64))))
        }
    }

    /// Build AEAD construction: pad(aad) || pad(ct) || len(aad) || len(ct).
    // local
    fn aead_construct(aad: String, ct: String) -> Val {
        concat(aad, aead_pad16(aad), ct, aead_pad16(ct), bytes_u64(aad.len()), bytes_u64(ct.len()))
    }

    /// AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
    pub fn aead_encrypt(key: String, nonce: String, aad: String, plaintext: String) -> Val {
        let poly_key = (&(chacha20_block(key, 0, nonce))[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let ct = chacha20_encrypt(key, 1, nonce, plaintext);
        let __th_1 = ct;
        let __th_2 = aead_construct(aad, __th_1);
        let __th_3 = poly1305_mac(poly_key, __th_2);
        concat(ct, __th_3)
    }

    /// AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch.
    pub fn aead_decrypt(key: String, nonce: String, aad: String, ciphertext_tag: String) -> Val {
        let total = ciphertext_tag.len();
        if (total < 16) {
            None
        } else {
            let ct_len = al_wrap((total - 16));
            let ct = (&ciphertext_tag[0..ct_len] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let tag = (&ciphertext_tag[ct_len..total] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let poly_key = (&(chacha20_block(key, 0, nonce))[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mac_data = aead_construct(aad, ct);
            let expected = poly1305_mac(poly_key, mac_data);
            if al_truthy(bytes_ct_eq(tag, expected)) {
                chacha20_encrypt(key, 1, nonce, ct)
            } else {
                None
            }
        }
    }

    /// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
    pub fn hkdf_extract(salt: String, ikm: String) -> Val {
        hmac_sha256(salt, ikm)
    }

    /// HKDF-Expand(prk, info, length).
    pub fn hkdf_expand(prk: String, info: String, length: i64) -> Val {
        let __nl = (|__nl, i, prev, acc| {
            if (acc.len() >= length) {
                (&acc[0..length] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                let block = hmac_sha256(prk, concat(prev, info, bytes_byte(i)));
                __nl(__nl, al_wrap((i + 1)), block, concat(acc, block))
            }
        });
        __nl(__nl, 1, "", "")
    }

    /// TLS 1.3 HKDF-Expand-Label.
    pub fn hkdf_expand_label(secret: String, label: String, context: String, length: i64) -> Val {
        let tls_label = concat("tls13 ", label);
        let hkdf_label = concat(bytes_u16_be(length), bytes_byte(tls_label.len()), tls_label, bytes_byte(context.len()), context);
        hkdf_expand(secret, hkdf_label, length)
    }

    /// Derive-Secret for TLS 1.3 key schedule.
    pub fn derive_secret(secret: String, label: String, messages: String) -> Val {
        hkdf_expand_label(secret, label, sha256(messages), 32)
    }

    /// 32 zero bytes for HKDF inputs.
    // local
    fn zero_key() -> Val {
        zero_bytes(32)
    }

    /// Derive TLS 1.3 handshake secrets from shared secret and hello transcript hash.
    // local
    fn tls13_derive_hs_secrets(shared_secret: String, hello_hash: String) -> Val {
        let early_secret = hkdf_extract(zero_key(), zero_key());
        let derived = derive_secret(early_secret, "derived", "");
        let hs_secret = hkdf_extract(derived, shared_secret);
        let c_hs = hkdf_expand_label(hs_secret, "c hs traffic", hello_hash, 32);
        let s_hs = hkdf_expand_label(hs_secret, "s hs traffic", hello_hash, 32);
        let c_key = hkdf_expand_label(c_hs, "key", "", 32);
        let c_iv = hkdf_expand_label(c_hs, "iv", "", 12);
        let s_key = hkdf_expand_label(s_hs, "key", "", 32);
        let s_iv = hkdf_expand_label(s_hs, "iv", "", 12);
        HashMap::from([
            (sym("hs-secret"), hs_secret),
            (sym("c-hs"), c_hs),
            (sym("s-hs"), s_hs),
            (sym("c-key"), c_key),
            (sym("c-iv"), c_iv),
            (sym("s-key"), s_key),
            (sym("s-iv"), s_iv)
        ])
    }

    /// Derive TLS 1.3 application secrets.
    // local
    fn tls13_derive_app_secrets(hs_secret: String, full_hash: String) -> Val {
        let derived = derive_secret(hs_secret, "derived", "");
        let master = hkdf_extract(derived, zero_key());
        let c_ap = hkdf_expand_label(master, "c ap traffic", full_hash, 32);
        let s_ap = hkdf_expand_label(master, "s ap traffic", full_hash, 32);
        let c_key = hkdf_expand_label(c_ap, "key", "", 32);
        let c_iv = hkdf_expand_label(c_ap, "iv", "", 12);
        let s_key = hkdf_expand_label(s_ap, "key", "", 32);
        let s_iv = hkdf_expand_label(s_ap, "iv", "", 12);
        HashMap::from([
            (sym("c-key"), c_key),
            (sym("c-iv"), c_iv),
            (sym("s-key"), s_key),
            (sym("s-iv"), s_iv),
            (sym("c-ap"), c_ap),
            (sym("s-ap"), s_ap)
        ])
    }

    /// Compute finished verify data.
    // local
    fn tls13_finished_verify(base_key: String, th: String) -> Val {
        let fk = hkdf_expand_label(base_key, "finished", "", 32);
        hmac_sha256(fk, th)
    }

    /// XOR two BigInts as 64-bit values.
    // local
    fn big_xor64(a: Val, b: Val) -> Val {
        let a_2 = al_mod(a, expt(2, 64));
        let b_2 = al_mod(b, expt(2, 64));
        let __nl = (|__nl, i, acc| {
            if (i >= 64) {
                acc
            } else {
                let ba = ((al_mod(al_div(a_2, expt(2, i)), 2)) as i64);
                let bb = ((al_mod(al_div(b_2, expt(2, i)), 2)) as i64);
                let bx = (ba ^ bb);
                __nl(__nl, al_wrap((i + 1)), (if (bx == 1) { (acc + expt(2, i)) } else { acc }))
            }
        });
        __nl(__nl, 0, 0)
    }

    /// BigInt right-rotate for 64-bit values.
    // local
    fn big_rotr64(v: Val, n: Val) -> Val {
        (al_div(al_mod(v, expt(2, 64)), expt(2, n)) + (al_mod(v, expt(2, n)) * expt(2, (64 - n))))
    }

    /// BigInt right-shift for 64-bit values.
    // local
    fn big_shr64(v: Val, n: Val) -> Val {
        al_div(al_mod(v, expt(2, 64)), expt(2, n))
    }

    /// BigInt 64-bit mask.
    // local
    fn big_mask64(v: Val) -> Val {
        al_mod(v, expt(2, 64))
    }

    /// XOR three 64-bit BigInts.
    // local
    fn xor3_64(a: Val, b: Val, c: Val) -> Val {
        big_xor64(big_xor64(a, b), c)
    }

    /// SHA-512 Ch(x,y,z) bitwise.
    // local
    fn sha512_ch(x: Val, y: Val, z: Val) -> Val {
        let x_2 = al_mod(x, expt(2, 64));
        let y_2 = al_mod(y, expt(2, 64));
        let z_2 = al_mod(z, expt(2, 64));
        let __nl = (|__nl, i, acc| {
            if (i >= 64) {
                acc
            } else {
                let bx = ((al_mod(al_div(x_2, expt(2, i)), 2)) as i64);
                let by = ((al_mod(al_div(y_2, expt(2, i)), 2)) as i64);
                let bz = ((al_mod(al_div(z_2, expt(2, i)), 2)) as i64);
                let bit = ((bx & by) ^ ((bx ^ 1) & bz));
                __nl(__nl, al_wrap((i + 1)), (if (bit == 1) { (acc + expt(2, i)) } else { acc }))
            }
        });
        __nl(__nl, 0, 0)
    }

    /// SHA-512 Maj(x,y,z) bitwise.
    // local
    fn sha512_maj(x: Val, y: Val, z: Val) -> Val {
        let x_2 = al_mod(x, expt(2, 64));
        let y_2 = al_mod(y, expt(2, 64));
        let z_2 = al_mod(z, expt(2, 64));
        let __nl = (|__nl, i, acc| {
            if (i >= 64) {
                acc
            } else {
                let bx = ((al_mod(al_div(x_2, expt(2, i)), 2)) as i64);
                let by = ((al_mod(al_div(y_2, expt(2, i)), 2)) as i64);
                let bz = ((al_mod(al_div(z_2, expt(2, i)), 2)) as i64);
                let bit = (((bx & by) ^ (bx & bz)) ^ (by & bz));
                __nl(__nl, al_wrap((i + 1)), (if (bit == 1) { (acc + expt(2, i)) } else { acc }))
            }
        });
        __nl(__nl, 0, 0)
    }

    /// SHA-512 lowercase sigma0.
    // local
    fn sha512_s0(x: Val) -> Val {
        xor3_64(big_rotr64(x, 1), big_rotr64(x, 8), big_shr64(x, 7))
    }

    /// SHA-512 lowercase sigma1.
    // local
    fn sha512_s1(x: Val) -> Val {
        xor3_64(big_rotr64(x, 19), big_rotr64(x, 61), big_shr64(x, 6))
    }

    /// SHA-512 uppercase Sigma0.
    // local
    fn sha512_cap_s0(x: Val) -> Val {
        xor3_64(big_rotr64(x, 28), big_rotr64(x, 34), big_rotr64(x, 39))
    }

    /// SHA-512 uppercase Sigma1.
    // local
    fn sha512_cap_s1(x: Val) -> Val {
        xor3_64(big_rotr64(x, 14), big_rotr64(x, 18), big_rotr64(x, 41))
    }

    /// Read 64-bit big-endian from byte string.
    // local
    fn get_u64_be(s: String, i: i64) -> Val {
        let __nl = (|__nl, j, acc| {
            if (j >= 8) {
                acc
            } else {
                __nl(__nl, al_wrap((j + 1)), ((acc * 256) + al_at(s, al_wrap((i + j)))))
            }
        });
        __nl(__nl, 0, 0)
    }

    /// Encode 64-bit BigInt as 8 big-endian bytes.
    // local
    fn put_u64_be(v: Val) -> Val {
        bytes_from_list({
            let __nl = (|__nl, i, acc| {
                if (i >= 8) {
                    acc
                } else {
                    __nl(__nl, al_wrap((i + 1)), cons(((al_mod(al_div(v, expt(2, al_wrap((i * 8)))), 256)) as i64), acc))
                }
            });
            __nl(__nl, 0, None)
        })
    }

    /// SHA-512 round constants.
    // local
    fn sha512_k() -> Val {
        vec![
            4794697086780616226,
            8158064640168781261,
            bigint("13096744586834688815"),
            bigint("16840607885511220156"),
            4131703408338449720,
            6480981068601479193,
            bigint("10538285296894168987"),
            bigint("12329834152419229976"),
            bigint("15566598209576043074"),
            1334009975649890238,
            2608012711638119052,
            6128411473006802146,
            8268148722764581231,
            bigint("9286055187155687089"),
            bigint("11230858885718282805"),
            bigint("13951009754708518548"),
            bigint("16472876342353939154"),
            bigint("17275323862435702243"),
            1135362057144423861,
            2597628984639134821,
            3308224258029322869,
            5365058923640841347,
            6679025012923562964,
            8573033837759648693,
            bigint("10970295158949994411"),
            bigint("12119686244451234320"),
            bigint("12683024718118986047"),
            bigint("13788192230050041572"),
            bigint("14330467153632333762"),
            bigint("15395433587784984357"),
            489312712824947311,
            1452737877330783856,
            2861767655752347644,
            3322285676063803686,
            5560940570517711597,
            5996557281743188959,
            7280758554555802590,
            8532644243296465576,
            bigint("9350256976987008742"),
            bigint("10552545826968843579"),
            bigint("11727347734174303076"),
            bigint("12113106623233404929"),
            bigint("14000437183269869457"),
            bigint("14369950271660146224"),
            bigint("15101387698204529176"),
            bigint("15463397548674623760"),
            bigint("17586052441742319658"),
            1182934255886127544,
            1847814050463011016,
            2177327727835720531,
            2830643537854262169,
            3796741975233480872,
            4115178125766777443,
            5681478168544905931,
            6601373596472566643,
            7507060721942968483,
            8399075790359081724,
            8693463985226723168,
            bigint("9568029438360202098"),
            bigint("10144078919501101548"),
            bigint("10430055236837252648"),
            bigint("11840083180663258601"),
            bigint("13761210420658862357"),
            bigint("14299343276471374635"),
            bigint("14566680578165727644"),
            bigint("15097957966210449927"),
            bigint("16922976911328602910"),
            bigint("17689382322260857208"),
            500013540394364858,
            748580250866718886,
            1242879168328830382,
            1977374033974150939,
            2944078676154940804,
            3659926193048069267,
            4368137639120453308,
            4836135668995329356,
            5532061633213252278,
            6448918945643986474,
            6902733635092675308,
            7801388544844847127
        ]
    }

    /// SHA-512 initial hash values.
    // local
    fn sha512_h0() -> Val {
        vec![
            7640891576956012808,
            bigint("13503953896175478587"),
            4354685564936845355,
            bigint("11912009170470909681"),
            5840696475078001361,
            bigint("11170449401992604703"),
            2270897969802886507,
            6620516959819538809
        ]
    }

    /// Pad message for SHA-512.
    // local
    fn sha512_pad(msg: String) -> Val {
        let ml = msg.len();
        let ml_bits = (ml * 8);
        let padded = concat(msg, bytes_byte(128));
        let pl = padded.len();
        let rem = al_mod(pl, 128);
        let zeros_needed = if ((rem as i64) > 112) {
            al_wrap((240 - (rem as i64)))
        } else {
            al_wrap((112 - (rem as i64)))
        };
        let padded_2 = concat(padded, zero_bytes(zeros_needed));
        let padded_3 = concat(padded_2, put_u64_be(0), put_u64_be(ml_bits));
        padded_3
    }

    /// Process one SHA-512 block (128 bytes).
    // local
    fn sha512_block(blk: String, h: Vec<Val>) -> Val {
        let k = sha512_k();
        let w = {
            let __nl = (|__nl, i, wv| {
                if (i >= 80) {
                    wv
                } else if (i < 16) {
                    __nl(__nl, al_wrap((i + 1)), map_put(wv, i, get_u64_be(blk, al_wrap((i * 8)))))
                } else {
                    let w2 = al_at(wv, al_wrap((i - 2)));
                    let w7 = al_at(wv, al_wrap((i - 7)));
                    let w15 = al_at(wv, al_wrap((i - 15)));
                    let w16 = al_at(wv, al_wrap((i - 16)));
                    let val = big_mask64((sha512_s1(w2) + (w7 + (sha512_s0(w15) + w16))));
                    __nl(__nl, al_wrap((i + 1)), map_put(wv, i, val))
                }
            });
            __nl(__nl, 0, vec![
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0
            ])
        };
        let __nl = (|__nl, i, a, b, c, d, e, f, g, hh| {
            if (i >= 80) {
                vec![
                    big_mask64((al_at(h, 0) + a)),
                    big_mask64((al_at(h, 1) + b)),
                    big_mask64((al_at(h, 2) + c)),
                    big_mask64((al_at(h, 3) + d)),
                    big_mask64((al_at(h, 4) + e)),
                    big_mask64((al_at(h, 5) + f)),
                    big_mask64((al_at(h, 6) + g)),
                    big_mask64((al_at(h, 7) + hh))
                ]
            } else {
                let t1 = big_mask64((hh + (sha512_cap_s1(e) + (sha512_ch(e, f, g) + (al_at(k, i) + al_at(w, i))))));
                let t2 = big_mask64((sha512_cap_s0(a) + sha512_maj(a, b, c)));
                __nl(__nl, al_wrap((i + 1)), big_mask64((t1 + t2)), a, b, c, big_mask64((d + t1)), e, f, g)
            }
        });
        __nl(__nl, 0, al_at(h, 0), al_at(h, 1), al_at(h, 2), al_at(h, 3), al_at(h, 4), al_at(h, 5), al_at(h, 6), al_at(h, 7))
    }

    /// Compute SHA-512 hash (64-byte raw digest).
    pub fn sha512(msg: String) -> Val {
        let padded = sha512_pad(msg);
        let nblocks = al_div(padded.len(), 128);
        let __nl = (|__nl, i, h| {
            if (i >= nblocks) {
                bytes_concat(
                    {
                        let __nl_2 = (|__nl_2, j, acc| {
                            if (j >= 8) {
                                reverse(acc)
                            } else {
                                __nl_2(__nl_2, al_wrap((j + 1)), cons(put_u64_be(al_at(h, j)), acc))
                            }
                        });
                        __nl_2(__nl_2, 0, None)
                    }
                )
            } else {
                __nl(__nl, al_wrap((i + 1)), sha512_block((&padded[al_wrap((i * 128))..al_wrap((al_wrap((i + 1)) * 128))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), h))
            }
        });
        __nl(__nl, 0, sha512_h0())
    }

    /// Ed25519 prime (same as X25519).
    // local
    fn ed_p() -> Val {
        x25519_p()
    }

    /// Ed25519 curve constant d = -121665 / 121666 mod p.
    // local
    fn ed_d() -> Val {
        bigint("37095705934669439343138083508754565189542113879843219016388785533085940283555")
    }

    /// Ed25519 group order L.
    // local
    fn ed_l() -> Val {
        bigint("7237005577332262213973186563042994240857116359379907606001950938285454250989")
    }

    /// Ed25519 base point y coordinate (4/5 mod p).
    // local
    fn ed_by() -> Val {
        bigint("46316835694926478169428394003475163141307993866256225615783033603165251855960")
    }

    /// Recover x from y for Ed25519.
    // local
    fn ed_recover_x(y: Val) -> Val {
        let y2 = fp_mul(y, y);
        let num = fp_sub(y2, 1);
        let den = fp_add(fp_mul(ed_d(), y2), 1);
        let x2 = fp_mul(num, fp_inv(den));
        let x = fp_pow(x2, al_div((ed_p() + 3), 8));
        let x_2 = (if (!(fp_mul(x, x) == x2)) { fp_mul(x, fp_pow(2, al_div((ed_p() - 1), 4))) } else { x });
        let x_3 = (if (al_mod(x_2, 2) == 1) { fp_sub(ed_p(), x_2) } else { x_2 });
        x_3
    }

    /// Ed25519 base point x coordinate.
    // local
    fn ed_bx() -> Val {
        bigint("15112221349535400772501151409588531511454012693041857206046113283949847762202")
    }

    /// Ed25519 base point in extended coordinates (x, y, z, t).
    // local
    fn ed_b() -> Val {
        vec![ed_bx(), ed_by(), 1, fp_mul(ed_bx(), ed_by())]
    }

    /// Ed25519 identity point.
    // local
    fn ed_identity() -> Val {
        vec![0, 1, 1, 0]
    }

    /// Ed25519 extended point addition.
    // local
    fn ed_point_add(p1: Val, p2: Val) -> Val {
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
        let c = fp_mul(fp_mul(2, fp_mul(ed_d(), t1)), t2);
        let dd = fp_mul(2, fp_mul(z1, z2));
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

    /// Ed25519 scalar multiplication via double-and-add.
    // local
    fn ed_scalarmult(scalar: Val, point: Val) -> Val {
        let __nl = (|__nl, i, acc| {
            if (i < 0) {
                acc
            } else {
                let acc2 = ed_point_add(acc, acc);
                let bit = ((al_mod(al_div(scalar, expt(2, i)), 2)) as i64);
                let acc2_2 = (if (bit == 1) { ed_point_add(acc2, point) } else { acc2 });
                __nl(__nl, al_wrap((i - 1)), acc2_2)
            }
        });
        __nl(__nl, 255, ed_identity())
    }

    /// Encode Ed25519 point to 32 bytes.
    // local
    fn ed_encode_point(pt: Val) -> Val {
        let x = nth(0, pt);
        let y = nth(1, pt);
        let z = nth(2, pt);
        let zi = fp_inv(z);
        let xn = fp_mul(x, zi);
        let yn = fp_mul(y, zi);
        let enc = bigint_to_bytes32(yn);
        if (al_mod(xn, 2) == 1) {
            concat((&enc[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(enc, 31) | 128)))
        } else {
            enc
        }
    }

    /// Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding.
    // local
    fn ed_decode_point(s: String) -> Val {
        let y = bytes32_to_bigint(concat((&s[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(s, 31) & 127))));
        let x_sign = (al_at(s, 31) & 128);
        if (y >= ed_p()) {
            None
        } else {
            let y2 = fp_mul(y, y);
            let num = fp_sub(y2, 1);
            let den = fp_add(fp_mul(ed_d(), y2), 1);
            let x2 = fp_mul(num, fp_inv(den));
            let x = fp_pow(x2, al_div((ed_p() + 3), 8));
            let x_2 = (if (!(fp_mul(x, x) == x2)) { fp_mul(x, fp_pow(2, al_div((ed_p() - 1), 4))) } else { x });
            if (!(fp_mul(x_2, x_2) == x2)) {
                None
            } else if ((x_2 == 0) && (!(x_sign == 0))) {
                None
            } else {
                let x_3 = (if ((al_mod(x_2, 2) == 0) && (!(x_sign == 0))) { fp_sub(ed_p(), x_2) } else { (if ((al_mod(x_2, 2) == 1) && (x_sign == 0)) { fp_sub(ed_p(), x_2) } else { x_2 }) });
                vec![x_3, y, 1, fp_mul(x_3, y)]
            }
        }
    }

    /// Expand Ed25519 secret: returns (cons scalar prefix).
    // local
    fn ed_expand_secret(seed: String) -> Val {
        let h = sha512(seed);
        let a_bytes = (&h[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let b0 = (al_at(a_bytes, 0) & 248);
        let b31 = ((al_at(a_bytes, 31) & 63) | 64);
        let a = bytes32_to_bigint(concat(bytes_byte(b0), (&a_bytes[1..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte(b31)));
        cons(a, (&h[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }

    /// Compute Ed25519 public key from seed.
    // local
    fn ed25519_pubkey(seed: String) -> Val {
        let expanded = ed_expand_secret(seed);
        let a = head(expanded);
        ed_encode_point(ed_scalarmult(a, ed_b()))
    }

    /// Reduce 64-byte hash mod L.
    // local
    fn ed_hash_to_scalar(h: String) -> Val {
        let __nl = (|__nl, i, acc| {
            if (i < 0) {
                al_mod(acc, ed_l())
            } else {
                __nl(__nl, al_wrap((i - 1)), ((acc * 256) + al_at(h, i)))
            }
        });
        __nl(__nl, 63, 0)
    }

    /// Sign a message with Ed25519 (returns 64-byte signature).
    pub fn ed25519_sign(seed: String, msg: String) -> Val {
        let expanded = ed_expand_secret(seed);
        let a = head(expanded);
        let prefix = tail(expanded);
        let pub_ = ed_encode_point(ed_scalarmult(a, ed_b()));
        let r_hash = sha512(concat(prefix, msg));
        let r_sc = ed_hash_to_scalar(r_hash);
        let r_enc = ed_encode_point(ed_scalarmult(r_sc, ed_b()));
        let k_hash = sha512(concat(r_enc, pub_, msg));
        let k = ed_hash_to_scalar(k_hash);
        let sv = al_mod((r_sc + (k * a)), ed_l());
        concat(r_enc, bigint_to_bytes32(sv))
    }

    /// Verify Ed25519 signature with strict validation.
    pub fn ed25519_verify(pub_: String, msg: String, sig: String) -> Val {
        if ((!(pub_.len() == 32)) || (!(sig.len() == 64))) {
            None
        } else {
            let r_bytes = (&sig[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let sv = bytes32_to_bigint((&sig[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if ((sv < 0) || (sv >= ed_l())) {
                None
            } else {
                let r_pt = ed_decode_point(r_bytes);
                let a_pt = ed_decode_point(pub_);
                if (r_pt.is_none() || a_pt.is_none()) {
                    None
                } else if ((nth(0, a_pt) == 0) && (nth(1, a_pt) == 1)) {
                    None
                } else {
                    let cofactor_enc = ed_encode_point(ed_scalarmult(8, a_pt));
                    if (cofactor_enc == ed_encode_point(ed_identity())) {
                        None
                    } else {
                        let k_hash = sha512(concat(r_bytes, pub_, msg));
                        let k = ed_hash_to_scalar(k_hash);
                        let sb = ed_scalarmult(sv, ed_b());
                        let ka = ed_scalarmult(k, a_pt);
                        let rka = ed_point_add(r_pt, ka);
                        let lhs = ed_encode_point(sb);
                        let rhs = ed_encode_point(rka);
                        (lhs == rhs)
                    }
                }
            }
        }
    }

    /// DER encode length.
    // local
    fn der_length(n: i64) -> Val {
        if (n < 128) {
            bytes_byte(n)
        } else if (n < 256) {
            concat(bytes_byte(129), bytes_byte(n))
        } else {
            concat(bytes_byte(130), bytes_u16_be(n))
        }
    }

    /// DER wrap content with tag.
    // local
    fn der_wrap(tag: i64, content: String) -> Val {
        concat(bytes_byte(tag), der_length(content.len()), content)
    }

    /// DER SEQUENCE.
    // local
    fn der_seq(content: Val) -> Val {
        der_wrap(48, content)
    }

    /// DER BIT STRING with 0 unused bits.
    // local
    fn der_bitstring(content: String) -> Val {
        der_wrap(3, concat(bytes_byte(0), content))
    }

    /// Ed25519 OID: 1.3.101.112.
    // local
    fn ed25519_oid() -> Val {
        concat(bytes_byte(6), bytes_byte(3), bytes_byte(43), bytes_byte(101), bytes_byte(112))
    }

    /// Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
    // !caps: !fs-ro
    pub fn acr_tls_self_signed_cert() -> Val {
        let seed = random_bytes(32);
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

    /// Write a TLS plaintext record to fd.
    // local
    // !caps: !io
    fn tls_write_record(fd: i64, ct: i64, body: String) -> Val {
        let hdr = concat(bytes_byte(ct), bytes_byte(3), bytes_byte(3), bytes_u16_be(body.len()));
        acr_tcp_write(fd, concat(hdr, body), 10000)
    }

    /// Build nonce by XORing IV with sequence number.
    // local
    fn tls_nonce(iv: String, seq: i64) -> Val {
        let seq_bytes = concat(zero_bytes(4), bytes_u64_be(seq));
        bytes_xor(iv, seq_bytes)
    }

    /// Write an encrypted TLS 1.3 record.
    // local
    // !caps: !io
    fn tls_write_enc(fd: i64, key: String, iv: String, seq: i64, ct: i64, body: String) -> Val {
        let inner = concat(body, bytes_byte(ct));
        let nonce = tls_nonce(iv, seq);
        let enc_len = al_wrap((inner.len() + 16));
        let aad = concat(bytes_byte(23), bytes_byte(3), bytes_byte(3), bytes_u16_be(enc_len));
        let encrypted = aead_encrypt(key, nonce, aad, inner);
        acr_tcp_write(fd, concat(aad, encrypted), 10000)
    }

    /// Tail-recursive helper reading exact remaining bytes from fd.
    // local
    // !caps: !io
    fn tcp_read_exact_loop(fd: i64, remaining: i64, timeout_ms: i64, acc: String) -> Val {
        if (remaining <= 0) {
            acc
        } else {
            let chunk = acr_tcp_read(fd, remaining, timeout_ms);
            if (chunk.is_none() || (chunk == "")) {
                None
            } else {
                tcp_read_exact_loop(fd, al_wrap((remaining - chunk.len())), timeout_ms, concat(acc, chunk))
            }
        }
    }

    /// Read exactly n bytes from fd.
    // local
    // !caps: !io
    fn tcp_read_exact(fd: i64, n: i64, timeout_ms: i64) -> Val {
        tcp_read_exact_loop(fd, n, timeout_ms, "")
    }

    /// Read one TLS record. Returns (cons content-type body) or nil.
    // local
    // !caps: !io
    fn tls_read_record(fd: i64, timeout_ms: i64) -> Val {
        let hdr = tcp_read_exact(fd, 5, timeout_ms);
        if hdr.is_none() {
            None
        } else {
            let ct = al_at(hdr, 0);
            let rec_len = u16_be_at(hdr, 3);
            let body = tcp_read_exact(fd, rec_len, timeout_ms);
            if body.is_none() {
                None
            } else {
                cons(ct, body)
            }
        }
    }

    /// Decrypt a TLS 1.3 encrypted record. Returns (cons inner-ct plaintext) or nil.
    // local
    fn tls_decrypt_record(body: String, key: String, iv: String, seq: i64) -> Val {
        let nonce = tls_nonce(iv, seq);
        let aad = concat(bytes_byte(23), bytes_byte(3), bytes_byte(3), bytes_u16_be(body.len()));
        let inner = aead_decrypt(key, nonce, aad, body);
        if inner.is_none() {
            None
        } else {
            let __nl = (|__nl, i| {
                if (i < 0) {
                    None
                } else {
                    let b = al_at(inner, i);
                    if (b == 0) {
                        __nl(__nl, al_wrap((i - 1)))
                    } else {
                        cons(b, (&inner[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                    }
                }
            });
            __nl(__nl, al_wrap((inner.len() - 1)))
        }
    }

    /// Build ClientHello handshake message.
    // local
    fn tls_build_client_hello(random: String, pub_key: String) -> Val {
        let ciphers = concat(bytes_u16_be(2), bytes_byte(19), bytes_byte(3));
        let comp = concat(bytes_byte(1), bytes_byte(0));
        let ext_ver = concat(bytes_u16_be(43), bytes_u16_be(3), bytes_byte(2), bytes_byte(3), bytes_byte(4));
        let ext_grp = concat(bytes_u16_be(10), bytes_u16_be(4), bytes_u16_be(2), bytes_u16_be(29));
        let ext_sig = concat(bytes_u16_be(13), bytes_u16_be(4), bytes_u16_be(2), bytes_byte(8), bytes_byte(7));
        let ke = concat(bytes_u16_be(29), bytes_u16_be(32), pub_key);
        let ext_ks = concat(bytes_u16_be(51), bytes_u16_be(al_wrap((2 + ke.len()))), bytes_u16_be(ke.len()), ke);
        let sni_host = "localhost";
        let sni_e = concat(bytes_byte(0), bytes_u16_be(sni_host.len()), sni_host);
        let ext_sni = concat(bytes_u16_be(0), bytes_u16_be(al_wrap((2 + sni_e.len()))), bytes_u16_be(sni_e.len()), sni_e);
        let exts = concat(ext_sni, ext_ver, ext_grp, ext_sig, ext_ks);
        let ch_body = concat(bytes_byte(3), bytes_byte(3), random, bytes_byte(0), ciphers, comp, bytes_u16_be(exts.len()), exts);
        concat(bytes_byte(1), bytes_u24_be(ch_body.len()), ch_body)
    }

    /// Build ServerHello handshake message.
    // local
    fn tls_build_server_hello(random: String, pub_key: String, session_id: String) -> Val {
        let ext_ver = concat(bytes_u16_be(43), bytes_u16_be(2), bytes_byte(3), bytes_byte(4));
        let ext_ks = concat(bytes_u16_be(51), bytes_u16_be(36), bytes_u16_be(29), bytes_u16_be(32), pub_key);
        let exts = concat(ext_ver, ext_ks);
        let sh_body = concat(bytes_byte(3), bytes_byte(3), random, bytes_byte(session_id.len()), session_id, bytes_byte(19), bytes_byte(3), bytes_byte(0), bytes_u16_be(exts.len()), exts);
        concat(bytes_byte(2), bytes_u24_be(sh_body.len()), sh_body)
    }

    /// Parse ServerHello to extract X25519 public key (fully bounds-checked).
    // local
    fn tls_parse_server_hello(sh: String) -> Val {
        let slen = sh.len();
        if ((slen < 4) || (!(al_at(sh, 0) == 2))) {
            None
        } else {
            let blen = u24_be_at(sh, 1);
            if (al_wrap((4 + blen)) > slen) {
                None
            } else {
                let b = (&sh[4..al_wrap((4 + blen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let bn = b.len();
                if (bn < 40) {
                    None
                } else {
                    let sid_len = al_at(b, 34);
                    let off = al_wrap((38 + sid_len));
                    if (al_wrap((off + 2)) > bn) {
                        None
                    } else {
                        let ext_len = u16_be_at(b, off);
                        let estart = al_wrap((off + 2));
                        let eend = al_wrap((estart + ext_len));
                        if (eend > bn) {
                            None
                        } else {
                            let __nl = (|__nl, i| {
                                if (i >= eend) {
                                    None
                                } else if (al_wrap((i + 4)) > eend) {
                                    None
                                } else {
                                    let etype = u16_be_at(b, i);
                                    let elen = u16_be_at(b, al_wrap((i + 2)));
                                    let eoff = al_wrap((i + 4));
                                    if (al_wrap((eoff + elen)) > eend) {
                                        None
                                    } else if (etype == 51) {
                                        if (elen < 4) {
                                            None
                                        } else {
                                            let klen = u16_be_at(b, al_wrap((eoff + 2)));
                                            if (al_wrap((al_wrap((eoff + 4)) + klen)) > al_wrap((eoff + elen))) {
                                                None
                                            } else {
                                                (&b[al_wrap((eoff + 4))..al_wrap((al_wrap((eoff + 4)) + klen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                                            }
                                        }
                                    } else {
                                        __nl(__nl, al_wrap((eoff + elen)))
                                    }
                                }
                            });
                            __nl(__nl, estart)
                        }
                    }
                }
            }
        }
    }

    /// Parse ClientHello to extract X25519 public key (bounds-checked).
    // local
    fn tls_parse_client_hello(ch: String) -> Val {
        let clen = ch.len();
        if ((clen < 4) || (!(al_at(ch, 0) == 1))) {
            None
        } else {
            let blen = u24_be_at(ch, 1);
            if (al_wrap((4 + blen)) > clen) {
                None
            } else {
                let b = (&ch[4..al_wrap((4 + blen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let bn = b.len();
                if (bn < 38) {
                    None
                } else {
                    let sid_len = al_at(b, 34);
                    let off = al_wrap((35 + sid_len));
                    if (al_wrap((off + 2)) > bn) {
                        None
                    } else {
                        let cs_len = u16_be_at(b, off);
                        let off_2 = al_wrap((al_wrap((off + 2)) + cs_len));
                        if (al_wrap((off_2 + 1)) > bn) {
                            None
                        } else {
                            let cm_len = al_at(b, off_2);
                            let off_3 = al_wrap((al_wrap((off_2 + 1)) + cm_len));
                            if (al_wrap((off_3 + 2)) > bn) {
                                None
                            } else {
                                let ext_len = u16_be_at(b, off_3);
                                let estart = al_wrap((off_3 + 2));
                                let eend = al_wrap((estart + ext_len));
                                if (eend > bn) {
                                    None
                                } else {
                                    let __nl = (|__nl, i| {
                                        if (i >= eend) {
                                            None
                                        } else if (al_wrap((i + 4)) > eend) {
                                            None
                                        } else {
                                            let etype = u16_be_at(b, i);
                                            let elen = u16_be_at(b, al_wrap((i + 2)));
                                            let eoff = al_wrap((i + 4));
                                            if (al_wrap((eoff + elen)) > eend) {
                                                None
                                            } else if (etype == 51) {
                                                let si = al_wrap((eoff + 2));
                                                let __nl_2 = (|__nl_2, j| {
                                                    if (j >= al_wrap((eoff + elen))) {
                                                        None
                                                    } else if (al_wrap((j + 4)) > eend) {
                                                        None
                                                    } else {
                                                        let grp = u16_be_at(b, j);
                                                        let klen = u16_be_at(b, al_wrap((j + 2)));
                                                        if (al_wrap((al_wrap((j + 4)) + klen)) > eend) {
                                                            None
                                                        } else if (grp == 29) {
                                                            (&b[al_wrap((j + 4))..al_wrap((al_wrap((j + 4)) + klen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                                                        } else {
                                                            __nl_2(__nl_2, al_wrap((al_wrap((j + 4)) + klen)))
                                                        }
                                                    }
                                                });
                                                __nl_2(__nl_2, si)
                                            } else {
                                                __nl(__nl, al_wrap((eoff + elen)))
                                            }
                                        }
                                    });
                                    __nl(__nl, estart)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// Extract session ID from ClientHello (bounds-checked).
    // local
    fn tls_parse_ch_session_id(ch: String) -> Val {
        if (ch.len() < 39) {
            ""
        } else {
            let b = (&ch[4..ch.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let sid_len = al_at(b, 34);
            if ((sid_len == 0) || (al_wrap((35 + sid_len)) > b.len())) {
                ""
            } else {
                (&b[35..al_wrap((35 + sid_len))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            }
        }
    }

    /// Build EncryptedExtensions (empty).
    // local
    fn tls_build_ee() -> Val {
        let body = bytes_u16_be(0);
        concat(bytes_byte(8), bytes_u24_be(body.len()), body)
    }

    /// Build Certificate message.
    // local
    fn tls_build_cert(cert_der: String) -> Val {
        let entry = concat(bytes_u24_be(cert_der.len()), cert_der, bytes_u16_be(0));
        let clist = concat(bytes_byte(0), bytes_u24_be(entry.len()), entry);
        concat(bytes_byte(11), bytes_u24_be(clist.len()), clist)
    }

    /// Build CertificateVerify message.
    // local
    fn tls_build_cv(seed: String, th: String) -> Val {
        let ctx = concat(bytes_from_list({
            let __nl = (|__nl, i, acc| {
                if (i >= 64) {
                    reverse(acc)
                } else {
                    __nl(__nl, al_wrap((i + 1)), cons(32, acc))
                }
            });
            __nl(__nl, 0, None)
        }), "TLS 1.3, server CertificateVerify", bytes_byte(0), th);
        let sig = ed25519_sign(seed, ctx);
        let body = concat(bytes_byte(8), bytes_byte(7), bytes_u16_be(sig.len()), sig);
        concat(bytes_byte(15), bytes_u24_be(body.len()), body)
    }

    /// Build Finished message.
    // local
    fn tls_build_finished(base_key: String, th: String) -> Val {
        let verify = tls13_finished_verify(base_key, th);
        concat(bytes_byte(20), bytes_u24_be(verify.len()), verify)
    }

    /// Internal TLS 1.3 client connector with optional 32-byte pinned Ed25519 public key ("" disables pin).
    // local
    // !caps: (!io !fs-ro)
    fn tls_connect_impl(host: String, port: i64, pin_pub: String, timeout_ms: i64) -> Val {
        let fd = acr_tcp_connect(host, port, timeout_ms);
        if fd.is_none() {
            None
        } else {
            let priv_ = random_bytes(32);
            let pub_ = x25519_base(priv_);
            let cr = random_bytes(32);
            let ch = tls_build_client_hello(cr, pub_);
            let wr = tls_write_record(fd, 22, ch);
            let rec = tls_read_record(fd, timeout_ms);
            if rec.is_none() {
                let _ = acr_tcp_close(fd);
                None
            } else {
                let sh = tail(rec);
                let spub = tls_parse_server_hello(sh);
                if (spub.is_none() || (!(spub.len() == 32))) {
                    let _ = acr_tcp_close(fd);
                    None
                } else {
                    let shared = x25519_scalarmult(priv_, spub);
                    if al_truthy(bytes_ct_eq(shared, zero_bytes(32))) {
                        let _ = acr_tcp_close(fd);
                        None
                    } else {
                        let hh = sha256(concat(ch, sh));
                        let hk = tls13_derive_hs_secrets(shared, hh);
                        tls_client_process_hs(fd, hk, ch, sh, pin_pub, timeout_ms)
                    }
                }
            }
        }
    }

    /// Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
    /// Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect_pinned(host: String, port: i64, expected_pub: String, timeout_ms: i64) -> Val {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            tls_connect_impl(host, port, expected_pub, timeout_ms)
        }
    }

    /// Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
    /// Use acr-tls-connect-pinned when authenticating a specific server identity.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect(host: String, port: i64, timeout_ms: i64) -> Val {
        tls_connect_impl(host, port, "", timeout_ms)
    }

    /// Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil.
    // local
    fn der_read_tlv(buf: String, off: i64, end: i64) -> Val {
        if (al_wrap((off + 2)) > end) {
            None
        } else {
            let tag = al_at(buf, off);
            let l0 = al_at(buf, al_wrap((off + 1)));
            if (l0 < 128) {
                let vstart = al_wrap((off + 2));
                let vend = al_wrap((al_wrap((off + 2)) + l0));
                if (vend > end) {
                    None
                } else {
                    vec![tag, vstart, vend, vend]
                }
            } else if (l0 == 129) {
                if (al_wrap((off + 3)) > end) {
                    None
                } else {
                    let vlen = al_at(buf, al_wrap((off + 2)));
                    let vstart = al_wrap((off + 3));
                    let vend = al_wrap((vstart + vlen));
                    if (vend > end) {
                        None
                    } else {
                        vec![tag, vstart, vend, vend]
                    }
                }
            } else if (l0 == 130) {
                if (al_wrap((off + 4)) > end) {
                    None
                } else {
                    let vlen = (al_wrap((al_at(buf, al_wrap((off + 2))) << 8)) | al_at(buf, al_wrap((off + 3))));
                    let vstart = al_wrap((off + 4));
                    let vend = al_wrap((vstart + vlen));
                    if (vend > end) {
                        None
                    } else {
                        vec![tag, vstart, vend, vend]
                    }
                }
            } else {
                None
            }
        }
    }

    /// Skip n ASN.1 DER TLVs in buf[off..end), returning the next offset or -1 on malformed DER.
    // local
    fn der_skip_n(buf: String, off: i64, end: i64, n: i64) -> i64 {
        if (n <= 0) {
            off
        } else {
            let tlv = der_read_tlv(buf, off, end);
            if tlv.is_none() {
                -1
            } else {
                der_skip_n(buf, nth(3, tlv), end, al_wrap((n - 1)))
            }
        }
    }

    /// Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo.
    // local
    fn tls_extract_cert_ed25519_pub(cert_der: String) -> Val {
        let n = cert_der.len();
        let c_tlv = der_read_tlv(cert_der, 0, n);
        if (c_tlv.is_none() || (!(nth(0, c_tlv) == 48))) {
            None
        } else {
            let tbs = der_read_tlv(cert_der, nth(1, c_tlv), nth(2, c_tlv));
            if (tbs.is_none() || (!(nth(0, tbs) == 48))) {
                None
            } else {
                let tstart = nth(1, tbs);
                let tend = nth(2, tbs);
                let first = der_read_tlv(cert_der, tstart, tend);
                if first.is_none() {
                    None
                } else {
                    let after_ver = (if (nth(0, first) == 160) { nth(3, first) } else { tstart });
                    let spki_off = der_skip_n(cert_der, after_ver, tend, 5);
                    if (spki_off < 0) {
                        None
                    } else {
                        let spki = der_read_tlv(cert_der, spki_off, tend);
                        if (spki.is_none() || (!(nth(0, spki) == 48))) {
                            None
                        } else {
                            let alg = der_read_tlv(cert_der, nth(1, spki), nth(2, spki));
                            let bs = (if alg.is_none() { None } else { der_read_tlv(cert_der, nth(3, alg), nth(2, spki)) });
                            if (alg.is_none() || (!(nth(0, alg) == 48)) || bs.is_none() || (!(nth(0, bs) == 3))) {
                                None
                            } else {
                                let oid_tlv = der_read_tlv(cert_der, nth(1, alg), nth(2, alg));
                                let bs_start = nth(1, bs);
                                let bs_end = nth(2, bs);
                                if (oid_tlv.is_none() ||
                                    (!(nth(0, oid_tlv) == 6)) ||
                                    (!((&cert_der[nth(1, oid_tlv)..nth(2, oid_tlv)] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == bytes_concat(vec![bytes_byte(43), bytes_byte(101), bytes_byte(112)]))) ||
                                    (!(al_wrap((bs_end - bs_start)) == 33)) ||
                                    (!(al_at(cert_der, bs_start) == 0))) {
                                    None
                                } else {
                                    (&cert_der[al_wrap((bs_start + 1))..bs_end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
    pub fn acr_tls_cert_pubkey(cert_der: String) -> Val {
        tls_extract_cert_ed25519_pub(cert_der)
    }

    /// Extract leaf certificate DER bytes from a TLS Certificate handshake message.
    // local
    fn tls_extract_leaf_cert(msg: String) -> Val {
        let n = msg.len();
        if (n < 11) {
            None
        } else {
            let cert_len = u24_be_at(msg, 8);
            if (al_wrap((11 + cert_len)) > n) {
                None
            } else {
                (&msg[11..al_wrap((11 + cert_len))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            }
        }
    }

    /// Build CertificateVerify context bytes for signature verification.
    // local
    fn tls_cv_context(th_hash: String) -> Val {
        concat(bytes_from_list({
            let __nl = (|__nl, i, acc| {
                if (i >= 64) {
                    reverse(acc)
                } else {
                    __nl(__nl, al_wrap((i + 1)), cons(32, acc))
                }
            });
            __nl(__nl, 0, None)
        }), "TLS 1.3, server CertificateVerify", bytes_byte(0), th_hash)
    }

    /// Parse and verify CertificateVerify message; returns t if valid, nil otherwise.
    // local
    fn tls_verify_cv(msg: String, cert_pub: String, transcript: String) -> Val {
        if (msg.len() < 8) {
            None
        } else {
            let scheme_hi = al_at(msg, 4);
            let scheme_lo = al_at(msg, 5);
            let sig_len = u16_be_at(msg, 6);
            if ((!(scheme_hi == 8)) || (!(scheme_lo == 7))) {
                None
            } else if (!(sig_len == 64)) {
                None
            } else if (msg.len() < al_wrap((8 + sig_len))) {
                None
            } else {
                let sig = (&msg[8..al_wrap((8 + sig_len))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let ctx = tls_cv_context(sha256(transcript));
                ed25519_verify(cert_pub, ctx, sig)
            }
        }
    }

    /// Parse handshake messages, authenticating Certificate (plus optional pubkey pin), CertificateVerify, and Finished.
    /// Returns (list 'done full-tr) | (list 'more tr remaining seen-cert seen-cv cert-pub) | 'err.
    // local
    fn tls_client_consume_hs(buf: String, off: i64, tr: String, s_hs: String, pin_pub: String, seen_cert: bool, seen_cv: bool, cert_pub: String) -> Val {
        let n = buf.len();
        if (off >= n) {
            vec![sym("more"), tr, "", seen_cert, seen_cv, cert_pub]
        } else if (al_wrap((off + 4)) > n) {
            vec![
                sym("more"),
                tr,
                (&buf[off..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                seen_cert,
                seen_cv,
                cert_pub
            ]
        } else {
            let ht = al_at(buf, off);
            let mlen = al_wrap((al_wrap((al_at(buf, al_wrap((off + 1))) << 16)) + al_wrap((al_wrap((al_at(buf, al_wrap((off + 2))) << 8)) + al_at(buf, al_wrap((off + 3)))))));
            let end = al_wrap((al_wrap((off + 4)) + mlen));
            if (end > n) {
                vec![
                    sym("more"),
                    tr,
                    (&buf[off..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    seen_cert,
                    seen_cv,
                    cert_pub
                ]
            } else {
                let msg = (&buf[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if (ht == 11) {
                    let leaf = tls_extract_leaf_cert(msg);
                    let pub_ = (if leaf.is_none() { None } else { tls_extract_cert_ed25519_pub(leaf) });
                    if (pub_.is_none() || ((pin_pub.len() > 0) && (!(al_truthy(bytes_ct_eq(pub_, pin_pub)))))) {
                        sym("err")
                    } else {
                        tls_client_consume_hs(buf, end, concat(tr, msg), s_hs, pin_pub, true, seen_cv, pub_)
                    }
                } else if (ht == 15) {
                    if (!al_truthy(seen_cert)) {
                        sym("err")
                    } else if (!(al_truthy(tls_verify_cv(msg, cert_pub, tr)))) {
                        sym("err")
                    } else {
                        tls_client_consume_hs(buf, end, concat(tr, msg), s_hs, pin_pub, seen_cert, true, cert_pub)
                    }
                } else if (ht == 20) {
                    if ((!al_truthy(seen_cert)) || (!al_truthy(seen_cv))) {
                        sym("err")
                    } else {
                        let expected = tls13_finished_verify(s_hs, sha256(tr));
                        let got = (&msg[4..msg.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                        if al_truthy(bytes_ct_eq(got, expected)) {
                            vec![sym("done"), concat(tr, msg)]
                        } else {
                            sym("err")
                        }
                    }
                } else {
                    tls_client_consume_hs(buf, end, concat(tr, msg), s_hs, pin_pub, seen_cert, seen_cv, cert_pub)
                }
            }
        }
    }

    /// Tail-recursive client handshake record reader with server authentication state.
    // local
    // !caps: !io
    fn tls_client_hs_loop(fd: i64, hk: HashMap<Val, Val>, sk: String, siv: String, s_hs: String, pin_pub: String, seq: i64, tr: String, hs_buf: String, timeout_ms: i64, seen_cert: bool, seen_cv: bool, cert_pub: String) -> Val {
        let rec = tls_read_record(fd, timeout_ms);
        if rec.is_none() {
            let _ = acr_tcp_close(fd);
            None
        } else {
            let ct = head(rec);
            let body = tail(rec);
            if (ct == 20) {
                tls_client_hs_loop(fd, hk, sk, siv, s_hs, pin_pub, seq, tr, hs_buf, timeout_ms, seen_cert, seen_cv, cert_pub)
            } else if (ct == 23) {
                let dec = tls_decrypt_record(body, sk, siv, seq);
                if dec.is_none() {
                    let _ = acr_tcp_close(fd);
                    None
                } else {
                    let ict = head(dec);
                    let ibody = tail(dec);
                    if (!(ict == 22)) {
                        tls_client_hs_loop(fd, hk, sk, siv, s_hs, pin_pub, al_wrap((seq + 1)), tr, hs_buf, timeout_ms, seen_cert, seen_cv, cert_pub)
                    } else {
                        let combined = concat(hs_buf, ibody);
                        let st = tls_client_consume_hs(combined, 0, tr, s_hs, pin_pub, seen_cert, seen_cv, cert_pub);
                        if al_eq(st, sym("err")) {
                            let _ = acr_tcp_close(fd);
                            None
                        } else if al_eq(head(st), sym("done")) {
                            tls_client_send_finished(fd, hk, nth(1, st), timeout_ms)
                        } else {
                            tls_client_hs_loop(fd, hk, sk, siv, s_hs, pin_pub, al_wrap((seq + 1)), nth(1, st), nth(2, st), timeout_ms, nth(3, st), nth(4, st), nth(5, st))
                        }
                    }
                }
            } else {
                let _ = acr_tcp_close(fd);
                None
            }
        }
    }

    /// Process server handshake (EncryptedExtensions, Certificate, CertVerify, Finished).
    // local
    // !caps: !io
    fn tls_client_process_hs(fd: i64, hk: HashMap<Val, Val>, ch: String, sh: String, pin_pub: String, timeout_ms: i64) -> Val {
        let sk = hk.get(sym("s-key"));
        let siv = hk.get(sym("s-iv"));
        let s_hs = hk.get(sym("s-hs"));
        tls_client_hs_loop(fd, hk, sk, siv, s_hs, pin_pub, 0, concat(ch, sh), "", timeout_ms, None, None, "")
    }

    /// Send client Finished and derive app keys (RFC 8446 §7.1: app hash is up to server Finished).
    // local
    // !caps: !io
    fn tls_client_send_finished(fd: i64, hk: HashMap<Val, Val>, transcript: String, timeout_ms: i64) -> Val {
        let c_hs = hk.get(sym("c-hs"));
        let c_key = hk.get(sym("c-key"));
        let c_iv = hk.get(sym("c-iv"));
        let hs_secret = hk.get(sym("hs-secret"));
        let wr1 = tls_write_record(fd, 20, bytes_byte(1));
        let fh = sha256(transcript);
        let c_fin = tls_build_finished(c_hs, fh);
        let wr2 = tls_write_enc(fd, c_key, c_iv, 0, 22, c_fin);
        let ak = tls13_derive_app_secrets(hs_secret, fh);
        HashMap::from([
            (sym("fd"), fd),
            (sym("c-key"), ak.get(sym("c-key"))),
            (sym("c-iv"), ak.get(sym("c-iv"))),
            (sym("s-key"), ak.get(sym("s-key"))),
            (sym("s-iv"), ak.get(sym("s-iv"))),
            (sym("c-seq"), 0),
            (sym("s-seq"), 0),
            (sym("role"), sym("client"))
        ])
    }

    /// Accept TLS 1.3 connection as server. Returns conn map or nil.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept(lfd: i64, cert_der: String, priv_seed: String, timeout_ms: i64) -> Val {
        let fd = acr_tcp_accept(lfd, timeout_ms);
        if fd.is_none() {
            None
        } else {
            tls_server_hs(fd, cert_der, priv_seed, timeout_ms)
        }
    }

    /// Perform server-side TLS 1.3 handshake on accepted fd.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_hs(fd: i64, cert_der: String, priv_seed: String, timeout_ms: i64) -> Val {
        let rec = tls_read_record(fd, timeout_ms);
        if rec.is_none() {
            let _ = acr_tcp_close(fd);
            None
        } else {
            let ch = tail(rec);
            let cpub = tls_parse_client_hello(ch);
            if (cpub.is_none() || (!(cpub.len() == 32))) {
                let _ = acr_tcp_close(fd);
                None
            } else {
                let sid = tls_parse_ch_session_id(ch);
                let priv_ = random_bytes(32);
                let pub_ = x25519_base(priv_);
                let sr = random_bytes(32);
                let sh = tls_build_server_hello(sr, pub_, sid);
                let wr1 = tls_write_record(fd, 22, sh);
                let wr2 = tls_write_record(fd, 20, bytes_byte(1));
                let shared = x25519_scalarmult(priv_, cpub);
                if al_truthy(bytes_ct_eq(shared, zero_bytes(32))) {
                    let _ = acr_tcp_close(fd);
                    None
                } else {
                    let hh = sha256(concat(ch, sh));
                    let hk = tls13_derive_hs_secrets(shared, hh);
                    let sk = hk.get(sym("s-key"));
                    let siv = hk.get(sym("s-iv"));
                    let s_hs = hk.get(sym("s-hs"));
                    let c_hs = hk.get(sym("c-hs"));
                    let ck = hk.get(sym("c-key"));
                    let civ = hk.get(sym("c-iv"));
                    let hs_secret = hk.get(sym("hs-secret"));
                    let tr = concat(ch, sh);
                    let ee = tls_build_ee();
                    let wr3 = tls_write_enc(fd, sk, siv, 0, 22, ee);
                    let tr_2 = concat(tr, ee);
                    let cert_msg = tls_build_cert(cert_der);
                    let wr4 = tls_write_enc(fd, sk, siv, 1, 22, cert_msg);
                    let tr_3 = concat(tr_2, cert_msg);
                    let cv = tls_build_cv(priv_seed, sha256(tr_3));
                    let wr5 = tls_write_enc(fd, sk, siv, 2, 22, cv);
                    let tr_4 = concat(tr_3, cv);
                    let fh = sha256(tr_4);
                    let s_fin = tls_build_finished(s_hs, fh);
                    let wr6 = tls_write_enc(fd, sk, siv, 3, 22, s_fin);
                    let tr_5 = concat(tr_4, s_fin);
                    tls_server_read_fin(fd, ck, civ, c_hs, hs_secret, tr_5, timeout_ms)
                }
            }
        }
    }

    /// Tail-recursive helper reading client Finished record.
    // local
    // !caps: !io
    fn tls_server_read_fin_loop(fd: i64, ck: String, civ: String, c_hs: String, hs_secret: String, tr: String, timeout_ms: i64, seq: i64) -> Val {
        let rec = tls_read_record(fd, timeout_ms);
        if rec.is_none() {
            let _ = acr_tcp_close(fd);
            None
        } else {
            let ct = head(rec);
            let body = tail(rec);
            if (ct == 20) {
                tls_server_read_fin_loop(fd, ck, civ, c_hs, hs_secret, tr, timeout_ms, seq)
            } else if (ct == 23) {
                let dec = tls_decrypt_record(body, ck, civ, seq);
                if dec.is_none() {
                    let _ = acr_tcp_close(fd);
                    None
                } else {
                    let ict = head(dec);
                    let ibody = tail(dec);
                    if ((ict == 22) && (al_at(ibody, 0) == 20)) {
                        let fh = sha256(tr);
                        let expected = tls13_finished_verify(c_hs, fh);
                        let got = (&ibody[4..ibody.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                        if al_truthy(bytes_ct_eq(got, expected)) {
                            let ak = tls13_derive_app_secrets(hs_secret, fh);
                            HashMap::from([
                                (sym("fd"), fd),
                                (sym("c-key"), ak.get(sym("c-key"))),
                                (sym("c-iv"), ak.get(sym("c-iv"))),
                                (sym("s-key"), ak.get(sym("s-key"))),
                                (sym("s-iv"), ak.get(sym("s-iv"))),
                                (sym("c-seq"), 0),
                                (sym("s-seq"), 0),
                                (sym("role"), sym("server"))
                            ])
                        } else {
                            let _ = acr_tcp_close(fd);
                            None
                        }
                    } else {
                        tls_server_read_fin_loop(fd, ck, civ, c_hs, hs_secret, tr, timeout_ms, al_wrap((seq + 1)))
                    }
                }
            } else {
                let _ = acr_tcp_close(fd);
                None
            }
        }
    }

    /// Read client Finished and derive app keys (RFC 8446 §7.1: app hash is up to server Finished).
    // local
    // !caps: !io
    fn tls_server_read_fin(fd: i64, ck: String, civ: String, c_hs: String, hs_secret: String, tr: String, timeout_ms: i64) -> Val {
        tls_server_read_fin_loop(fd, ck, civ, c_hs, hs_secret, tr, timeout_ms, 0)
    }

    /// Tail-recursive chunked TLS record writer (seq capped at 2^50; closes fd on error to prevent AEAD nonce reuse).
    // local
    // !caps: !io
    fn tls_write_loop(fd: i64, role: Symbol, key: String, iv: String, data: String, off: i64, s: i64, conn: HashMap<Val, Val>) -> Val {
        if (off >= data.len()) {
            if al_eq(role, sym("client")) {
                map_put(conn, sym("c-seq"), s)
            } else {
                map_put(conn, sym("s-seq"), s)
            }
        } else if (s >= 1125899906842624) {
            acr_tcp_close(fd);
            None
        } else {
            let rem = al_wrap((data.len() - off));
            let chunk_len = (if (rem > 16384) { 16384 } else { rem });
            let chunk = (&data[off..al_wrap((off + chunk_len))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let wr = tls_write_enc(fd, key, iv, s, 23, chunk);
            if wr.is_none() {
                acr_tcp_close(fd);
                None
            } else {
                tls_write_loop(fd, role, key, iv, data, al_wrap((off + chunk_len)), al_wrap((s + 1)), conn)
            }
        }
    }

    /// Write application data over TLS.
    // !caps: !io
    pub fn acr_tls_write(conn: HashMap<Val, Val>, data: String) -> Val {
        let role = conn.get(sym("role"));
        let key = (if al_eq(role, sym("client")) { conn.get(sym("c-key")) } else { conn.get(sym("s-key")) });
        let iv = (if al_eq(role, sym("client")) { conn.get(sym("c-iv")) } else { conn.get(sym("s-iv")) });
        let seq = (if al_eq(role, sym("client")) { conn.get(sym("c-seq")) } else { conn.get(sym("s-seq")) });
        let fd = conn.get(sym("fd"));
        tls_write_loop(fd, role, key, iv, data, 0, seq, conn)
    }

    /// Tail-recursive TLS application record reader.
    // local
    // !caps: !io
    fn tls_read_loop(fd: i64, role: Symbol, key: String, iv: String, conn: HashMap<Val, Val>, timeout_ms: i64, s: i64) -> Val {
        let rec = tls_read_record(fd, timeout_ms);
        if rec.is_none() {
            None
        } else {
            let ct = head(rec);
            let body = tail(rec);
            if (ct == 20) {
                tls_read_loop(fd, role, key, iv, conn, timeout_ms, s)
            } else if (ct == 23) {
                let dec = tls_decrypt_record(body, key, iv, s);
                if dec.is_none() {
                    None
                } else {
                    let ict = head(dec);
                    let ibody = tail(dec);
                    if (ict == 23) {
                        let c = if al_eq(role, sym("client")) {
                            map_put(conn, sym("s-seq"), al_wrap((s + 1)))
                        } else {
                            map_put(conn, sym("c-seq"), al_wrap((s + 1)))
                        };
                        cons(c, ibody)
                    } else if (ict == 22) {
                        tls_read_loop(fd, role, key, iv, conn, timeout_ms, al_wrap((s + 1)))
                    } else if (ict == 21) {
                        if ((ibody.len() >= 2) && (al_at(ibody, 1) == 0)) {
                            let c = if al_eq(role, sym("client")) {
                                map_put(conn, sym("s-seq"), al_wrap((s + 1)))
                            } else {
                                map_put(conn, sym("c-seq"), al_wrap((s + 1)))
                            };
                            cons(c, sym("eof"))
                        } else {
                            None
                        }
                    } else {
                        tls_read_loop(fd, role, key, iv, conn, timeout_ms, al_wrap((s + 1)))
                    }
                }
            } else {
                None
            }
        }
    }

    /// Read application data from TLS. Returns (cons updated-conn str), (cons updated-conn 'eof) on
    /// authenticated close_notify, or nil on transport/timeout/AEAD error.
    // !caps: !io
    pub fn acr_tls_read(conn: HashMap<Val, Val>, timeout_ms: i64) -> Val {
        let role = conn.get(sym("role"));
        let key = (if al_eq(role, sym("client")) { conn.get(sym("s-key")) } else { conn.get(sym("c-key")) });
        let iv = (if al_eq(role, sym("client")) { conn.get(sym("s-iv")) } else { conn.get(sym("c-iv")) });
        let seq = (if al_eq(role, sym("client")) { conn.get(sym("s-seq")) } else { conn.get(sym("c-seq")) });
        let fd = conn.get(sym("fd"));
        tls_read_loop(fd, role, key, iv, conn, timeout_ms, seq)
    }

    /// Close TLS connection with close_notify.
    // !caps: !io
    pub fn acr_tls_close(conn: HashMap<Val, Val>) -> Val {
        let fd = conn.get(sym("fd"));
        let role = conn.get(sym("role"));
        let key = (if al_eq(role, sym("client")) { conn.get(sym("c-key")) } else { conn.get(sym("s-key")) });
        let iv = (if al_eq(role, sym("client")) { conn.get(sym("c-iv")) } else { conn.get(sym("s-iv")) });
        let seq = (if al_eq(role, sym("client")) { conn.get(sym("c-seq")) } else { conn.get(sym("s-seq")) });
        tls_write_enc(fd, key, iv, seq, 21, concat(bytes_byte(1), bytes_byte(0)));
        acr_tcp_close(fd)
    }

    /// Tail-recursive HTTPS accept loop.
    // local
    // !caps: (!io !fs-ro !actors !dyn)
    fn acr_https_accept_loop(lfd: i64, cert_der: String, priv_seed: String, handler: Val) -> Val {
        let fd = acr_tcp_accept(lfd, 60000);
        if (!fd.is_none()) {
            spawn(
                (|| {
                    acr_https_handle_conn(fd, cert_der, priv_seed, handler)
                }),
                None
            );
            acr_https_accept_loop(lfd, cert_der, priv_seed, handler)
        } else {
            None
        }
    }

    /// Start HTTPS server. Returns handle map.
    // !caps: (!io !fs-ro !actors !dyn)
    pub fn acr_https_start(port: i64, handler: Val, cert_der: String, priv_seed: String) -> Val {
        let lr = acr_tcp_listen(port);
        let lfd = head(lr);
        let actual_port = tail(lr);
        let parent = self_();
        let srv_pid = spawn(
            (|| {
                send(parent, vec![sym("ready"), actual_port]);
                acr_https_accept_loop(lfd, cert_der, priv_seed, handler)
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
                    HashMap::from([(sym("lfd"), lfd), (sym("port"), p), (sym("pid"), srv_pid)])
                } else {
                    None
                }
            }
        }
    }

    /// Get HTTPS server port.
    pub fn acr_https_port(handle: HashMap<Val, Val>) -> i64 {
        handle.get(sym("port"))
    }

    /// Stop HTTPS server.
    // !caps: (!io !actors)
    pub fn acr_https_stop(handle: HashMap<Val, Val>) -> Val {
        acr_tcp_close(handle.get(sym("lfd")));
        true
    }

    /// Read complete HTTP request (headers + declared Content-Length body) over TLS before dispatch.
    // local
    // !caps: !io
    fn acr_https_read_req_loop(conn: HashMap<Val, Val>, timeout_ms: i64, acc: String, max_len: i64) -> Val {
        if (acc.len() >= max_len) {
            None
        } else {
            let bs = find_http_body_start(acc, 0);
            if (bs >= 0) {
                let cl = parse_http_content_length(acc, 0, bs, -2);
                if (cl == -1) {
                    None
                } else if (cl == -2) {
                    cons(conn, acc)
                } else if (al_wrap((acc.len() - bs)) >= cl) {
                    cons(
                        conn,
                        (&acc[0..al_wrap((bs + cl))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    )
                } else {
                    let rd = acr_tls_read(conn, timeout_ms);
                    if (rd.is_none() || al_eq(tail(rd), sym("eof"))) {
                        None
                    } else {
                        acr_https_read_req_loop(head(rd), timeout_ms, concat(acc, tail(rd)), max_len)
                    }
                }
            } else {
                let rd = acr_tls_read(conn, timeout_ms);
                if (rd.is_none() || al_eq(tail(rd), sym("eof"))) {
                    None
                } else {
                    acr_https_read_req_loop(head(rd), timeout_ms, concat(acc, tail(rd)), max_len)
                }
            }
        }
    }

    /// Handle one HTTPS connection (reads complete HTTP request before dispatch; never reuses AEAD nonces).
    // local
    // !caps: (!io !fs-ro !actors !dyn)
    fn acr_https_handle_conn(fd: i64, cert_der: String, priv_seed: String, handler: Val) -> Val {
        let conn = tls_server_hs(fd, cert_der, priv_seed, 10000);
        if conn.is_none() {
            acr_tcp_close(fd)
        } else {
            let rd = acr_https_read_req_loop(conn, 10000, "", 4194304);
            if rd.is_none() {
                acr_tcp_close(conn.get(sym("fd")))
            } else {
                let conn2 = head(rd);
                let resp_wire = build_http_resp(handler(parse_http_req(tail(rd))));
                let conn3 = acr_tls_write(conn2, resp_wire);
                if conn3.is_none() {
                    None
                } else {
                    acr_tls_close(conn3)
                }
            }
        }
    }

    /// Parse simple HTTP request.
    // local
    fn parse_http_req(data: String) -> Val {
        let nl = {
            let __nl = (|__nl, i| {
                if (i >= data.len()) {
                    data.len()
                } else if ((al_at(data, i) == 13) &&
                    (al_wrap((i + 1)) < data.len()) &&
                    (al_at(data, al_wrap((i + 1))) == 10)) {
                    i
                } else {
                    __nl(__nl, al_wrap((i + 1)))
                }
            });
            __nl(__nl, 0)
        };
        let rl = (&data[0..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let sp1 = {
            let __nl = (|__nl, i| {
                if (i >= rl.len()) {
                    0
                } else if (al_at(rl, i) == 32) {
                    i
                } else {
                    __nl(__nl, al_wrap((i + 1)))
                }
            });
            __nl(__nl, 0)
        };
        let method = (&rl[0..sp1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let rest = (&rl[al_wrap((sp1 + 1))..rl.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let sp2 = {
            let __nl = (|__nl, i| {
                if (i >= rest.len()) {
                    rest.len()
                } else if (al_at(rest, i) == 32) {
                    i
                } else {
                    __nl(__nl, al_wrap((i + 1)))
                }
            });
            __nl(__nl, 0)
        };
        let fpath = (&rest[0..sp2] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let qpos = {
            let __nl = (|__nl, i| {
                if (i >= fpath.len()) {
                    fpath.len()
                } else if (al_at(fpath, i) == 63) {
                    i
                } else {
                    __nl(__nl, al_wrap((i + 1)))
                }
            });
            __nl(__nl, 0)
        };
        let path = (&fpath[0..qpos] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let query = if (qpos < fpath.len()) {
            (&fpath[al_wrap((qpos + 1))..fpath.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            ""
        };
        let bstart = {
            let __nl = (|__nl, i| {
                if (al_wrap((i + 3)) >= data.len()) {
                    data.len()
                } else if ((al_at(data, i) == 13) &&
                    (al_at(data, al_wrap((i + 1))) == 10) &&
                    (al_at(data, al_wrap((i + 2))) == 13) &&
                    (al_at(data, al_wrap((i + 3))) == 10)) {
                    al_wrap((i + 4))
                } else {
                    __nl(__nl, al_wrap((i + 1)))
                }
            });
            __nl(__nl, 0)
        };
        let body = if (bstart < data.len()) {
            (&data[bstart..data.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            ""
        };
        HashMap::from([
            (sym(":method"), method),
            (sym(":path"), path),
            (sym(":query"), query),
            (sym(":body"), body),
            (sym(":headers"), HashMap::new())
        ])
    }

    /// Build simple HTTP response.
    // local
    fn build_http_resp(resp: HashMap<Val, Val>) -> Val {
        let status = (if resp.contains_key(sym(":status")) { resp.get(sym(":status")) } else { 200 });
        let body = (if resp.contains_key(sym(":body")) { resp.get(sym(":body")) } else { "" });
        let ct = if resp.contains_key(sym(":content-type")) {
            resp.get(sym(":content-type"))
        } else {
            "text/plain"
        };
        concat("HTTP/1.1 ", number_to_string(status), " OK\r\n", "Content-Type: ", ct, "\r\n", "Content-Length: ", number_to_string(body.len()), "\r\n", "Connection: close\r\n\r\n", body)
    }

    /// Make HTTPS GET request (unpinned).
    // !caps: (!io !fs-ro)
    pub fn acr_https_get(host: String, port: i64, path: String) -> Val {
        acr_https_request(host, port, "GET", path, "", 10000)
    }

    /// Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
    // !caps: (!io !fs-ro)
    pub fn acr_https_get_pinned(host: String, port: i64, path: String, expected_pub: String) -> Val {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            acr_https_request_impl(host, port, "GET", path, "", expected_pub, 10000)
        }
    }

    /// Find the byte offset right after "\r\n\r\n" in an HTTP response (or -1 if incomplete).
    // local
    fn find_http_body_start(resp: String, i: i64) -> i64 {
        if (al_wrap((i + 3)) >= resp.len()) {
            -1
        } else if ((al_at(resp, i) == 13) &&
            (al_at(resp, al_wrap((i + 1))) == 10) &&
            (al_at(resp, al_wrap((i + 2))) == 13) &&
            (al_at(resp, al_wrap((i + 3))) == 10)) {
            al_wrap((i + 4))
        } else {
            find_http_body_start(resp, al_wrap((i + 1)))
        }
    }

    /// Parse decimal digits starting at s[i..end) after optional spaces/tabs, returning -1 on invalid.
    // local
    fn parse_cl_digits(s: String, i: i64, end: i64, acc: i64, nd: i64) -> i64 {
        if (i >= end) {
            if (nd > 0) {
                acc
            } else {
                -1
            }
        } else {
            let c = al_at(s, i);
            if ((nd == 0) && ((c == 32) || (c == 9))) {
                parse_cl_digits(s, al_wrap((i + 1)), end, acc, 0)
            } else if ((c >= 48) && (c <= 57)) {
                parse_cl_digits(s, al_wrap((i + 1)), end, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))), al_wrap((nd + 1)))
            } else if ((c == 13) || (c == 10) || (c == 32) || (c == 9)) {
                if (nd > 0) {
                    acc
                } else {
                    -1
                }
            } else {
                -1
            }
        }
    }

    /// Case-insensitive prefix check for "content-length:" at s[i..end).
    // local
    fn is_cl_header_at(s: String, i: i64, end: i64, pat: String, j: i64) -> bool {
        if (j >= pat.len()) {
            true
        } else if (al_wrap((i + j)) >= end) {
            None
        } else {
            let c = al_at(s, al_wrap((i + j)));
            let lc = (if ((c >= 65) && (c <= 90)) { al_wrap((c + 32)) } else { c });
            if (lc == al_at(pat, j)) {
                is_cl_header_at(s, i, end, pat, al_wrap((j + 1)))
            } else {
                None
            }
        }
    }

    /// Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
    /// Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
    // local
    fn parse_http_content_length(hdrs: String, i: i64, end: i64, found: i64) -> i64 {
        if (i >= end) {
            found
        } else {
            let nl0 = bytes_find_byte(hdrs, i, 10);
            let next_i = (if ((nl0 < 0) || (nl0 >= end)) { end } else { al_wrap((nl0 + 1)) });
            if al_truthy(is_cl_header_at(hdrs, i, end, "transfer-encoding:", 0)) {
                -1
            } else if al_truthy(is_cl_header_at(hdrs, i, end, "content-length:", 0)) {
                if (!(found == -2)) {
                    -1
                } else {
                    let v = parse_cl_digits(hdrs, al_wrap((i + 15)), end, 0, 0);
                    if (v < 0) {
                        -1
                    } else {
                        parse_http_content_length(hdrs, next_i, end, v)
                    }
                }
            } else {
                parse_http_content_length(hdrs, next_i, end, found)
            }
        }
    }

    /// Read HTTPS response records until authenticated close_notify ('eof), rejecting truncated/error reads.
    // local
    // !caps: !io
    fn acr_https_read_loop(conn: HashMap<Val, Val>, timeout_ms: i64, acc: String, max_len: i64) -> Val {
        if (acc.len() >= max_len) {
            None
        } else {
            let rd = acr_tls_read(conn, timeout_ms);
            if rd.is_none() {
                None
            } else if al_eq(tail(rd), sym("eof")) {
                cons(head(rd), acc)
            } else {
                let conn2 = head(rd);
                let data = tail(rd);
                let acc2 = concat(acc, data);
                let bs = find_http_body_start(acc2, 0);
                if (bs >= 0) {
                    let cl = parse_http_content_length(acc2, 0, bs, -2);
                    if (cl == -1) {
                        None
                    } else if ((cl >= 0) && (al_wrap((acc2.len() - bs)) >= cl)) {
                        cons(conn2, acc2)
                    } else {
                        acr_https_read_loop(conn2, timeout_ms, acc2, max_len)
                    }
                } else {
                    acr_https_read_loop(conn2, timeout_ms, acc2, max_len)
                }
            }
        }
    }

    /// Internal HTTPS request implementation with optional Ed25519 pubkey pinning.
    // local
    // !caps: (!io !fs-ro)
    fn acr_https_request_impl(host: String, port: i64, method: String, path: String, body: String, pin_pub: String, timeout_ms: i64) -> Val {
        let conn = if (pin_pub.len() > 0) {
            acr_tls_connect_pinned(host, port, pin_pub, timeout_ms)
        } else {
            acr_tls_connect(host, port, timeout_ms)
        };
        if conn.is_none() {
            None
        } else {
            let req = concat(method, " ", path, " HTTP/1.1\r\n", "Host: ", host, "\r\n", "Content-Length: ", number_to_string(body.len()), "\r\n", "Connection: close\r\n\r\n", body);
            let conn2 = acr_tls_write(conn, req);
            if conn2.is_none() {
                None
            } else {
                let rd_result = acr_https_read_loop(conn2, timeout_ms, "", 4194304);
                if rd_result.is_none() {
                    let _ = acr_tcp_close(conn2.get(sym("fd")));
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
    pub fn acr_https_request(host: String, port: i64, method: String, path: String, body: String, timeout_ms: i64) -> Val {
        acr_https_request_impl(host, port, method, path, body, "", timeout_ms)
    }

    /// Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
    // !caps: (!io !fs-ro)
    pub fn acr_https_request_pinned(host: String, port: i64, method: String, path: String, body: String, expected_pub: String, timeout_ms: i64) -> Val {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            acr_https_request_impl(host, port, method, path, body, expected_pub, timeout_ms)
        }
    }

}

