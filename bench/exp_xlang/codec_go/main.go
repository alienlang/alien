// Optional Go in-memory codec comparisons for exp_xlang.
package main

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"io"
	"os"
	"strings"

	"github.com/klauspost/compress/zstd"
	"github.com/pierrec/lz4/v4"
)

const limit = 64 << 20

func check(err error) {
	if err != nil {
		panic(err)
	}
}

func decode(work string, wire []byte) []byte {
	if strings.HasPrefix(work, "zstd-") {
		var h zstd.Header
		check(h.Decode(wire))
		if !h.HasFCS || h.FrameContentSize > limit {
			panic("zstd fixture must declare a bounded size")
		}
		dec, err := zstd.NewReader(nil, zstd.WithDecoderConcurrency(1), zstd.WithDecoderMaxMemory(limit))
		check(err)
		defer dec.Close()
		out, err := dec.DecodeAll(wire, make([]byte, 0, int(h.FrameContentSize)))
		check(err)
		return out
	}
	if !strings.HasPrefix(work, "lz4") || len(wire) < 15 || wire[4]&8 == 0 {
		panic("LZ4 fixture must declare a size")
	}
	n := binary.LittleEndian.Uint64(wire[6:14])
	if n > limit {
		panic("LZ4 fixture exceeds limit")
	}
	dec := lz4.NewReader(bytes.NewReader(wire))
	out := bytes.NewBuffer(make([]byte, 0, int(n)+1))
	written, err := io.Copy(out, io.LimitReader(dec, int64(n)+1))
	check(err)
	if written != int64(n) {
		panic("wrong LZ4 content size")
	}
	return out.Bytes()
}

func main() {
	args := os.Args[1:]
	if len(args) == 1 && args[0] == "--version" {
		fmt.Println("klauspost/compress v1.18.1; pierrec/lz4 v4.1.22")
		return
	}
	if len(args) < 2 || len(args) > 3 {
		panic("codec reference: WORK INPUT [VERIFY]")
	}
	wire, err := os.ReadFile(args[1])
	check(err)
	out := decode(args[0], wire)
	if len(out) == 0 {
		panic("empty benchmark output")
	}
	if len(args) == 3 {
		check(os.WriteFile(args[2], out, 0600))
		return
	}
	var sample [64]byte
	for i := range sample {
		sample[i] = out[i*(len(out)-1)/63]
	}
	fmt.Printf("%d:%x 0\n", len(out), sample)
}
