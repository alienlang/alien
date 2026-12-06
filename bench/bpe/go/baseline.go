// Go baseline: pinned tiktoken-go, the same local rank file, and ordered goroutine batches.
package main

import (
	"bufio"
	"encoding/base64"
	"encoding/binary"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
	"sync"
	"time"

	tokenizer "github.com/pkoukk/tiktoken-go"
)

// regexp2 spells possessive optional groups with an explicit atomic group.
const pattern = `'(?i:[sdmt]|ll|ve|re)|(?>[^\r\n\p{L}\p{N}]?)\p{L}+|\p{N}{1,3}| ?[^\s\p{L}\p{N}]+[\r\n]*|\s+\z|\s*[\r\n]|\s+(?!\S)|\s`

func must(err error) {
	if err != nil {
		panic(err)
	}
}

func loadModel(dir string) *tokenizer.Tiktoken {
	f, err := os.Open(filepath.Join(dir, "cl100k.tiktoken"))
	must(err)
	defer f.Close()
	ranks := make(map[string]int, 100256)
	scan := bufio.NewScanner(f)
	for scan.Scan() {
		encoded, id, ok := strings.Cut(scan.Text(), " ")
		if !ok {
			panic("invalid rank line")
		}
		b, err := base64.StdEncoding.DecodeString(encoded)
		must(err)
		i, err := strconv.Atoi(id)
		must(err)
		ranks[string(b)] = i
	}
	must(scan.Err())
	core, err := tokenizer.NewCoreBPE(ranks, map[string]int{}, pattern)
	must(err)
	return tokenizer.NewTiktoken(core, &tokenizer.Encoding{}, map[string]any{})
}

func loadDocs(dir string) []string {
	f, err := os.Open(filepath.Join(dir, "corpus.bin"))
	must(err)
	defer f.Close()
	rows := make([]string, 64)
	for i := range rows {
		var size uint32
		must(binary.Read(f, binary.LittleEndian, &size))
		if size != 65536 {
			panic("invalid document length")
		}
		b := make([]byte, size)
		_, err = io.ReadFull(f, b)
		must(err)
		rows[i] = string(b)
	}
	return rows
}

func decode(dir, mode string, enc *tokenizer.Tiktoken, first string) {
	base := enc.EncodeOrdinary(first)
	ids := make([]int, 1000000)
	for i := range ids {
		ids[i] = base[i%len(base)]
	}
	start := time.Now()
	out := enc.Decode(ids)
	elapsed := time.Since(start).Seconds()
	if mode == "verify-decode" {
		must(os.WriteFile(filepath.Join(dir, "go-decode-1.ids"), []byte(out), 0600))
	} else {
		fmt.Printf("%.6f\n", float64(len(out))/elapsed/1e6)
	}
}

func main() {
	if len(os.Args) != 4 {
		panic("usage: go-arm <directory> <1|8> <verify|time|decode|verify-decode>")
	}
	dir, mode := os.Args[1], os.Args[3]
	cores, err := strconv.Atoi(os.Args[2])
	must(err)
	runtime.GOMAXPROCS(cores)
	enc, docs := loadModel(dir), loadDocs(dir)
	if strings.Contains(mode, "decode") {
		decode(dir, mode, enc, docs[0])
		return
	}
	out := make([][]int, len(docs))
	var elapsed float64
	if cores == 1 {
		start := time.Now()
		for i, doc := range docs {
			out[i] = enc.EncodeOrdinary(doc)
		}
		elapsed = time.Since(start).Seconds()
	} else {
		var ready, done sync.WaitGroup
		startSignal := make(chan struct{})
		ready.Add(cores)
		done.Add(cores)
		for k := 0; k < cores; k++ {
			go func(k int) {
				defer done.Done()
				ready.Done()
				<-startSignal
				for i := k; i < len(docs); i += cores {
					out[i] = enc.EncodeOrdinary(docs[i])
				}
			}(k)
		}
		ready.Wait()
		start := time.Now()
		close(startSignal)
		done.Wait()
		elapsed = time.Since(start).Seconds()
	}
	if mode == "verify" {
		f, err := os.Create(filepath.Join(dir, fmt.Sprintf("go-%d.ids", cores)))
		must(err)
		b := make([]byte, 65536*4)
		for _, row := range out {
			for i, id := range row {
				binary.LittleEndian.PutUint32(b[i*4:], uint32(id))
			}
			_, err = f.Write(b[:len(row)*4])
			must(err)
		}
		must(f.Close())
	} else {
		fmt.Printf("%.6f\n", float64(4<<20)/elapsed/1e6)
	}
}
