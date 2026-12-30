;; tools/ci/nightly_gates.sexp -- SHA-256 of the reviewed .github/workflows/nightly.yml, read by ci_nightly.aln. After a change
;; `make check-ci-coverage` prints the new value. Set it only when the review is done: a gate that is gone runs nowhere else.
(nightly-gates (sha256 "ba800489ae1fbfc4855612323c914364b6b00826002a977ca52daa217ba9e102"))
