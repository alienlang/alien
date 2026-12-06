// Go/wazero compiler baseline for the same Wasm32 fixture and checksum.
package main

import (
	"context"
	"fmt"
	"log"
	"os"
	"strconv"
	"time"

	"github.com/tetratelabs/wazero"
)

func must[T any](value T, err error) T {
	if err != nil {
		log.Fatal(err)
	}
	return value
}

func main() {
	if len(os.Args) != 5 {
		log.Fatal("usage: wazero EXPORT WASM N REPEATS")
	}
	name, file := os.Args[1], os.Args[2]
	n := must(strconv.ParseUint(os.Args[3], 10, 32))
	reps := must(strconv.Atoi(os.Args[4]))
	data := must(os.ReadFile(file))
	ctx := context.Background()
	start := time.Now()
	r := wazero.NewRuntimeWithConfig(ctx, wazero.NewRuntimeConfigCompiler())
	defer r.Close(ctx)
	m := must(r.Instantiate(ctx, data))
	fn := m.ExportedFunction(name)
	if fn == nil {
		log.Fatalf("missing export %q", name)
	}
	var sum uint32
	stack := []uint64{0}
	for i := 0; i < reps; i++ {
		stack[0] = n
		if err := fn.CallWithStack(ctx, stack); err != nil {
			log.Fatal(err)
		}
		sum += uint32(stack[0])
	}
	fmt.Printf("%d %d\n", sum, time.Since(start).Nanoseconds())
}
