// Standalone Go comparison codecs. The tape owns metadata and borrows string bodies.
package main

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"os"
	"unicode/utf8"
)

type kind uint8

const (
	u kind = iota
	neg
	bin
	text
	array
	object
	tag
	no
	yes
	nilValue
	float64Bits
	pbMsg
	pbPacked
	pbVar
	pbZig
	pbFixed
)

type token struct {
	value         uint64
	n, off, field uint32
	k             kind
}
type input struct {
	data []byte
	p    int
	tape []token
}

func (r *input) take(n int) []byte {
	if n < 0 || n > len(r.data)-r.p {
		panic("truncated input")
	}
	s := r.data[r.p : r.p+n]
	r.p += n
	return s
}
func (r *input) word(w int, order binary.ByteOrder) uint64 {
	s := r.take(w)
	switch w {
	case 1:
		return uint64(s[0])
	case 2:
		return uint64(order.Uint16(s))
	case 4:
		return uint64(order.Uint32(s))
	case 8:
		return order.Uint64(s)
	default:
		panic("invalid word width")
	}
}
func (r *input) varint() uint64 {
	x, n := binary.Uvarint(r.data[r.p:])
	if n <= 0 {
		panic("invalid varint")
	}
	r.p += n
	return x
}
func varsize(x uint64) uint32 {
	n := uint32(1)
	for x >= 128 {
		n++
		x >>= 7
	}
	return n
}
func (r *input) add(t token) int { i := len(r.tape); r.tape = append(r.tape, t); return i }
func (r *input) str(k kind, n uint64, field uint32) {
	if n > uint64(len(r.data)-r.p) {
		panic("invalid string length")
	}
	off := r.p
	s := r.take(int(n))
	if k == text && !utf8.Valid(s) {
		panic("invalid UTF-8")
	}
	r.add(token{k: k, n: uint32(n), off: uint32(off), field: field})
}

func (r *input) protobuf(end, level int, field uint32) uint32 {
	start := r.add(token{k: pbMsg, field: field})
	var size uint32
	for r.p < end {
		f := uint32(r.varint())
		size += varsize(uint64(f))
		switch f & 7 {
		case 0:
			x, k := r.varint(), pbVar
			size += varsize(x)
			if level == 1 && f == 16 {
				x, k = (x>>1)^(0-(x&1)), pbZig
			}
			r.add(token{k: k, field: f, value: x})
		case 1, 5:
			w := 4
			if f&7 == 1 {
				w = 8
			}
			r.add(token{k: pbFixed, field: f, n: uint32(w), value: r.word(w, binary.LittleEndian)})
			size += uint32(w)
		case 2:
			n := r.varint()
			if r.p > end || n > uint64(end-r.p) {
				panic("truncated protobuf field")
			}
			stop := r.p + int(n)
			var body = uint32(n)
			switch {
			case level == 0 && f == 10, level == 1 && f == 74:
				body = r.protobuf(stop, level+1, f)
			case level == 1 && f == 50:
				p := r.add(token{k: pbPacked, field: f})
				body = 0
				for r.p < stop {
					x := r.varint()
					r.add(token{k: pbVar, value: x})
					body += varsize(x)
				}
				if r.p != stop {
					panic("packed varint crosses boundary")
				}
				r.tape[p].n = body
			case level == 1 && f == 58, level == 2 && f == 10:
				r.str(text, n, f)
			default:
				r.str(bin, n, f)
			}
			size += varsize(uint64(body)) + body
		default:
			panic("unsupported protobuf field")
		}
	}
	if r.p != end {
		panic("protobuf message overruns boundary")
	}
	r.tape[start].n = size
	return size
}

func (r *input) container(k kind, n uint64, indefinite, cb bool) {
	header := r.add(token{k: k})
	var prior []byte
	count := uint64(0)
	for {
		if indefinite {
			if r.p == len(r.data) {
				panic("unclosed CBOR container")
			}
			if r.data[r.p] == 255 {
				r.p++
				break
			}
		} else if count == n {
			break
		}
		i := len(r.tape)
		r.item(cb)
		if k == object {
			x := r.tape[i]
			if x.k != text {
				panic("expected text map key")
			}
			key := r.data[x.off : x.off+x.n]
			if prior != nil {
				order := bytes.Compare(prior, key)
				if cb && len(prior) != len(key) {
					order = len(prior) - len(key)
				}
				if order >= 0 {
					panic("expected ordered unique keys")
				}
			}
			prior = key
			r.item(cb)
		}
		count++
	}
	r.tape[header].n = uint32(count)
}

func (r *input) msgpack(b byte) {
	be := binary.BigEndian
	switch {
	case b < 128:
		r.add(token{k: u, value: uint64(b)})
	case b >= 224:
		r.add(token{k: neg, value: uint64(255 - b)})
	case b < 144:
		r.container(object, uint64(b&15), false, false)
	case b < 160:
		r.container(array, uint64(b&15), false, false)
	case b < 192:
		r.str(text, uint64(b&31), 0)
	case b == 192:
		r.add(token{k: nilValue})
	case b == 194 || b == 195:
		r.add(token{k: no + kind(b-194)})
	case b >= 196 && b <= 198:
		r.str(bin, r.word(1<<(b-196), be), 0)
	case b == 203:
		r.add(token{k: float64Bits, value: r.word(8, be)})
	case b >= 204 && b <= 207:
		r.add(token{k: u, value: r.word(1<<(b-204), be)})
	case b >= 208 && b <= 211:
		bits := 8 << (b - 208)
		v := r.word(bits/8, be)
		if v>>(bits-1) != 0 {
			r.add(token{k: neg, value: v ^ (^uint64(0) >> (64 - bits))})
		} else {
			r.add(token{k: u, value: v})
		}
	case b >= 217 && b <= 219:
		r.str(text, r.word(1<<(b-217), be), 0)
	case b >= 220 && b <= 223:
		r.container(array+kind((b-220)>>1), r.word(2<<(b&1), be), false, false)
	default:
		panic("unsupported MessagePack format")
	}
}
func (r *input) item(cb bool) {
	b := r.take(1)[0]
	if !cb {
		r.msgpack(b)
		return
	}
	k, ai := kind(b>>5), b&31
	if b >= 244 && b <= 246 {
		r.add(token{k: no + kind(b-244)})
		return
	}
	if b == 251 {
		r.add(token{k: float64Bits, value: r.word(8, binary.BigEndian)})
		return
	}
	if ai == 31 && (k == array || k == object) {
		r.container(k, 0, true, true)
		return
	}
	if ai >= 28 || k > tag {
		panic("unsupported CBOR format")
	}
	n := uint64(ai)
	if ai >= 24 {
		n = r.word(1<<(ai-24), binary.BigEndian)
	}
	switch k {
	case u, neg:
		r.add(token{k: k, value: n})
	case text, bin:
		r.str(k, n, 0)
	case array, object:
		r.container(k, n, false, true)
	case tag:
		r.add(token{k: k, value: n})
		r.item(true)
	}
}

func putword(out []byte, v uint64, w int, order binary.AppendByteOrder) []byte {
	switch w {
	case 1:
		return append(out, byte(v))
	case 2:
		return order.AppendUint16(out, uint16(v))
	case 4:
		return order.AppendUint32(out, uint32(v))
	case 8:
		return order.AppendUint64(out, v)
	default:
		panic("invalid word width")
	}
}
func head(out []byte, cb bool, k kind, n uint64) []byte {
	p := 0
	if n >= 1<<32 {
		p = 3
	} else if n >= 1<<16 {
		p = 2
	} else if n >= 256 {
		p = 1
	}
	var b byte
	if cb {
		b = byte(k << 5)
		if n < 24 {
			return append(out, b|byte(n))
		}
		b |= byte(24 + p)
	} else {
		switch {
		case k == u && n < 128:
			return append(out, byte(n))
		case k == neg && n < 32:
			return append(out, byte(255-n))
		case k == text && n < 32:
			return append(out, byte(160+n))
		case (k == array || k == object) && n < 16:
			return append(out, byte(144-16*(k-array))+byte(n))
		}
		if k == neg {
			if n >= 1<<31 {
				p = 3
			} else if n >= 1<<15 {
				p = 2
			} else if n >= 128 {
				p = 1
			} else {
				p = 0
			}
			n = ^n
		}
		if k == array || k == object {
			if p == 0 {
				p = 1
			}
			b = 220 + 2*byte(k-array) + byte(p-1)
		} else {
			b = [...]byte{204, 208, 196, 217}[k] + byte(p)
		}
	}
	return putword(append(out, b), n, 1<<p, binary.BigEndian)
}
func emitPB(out []byte, r *input) []byte {
	for _, x := range r.tape[1:] {
		if x.field != 0 {
			out = binary.AppendUvarint(out, uint64(x.field))
		}
		switch x.k {
		case pbMsg, pbPacked:
			out = binary.AppendUvarint(out, uint64(x.n))
		case pbVar:
			out = binary.AppendUvarint(out, x.value)
		case pbZig:
			out = binary.AppendUvarint(out, (x.value<<1)^(0-(x.value>>63)))
		case pbFixed:
			out = putword(out, x.value, int(x.n), binary.LittleEndian)
		case text, bin:
			out = append(binary.AppendUvarint(out, uint64(x.n)), r.data[x.off:x.off+x.n]...)
		default:
			panic("invalid protobuf tape")
		}
	}
	return out
}
func emit(out []byte, r *input, cb bool) []byte {
	for _, x := range r.tape {
		switch x.k {
		case u, neg, tag:
			out = head(out, cb, x.k, x.value)
		case text, bin:
			out = append(head(out, cb, x.k, uint64(x.n)), r.data[x.off:x.off+x.n]...)
		case array, object:
			out = head(out, cb, x.k, uint64(x.n))
		case float64Bits:
			b := byte(203)
			if cb {
				b = 251
			}
			out = binary.BigEndian.AppendUint64(append(out, b), x.value)
		case no, yes, nilValue:
			b := [...]byte{194, 195, 192}[x.k-no]
			if cb {
				b = 244 + byte(x.k-no)
			}
			out = append(out, b)
		default:
			panic("invalid tape")
		}
	}
	return out
}
func main() {
	if len(os.Args) < 3 || len(os.Args) > 4 {
		panic("usage: baseline CODEC INPUT [OUTPUT]")
	}
	data, err := os.ReadFile(os.Args[2])
	if err != nil {
		panic(err)
	}
	r := input{data: data}
	out := make([]byte, 0, len(data))
	switch os.Args[1] {
	case "protobuf":
		r.protobuf(len(data), 0, 0)
		out = emitPB(out, &r)
	case "msgpack", "cbor", "cbor-det":
		cb := os.Args[1] != "msgpack"
		r.item(cb)
		out = emit(out, &r, cb)
	default:
		panic("unknown codec")
	}
	if r.p != len(data) || len(out) == 0 {
		panic("invalid payload boundary")
	}
	if len(os.Args) == 4 {
		if err := os.WriteFile(os.Args[3], out, 0600); err != nil {
			panic(err)
		}
	} else {
		var digest uint32
		for i := 0; i < 64; i++ {
			digest = (digest*33 + uint32(out[i*(len(out)-1)/63])) & 0x7fffffff
		}
		fmt.Println(len(out), digest)
	}
}
