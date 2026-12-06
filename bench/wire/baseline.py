"""Stdlib-only Python comparison codecs for the wire benchmark schema/subset."""
import struct
import sys
from pathlib import Path


class Reader:
    def __init__(self, data):
        self.data = data
        self.pos = 0

    def take(self, n):
        end = self.pos + n
        if end > len(self.data):
            raise ValueError('truncated input')
        start, self.pos = self.pos, end
        return self.data[start:end]

    def byte(self):
        b = self.data[self.pos]
        self.pos += 1
        return b

    def word(self, n, order='big'):
        return int.from_bytes(self.take(n), order)

    def varint(self):
        v = 0
        for shift in range(0, 70, 7):
            b = self.byte()
            v |= (b & 127) << shift
            if b < 128 and v < 1 << 64:
                return v
        raise ValueError('bad varint')

    def text(self, n):
        s = self.take(n)
        s.decode('utf-8')
        return s


def varint(out, v):
    while v >= 128:
        out.append((v & 127) | 128)
        v >>= 7
    out.append(v)


def pb_decode(r, end, schema):
    fields = []
    while r.pos < end:
        tag = r.varint()
        wire = tag & 7
        if wire == 0:
            v = r.varint()
            if schema == 1 and tag == 16:
                v = (v >> 1) ^ -(v & 1)
        elif wire in (1, 5):
            v = r.word(8 if wire == 1 else 4, 'little')
        elif wire == 2:
            n = r.varint()
            stop = r.pos + n
            if (schema, tag) in ((0, 10), (1, 74)):
                v = pb_decode(r, stop, schema + 1)
            elif schema == 1 and tag == 50:
                v = []
                while r.pos < stop:
                    v.append(r.varint())
                if r.pos != stop:
                    raise ValueError('packed varint crosses field boundary')
            elif (schema, tag) in ((1, 58), (2, 10)):
                v = r.text(n)
            else:
                v = r.take(n)
        else:
            raise ValueError('unsupported wire type')
        fields.append((tag, v))
    if r.pos != end:
        raise ValueError('field crosses message boundary')
    return fields


def pb_encode(out, fields, schema):
    for tag, v in fields:
        varint(out, tag)
        wire = tag & 7
        if wire == 0:
            varint(out, (v << 1) ^ (v >> 63) if schema == 1 and tag == 16 else v)
        elif wire in (1, 5):
            out.extend(v.to_bytes(8 if wire == 1 else 4, 'little'))
        else:
            if (schema, tag) in ((0, 10), (1, 74)):
                body = bytearray()
                pb_encode(body, v, schema + 1)
            elif schema == 1 and tag == 50:
                body = bytearray()
                for x in v:
                    varint(body, x)
            else:
                body = v
            varint(out, len(body))
            out.extend(body)


# Internal kind IDs follow CBOR major types; scalars >=7 are separate types.
U, N, B, S, A, M, T, FALSE, TRUE, NIL, F = range(11)


def children(r, n, map_, cbor):
    read = cbor_decode if cbor else mp_decode
    items = []
    prior = None
    while (r.data[r.pos] != 255 if n < 0 else len(items) < n):
        v = read(r)
        if map_:
            if v[0] != S:
                raise ValueError('expected a text key')
            order = (len(v[1]), v[1]) if cbor else v[1]
            if prior is not None and prior >= order:
                raise ValueError('expected ordered unique keys')
            prior = order
            v = (v, read(r))
        items.append(v)
    if n < 0:
        r.pos += 1
    return items


def mp_decode(r):
    t = r.byte()
    if t < 128:
        return U, t
    if t >= 224:
        return N, 255 - t
    if t < 160:
        return (A if t >= 144 else M), children(r, t & 15, t < 144, False)
    if t < 192:
        return S, r.text(t & 31)
    if t == 192:
        return NIL, None
    if t in (194, 195):
        return FALSE + (t - 194), None
    if 196 <= t <= 198:
        return B, r.take(r.word(1 << (t - 196)))
    if t == 203:
        return F, r.word(8)
    if 204 <= t <= 207:
        return U, r.word(1 << (t - 204))
    if 208 <= t <= 211:
        w = 1 << (t - 208)
        x = int.from_bytes(r.take(w), 'big', signed=True)
        return (U, x) if x >= 0 else (N, -1 - x)
    if 217 <= t <= 219:
        return S, r.text(r.word(1 << (t - 217)))
    if 220 <= t <= 223:
        return (A if t < 222 else M), children(r, r.word(2 << (t & 1)), t >= 222, False)
    raise ValueError('unsupported MessagePack tag')


def cbor_decode(r):
    t = r.byte()
    kind, ai = t >> 5, t & 31
    if t in (244, 245, 246):
        return FALSE + (t - 244), None
    if t == 251:
        return F, r.word(8)
    if ai == 31 and kind in (A, M):
        return kind, children(r, -1, kind == M, True)
    if ai >= 28 or kind > T:
        raise ValueError('unsupported CBOR head')
    n = ai if ai < 24 else r.word(1 << (ai - 24))
    if kind <= N:
        return kind, n
    if kind in (A, M):
        return kind, children(r, n, kind == M, True)
    if kind == T:
        return T, (n, cbor_decode(r))
    return kind, r.text(n) if kind == S else r.take(n)


def cbor_head(out, kind, n):
    b = kind << 5
    if n < 24:
        out.append(b | n)
    else:
        w = 1 if n < 256 else 2 if n < 65536 else 4 if n < 1 << 32 else 8
        out.append(b | (23 + w.bit_length()))
        out.extend(n.to_bytes(w, 'big'))


def mp_head(out, kind, n):
    if kind == U and n < 128:
        out.append(n)
        return
    if kind == N and n < 32:
        out.append(255 - n)
        return
    if kind == S and n < 32:
        out.append(160 + n)
        return
    if kind in (A, M) and n < 16:
        out.append((144 if kind == A else 128) + n)
        return
    w = 1 if n < 256 else 2 if n < 65536 else 4 if n < 1 << 32 else 8
    if kind == N:
        w = 1 if n < 128 else 2 if n < 32768 else 4 if n < 1 << 31 else 8
        n = (1 << (8 * w)) - 1 - n
    if kind in (A, M):
        w = max(2, w)
        tag = (220 if kind == A else 222) + (w == 4)
    else:
        tag = (204, 208, 196, 217)[kind] + w.bit_length() - 1
    out.append(tag)
    out.extend(n.to_bytes(w, 'big'))


def encode(out, node, cbor):
    kind, val = node
    head = cbor_head if cbor else mp_head
    if kind <= N:
        head(out, kind, val)
    elif kind <= S:
        head(out, kind, len(val))
        out.extend(val)
    elif kind == A:
        head(out, kind, len(val))
        for item in val:
            encode(out, item, cbor)
    elif kind == M:
        head(out, kind, len(val))
        for k, v in val:
            encode(out, k, cbor)
            encode(out, v, cbor)
    elif kind == T:
        head(out, kind, val[0])
        encode(out, val[1], cbor)
    elif kind == F:
        out.append(251 if cbor else 203)
        out.extend(struct.pack('>Q', val))
    else:
        out.append((244, 245, 246)[kind - FALSE] if cbor else (194, 195, 192)[kind - FALSE])


def main(codec, source, *verify):
    r = Reader(Path(source).read_bytes())
    out = bytearray()
    if codec == 'protobuf':
        pb_encode(out, pb_decode(r, len(r.data), 0), 0)
    elif codec == 'msgpack':
        encode(out, mp_decode(r), False)
    elif codec in ('cbor', 'cbor-det'):
        encode(out, cbor_decode(r), True)
    else:
        raise ValueError('unknown workload')
    if r.pos != len(r.data):
        raise ValueError('trailing data')
    if verify:
        Path(verify[0]).write_bytes(out)
    else:
        digest = 0
        for i in range(64):
            digest = (digest * 33 + out[i * (len(out) - 1) // 63]) & 0x7fffffff
        print(len(out), digest)


if __name__ == '__main__':
    main(*sys.argv[1:])
