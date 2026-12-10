// [Alien pure view (rust) | 2 fns, 0 structs | 2 effectful]

/// Process-local request references for code that uses the ACR actor runtime.
pub mod acr_ref {
    // export: acr-make-ref

    /// ACR rewrites this effectful stub. Stock builds return nil without needing a new builtin.
    // local
    // !caps: !actors
    fn __acr_rt_make_ref() -> Option<i64> {
        self_();
        None
    }

    /// Allocate a positive reference unique to this process, or nil on the stock runtime.
    // !caps: !actors
    pub fn acr_make_ref() -> Option<i64> {
        __acr_rt_make_ref()
    }

}

