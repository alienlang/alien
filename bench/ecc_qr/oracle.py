"""Regenerate the exact-format test pins using reedsolo, qrcodegen, and python-qrcode."""
from hashlib import sha256

from qrcode import QRCode, constants as C, util
from qrcodegen import QrCode as Q, QrSegment as S
import reedsolo


def step(state):
    return state * 48271 % 2147483647


def reed_solomon():
    transcript = sha256()
    for i, (n, k) in enumerate(((255, 223), (255, 239), (32, 16), (15, 9))):
        codec = reedsolo.RSCodec(n-k, prim=(0x11D, 0x187)[i % 2], fcr=i*21)
        group = sha256()
        seed = 17497 + i*109
        for _ in range(500):
            seed = step(step(seed))
            state = seed
            m = bytearray()
            for _ in range(k):
                m.append(state & 255)
                state = step(state)
            group.update(codec.encode(m))
        transcript.update(group.digest())
    print('RS:', transcript.hexdigest())


def module_bytes(symbol):
    n = symbol.get_size()
    return bytes(symbol.get_module(x, y) for y in range(n) for x in range(n))


def matrixes():
    auto, fixed = sha256(), sha256()
    levels = (Q.Ecc.LOW, Q.Ecc.MEDIUM, Q.Ecc.QUARTILE, Q.Ecc.HIGH)
    pyl = (C.ERROR_CORRECT_L, C.ERROR_CORRECT_M, C.ERROR_CORRECT_Q, C.ERROR_CORRECT_H)
    for v in range(1, 41):
        for e, level in enumerate(levels):
            i = (v-1)*4+e
            if i % 3 == 0:
                txt = str(100000000+i)
                payload, seg, mode = txt.encode(), S.make_numeric(txt), util.MODE_NUMBER
            elif i % 3 == 1:
                txt = f'QR/{i}:+'
                payload, seg, mode = txt.encode(), S.make_alphanumeric(txt), util.MODE_ALPHA_NUM
            else:
                payload = f'qr/{i}'.encode() + bytes((0, 128, 255))
                seg, mode = S.make_bytes(payload), util.MODE_8BIT_BYTE
            default = Q.encode_segments([seg], level, v, v, -1, False)
            auto.update(bytes((v, e, default.get_mask())) + sha256(module_bytes(default)).digest())
            forced_mask = (v+e) % 8
            forced = module_bytes(Q.encode_segments([seg], level, v, v, forced_mask, False))
            independent = QRCode(version=v, error_correction=pyl[e], border=0, mask_pattern=forced_mask)
            independent.add_data(util.QRData(payload, mode=mode))
            independent.make(fit=False)
            assert forced == bytes(b for row in independent.modules for b in row), (v, e)
            fixed.update(bytes((v, e, forced_mask)) + sha256(forced).digest())
    print('QR auto and forced:', auto.hexdigest(), fixed.hexdigest())
    cases = ((S.make_alphanumeric('HELLO WORLD'), Q.Ecc.QUARTILE, 0),
             (S.make_numeric('01234567'), Q.Ecc.MEDIUM, 2))
    for segment, level, mask in cases:
        print('QR example:', sha256(module_bytes(Q.encode_segments([segment], level, 1, 1, mask, False))).hexdigest())
    segments = [S.make_numeric('007'), S.make_eci(26), S.make_bytes(b'\x00\xff'),
                S.make_eci(999999), S.make_eci(900), S.make_alphanumeric('AB:')]
    flat = module_bytes(Q.encode_segments(segments, Q.Ecc.QUARTILE, 2, 2, 3, False))
    print('QR ECI matrix:')
    for i in range(0, len(flat), 25):
        print(''.join(map(str, flat[i:i+25])))


if __name__ == '__main__':
    reed_solomon()
    matrixes()
