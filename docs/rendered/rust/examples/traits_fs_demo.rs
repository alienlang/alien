// [Alien pure view (rust) | 6 fns, 2 structs | 4 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Key-value source whose lookups perform effect !e, bound by each impl.
// Alien trait Store: statically monomorphized, zero runtime dispatch.
// Effects: !e
pub trait Store {
    fn store_get(&self, k: String) -> Option<String>;
}

/// Pure in-memory store.
#[derive(Clone)]
pub struct MemStore {
    pub m: HashMap<String, String>,
}

pub fn make_memstore(m: HashMap<String, String>) -> MemStore {
    MemStore { m }
}

/// Read-only directory store: key k names the file dir/k.
#[derive(Clone)]
pub struct FileStore {
    pub dir: String,
}

pub fn make_filestore(dir: String) -> FileStore {
    FileStore { dir }
}

// Alien impl (Store memstore)
impl Store for MemStore {
    fn store_get(&self, k: String) -> Option<String> {
        let x = self.clone();
        memstore_m(x).get(k)
    }
}

/// Drops one trailing newline, so a one-line file reads as its bare value.
// local
fn chomp(s: String) -> String {
    if ((s.len() > 0) && (al_at(s, al_wrap((s.len() - 1))) == 10)) {
        (&s[0..al_wrap((s.len() - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        s
    }
}

// Alien impl (Store filestore)
impl Store for FileStore {
    fn store_get(&self, k: String) -> Option<String> {
        let x = self.clone();
        let path = concat(filestore_dir(x), "/", k);
        if al_truthy(&(sys_stat(path))) {
            chomp(read_file(path))
        } else {
            None
        }
    }
}

// Alien resolves trait method store-get statically; this view forwards through the trait bound.
pub fn store_get<S: Store>(x: S, k: String) -> Option<String> {
    x.store_get(k)
}

/// Effect-polymorphic lookup with a default: pure for MemStore, !fs-ro for FileStore.
// !caps: !e
pub fn fetch_or<A: Store + Clone>(st: A, k: String, d: String) -> String {
    let v = A::store_get(&st, k.clone());
    if al_truthy(&(v)) {
        v
    } else {
        d
    }
}

/// First store in a (dyn (Store !fs-ro)) chain holding k, or d; each call is charged !fs-ro.
// local
// !caps: !fs-ro
fn dyn_fetch(xs: Vec<Box<dyn Store>>, k: String, d: String) -> String {
    if xs.is_none() {
        d
    } else {
        let v = head(xs).store_get(k);
        if al_truthy(&(v)) {
            v
        } else {
            dyn_fetch(tail(xs), k, d)
        }
    }
}

/// Pure and !fs-ro lookups, then one heterogeneous trait-object chain over both instances.
// !caps: !fs-ro
pub fn main() -> Vec<String> {
    let mem: MemStore = make_memstore(HashMap::from([("ostype", "mem-first"), ("lang", "alien")]));
    let disk: FileStore = make_filestore("/proc/sys/kernel");
    let chain: Vec<Box<dyn Store>> = vec![(Box::new(disk) as Box<dyn Store>), (Box::new(mem) as Box<dyn Store>)];
    vec![
        concat("mem=", fetch_or(mem, "lang", "?")),
        concat("disk=", fetch_or(disk, "ostype", "?"), "/", fetch_or(disk, "no-such-key", "-")),
        concat("chain=", dyn_fetch(chain, "ostype", "-"), "/", dyn_fetch(chain, "lang", "-"), "/", dyn_fetch(chain, "zz", "-"))
    ]
}

