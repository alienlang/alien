// [Alien pure view (rust) | 0 fns, 0 structs | 0 effectful]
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

    /// Reads a file into Ok string content or Err message without aborting on I/O failure (caller needs !fs-ro !try);
    /// the typed bindings keep the old function's `(str) -> (Result str str)` static checks.
    // macro
    pub fn try_read_file(path: Val) -> Val {
        vec![sym("let"), vec![vec![vec![sym("rio-path#"), sym("str")], path]], vec![sym("let"), vec![vec![vec![sym("rio-res#"), vec![sym("result"), sym("str"), sym("str")]], vec![sym("from-try"), vec![sym("xa-try"), vec![sym("lambda"), None, vec![sym("read-file"), sym("rio-path#")]]]]]], sym("rio-res#")]]
    }

    /// Memory-maps a file read-only into Ok string content or Err message on failure (caller needs !fs-ro !try).
    // macro
    pub fn try_mmap_file(path: Val) -> Val {
        vec![sym("let"), vec![vec![vec![sym("rio-path#"), sym("str")], path]], vec![sym("let"), vec![vec![vec![sym("rio-res#"), vec![sym("result"), sym("str"), sym("str")]], vec![sym("from-try"), vec![sym("xa-try"), vec![sym("lambda"), None, vec![sym("mmap-file"), sym("rio-path#")]]]]]], sym("rio-res#")]]
    }

    /// Writes string data to a file, returning Ok t on success or Err message on I/O failure (caller needs !fs-rw !try).
    // macro
    pub fn try_write_file(path: Val, data: Val) -> Val {
        vec![sym("let"), vec![vec![vec![sym("rio-path#"), sym("str")], path], vec![vec![sym("rio-data#"), sym("str")], data]], vec![sym("let"), vec![vec![vec![sym("rio-res#"), vec![sym("result"), sym("bool"), sym("str")]], vec![sym("from-try"), vec![sym("xa-try"), vec![sym("lambda"), None, vec![sym("write-file"), sym("rio-path#"), sym("rio-data#")]]]]]], sym("rio-res#")]]
    }

    /// Executes an external command, returning Ok (exit-code stdout stderr) or Err on spawn/arg failure
    /// (caller needs !exec !try).
    // macro
    pub fn try_sys_exec(argv: Val, stdin_str: Val) -> Val {
        vec![sym("let"), vec![vec![vec![sym("rio-argv#"), vec![sym("list"), sym("str")]], argv], vec![vec![sym("rio-stdin#"), sym("str")], stdin_str]], vec![sym("let"), vec![vec![vec![sym("rio-res#"), vec![sym("result"), sym("list"), sym("str")]], vec![sym("from-try"), vec![sym("xa-try"), vec![sym("lambda"), None, vec![sym("sys-exec"), sym("rio-argv#"), sym("rio-stdin#")]]]]]], sym("rio-res#")]]
    }

}

