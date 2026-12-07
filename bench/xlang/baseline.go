// Go standard library comparator for the synthetic benchmark corpus.
package main

import (
	"bytes"
	"compress/flate"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/csv"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net/url"
	"os"
	"regexp"
	"strconv"
	"strings"
)

func need(err error) {
	if err != nil {
		panic(err)
	}
}

func regexSpans(input []byte) []byte {
	var out bytes.Buffer
	for _, pattern := range []string{"literalneedle", "status=(WARN|ERR)", "trace=[A-Z]{2}[0-9]{4}:done"} {
		for _, span := range regexp.MustCompile(pattern).FindAllIndex(input, -1) {
			fmt.Fprintf(&out, "%d:%d\n", span[0], span[1])
		}
		out.WriteByte('|')
	}
	return out.Bytes()
}

func csvRows(input []byte, verify bool) []byte {
	rows, err := csv.NewReader(bytes.NewReader(input)).ReadAll()
	need(err)
	step := 128
	if verify {
		step = 1
	}
	var out strings.Builder
	out.WriteString(strconv.Itoa(len(rows)))
	out.WriteByte('\n')
	for i := 0; i < len(rows); i += step {
		for _, cell := range rows[i] {
			out.WriteString(cell)
			out.WriteByte(31)
		}
		out.WriteByte(30)
	}
	return []byte(out.String())
}

func urlLines(input []byte) []byte {
	var out strings.Builder
	for _, line := range strings.Split(strings.TrimSuffix(string(input), "\n"), "\n") {
		base, ref, found := strings.Cut(line, "\t")
		if !found {
			panic("missing reference")
		}
		baseURL, err := url.Parse(base)
		need(err)
		resolved, err := baseURL.Parse(ref)
		need(err)
		out.WriteString(resolved.String())
		out.WriteByte('\n')
	}
	return []byte(out.String())
}

func deflateRoundtrip(input []byte) ([]byte, int) {
	var packed bytes.Buffer
	writer, err := flate.NewWriter(&packed, flate.DefaultCompression)
	need(err)
	_, err = writer.Write(input)
	need(err)
	need(writer.Close())
	size := packed.Len()
	reader := flate.NewReader(&packed)
	decoded, err := io.ReadAll(reader)
	need(err)
	need(reader.Close())
	return decoded, size
}

func execute(work string, input []byte, verify bool) ([]byte, int) {
	switch work {
	case "json":
		var value any
		need(json.Unmarshal(input, &value))
		result, err := json.Marshal(value)
		need(err)
		return result, 0
	case "regex":
		return regexSpans(input), 0
	case "sha256":
		digest := sha256.Sum256(input)
		return []byte(hex.EncodeToString(digest[:])), 0
	case "hmac":
		mac := hmac.New(sha256.New, []byte("synthetic benchmark key"))
		mac.Write(input)
		return []byte(hex.EncodeToString(mac.Sum(nil))), 0
	case "base64":
		text := base64.StdEncoding.EncodeToString(input)
		decoded, err := base64.StdEncoding.Strict().DecodeString(text)
		need(err)
		if !bytes.Equal(decoded, input) {
			panic("base64 roundtrip mismatch")
		}
		return []byte(text), 0
	case "deflate":
		return deflateRoundtrip(input)
	case "csv":
		return csvRows(input, verify), 0
	case "url":
		return urlLines(input), 0
	default:
		panic("unknown benchmark: " + work)
	}
}

func main() {
	input, err := os.ReadFile(os.Args[2])
	need(err)
	verify := len(os.Args) == 4
	output, compressed := execute(os.Args[1], input, verify)
	if verify {
		need(os.WriteFile(os.Args[3], output, 0600))
		return
	}
	var sample [64]byte
	for i := range sample {
		sample[i] = output[i*(len(output)-1)/63]
	}
	fmt.Printf("%d:%x %d\n", len(output), sample, compressed)
}
