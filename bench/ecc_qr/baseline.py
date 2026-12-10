"""Pure Python baselines: reedsolo 1.7.0 and qrcode 8.2, with a byte-mode matrix adapter."""
from pathlib import Path
import sys
from time import perf_counter_ns

from qrcode import QRCode, constants as ec, util, base
import reedsolo as rs


LEVELS = (ec.ERROR_CORRECT_L, ec.ERROR_CORRECT_M, ec.ERROR_CORRECT_Q, ec.ERROR_CORRECT_H)


def rs_encode(data, blocks):
    gen = rs.rs_generator_poly(32)
    return b"".join(rs.rs_encode_msg(data[i*223:(i+1)*223], 32, gen=gen) for i in range(blocks))


def rs_decode(data, blocks):
    return b"".join(rs.rs_correct_msg(data[i*255:(i+1)*255], 32)[0] for i in range(blocks))


def qr_encode(data):
    out = bytearray()
    for i in range(200):
        v, e, mask = i % 40 + 1, LEVELS[(i + i//40) % 4], (3*i + i//40) % 8
        qr = QRCode(version=v, error_correction=e, border=0, mask_pattern=mask)
        qr.add_data(util.QRData(data[i*7:(i+1)*7], mode=util.MODE_8BIT_BYTE))
        qr.make(fit=False)
        for row in qr.modules:
            out.extend(row)
    return out


def read_format(matrix, n):
    # The benchmark supplies canonical orientation and undamaged format information.
    bits = sum(matrix[(i if i < 6 else i+1 if i < 8 else n-15+i) * n + 8] << i for i in range(15))
    return next((level, mask) for level in LEVELS for mask in range(8)
                if bits == util.BCH_type_info((level << 3) | mask))


def reserved(qr, n, v, mask):
    qr.modules_count = n
    qr.modules = [[None] * n for _ in range(n)]
    for y, x in ((0, 0), (0, n-7), (n-7, 0)):
        qr.setup_position_probe_pattern(y, x)
    qr.setup_position_adjust_pattern()
    qr.setup_timing_pattern()
    qr.setup_type_info(True, mask)
    if v >= 7:
        qr.setup_type_number(True)
    return qr.modules


def codewords(matrix, template, n, mask):
    out = bytearray()
    pred = util.mask_func(mask)
    acc, count, up = 0, 0, True
    for right in range(n-1, 0, -2):
        if right <= 6:
            right -= 1
        for y in (range(n-1, -1, -1) if up else range(n)):
            for x in (right, right-1):
                if template[y][x] is None:
                    acc = (acc << 1) | (matrix[y*n+x] ^ pred(y, x))
                    count += 1
                    if count == 8:
                        out.append(acc)
                        acc, count = 0, 0
        up = not up
    return out


def deinterleave(wire, specs):
    parts = [bytearray(x.total_count) for x in specs]
    p = 0
    for parity in (False, True):
        lengths = [x.total_count - x.data_count if parity else x.data_count for x in specs]
        for j in range(max(lengths)):
            for b, count in enumerate(lengths):
                if j < count:
                    parts[b][j + (specs[b].data_count if parity else 0)] = wire[p]
                    p += 1
    if p != len(wire):
        raise ValueError("interleave length")
    return b"".join(rs.rs_correct_msg(w, s.total_count - s.data_count)[0] for w, s in zip(parts, specs))


def byte_segment(data, v):
    width = 8 if v < 10 else 16
    p = 4 + width
    if data[0] >> 4 != 4:
        raise ValueError("expected benchmark byte segment")
    count = (int.from_bytes(data[:p//8+1], 'big') >> 4) & ((1 << width)-1)
    if count != 7:
        raise ValueError("unexpected payload length")
    return bytes(((data[j] << 4) | (data[j+1] >> 4)) & 255 for j in range(p//8, p//8+count))


def qr_decode(data):
    out = bytearray()
    p = 0
    for i in range(200):
        v = i % 40 + 1
        n = 17 + 4*v
        matrix = data[p:p+n*n]
        p += n*n
        e, mask = read_format(matrix, n)
        qr = QRCode(version=v, error_correction=e, border=0, mask_pattern=mask)
        wire = codewords(matrix, reserved(qr, n, v, mask), n, mask)
        out.extend(byte_segment(deinterleave(wire, base.rs_blocks(v, e)), v))
    return out


def main():
    root, prefix, blocks = Path(sys.argv[1]), sys.argv[2], int(sys.argv[3])
    m, w, p, q = [(root / name).read_bytes() for name in ('rs.msg', 'rs.noisy', 'qr.msg', 'qr.clean')]
    rs.init_tables(0x11D)
    t0 = perf_counter_ns()
    rse = rs_encode(m, blocks)
    t1 = perf_counter_ns()
    rsd = rs_decode(w, blocks)
    t2 = perf_counter_ns()
    qre = qr_encode(p)
    t3 = perf_counter_ns()
    qrd = qr_decode(q)
    t4 = perf_counter_ns()
    for name, data in (('rs.enc', rse), ('rs.dec', rsd), ('qr.enc', qre), ('qr.dec', qrd)):
        Path(f'{prefix}.{name}').write_bytes(data)
    print(t1-t0, t2-t1, t3-t2, t4-t3)


if __name__ == '__main__':
    main()
