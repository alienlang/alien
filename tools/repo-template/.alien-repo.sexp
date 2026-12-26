;; .alien-repo.sexp -- Declarative repository gate configuration.
;; Add exact paths, directory prefixes ("dir/"), or glob patterns
;; (for example "Formula/*.rb") inside allow-non-aln only when an external
;; ecosystem requires non-.aln/.als files.
(alien-repo
  (allow-non-aln))
