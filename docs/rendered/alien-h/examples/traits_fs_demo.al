//! examples/traits_fs_demo.aln -- Wave-T18B effectful trait instances, the companion of examples/traits_demo.aln
//! Showcases the effect-polymorphic (trait (Store s !e)) with a pure MemStore and an !fs-ro FileStore that
//! reads one file per key. The generic (fetch-or a !e :where (Store a !e)) specializes to a pure lookup for
//! MemStore and to an !fs-ro lookup for FileStore, and one (dyn (Store !fs-ro)) list mixes both instances,
//! because !e is covariant and a pure instance packs into an !fs-ro trait object. --caps none refuses this
//! module (the FileStore methods declare !fs-ro), so it runs under --caps fs-ro instead. The FileStore reads the
//! Linux procfs entry /proc/sys/kernel/ostype, so its hit path needs a mounted /proc.
//! Run: build/alien --strict-types --caps fs-ro --file examples/traits_fs_demo.aln --run main

/// Key-value source whose lookups perform effect !e, bound by each impl.
sexp("(trait (Store s !e)\n  (store-get ((x s) (k str)) -> (? str) !e))")

/// Pure in-memory store.
struct memstore { m: map<str, str> }

/// Read-only directory store: key k names the file dir/k.
struct filestore { dir: str }

sexp("(impl (Store MemStore)\n  ;; Plain map lookup, so this instance binds !e to !pure.\n  (def store-get ((x MemStore) (k str)) -> (? str) (get (MemStore-m x) k)))")

/// Drops one trailing newline, so a one-line file reads as its bare value.
fn chomp(s: str) -> str {
  if `fx>`(len(s), 0) && `fx=`(byte(s, `fx-`(len(s), 1)), 10) { sub(s, 0, `fx-`(len(s), 1)) } else { s }
}

sexp("(impl (Store FileStore !fs-ro)\n  ;; Reads dir/k when it exists (nil otherwise), so this instance binds !e to !fs-ro.\n  (def store-get ((x FileStore) (k str)) -> (? str) !fs-ro\n    (let ((path (cat (FileStore-dir x) \"/\" k)))\n      (if (sys-stat path) (chomp (read-file path)) nil))))")

/// Effect-polymorphic lookup with a default: pure for MemStore, !fs-ro for FileStore.
pub fn `fetch-or`<a, !e>(st: a, k: str, d: str) -> str !e where store<a, !e> { let_par { v = `store-get`(st, k) } { if v { v } else { d } } }

/// First store in a (dyn (Store !fs-ro)) chain holding k, or d; each call is charged !fs-ro.
fn `dyn-fetch`(xs: list<dyn store<!fs-ro>>, k: str, d: str) -> str !fs-ro {
  if null(xs) { d } else {
    let_par { v = `store-get`(car(xs), k) } { if v { v } else { `dyn-fetch`(cdr(xs), k, d) } }
  }
}

/// Pure and !fs-ro lookups, then one heterogeneous trait-object chain over both instances.
sexp("(def main () -> (list str) !fs-ro\n  (let* (((mem MemStore) (make-MemStore (map \"ostype\" \"mem-first\" \"lang\" \"alien\")))\n         ((disk FileStore) (make-FileStore \"/proc/sys/kernel\"))\n         ((chain (list (dyn (Store !fs-ro)))) (list (pack-dyn (Store !fs-ro) disk) (pack-dyn (Store !fs-ro) mem))))\n    (list (cat \"mem=\" (fetch-or mem \"lang\" \"?\"))\n          (cat \"disk=\" (fetch-or disk \"ostype\" \"?\") \"/\" (fetch-or disk \"no-such-key\" \"-\"))\n          (cat \"chain=\" (dyn-fetch chain \"ostype\" \"-\") \"/\" (dyn-fetch chain \"lang\" \"-\") \"/\" (dyn-fetch chain \"zz\" \"-\")))))")
