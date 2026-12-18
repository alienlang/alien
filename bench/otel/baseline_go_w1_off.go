//go:build otel_disabled

// bench/otel/baseline_go_w1_off.go -- W1 Compile-Time Disabled Go baseline (dead-code-eliminated const guard)
package main

import (
	"fmt"
	"os"
	"strconv"
	"time"
)

const otelCompileEnabled = false

func main() {
	n := int64(50000000)
	if len(os.Args) > 2 {
		if v, err := strconv.ParseInt(os.Args[2], 10, 64); err == nil && v > 0 {
			n = v
		}
	}
	t0 := time.Now()
	acc := int64(17)
	for i := int64(0); i < n; i++ {
		if otelCompileEnabled {
			panic("unreachable when otel_disabled")
		}
		acc = ((acc*1103515245 + 12345) ^ i) & 536870911
	}
	dt := time.Since(t0).Nanoseconds()
	if dt <= 0 {
		dt = 1
	}
	fmt.Printf("RESULT workload=w1_disabled iters=%d elapsed_ns=%d checksum=%d\n", n, dt, acc)
}
