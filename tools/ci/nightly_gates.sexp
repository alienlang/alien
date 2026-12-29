;; tools/ci/nightly_gates.sexp -- SHA-256 of the reviewed .github/workflows/nightly.yml, read by ci_nightly.aln. After a change
;; `make check-ci-coverage` prints the new value. Set it only when the review is done: a gate that is gone runs nowhere else.
(nightly-gates (sha256 "1e683072308ffac5d87d9e063bf5dc2d819303dafeaeb4f91f5041d904576ebf"))
