#!/usr/bin/env bash
D="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PATH="${D%/bench/*}/build:${PATH}"
exec "${D}/run_bench.aln" "$@"
