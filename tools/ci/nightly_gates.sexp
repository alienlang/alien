;; tools/ci/nightly_gates.sexp -- SHA-256 of the reviewed .github/workflows/nightly.yml, read by ci_nightly.aln. After a change
;; `make check-ci-coverage` prints the new value. Set it only when the review is done: a gate that is gone runs nowhere else.
(nightly-gates (sha256 "7ed130fdf4048efbb1571c64ecde801e49d32befa01a5427e7a19dcaf23ce7c7"))
