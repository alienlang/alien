"""CPython stdlib archive/HTTP baselines and DNS/DER framing for the fixture profile."""
import base64
import http.client
import http.server
import io
import struct
import sys
import tarfile
import zipfile


def frame(data):
    return struct.pack('<I', len(data)) + data


def frames(data):
    pos = 0
    while pos < len(data):
        n, = struct.unpack_from('<I', data, pos)
        pos += 4
        if n > len(data) - pos:
            raise ValueError('truncated frame')
        yield data[pos:pos+n]
        pos += n


def name(data, pos):
    out = bytearray()
    tail = None
    previous = len(data)
    while True:
        n = data[pos]
        if n >= 192:
            if tail is None:
                tail = pos + 2
            off = ((n & 63) << 8) | data[pos+1]
            if off >= previous or off >= pos:
                raise ValueError('bad DNS pointer')
            previous = pos = off
        else:
            if n > 63 or pos + 1 + n > len(data):
                raise ValueError('bad DNS label')
            out.extend(data[pos:pos+1+n])
            pos += 1 + n
            if n == 0:
                return bytes(out), (pos if tail is None else tail)


def dns(data):
    _, _, q, a, ns, ar = struct.unpack_from('!6H', data)
    out = bytearray(data[:12])
    pos = 12
    for i in range(q + a + ns + ar):
        owner, pos = name(data, pos)
        out.extend(owner)
        if i < q:
            out.extend(data[pos:pos+4])
            pos += 4
            continue
        kind, cls, ttl, n = struct.unpack_from('!HHIH', data, pos)
        pos += 10
        end = pos + n
        if end > len(data):
            raise ValueError('truncated RDATA')
        if kind in (5, 6, 15, 33):
            fixed = {15: 2, 33: 6}.get(kind, 0)
            payload, off = name(data, pos + fixed)
            payload = data[pos:pos+fixed] + payload
            if kind == 6:
                rname, off = name(data, off)
                payload += rname + data[off:off+20]
                off += 20
            if off != end:
                raise ValueError('bad typed RDATA')
        else:
            payload = data[pos:end]
        out.extend(struct.pack('!HHIH', kind, cls, ttl, len(payload)))
        out.extend(payload)
        pos = end
    if pos != len(data):
        raise ValueError('trailing DNS bytes')
    return out


def der_one(raw, pos, end):
    start = pos
    ident = raw[pos]
    pos += 1
    if ident & 31 == 31:
        while pos < end and raw[pos] & 128:
            pos += 1
        pos += 1
    head = raw[start:pos]
    n = raw[pos]
    pos += 1
    if n >= 128:
        width = n & 127
        if not 1 <= width <= 4 or pos + width > end:
            raise ValueError('bad DER length')
        n = int.from_bytes(raw[pos:pos+width], 'big')
        pos += width
    stop = pos + n
    if stop > end:
        raise ValueError('truncated DER')
    if ident & 32:
        children = []
        while pos < stop:
            obj, pos = der_one(raw, pos, stop)
            children.append(obj)
        body = b''.join(children)
    else:
        body = raw[pos:stop]
    if len(body) < 128:
        length = bytes([len(body)])
    else:
        width = (len(body).bit_length() + 7) // 8
        length = bytes([128 | width]) + len(body).to_bytes(width, 'big')
    return head + length + body, stop


def asn1(data):
    begin, end = b'-----BEGIN CERTIFICATE-----\n', b'-----END CERTIFICATE-----\n'
    out = bytearray()
    while data:
        if not data.startswith(begin):
            raise ValueError('invalid PEM header')
        body, data = data[len(begin):].split(end, 1)
        der = base64.b64decode(b''.join(body.splitlines()), validate=True)
        wire, end_pos = der_one(der, 0, len(der))
        if end_pos != len(der):
            raise ValueError('trailing DER')
        encoded = base64.b64encode(wire)
        out.extend(begin)
        out.extend(b''.join(encoded[i:i+64]+b'\n' for i in range(0, len(encoded), 64)))
        out.extend(end)
    return out


class RequestParser(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def send_error(self, code, message=None, explain=None):
        raise ValueError((code, message, explain))


class SocketReader:
    def __init__(self, data):
        self.data = data

    def makefile(self, mode):
        return io.BytesIO(self.data)


def http1(data):
    if data.startswith(b'HTTP/'):
        with http.client.HTTPResponse(SocketReader(data)) as response:
            response.begin()
            start = f'HTTP/1.1 {response.status} {response.reason}'
            headers = response.getheaders()
            body = response.read()
        tail = f'{len(body):x}\r\n'.encode() + body + b'\r\n0\r\n\r\n'
    else:
        request = RequestParser.__new__(RequestParser)
        request.rfile = io.BytesIO(data)
        request.raw_requestline = request.rfile.readline()
        if not request.parse_request():
            raise ValueError('bad request')
        start = f'{request.command} {request.path} {request.request_version}'
        headers = request.headers.raw_items()
        tail = b''
    fields = ''.join(f'{k}: {v.strip()}\r\n' for k, v in headers)
    return (start + '\r\n' + fields + '\r\n').encode('ascii') + tail


def archive(kind, data):
    items = iter(frames(data))
    mem = io.BytesIO()
    out = bytearray()
    if kind == 'tar':
        with tarfile.open(fileobj=mem, mode='w', format=tarfile.PAX_FORMAT) as a:
            for path, body in zip(items, items):
                entry = tarfile.TarInfo(path.decode('ascii'))
                entry.size = len(body)
                a.addfile(entry, io.BytesIO(body))
        mem.seek(0)
        with tarfile.open(fileobj=mem, mode='r:') as a:
            for entry in a:
                with a.extractfile(entry) as member:
                    out.extend(frame(entry.name.encode('ascii')))
                    out.extend(frame(member.read()))
    else:
        method = zipfile.ZIP_DEFLATED if kind == 'zip-deflate' else zipfile.ZIP_STORED
        with zipfile.ZipFile(mem, 'w', compression=method, compresslevel=6) as a:
            for path, body in zip(items, items):
                a.writestr(path.decode('ascii'), body)
        mem.seek(0)
        with zipfile.ZipFile(mem) as a:
            for entry in a.infolist():
                out.extend(frame(entry.filename.encode('ascii')))
                out.extend(frame(a.read(entry)))
    return out


def main():
    kind, path, *target = sys.argv[1:]
    with open(path, 'rb') as src:
        raw = src.read()
    handlers = {'dns': dns, 'asn1': asn1, 'http1': http1}
    out = (b''.join(frame(handlers[kind](b)) for b in frames(raw))
           if kind in handlers else archive(kind, raw))
    if target:
        with open(target[0], 'wb') as dst:
            dst.write(out)
    print(len(out), out[len(out)//2])


if __name__ == '__main__':
    main()
