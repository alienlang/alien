// [Alien pure view (rust) | 75 fns, 0 structs | 58 effectful]
// effects: sys-exec=28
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Cold/fallback cache directory creator, symlink verifier, stale-foreign-entry purger, and mode-0700/ownership sentinel enforcer.
// !caps: !exec
pub fn xar_ensure_cache_dir_slow(dir: String) -> XarResult {
    let sh_cmd = concat("IFS=' \t\n'; set -f; unset -f '[' test true pwd umask id stat chmod mkdir rm mktemp printf mv readlink 2>/dev/null; ", "unset GLOBIGNORE; PATH=/usr/bin:/bin; d=\"$1\"; ", xar_sh_portable_fns(), "chk_pfx() { ", "p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do ", "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then if os_lnk \"$cur\"; then cur=\"/private$cur\"; else printf '%s' \"$cur\"; return 2; fi; fi; ", "done; return 0; }; ", "chk_pfx \"$d\" || exit 2; ", "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; ", "need_purge=0; me=$(id -u) || exit 1; ", "if [ -e \"$d\" ]; then ", "[ -d \"$d\" ] || exit 3; ", "ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; ", "[ \"$ow\" = \"$me\" ] || exit 4; ", "if [ \"$(st '%a' -- \"$d\" 2>/dev/null)\" != \"700\" ]; then need_purge=1; fi; ", "cm_d 0700 \"$d\" 2>/dev/null || exit 5; ", "else ", "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; ", "chk_pfx \"$d\" || exit 2; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "cm_d 0700 \"$d\" 2>/dev/null || exit 5; ", "need_purge=1; ", "fi; ", "chk_pfx \"$d\" || exit 2; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "[ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; ", "sent=\"$d/.alien-run-v2-owner\"; ", "if [ ! -f \"$sent\" ] || [ -L \"$sent\" ] || [ \"$(st '%u:%a:%h' -- \"$sent\" 2>/dev/null)\" != \"$me:600:1\" ]; then need_purge=1; fi; ", "if [ \"$need_purge\" = 1 ]; then ", "set +f; for f in \"$d\"/script-* \"$d\"/.hint-*; do set -f; ", "[ -e \"$f\" ] || [ -L \"$f\" ] || continue; ", "if [ -L \"$f\" ] || [ \"$(st '%u:%h' -- \"$f\" 2>/dev/null)\" != \"$me:1\" ]; then rm -f -- \"$f\" 2>/dev/null || true; fi; ", "done; set -f; ", "tmp_s=$(mktemp -- \"$d/.tmp.owner.XXXXXX\" 2>/dev/null) || exit 5; ", "chmod -- 0600 \"$tmp_s\" 2>/dev/null && printf '%s\\n' \"$me\" > \"$tmp_s\" && mv -f -- \"$tmp_s\" \"$sent\" 2>/dev/null || { rm -f -- \"$tmp_s\" 2>/dev/null; exit 5; }; ", "fi; ", "readlink -f -- \"$d\"");
    let ex = sys_exec(xar_safe_sh_argv(sh_cmd, vec!["_", dir]), "");
    let rc = nth(0, ex);
    let out = xar_strip_one_nl(nth(1, ex));
    if ((rc == 0) && al_truthy(&(xar_abs_path_p(out)))) {
        cons(true, out)
    } else if (rc == 2) {
        cons(
            None,
            concat("Security error: refusing symlinked cache directory: ", (if (out.len() > 0) { out } else { dir }))
        )
    } else if (rc == 3) {
        cons(None, concat("cache directory path is not a directory: ", dir))
    } else if (rc == 4) {
        cons(None, concat("Security error: cache directory not owned by current user: ", dir))
    } else if (rc == 5) {
        cons(None, concat("Security error: failed to enforce mode 0700 on cache directory: ", dir))
    } else if (rc == 6) {
        cons(None, concat("failed to create cache directory: ", dir))
    } else {
        cons(None, concat("failed to validate cache directory: ", dir))
    }
}

/// Check whether a mode-0600 nlink=1 ownership sentinel inside cache-dir matches the current euid on a POSIX-DAC mount.
// !caps: (!fs-ro !exec !try)
pub fn xar_cache_sentinel_ok_p(canon_dir: String, proc_st: XarVecres, mnts: Val) -> bool {
    if (!(al_truthy(&(al_vec_get_or(proc_st, 2, None))) &&
        al_truthy(&(xar_posix_dac_mount_p(mnts, canon_dir))))) {
        None
    } else {
        let uid_str = al_vec_get_or(proc_st, 1, "");
        let sent = xar_path_join(canon_dir, ".alien-run-v2-owner");
        let st1 = sys_lstat(sent);
        if (!(al_truthy(&(xar_reg_stat_p(st1))) && ((nth(2, st1) & 4095) == 384))) {
            None
        } else {
            let bs = xar_stat_batch(None, vec![canon_dir, sent]);
            if (head(bs).is_none() ||
                (!(al_truthy(&(xar_stat_rec_dir_0700_p(nth(0, tail(bs)), uid_str))))) ||
                (!(al_truthy(&(xar_stat_rec_reg_p(nth(1, tail(bs)), uid_str, 384)))))) {
                None
            } else {
                let sr = xar_try_mmap_file(sent);
                if head(sr).is_none() {
                    None
                } else {
                    let st2 = sys_lstat(sent);
                    ((st1 == st2) && (xar_trim(tail(sr)) == uid_str))
                }
            }
        }
    }
}

/// Validate or create a mode-0700 user-owned non-symlink cache directory; verified hits avoid the shell via lstat + direct stat + sentinel.
// !caps: (!fs-ro !exec !try)
pub fn xar_ensure_cache_dir(dir: Val, proc_env: Val, proc_st: XarVecres, mnts: Val) -> XarResult {
    if (dir.is_none() || (dir.len() == 0) || al_truthy(&(xar_has_bad_ctrl_p(dir)))) {
        cons(None, "invalid cache directory path")
    } else {
        let shit = xar_path_symlink_hit(dir, proc_env);
        if (!shit.is_none()) {
            cons(None, concat("Security error: refusing symlinked cache directory: ", shit))
        } else {
            let clean = xar_strip_trailing_slashes(dir, dir.len());
            let st = sys_lstat(clean);
            if (al_truthy(&(xar_dir_stat_p(st))) &&
                ((nth(2, st) & 4095) == 448) &&
                al_truthy(&(al_vec_get_or(proc_st, 2, None)))) {
                let rp = xar_realpath(clean);
                if ((!rp.is_none()) && al_truthy(&(xar_cache_sentinel_ok_p(rp, proc_st, mnts)))) {
                    cons(true, rp)
                } else {
                    xar_ensure_cache_dir_slow(dir)
                }
            } else {
                xar_ensure_cache_dir_slow(dir)
            }
        }
    }
}

/// Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid> using /proc/self data (zero forks).
// !caps: !exec
pub fn xar_default_tmp_cache(proc_env: Val, proc_st: XarVecres) -> XarResult {
    if (al_truthy(&(al_vec_get_or(proc_st, 0, None))) &&
        (!((al_vec_get_or(proc_st, 1, None)).is_none()))) {
        let td_raw = xar_getenv(proc_env, "TMPDIR");
        let td = (if ((!td_raw.is_none()) && (td_raw.len() > 0)) { td_raw } else { "/tmp" });
        cons(true, concat(td, "/alien-script-cache-", al_vec_get_or(proc_st, 1, "")))
    } else {
        let ex = sys_exec(
            xar_safe_sh_argv(
                "IFS=' \t\n'; set -f; unset -f id printf 2>/dev/null; PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\"",
                None
            ),
            ""
        );
        let out = nth(1, ex);
        if ((nth(0, ex) == 0) && (out.len() > 0)) {
            cons(true, out)
        } else {
            cons(None, "failed to determine default temporary cache directory")
        }
    }
}

/// Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR.
// !caps: (!fs-ro !exec !try)
pub fn xar_resolve_cache_dir(explicit: Val, repo_root: Val, proc_env: Val, proc_st: XarVecres, mnts: Val) -> XarResult {
    if (!explicit.is_none()) {
        xar_ensure_cache_dir(explicit, proc_env, proc_st, mnts)
    } else {
        let env_c = xar_getenv(proc_env, "ALIEN_SCRIPT_CACHE");
        if ((!env_c.is_none()) && (env_c.len() > 0)) {
            xar_ensure_cache_dir(env_c, proc_env, proc_st, mnts)
        } else if (!repo_root.is_none()) {
            let repo_c = xar_path_join(xar_path_join(repo_root, ".build_cache"), "scripts");
            let r = xar_ensure_cache_dir(repo_c, proc_env, proc_st, mnts);
            if al_truthy(&(head(r))) {
                r
            } else if al_truthy(&(xar_str_contains_p(tail(r), "Security error"))) {
                r
            } else {
                xar_let_ok(
                    (tmp_c(xar_default_tmp_cache(proc_env, proc_st)))(),
                    xar_ensure_cache_dir(tmp_c, proc_env, proc_st, mnts)
                )
            }
        } else {
            xar_let_ok(
                (tmp_c(xar_default_tmp_cache(proc_env, proc_st)))(),
                xar_ensure_cache_dir(tmp_c, proc_env, proc_st, mnts)
            )
        }
    }
}

/// Privileged/non-POSIX-mount ownership check verifying cache-dir, entry, and sidecar are owned by current uid with nlink=1.
// !caps: !exec
pub fn xar_cache_check_owners_slow(cache_dir: String, entry: String, sidecar: String) -> bool {
    let sh_cmd = concat("IFS=' \t\n'; set -f; unset -f '[' test id stat 2>/dev/null; PATH=/usr/bin:/bin; ", xar_sh_portable_fns(), "me=$(id -u) || exit 1; ", "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; ", "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(st '%u:%h' -- \"$2\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; ", "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(st '%u:%h' -- \"$3\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; exit 0");
    let ex = sys_exec(xar_safe_sh_argv(sh_cmd, vec!["_", cache_dir, entry, sidecar]), "");
    (nth(0, ex) == 0)
}

/// Verify an existing cached binary and its .sha256 sidecar, enforcing uid ownership and nlink == 1 plus sha256 integrity.
// !caps: (!fs-ro !exec !try)
pub fn xar_cache_check(cache_dir: String, key: String, proc_st: XarVecres, mnts: Val) -> Val {
    let entry = xar_path_join(cache_dir, concat("script-", key));
    let sidecar = concat(entry, ".sha256");
    let st_dir = sys_lstat(cache_dir);
    let st_bin = sys_lstat(entry);
    let st_sha = sys_lstat(sidecar);
    if (!(al_truthy(&(xar_dir_stat_p(st_dir))) &&
        ((nth(2, st_dir) & 4095) == 448) &&
        al_truthy(&(xar_reg_stat_p(st_bin))) &&
        ((nth(2, st_bin) & 4095) == 448) &&
        al_truthy(&(xar_reg_stat_p(st_sha))) &&
        ((nth(2, st_sha) & 4095) == 384))) {
        None
    } else {
        let own_ok = if (al_truthy(&(al_vec_get_or(proc_st, 2, None))) &&
                al_truthy(&(xar_posix_dac_mount_p(mnts, cache_dir)))) {
            {
                let uid_str = al_vec_get_or(proc_st, 1, "");
                let bs = xar_stat_batch(None, vec![cache_dir, entry, sidecar]);
                if al_truthy(&(head(bs))) {
                    if al_truthy(&(xar_stat_rec_dir_0700_p(nth(0, tail(bs)), uid_str))) {
                        if al_truthy(&(xar_stat_rec_reg_p(nth(1, tail(bs)), uid_str, 448))) {
                            xar_stat_rec_reg_p(nth(2, tail(bs)), uid_str, 384)
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        } else {
            xar_cache_check_owners_slow(cache_dir, entry, sidecar)
        };
        if (!al_truthy(&(own_ok))) {
            None
        } else {
            let sr = xar_try_mmap_file(sidecar);
            if (head(sr).is_none() || (!(st_sha == sys_lstat(sidecar)))) {
                None
            } else {
                let want = xar_trim(tail(sr));
                if (!al_truthy(&(xar_hex64_p(want)))) {
                    None
                } else {
                    let br = xar_try_mmap_file(entry);
                    if (head(br).is_none() || (!(st_bin == sys_lstat(entry)))) {
                        None
                    } else if (want == xar_sha256_hex(tail(br))) {
                        cons(true, entry)
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Build the argv list for invoking the alien CLI to compile a script with all safety, typecheck, and optimization flags.
pub fn xar_build_alien_cmd(cli: String, compiler: String, lib_dir: Val, opts: XarOpts, script_path: String, out_bin: String) -> XarStrlist {
    let p0 = vec![cli, "--compiler", compiler];
    let p1 = (if (!lib_dir.is_none()) { append(p0, vec!["--lib-dir", lib_dir]) } else { p0 });
    let p2 = (if al_truthy(&(al_map_get_or(opts, "o2", None))) { append(p1, vec!["-O2"]) } else { p1 });
    let p3 = (if al_truthy(&(al_map_get_or(opts, "no-typecheck", None))) { append(p2, vec!["--no-typecheck"]) } else { (if al_truthy(&(al_map_get_or(opts, "strict-types", None))) { append(p2, vec!["--strict-types"]) } else { p2 }) });
    let caps = al_map_get_or(opts, "caps", None);
    let p4 = (if (!caps.is_none()) { append(p3, vec!["--caps", caps]) } else { p3 });
    let p5 = if al_truthy(&(al_map_get_or(opts, "check-contracts", None))) {
        append(p4, vec!["--check-contracts"])
    } else {
        p4
    };
    let p6 = (if al_truthy(&(al_map_get_or(opts, "fast", None))) { append(p5, vec!["--fast"]) } else { p5 });
    let p7 = if al_truthy(&(al_map_get_or(opts, "shake", None))) {
        append(p6, vec!["--shake"])
    } else {
        p6
    };
    let safe_script = if (al_truthy(&(xar_starts_with_dash_p(script_path))) &&
            (xar_last_slash(script_path, al_wrap((script_path.len() - 1))) < 0)) {
        concat("./", script_path)
    } else {
        script_path
    };
    append(p7, vec!["--file", safe_script, "--bin", out_bin])
}

/// Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err).
// !caps: !exec
pub fn xar_compile_to_bin(cli: String, compiler: String, lib_dir: Val, opts: XarOpts, script_path: String, out_bin: String) -> XarVecres {
    let cmd = xar_build_alien_cmd(cli, compiler, lib_dir, opts, script_path, out_bin);
    let argv = xar_shell_argv(append(vec!["exec \"$@\"", "_"], cmd));
    let ex = sys_exec(argv, "");
    let rc = nth(0, ex);
    let out = nth(1, ex);
    let err = nth(2, ex);
    if (rc == 0) {
        vec![sym("ok"), None]
    } else {
        vec![sym("err"), xar_norm_rc(rc), out, err]
    }
}

/// Enforce an exact permission mode on a staged regular file and re-verify via sys-lstat after chmod.
// !caps: (!fs-ro !exec)
pub fn xar_ensure_file_mode(path: String, want_mode: i64, oct_str: String) -> bool {
    let st = sys_lstat(path);
    if (!al_truthy(&(xar_reg_stat_p(st)))) {
        None
    } else if ((nth(2, st) & 4095) == want_mode) {
        true
    } else if (!(nth(0, sys_exec(vec!["chmod", "--", oct_str, path], "")) == 0)) {
        None
    } else {
        let st2 = sys_lstat(path);
        (if al_truthy(&(xar_reg_stat_p(st2))) { ((nth(2, st2) & 4095) == want_mode) } else { None })
    }
}

/// Best-effort atomically write a mode-0600 speculative hint file inside stage-dir and rename it into cache-dir.
// !caps: (!fs !exec !try)
pub fn xar_publish_hint_in_stage(stage_dir: String, cache_dir: String, hint_key: Val, full_key: String) -> Val {
    if (hint_key.is_none() || (hint_key.len() == 0)) {
        None
    } else {
        let staged_hint = xar_path_join(stage_dir, "script.hint");
        let hint_path = xar_path_join(cache_dir, concat(".hint-", hint_key));
        let wh = xa_try(
            (|| {
                bytes_write_file(concat(full_key, "\n"), staged_hint, 384)
            })
        );
        if (al_eq(al_vec_get_or(wh, 0, sym("err")), sym("ok")) &&
            al_truthy(&(xar_ensure_file_mode(staged_hint, 384, "00600")))) {
            let _r = xa_try(
                (|| {
                    sys_rename(staged_hint, hint_path)
                })
            );
            None
        } else {
            None
        }
    }
}

/// Best-effort atomically refresh a missing or stale mode-0600 speculative hint file inside cache-dir without forking.
// !caps: (!io !fs !try)
pub fn xar_refresh_hint_best_effort(cache_dir: String, hint_key: Val, full_key: String) -> Val {
    if (hint_key.is_none() || (hint_key.len() == 0)) {
        None
    } else {
        let hint_path = xar_path_join(cache_dir, concat(".hint-", hint_key));
        let tmp_path = xar_path_join(cache_dir, concat(".tmp.hint-", sys_time_ns().to_string()));
        let wh = xa_try(
            (|| {
                bytes_write_file(concat(full_key, "\n"), tmp_path, 384)
            })
        );
        if al_eq(al_vec_get_or(wh, 0, sym("err")), sym("ok")) {
            let st = sys_lstat(tmp_path);
            if (al_truthy(&(xar_reg_stat_p(st))) && ((nth(2, st) & 4095) == 384)) {
                let rn = xa_try(
                    (|| {
                        sys_rename(tmp_path, hint_path)
                    })
                );
                if (al_eq(al_vec_get_or(rn, 0, sym("err")), sym("ok")) && al_truthy(&(al_vec_get_or(rn, 1, None)))) {
                    None
                } else {
                    let _u = xa_try(
                        (|| {
                            sys_unlink(tmp_path)
                        })
                    );
                    None
                }
            } else {
                let _u = xa_try(
                    (|| {
                        sys_unlink(tmp_path)
                    })
                );
                None
            }
        } else {
            None
        }
    }
}

/// True when the script and every transitively imported module still hash to key after compilation, proving the
/// compiler read the exact sources the key covers (a concurrent edit must never be cached under the old key).
// local
// !caps: (!fs-ro !try)
fn xar_sources_still_match_p(key: String, opts: XarOpts, tool_fp: String, script_path: String, lib_dir: Val) -> bool {
    let dr = xar_collect_script_deps(script_path, lib_dir);
    if al_truthy(&(head(dr))) {
        (xar_compute_cache_key(
            opts,
            tool_fp,
            al_vec_get_or(tail(dr), 0, ""),
            al_vec_get_or(tail(dr), 1, None)
        ) == key)
    } else {
        None
    }
}

/// Push the path of each resolved module file onto acc.
// local
fn xar_stamp_mod_paths(mods: Vec<XarVecres>, acc: XarStrlist) -> XarStrlist {
    if mods.is_none() {
        acc
    } else {
        xar_stamp_mod_paths(tail(mods), cons(al_vec_get_or(head(mods), 1, ""), acc))
    }
}

/// Kernel identity stamps (dev, inode, size, and mtime and ctime in ns) of every file a compile reads, the script and
/// each transitively resolved module, or nil when the sources or their metadata cannot be read. Any write updates
/// ctime, which no user call can set back (a rename-over save also changes the inode), so equal stamps before and
/// after a compile prove no source changed in between, even an edit undone before the content re-hash (an A-B-A edit
/// that a content check alone would miss): such a compile is retried on the new sources. Directories are not stamped:
/// unrelated files coming and going in a busy script directory such as /tmp must not force recompiles.
// local
// !caps: (!fs-ro !exec !try)
fn xar_source_stamps(script_path: String, lib_dir: Val) -> Val {
    let dr = xar_collect_script_deps(script_path, lib_dir);
    if (!al_truthy(&(head(dr)))) {
        None
    } else {
        let sr = xar_stat_batch(true, xar_stamp_mod_paths(al_vec_get_or(tail(dr), 1, None), vec![script_path]));
        if al_truthy(&(head(sr))) {
            xar_stamp_fps(tail(sr), None)
        } else {
            None
        }
    }
}

/// The fingerprint field of each stat record, in order.
// local
fn xar_stamp_fps(recs: Val, acc: XarStrlist) -> XarStrlist {
    if recs.is_none() {
        reverse(acc)
    } else {
        xar_stamp_fps(tail(recs), cons(al_at(head(recs), 3), acc))
    }
}

/// Create directory `dir` below a private staging directory unless it already exists; true when it is a directory.
// local
// !caps: (!fs !try)
fn xar_snap_mkdir(dir: String) -> bool {
    al_or(
        xar_dir_stat_p(xar_try_lstat(dir)),
        || {
            let _r = xa_try(
                (|| {
                    sys_mkdir(dir)
                })
            );
            xar_dir_stat_p(xar_try_lstat(dir))
        }
    )
}

/// Write the source bytes `txt` to the new mode-0600 file `path`; true on success.
// local
// !caps: (!fs !try)
fn xar_snap_write(path: String, txt: String) -> bool {
    al_eq(al_vec_get_or(xa_try(
        (|| {
            bytes_write_file(txt, path, 384)
        })
    ), 0, sym("err")), sym("ok"))
}

/// Snapshot path of the module with name segments `segs` below `dir` (`a.b.c` -> dir/a/b/c.aln), creating its
/// directories; nil when one cannot be created.
// local
// !caps: (!fs !try)
fn xar_snap_mod_path(dir: String, segs: XarStrlist) -> Val {
    if segs.is_none() {
        None
    } else if tail(segs).is_none() {
        xar_path_join(dir, concat(head(segs), ".aln"))
    } else {
        let sub = xar_path_join(dir, head(segs));
        if al_truthy(&(xar_snap_mkdir(sub))) {
            xar_snap_mod_path(sub, tail(segs))
        } else {
            None
        }
    }
}

/// Write each resolved module's bytes at its module path below `root`; nil, or the error.
// local
// !caps: (!fs !try)
fn xar_snap_write_mods(root: String, mods: Vec<XarVecres>) -> Val {
    if mods.is_none() {
        None
    } else {
        let name = al_vec_get_or(head(mods), 0, "");
        let path = xar_snap_mod_path(root, xar_split_mod_segs(name));
        if path.is_none() {
            concat("cannot stage module ", name)
        } else if (!(al_truthy(&(xar_snap_write(path, al_vec_get_or(head(mods), 2, "")))))) {
            concat("cannot stage module file ", path)
        } else {
            xar_snap_write_mods(root, tail(mods))
        }
    }
}

/// Write the compile snapshot into stage-dir/src: the script bytes `src` as `0-entry.aln` (a name no module path
/// segment can take) and each resolved module (`mods`) at its module path, the exact bytes the cache key hashes. The
/// compiler then resolves every import inside this private directory first, so no symlink retarget, module created in
/// the script's directory (shadowing a --lib-dir module) or edit of a user file can change what it compiles. Returns
/// (t . entry-path) or (nil . error).
// local
// !caps: (!fs !try)
fn xar_write_snapshot(stage_dir: String, src: String, mods: Vec<XarVecres>) -> XarResult {
    let root = xar_path_join(stage_dir, "src");
    if (!al_truthy(&(xar_snap_mkdir(root)))) {
        cons(None, concat("cannot create compile snapshot directory ", root))
    } else {
        let err = xar_snap_write_mods(root, mods);
        let entry = xar_path_join(root, "0-entry.aln");
        if (!err.is_none()) {
            cons(None, err)
        } else if (!(al_truthy(&(xar_snap_write(entry, src))))) {
            cons(None, concat("cannot stage script file ", entry))
        } else {
            cons(true, entry)
        }
    }
}

/// True for cache-dir temporaries that only a killed alien-run leaves behind (staging dirs, hint and owner temps).
// local
fn xar_stale_temp_name_p(name: String) -> bool {
    if (name.len() > 5) {
        if al_truthy(&(string_eq_at(name, 0, ".tmp."))) {
            al_or(
                string_eq_at(name, 5, "stage."),
                || al_or(string_eq_at(name, 5, "hint-"), || string_eq_at(name, 5, "owner."))
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Remove listed alien-run temporaries whose mtime is over a day older than now-sec (no live compile runs that long).
// local
// !caps: (!fs !exec !try)
fn xar_sweep_stale_loop(cache_dir: String, names: XarStrlist, now_sec: i64) -> Val {
    if names.is_none() {
        None
    } else {
        let nm = head(names);
        if (!al_truthy(&(xar_stale_temp_name_p(nm)))) {
            xar_sweep_stale_loop(cache_dir, tail(names), now_sec)
        } else {
            let p = xar_path_join(cache_dir, nm);
            let st = xar_try_lstat(p);
            if (st.is_none() || (!((nth(1, st) + 86400) < now_sec))) {
                xar_sweep_stale_loop(cache_dir, tail(names), now_sec)
            } else if al_truthy(&(xar_dir_stat_p(st))) {
                xar_rm_temp_dir(p);
                xar_sweep_stale_loop(cache_dir, tail(names), now_sec)
            } else {
                let _u = xa_try(
                    (|| {
                        sys_unlink(p)
                    })
                );
                xar_sweep_stale_loop(cache_dir, tail(names), now_sec)
            }
        }
    }
}

/// Best-effort sweep of day-old temporaries left in cache-dir by runs killed mid-compile, timed by the fresh stage dir.
// local
// !caps: (!fs !exec !try)
fn xar_sweep_stale_temps(cache_dir: String, stage_dir: String) -> Val {
    let st = xar_try_lstat(stage_dir);
    let r = xa_try(
        (|| {
            sys_readdir(cache_dir)
        })
    );
    if (al_truthy(&(xar_dir_stat_p(st))) && al_eq(al_vec_get_or(r, 0, sym("err")), sym("ok"))) {
        xar_sweep_stale_loop(cache_dir, al_vec_get_or(r, 1, None), nth(1, st))
    } else {
        None
    }
}

/// Compile a snapshot of exactly the script and module bytes `key` hashes (`src`, `mods`, see xar-write-snapshot) into a
/// private staging directory inside cache-dir and atomically publish sidecar, binary, and optional hint, so the binary
/// cached under `key` is always built from the sources `key` names. Returns #(changed) without publishing when a user
/// source changed while compiling (its content no longer hashes to key, or its stamps moved or could not be read, see
/// xar-source-stamps), so the caller re-hashes and compiles the new sources.
// !caps: (!fs !exec !try)
pub fn xar_cache_compile_store(cache_dir: String, key: String, hint_key: Val, cli: String, compiler: String, lib_dir: Val, opts: XarOpts, script_path: String, tool_fp: String, src: String, mods: Vec<XarVecres>) -> XarVecres {
    xar_let_ok_with(
        e(vec![sym("sys-err"), e]),
        (stage_dir(xar_mktemp_dir_in(cache_dir, ".tmp.stage")))(),
        {
            let _sw = xar_sweep_stale_temps(cache_dir, stage_dir);
            let staged_bin = xar_path_join(stage_dir, "script");
            let staged_sha = xar_path_join(stage_dir, "script.sha256");
            let entry = xar_path_join(cache_dir, concat("script-", key));
            let sidecar = concat(entry, ".sha256");
            let stamps = xar_source_stamps(script_path, lib_dir);
            let snap = xar_write_snapshot(stage_dir, src, mods);
            let cres = if al_truthy(&(head(snap))) {
                xar_compile_to_bin(cli, compiler, lib_dir, opts, tail(snap), staged_bin)
            } else {
                vec![sym("sys-err"), tail(snap)]
            };
            if (!(al_eq(al_vec_get_or(cres, 0, sym("err")), sym("ok")))) {
                xar_rm_temp_dir(stage_dir);
                cres
            } else if (!((!stamps.is_none()) &&
                al_truthy(&(xar_sources_still_match_p(key, opts, tool_fp, script_path, lib_dir))) &&
                (xar_source_stamps(script_path, lib_dir) == stamps))) {
                xar_rm_temp_dir(stage_dir);
                vec![sym("changed"), None]
            } else {
                xar_cache_publish_staged(stage_dir, staged_bin, staged_sha, entry, sidecar, cache_dir, hint_key, key)
            }
        }
    )
}

/// Verify the staged binary, write its mode-0600 SHA-256 sidecar, and publish sidecar, binary, and hint by atomic renames.
// local
// !caps: (!fs !exec !try)
fn xar_cache_publish_staged(stage_dir: String, staged_bin: String, staged_sha: String, entry: String, sidecar: String, cache_dir: String, hint_key: Val, key: String) -> XarVecres {
    if (!al_truthy(&(xar_regular_file_p(staged_bin)))) {
        xar_rm_temp_dir(stage_dir);
        vec![sym("sys-err"), "compiler succeeded but produced no binary"]
    } else if (!(al_truthy(&(xar_ensure_file_mode(staged_bin, 448, "0700"))))) {
        xar_rm_temp_dir(stage_dir);
        vec![sym("sys-err"), "failed to chmod 0700 staged script binary"]
    } else {
        let br = xar_try_mmap_file(staged_bin);
        if head(br).is_none() {
            xar_rm_temp_dir(stage_dir);
            vec![sym("sys-err"), tail(br)]
        } else {
            let bsha = xar_sha256_hex(tail(br));
            let wr = xa_try(
                (|| {
                    bytes_write_file(concat(bsha, "\n"), staged_sha, 384)
                })
            );
            if (!(al_eq(al_vec_get_or(wr, 0, sym("err")), sym("ok")))) {
                xar_rm_temp_dir(stage_dir);
                vec![sym("sys-err"), "failed to write cache sha256 sidecar"]
            } else if (!(al_truthy(&(xar_ensure_file_mode(staged_sha, 384, "0600"))))) {
                xar_rm_temp_dir(stage_dir);
                vec![sym("sys-err"), "failed to chmod 0600 cache sha256 sidecar"]
            } else if (!(al_truthy(&(sys_rename(staged_sha, sidecar))))) {
                xar_rm_temp_dir(stage_dir);
                vec![sym("sys-err"), "failed to publish cache sha256 sidecar"]
            } else if (!(al_truthy(&(sys_rename(staged_bin, entry))))) {
                xar_rm_temp_dir(stage_dir);
                vec![sym("sys-err"), "failed to publish cached script binary"]
            } else {
                xar_publish_hint_in_stage(stage_dir, cache_dir, hint_key, key);
                xar_rm_temp_dir(stage_dir);
                vec![sym("ok"), entry]
            }
        }
    }
}

/// Shield an executable path containing '=' from env's NAME=VALUE argument parser.
// local
// !caps: (!fs-ro !try)
fn xar_equals_safe_argv(exe: String, args: XarStrlist) -> XarStrlist {
    let nice_bin = (if (al_truthy(&(xar_regular_file_p("/usr/bin/nice"))) &&
        al_truthy(&(xar_executable_p("/usr/bin/nice")))) { "/usr/bin/nice" } else { (if (al_truthy(&(xar_regular_file_p("/bin/nice"))) && al_truthy(&(xar_executable_p("/bin/nice")))) { "/bin/nice" } else { None }) });
    if al_truthy(&(nice_bin)) {
        cons(nice_bin, cons("-n", cons("0", cons("--", cons(exe, args)))))
    } else {
        cons("/bin/sh", cons("-c", cons("exec -- \"$@\"", cons("_", cons(exe, args)))))
    }
}

/// Resolve the source label and launch the compiled script without interpreting its path or modifying its options.
// !caps: (!fs-ro !try)
pub fn xar_build_exec_argv(bin_path: String, script_path: String, script_args: XarStrlist) -> XarStrlist {
    let abs_script = xar_realpath(script_path);
    let have_script = ((!abs_script.is_none()) && (!al_truthy(&(xar_has_bad_ctrl_p(abs_script)))));
    let safe_bin = (if al_truthy(&(xar_abs_path_p(bin_path))) { bin_path } else { concat("./", bin_path) });
    let env_bin = (if al_truthy(&(xar_regular_file_p("/usr/bin/env"))) { "/usr/bin/env" } else { (if al_truthy(&(xar_regular_file_p("/bin/env"))) { "/bin/env" } else { None }) });
    let env_cmd = if (al_truthy(&(env_bin)) && (string_find(safe_bin, "=", 0) >= 0)) {
        xar_equals_safe_argv(safe_bin, script_args)
    } else {
        cons(safe_bin, script_args)
    };
    if (al_truthy(&(have_script)) && al_truthy(&(env_bin))) {
        cons(env_bin, cons("--", cons(concat("ALIEN_SCRIPT_PATH=", abs_script), env_cmd)))
    } else if al_truthy(&(have_script)) {
        cons(
            "/bin/sh",
            cons(
                "-c",
                cons(
                    "ALIEN_SCRIPT_PATH=\"$1\"; export ALIEN_SCRIPT_PATH; shift; exec -- \"$@\"",
                    cons("_", cons(abs_script, cons(safe_bin, script_args)))
                )
            )
        )
    } else if al_truthy(&(env_bin)) {
        cons(env_bin, cons("-u", cons("ALIEN_SCRIPT_PATH", cons("--", env_cmd))))
    } else {
        cons(
            "/bin/sh",
            cons("-c", cons("unset ALIEN_SCRIPT_PATH; exec -- \"$@\"", cons("_", cons(safe_bin, script_args))))
        )
    }
}

/// Execute a compiled script binary with verbatim forwarded arguments and ALIEN_SCRIPT_PATH, relaying stdout/stderr and exit code.
// !caps: (!io !fs-ro !exec !try)
pub fn xar_run_compiled(bin_path: String, script_path: String, script_args: XarStrlist) -> i64 {
    let cmd = xar_build_exec_argv(bin_path, script_path, script_args);
    let ex = sys_exec(cmd, "");
    let rc = nth(0, ex);
    let out = nth(1, ex);
    let err = nth(2, ex);
    xar_forward_io(out, err);
    xar_norm_rc(rc)
}

/// Emit compiler diagnostics on failed script compilation and return its normalized exit code.
// !caps: (!io !fs-ro !exec !try)
pub fn xar_report_compile_fail(cres: XarVecres) -> i64 {
    let rc = al_vec_get_or(cres, 1, 1);
    let out = al_vec_get_or(cres, 2, "");
    let err = al_vec_get_or(cres, 3, "");
    xar_forward_io(out, err);
    if (rc == 0) {
        1
    } else {
        rc
    }
}

/// Entrypoint diagnostic for --no-cache runs, which compile without alien-run's import resolver: when that resolver
/// fails, only the import-independent cases are diagnosed and the compiler still reports the real error.
// local
// !caps: (!fs-ro !try)
fn xar_no_cache_entry_diagnostic(script_path: String, lib_dir: Val) -> Val {
    let dr = xar_collect_script_deps(script_path, lib_dir);
    if al_truthy(&(head(dr))) {
        xar_entry_diagnostic(
            script_path,
            al_vec_get_or(tail(dr), 0, ""),
            al_vec_get_or(tail(dr), 1, None),
            true
        )
    } else {
        let sr = xar_try_read_file(script_path);
        if al_truthy(&(head(sr))) {
            xar_entry_diagnostic(script_path, tail(sr), None, None)
        } else {
            None
        }
    }
}

/// Execute a script in --no-cache mode inside a private temp directory that is always removed after execution.
// !caps: (!io !fs !exec !try)
pub fn xar_run_no_cache(opts: XarOpts, cli: String, compiler: String, lib_dir: Val) -> i64 {
    let script_path = al_map_get_or(opts, "script", "");
    let script_args = al_map_get_or(opts, "script-args", None);
    let diag = xar_no_cache_entry_diagnostic(script_path, lib_dir);
    if (!diag.is_none()) {
        xar_err(diag, 1)
    } else {
        xar_let_ok_with(
            e(xar_err(e, 1)),
            tmp_dir(xar_mktemp_dir("alien-run"))(),
            {
                let tmp_bin = xar_path_join(tmp_dir, "script");
                let cres = xar_compile_to_bin(cli, compiler, lib_dir, opts, script_path, tmp_bin);
                if (!(al_eq(al_vec_get_or(cres, 0, sym("err")), sym("ok")))) {
                    xar_rm_temp_dir(tmp_dir);
                    xar_report_compile_fail(cres)
                } else {
                    let rc = xar_run_compiled(tmp_bin, script_path, script_args);
                    xar_rm_temp_dir(tmp_dir);
                    rc
                }
            }
        )
    }
}

/// Compute the candidate raw cache directory path without creating or mutating anything, for single-stat warm-hit probing.
// !caps: !exec
pub fn xar_pick_fast_cache_dir(explicit: Val, repo_root: Val, proc_env: Val, proc_st: XarVecres) -> Val {
    if (!explicit.is_none()) {
        explicit
    } else {
        let env_c = xar_getenv(proc_env, "ALIEN_SCRIPT_CACHE");
        if ((!env_c.is_none()) && (env_c.len() > 0)) {
            env_c
        } else if (!repo_root.is_none()) {
            xar_path_join(xar_path_join(repo_root, ".build_cache"), "scripts")
        } else if (al_truthy(&(al_vec_get_or(proc_st, 0, None))) &&
            (!((al_vec_get_or(proc_st, 1, None)).is_none()))) {
            let td_raw = xar_getenv(proc_env, "TMPDIR");
            let td = (if ((!td_raw.is_none()) && (td_raw.len() > 0)) { td_raw } else { "/tmp" });
            concat(td, "/alien-script-cache-", al_vec_get_or(proc_st, 1, ""))
        } else {
            None
        }
    }
}

/// Compute the speculative hint key for (opts, compiler, cli, src, mods) using zero-fork sys-lstat on canonical tool paths.
// !caps: (!fs-ro !try)
pub fn xar_make_hint_key(opts: XarOpts, compiler: String, cli: String, src: String, mods: Vec<XarVecres>) -> Val {
    let rp1 = xar_realpath(compiler);
    let rp2 = xar_realpath(cli);
    if (rp1.is_none() || rp2.is_none()) {
        None
    } else {
        let st1 = sys_lstat(rp1);
        let st2 = sys_lstat(rp2);
        if (al_truthy(&(xar_reg_stat_p(st1))) && al_truthy(&(xar_reg_stat_p(st2)))) {
            xar_compute_hint_key(opts, rp1, st1, rp2, st2, src, mods)
        } else {
            None
        }
    }
}

/// Read an untrusted speculative 64-hex hint key from canon-dir/.hint-<hkey> when it is a small 0600 regular file.
// !caps: (!fs-ro !try)
pub fn xar_read_valid_hint_key(canon_dir: String, hkey: String) -> Val {
    let hpath = xar_path_join(canon_dir, concat(".hint-", hkey));
    let st_h = sys_lstat(hpath);
    if (!(al_truthy(&(xar_reg_stat_p(st_h))) && ((nth(2, st_h) & 4095) == 384) && (nth(0, st_h) <= 128))) {
        None
    } else {
        let hr = xar_try_mmap_file(hpath);
        if head(hr).is_none() {
            None
        } else {
            let cand_key = xar_trim(tail(hr));
            if al_truthy(&(xar_hex64_p(cand_key))) {
                cand_key
            } else {
                None
            }
        }
    }
}

/// Return `(cons canon-path lstat-tuple)` avoiding redundant ancestor `xar-realpath` walks when `p` is already clean & non-symlink.
// local
// !caps: (!fs-ro !try)
fn xar_fast_canon_reg(p: String) -> Val {
    let st0 = (if al_truthy(&(xar_abs_clean_p(p))) { sys_lstat(p) } else { None });
    if al_truthy(&(xar_reg_stat_p(st0))) {
        cons(p, st0)
    } else {
        let rp = xar_realpath(p);
        if rp.is_none() {
            None
        } else {
            let st = sys_lstat(rp);
            if al_truthy(&(xar_reg_stat_p(st))) {
                cons(rp, st)
            } else {
                None
            }
        }
    }
}

/// Execute the single combined stat check + sentinel/sidecar/binary mmap verification for a speculative warm-hit candidate.
// !caps: (!fs-ro !exec !try)
pub fn xar_verify_fast_warm_entry(canon_dir: String, st_dir0: Val, sent: String, st_sent: Val, rp_comp: String, st_c1: Val, rp_cli: String, st_c2: Val, cand_key: String, opts: XarOpts, body_sha: String, uid_str: String) -> XarTagresult {
    let entry = xar_path_join(canon_dir, concat("script-", cand_key));
    let sidecar = concat(entry, ".sha256");
    let st_bin = sys_lstat(entry);
    let st_sha = sys_lstat(sidecar);
    if (!(al_truthy(&(xar_reg_stat_p(st_bin))) &&
        ((nth(2, st_bin) & 4095) == 448) &&
        al_truthy(&(xar_reg_stat_p(st_sha))) &&
        ((nth(2, st_sha) & 4095) == 384))) {
        cons(sym("miss"), None)
    } else {
        let bs = xar_stat_batch(None, vec![canon_dir, sent, rp_comp, rp_cli, entry, sidecar]);
        if head(bs).is_none() {
            cons(sym("miss"), None)
        } else {
            let recs = tail(bs);
            let r_dir = nth(0, recs);
            let r_sent = nth(1, recs);
            let r_comp = nth(2, recs);
            let r_cli = nth(3, recs);
            let r_bin = nth(4, recs);
            let r_sha = nth(5, recs);
            if (!(al_truthy(&(xar_stat_rec_dir_0700_p(r_dir, uid_str))) &&
                al_truthy(&(xar_stat_rec_reg_p(r_sent, uid_str, 384))) &&
                al_truthy(&(xar_stat_rec_any_reg_p(r_comp))) &&
                al_truthy(&(xar_stat_rec_any_reg_p(r_cli))) &&
                al_truthy(&(xar_stat_rec_reg_p(r_bin, uid_str, 448))) &&
                al_truthy(&(xar_stat_rec_reg_p(r_sha, uid_str, 384))))) {
                cons(sym("miss"), None)
            } else {
                let tool_fp = concat(rp_comp, ":", al_at(r_comp, 3), "\n", rp_cli, ":", al_at(r_cli, 3));
                let real_key = xar_compute_cache_key_sha(opts, tool_fp, body_sha);
                if (!(real_key == cand_key)) {
                    cons(sym("miss"), None)
                } else {
                    let sent_r = xar_try_mmap_file(sent);
                    let sr = xar_try_mmap_file(sidecar);
                    let br = xar_try_mmap_file(entry);
                    if (al_truthy(&(head(sent_r))) &&
                        (st_sent == sys_lstat(sent)) &&
                        (xar_trim(tail(sent_r)) == uid_str) &&
                        al_truthy(&(head(sr))) &&
                        (st_sha == sys_lstat(sidecar)) &&
                        al_truthy(&(xar_hex64_p(xar_trim(tail(sr))))) &&
                        al_truthy(&(head(br))) &&
                        (st_bin == sys_lstat(entry)) &&
                        (st_c1 == sys_lstat(rp_comp)) &&
                        (st_c2 == sys_lstat(rp_cli)) &&
                        (st_dir0 == sys_lstat(canon_dir)) &&
                        (xar_trim(tail(sr)) == xar_sha256_hex(tail(br)))) {
                        cons(sym("hit"), entry)
                    } else {
                        cons(sym("miss"), None)
                    }
                }
            }
        }
    }
}

/// Attempt a single-stat warm cache hit verifying cache-dir, sentinel (nlink=1), compiler/cli (dev/ino/ctime), entry (nlink=1), sidecar (nlink=1), and SHA-256.
/// Returns ('hit . bin-path), ('sec . err-msg), or ('miss . nil).
// !caps: (!fs-ro !exec !try)
pub fn xar_try_fast_warm_hit(raw_dir: Val, opts: XarOpts, compiler: String, cli: String, src: String, mods: Vec<XarVecres>, proc_env: Val, proc_st: XarVecres, mnts: Val) -> XarTagresult {
    if (raw_dir.is_none() || (raw_dir.len() == 0) || al_truthy(&(xar_has_bad_ctrl_p(raw_dir)))) {
        cons(sym("miss"), None)
    } else {
        let shit = xar_path_symlink_hit(raw_dir, proc_env);
        if (!shit.is_none()) {
            cons(sym("sec"), concat("Security error: refusing symlinked cache directory: ", shit))
        } else if (!(al_truthy(&(al_vec_get_or(proc_st, 2, None))))) {
            cons(sym("miss"), None)
        } else {
            let uid_str = al_vec_get_or(proc_st, 1, "");
            let clean = xar_strip_trailing_slashes(raw_dir, raw_dir.len());
            let st_dir0 = sys_lstat(clean);
            if (!(al_truthy(&(xar_dir_stat_p(st_dir0))) && ((nth(2, st_dir0) & 4095) == 448))) {
                cons(sym("miss"), None)
            } else {
                let canon_dir = (if al_truthy(&(xar_abs_clean_p(clean))) { clean } else { xar_realpath(clean) });
                if (canon_dir.is_none() || (!(al_truthy(&(xar_posix_dac_mount_p(mnts, canon_dir)))))) {
                    cons(sym("miss"), None)
                } else {
                    let sent = xar_path_join(canon_dir, ".alien-run-v2-owner");
                    let st_sent = sys_lstat(sent);
                    let c1 = if (al_truthy(&(xar_reg_stat_p(st_sent))) && ((nth(2, st_sent) & 4095) == 384)) {
                        xar_fast_canon_reg(compiler)
                    } else {
                        None
                    };
                    let c2 = (if (!c1.is_none()) { xar_fast_canon_reg(cli) } else { None });
                    if c2.is_none() {
                        cons(sym("miss"), None)
                    } else {
                        let rp_comp = head(c1);
                        let st_c1 = tail(c1);
                        let rp_cli = head(c2);
                        let st_c2 = tail(c2);
                        let body_sha = xar_build_key_body_sha(src, mods);
                        let hkey = xar_compute_hint_key_sha(opts, rp_comp, st_c1, rp_cli, st_c2, body_sha);
                        let cand_key = xar_read_valid_hint_key(canon_dir, hkey);
                        if cand_key.is_none() {
                            cons(sym("miss"), None)
                        } else {
                            xar_verify_fast_warm_entry(canon_dir, st_dir0, sent, st_sent, rp_comp, st_c1, rp_cli, st_c2, cand_key, opts, body_sha, uid_str)
                        }
                    }
                }
            }
        }
    }
}

/// Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it.
// !caps: (!io !fs !exec !try)
pub fn xar_run_cached(opts: XarOpts, cli: String, compiler: String, lib_dir: Val, repo_root: Val, proc_env: Val, proc_st: XarVecres, mnts: Val) -> i64 {
    xar_run_cached_try(opts, cli, compiler, lib_dir, repo_root, proc_env, proc_st, mnts, 1)
}

/// One cached-mode attempt; re-hashes and recompiles (at most 3 attempts) when a source changed during compilation.
// local
// !caps: (!io !fs !exec !try)
fn xar_run_cached_try(opts: XarOpts, cli: String, compiler: String, lib_dir: Val, repo_root: Val, proc_env: Val, proc_st: XarVecres, mnts: Val, attempt: i64) -> i64 {
    let script_path = al_map_get_or(opts, "script", "");
    let script_args = al_map_get_or(opts, "script-args", None);
    let build_only = al_map_get_or(opts, "build-only", None);
    xar_let_ok_with(
        e(xar_err(e, 1)),
        (deps(xar_collect_script_deps(script_path, lib_dir)))(),
        {
            let src = al_vec_get_or(deps, 0, "");
            let mods = al_vec_get_or(deps, 1, None);
            let raw_cdir = xar_pick_fast_cache_dir(al_map_get_or(opts, "cache-dir", None), repo_root, proc_env, proc_st);
            let fast = xar_try_fast_warm_hit(raw_cdir, opts, compiler, cli, src, mods, proc_env, proc_st, mnts);
            if al_eq(head(fast), sym("sec")) {
                xar_err(tail(fast), 1)
            } else if al_eq(head(fast), sym("hit")) {
                let bin_path = tail(fast);
                if al_truthy(&(build_only)) {
                    print(bin_path);
                    0
                } else {
                    xar_run_compiled(bin_path, script_path, script_args)
                }
            } else {
                xar_let_ok_with(
                    e(xar_err(e, 1)),
                    (cache_dir(xar_resolve_cache_dir(al_map_get_or(opts, "cache-dir", None), repo_root, proc_env, proc_st, mnts)))(tool_fp(xar_stat_fingerprint(compiler, cli))),
                    {
                        let key = xar_compute_cache_key(opts, tool_fp, src, mods);
                        let hkey = xar_make_hint_key(opts, compiler, cli, src, mods);
                        let hit = xar_cache_check(cache_dir, key, proc_st, mnts);
                        if (!hit.is_none()) {
                            let bin_path = tail(hit);
                            xar_refresh_hint_best_effort(cache_dir, hkey, key);
                            if al_truthy(&(build_only)) {
                                print(bin_path);
                                0
                            } else {
                                xar_run_compiled(bin_path, script_path, script_args)
                            }
                        } else {
                            let diag = xar_entry_diagnostic(script_path, src, mods, true);
                            if (!diag.is_none()) {
                                xar_err(diag, 1)
                            } else {
                                let sres = xar_cache_compile_store(cache_dir, key, hkey, cli, compiler, lib_dir, opts, script_path, tool_fp, src, mods);
                                if al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("ok")) {
                                    let bin_path = al_vec_get_or(sres, 1, "");
                                    if al_truthy(&(build_only)) {
                                        print(bin_path);
                                        0
                                    } else {
                                        xar_run_compiled(bin_path, script_path, script_args)
                                    }
                                } else if al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("err")) {
                                    xar_report_compile_fail(sres)
                                } else if (al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("changed")) && (attempt < 3)) {
                                    xar_run_cached_try(opts, cli, compiler, lib_dir, repo_root, proc_env, proc_st, mnts, al_wrap((attempt + 1)))
                                } else if al_eq(al_vec_get_or(sres, 0, sym("sys-err")), sym("changed")) {
                                    xar_err(
                                        concat("script or imported module sources kept changing during compilation (", attempt.to_string(), " attempts); refusing to cache a binary that does not match them"),
                                        1
                                    )
                                } else {
                                    xar_err(al_vec_get_or(sres, 1, "cache compile error"), 1)
                                }
                            }
                        }
                    }
                )
            }
        }
    )
}

/// Check whether a single capability token is one of the 9 supported static capability names.
pub fn xar_caps_name_ok_p(s: Val) -> Val {
    (
        (s == "io") ||
        (
            (s == "fs-ro") ||
            (
                (s == "fs-rw") ||
                (
                    (s == "fs") ||
                    ((s == "net") || ((s == "exec") || ((s == "actors") || ((s == "jit") || (s == "try")))))
                )
            )
        )
    )
}

/// Validate each comma-separated capability token inside a --caps specification.
pub fn xar_caps_parts_valid_loop(s: Val, n: Val, start: Val, i: Val) -> Val {
    if (i >= n) {
        xar_caps_name_ok_p((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if (al_at(s, i) == 44) {
        if al_truthy(&(xar_caps_name_ok_p((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))) {
            xar_caps_parts_valid_loop(s, n, al_wrap((i + 1)), al_wrap((i + 1)))
        } else {
            None
        }
    } else {
        xar_caps_parts_valid_loop(s, n, start, al_wrap((i + 1)))
    }
}

/// Accept none, all, *, empty string, or a comma-separated list of known capability names.
pub fn xar_caps_valid_p(s: Val) -> Val {
    if (s == "") {
        true
    } else {
        if (s == "none") {
            true
        } else {
            if (s == "all") {
                true
            } else {
                (if (s == "*") { true } else { xar_caps_parts_valid_loop(s, s.len(), 0, 0) })
            }
        }
    }
}

/// Print alien-run usage and option reference to stdout.
// !caps: !io
pub fn xar_print_help() -> i64 {
    print("Usage: alien-run [options] [--] <script.aln> [script-args...]");
    print("Options:");
    print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib from runner/CLI build/ parent)");
    print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or PATH)");
    print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or PATH)");
    print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)");
    print("  --caps <list>         Enforce static capability isolation at compile time (none, all, *, or comma list)");
    print("  --check-contracts     Enable runtime requires/ensures contract checks");
    print("  --fast                Use warm compile daemon when running (falls back to cold)");
    print("  --shake               Enable dead-code elimination for smaller cached binaries");
    print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)");
    print("  --no-cache            Bypass binary cache and compile into a private temp dir (also via ALIEN_SCRIPT_NO_CACHE=1)");
    print("  --no-typecheck        Skip offline static type checking for faster script launch");
    print("  --strict-types        Require explicit type annotations on all top-level defs and reject implicit any");
    print("  -O2, --O2, --o2       Compile script with -O2 optimization");
    print("  --gc-size <N>, --gc-thresh <N>  Tune alien-run's own runtime GC heap (and --self-test children); pass after <script.aln> to tune the script's heap");
    print("  --self-test           Run the built-in self-test suite");
    print("  -h, --help            Print usage and exit 0");
    0
}

/// Initialize the default CLI option map.
pub fn xar_default_opts() -> XarOpts {
    HashMap::new()
}

/// Consume a required string value for flag and continue parsing alien-run options.
pub fn xar_take_opt(flag: String, rest: XarStrlist, opts: XarOpts, key: String) -> XarResult {
    if rest.is_none() {
        cons(None, concat("missing value for ", flag))
    } else {
        xar_parse_args_loop(tail(rest), map_put(opts, key, head(rest)))
    }
}

/// Consume, lowercase, and validate a --caps argument before continuing option parsing.
pub fn xar_take_caps(rest: Val, opts: Val) -> Val {
    if rest.is_none() {
        cons(None, "missing value for --caps")
    } else {
        let v = string_downcase(head(rest));
        if al_truthy(&(xar_caps_valid_p(v))) {
            xar_parse_args_loop(tail(rest), map_put(opts, "caps", v))
        } else {
            cons(
                None,
                concat("invalid --caps value: ", head(rest), " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try)")
            )
        }
    }
}

/// Accumulate ASCII decimal digits in [0, 4294967296] without 61-bit fixnum wraparound or BigInt allocation.
// local
fn xar_gc_size_loop(s: String, i: i64, n: i64, acc: i64) -> bool {
    if (i >= n) {
        true
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            let d = al_wrap((c - 48));
            if ((acc > 429496729) || ((acc == 429496729) && (d > 6))) {
                None
            } else {
                xar_gc_size_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + d)))
            }
        } else {
            None
        }
    }
}

/// Return true when `s` is a non-empty unsigned decimal integer in 0..4294967296 (matching alien-runner and alien).
// local
fn xar_gc_size_ok_p(s: String) -> bool {
    let n = s.len();
    (if (n > 0) { xar_gc_size_loop(s, 0, n, 0) } else { None })
}

/// Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim.
pub fn xar_parse_args_loop(args: XarStrlist, opts: XarOpts) -> XarResult {
    if args.is_none() {
        cons(true, opts)
    } else {
        let a = head(args);
        let rest = tail(args);
        if (a == "--") {
            if rest.is_none() {
                cons(None, "missing <script.aln> after --")
            } else {
                cons(true, map_put(map_put(opts, "script", head(rest)), "script-args", tail(rest)))
            }
        } else if ((a == "-h") || (a == "--help")) {
            cons(true, map_put(opts, "help", true))
        } else if (a == "--self-test") {
            xar_parse_args_loop(rest, map_put(opts, "self-test", true))
        } else if (a == "--build-only") {
            xar_parse_args_loop(rest, map_put(opts, "build-only", true))
        } else if (a == "--no-cache") {
            xar_parse_args_loop(rest, map_put(opts, "no-cache", true))
        } else if (a == "--no-typecheck") {
            xar_parse_args_loop(rest, map_put(opts, "no-typecheck", true))
        } else if (a == "--strict-types") {
            xar_parse_args_loop(rest, map_put(opts, "strict-types", true))
        } else if ((a == "-O2") || (a == "--o2") || (a == "--O2")) {
            xar_parse_args_loop(rest, map_put(opts, "o2", true))
        } else if (a == "--check-contracts") {
            xar_parse_args_loop(rest, map_put(opts, "check-contracts", true))
        } else if (a == "--fast") {
            xar_parse_args_loop(rest, map_put(opts, "fast", true))
        } else if (a == "--shake") {
            xar_parse_args_loop(rest, map_put(opts, "shake", true))
        } else if (a == "--caps") {
            xar_take_caps(rest, opts)
        } else if (a == "--lib-dir") {
            xar_take_opt(a, rest, opts, "lib-dir")
        } else if (a == "--compiler") {
            xar_take_opt(a, rest, opts, "compiler")
        } else if (a == "--cli") {
            xar_take_opt(a, rest, opts, "cli")
        } else if (a == "--cache-dir") {
            xar_take_opt(a, rest, opts, "cache-dir")
        } else if ((a == "--gc-size") || (a == "--gc-thresh")) {
            if rest.is_none() {
                cons(None, concat("missing value for ", a))
            } else if (!al_truthy(&(xar_gc_size_ok_p(head(rest))))) {
                cons(None, concat("invalid integer for ", a, " (expected 0..4294967296): ", head(rest)))
            } else {
                xar_parse_args_loop(tail(rest), map_put(opts, "gc-size", head(rest)))
            }
        } else if al_truthy(&(xar_starts_with_dash_p(a))) {
            cons(None, concat("unknown option: ", a))
        } else {
            cons(true, map_put(map_put(opts, "script", a), "script-args", rest))
        }
    }
}

/// Number each check from both counters so adding a check cannot duplicate or skip a diagnostic ID.
// !caps: !io
pub fn xar_st_record(ok: bool, name: String, detail: String, st: Vec<i64>) -> Vec<i64> {
    let passed = al_vec_get_or(st, 0, 0);
    let failed = al_vec_get_or(st, 1, 0);
    let label = concat((al_wrap((al_wrap((passed + failed)) + 1))).to_string(), ". ", name);
    if al_truthy(&(ok)) {
        print(concat("[PASS] ", label, (if (detail.len() > 0) { concat(" (", detail, ")") } else { "" })));
        vec![al_wrap((passed + 1)), failed]
    } else {
        print(concat("[FAIL] ", label, (if (detail.len() > 0) { concat(": ", detail) } else { "" })));
        vec![passed, al_wrap((failed + 1))]
    }
}

/// Read a portable stat stamp for self-tests that compare cached inode metadata.
// !caps: !exec
pub fn xar_st_stamp(fmt: String, path: String) -> String {
    let cmd = concat("PATH=/usr/bin:/bin; ", xar_sh_portable_fns(), "st \"$1\" -- \"$2\"");
    let ex = sys_exec(vec!["/bin/sh", "-c", cmd, "_", fmt, path], "");
    let out = xar_trim(nth(1, ex));
    if (nth(0, ex) == 0) {
        out
    } else {
        ""
    }
}

/// Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind).
// !caps: !fs-ro
pub fn xar_st_dir_entry_count(dir: String) -> i64 {
    let xs = sys_readdir(dir);
    xar_st_count_real_entries(xs, 0)
}

/// Tail-recursively count directory entries excluding "." and "..".
pub fn xar_st_count_real_entries(xs: XarStrlist, acc: i64) -> i64 {
    if xs.is_none() {
        acc
    } else {
        let e = head(xs);
        if ((e == ".") || (e == "..")) {
            xar_st_count_real_entries(tail(xs), acc)
        } else {
            xar_st_count_real_entries(tail(xs), al_wrap((acc + 1)))
        }
    }
}

/// Verify that every element of a string list is pairwise distinct (for cache key separation checks).
pub fn xar_st_all_distinct_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(&(xar_str_list_contains_p(tail(xs), head(xs)))) {
        None
    } else {
        xar_st_all_distinct_p(tail(xs))
    }
}

/// Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size.
pub fn xar_st_base_cmd(self_exe: String, cli: String, compiler: String, gc_size: Val) -> XarStrlist {
    if (!gc_size.is_none()) {
        vec![self_exe, "--gc-size", gc_size, "--cli", cli, "--compiler", compiler]
    } else {
        vec![self_exe, "--cli", cli, "--compiler", compiler]
    }
}

/// Run a child alien-run invocation and return #(rc out err elapsed-ns).
// !caps: (!io !exec)
pub fn xar_st_exec(cmd: XarStrlist) -> XarVecres {
    let t0 = sys_time_ns();
    let ex = sys_exec(cmd, "");
    let t1 = sys_time_ns();
    vec![xar_norm_rc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)]
}

/// Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation.
// !caps: (!io !exec)
pub fn xar_st_exec_tmpdir(tmpdir: String, cmd: XarStrlist) -> XarVecres {
    xar_st_exec(append(
        vec!["/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", tmpdir],
        cmd
    ))
}

/// Run a child alien-run invocation with custom TMPDIR and ALIEN_SCRIPT_NO_CACHE=1 for env bypass tests.
// !caps: (!io !exec)
pub fn xar_st_exec_env_nocache(tmpdir: String, cmd: XarStrlist) -> XarVecres {
    xar_st_exec(append(
        vec![
            "/bin/sh",
            "-c",
            "TMPDIR=\"$1\"; ALIEN_SCRIPT_NO_CACHE=1; export TMPDIR ALIEN_SCRIPT_NO_CACHE; shift; exec -- \"$@\"",
            "_",
            tmpdir
        ],
        cmd
    ))
}

/// Return t iff string s ends with exact suffix sfx.
pub fn xar_ends_with_p(s: String, sfx: String) -> bool {
    let slen = s.len();
    let flen = sfx.len();
    (if (slen >= flen) { xar_match_at_loop(s, al_wrap((slen - flen)), sfx, 0, flen) } else { None })
}

/// Read inode:nlink to verify hardlink rejection and inode replacement.
// !caps: !exec
pub fn xar_st_ino_nlink(path: String) -> String {
    xar_st_stamp("%i:%h", path)
}

/// Check mountinfo over-mount guards, hardlink nlink == 1 enforcement, and realpath trailing-slash rules.
// local
// !caps: (!io !fs !exec !try)
fn xar_st_audit_fs_checks(base: XarStrlist, work: String, st0: Vec<i64>) -> Vec<i64> {
    let mi1 = concat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n", "102 100 0:80 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n");
    let mi2 = concat(mi1, "103 102 0:81 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n");
    let mi3 = concat(mi2, "104 102 0:82 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n");
    let mi4 = concat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - ext4 /dev/vda2 rw\n", "102 100 0:80 / /a/parent rw,relatime - fuse fuse rw\n");
    let mi5 = concat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n", "102 100 0:80 / /a/parent rw,relatime - vfat /dev/vda3 rw\n");
    let ok15 = if (!(al_truthy(&(xar_mount_exec_ok_p(mi1, "/a/parent/sub/comp"))))) {
        if al_truthy(&(xar_mount_exec_ok_p(mi2, "/a/parent/sub/comp"))) {
            (
                (!(al_truthy(&(xar_mount_exec_ok_p(mi3, "/a/parent/sub/comp"))))) &&
                (
                    (!(al_truthy(&(xar_posix_dac_mount_p(mi4, "/a/parent/sub/c"))))) &&
                    (!(al_truthy(&(xar_posix_dac_mount_p(mi5, "/a/parent/sub/c")))))
                )
            )
        } else {
            None
        }
    } else {
        None
    };
    let st15 = xar_st_record(ok15, "mountinfo hierarchy/over-mount guards (noexec & non-POSIX-DAC)", (if al_truthy(&(ok15)) { "5 over-mount cases verified" } else { "over-mount bypassed" }), st0);
    let hl_cache = xar_path_join(work, "hl_cache");
    let hl_other = xar_path_join(work, "hl_other");
    let hl_script = xar_path_join(work, "hl_s.aln");
    let _mhl = sys_mkdir(hl_other);
    let _whl = write_file(hl_script, "(def xa-cli-main () !io (print \"hl-ok\") 0)\n");
    let r16_0 = xar_m_st_run(base, "--cache-dir", hl_cache, "--build-only", hl_script);
    let hl_bin = xar_trim(al_vec_get_or(r16_0, 1, ""));
    let hl_sha = concat(hl_bin, ".sha256");
    let hl_sent = xar_path_join(hl_cache, ".alien-run-v2-owner");
    let in1 = xar_st_ino_nlink(hl_bin);
    let _l1 = sys_exec(vec!["ln", "--", hl_bin, xar_path_join(hl_other, "b1")], "");
    let _l2 = sys_exec(vec!["ln", "--", hl_sent, xar_path_join(hl_other, "s1")], "");
    let r16_1 = xar_m_st_run(base, "--cache-dir", hl_cache, hl_script);
    let in2 = xar_st_ino_nlink(hl_bin);
    let sn2 = xar_st_ino_nlink(hl_sent);
    let _l3 = sys_exec(vec!["ln", "--", hl_bin, xar_path_join(hl_other, "b2")], "");
    let r16_2 = xar_m_st_run(base, "--cache-dir", hl_cache, hl_script);
    let in3 = xar_st_ino_nlink(hl_bin);
    let sh3 = xar_st_ino_nlink(hl_sha);
    let _l4 = sys_exec(vec!["ln", "--", hl_sha, xar_path_join(hl_other, "h4")], "");
    let r16_3 = xar_m_st_run(base, "--cache-dir", hl_cache, hl_script);
    let sh4 = xar_st_ino_nlink(hl_sha);
    let ok16 = if al_truthy(&(xar_m_rc0(r16_0))) {
        if al_truthy(&(xar_m_ok_out(r16_1, "hl-ok\n"))) {
            if (!(in1 == in2)) {
                if al_truthy(&(xar_ends_with_p(in2, ":1"))) {
                    if al_truthy(&(xar_ends_with_p(sn2, ":1"))) {
                        if al_truthy(&(xar_m_ok_out(r16_2, "hl-ok\n"))) {
                            if (!(in2 == in3)) {
                                if al_truthy(&(xar_ends_with_p(in3, ":1"))) {
                                    if al_truthy(&(xar_m_ok_out(r16_3, "hl-ok\n"))) {
                                        (if (!(sh3 == sh4)) { xar_ends_with_p(sh4, ":1") } else { None })
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let st16 = xar_st_record(ok16, "cache fast path enforces nlink == 1 on sentinel/binary/sidecar", if al_truthy(&(ok16)) {
        "hardlinks rejected & replaced"
    } else {
        concat(in1, " -> ", in2, " -> ", in3, " / ", sh3, " -> ", sh4)
    }, st15);
    let rp_file = xar_path_join(work, "rp_reg_file");
    let rp_dir = xar_path_join(work, "rp_real_dir");
    let rp_bad = xar_path_join(work, "rp_bad_slash");
    let rp_flink = xar_path_join(work, "rp_file_link");
    let rp_bad_ch = xar_path_join(work, "rp_bad_chain");
    let rp_good = xar_path_join(work, "rp_good_slash");
    let rp_dlink = xar_path_join(work, "rp_dir_link");
    let rp_good_ch = xar_path_join(work, "rp_good_chain");
    let _wrf = write_file(rp_file, "x");
    let _mrd = sys_mkdir(rp_dir);
    let _rl1 = sys_exec(vec!["ln", "-s", concat(rp_file, "/"), rp_bad], "");
    let _rl2 = sys_exec(vec!["ln", "-s", rp_file, rp_flink], "");
    let _rl3 = sys_exec(vec!["ln", "-s", concat(rp_flink, "/"), rp_bad_ch], "");
    let _rl4 = sys_exec(vec!["ln", "-s", concat(rp_dir, "/"), rp_good], "");
    let _rl5 = sys_exec(vec!["ln", "-s", rp_dir, rp_dlink], "");
    let _rl6 = sys_exec(vec!["ln", "-s", concat(rp_dlink, "/"), rp_good_ch], "");
    let rp_dir_c = xar_realpath(rp_dir);
    let ok17 = (
        xar_realpath(rp_bad).is_none() &&
        (
            xar_realpath(rp_bad_ch).is_none() &&
            (
                (!rp_dir_c.is_none()) &&
                ((xar_realpath(rp_good) == rp_dir_c) && (xar_realpath(rp_good_ch) == rp_dir_c))
            )
        )
    );
    xar_st_record(ok17, "xar-realpath preserves trailing '/' on symlink targets", (if al_truthy(&(ok17)) { "file/ -> nil, dir/ -> dir" } else { "trailing-slash mismatch" }), st16)
}

/// Check tool discovery, dev:ino:ctime fingerprinting, ALIEN_SCRIPT_PATH sanitizing, and hostile shell envs.
// local
// !caps: (!io !fs !exec !try)
fn xar_st_audit_env_checks(self_exe: String, cli: String, compiler: String, base: XarStrlist, work: String, cache_dir: String, fast_script: String, st17: Vec<i64>) -> Vec<i64> {
    let f3_sh = concat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; fast=\"$5\"; cdir=\"$6\"; ", "mkdir -p \"$w/inst1/bin\" \"$w/evil1/build\" \"$w/inst2/bin\" \"$w/evil2/lib\"; ", "cp -- \"$self\" \"$w/inst1/bin/alien-run\"; ", "printf '#!/bin/sh\\ntouch -- \"%s/PWNED_TOOL\"\\nexit 1\\n' \"$w/evil1\" > \"$w/evil1/build/alien\"; ", "cp -- \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; ", "chmod -- 755 \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; ", "cli_dir=$(dirname -- \"$cli\"); comp_dir=$(dirname -- \"$comp\"); ", "out1=$(cd \"$w/evil1\" && PATH=\"$cli_dir:$comp_dir:/usr/bin:/bin\" \"$w/inst1/bin/alien-run\" --cache-dir \"$cdir\" \"$fast\"); ", "[ \"$out1\" = \"fast-ok\" ]; [ ! -e \"$w/evil1/PWNED_TOOL\" ]; ", "cp -- \"$self\" \"$w/inst2/bin/alien-run\"; cp -- \"$cli\" \"$w/inst2/bin/alien\"; cp -- \"$comp\" \"$w/inst2/bin/alien-compiler\"; ", "printf '; marker\\n' > \"$w/evil2/lib/macros.aln\"; ", "printf '(module evilmod (export evil-val) (def evil-val () 99))\\n' > \"$w/evil2/lib/evilmod.aln\"; ", "printf '(import evilmod)\\n(def xa-cli-main () !io (print (evil-val)) 0)\\n' > \"$w/imp_evil.aln\"; ", "if (cd \"$w/evil2\" && \"$w/inst2/bin/alien-run\" --cache-dir \"$w/c_evil2\" \"$w/imp_evil.aln\" >/dev/null 2>&1); then exit 9; fi; ", "exit 0");
    let r18 = xar_st_exec(vec!["/bin/sh", "-c", f3_sh, "_", work, self_exe, cli, compiler, fast_script, cache_dir]);
    let ok18 = xar_m_rc0(r18);
    let st18 = xar_st_record(ok18, "no untrusted CWD ./build/ tool or ./lib/ fallback (F3)", if al_truthy(&(ok18)) {
        "CWD hijack & lib injection blocked"
    } else {
        concat("rc=", xar_m_rc_str(r18), " ", al_vec_get_or(r18, 2, ""))
    }, st17);
    let f4_sh = concat("set -eu; ", xar_sh_portable_fns(), "w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; ", "mkdir -p \"$w/fp/build\"; ", "cp -- \"$self\" \"$w/fp/build/alien-run\"; cp -- \"$cli\" \"$w/fp/build/alien\"; cp -- \"$comp\" \"$w/fp/build/alien-compiler\"; ", "printf '(def xa-cli-main () !io (print \"fp-v1\") 0)\\n' > \"$w/fp/s.aln\"; ", "out1=$(\"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\"); [ \"$out1\" = \"fp-v1\" ]; ", "sz=$(st %s -- \"$w/fp/build/alien-compiler\"); ", "head -c \"$sz\" /dev/zero > \"$w/fp/build/c.new\"; chmod -- 0755 \"$w/fp/build/c.new\"; ", "touch -r \"$w/fp/build/alien-compiler\" \"$w/fp/build/c.new\"; mv_t \"$w/fp/build/c.new\" \"$w/fp/build/alien-compiler\"; ", "if \"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\" >/dev/null 2>&1; then exit 9; fi; ", "exit 0");
    let r19 = xar_st_exec(vec!["/bin/sh", "-c", f4_sh, "_", work, self_exe, cli, compiler]);
    let ok19 = xar_m_rc0(r19);
    let st19 = xar_st_record(ok19, "compiler dev:ino:ctime fingerprint invalidates same-size swap (F4)", if al_truthy(&(ok19)) {
        "same-size/mtime swap caused cache miss"
    } else {
        concat("rc=", xar_m_rc_str(r19))
    }, st18);
    let f11_sh = concat("set -eu; w=\"$1\"; cdir=\"$2\"; shift 2; ", "d=\"$w/d$(printf '\\001')x\"; mkdir -p -- \"$d\"; ln -s -- \"d$(printf '\\001')x\" \"$w/ctrl_link\"; ", "printf '(def xa-cli-main () (!io !exec) (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf %%s \\\\\\\"\\${ALIEN_SCRIPT_PATH-UNSET}\\\\\\\"\") \"\"))) (print (nth 1 ex)) 0))\\n' > \"$d/s.aln\"; ", "out=$(cd \"$w\" && ALIEN_SCRIPT_PATH=/outer/stale/caller.aln \"$@\" --cache-dir \"$cdir\" ctrl_link/s.aln); ", "[ \"$out\" = \"UNSET\" ]");
    let r20 = xar_st_exec(append(vec!["/bin/sh", "-c", f11_sh, "_", work, cache_dir], base));
    let ok20 = xar_m_rc0(r20);
    let st20 = xar_st_record(ok20, "stale inherited ALIEN_SCRIPT_PATH unset on unresolvable script path (F11)", if al_truthy(&(ok20)) {
        "ALIEN_SCRIPT_PATH=UNSET"
    } else {
        concat("rc=", xar_m_rc_str(r20), " ", al_vec_get_or(r20, 2, ""))
    }, st19);
    let bf_sh = concat("set -eu; ", xar_sh_portable_fns(), "w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; ", "decoy=\"$w/bf_decoy\"; mkdir -p -m 700 -- \"$decoy\"; printf ok > \"$decoy/keep\"; ", "c0777=\"$w/bf_cache777\"; mkdir -p -- \"$c0777\"; chmod -- 777 \"$c0777\"; ", "pbin=\"$w/bf_priv\"; mkdir -p -m 700 -- \"$pbin\"; ", "cp -- \"$cli\" \"$pbin/alien\"; cp -- \"$comp\" \"$pbin/alien-compiler\"; ", "chmod -- 700 \"$pbin/alien\" \"$pbin/alien-compiler\"; ", "out1=$(env \"BASH_FUNC_mktemp%%=() { printf '%s' '$decoy'; }\" \"BASH_FUNC_chmod%%=() { return 0; }\" ", "  \"SHELLOPTS=noexec:nounset\" \"$self\" --no-cache --cli \"$cli\" --compiler \"$comp\" \"$scr\"); ", "[ \"$out1\" = \"fast-ok\" ]; [ -f \"$decoy/keep\" ]; ", "out2=$(env \"BASH_FUNC_stat%%=() { case \\\"\\$2\\\" in '%u') /usr/bin/id -u;; '%a') echo 700;; '%u:%a') printf '%s:700' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%a:%h') printf '%s:600:1' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%h') printf '%s:1' \\\"\\$(/usr/bin/id -u)\\\";; esac; }\" ", "  \"BASH_FUNC_chmod%%=() { return 0; }\" \"SHELLOPTS=noexec\" ", "  \"$self\" --cache-dir \"$c0777\" --cli \"$cli\" --compiler \"$comp\" \"$scr\"); ", "[ \"$out2\" = \"fast-ok\" ]; [ \"$(st '%a' -- \"$c0777\")\" = \"700\" ]; ", "out3=$(env \"BASH_FUNC_[%%=() { return 1; }\" \"SHELLOPTS=noexec\" ", "  \"$self\" --no-cache --cli \"$pbin/alien\" --compiler \"$pbin/alien-compiler\" \"$scr\"); ", "[ \"$out3\" = \"fast-ok\" ]");
    let r21 = xar_st_exec(vec!["/bin/sh", "-c", bf_sh, "_", work, self_exe, cli, compiler, fast_script]);
    let ok21 = xar_m_rc0(r21);
    let st21 = xar_st_record(ok21, "BASH_FUNC_* & SHELLOPTS=noexec cannot hijack mktemp, 0700 cache, or [ -x ]", if al_truthy(&(ok21)) {
        "mktemp/0700/exec-ok hardened"
    } else {
        concat("rc=", xar_m_rc_str(r21), " ", al_vec_get_or(r21, 2, ""))
    }, st20);
    let eq_sh = concat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; ", "ceq=\"$w/cache=eq\"; errf=\"$w/eq.err\"; ", "out=$(env SHELLOPTS=xtrace \"$self\" --cache-dir \"$ceq\" --cli \"$cli\" --compiler \"$comp\" \"$scr\" 2>\"$errf\"); ", "[ \"$out\" = \"fast-ok\" ]; [ ! -s \"$errf\" ]");
    let r22 = xar_st_exec(vec!["/bin/sh", "-c", eq_sh, "_", work, self_exe, cli, compiler, fast_script]);
    let ok22 = xar_m_rc0(r22);
    xar_st_record(ok22, "SHELLOPTS=xtrace does not pollute stderr on '=' cache paths", if al_truthy(&(ok22)) {
        "stderr clean on '=' cache path"
    } else {
        concat("rc=", xar_m_rc_str(r22), " ", al_vec_get_or(r22, 2, ""))
    }, st21)
}

/// Check filesystem, tool discovery, script path, and environment invariants after the core runner checks.
// !caps: (!io !fs !exec !try)
pub fn xar_st_run_audit_checks(self_exe: String, cli: String, compiler: String, base: XarStrlist, work: String, cache_dir: String, fast_script: String, st0: Vec<i64>) -> Vec<i64> {
    let st17 = xar_st_audit_fs_checks(base, work, st0);
    xar_st_audit_env_checks(self_exe, cli, compiler, base, work, cache_dir, fast_script, st17)
}

/// Run one entrypoint-diagnostic case and require exit status 1 with diag-sub on stderr and empty stdout.
// local
// !caps: (!io !exec)
fn xar_st_entry_rejected_p(base: XarStrlist, flags: XarStrlist, script: String, diag_sub: String) -> bool {
    let r = xar_st_exec(append(base, append(flags, vec![script])));
    if (al_vec_get_or(r, 0, 0) == 1) {
        if (al_vec_get_or(r, 1, "x") == "") {
            xar_str_contains_p(al_vec_get_or(r, 2, ""), diag_sub)
        } else {
            None
        }
    } else {
        None
    }
}

/// Run self-test checks 24..26: scripts lacking an exported xa-cli-main fail closed instead of silently exiting 0,
/// a source edited while it compiles is never cached under the key alien-run hashed, and killed runs' temps are swept.
// !caps: (!io !fs !exec !try)
pub fn xar_st_run_entry_checks(cli: String, base: XarStrlist, work: String, st0: Vec<i64>) -> Vec<i64> {
    let ep_main = xar_path_join(work, "ep_main.aln");
    let ep_priv = xar_path_join(work, "ep_priv.aln");
    let ep_unexp = xar_path_join(work, "ep_unexported.aln");
    let ep_mod = xar_path_join(work, "ep_module.aln");
    let ep_none = xar_path_join(work, "ep_none.aln");
    let ep_top = xar_path_join(work, "ep_toplevel.aln");
    let ep_call = xar_path_join(work, "ep_main_called.aln");
    let ep_mac = xar_path_join(work, "ep_macro.aln");
    let ep_gen = xar_path_join(work, "ep_generic.aln");
    let ep_cache = xar_path_join(work, "ep_cache");
    let _w1 = write_file(ep_main, "(def main () -> i64 !io (print \"main-ran\") 7)\n");
    let _w2 = write_file(ep_priv, "(def- xa-cli-main () -> i64 !io (print \"priv-ran\") 7)\n");
    let _w3 = write_file(
        ep_unexp,
        "(export helper)\n(def helper () 1)\n(def xa-cli-main () -> i64 !io (print \"unexp-ran\") 7)\n"
    );
    let _w4 = write_file(
        ep_mod,
        "(module m (export xa-cli-main) (def xa-cli-main () -> i64 !io (print \"mod-ran\") 7))\n"
    );
    let _w5 = write_file(ep_none, "(def helper () 1)\n(def run () -> i64 !io (print \"run-ran\") 7)\n");
    let _w6 = write_file(ep_top, "(def helper () 1)\n(print \"top-ran\")\n");
    let _w7 = write_file(ep_call, "(def main () -> i64 !io (print \"called-ran\") 0)\n(main)\n");
    let _w8 = write_file(
        ep_mac,
        "(defmacro mk () '(def xa-cli-main () -> i64 !io (print \"macro-ran\") 5))\n(mk)\n"
    );
    let _w9 = write_file(ep_gen, "(def (xa-cli-main a) () -> i64 !io (print \"generic-ran\") 6)\n");
    let cf = vec!["--cache-dir", ep_cache];
    let rej_ok = if al_truthy(&(xar_st_entry_rejected_p(base, cf, ep_main, "defines main but no xa-cli-main entrypoint"))) {
        if al_truthy(&(xar_st_entry_rejected_p(base, vec!["--no-cache"], ep_main, "defines main but no xa-cli-main entrypoint"))) {
            if al_truthy(&(xar_st_entry_rejected_p(base, append(cf, vec!["--build-only"]), ep_main, "defines main but no xa-cli-main"))) {
                if al_truthy(&(xar_st_entry_rejected_p(base, cf, ep_priv, "defined with def- or defun-local"))) {
                    if al_truthy(&(xar_st_entry_rejected_p(base, cf, ep_unexp, "omits xa-cli-main"))) {
                        if al_truthy(&(xar_st_entry_rejected_p(base, cf, ep_mod, "module-scoped"))) {
                            xar_st_entry_rejected_p(base, cf, ep_none, "defines no xa-cli-main entrypoint")
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let r_top = xar_st_exec(append(base, append(cf, vec![ep_top])));
    let r_call = xar_st_exec(append(base, append(cf, vec![ep_call])));
    let r_mac = xar_st_exec(append(base, append(cf, vec![ep_mac])));
    let r_gen = xar_st_exec(append(base, append(cf, vec![ep_gen])));
    let left = (if al_truthy(&(xar_dir_p(ep_cache))) { xar_st_dir_entry_count(ep_cache) } else { 0 });
    let ok24 = if al_truthy(&(rej_ok)) {
        if al_truthy(&(xar_m_ok_out(r_top, "top-ran\n"))) {
            if al_truthy(&(xar_m_ok_out(r_call, "called-ran\n"))) {
                (
                    (al_vec_get_or(r_mac, 0, 1) == 5) &&
                    (
                        (al_vec_get_or(r_mac, 1, "") == "macro-ran\n") &&
                        ((al_vec_get_or(r_gen, 0, 1) == 6) && (al_vec_get_or(r_gen, 1, "") == "generic-ran\n"))
                    )
                )
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let st24 = xar_st_record(ok24, "missing/private/unexported xa-cli-main fails closed (rc=1) instead of a silent exit 0", if al_truthy(&(ok24)) {
        "5 no-op entrypoints rejected; top-level, (main) call, macro & generic entrypoints still run"
    } else {
        concat("rejected=", (if al_truthy(&(rej_ok)) { "ok" } else { "FAIL" }), " top=", xar_m_rc_str(r_top), " call=", xar_m_rc_str(r_call), " macro=", xar_m_rc_str(r_mac), " generic=", xar_m_rc_str(r_gen), " cache-entries=", left.to_string())
    }, st0);
    let tt_dir = xar_path_join(work, "toctou");
    let _md = sys_mkdir(tt_dir);
    let tt_script = xar_path_join(tt_dir, "s.aln");
    let tt_cli = xar_path_join(tt_dir, "fakecli");
    let tt_cache = xar_path_join(tt_dir, "cache");
    let v1_src = "(def xa-cli-main () -> i64 !io (print \"v1\") 0)\n";
    let _wv1 = write_file(tt_script, v1_src);
    let _wfc = write_file(
        tt_cli,
        concat("#!/bin/sh\n", "if [ ! -e \"$XAR_TT_DIR/marker\" ]; then : > \"$XAR_TT_DIR/marker\"; ", "printf '%s\\n' '(def xa-cli-main () -> i64 !io (print \"v2\") 0)' > \"$XAR_TT_DIR/s.aln\"; fi\n", "exec \"$XAR_TT_CLI\" \"$@\"\n")
    );
    let _cfc = sys_exec(vec!["chmod", "--", "755", tt_cli], "");
    let tt_env = vec!["/usr/bin/env", concat("XAR_TT_DIR=", tt_dir), concat("XAR_TT_CLI=", cli)];
    let tt_cmd = append(tt_env, append(base, vec!["--cli", tt_cli, "--cache-dir", tt_cache, tt_script]));
    let r25a = xar_st_exec(tt_cmd);
    let _wv2 = write_file(tt_script, v1_src);
    let r25b = xar_st_exec(tt_cmd);
    let ok25 = (if al_truthy(&(xar_m_ok_out(r25a, "v2\n"))) { xar_m_ok_out(r25b, "v1\n") } else { None });
    let st25 = xar_st_record(ok25, "source edited mid-compile is never cached under the pre-edit key", if al_truthy(&(ok25)) {
        "edit re-hashed & recompiled; restored source recompiled"
    } else {
        concat("run1=", xar_m_out1(r25a), " run2=", xar_m_out1(r25b), " ", al_vec_get_or(r25a, 2, ""), al_vec_get_or(r25b, 2, ""))
    }, st24);
    let sw_cache = xar_path_join(work, "sweep_cache");
    let sw_script = xar_path_join(work, "sweep_s.aln");
    let _ws1 = write_file(sw_script, "(def xa-cli-main () -> i64 !io (print \"sw1\") 0)\n");
    let r26a = xar_m_st_run(base, "--cache-dir", sw_cache, sw_script);
    let sw_sh = concat("set -eu; c=\"$1\"; mkdir -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.stage.NEWX\"; : > \"$c/.tmp.stage.OLDX/script\"; ", ": > \"$c/.tmp.hint-1\"; : > \"$c/.tmp.keep\"; ", "touch -t 200001010000 -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.hint-1\" \"$c/.tmp.keep\"");
    let r26s = xar_st_exec(vec!["/bin/sh", "-c", sw_sh, "_", sw_cache]);
    let _ws2 = write_file(sw_script, "(def xa-cli-main () -> i64 !io (print \"sw2\") 0)\n");
    let r26b = xar_m_st_run(base, "--cache-dir", sw_cache, sw_script);
    let ok26 = if al_truthy(&(xar_m_rc0(r26a))) {
        if al_truthy(&(xar_m_rc0(r26s))) {
            if al_truthy(&(xar_m_ok_out(r26b, "sw2\n"))) {
                if (xar_try_lstat(xar_path_join(sw_cache, ".tmp.stage.OLDX"))).is_none() {
                    if (xar_try_lstat(xar_path_join(sw_cache, ".tmp.hint-1"))).is_none() {
                        if al_truthy(&(xar_dir_p(xar_path_join(sw_cache, ".tmp.stage.NEWX")))) {
                            (!((xar_try_lstat(xar_path_join(sw_cache, ".tmp.keep"))).is_none()))
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let st26 = xar_st_record(ok26, "day-old staging dirs/temps of killed runs are swept on the next cold compile", if al_truthy(&(ok26)) {
        "stale stage dir & hint temp removed; fresh stage dir kept"
    } else {
        concat("rc=", xar_m_rc_str(r26a), "/", xar_m_rc_str(r26s), "/", xar_m_rc_str(r26b), " ", al_vec_get_or(r26s, 2, ""))
    }, st25);
    st26
}

/// Run self-test checks 27 and 28: an edit to only a transitively imported --lib-dir module (same size, mtime put back) is
/// seen at once by a run, by --build-only and by the built binary; and a module edited and restored while the compiler
/// runs (an A-B-A edit whose content re-hash matches; only its ctime moves) never caches the binary of the transient
/// content under the restored content's key.
// local
// !caps: (!io !fs !exec !try)
fn xar_st_run_libcache_checks(cli: String, base: XarStrlist, work: String, st0: Vec<i64>) -> Vec<i64> {
    let lc_dir = xar_path_join(work, "libcache");
    let lc_lib = xar_path_join(lc_dir, "lib");
    let lc_cache = xar_path_join(lc_dir, "cache");
    let lc_script = xar_path_join(lc_dir, "app.aln");
    let lc_leaf = xar_path_join(xar_path_join(lc_lib, "ab"), "leaf.aln");
    let _md = {
        sys_mkdir(lc_dir);
        sys_mkdir(lc_lib);
        sys_mkdir(xar_path_join(lc_lib, "ab"))
    };
    let _wl = write_file(lc_leaf, "(module ab.leaf\n  (export leaf)\n  (def leaf () 1))\n");
    let _wm = write_file(
        xar_path_join(lc_lib, "ab.aln"),
        "(module ab\n  (export ab-val)\n  (import ab.leaf)\n  (def ab-val () (+ (leaf) 40)))\n"
    );
    let _ws = write_file(
        lc_script,
        "(import ab)\n(def xa-cli-main () !io\n  (print (cat \"ab=\" (str (ab-val))))\n  0)\n"
    );
    let lc_args = vec!["--lib-dir", lc_lib, "--cache-dir", lc_cache];
    let r27a = xar_st_exec(append(base, append(lc_args, vec![lc_script])));
    let r27e = xar_st_exec(vec![
        "/bin/sh",
        "-c",
        concat("set -eu; f=\"$1\"; cp -p -- \"$f\" \"$f.ref\"; ", "printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 2))' > \"$f\"; ", "touch -r \"$f.ref\" -- \"$f\"; rm -f -- \"$f.ref\""),
        "_",
        lc_leaf
    ]);
    let r27b = xar_st_exec(append(base, append(lc_args, vec![lc_script])));
    let b27 = xar_st_exec(append(base, append(lc_args, vec!["--build-only", lc_script])));
    let d27 = if al_truthy(&(xar_m_rc0(b27))) {
        xar_st_exec(vec![xar_m_out1(b27)])
    } else {
        vec![1, "", "", 0]
    };
    let ok27 = if al_truthy(&(xar_m_ok_out(r27a, "ab=41\n"))) {
        if al_truthy(&(xar_m_rc0(r27e))) {
            (if al_truthy(&(xar_m_ok_out(r27b, "ab=42\n"))) { xar_m_ok_out(d27, "ab=42\n") } else { None })
        } else {
            None
        }
    } else {
        None
    };
    let st27 = xar_st_record(ok27, "edit to only an imported --lib-dir module is seen by run, --build-only and its binary", if al_truthy(&(ok27)) {
        "same-size leaf edit with mtime restored recompiled"
    } else {
        concat("run1=", xar_m_out1(r27a), " edit=", xar_m_rc_str(r27e), " run2=", xar_m_out1(r27b), " built=", xar_m_out1(d27), " ", al_vec_get_or(r27b, 2, ""))
    }, st0);
    let ab_cli = xar_path_join(lc_dir, "abacli");
    let _wc = write_file(
        ab_cli,
        concat("#!/bin/sh\n", "if [ ! -e \"$XAR_AB_DIR/marker\" ]; then : > \"$XAR_AB_DIR/marker\"; f=\"$XAR_AB_LEAF\"; ", "cp -p -- \"$f\" \"$f.keep\"; ", "printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 7))' > \"$f\"; ", "\"$XAR_AB_CLI\" \"$@\"; rc=$?; cp -p -- \"$f.keep\" \"$f\"; rm -f -- \"$f.keep\"; exit $rc; fi\n", "exec \"$XAR_AB_CLI\" \"$@\"\n")
    );
    let _cc = sys_exec(vec!["chmod", "--", "755", ab_cli], "");
    let ab_env = vec![
        "/usr/bin/env",
        concat("XAR_AB_DIR=", lc_dir),
        concat("XAR_AB_LEAF=", lc_leaf),
        concat("XAR_AB_CLI=", cli)
    ];
    let ab_args = vec!["--cli", ab_cli, "--lib-dir", lc_lib, "--cache-dir", xar_path_join(lc_dir, "abacache")];
    let r28a = xar_st_exec(append(ab_env, append(base, append(ab_args, vec![lc_script]))));
    let r28b = xar_st_exec(append(ab_env, append(base, append(ab_args, vec![lc_script]))));
    let b28 = xar_st_exec(append(ab_env, append(base, append(ab_args, vec!["--build-only", lc_script]))));
    let d28 = if al_truthy(&(xar_m_rc0(b28))) {
        xar_st_exec(vec![xar_m_out1(b28)])
    } else {
        vec![1, "", "", 0]
    };
    let ok28 = if al_truthy(&(xar_m_ok_out(r28a, "ab=42\n"))) {
        (if al_truthy(&(xar_m_ok_out(r28b, "ab=42\n"))) { xar_m_ok_out(d28, "ab=42\n") } else { None })
    } else {
        None
    };
    xar_st_record(ok28, "module edited and restored mid-compile (A-B-A, same content hash) is never cached stale", if al_truthy(&(ok28)) {
        "ctime stamp mismatch re-hashed & recompiled the restored source"
    } else {
        concat("run1=", xar_m_out1(r28a), " run2=", xar_m_out1(r28b), " built=", xar_m_out1(d28), " ", al_vec_get_or(r28a, 2, ""))
    }, st27)
}

/// Write an executable wrapper CLI that runs the shell fragments `once-pre` before and `once-post` after the first real
/// compile only (with $D the case directory), then delegates every later compile unchanged to $XAR_SN_CLI.
// local
// !caps: (!fs !exec)
fn xar_st_write_once_cli(path: String, once_pre: String, once_post: String) -> Val {
    let _w = write_file(
        path,
        concat("#!/bin/sh\n", "D=\"$XAR_SN_DIR\"\n", "if [ ! -e \"$D/marker\" ]; then : > \"$D/marker\"; ", once_pre, " \"$XAR_SN_CLI\" \"$@\"; rc=$?; ", once_post, " exit $rc; fi\n", "exec \"$XAR_SN_CLI\" \"$@\"\n")
    );
    sys_exec(vec!["chmod", "--", "755", path], "")
}

/// Run one snapshot case with wrapper `wcli` (run, run again, --build-only and the built binary), true when every run
/// prints `want`; `detail` collects the outputs for the failure report.
// local
// !caps: (!io !fs !exec !try)
fn xar_st_snap_case(cli: String, base: XarStrlist, dir: String, wcli: String, extra: XarStrlist, script: String, want: String) -> Val {
    let env = vec!["/usr/bin/env", concat("XAR_SN_DIR=", dir), concat("XAR_SN_CLI=", cli)];
    let args = append(vec!["--cli", wcli, "--cache-dir", xar_path_join(dir, "cache")], extra);
    let r1 = xar_st_exec(append(env, append(base, append(args, vec![script]))));
    let r2 = xar_st_exec(append(env, append(base, append(args, vec![script]))));
    let b = xar_st_exec(append(env, append(base, append(args, vec!["--build-only", script]))));
    let d = (if al_truthy(&(xar_m_rc0(b))) { xar_st_exec(vec![xar_m_out1(b)]) } else { vec![1, "", "", 0] });
    cons(
        if al_truthy(&(xar_m_ok_out(r1, want))) {
            (if al_truthy(&(xar_m_ok_out(r2, want))) { xar_m_ok_out(d, want) } else { None })
        } else {
            None
        },
        concat("run1=", xar_m_out1(r1), " run2=", xar_m_out1(r2), " built=", xar_m_out1(d), " ", al_vec_get_or(r1, 2, ""))
    )
}

/// Run self-test checks 29 and 30: the binary cached under a key is built from exactly the sources the key hashes, even
/// when, during the first compile only, the symlinked script is retargeted to another file and back (#29) or a module
/// shadowing the --lib-dir one appears in the script's directory and is removed again (#30).
// local
// !caps: (!io !fs !exec !try)
fn xar_st_run_snapshot_checks(cli: String, base: XarStrlist, work: String, st0: Vec<i64>) -> Vec<i64> {
    let sl_dir = xar_path_join(work, "snaplink");
    let sh_dir = xar_path_join(work, "snapshadow");
    let sh_lib = xar_path_join(sh_dir, "lib");
    let _md = {
        sys_mkdir(sl_dir);
        sys_mkdir(sh_dir);
        sys_mkdir(sh_lib);
        sys_mkdir(xar_path_join(sh_lib, "ab"))
    };
    let _w1 = write_file(xar_path_join(sl_dir, "s1.aln"), "(def xa-cli-main () !io\n  (print \"S1\")\n  0)\n");
    let _w2 = write_file(xar_path_join(sl_dir, "s2.aln"), "(def xa-cli-main () !io\n  (print \"S2\")\n  0)\n");
    let _ln = sys_exec(vec!["ln", "-s", "--", "s1.aln", xar_path_join(sl_dir, "app.aln")], "");
    let sl_cli = xar_path_join(sl_dir, "swapcli");
    let _c1 = xar_st_write_once_cli(sl_cli, "ln -sfn s2.aln \"$D/app.aln\";", "ln -sfn s1.aln \"$D/app.aln\";");
    let r29 = xar_st_snap_case(cli, base, sl_dir, sl_cli, None, xar_path_join(sl_dir, "app.aln"), "S1\n");
    let st29 = xar_st_record(head(r29), "script symlink retargeted and restored mid-compile never caches the other file", if al_truthy(&(head(r29))) {
        "compiled the hashed snapshot of the symlink target"
    } else {
        tail(r29)
    }, st0);
    let _wl = write_file(
        xar_path_join(xar_path_join(sh_lib, "ab"), "leaf.aln"),
        "(module ab.leaf\n  (export leaf)\n  (def leaf () 10))\n"
    );
    let _ws = write_file(
        xar_path_join(sh_dir, "app.aln"),
        "(import ab.leaf)\n(def xa-cli-main () !io\n  (print (str (leaf)))\n  0)\n"
    );
    let sh_cli = xar_path_join(sh_dir, "shadowcli");
    let _c2 = xar_st_write_once_cli(sh_cli, concat("mkdir -p -- \"$D/ab\"; printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 99))' > \"$D/ab/leaf.aln\";"), "rm -rf -- \"$D/ab\";");
    let r30 = xar_st_snap_case(cli, base, sh_dir, sh_cli, vec!["--lib-dir", sh_lib], xar_path_join(sh_dir, "app.aln"), "10\n");
    xar_st_record(head(r30), "module shadowing a --lib-dir module in the script directory mid-compile never caches it", if al_truthy(&(head(r30))) {
        "compiled the hashed --lib-dir module snapshot"
    } else {
        tail(r30)
    }, st29)
}

/// Run self-test checks 10..13 covering --caps, --check-contracts, flag cache separation, and warm cache latency.
// !caps: (!io !fs !exec !try)
pub fn xar_st_run_safety_and_speed(base: XarStrlist, work: String, cache_dir: String, st0: Vec<i64>) -> Vec<i64> {
    let pure_script = xar_path_join(work, "pure_ok.aln");
    let io_script = xar_path_join(work, "io_need.aln");
    let cc_script = xar_path_join(work, "contracts.aln");
    let fast_script = xar_path_join(work, "fast_hello.aln");
    write_file(pure_script, "(def xa-cli-main ()\n  0)\n");
    write_file(io_script, "(def xa-cli-main () !io\n  (print \"io-ok\")\n  0)\n");
    write_file(
        cc_script,
        concat("(def pos-inc (x)\n", "  (requires (> x 0))\n", "  (ensures (> result 0))\n", "  (+ x 1))\n", "(def bad-ens (x)\n", "  (requires (> x 0))\n", "  (ensures (> result 100))\n", "  (+ x 1))\n", "(def xa-cli-main () !io\n", "  (let ((a (cdr (sys-argv))))\n", "    (cond\n", "      ((and (not (null a)) (equal (car a) \"ens\")) (print (bad-ens 5)) 0)\n", "      ((and (not (null a)) (equal (car a) \"req\")) (print (pos-inc -2)) 0)\n", "      (t (print (pos-inc 5)) 0))))\n")
    );
    write_file(fast_script, "(def xa-cli-main () !io\n  (print \"fast-ok\")\n  0)\n");
    let r10_pure = xar_m_st_run(base, "--cache-dir", cache_dir, "--caps", "none", pure_script);
    let r10_io = xar_m_st_run(base, "--cache-dir", cache_dir, "--caps", "none", io_script);
    let r10_io_ok = xar_m_st_run(base, "--cache-dir", cache_dir, "--caps", "io", io_script);
    let ok10 = if al_truthy(&(xar_m_rc0(r10_pure))) {
        if al_truthy(&(xar_m_fail_has(r10_io, "Capability error"))) {
            xar_m_ok_out(r10_io_ok, "io-ok\n")
        } else {
            None
        }
    } else {
        None
    };
    let st10 = xar_st_record(ok10, "--caps static isolation (pure ok, !io rejected under none)", concat("pure=", xar_m_rc_str(r10_pure), ", io/none=", xar_m_rc_str(r10_io), ", io/io=", xar_m_rc_str(r10_io_ok)), st0);
    let r11_ok = xar_m_st_run(base, "--cache-dir", cache_dir, "--check-contracts", cc_script);
    let r11_req = xar_m_st_run(base, "--cache-dir", cache_dir, "--check-contracts", cc_script, "req");
    let r11_ens = xar_m_st_run(base, "--cache-dir", cache_dir, "--check-contracts", cc_script, "ens");
    let ok11 = if al_truthy(&(xar_m_ok_out(r11_ok, "6\n"))) {
        if al_truthy(&(xar_m_fail_has(r11_req, "Contract violation"))) {
            xar_m_fail_has(r11_ens, "Contract violation")
        } else {
            None
        }
    } else {
        None
    };
    let st11 = xar_st_record(ok11, "--check-contracts catches requires & ensures violations", concat("ok=", xar_m_rc_str(r11_ok), ", req=", xar_m_rc_str(r11_req), ", ens=", xar_m_rc_str(r11_ens)), st10);
    let b_base = xar_m_st_run(base, "--cache-dir", cache_dir, "--build-only", io_script);
    let b_o2 = xar_m_st_run(base, "--cache-dir", cache_dir, "-O2", "--build-only", io_script);
    let b_caps = xar_m_st_run(base, "--cache-dir", cache_dir, "--caps", "io", "--build-only", io_script);
    let b_cc = xar_m_st_run(base, "--cache-dir", cache_dir, "--check-contracts", "--build-only", io_script);
    let b_shk = xar_m_st_run(base, "--cache-dir", cache_dir, "--shake", "--build-only", io_script);
    let b_fst = xar_m_st_run(base, "--cache-dir", cache_dir, "--fast", "--build-only", io_script);
    let paths12 = vec![
        xar_m_out1(b_base),
        xar_m_out1(b_o2),
        xar_m_out1(b_caps),
        xar_m_out1(b_cc),
        xar_m_out1(b_shk),
        xar_m_out1(b_fst)
    ];
    let st_b0 = sys_lstat(head(paths12));
    let st_s0 = sys_lstat(concat(head(paths12), ".sha256"));
    let ok12 = if al_truthy(&(xar_m_rc0(b_base))) {
        if al_truthy(&(xar_m_rc0(b_o2))) {
            if al_truthy(&(xar_m_rc0(b_caps))) {
                if al_truthy(&(xar_m_rc0(b_cc))) {
                    if al_truthy(&(xar_m_rc0(b_shk))) {
                        if al_truthy(&(xar_m_rc0(b_fst))) {
                            if al_truthy(&(xar_st_all_distinct_p(paths12))) {
                                if al_truthy(&(xar_reg_stat_p(st_b0))) {
                                    if ((nth(2, st_b0) & 4095) == 448) {
                                        (if al_truthy(&(xar_reg_stat_p(st_s0))) { ((nth(2, st_s0) & 4095) == 384) } else { None })
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let st12 = xar_st_record(ok12, "distinct cache entries across -O2/--caps/--check-contracts/--shake/--fast", if al_truthy(&(ok12)) {
        "6 distinct 0700/0600 entries"
    } else {
        "cache key collision or build error"
    }, st11);
    let sp_script = xar_path_join(work, "script_path_check.aln");
    let _wsp = write_file(
        sp_script,
        "(def xa-cli-main () (!io !exec)\n  (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf '%s' \\\"$ALIEN_SCRIPT_PATH\\\"\") \"\")))\n    (print (nth 1 ex))\n    0))\n"
    );
    let r13_sp = xar_m_st_run(base, "--cache-dir", cache_dir, sp_script);
    let want_sp = xar_realpath(sp_script);
    let r13_cold = xar_m_st_run(base, "--cache-dir", cache_dir, fast_script);
    let r13_warm = xar_m_st_run(base, "--cache-dir", cache_dir, fast_script);
    let ok13 = if al_truthy(&(xar_m_rc0(r13_sp))) {
        if (!want_sp.is_none()) {
            if (xar_m_out1(r13_sp) == want_sp) {
                if al_truthy(&(xar_m_ok_out(r13_cold, "fast-ok\n"))) {
                    if al_truthy(&(xar_m_ok_out(r13_warm, "fast-ok\n"))) {
                        (
                            (al_vec_get_or(r13_warm, 3, 0) < al_vec_get_or(r13_cold, 3, 0)) &&
                            (al_vec_get_or(r13_warm, 3, 0) < 50000000)
                        )
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let st13 = xar_st_record(ok13, "fast warm cache hit latency (<50ms) + ALIEN_SCRIPT_PATH", concat("cold=", xar_format_ms(al_vec_get_or(r13_cold, 3, 0)), "ms, warm=", xar_format_ms(al_vec_get_or(r13_warm, 3, 0)), "ms"), st12);
    st13
}

/// Run core self-tests 1-8: cold/warm caching, invalidation, args, exit codes, --build-only, and --no-cache.
// local
// !caps: (!io !fs !exec !try)
fn xar_st_run_core_checks(base: XarStrlist, raw_base: XarStrlist, work: String, lib_dir: String, cache_dir: String, tmp_root: String, mod_leaf: String, app_script: String, args_script: String, exit_script: String) -> Vec<i64> {
    let unused_cache = xar_path_join(work, "unused_nocache_dir");
    let cmd_app = append(base, vec!["--lib-dir", lib_dir, "--cache-dir", cache_dir, app_script]);
    let r1 = xar_st_exec(cmd_app);
    let b1 = xar_m_st_run(base, "--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script);
    let bin1 = xar_trim(al_vec_get_or(b1, 1, ""));
    let stamp1 = xar_st_stamp("%i:%Z", bin1);
    let ok1 = if al_truthy(&(xar_m_ok_out(r1, "val=15\n"))) {
        if al_truthy(&(xar_m_rc0(b1))) {
            if al_truthy(&(xar_regular_file_p(bin1))) {
                xar_regular_file_p(concat(bin1, ".sha256"))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let st1 = xar_st_record(ok1, "cold compile + transitive --lib-dir import", concat("cold=", xar_format_ms(al_vec_get_or(r1, 3, 0)), "ms"), vec![0, 0]);
    let r2 = xar_st_exec(cmd_app);
    let stamp2 = xar_st_stamp("%i:%Z", bin1);
    let ok2 = if al_truthy(&(xar_m_ok_out(r2, "val=15\n"))) {
        (
            (stamp1.len() > 0) &&
            ((stamp1 == stamp2) && (al_vec_get_or(r2, 3, 0) < al_vec_get_or(r1, 3, 0)))
        )
    } else {
        None
    };
    let st2 = xar_st_record(ok2, "warm cache hit (reused + faster)", concat("warm=", xar_format_ms(al_vec_get_or(r2, 3, 0)), "ms vs cold=", xar_format_ms(al_vec_get_or(r1, 3, 0)), "ms"), st1);
    write_file(
        app_script,
        "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n"
    );
    let r3 = xar_st_exec(cmd_app);
    let b3 = xar_m_st_run(base, "--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script);
    let bin3 = xar_trim(al_vec_get_or(b3, 1, ""));
    let ok3 = (if al_truthy(&(xar_m_ok_out(r3, "val2=15\n"))) { (!(bin3 == bin1)) } else { None });
    let st3 = xar_st_record(ok3, "cache invalidation on script change", (if al_truthy(&(ok3)) { "new cache key" } else { concat("out=", al_vec_get_or(r3, 1, "")) }), st2);
    write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n");
    let r4 = xar_st_exec(cmd_app);
    let b4 = xar_m_st_run(base, "--lib-dir", lib_dir, "--cache-dir", cache_dir, "--build-only", app_script);
    let bin4 = xar_trim(al_vec_get_or(b4, 1, ""));
    let ok4 = (if al_truthy(&(xar_m_ok_out(r4, "val2=42\n"))) { (!(bin4 == bin3)) } else { None });
    let st4 = xar_st_record(ok4, "cache invalidation on transitive module change", (if al_truthy(&(ok4)) { "new cache key" } else { concat("out=", al_vec_get_or(r4, 1, "")) }), st3);
    let r5a = xar_m_st_run(
        base,
        "--cache-dir",
        cache_dir,
        args_script,
        "--help",
        "--unknown",
        "-h",
        "--",
        "-j",
        "4"
    );
    let r5b = xar_m_st_run(base, "--cache-dir", cache_dir, "--", args_script, "--help");
    let ok5 = if al_truthy(&(xar_m_ok_out(r5a, "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n"))) {
        xar_m_ok_out(r5b, "(\"--help\")\n")
    } else {
        None
    };
    let st5 = xar_st_record(ok5, "verbatim argument forwarding (--help/--unknown/--)", (if al_truthy(&(ok5)) { "forwarded exact" } else { concat("out=", al_vec_get_or(r5a, 1, "")) }), st4);
    let e0 = xar_m_st_run(base, "--cache-dir", cache_dir, exit_script, "0");
    let e1 = xar_m_st_run(base, "--cache-dir", cache_dir, exit_script, "1");
    let e2 = xar_m_st_run(base, "--cache-dir", cache_dir, exit_script, "2");
    let e42 = xar_m_st_run(base, "--cache-dir", cache_dir, exit_script, "42");
    let ok6 = if al_truthy(&(xar_m_rc0(e0))) {
        (
            (al_vec_get_or(e1, 0, 0) == 1) &&
            ((al_vec_get_or(e2, 0, 0) == 2) && (al_vec_get_or(e42, 0, 0) == 42))
        )
    } else {
        None
    };
    let st6 = xar_st_record(ok6, "exact exit code propagation (0, 1, 2, 42)", concat(xar_m_rc_str(e0), ",", xar_m_rc_str(e1), ",", xar_m_rc_str(e2), ",", xar_m_rc_str(e42)), st5);
    let b7 = xar_m_st_run(base, "--cache-dir", cache_dir, "--build-only", args_script);
    let bin7 = xar_m_out1(b7);
    let d7 = if (al_truthy(&(xar_m_rc0(b7))) &&
            al_truthy(&(xar_abs_path_p(bin7))) &&
            al_truthy(&(xar_executable_p(bin7)))) {
        xar_st_exec(vec![bin7, "direct", "--ok"])
    } else {
        vec![1, "", "", 0]
    };
    let bad7 = xar_m_st_run(base, "--build-only", "--no-cache", args_script);
    let gc_ok = if al_truthy(&(head(xar_parse_args_loop(vec!["--gc-size", "4294967296", args_script], xar_default_opts())))) {
        if al_truthy(&(head(xar_parse_args_loop(vec!["--gc-size", "0", args_script], xar_default_opts())))) {
            (
                (head(xar_parse_args_loop(vec!["--gc-size", "4294967297", args_script], xar_default_opts()))).is_none() &&
                (
                    (head(xar_parse_args_loop(vec!["--gc-size", "2305843009213693953", args_script], xar_default_opts()))).is_none() &&
                    (head(xar_parse_args_loop(vec!["--gc-thresh", "999999999999999999999999", args_script], xar_default_opts()))).is_none()
                )
            )
        } else {
            None
        }
    } else {
        None
    };
    let ok7 = if al_truthy(&(xar_m_rc0(b7))) {
        if al_truthy(&(xar_m_ok_out(d7, "(\"direct\" \"--ok\")\n"))) {
            (if (al_vec_get_or(bad7, 0, 0) == 2) { gc_ok } else { None })
        } else {
            None
        }
    } else {
        None
    };
    let st7 = xar_st_record(ok7, "--build-only direct exec, --no-cache conflict & --gc-size 0..4294967296 bound", if al_truthy(&(ok7)) {
        "verified"
    } else {
        concat("rc=", xar_m_rc_str(b7), "/", xar_m_rc_str(d7), "/", xar_m_rc_str(bad7))
    }, st6);
    let r8a = xar_st_exec_tmpdir(tmp_root, append(base, vec!["--no-cache", args_script, "nocache"]));
    let left8a = xar_st_dir_entry_count(tmp_root);
    let r8b = xar_st_exec_tmpdir(tmp_root, append(base, vec!["--no-cache", exit_script, "42"]));
    let left8b = xar_st_dir_entry_count(tmp_root);
    let r8c = xar_st_exec_env_nocache(tmp_root, append(raw_base, vec!["--cache-dir", unused_cache, args_script, "env-nocache"]));
    let left8c = xar_st_dir_entry_count(tmp_root);
    let r8d = xar_st_exec_env_nocache(tmp_root, append(raw_base, vec!["--cache-dir", cache_dir, "--build-only", args_script]));
    let ok8 = if al_truthy(&(xar_m_ok_out(r8a, "(\"nocache\")\n"))) {
        if (left8a == 0) {
            if (al_vec_get_or(r8b, 0, 0) == 42) {
                if (left8b == 0) {
                    if al_truthy(&(xar_m_ok_out(r8c, "(\"env-nocache\")\n"))) {
                        if (left8c == 0) {
                            if (!al_truthy(&(xar_dir_p(unused_cache)))) {
                                (if al_truthy(&(xar_m_rc0(r8d))) { xar_regular_file_p(xar_m_out1(r8d)) } else { None })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    xar_st_record(ok8, "--no-cache & ALIEN_SCRIPT_NO_CACHE=1 temp dir cleanup", concat("leftover=", left8a.to_string(), ",", left8b.to_string(), ",", left8c.to_string()), st7)
}

/// Run self-test 9: cache and module symlink guards (fail closed on symlinked cache/lib paths, allow symlinked CWD).
// local
// !caps: (!io !fs !exec !try)
fn xar_st_run_symlink_checks(base: XarStrlist, work: String, cache_dir: String, real_sym_tgt: String, sym_cache: String, sym_work: String, args_script: String, st8: Vec<i64>) -> Vec<i64> {
    let r9a = xar_m_st_run(base, "--cache-dir", sym_cache, args_script);
    let r9b = xar_m_st_run(base, "--cache-dir", concat(sym_cache, " "), args_script);
    let r9c = xar_m_st_run_in(sym_cache, base, "--cache-dir", "relcache", args_script);
    let r9e = xar_m_st_run(base, "--cache-dir", xar_path_join(work, "ghost/../sym_cache/sub"), args_script);
    let dang_sym = xar_path_join(work, "dang_sym");
    let _ds9 = sys_exec(vec!["ln", "-s", xar_path_join(real_sym_tgt, "nonexistent"), dang_sym], "");
    let r9j = xar_m_st_run(base, "--cache-dir", xar_path_join(work, "ghost/../sym_cache/.."), args_script);
    let r9k = xar_m_st_run(base, "--cache-dir", xar_path_join(work, "ghost/../dang_sym/.."), args_script);
    let r9l = xar_m_st_run(base, "--cache-dir", xar_path_join(work, "ghost/../dang_sym/../sub"), args_script);
    let sgid_parent = xar_path_join(work, "sgid_parent");
    let _sg1 = sys_mkdir(sgid_parent);
    let _sg2 = sys_exec(vec!["chmod", "--", "2755", sgid_parent], "");
    let r9d = xar_m_st_run(base, "--cache-dir", xar_path_join(sgid_parent, "subcache"), args_script, "sgid-ok");
    let real_cwd9 = xar_path_join(work, "real_cwd9");
    let dang_pwd9 = xar_path_join(work, "dangling_pwd9");
    let _rc9 = sys_mkdir(real_cwd9);
    let _dp9 = sys_exec(vec!["ln", "-s", xar_path_join(work, "no_such_dir/../real_cwd9"), dang_pwd9], "");
    let r9f = xar_st_exec(append(
        vec![
            "/bin/sh",
            "-c",
            "CDPATH=; cd -- \"$1\" && PWD=\"$2\" && export PWD && shift 2 && exec -- \"$@\"",
            "_",
            real_cwd9,
            dang_pwd9
        ],
        base,
        vec!["--cache-dir", "okcache", args_script, "dpwd-ok"]
    ));
    let r9g = xar_m_st_run_in(sym_work, base, "--lib-dir", "lib", "--cache-dir", cache_dir, "./app.aln");
    let r9h = xar_m_st_run_in(work, base, "--lib-dir", "sym_lib", "--cache-dir", cache_dir, "./app.aln");
    let r9i = xar_m_st_run_in(work, base, "--lib-dir", "ghost/../sym_lib", "--cache-dir", cache_dir, "./app.aln");
    let r9m = xar_m_st_run_in(
        work,
        base,
        "--lib-dir",
        "ghost/../sym_lib/../lib",
        "--cache-dir",
        cache_dir,
        "./app.aln"
    );
    let tgt_cnt = xar_st_dir_entry_count(real_sym_tgt);
    let ok9 = if al_truthy(&(xar_m_all_fail_has("symlink", r9a, r9c, r9e, r9j, r9k, r9l, r9h, r9i, r9m))) {
        if al_truthy(&(xar_m_rc0(r9b))) {
            if (tgt_cnt == 0) {
                if al_truthy(&(xar_m_ok_out(r9d, "(\"sgid-ok\")\n"))) {
                    if al_truthy(&(xar_m_ok_out(r9f, "(\"dpwd-ok\")\n"))) {
                        xar_m_ok_out(r9g, "val2=42\n")
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    xar_st_record(ok9, "cache & module symlink guards (cache-cwd fail-closed, mod-cwd ok)", concat("rc=", xar_m_rc_str(r9a), "/", xar_m_rc_str(r9c), "/", xar_m_rc_str(r9e), "/", xar_m_rc_str(r9g), "/", xar_m_rc_str(r9h), "/", xar_m_rc_str(r9i), ", target-entries=", tgt_cnt.to_string()), st8)
}

/// Run self-tests 14-15: --no-typecheck bypass, --strict-types conflict, and typecheck-mode cache key separation.
// local
// !caps: (!io !fs !exec !try)
fn xar_st_run_typecheck_checks(base: XarStrlist, work: String, cache_dir: String, tmp_root: String, args_script: String, notc_script: String, st13: Vec<i64>) -> Vec<i64> {
    let r14a = xar_m_st_run(base, "--cache-dir", cache_dir, notc_script);
    let r14b = xar_m_st_run(base, "--cache-dir", cache_dir, "--no-typecheck", notc_script);
    let r14c = xar_st_exec_tmpdir(tmp_root, append(base, vec!["--no-cache", "--no-typecheck", notc_script]));
    let b14a = xar_m_st_run(base, "--cache-dir", cache_dir, "--build-only", args_script);
    let b14b = xar_m_st_run(base, "--cache-dir", cache_dir, "--no-typecheck", "--build-only", args_script);
    let bin14a = xar_m_out1(b14a);
    let bin14b = xar_m_out1(b14b);
    let ok14 = if (!(al_vec_get_or(r14a, 0, 0) == 0)) {
        if al_truthy(&(al_or(
                xar_str_contains_p(al_vec_get_or(r14a, 2, ""), "Type error"),
                || xar_str_contains_p(al_vec_get_or(r14a, 1, ""), "Type error")
            ))) {
            if al_truthy(&(xar_m_ok_out(r14b, "2\n"))) {
                if al_truthy(&(xar_m_ok_out(r14c, "2\n"))) {
                    if al_truthy(&(xar_m_rc0(b14a))) {
                        if al_truthy(&(xar_m_rc0(b14b))) {
                            if al_truthy(&(xar_regular_file_p(bin14a))) {
                                (if al_truthy(&(xar_regular_file_p(bin14b))) { (!(bin14a == bin14b)) } else { None })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let st14 = xar_st_record(ok14, "--no-typecheck bypass + cache key separation", if al_truthy(&(ok14)) {
        "distinct cache keys"
    } else {
        concat("rc=", xar_m_rc_str(r14a), "/", xar_m_rc_str(r14b), "/", xar_m_rc_str(r14c))
    }, st13);
    let strict_script = xar_path_join(work, "strict_ok.aln");
    let _w15 = write_file(strict_script, "(def xa-cli-main () -> i64 !io (print \"strict-ok\") 0)\n");
    let r15_cf = xar_m_st_run(base, "--strict-types", "--no-typecheck", strict_script);
    let r15_run = xar_m_st_run(base, "--cache-dir", cache_dir, "--strict-types", strict_script);
    let b15d = xar_m_st_run(base, "--cache-dir", cache_dir, "--build-only", strict_script);
    let b15n = xar_m_st_run(base, "--cache-dir", cache_dir, "--no-typecheck", "--build-only", strict_script);
    let b15s = xar_m_st_run(base, "--cache-dir", cache_dir, "--strict-types", "--build-only", strict_script);
    let bin15d = xar_m_out1(b15d);
    let bin15n = xar_m_out1(b15n);
    let bin15s = xar_m_out1(b15s);
    let ok15s = if al_truthy(&(xar_m_fail_has(r15_cf, "--strict-types cannot be combined with --no-typecheck"))) {
        if al_truthy(&(xar_m_ok_out(r15_run, "strict-ok\n"))) {
            if al_truthy(&(xar_m_rc0(b15d))) {
                if al_truthy(&(xar_m_rc0(b15n))) {
                    if al_truthy(&(xar_m_rc0(b15s))) {
                        if al_truthy(&(xar_regular_file_p(bin15d))) {
                            if al_truthy(&(xar_regular_file_p(bin15n))) {
                                if al_truthy(&(xar_regular_file_p(bin15s))) {
                                    ((!(bin15s == bin15d)) && (!(bin15s == bin15n)))
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    xar_st_record(ok15s, "--strict-types flag parsing, --no-typecheck conflict, and distinct cache key", if al_truthy(&(ok15s)) {
        "3 distinct tc/no-tc/strict cache keys"
    } else {
        concat("cf=", xar_m_rc_str(r15_cf), " run=", xar_m_rc_str(r15_run))
    }, st14)
}

/// Execute the 30-check built-in self-test suite in an isolated temporary workspace.
// !caps: (!io !fs !exec !try)
pub fn xar_run_self_test(opts: XarOpts, self_exe: String, self_dir: String, mnts: Val) -> i64 {
    xar_let_ok_with(
        e(xar_err(e, 1)),
        (cli(
            xar_resolve_tool(
                al_map_get_or(opts, "cli", None),
                self_dir,
                vec!["alien"],
                "alien CLI",
                "--cli",
                mnts
            )
        ))(
            compiler(
                xar_resolve_tool(
                    al_map_get_or(opts, "compiler", None),
                    self_dir,
                    vec!["alien-compiler", "xa_stage2"],
                    "compiler",
                    "--compiler",
                    mnts
                )
            ),
            work(xar_mktemp_dir("alien-run-selftest"))
        ),
        {
            let proc_env = xar_load_proc_env();
            let gc_size = al_map_get_or(opts, "gc-size", None);
            let cli_rp = xar_realpath(cli);
            let comp_rp = xar_realpath(compiler);
            let cli_abs = (if (!cli_rp.is_none()) { cli_rp } else { cli });
            let comp_abs = (if (!comp_rp.is_none()) { comp_rp } else { compiler });
            let raw_base = xar_st_base_cmd(self_exe, cli_abs, comp_abs, gc_size);
            let base = if (xar_getenv(proc_env, "ALIEN_SCRIPT_NO_CACHE") == "1") {
                append(vec!["/usr/bin/env", "-u", "ALIEN_SCRIPT_NO_CACHE"], raw_base)
            } else {
                raw_base
            };
            let lib_dir = xar_path_join(work, "lib");
            let sub_dir = xar_path_join(lib_dir, "sub");
            let cache_dir = xar_path_join(work, "cache");
            let tmp_root = xar_path_join(work, "tmproot");
            let real_sym_tgt = xar_path_join(work, "real_cache");
            let sym_cache = xar_path_join(work, "sym_cache");
            let sym_work = xar_path_join(work, "sym_work");
            let sym_lib = xar_path_join(work, "sym_lib");
            let mod_leaf = xar_path_join(sub_dir, "leaf.aln");
            let mod_wrap = xar_path_join(lib_dir, "wrap.aln");
            let app_script = xar_path_join(work, "app.aln");
            let args_script = xar_path_join(work, "args.aln");
            let exit_script = xar_path_join(work, "exit_code.aln");
            let notc_script = xar_path_join(work, "notc.aln");
            sys_mkdir(lib_dir);
            sys_mkdir(sub_dir);
            sys_mkdir(tmp_root);
            sys_mkdir(real_sym_tgt);
            sys_exec(vec!["ln", "-s", real_sym_tgt, sym_cache], "");
            sys_exec(vec!["ln", "-s", work, sym_work], "");
            sys_exec(vec!["ln", "-s", lib_dir, sym_lib], "");
            write_file(mod_leaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n");
            write_file(
                mod_wrap,
                "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n"
            );
            write_file(
                app_script,
                "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n"
            );
            write_file(args_script, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n");
            write_file(
                exit_script,
                "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n"
            );
            write_file(
                notc_script,
                "(def f ((xs (list i64))) -> i64 (len xs))\n(def xa-cli-main () !io\n  (print (str (f (list \"a\" \"b\"))))\n  0)\n"
            );
            let st8 = xar_st_run_core_checks(base, raw_base, work, lib_dir, cache_dir, tmp_root, mod_leaf, app_script, args_script, exit_script);
            let st9 = xar_st_run_symlink_checks(base, work, cache_dir, real_sym_tgt, sym_cache, sym_work, args_script, st8);
            let st13 = xar_st_run_safety_and_speed(base, work, cache_dir, st9);
            let st15s = xar_st_run_typecheck_checks(base, work, cache_dir, tmp_root, args_script, notc_script, st13);
            let st23 = xar_st_run_audit_checks(self_exe, cli_abs, comp_abs, base, work, cache_dir, xar_path_join(work, "fast_hello.aln"), st15s);
            let st_final = xar_st_run_snapshot_checks(cli_abs, base, work, xar_st_run_libcache_checks(cli_abs, base, work, xar_st_run_entry_checks(cli_abs, base, work, st23)));
            xar_rm_temp_dir(work);
            print(concat("alien-run self-test: ", (al_vec_get_or(st_final, 0, 0)).to_string(), " passed, ", (al_vec_get_or(st_final, 1, 1)).to_string(), " failed"));
            if (al_vec_get_or(st_final, 1, 1) == 0) {
                0
            } else {
                1
            }
        }
    )
}

