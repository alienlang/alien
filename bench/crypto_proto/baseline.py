#!/usr/bin/env python3
"""bench/crypto_proto/baseline.py -- Pure Python stdlib baseline (hashlib + hmac + pure math)
for Argon2id, Noise_XX_25519_ChaChaPoly_SHA256, and age v1 X25519.
Uses only Python stdlib (zero third-party pip packages)."""

import base64
import hashlib
import hmac
import struct
import sys
import time

P25519 = (1 << 255) - 19
M32 = 0xFFFFFFFF
M64 = 0xFFFFFFFFFFFFFFFF


def hmac256(k: bytes, d: bytes) -> bytes:
    return hmac.new(k, d, hashlib.sha256).digest()


def hkdf32(salt: bytes, ikm: bytes, info: bytes) -> bytes:
    prk = hmac256(salt if salt else b"\x00" * 32, ikm)
    return hmac256(prk, info + b"\x01")


def x25519(scalar: bytes, u_bytes: bytes) -> bytes:
    k_b = bytearray(scalar)
    k_b[0] &= 248
    k_b[31] &= 127
    k_b[31] |= 64
    k = int.from_bytes(k_b, "little")
    u_b = bytearray(u_bytes)
    u_b[31] &= 127
    x1 = int.from_bytes(u_b, "little") % P25519
    x2, z2, x3, z3 = 1, 0, x1, 1
    swap = 0
    for t in range(254, -1, -1):
        kt = (k >> t) & 1
        swap ^= kt
        if swap:
            x2, x3 = x3, x2
            z2, z3 = z3, z2
        swap = kt
        a = (x2 + z2) % P25519
        aa = (a * a) % P25519
        b = (x2 - z2) % P25519
        bb = (b * b) % P25519
        e = (aa - bb) % P25519
        c = (x3 + z3) % P25519
        d = (x3 - z3) % P25519
        da = (d * a) % P25519
        cb = (c * b) % P25519
        x3 = pow(da + cb, 2, P25519)
        z3 = (x1 * pow(da - cb, 2, P25519)) % P25519
        x2 = (aa * bb) % P25519
        z2 = (e * (aa + 121665 * e)) % P25519
    if swap:
        x2, x3 = x3, x2
        z2, z3 = z3, z2
    return ((x2 * pow(z2, P25519 - 2, P25519)) % P25519).to_bytes(32, "little")


def x25519_base(scalar: bytes) -> bytes:
    return x25519(scalar, b"\x09" + b"\x00" * 31)


def chacha_block(key: bytes, ctr: int, nonce: bytes) -> bytes:
    st = list(
        struct.unpack(
            "<4I8II3I",
            b"expand 32-byte k" + key + struct.pack("<I", ctr) + nonce,
        )
    )
    x = st[:]
    for _ in range(10):
        for a, b, c, d in (
            (0, 4, 8, 12), (1, 5, 9, 13), (2, 6, 10, 14), (3, 7, 11, 15),
            (0, 5, 10, 15), (1, 6, 11, 12), (2, 7, 8, 13), (3, 4, 9, 14),
        ):
            xa, xb, xc, xd = x[a], x[b], x[c], x[d]
            xa = (xa + xb) & M32; t = xd ^ xa; xd = ((t << 16) | (t >> 16)) & M32
            xc = (xc + xd) & M32; t = xb ^ xc; xb = ((t << 12) | (t >> 20)) & M32
            xa = (xa + xb) & M32; t = xd ^ xa; xd = ((t << 8) | (t >> 24)) & M32
            xc = (xc + xd) & M32; t = xb ^ xc; xb = ((t << 7) | (t >> 25)) & M32
            x[a], x[b], x[c], x[d] = xa, xb, xc, xd
    return struct.pack("<16I", *((x[i] + st[i]) & M32 for i in range(16)))


def chacha_xor(key: bytes, ctr: int, nonce: bytes, data: bytes) -> bytes:
    n = len(data)
    if n == 0:
        return b""
    ks = bytearray()
    for off in range(0, n, 64):
        ks.extend(chacha_block(key, ctr, nonce))
        ctr += 1
    di = int.from_bytes(data, "little")
    ki = int.from_bytes(ks[:n], "little")
    return (di ^ ki).to_bytes(n, "little")


def poly1305_mac(key: bytes, msg: bytes) -> bytes:
    r = int.from_bytes(key[:16], "little") & 0x0FFFFFFC0FFFFFFC0FFFFFFC0FFFFFFF
    s = int.from_bytes(key[16:32], "little")
    p = (1 << 130) - 5
    acc = 0
    for i in range(0, len(msg), 16):
        blk = msg[i : i + 16]
        acc = ((acc + int.from_bytes(blk + b"\x01", "little")) * r) % p
    return ((acc + s) & ((1 << 128) - 1)).to_bytes(16, "little")


def aead_tag(otk: bytes, ad: bytes, ct: bytes) -> bytes:
    pad1 = b"\x00" * ((-len(ad)) & 15)
    pad2 = b"\x00" * ((-len(ct)) & 15)
    return poly1305_mac(otk, ad + pad1 + ct + pad2 + struct.pack("<QQ", len(ad), len(ct)))


def aead_seal(key: bytes, nonce: bytes, ad: bytes, pt: bytes) -> bytes:
    otk = chacha_block(key, 0, nonce)[:32]
    ct = chacha_xor(key, 1, nonce, pt)
    return ct + aead_tag(otk, ad, ct)


def aead_open(key: bytes, nonce: bytes, ad: bytes, ct_tag: bytes) -> bytes:
    ct, tag = ct_tag[:-16], ct_tag[-16:]
    otk = chacha_block(key, 0, nonce)[:32]
    if not hmac.compare_digest(aead_tag(otk, ad, ct), tag):
        raise ValueError("aead fail")
    return chacha_xor(key, 1, nonce, ct)


def noise_hkdf2(ck: bytes, ikm: bytes):
    tk = hmac256(ck, ikm)
    o1 = hmac256(tk, b"\x01")
    o2 = hmac256(tk, o1 + b"\x02")
    return o1, o2


def noise_xx(is_pr, is_pu, rs_pr, rs_pu, ie_pr, re_pr):
    proto = b"Noise_XX_25519_ChaChaPoly_SHA256"
    def mk():
        st = [proto, proto, None, 0]
        def mh(d): st[0] = hashlib.sha256(st[0] + d).digest()
        def mkey(ikm): st[1], st[2] = noise_hkdf2(st[1], ikm); st[3] = 0
        def eh(pt):
            if st[2] is not None:
                ct = aead_seal(st[2], struct.pack("<IQ", 0, st[3]), st[0], pt)
                st[3] += 1
            else:
                ct = pt
            mh(ct)
            return ct
        def dh(ct):
            if st[2] is not None:
                pt = aead_open(st[2], struct.pack("<IQ", 0, st[3]), st[0], ct)
                st[3] += 1
            else:
                pt = ct
            mh(ct)
            return pt
        mh(b"bench")
        return st, mh, mkey, eh, dh
    Ist, Imh, Imk, Ieh, Idh = mk()
    Rst, Rmh, Rmk, Reh, Rdh = mk()
    ie_pu = x25519_base(ie_pr)
    Imh(ie_pu); m0 = Ieh(b"")
    Rmh(ie_pu); Rdh(m0)
    re_pu = x25519_base(re_pr)
    Rmh(re_pu); Rmk(x25519(re_pr, ie_pu))
    s1 = Reh(rs_pu); Rmk(x25519(rs_pr, ie_pu)); p1 = Reh(b"")
    Imh(re_pu); Imk(x25519(ie_pr, re_pu))
    rrs = Idh(s1); Imk(x25519(ie_pr, rrs)); Idh(p1)
    s2 = Ieh(is_pu); Imk(x25519(is_pr, re_pu)); p2 = Ieh(b"")
    ris = Rdh(s2); Rmk(x25519(re_pr, ris)); Rdh(p2)
    ik, _ = noise_hkdf2(Ist[1], b"")
    rk, _ = noise_hkdf2(Rst[1], b"")
    return [ik, 0], [rk, 0], Rst[0]


def b64np(b: bytes) -> str:
    return base64.b64encode(b).decode("ascii").rstrip("=")


def age_encrypt(rec_pub, pt, fk, eph_sec, pnonce):
    eph_pub = x25519_base(eph_sec)
    sh = x25519(eph_sec, rec_pub)
    wk = hkdf32(eph_pub + rec_pub, sh, b"age-encryption.org/v1/X25519")
    wrapped = aead_seal(wk, b"\x00" * 12, b"", fk)
    no_mac = f"age-encryption.org/v1\n-> X25519 {b64np(eph_pub)}\n{b64np(wrapped)}\n---".encode("ascii")
    mk = hkdf32(b"", fk, b"header")
    mac = hmac256(mk, no_mac)
    hdr = no_mac + b" " + b64np(mac).encode("ascii") + b"\n"
    pk = hkdf32(pnonce, fk, b"payload")
    out = bytearray(hdr)
    out.extend(pnonce)
    off, ctr = 0, 0
    while True:
        end = min(off + 65536, len(pt))
        fin = end == len(pt)
        nn = b"\x00\x00\x00" + struct.pack(">QB", ctr, 1 if fin else 0)
        out.extend(aead_seal(pk, nn, b"", pt[off:end]))
        if fin:
            break
        off = end
        ctr += 1
    return bytes(out)


def age_decrypt(id_sec, id_pub, ct):
    head = ct[:256].decode("latin1").split("\n")
    def dnp(s): return base64.b64decode(s + "=" * ((-len(s)) & 3))
    eph_pub = dnp(head[1][10:])
    wrapped = dnp(head[2])
    mac = dnp(head[3][4:])
    sh = x25519(id_sec, eph_pub)
    wk = hkdf32(eph_pub + id_pub, sh, b"age-encryption.org/v1/X25519")
    fk = aead_open(wk, b"\x00" * 12, b"", wrapped)
    no_mac_len = len(head[0]) + 1 + len(head[1]) + 1 + len(head[2]) + 1 + 3
    mk = hkdf32(b"", fk, b"header")
    if not hmac.compare_digest(mac, hmac256(mk, ct[:no_mac_len])):
        raise ValueError("mac fail")
    pos = len(head[0]) + 1 + len(head[1]) + 1 + len(head[2]) + 1 + len(head[3]) + 1
    pk = hkdf32(ct[pos : pos + 16], fk, b"payload")
    pos += 16
    out = bytearray()
    ctr = 0
    while pos < len(ct):
        rem = len(ct) - pos
        fin = rem <= 65552
        take = rem if fin else 65552
        nn = b"\x00\x00\x00" + struct.pack(">QB", ctr, 1 if fin else 0)
        out.extend(aead_open(pk, nn, b"", ct[pos : pos + take]))
        pos += take
        ctr += 1
    return bytes(out)


def argon2_hprime(inp: bytes, outlen: int) -> bytes:
    pref = struct.pack("<I", outlen) + inp
    if outlen <= 64:
        return hashlib.blake2b(pref, digest_size=outlen).digest()
    r = (outlen + 31) // 32 - 2
    v = hashlib.blake2b(pref, digest_size=64).digest()
    parts = [v[:32]]
    for _ in range(2, r + 1):
        v = hashlib.blake2b(v, digest_size=64).digest()
        parts.append(v[:32])
    parts.append(hashlib.blake2b(v, digest_size=outlen - 32 * r).digest())
    return b"".join(parts)


def argon2_g(x, y):
    r = [x[i] ^ y[i] for i in range(128)]
    z = r[:]
    def p_step(idxs):
        for a, b, c, d in (
            (0, 4, 8, 12), (1, 5, 9, 13), (2, 6, 10, 14), (3, 7, 11, 15),
            (0, 5, 10, 15), (1, 6, 11, 12), (2, 7, 8, 13), (3, 4, 9, 14),
        ):
            ia, ib, ic, id_ = idxs[a], idxs[b], idxs[c], idxs[d]
            va, vb, vc, vd = z[ia], z[ib], z[ic], z[id_]
            va = (va + vb + 2 * (va & M32) * (vb & M32)) & M64
            t = vd ^ va; vd = ((t >> 32) | (t << 32)) & M64
            vc = (vc + vd + 2 * (vc & M32) * (vd & M32)) & M64
            t = vb ^ vc; vb = ((t >> 24) | (t << 40)) & M64
            va = (va + vb + 2 * (va & M32) * (vb & M32)) & M64
            t = vd ^ va; vd = ((t >> 16) | (t << 48)) & M64
            vc = (vc + vd + 2 * (vc & M32) * (vd & M32)) & M64
            t = vb ^ vc; vb = ((t << 1) | (t >> 63)) & M64
            z[ia], z[ib], z[ic], z[id_] = va, vb, vc, vd
    for i in range(8):
        b = i * 16
        p_step([b + k for k in range(16)])
    for i in range(8):
        b = i * 2
        p_step([b + (k // 2) * 16 + (k & 1) for k in range(16)])
    return [z[i] ^ r[i] for i in range(128)]


def argon2id(pwd: bytes, salt: bytes, m_kib: int, passes: int, lanes: int) -> bytes:
    h0 = hashlib.blake2b(
        struct.pack("<6II", lanes, 32, m_kib, passes, 19, 2, len(pwd))
        + pwd + struct.pack("<I", len(salt)) + salt + struct.pack("<II", 0, 0),
        digest_size=64,
    ).digest()
    sl = m_kib // (4 * lanes)
    q = sl * 4
    mprime = q * lanes
    mem = [None] * mprime
    for l in range(lanes):
        for j in range(2):
            blk = argon2_hprime(h0 + struct.pack("<II", j, l), 1024)
            mem[l * q + j] = list(struct.unpack("<128Q", blk))
    zero = [0] * 128
    for p in range(passes):
        for s in range(4):
            indep = p == 0 and s < 2
            for l in range(lanes):
                start = 2 if (p == 0 and s == 0) else 0
                inp = [p, l, s, mprime, passes, 2, 0] + [0] * 121
                addr = None
                for idx in range(start, sl):
                    curr = s * sl + idx
                    prev = (q - 1) if curr == 0 else (curr - 1)
                    if indep:
                        if (idx & 127) == 0 or (p == 0 and s == 0 and idx == 2):
                            inp[6] += 1
                            addr = argon2_g(zero, argon2_g(zero, inp))
                        w = addr[idx & 127]
                    else:
                        w = mem[l * q + prev][0]
                    j1, j2 = w & M32, w >> 32
                    rl = l if (p == 0 and s == 0) else (j2 % lanes)
                    if p == 0:
                        W = (idx - 1) if s == 0 else ((s * sl + idx - 1) if rl == l else (s * sl - (1 if idx == 0 else 0)))
                    else:
                        W = (q - sl + idx - 1) if rl == l else (q - sl - (1 if idx == 0 else 0))
                    x = (j1 * j1) >> 32
                    yrel = (W * x) >> 32
                    rel = W - 1 - yrel
                    spos = 0 if (p == 0 or s == 3) else ((s + 1) * sl)
                    rc = (spos + rel) % q
                    nb = argon2_g(mem[l * q + prev], mem[rl * q + rc])
                    if p > 0:
                        old = mem[l * q + curr]
                        nb = [nb[k] ^ old[k] for k in range(128)]
                    mem[l * q + curr] = nb
    fin = mem[q - 1][:]
    for l in range(1, lanes):
        lb = mem[l * q + q - 1]
        for k in range(128):
            fin[k] ^= lb[k]
    return argon2_hprime(struct.pack("<128Q", *fin), 32)


def key32(seed: int) -> bytes:
    return bytes((i * 37 + seed) & 255 for i in range(32))


def make_payload_10m() -> bytes:
    pat = bytes((i * 131 + 17) & 255 for i in range(256))
    return pat * (10485760 // 256)


def main():
    act = sys.argv[1] if len(sys.argv) > 1 else "verify"
    pwd, salt = b"correct horse battery staple", b"0123456789abcdef"
    if act == "verify":
        a1 = argon2id(pwd, salt, 65536, 1, 1)
        a4 = argon2id(pwd, salt, 65536, 1, 4)
        is_pr, rs_pr, ie_pr, re_pr = key32(1), key32(2), key32(3), key32(4)
        is_pu, rs_pu = x25519_base(is_pr), x25519_base(rs_pr)
        for _ in range(2):
            isend, rrecv, h = noise_xx(is_pr, is_pu, rs_pr, rs_pu, ie_pr, re_pr)
        pt10 = make_payload_10m()
        chunk = pt10[:65512]
        for _ in range(160):
            lct = aead_seal(isend[0], struct.pack("<IQ", 0, isend[1]), b"", chunk); isend[1] += 1
            lpt = aead_open(rrecv[0], struct.pack("<IQ", 0, rrecv[1]), b"", lct); rrecv[1] += 1
        nth = hashlib.sha256(lct + lpt).hexdigest()
        ap, ae, afk, an = key32(10), key32(11), key32(12)[:16], key32(13)[:16]
        apu = x25519_base(ap)
        act_b = age_encrypt(apu, pt10, afk, ae, an)
        apt_b = age_decrypt(ap, apu, act_b)
        print(f"argon2_p1={a1.hex()}")
        print(f"argon2_p4={a4.hex()}")
        print(f"noise_hs={h.hex()}")
        print(f"noise_tr={nth}")
        print(f"age_enc={hashlib.sha256(act_b).hexdigest()}")
        print(f"age_dec={hashlib.sha256(apt_b).hexdigest()}")
    elif act == "argon2_p1" or act == "argon2_p4":
        # Measure 1024 KiB (1/64 of 64 MiB) and report scaled or exact? Wait: run 4096 KiB (1/16) or exact!
        # Let's check exact 64 MiB speed in pure Python first!
        p = 4 if act == "argon2_p4" else 1
        t0 = time.perf_counter()
        argon2id(pwd, salt, 65536, 1, p)
        print(f"{(time.perf_counter() - t0) * 1000.0:.3f}")
    elif act == "noise_hs":
        is_pr, rs_pr, ie_pr, re_pr = key32(1), key32(2), key32(3), key32(4)
        is_pu, rs_pu = x25519_base(is_pr), x25519_base(rs_pr)
        t0 = time.perf_counter()
        for _ in range(1000):
            noise_xx(is_pr, is_pu, rs_pr, rs_pu, ie_pr, re_pr)
        print(f"{(time.perf_counter() - t0) * 1000.0:.3f}")
    elif act == "noise_tr":
        is_pr, rs_pr, ie_pr, re_pr = key32(1), key32(2), key32(3), key32(4)
        isend, rrecv, _ = noise_xx(is_pr, x25519_base(is_pr), rs_pr, x25519_base(rs_pr), ie_pr, re_pr)
        chunk = make_payload_10m()[:65512]
        t0 = time.perf_counter()
        for _ in range(160):
            ct = aead_seal(isend[0], struct.pack("<IQ", 0, isend[1]), b"", chunk); isend[1] += 1
            aead_open(rrecv[0], struct.pack("<IQ", 0, rrecv[1]), b"", ct); rrecv[1] += 1
        print(f"{(time.perf_counter() - t0) * 1000.0:.3f}")
    elif act == "age_enc" or act == "age_dec":
        ap, ae, afk, an = key32(10), key32(11), key32(12)[:16], key32(13)[:16]
        apu = x25519_base(ap)
        pt10 = make_payload_10m()
        if act == "age_enc":
            t0 = time.perf_counter()
            age_encrypt(apu, pt10, afk, ae, an)
            print(f"{(time.perf_counter() - t0) * 1000.0:.3f}")
        else:
            ct = age_encrypt(apu, pt10, afk, ae, an)
            t0 = time.perf_counter()
            age_decrypt(ap, apu, ct)
            print(f"{(time.perf_counter() - t0) * 1000.0:.3f}")


if __name__ == "__main__":
    main()
