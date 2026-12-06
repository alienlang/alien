// Go stdlib archive/HTTP/DER baselines. DNS covers the types in the wire fixture.
package main

import (
	"archive/tar"
	"archive/zip"
	"bufio"
	"bytes"
	"compress/flate"
	"encoding/asn1"
	"encoding/binary"
	"encoding/pem"
	"fmt"
	"io"
	"net/http"
	"os"
)

func check(err error) {
	if err != nil {
		panic(err)
	}
}
func require(ok bool) {
	if !ok {
		panic("invalid benchmark input")
	}
}
func framed(dst *bytes.Buffer, value []byte) {
	var b [4]byte
	binary.LittleEndian.PutUint32(b[:], uint32(len(value)))
	dst.Write(b[:])
	dst.Write(value)
}
func take(raw []byte) ([]byte, []byte) {
	n := int(binary.LittleEndian.Uint32(raw))
	return raw[4 : 4+n], raw[4+n:]
}
func wireName(raw []byte, p int) ([]byte, int) {
	var out []byte
	tail := -1
	for {
		n := int(raw[p])
		if n >= 192 {
			target := int(binary.BigEndian.Uint16(raw[p:])) & 16383
			require(target < p)
			if tail < 0 {
				tail = p + 2
			}
			p = target
		} else {
			require(n <= 63 && len(out)+1+n <= 255)
			out = append(out, raw[p:p+1+n]...)
			p += 1 + n
			if n == 0 {
				if tail < 0 {
					tail = p
				}
				return out, tail
			}
		}
	}
}
func dns(raw []byte) []byte {
	be := binary.BigEndian
	q := int(be.Uint16(raw[4:]))
	count := q + int(be.Uint16(raw[6:])) + int(be.Uint16(raw[8:])) + int(be.Uint16(raw[10:]))
	out := append(make([]byte, 0, len(raw)*2), raw[:12]...)
	p := 12
	for i := 0; i < count; i++ {
		name, next := wireName(raw, p)
		out = append(out, name...)
		p = next
		if i < q {
			out = append(out, raw[p:p+4]...)
			p += 4
			continue
		}
		kind, n := be.Uint16(raw[p:]), int(be.Uint16(raw[p+8:]))
		out = append(out, raw[p:p+8]...)
		p += 10
		end := p + n
		payload := raw[p:end]
		if kind == 5 || kind == 6 || kind == 15 || kind == 33 {
			fixed := 0
			if kind == 15 {
				fixed = 2
			} else if kind == 33 {
				fixed = 6
			}
			domain, off := wireName(raw, p+fixed)
			payload = append(append([]byte(nil), raw[p:p+fixed]...), domain...)
			if kind == 6 {
				rname, after := wireName(raw, off)
				off = after + 20
				payload = append(append(payload, rname...), raw[after:off]...)
			}
			require(off == end)
		}
		out = be.AppendUint16(out, uint16(len(payload)))
		out = append(out, payload...)
		p = end
	}
	require(p == len(raw))
	return out
}
func der(raw []byte) ([]byte, []byte) {
	var v asn1.RawValue
	rest, err := asn1.Unmarshal(raw, &v)
	check(err)
	v.FullBytes = nil // Force emission from decoded fields, not the original encoded value.
	if v.IsCompound {
		var children bytes.Buffer
		for child := v.Bytes; len(child) > 0; {
			wire, next := der(child)
			children.Write(wire)
			child = next
		}
		v.Bytes = children.Bytes()
	}
	out, err := asn1.Marshal(v)
	check(err)
	return out, rest
}
func certs(raw []byte) []byte {
	var dst bytes.Buffer
	for len(raw) > 0 {
		v, next := pem.Decode(raw)
		require(v != nil && v.Type == "CERTIFICATE")
		out, rest := der(v.Bytes)
		require(len(rest) == 0)
		check(pem.Encode(&dst, &pem.Block{Type: v.Type, Bytes: out}))
		raw = next
	}
	return dst.Bytes()
}
func headers(out *bytes.Buffer, h http.Header, order ...string) {
	for _, k := range order {
		for _, v := range h.Values(k) {
			fmt.Fprintf(out, "%s: %s\r\n", k, v)
		}
	}
}
func http1(raw []byte) []byte {
	reader := bufio.NewReader(bytes.NewReader(raw))
	var out bytes.Buffer
	if bytes.HasPrefix(raw, []byte("HTTP/")) {
		v, err := http.ReadResponse(reader, nil)
		check(err)
		body, err := io.ReadAll(v.Body)
		check(err)
		check(v.Body.Close())
		fmt.Fprintf(&out, "%s %s\r\n", v.Proto, v.Status)
		headers(&out, v.Header, "Connection", "Content-Type")
		for _, coding := range v.TransferEncoding {
			fmt.Fprintf(&out, "Transfer-Encoding: %s\r\n", coding)
		}
		headers(&out, v.Header, "X-Trace")
		fmt.Fprintf(&out, "\r\n%x\r\n", len(body))
		out.Write(body)
		out.WriteString("\r\n0\r\n\r\n")
	} else {
		v, err := http.ReadRequest(reader)
		check(err)
		check(v.Body.Close())
		fmt.Fprintf(&out, "%s %s %s\r\nHost: %s\r\n", v.Method, v.RequestURI, v.Proto, v.Host)
		headers(&out, v.Header, "Connection", "User-Agent", "Accept", "Cookie", "X-Trace")
		out.WriteString("\r\n")
	}
	return out.Bytes()
}
func tarRound(raw []byte) []byte {
	var packed, out bytes.Buffer
	writer := tar.NewWriter(&packed)
	for len(raw) > 0 {
		name, rest := take(raw)
		data, rest := take(rest)
		raw = rest
		check(writer.WriteHeader(&tar.Header{Name: string(name), Mode: 0644, Size: int64(len(data)), Typeflag: tar.TypeReg, Format: tar.FormatPAX}))
		_, err := writer.Write(data)
		check(err)
	}
	check(writer.Close())
	reader := tar.NewReader(&packed)
	for {
		h, err := reader.Next()
		if err == io.EOF {
			break
		}
		check(err)
		b, err := io.ReadAll(reader)
		check(err)
		framed(&out, []byte(h.Name))
		framed(&out, b)
	}
	return out.Bytes()
}
func zipRound(raw []byte, method uint16) []byte {
	var packed, out bytes.Buffer
	writer := zip.NewWriter(&packed)
	writer.RegisterCompressor(zip.Deflate, func(w io.Writer) (io.WriteCloser, error) { return flate.NewWriter(w, flate.DefaultCompression) })
	for len(raw) > 0 {
		name, rest := take(raw)
		data, rest := take(rest)
		raw = rest
		entry, err := writer.CreateHeader(&zip.FileHeader{Name: string(name), Method: method})
		check(err)
		_, err = entry.Write(data)
		check(err)
	}
	check(writer.Close())
	reader, err := zip.NewReader(bytes.NewReader(packed.Bytes()), int64(packed.Len()))
	check(err)
	for _, file := range reader.File {
		r, err := file.Open()
		check(err)
		b, err := io.ReadAll(r)
		check(err)
		check(r.Close())
		framed(&out, []byte(file.Name))
		framed(&out, b)
	}
	return out.Bytes()
}
func run(mode string, raw []byte) []byte {
	var op func([]byte) []byte
	switch mode {
	case "dns":
		op = dns
	case "asn1":
		op = certs
	case "http1":
		op = http1
	case "tar":
		return tarRound(raw)
	case "zip-store":
		return zipRound(raw, zip.Store)
	case "zip-deflate":
		return zipRound(raw, zip.Deflate)
	default:
		panic("unknown workload")
	}
	var out bytes.Buffer
	out.Grow(len(raw))
	for len(raw) > 0 {
		item, next := take(raw)
		framed(&out, op(item))
		raw = next
	}
	return out.Bytes()
}
func main() {
	raw, err := os.ReadFile(os.Args[2])
	check(err)
	out := run(os.Args[1], raw)
	if len(os.Args) > 3 {
		check(os.WriteFile(os.Args[3], out, 0600))
	}
	fmt.Println(len(out), out[len(out)/2])
}
