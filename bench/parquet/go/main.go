// Independent parquet-go row-oriented reader and full-output verifier.
package main

import (
	"crypto/sha256"
	"encoding/binary"
	"fmt"
	"io"
	"math"
	"os"
	"runtime"
	"time"

	parquet "github.com/parquet-go/parquet-go"
)

type integers struct {
	I int64 `parquet:"i"`
}
type doubles struct {
	D float64 `parquet:"d"`
}
type smallInts struct {
	J int32 `parquet:"j"`
}
type binaries struct {
	S []byte `parquet:"s"`
}
type row struct {
	I int64   `parquet:"i"`
	D float64 `parquet:"d"`
	J int32   `parquet:"j"`
	S []byte  `parquet:"s"`
}

type appendValue[T any] func([]byte, T) []byte

func appendI(b []byte, v int64) []byte { return binary.LittleEndian.AppendUint64(b, uint64(v)) }
func appendD(b []byte, v float64) []byte {
	return binary.LittleEndian.AppendUint64(b, math.Float64bits(v))
}
func appendJ(b []byte, v int32) []byte { return binary.LittleEndian.AppendUint32(b, uint32(v)) }
func appendS(b []byte, v []byte) []byte {
	return append(binary.LittleEndian.AppendUint32(b, uint32(len(v))), v...)
}

func read[T any](groups []parquet.RowGroup) [][]T {
	out := make([][]T, len(groups))
	for g, group := range groups {
		r := parquet.NewGenericRowGroupReader[T](group)
		rows := make([]T, group.NumRows())
		for at := 0; at < len(rows); {
			n, err := r.Read(rows[at:])
			at += n
			if (err != nil && (err != io.EOF || at != len(rows))) || n == 0 {
				panic(fmt.Errorf("short Parquet group %d at %d: %v", g, at, err))
			}
		}
		if err := r.Close(); err != nil {
			panic(err)
		}
		out[g] = rows
	}
	return out
}

func measure[T any](groups []parquet.RowGroup, cols ...appendValue[T]) {
	runtime.KeepAlive(read[T](groups))
	t0 := time.Now()
	out := read[T](groups)
	ns := time.Since(t0).Nanoseconds()
	root := sha256.New()
	for _, rows := range out {
		b := make([]byte, 0, 20*len(rows))
		for _, col := range cols {
			b = b[:0]
			for _, r := range rows {
				b = col(b, r)
			}
			d := sha256.Sum256(b)
			root.Write(d[:])
		}
	}
	fmt.Printf("%x %d\n", root.Sum(nil), ns)
}

func main() {
	if len(os.Args) != 4 || os.Args[3] != "1" {
		panic("usage: parquet-go FILE COLUMN 1")
	}
	runtime.GOMAXPROCS(1)
	f, err := os.Open(os.Args[1])
	if err != nil {
		panic(err)
	}
	defer f.Close()
	st, err := f.Stat()
	if err != nil {
		panic(err)
	}
	p, err := parquet.OpenFile(f, st.Size())
	if err != nil {
		panic(err)
	}
	groups := p.RowGroups()
	switch os.Args[2] {
	case "i":
		measure(groups, func(b []byte, r integers) []byte { return appendI(b, r.I) })
	case "d":
		measure(groups, func(b []byte, r doubles) []byte { return appendD(b, r.D) })
	case "j":
		measure(groups, func(b []byte, r smallInts) []byte { return appendJ(b, r.J) })
	case "s":
		measure(groups, func(b []byte, r binaries) []byte { return appendS(b, r.S) })
	case "all":
		measure(groups,
			func(b []byte, r row) []byte { return appendI(b, r.I) },
			func(b []byte, r row) []byte { return appendD(b, r.D) },
			func(b []byte, r row) []byte { return appendJ(b, r.J) },
			func(b []byte, r row) []byte { return appendS(b, r.S) })
	default:
		panic("unknown projection")
	}
}
