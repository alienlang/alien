// Go golang.org/x/text comparator for the Unicode workloads. It builds only from a local module cache that
// already holds the pinned x/text release (go.sum pins its hash); the harness never downloads modules.
package main

import (
	"fmt"
	"os"

	"golang.org/x/text/cases"
	"golang.org/x/text/language"
	"golang.org/x/text/unicode/norm"
)

func main() {
	work, data := os.Args[1], must(os.ReadFile(os.Args[2]))
	var out []byte
	switch work {
	case "nfc", "nfc-from-nfd":
		out = norm.NFC.Bytes(data)
	case "nfd":
		out = norm.NFD.Bytes(data)
	case "casefold":
		out = cases.Fold().Bytes(data)
	case "upper":
		out = cases.Upper(language.Und).Bytes(data)
	default:
		panic("unknown benchmark: " + work)
	}
	if len(os.Args) > 3 {
		if err := os.WriteFile(os.Args[3], out, 0o644); err != nil {
			panic(err)
		}
		return
	}
	sample := make([]byte, 64)
	for i := range sample {
		sample[i] = out[i*(len(out)-1)/63]
	}
	fmt.Printf("%d:%x 0\n", len(out), sample)
}

func must(b []byte, err error) []byte {
	if err != nil {
		panic(err)
	}
	return b
}
