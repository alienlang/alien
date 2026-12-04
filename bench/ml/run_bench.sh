#!/usr/bin/env bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PATH="${SCRIPT_DIR}/../../build:${PATH}"
exec "${SCRIPT_DIR}/run_bench.aln" "$@"
