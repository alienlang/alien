package main

import (
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"math/bits"
	"os"
	"time"

	"github.com/OneOfOne/xxhash"
)

const half = 500_000

func murmur(k uint64) uint64 {
	m := uint64(0xc6a4a7935bd1e995)
	k *= m
	k = (k ^ (k >> 47)) * m
	h := (2026 ^ (8 * m) ^ k) * m
	h = (h ^ (h >> 47)) * m
	return h ^ (h >> 47)
}

func visit(kind string, v []uint32, h uint64, add bool) uint32 {
	lo, step := uint32(h), uint32(h>>32)|1
	switch kind {
	case "bloom":
		const m = uint32(9585088)
		i, step := lo%m, step%m
		for j := 0; j < 7; j++ {
			mask := uint32(1) << (i & 31)
			if add {
				v[i>>5] |= mask
			} else if v[i>>5]&mask == 0 {
				return 0
			}
			i += step
			if i >= m {
				i -= m
			}
		}
		return 1
	case "cms":
		least := ^uint32(0)
		for r := 0; r < 3; r++ {
			x := (lo ^ (lo >> 16)) * 2246822507
			x = (x ^ (x >> 13)) * 3266489909
			cell := r*272 + int((uint64(x^(x>>16))*272)>>32)
			if add {
				v[cell]++
			} else if v[cell] < least {
				least = v[cell]
			}
			lo += step
		}
		return least
	default:
		i := h >> 50
		rank := uint32(bits.LeadingZeros64((h<<14)|(1<<13))) + 1
		if rank > v[i] {
			v[i] = rank
		}
		return 0
	}
}

func sketch(kind string) ([]byte, int64) {
	cells, width := 1<<14, 1
	if kind == "bloom" {
		cells, width = 299534, 4
	} else if kind == "cms" {
		cells, width = 3*272, 8
	}
	start := time.Now()
	a, b := make([]uint32, cells), make([]uint32, cells)
	for i := uint64(0); i < 2*half; i++ {
		v := a
		if i >= half {
			v = b
		}
		visit(kind, v, murmur(i), true)
	}
	var total uint64
	if kind == "hll" {
		sum := 0.0
		for i, x := range b {
			if x > a[i] {
				a[i] = x
			}
			sum += 1.0 / float64(uint64(1)<<a[i])
		}
		m := float64(cells)
		total = uint64((0.7213 / (1.0 + 1.079/m)) * (m * m) / sum)
	} else {
		for i, x := range b {
			if kind == "bloom" {
				a[i] |= x
			} else {
				a[i] += x
			}
		}
		for i := uint64(half); i < 3*half; i++ {
			total += uint64(visit(kind, a, murmur(i), false))
		}
	}
	ns := time.Since(start).Nanoseconds()
	out := make([]byte, 0, cells*width+8)
	for _, x := range a {
		out = appendWord(out, uint64(x), width)
	}
	return appendWord(out, total, 8), ns
}

func appendWord(out []byte, x uint64, width int) []byte {
	var word [8]byte
	binary.LittleEndian.PutUint64(word[:], x)
	return append(out, word[:width]...)
}

func main() {
	kind, input, output := os.Args[1], os.Args[2], os.Args[3]
	var out []byte
	var ns int64
	switch kind {
	case "bloom", "cms", "hll":
		out, ns = sketch(kind)
	default:
		data, err := os.ReadFile(input)
		if err != nil {
			panic(err)
		}
		start := time.Now()
		switch kind {
		case "xxh32":
			out = appendWord(nil, uint64(xxhash.Checksum32(data)), 4)
		case "xxh64":
			out = appendWord(nil, xxhash.Checksum64(data), 8)
		case "sha256":
			x := sha256.Sum256(data)
			out = x[:]
		default:
			panic("unknown hash workload")
		}
		ns = time.Since(start).Nanoseconds()
	}
	if err := os.WriteFile(output, out, 0600); err != nil {
		panic(err)
	}
	fmt.Println(ns)
}
