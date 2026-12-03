// [Alien pure view (rust) | 4 fns, 0 structs | 4 effectful]
// effects: sys-exec=1, io=1

pub mod result_io {
    use result::*;

    // export: try-result, try-read-file, try-mmap-file, try-write-file, try-sys-exec

    /// Captures runtime errors from a thunk into Result; expanded directly over xa-try so inline
    /// effectful lambdas check against caller caps without creating escaping effectful closures.
    // macro
    pub fn try_result(thunk: Val) -> Val {
        vec![sym("from-try"), vec![sym("xa-try"), thunk]]
    }

    /// Reads a file into Ok string content or Err message without aborting on I/O failure.
    // !caps: (!fs-ro !try)
    pub fn try_read_file(path: String) -> Result<String, String> {
        from_try(xa_try((|| {
        read_file(path)
    })))
    }

    /// Memory-maps a file read-only into Ok string content or Err message on failure.
    // !caps: (!fs-ro !try)
    pub fn try_mmap_file(path: String) -> Result<String, String> {
        from_try(xa_try((|| {
        mmap_file(path)
    })))
    }

    /// Writes string data to a file, returning Ok t on success or Err message on I/O failure.
    // !caps: (!fs-rw !try)
    pub fn try_write_file(path: String, data: String) -> Result<bool, String> {
        from_try(xa_try((|| {
        write_file(path, data)
    })))
    }

    /// Executes an external command, returning Ok (exit-code stdout stderr) or Err on spawn/arg failure.
    // !caps: (!exec !try)
    pub fn try_sys_exec(argv: Vec<String>, stdin_str: String) -> Result<Vec<Val>, String> {
        from_try(xa_try((|| {
        sys_exec(argv, stdin_str)
    })))
    }

}

