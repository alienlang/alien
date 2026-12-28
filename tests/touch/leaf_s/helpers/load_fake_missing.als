;;; The eager GOT data relocation makes dlopen fail even with RTLD_LAZY, like the original pointer initializer.
(extern-data missing "am_load_missing")

;; Keep the missing data address live in the shared object's relocation table.
(def am_load_use () -> i64
  (return (extern-addr missing)))
