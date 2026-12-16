// [Alien pure view (rust) | 130 fns, 23 structs | 79 effectful]
// effects: spawn=5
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_reload {
    // export: xaoinfo, xaoinfo-format, xaoinfo-obj-id, xaoinfo-arch, xaoinfo-flags, xaoinfo-text-len, xaoinfo-gdata-len, xaoinfo-cdata-len, xaoinfo-sha256-hex, xaoinfo-byte-len, reload-sha256-hex, reload-validate-xao-bytes, reload-validate-xao-file, reload-build-xao7-bytes, versionspece, versionspec, versionspec-version, versionspec-metadata, versionspec-xao-info, make-version-spec, regmodentry, regmodentry-version, regmodentry-metadata, regmodentry-xao-info, reloadauditentry, reloadauditentry-seq, reloadauditentry-timestamp-ns, reloadauditentry-action, reloadauditentry-from-vsn, reloadauditentry-to-vsn, reloadauditentry-outcome, reloadauditentry-detail, reloadstatus, reloadstatus-version, reloadstatus-suspended, reloadstatus-queued-count, reloadstatus-upgrade-count, reloadstatus-downgrade-count, reloadstatus-rollback-count, reloadstatus-canary-active, reloadstatus-last-error, reloadstatus-shadow-divergences, fleetupgradereport, fleetupgradereport-strategy, fleetupgradereport-target-vsn, fleetupgradereport-upgraded-count, fleetupgradereport-rolled-back-count, fleetupgradereport-completed, fleetupgradereport-committed, fleetupgradereport-error, fleetupgradereport-workers, fleetworkeroutcome, fleetworkeroutcome-version, fleetworkeroutcome-upgrade, fleetworkeroutcome-rollback, fleetworkeroutcome-resume, fleetworkeroutcome-error, modactormsg, modactorpid, reloadregreq, reloadregresp, reloadregpid, reload-registry-start, reload-register-version, reload-load-xao-version, reload-get-version, reload-current-version, reload-history, reload-registry-stop, reloadsrvmsg, reloadsrvreply, reloadsrvpid, srvcall, srvcallreply, srvcallfailed, srvupgrade, srvupgradereply, srvsuspend, srvresume, srvboolreply, srvgetstatus, srvstatusreply, srvstop, srvstopped, reload-server-start, reload-call, reload-call-result, reload-cast, reload-upgrade, reload-downgrade, reload-suspend, reload-suspend-lease, reload-resume, reload-status, reload-server-stop, reload-fleet-start, reload-fleet-upgrade, reload-fleet-stop

    use result as res;

    use acr_supervisor as sup;

    use acr_otp as otp;

    /// Verified metadata extracted from a real XAO7 (.xao2) or XAO1 (.xao) artifact.
    pub struct XaoInfo {
        pub format: Symbol,
        pub obj_id: String,
        pub arch: Symbol,
        pub flags: i64,
        pub text_len: i64,
        pub gdata_len: i64,
        pub cdata_len: i64,
        pub sha256_hex: String,
        pub byte_len: i64,
    }

    pub fn make_xaoinfo(format: Symbol, obj_id: String, arch: Symbol, flags: i64, text_len: i64, gdata_len: i64, cdata_len: i64, sha256_hex: String, byte_len: i64) -> XaoInfo {
        XaoInfo { format, obj_id, arch, flags, text_len, gdata_len, cdata_len, sha256_hex, byte_len }
    }

    /// Convert a 0..15 nibble integer to its lowercase ASCII hex character code.
    // local
    fn hex_nibble(n: i64) -> i64 {
        if (n < 10) {
            al_wrap((48 + n))
        } else {
            al_wrap((87 + n))
        }
    }

    /// Tail-recursively encode a binary byte string into lowercase hexadecimal.
    // local
    fn bytes_to_hex_loop(raw: String, pos: i64, n: i64, acc: Vec<String>) -> String {
        if (pos >= n) {
            bytes_concat(reverse(acc))
        } else {
            let b = al_at(raw, pos);
            let hi = bytes_byte(hex_nibble((b >> 4)));
            let lo = bytes_byte(hex_nibble((b & 15)));
            bytes_to_hex_loop(raw, al_wrap((pos + 1)), n, cons(lo, cons(hi, acc)))
        }
    }

    /// Compute the lowercase 64-character SHA-256 hex digest of an arbitrary byte string.
    pub fn reload_sha256_hex(raw: String) -> String {
        let digest = sha256(raw);
        bytes_to_hex_loop(digest, 0, digest.len(), None)
    }

    /// Return true when section length v is non-negative and within the 256 MiB XAO cap.
    // local
    fn xao_sec_len_ok(v: i64) -> bool {
        ((v >= 0) && (v <= 268435456))
    }

    /// Advance across one packed BTBL field in an XAO7 binary, returning -1 on bounds error.
    // local
    fn xao_btbl_field_end(bin: String, pos: i64, n: i64, clen: i64, need: i64) -> i64 {
        let p1 = al_wrap((pos + 4));
        if (p1 > n) {
            -1
        } else {
            let off = bytes_u32_at(bin, pos);
            if (off == 4294967295) {
                let p2 = al_wrap((p1 + 4));
                if (p2 > n) {
                    -1
                } else {
                    let end = al_wrap((p2 + bytes_u32_at(bin, p1)));
                    if (end <= n) {
                        end
                    } else {
                        -1
                    }
                }
            } else if (al_wrap((off + need)) <= clen) {
                p1
            } else {
                -1
            }
        }
    }

    /// Validate packed XAO7 BTBL framing and .cdata offset bounds without raising.
    // local
    fn xao_validate_btbl(bin: String, pos: i64, n: i64, clen: i64) -> bool {
        if (pos == n) {
            true
        } else if (al_wrap((pos + 8)) > n) {
            None
        } else {
            let clo = bytes_u32_at(bin, pos);
            let name = bytes_u32_at(bin, al_wrap((pos + 4)));
            if ((!(clo == 4294967295)) && (!(name == 4294967295))) {
                if (al_wrap((clo + 16)) <= clen) {
                    (if (name < clen) { xao_validate_btbl(bin, al_wrap((pos + 8)), n, clen) } else { None })
                } else {
                    None
                }
            } else {
                let p1 = xao_btbl_field_end(bin, pos, n, clen, 16);
                if (p1 < 0) {
                    None
                } else {
                    let p2 = xao_btbl_field_end(bin, p1, n, clen, 1);
                    (if (p2 >= 0) { xao_validate_btbl(bin, p2, n, clen) } else { None })
                }
            }
        }
    }

    /// Check that a CAP_CHECKED capability bitmask uses only defined capability bits.
    // local
    fn xao_cchk_mask_ok(v: i64) -> bool {
        (
            (v >= 0) &&
            ((v <= 131071) && (((v & 66559) == v) && (((v & 65536) == 0) || ((v & 1023) > 0))))
        )
    }

    /// Walk a packed XAO7 CAP_CHECKED section and reject malformed framing or forged masks.
    // local
    fn xao_validate_cchk(bin: String, pos: i64, end: i64) -> bool {
        if (pos >= end) {
            (pos == end)
        } else if (al_wrap((pos + 4)) > end) {
            None
        } else {
            let slen = bytes_u32_at(bin, pos);
            if ((slen > 268435456) || (slen > al_wrap((end - al_wrap((pos + 4)))))) {
                None
            } else {
                let vpos = al_wrap((al_wrap((pos + 4)) + slen));
                let npos = al_wrap((vpos + 8));
                if (npos > end) {
                    None
                } else {
                    if (bytes_u32_at(bin, al_wrap((vpos + 4))) == 0) {
                        if al_truthy(&(xao_cchk_mask_ok(bytes_u32_at(bin, vpos)))) {
                            xao_validate_cchk(bin, npos, end)
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Sum the 20 XAO7 u32 section lengths at offsets [8..88), returning -1 if any exceeds cap.
    // local
    fn xao7_sum_sections(raw: String, idx: i64, acc: i64) -> i64 {
        if (idx >= 20) {
            acc
        } else {
            let v = bytes_u32_at(raw, al_wrap((8 + al_wrap((idx * 4)))));
            if (!al_truthy(&(xao_sec_len_ok(v)))) {
                -1
            } else {
                xao7_sum_sections(raw, al_wrap((idx + 1)), al_wrap((acc + v)))
            }
        }
    }

    /// Walk packed [u32 off, u32 len, name] definitions exactly to end. Every offset must lie in
    /// [0, sec-len] below the linker's 29-bit local-reloc limit, and a data section must be non-empty.
    // local
    fn xao7_defs_ok(bin: String, pos: i64, end: i64, sec_len: i64, data: bool) -> bool {
        if (pos == end) {
            true
        } else if (al_wrap((pos + 8)) > end) {
            None
        } else {
            let off = bytes_u32_at(bin, pos);
            let slen = bytes_u32_at(bin, al_wrap((pos + 4)));
            if (off <= sec_len) {
                if (off < 536870912) {
                    if (!(al_truthy(&(data)) && (sec_len == 0))) {
                        if (slen <= al_wrap((end - al_wrap((pos + 8))))) {
                            xao7_defs_ok(bin, al_wrap((al_wrap((pos + 8)) + slen)), end, sec_len, data)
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
        }
    }

    /// Count the packed [u32 len, bytes] relocation symbol names that exactly fill [pos, end), or -1.
    // local
    fn xao7_syms_count(bin: String, pos: i64, end: i64, n: i64) -> i64 {
        if (pos == end) {
            n
        } else if (al_wrap((pos + 4)) > end) {
            -1
        } else {
            let slen = bytes_u32_at(bin, pos);
            if (slen > al_wrap((end - al_wrap((pos + 4))))) {
                -1
            } else {
                xao7_syms_count(bin, al_wrap((al_wrap((pos + 4)) + slen)), end, al_wrap((n + 1)))
            }
        }
    }

    /// A relocation target is a symbol-table index or a local code 0x80000000 | sec << 29 | off whose
    /// offset stays inside that section (lens holds the text, gdata, mdata and cdata lengths).
    // local
    fn xao7_target_ok(target: i64, nsyms: i64, lens: Vec<i64>) -> bool {
        if ((target & 2147483648) == 0) {
            (target < nsyms)
        } else {
            ((target & 536870911) <= al_at(lens, ((target >> 29) & 3)))
        }
    }

    /// Walk 8-byte [u32 site, u32 target] records. The patched field must fit its section: cdata (mode 0)
    /// 8 bytes, x86-64 text (mode 1) 4, AArch64 text (mode 2) a word-aligned 4 except kind-3 ABS64 (8).
    // local
    fn xao7_rels_ok(bin: String, pos: i64, end: i64, sec_len: i64, mode: i64, nsyms: i64, lens: Vec<i64>) -> bool {
        if (pos >= end) {
            (pos == end)
        } else {
            let site = bytes_u32_at(bin, pos);
            let a64 = (mode == 2);
            let kind = (if al_truthy(&(a64)) { (site >> 29) } else { 0 });
            let off = (if al_truthy(&(a64)) { (site & 536870911) } else { site });
            let need = (if ((mode == 0) || (kind == 3)) { 8 } else { 4 });
            if (kind <= 3) {
                if ((!al_truthy(&(a64))) || (kind == 3) || ((off & 3) == 0)) {
                    if (al_wrap((off + need)) <= sec_len) {
                        if al_truthy(&(xao7_target_ok(bytes_u32_at(bin, al_wrap((pos + 4))), nsyms, lens))) {
                            xao7_rels_ok(bin, al_wrap((pos + 8)), end, sec_len, mode, nsyms, lens)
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
        }
    }

    /// Walk packed exports: a [u32 len, name] function, a 16-byte closure and an 8-byte cstring field
    /// (local .cdata offset or external name, as in BTBL), then a u32 arity, exactly filling [pos, end).
    // local
    fn xao7_exports_ok(bin: String, pos: i64, end: i64, clen: i64) -> bool {
        if (pos == end) {
            true
        } else if (al_wrap((pos + 4)) > end) {
            None
        } else {
            let slen = bytes_u32_at(bin, pos);
            if (slen > al_wrap((end - al_wrap((pos + 4))))) {
                None
            } else {
                let p1 = xao_btbl_field_end(bin, al_wrap((al_wrap((pos + 4)) + slen)), end, clen, 16);
                let p2 = (if (p1 < 0) { -1 } else { xao_btbl_field_end(bin, p1, end, clen, 8) });
                if (p2 >= 0) {
                    if (al_wrap((p2 + 4)) <= end) {
                        xao7_exports_ok(bin, al_wrap((p2 + 4)), end, clen)
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Walk packed [u32 len, name, u64 value] uniqueness or capability entries exactly filling [pos, end).
    // local
    fn xao7_u64map_ok(bin: String, pos: i64, end: i64) -> bool {
        if (pos == end) {
            true
        } else if (al_wrap((pos + 12)) > end) {
            None
        } else {
            let slen = bytes_u32_at(bin, pos);
            if (slen <= al_wrap((end - al_wrap((pos + 12))))) {
                xao7_u64map_ok(bin, al_wrap((al_wrap((pos + 12)) + slen)), end)
            } else {
                None
            }
        }
    }

    /// Validate the internal framing the linker parses after decoding: definition tables, relocation
    /// tables (sites and targets), relocation symbols, exports, and the uniqueness/capability tables.
    // local
    fn xao7_tables_ok(raw: String, pos: Vec<i64>, lens: Vec<i64>, is_a64: bool) -> bool {
        let nsyms = xao7_syms_count(raw, al_at(pos, 12), al_at(pos, 13), 0);
        if al_truthy(&(xao7_defs_ok(raw, al_at(pos, 6), al_at(pos, 7), al_at(lens, 0), None))) {
            if al_truthy(&(xao7_defs_ok(raw, al_at(pos, 7), al_at(pos, 8), al_at(lens, 1), true))) {
                if al_truthy(&(xao7_defs_ok(raw, al_at(pos, 8), al_at(pos, 9), al_at(lens, 2), true))) {
                    if al_truthy(&(xao7_defs_ok(raw, al_at(pos, 9), al_at(pos, 10), al_at(lens, 3), true))) {
                        if al_truthy(&(xao7_defs_ok(raw, al_at(pos, 14), al_at(pos, 15), al_at(lens, 3), true))) {
                            if (nsyms >= 0) {
                                if al_truthy(&(xao7_rels_ok(raw, al_at(pos, 10), al_at(pos, 11), al_at(lens, 0), (if al_truthy(&(is_a64)) { 2 } else { 1 }), nsyms, lens))) {
                                    if al_truthy(&(xao7_rels_ok(raw, al_at(pos, 11), al_at(pos, 12), al_at(lens, 3), 0, nsyms, lens))) {
                                        if al_truthy(&(xao7_exports_ok(raw, al_at(pos, 13), al_at(pos, 14), al_at(lens, 3)))) {
                                            if al_truthy(&(xao7_u64map_ok(raw, al_at(pos, 15), al_at(pos, 16)))) {
                                                if al_truthy(&(xao7_u64map_ok(raw, al_at(pos, 16), al_at(pos, 17)))) {
                                                    xao7_u64map_ok(raw, al_at(pos, 17), al_at(pos, 18))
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
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Start offsets of the 20 XAO7 sections (plus the payload end), accumulated from the header lengths.
    // local
    fn xao7_positions(raw: String, idx: i64, p: i64, acc: Vec<i64>) -> Vec<i64> {
        if (idx > 20) {
            reverse(acc).clone()
        } else {
            xao7_positions(raw, al_wrap((idx + 1)), if (idx < 20) {
                al_wrap((p + bytes_u32_at(raw, al_wrap((8 + al_wrap((idx * 4)))))))
            } else {
                p
            }, cons(p, acc))
        }
    }

    /// Validate a binary XAO7 (.xao2) payload against header, alignment, framing, and arch rules.
    // local
    fn validate_xao7_bytes(raw: String, actual_sha: String, expected_arch: Option<Symbol>) -> res::Result<XaoInfo, String> {
        let n = raw.len();
        if (n < 92) {
            res::err("xao7: truncated header (< 92 bytes)")
        } else {
            let flags = bytes_u32_at(raw, 4);
            let is_a64 = (!((flags & 16) == 0));
            let arch = (if al_truthy(&(is_a64)) { sym("aarch64") } else { sym("x86-64") });
            let sec_sum = xao7_sum_sections(raw, 0, 0);
            if (!((flags & -32) == 0)) {
                res::err("xao7: reserved header flag bits set")
            } else if (sec_sum < 0) {
                res::err("xao7: section length exceeds 256 MiB cap")
            } else if (!(al_wrap((92 + sec_sum)) == n)) {
                res::err("xao7: payload length mismatch or truncated")
            } else {
                let l_id = bytes_u32_at(raw, 8);
                let l_in = bytes_u32_at(raw, 12);
                let l_tb = bytes_u32_at(raw, 16);
                let l_gb = bytes_u32_at(raw, 20);
                let l_mb = bytes_u32_at(raw, 24);
                let l_cb = bytes_u32_at(raw, 28);
                let l_tr = bytes_u32_at(raw, 48);
                let l_cr = bytes_u32_at(raw, 52);
                let ute_raw = bytes_u32_at(raw, 88);
                let has_ute = (!(ute_raw == 4294967295));
                let pos = xao7_positions(raw, 0, 92, None);
                let p_cc = al_at(pos, 18);
                let p_bt = al_at(pos, 19);
                if (l_id == 0) {
                    res::err("xao7: empty obj_id")
                } else if (!(al_eq(((flags & 2) == 0), (l_in == 0)))) {
                    res::err("xao7: init flag does not match init_sym length")
                } else if (al_truthy(&(is_a64)) && (!((l_tb & 3) == 0))) {
                    res::err("xao7: AArch64 .text length is not 4-byte aligned")
                } else if ((!((l_tr & 7) == 0)) || (!((l_cr & 7) == 0))) {
                    res::err("xao7: relocation table length not a multiple of 8")
                } else if (al_truthy(&(has_ute)) &&
                    ((ute_raw < 0) || (ute_raw > l_tb) || (al_truthy(&(is_a64)) && (!((ute_raw & 3) == 0))))) {
                    res::err("xao7: invalid user_text_end")
                } else if (!(al_truthy(&(xao_validate_cchk(raw, p_cc, p_bt))))) {
                    res::err("xao7: malformed cchk capability section")
                } else if (!(al_truthy(&(xao_validate_btbl(raw, p_bt, n, l_cb))))) {
                    res::err("xao7: malformed btbl section")
                } else if (!(al_truthy(&(xao7_tables_ok(raw, pos, (vec![l_tb, l_gb, l_mb, l_cb]).clone(), is_a64))))) {
                    res::err("xao7: malformed definition, relocation, symbol, export or table section")
                } else if ((!expected_arch.is_none()) && (!(al_eq(arch, expected_arch)))) {
                    res::err(concat("xao7: arch mismatch (got ", arch.to_string(), ", expected ", expected_arch.to_string(), ")"))
                } else {
                    res::ok(
                        make_xaoinfo(
                            sym("xao7"),
                            (&raw[92..al_wrap((92 + l_id))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                            arch,
                            flags,
                            l_tb,
                            l_gb,
                            l_cb,
                            actual_sha,
                            n
                        )
                    )
                }
            }
        }
    }

    /// Return true when every character in s[pos..end) is an ASCII hexadecimal digit.
    // local
    fn hex_chars_ok(s: String, pos: i64, end: i64) -> bool {
        if (pos >= end) {
            true
        } else {
            let c = al_at(s, pos);
            if (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102)) || ((c >= 65) && (c <= 70))) {
                hex_chars_ok(s, al_wrap((pos + 1)), end)
            } else {
                None
            }
        }
    }

    /// Parse a decimal bounded by cap, checking each digit before multiplying.
    // local
    fn parse_nonneg_dec(s: String, pos: i64, acc: i64, cap: i64) -> i64 {
        if (pos == s.len()) {
            acc
        } else {
            let d = al_wrap((al_at(s, pos) - 48));
            if ((d < 0) || (d > 9) || (d > cap) || (acc > al_div(al_wrap((cap - d)), 10))) {
                -1
            } else {
                parse_nonneg_dec(s, al_wrap((pos + 1)), al_wrap((al_wrap((acc * 10)) + d)), cap)
            }
        }
    }

    /// Match the linker's horizontal whitespace when tokenizing directives.
    // local
    fn xao_space(c: i64) -> bool {
        ((c == 32) || ((c == 9) || (c == 13)))
    }

    /// Walk to the next whitespace/non-whitespace transition within a line.
    // local
    fn xao_token_end(s: String, i: i64, end: i64, space: bool) -> i64 {
        if ((i >= end) || (!(al_eq(xao_space(al_at(s, i)), space)))) {
            i
        } else {
            xao_token_end(s, al_wrap((i + 1)), end, space)
        }
    }

    /// Read up to the largest legal directive arity, using an extra token to detect overflow.
    // local
    fn xao_tokens(s: String, i: i64, end: i64, left: i64, rev: Vec<String>) -> Vec<String> {
        let start = xao_token_end(s, i, end, true);
        if ((start == end) || (left == 0)) {
            reverse(rev)
        } else {
            let stop = xao_token_end(s, start, end, None);
            xao_tokens(s, stop, end, al_wrap((left - 1)), cons((&s[start..stop] /* approximate: byte-string sub, panics off a UTF-8 boundary */), rev))
        }
    }

    /// Keep section lengths and definition/relocation bounds for final cross-checks.
    pub struct Xao1Bound {
        pub section: String,
        pub offset: i64,
        pub width: i64,
        pub arch: Option<Symbol>,
        pub reference: Option<String>,
    }

    pub fn make_xao1bound(section: String, offset: i64, width: i64, arch: Option<Symbol>, reference: Option<String>) -> Xao1Bound {
        Xao1Bound { section, offset, width, arch, reference }
    }

    /// Accept the same name escapes as the linker without allocating a decoded name.
    // local
    fn xao1_name_ok(s: String, pos: i64) -> bool {
        if (pos == s.len()) {
            true
        } else if (!(al_at(s, pos) == 92)) {
            xao1_name_ok(s, al_wrap((pos + 1)))
        } else if (s == "\\e") {
            true
        } else if (al_wrap((pos + 1)) >= s.len()) {
            None
        } else {
            let c = al_at(s, al_wrap((pos + 1)));
            if ((c == 92) || (c == 115) || (c == 116) || (c == 110) || (c == 114)) {
                xao1_name_ok(s, al_wrap((pos + 2)))
            } else {
                None
            }
        }
    }

    /// Classify section offsets so definitions and relocations are checked after scanning.
    // local
    fn xao1_bound(tag: String, a: String, b: String) -> Option<Xao1Bound> {
        if ((tag == "TEXT_DEF") || (tag == "GDATA_DEF") || (tag == "CDATA_DEF") || (tag == "MDATA_DEF")) {
            if al_truthy(&(xao1_name_ok(a, 0))) {
                make_xao1bound(
                    concat((&tag[0..al_wrap((tag.len() - 3))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "HEX"),
                    parse_nonneg_dec(b, 0, 0, 268435456),
                    0,
                    None,
                    None
                )
            } else {
                None
            }
        } else if (tag == "CDATA_REL64") {
            if al_truthy(&(xao1_name_ok(b, 0))) {
                make_xao1bound("CDATA_HEX", parse_nonneg_dec(a, 0, 0, 268435456), 8, None, None)
            } else {
                None
            }
        } else if (tag == "TEXT_REL32") {
            if al_truthy(&(xao1_name_ok(b, 0))) {
                make_xao1bound("TEXT_HEX", parse_nonneg_dec(a, 0, 0, 268435456), 4, sym("x86-64"), None)
            } else {
                None
            }
        } else if ((tag == "TEXT_REL_A64_CALL26") ||
            (tag == "TEXT_REL_A64_JUMP26") ||
            (tag == "TEXT_REL_A64_ADR21") ||
            (tag == "TEXT_REL_A64_ABS64")) {
            let off = parse_nonneg_dec(a, 0, 0, 268435456);
            let abs64 = (tag == "TEXT_REL_A64_ABS64");
            if (al_truthy(&(xao1_name_ok(b, 0))) && (al_truthy(&(abs64)) || ((off & 3) == 0))) {
                make_xao1bound("TEXT_HEX", off, (if al_truthy(&(abs64)) { 8 } else { 4 }), sym("aarch64"), None)
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Reject unknown directives, bad arities, and invalid numeric metadata arguments.
    // local
    fn xao1_metadata_ok(tag: String, n: i64, a: String, b: String, args: Vec<String>) -> bool {
        if (tag == "INIT") {
            (n <= 1)
        } else if (tag == "BTBL") {
            if (n == 2) {
                (if al_truthy(&(xao1_name_ok(a, 0))) { xao1_name_ok(b, 0) } else { None })
            } else {
                None
            }
        } else if (tag == "EXPORT") {
            if (n == 4) {
                if al_truthy(&(xao1_name_ok(a, 0))) {
                    if al_truthy(&(xao1_name_ok(b, 0))) {
                        if al_truthy(&(xao1_name_ok(nth(2, args), 0))) {
                            (parse_nonneg_dec(nth(3, args), 0, 0, 1000000000000000) >= 0)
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
        } else if ((tag == "EFF_ESCAPE") || (tag == "PURE_IND_CALL")) {
            ((n == 1) && ((a == "0") || (a == "1")))
        } else if ((tag == "UNIQ_EXPORT") ||
            (tag == "UNIQ_CHECKED") ||
            (tag == "CAP_EXPORT") ||
            (tag == "CAP_CHECKED")) {
            if (n == 2) {
                if al_truthy(&(xao1_name_ok(a, 0))) {
                    {
                        let v = parse_nonneg_dec(b, 0, 0, 1152921504606846975);
                        if (v >= 0) {
                            (if (!(tag == "CAP_CHECKED")) { true } else { xao_cchk_mask_ok(v) })
                        } else {
                            None
                        }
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
    }

    /// Resolve BTBL/EXPORT cdata fields, using -2 for symbols that will be linked externally.
    // local
    fn xao1_ref_offset(name: String, sizes: HashMap<String, i64>) -> i64 {
        if al_truthy(&(string_eq_at(name, 0, "@cdata+"))) {
            if (name.len() == 7) {
                -1
            } else {
                parse_nonneg_dec(name, 7, 0, 268435456)
            }
        } else {
            al_map_get_or(sizes, concat("CDATA_DEF:", name), -2)
        }
    }

    /// Key of a directive or definition name that may appear only once, since the linker silently keeps
    /// the last copy (INIT, flags, any *_DEF symbol, case-folded UNIQ/CAP names); nil when it may repeat.
    // local
    fn xao1_once_key(tag: String, a: String) -> Option<String> {
        if ((tag == "INIT") || (tag == "EFF_ESCAPE") || (tag == "PURE_IND_CALL")) {
            tag
        } else if ((tag == "TEXT_DEF") || (tag == "GDATA_DEF") || (tag == "CDATA_DEF") || (tag == "MDATA_DEF")) {
            concat("DEF:", a)
        } else if ((tag == "UNIQ_EXPORT") ||
            (tag == "UNIQ_CHECKED") ||
            (tag == "CAP_EXPORT") ||
            (tag == "CAP_CHECKED")) {
            concat(tag, ":", string_downcase(a))
        } else {
            None
        }
    }

    /// Record a once-only key in the scan table.
    // local
    fn xao1_mark(sizes: HashMap<String, i64>, key: Option<String>) -> HashMap<String, i64> {
        if key.is_none() {
            sizes
        } else {
            map_put(sizes, key, 1)
        }
    }

    /// Check deferred section offset bounds and relocation/architecture consistency.
    // local
    fn xao1_bounds_ok(bounds: Vec<Xao1Bound>, sizes: HashMap<String, i64>, arch: Symbol) -> bool {
        if bounds.is_none() {
            true
        } else {
            let b = head(bounds);
            let sec = xao1bound_section(b);
            let size = al_map_get_or(sizes, sec, 0);
            let ref_ = xao1bound_reference(b);
            let off = (if ref_.is_none() { xao1bound_offset(b) } else { xao1_ref_offset(ref_, sizes) });
            let kind = xao1bound_arch(b);
            if ((off == -2) ||
                    ((off >= 0) &&
                        (al_wrap((off + xao1bound_width(b))) <= size) &&
                        ((size > 0) || (sec == "TEXT_HEX")))) {
                if (kind.is_none() || al_eq(kind, arch)) {
                    xao1_bounds_ok(tail(bounds), sizes, arch)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }

    /// Compare decoded byte counts to declarations, allowing omitted empty data sections.
    // local
    fn xao1_section_ok(sizes: HashMap<String, i64>, decl: String, hex: String) -> bool {
        (al_map_get_or(sizes, decl, al_map_get_or(sizes, hex, 0)) == al_map_get_or(sizes, hex, 0))
    }

    /// Scan XAO1 directives through EOF, rejecting any non-whitespace after END.
    // local
    fn scan_xao1_lines(raw: String, pos: i64, id: String, arch: Option<Symbol>, sizes: HashMap<String, i64>, bounds: Vec<Xao1Bound>, done: bool, sha: String, expected: Option<Symbol>) -> res::Result<XaoInfo, String> {
        let n = raw.len();
        if (pos >= n) {
            let target = (if arch.is_none() { sym("x86-64") } else { arch });
            let text = al_map_get_or(sizes, "TEXT_HEX", -1);
            let ute = al_map_get_or(sizes, "USER_TEXT_END", 0);
            if (!al_truthy(&(done))) {
                res::err("xao1: missing END terminator")
            } else if ((text < 0) ||
                (!sizes.contains_key("TEXT_LEN")) ||
                (!(al_truthy(&(xao1_section_ok(sizes, "TEXT_LEN", "TEXT_HEX"))))) ||
                (!(al_truthy(&(xao1_section_ok(sizes, "GDATA_LEN", "GDATA_HEX"))))) ||
                (!(al_truthy(&(xao1_section_ok(sizes, "MDATA_LEN", "MDATA_HEX"))))) ||
                (!(al_truthy(&(xao1_section_ok(sizes, "CDATA_LEN", "CDATA_HEX")))))) {
                res::err("xao1: section length mismatch")
            } else if ((ute > text) ||
                (al_eq(target, sym("aarch64")) && ((!((text & 3) == 0)) || (!((ute & 3) == 0))))) {
                res::err("xao1: invalid text alignment or USER_TEXT_END")
            } else if (!(al_truthy(&(xao1_bounds_ok(bounds, sizes, target))))) {
                res::err("xao1: invalid section offset")
            } else if ((!expected.is_none()) && (!(al_eq(target, expected)))) {
                res::err("xao1: arch mismatch")
            } else {
                res::ok(
                    make_xaoinfo(
                        sym("xao1"),
                        id,
                        target,
                        0,
                        text,
                        al_map_get_or(sizes, "GDATA_HEX", 0),
                        al_map_get_or(sizes, "CDATA_HEX", 0),
                        sha,
                        n
                    )
                )
            }
        } else {
            let nl = string_find(raw, "\n", pos);
            let end = (if (nl < 0) { n } else { nl });
            let next = (if (nl < 0) { n } else { al_wrap((nl + 1)) });
            let tokens = xao_tokens(raw, pos, end, 6, None);
            if tokens.is_none() {
                scan_xao1_lines(raw, next, id, arch, sizes, bounds, done, sha, expected)
            } else {
                let tag = head(tokens);
                let args = tail(tokens);
                let argc = args.len();
                let a = (if args.is_none() { "" } else { head(args) });
                let b = (if (argc < 2) { "" } else { nth(1, args) });
                if al_truthy(&(done)) {
                    res::err("xao1: trailing tokens after END")
                } else if ((tag == "END") && (argc == 0)) {
                    scan_xao1_lines(raw, next, id, arch, sizes, bounds, true, sha, expected)
                } else if (tag == "ARCH") {
                    if (al_truthy(&(arch)) || (!(argc == 1))) {
                        res::err("xao1: duplicate or malformed ARCH")
                    } else if (a == "aarch64") {
                        scan_xao1_lines(raw, next, id, sym("aarch64"), sizes, bounds, None, sha, expected)
                    } else if (a == "x86_64") {
                        scan_xao1_lines(raw, next, id, sym("x86-64"), sizes, bounds, None, sha, expected)
                    } else {
                        res::err("xao1: unknown ARCH (the linker accepts aarch64 or x86_64)")
                    }
                } else if ((tag == "TEXT_LEN") ||
                    (tag == "GDATA_LEN") ||
                    (tag == "CDATA_LEN") ||
                    (tag == "MDATA_LEN") ||
                    (tag == "USER_TEXT_END")) {
                    let v = parse_nonneg_dec(a, 0, 0, 268435456);
                    if (sizes.contains_key(tag) || (!(argc == 1)) || (v < 0)) {
                        res::err(concat("xao1: duplicate or invalid ", tag))
                    } else {
                        scan_xao1_lines(raw, next, id, arch, map_put(sizes, tag, v), bounds, None, sha, expected)
                    }
                } else if ((tag == "TEXT_HEX") || (tag == "GDATA_HEX") || (tag == "CDATA_HEX") || (tag == "MDATA_HEX")) {
                    let h = a.len();
                    if (sizes.contains_key(tag) ||
                        (argc > 1) ||
                        (h > 536870912) ||
                        (!((h & 1) == 0)) ||
                        (!(al_truthy(&(hex_chars_ok(a, 0, h)))))) {
                        res::err(concat("xao1: duplicate or invalid ", tag))
                    } else {
                        scan_xao1_lines(raw, next, id, arch, map_put(sizes, tag, (h >> 1)), bounds, None, sha, expected)
                    }
                } else {
                    let bound = (if (argc == 2) { xao1_bound(tag, a, b) } else { None });
                    let once = xao1_once_key(tag, a);
                    if ((!once.is_none()) && sizes.contains_key(once)) {
                        res::err(concat("xao1: duplicate ", tag, " ", a))
                    } else if al_truthy(&(bound)) {
                        let table = if (tag == "CDATA_DEF") {
                            map_put(sizes, concat("CDATA_DEF:", a), xao1bound_offset(bound))
                        } else {
                            sizes
                        };
                        scan_xao1_lines(raw, next, id, arch, xao1_mark(table, once), cons(bound, bounds), None, sha, expected)
                    } else if al_truthy(&(xao1_metadata_ok(tag, argc, a, b, args))) {
                        let export = (tag == "EXPORT");
                        let checked = if (al_truthy(&(export)) || (tag == "BTBL")) {
                            cons(
                                make_xao1bound("CDATA_HEX", 0, 16, None, (if al_truthy(&(export)) { b } else { a })),
                                cons(
                                    make_xao1bound(
                                        "CDATA_HEX",
                                        0,
                                        (if al_truthy(&(export)) { 8 } else { 1 }),
                                        None,
                                        (if al_truthy(&(export)) { nth(2, args) } else { b })
                                    ),
                                    bounds
                                )
                            )
                        } else {
                            bounds
                        };
                        scan_xao1_lines(raw, next, id, arch, xao1_mark(sizes, once), checked, None, sha, expected)
                    } else {
                        res::err(concat("xao1: unknown or malformed directive ", tag))
                    }
                }
            }
        }
    }

    /// Validate an XAO1 manifest without decoding or loading executable sections.
    // local
    fn validate_xao1_bytes(raw: String, sha: String, expected_arch: Option<Symbol>) -> res::Result<XaoInfo, String> {
        let nl = string_find(raw, "\n", 0);
        let header = (if (nl < 0) { None } else { xao_tokens(raw, 0, nl, 3, None) });
        let sizes: HashMap<String, i64> = HashMap::new();
        if ((header.len() == 2) && (head(header) == "XAO1")) {
            scan_xao1_lines(raw, al_wrap((nl + 1)), nth(1, header), None, sizes, None, None, sha, expected_arch)
        } else {
            res::err("xao1: malformed header")
        }
    }

    /// Verify an XAO manifest against a required SHA-256 digest and optional target architecture.
    pub fn reload_validate_xao_bytes(raw: String, expected_sha256: Option<String>, expected_arch: Option<Symbol>) -> res::Result<XaoInfo, String> {
        if (expected_sha256.is_none() || (expected_sha256.len() == 0)) {
            res::err("xao: expected sha256 is required")
        } else {
            let actual_sha = reload_sha256_hex(raw);
            if (!(actual_sha == expected_sha256)) {
                res::err("xao: sha256 mismatch")
            } else if al_truthy(&(string_eq_at(raw, 0, "XAO7"))) {
                validate_xao7_bytes(raw, actual_sha, expected_arch)
            } else if al_truthy(&(string_eq_at(raw, 0, "XAO1"))) {
                validate_xao1_bytes(raw, actual_sha, expected_arch)
            } else {
                res::err("xao: unrecognized magic (expected XAO7 or XAO1)")
            }
        }
    }

    /// Verify a regular file below the 64 MiB cap. Use a stable path in a trusted directory:
    /// the ACR filesystem API cannot atomically open, stat and bound a read on one descriptor.
    // !caps: (!fs-ro !try)
    pub fn reload_validate_xao_file(path: String, expected_sha256: Option<String>, expected_arch: Option<Symbol>) -> res::Result<XaoInfo, String> {
        if (expected_sha256.is_none() || (expected_sha256.len() == 0)) {
            res::err("xao: expected sha256 is required")
        } else {
            let r = xa_try(
                (|| -> Option<String> {
                    let st = sys_stat(path);
                    if ((!st.is_none()) && ((nth(2, st) & 61440) == 32768) && (head(st) > 0) && (head(st) <= 67108864)) {
                        read_file(path)
                    } else {
                        None
                    }
                })
            );
            if (vecp(r) &&
                al_eq(al_at(r, 0), sym("ok")) &&
                stringp(al_at(r, 1)) &&
                ((al_at(r, 1)).len() <= 67108864)) {
                reload_validate_xao_bytes(al_at(r, 1), expected_sha256, expected_arch)
            } else {
                res::err(concat("xao: expected a readable regular file of 1 to 67108864 bytes: ", path))
            }
        }
    }

    /// Build a minimal valid XAO7 binary object with the given obj-id, arch, and section bytes.
    pub fn reload_build_xao7_bytes(obj_id: String, arch: Symbol, text_bytes: String, gdata_bytes: String, cdata_bytes: String) -> String {
        let flags = (if al_eq(arch, sym("aarch64")) { 16 } else { 0 });
        bytes_concat(
            vec![
                "XAO7",
                bytes_u32(flags),
                bytes_u32(obj_id.len()),
                bytes_u32(0),
                bytes_u32(text_bytes.len()),
                bytes_u32(gdata_bytes.len()),
                bytes_u32(0),
                bytes_u32(cdata_bytes.len()),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(0),
                bytes_u32(4294967295),
                obj_id,
                text_bytes,
                gdata_bytes,
                cdata_bytes
            ]
        )
    }

    /// Descriptor for one versioned actor behavior module supporting hot upgrade and rollback.
    /// The !e parameter publishes the behavior callbacks' capabilities, so the whole reload path
    /// invokes them through statically checked calls instead of dynamic dispatch.
    pub struct VersionSpecE<S, Q, R, K, X> {
        pub version: Symbol,
        pub handle_call: Box<dyn Fn(S, Q) -> (S, R)>,
        pub handle_cast: Box<dyn Fn(S, K) -> S>,
        pub code_change: Box<dyn Fn(Symbol, S, X) -> res::Result<S, String>>,
        pub rollback_fn: Option<Box<dyn Fn(Symbol, Symbol, S) -> S>>,
        pub health_check: Option<Box<dyn Fn(S) -> res::Result<bool, String>>>,
        pub metadata: HashMap<Symbol, String>,
        pub xao_info: Option<XaoInfo>,
    }

    pub fn make_versionspece<S, Q, R, K, X>(version: Symbol, handle_call: Box<dyn Fn(S, Q) -> (S, R)>, handle_cast: Box<dyn Fn(S, K) -> S>, code_change: Box<dyn Fn(Symbol, S, X) -> res::Result<S, String>>, rollback_fn: Option<Box<dyn Fn(Symbol, Symbol, S) -> S>>, health_check: Option<Box<dyn Fn(S) -> res::Result<bool, String>>>, metadata: HashMap<Symbol, String>, xao_info: Option<XaoInfo>) -> VersionSpecE<S, Q, R, K, X> {
        VersionSpecE { version, handle_call, handle_cast, code_change, rollback_fn, health_check, metadata, xao_info }
    }

    /// Backwards-compatible 5-parameter spelling of a spec whose callbacks publish no effects:
    /// only this instantiation pays for dynamic invocation.
    pub type VersionSpec<S, Q, R, K, X> = VersionSpecE<S, Q, R, K, X>;

    /// Stable accessor name for the version symbol at any effect instantiation. Reading a field runs no
    /// callback, so it stays pure like the pre-port struct accessor (a !dyn spec must not demand !dyn here).
    // !caps: !e
    pub fn versionspec_version<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>) -> Symbol {
        versionspece_version(spec)
    }

    /// Stable, pure accessor name for the release metadata at any effect instantiation.
    // !caps: !e
    pub fn versionspec_metadata<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>) -> HashMap<Symbol, String> {
        versionspece_metadata(spec)
    }

    /// Stable, pure accessor name for the attached artifact record at any effect instantiation.
    // !caps: !e
    pub fn versionspec_xao_info<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>) -> Option<XaoInfo> {
        versionspece_xao_info(spec)
    }

    /// Convenience constructor for a VersionSpecE without an attached XAO artifact.
    // !caps: !e
    pub fn make_version_spec<S, Q, R, K, X>(version: Symbol, handle_call: impl Fn(S, Q) -> (S, R), handle_cast: impl Fn(S, K) -> S, code_change: impl Fn(Symbol, S, X) -> res::Result<S, String>, rollback_fn: Option<Box<dyn Fn(Symbol, Symbol, S) -> S>>, health_check: Option<Box<dyn Fn(S) -> res::Result<bool, String>>>, metadata: HashMap<Symbol, String>) -> VersionSpecE<S, Q, R, K, X> {
        make_versionspece(
            version,
            handle_call,
            handle_cast,
            code_change,
            rollback_fn,
            health_check,
            metadata,
            None
        )
    }

    /// Structured audit record capturing every registry and lifecycle reload transition.
    pub struct ReloadAuditEntry {
        pub seq: i64,
        pub timestamp_ns: i64,
        pub action: Symbol,
        pub from_vsn: Option<Symbol>,
        pub to_vsn: Symbol,
        pub outcome: Symbol,
        pub detail: String,
    }

    pub fn make_reloadauditentry(seq: i64, timestamp_ns: i64, action: Symbol, from_vsn: Option<Symbol>, to_vsn: Symbol, outcome: Symbol, detail: String) -> ReloadAuditEntry {
        ReloadAuditEntry { seq, timestamp_ns, action, from_vsn, to_vsn, outcome, detail }
    }

    /// Point-in-time status snapshot returned by reload-status.
    pub struct ReloadStatus {
        pub version: Symbol,
        pub suspended: bool,
        pub queued_count: i64,
        pub upgrade_count: i64,
        pub downgrade_count: i64,
        pub rollback_count: i64,
        pub canary_active: bool,
        pub last_error: String,
        pub shadow_divergences: i64,
    }

    pub fn make_reloadstatus(version: Symbol, suspended: bool, queued_count: i64, upgrade_count: i64, downgrade_count: i64, rollback_count: i64, canary_active: bool, last_error: String, shadow_divergences: i64) -> ReloadStatus {
        ReloadStatus { version, suspended, queued_count, upgrade_count, downgrade_count, rollback_count, canary_active, last_error, shadow_divergences }
    }

    /// Per-worker result in input order, including unconfirmed status/restore/resume.
    pub struct FleetWorkerOutcome {
        pub version: Option<Symbol>,
        pub upgrade: Symbol,
        pub rollback: Symbol,
        pub resume: Symbol,
        pub error: String,
    }

    pub fn make_fleetworkeroutcome(version: Option<Symbol>, upgrade: Symbol, rollback: Symbol, resume: Symbol, error: String) -> FleetWorkerOutcome {
        FleetWorkerOutcome { version, upgrade, rollback, resume, error }
    }

    /// Summary returned by reload-fleet-upgrade after a canary or atomic fleet rollout.
    pub struct FleetUpgradeReport {
        pub strategy: Symbol,
        pub target_vsn: Symbol,
        pub upgraded_count: i64,
        pub rolled_back_count: i64,
        pub committed: bool,
        pub completed: bool,
        pub error: String,
        pub workers: Vec<FleetWorkerOutcome>,
    }

    pub fn make_fleetupgradereport(strategy: Symbol, target_vsn: Symbol, upgraded_count: i64, rolled_back_count: i64, committed: bool, completed: bool, error: String, workers: Vec<FleetWorkerOutcome>) -> FleetUpgradeReport {
        FleetUpgradeReport { strategy, target_vsn, upgraded_count, rolled_back_count, committed, completed, error, workers }
    }

    /// Format a caught xa-try error vector into a human-readable error string.
    // local
    fn try_err_str<A>(r: A) -> String {
        if (vecp(r) && (r.len() >= 2)) {
            let payload = r[1];
            if stringp(payload) {
                payload
            } else {
                format_sexp(payload)
            }
        } else {
            "unknown exception"
        }
    }

    /// Correlated replies use a one-shot inbox for each public operation.
    #[derive(Debug, Clone, PartialEq)]
    pub enum ReloadSrvReply<R> {
        SrvCallReply(i64, R),
        SrvCallFailed(i64, String),
        SrvUpgradeReply(i64, res::Result<Symbol, String>),
        SrvBoolReply(i64, bool),
        SrvStatusReply(i64, ReloadStatus),
        SrvRestored(i64, Symbol),
        SrvStopped(i64),
        SrvRpcDone(Pid<Symbol>, Option<ReloadSrvReply<R>>),
    }

    /// A worker returns exactly one typed value or a failure before exiting. WorkRefused is produced
    /// only by the server itself, when an operation could not be forwarded and no user code ran.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WorkValue<S, R> {
        WorkCall(S, R),
        WorkState(S),
        WorkHealth,
        WorkRefused(String),
    }

    /// Mailbox commands carry absolute monotonic deadlines on mutations that can arrive late.
    #[derive(Debug, Clone, PartialEq)]
    pub enum ReloadSrvMsg<S, Q, R, K, X> {
        SrvCall(i64, Pid<ReloadSrvReply<R>>, Q),
        SrvCast(K),
        SrvUpgrade(i64, Pid<ReloadSrvReply<R>>, Symbol, X, i64, i64, Option<Pid<Symbol>>, bool),
        SrvSuspend(i64, Pid<ReloadSrvReply<R>>, i64, i64, Option<Pid<Symbol>>, bool),
        SrvResume(i64, Pid<ReloadSrvReply<R>>, Option<Pid<Symbol>>, bool),
        SrvRestoreSnapshot(i64, Pid<ReloadSrvReply<R>>, Pid<Symbol>),
        SrvGetStatus(i64, Pid<ReloadSrvReply<R>>),
        SrvGetFleetStatus(i64, Pid<ReloadSrvReply<R>>, Pid<Symbol>),
        SrvStop(i64, Pid<ReloadSrvReply<R>>),
        SrvDrain,
        SrvWorkStarted(i64, Pid<Symbol>),
        SrvWorkDone(i64, res::Result<WorkValue<S, R>, String>),
    }

    /// Typed address for servers carrying the same behavior schema.
    pub type ReloadSrvPid<S, Q, R, K, X> = Pid<ReloadSrvMsg<S, Q, R, K, X>>;

    /// Serializable behavior invocation, executed only inside an isolated worker.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WorkOp<S, Q, K, X> {
        DoCall(S, Q),
        DoCast(S, K),
        DoChange(Symbol, S, X),
        DoHealth(S),
        DoRollback(Symbol, Symbol, S),
    }

    /// A module actor owns the closures but never executes application code itself.
    #[derive(Debug, Clone, PartialEq)]
    pub enum ModActorMsg<S, Q, R, K, X> {
        ModWork(i64, ReloadSrvPid<S, Q, R, K, X>, i64, WorkOp<S, Q, K, X>),
        ModStop,
    }

    /// Typed address for the dispatch-only module actor.
    pub type ModActorPid<S, Q, R, K, X> = Pid<ModActorMsg<S, Q, R, K, X>>;

    /// Serializable registry entry referencing a stable behavior module actor.
    pub struct RegModEntry<S, Q, R, K, X> {
        pub version: Symbol,
        pub mod_pid: ModActorPid<S, Q, R, K, X>,
        pub metadata: HashMap<Symbol, String>,
        pub xao_info: Option<XaoInfo>,
    }

    pub fn make_regmodentry<S, Q, R, K, X>(version: Symbol, mod_pid: ModActorPid<S, Q, R, K, X>, metadata: HashMap<Symbol, String>, xao_info: Option<XaoInfo>) -> RegModEntry<S, Q, R, K, X> {
        RegModEntry { version, mod_pid, metadata, xao_info }
    }

    /// Round up the remaining budget so a positive sub-millisecond budget is not lost.
    // local
    // !caps: !io
    fn remaining_ms(deadline: i64) -> i64 {
        let left = al_wrap((deadline - acr_monotonic_ns()));
        if (left <= 0) {
            0
        } else {
            al_wrap((1 + al_div(al_wrap((left - 1)), 1000000)))
        }
    }

    /// Clamp public budgets before converting to nanoseconds to avoid integer wraparound.
    // local
    fn bounded_ms(ms: i64, fallback: i64) -> i64 {
        if (ms < 0) {
            fallback
        } else if (ms > 86400000) {
            86400000
        } else {
            ms
        }
    }

    /// Convert a bounded millisecond budget into an absolute monotonic deadline.
    // local
    // !caps: !io
    fn deadline_in(ms: i64) -> i64 {
        al_wrap((acr_monotonic_ns() + al_wrap((ms * 1000000))))
    }

    /// Runtime hook for CLOCK_MONOTONIC; the ACR pass replaces this non-inlined stub.
    // local
    // !caps: !io
    fn __acr_rt_monotonic_ns(unused: i64) -> i64 {
        al_wrap((sys_time_ns() + unused))
    }

    /// Use the same monotonic clock as ACR timers, not the audit timestamp clock.
    // local
    // !caps: !io
    fn acr_monotonic_ns() -> i64 {
        __acr_rt_monotonic_ns(0)
    }

    /// Interpret an invocation inside the worker's exception boundary. The spec's !e instantiation
    /// publishes exactly what the behavior callbacks may do, so every call here is statically checked
    /// and the module composes with programs holding escaping effectful closures.
    // local
    // !caps: !e
    fn run_work<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>, op: WorkOp<S, Q, K, X>) -> res::Result<WorkValue<S, R>, String> {
        match op {
            acr_reload::WorkOp::DoCall(st, req) => {
                let p = versionspece_handle_call(spec)(st, req);
                res::ok(acr_reload::WorkValue::WorkCall(head(p), tail(p)))
            }
            acr_reload::WorkOp::DoCast(st, msg) => {
                res::ok(acr_reload::WorkValue::WorkState(versionspece_handle_cast(spec)(st, msg)))
            }
            acr_reload::WorkOp::DoChange(vsn, st, extra) => {
                let __xar_m = versionspece_code_change(spec)(vsn, st, extra);
                if false {
                    res::ok(acr_reload::WorkValue::WorkState(migrated))
                } else if false {
                    res::err(e)
                } else {
                    None
                }
            }
            acr_reload::WorkOp::DoHealth(st) => {
                let check = versionspece_health_check(spec);
                if check.is_none() {
                    res::ok(acr_reload::WorkValue::WorkHealth)
                } else {
                    let __xar_m = check(st);
                    if false {
                        if al_truthy(&(ok)) {
                            res::ok(acr_reload::WorkValue::WorkHealth)
                        } else {
                            res::err("health-check returned false")
                        }
                    } else if false {
                        res::err(e)
                    } else {
                        None
                    }
                }
            }
            acr_reload::WorkOp::DoRollback(failed, old, live) => {
                let hook = versionspece_rollback_fn(spec);
                if hook.is_none() {
                    res::err("no rollback hook")
                } else {
                    res::ok(acr_reload::WorkValue::WorkState(hook(failed, old, live)))
                }
            }
        }
    }

    /// Run the operation once the server sent 'run, unless its exit was already queued, and report back.
    // local
    // !caps: (!io !actors !try !e)
    fn work_run<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>, op: WorkOp<S, Q, K, X>, to: ReloadSrvPid<S, Q, R, K, X>, ref_: i64, deadline: i64) -> Symbol {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                if (remaining_ms(deadline) > 0) {
                    let tr = xa_try(
                        (|| {
                            run_work(spec, op)
                        })
                    );
                    send(
                        to,
                        acr_reload::ReloadSrvMsg::SrvWorkDone(
                            ref_,
                            (if al_eq(al_at(tr, 0), sym("ok")) { al_at(tr, 1) } else { res::err(try_err_str(tr)) })
                        )
                    );
                }
                sym("done")
            }
            Some(__xar_m) => {
                if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p| (p == to))(head(tail(__xar_m)))) {
                    let p = head(tail(__xar_m));
                    sym("dead")
                } else {
                    None
                }
            }
        }
    }

    /// Park until the server has the pid and monitors it; late workers never enter user code. The worker
    /// links the server before parking, trapping exits only while parked, so a server that is already dead
    /// (noproc) or dies before sending 'run ends it at once instead of leaving it parked until the deadline;
    /// once running, the untrapped link kills it with its server.
    // local
    // !caps: (!io !actors !try !e)
    fn work_loop<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>, op: WorkOp<S, Q, K, X>, to: ReloadSrvPid<S, Q, R, K, X>, ref_: i64, deadline: i64) -> Symbol {
        sup::trap_exit(true);
        sup::link(to);
        let __xar_msg = recv_timeout(remaining_ms(deadline)); // recv-match
        match __xar_msg {
            None => {
                sym("expired")
            }
            Some(__xar_m) => {
                if (__xar_m == sym("run")) {
                    sup::trap_exit(None);
                    work_run(spec, op, to, ref_, deadline)
                } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p| (p == to))(head(tail(__xar_m)))) {
                    let p = head(tail(__xar_m));
                    sym("dead")
                } else {
                    None
                }
            }
        }
    }

    /// Spawn one parked worker and announce it, killing it when the announcement raises (a dead server is
    /// caught by the worker's own link); a failed spawn or send never escapes, since every server of this
    /// version shares the dispatcher.
    // local
    // !caps: (!io !actors !try !e)
    fn mod_dispatch<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>, op: WorkOp<S, Q, K, X>, to: ReloadSrvPid<S, Q, R, K, X>, ref_: i64, deadline: i64) -> bool {
        let r = xa_try(
            (|| -> bool {
                let worker: Pid<Symbol> = spawn(
                    (|| {
                        work_loop(spec, op, to, ref_, deadline)
                    }),
                    None
                );
                if al_truthy(&(srv_send(to, acr_reload::ReloadSrvMsg::SrvWorkStarted(ref_, worker)))) {
                    true
                } else {
                    sup::exit_actor(worker, sym("kill"))
                }
            })
        );
        (vecp(r) && al_eq(al_at(r, 0), sym("ok")))
    }

    /// Dispatch without invoking user code or waiting for another server's worker.
    // local
    // !caps: (!io !actors !try !e)
    fn mod_actor_loop<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>) -> Symbol {
        let __xar_msg = recv(); // recv-match
        match __xar_msg {
            acr_reload::ModActorMsg::ModWork(ref_, to, deadline, op) => {
                if (remaining_ms(deadline) > 0) {
                    mod_dispatch(spec, op, to, ref_, deadline);
                }
                mod_actor_loop(spec)
            }
            acr_reload::ModActorMsg::ModStop => {
                sym("stopped")
            }
            _ => {
                mod_actor_loop(spec)
            }
        }
    }

    /// Startup handshake from a newly spawned module actor after trap-exit is armed.
    #[derive(Debug, Clone, PartialEq)]
    pub enum ModActorReady<S, Q, R, K, X> {
        ModReadyAck(ModActorPid<S, Q, R, K, X>),
    }

    /// Spawn a dispatch-only actor encapsulating a registered version's compiled functions. It traps exits:
    /// servers link it while they dispatch, and a server killed mid-dispatch must not take the shared
    /// dispatcher (and with it every other server on the version) down; the exit notices are discarded.
    /// Waits for ModReadyAck so no server can link and kill the dispatcher before trap-exit is armed.
    // local
    // !caps: (!io !actors !try !e)
    fn spawn_mod_actor<S, Q, R, K, X>(spec: VersionSpecE<S, Q, R, K, X>) -> ModActorPid<S, Q, R, K, X> {
        let caller: Pid<ModActorReady<S, Q, R, K, X>> = self_();
        let mp = spawn(
            (|| {
                sup::trap_exit(true);
                {
                    let me: ModActorPid<S, Q, R, K, X> = self_();
                    send(caller, acr_reload::ModActorReady::ModReadyAck(me));
                }
                mod_actor_loop(spec)
            }),
            None
        );
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                mp
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_reload::ModActorReady::ModReadyAck(who) if (who == mp) => {
                        mp
                    }
                    _ => None
                }
            }
        }
    }

    /// Synchronous request protocol for the versioned code registry GenServer.
    #[derive(Debug, Clone, PartialEq)]
    pub enum ReloadRegReq<S, Q, R, K, X> {
        RegRegister(RegModEntry<S, Q, R, K, X>, Symbol, String),
        RegGetEntry(Symbol),
        RegSetCurrent(Symbol, i64),
        RegCommitFleet(Pid<Symbol>, Symbol, i64),
        RegFleetCommitted(Pid<Symbol>),
        RegForgetFleet(Pid<Symbol>),
        RegGetCurrent,
        RegRecordAudit(Symbol, Option<Symbol>, Symbol, Symbol, String),
        RegGetHistory,
        RegShutdownMods,
    }

    /// Synchronous reply protocol returned by the versioned code registry GenServer.
    #[derive(Debug, Clone, PartialEq)]
    pub enum ReloadRegResp<S, Q, R, K, X> {
        RegOk(Symbol),
        RegErr(String),
        RegEntry(Option<RegModEntry<S, Q, R, K, X>>),
        RegCurrent(Option<Symbol>),
        RegHistory(Vec<ReloadAuditEntry>),
    }

    /// Typed pid alias for a versioned code registry actor.
    pub type ReloadRegPid<S, Q, R, K, X> = Pid<otp::Genmsg<ReloadRegReq<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>, ReloadRegReq<S, Q, R, K, X>>>;

    /// Internal state maintained by the versioned code registry GenServer.
    pub struct RegState<S, Q, R, K, X> {
        pub entries: HashMap<Symbol, RegModEntry<S, Q, R, K, X>>,
        pub current: Option<Symbol>,
        pub history_rev: Vec<ReloadAuditEntry>,
        pub next_seq: i64,
        pub committed: Vec<Pid<Symbol>>,
    }

    pub fn make_regstate<S, Q, R, K, X>(entries: HashMap<Symbol, RegModEntry<S, Q, R, K, X>>, current: Option<Symbol>, history_rev: Vec<ReloadAuditEntry>, next_seq: i64, committed: Vec<Pid<Symbol>>) -> RegState<S, Q, R, K, X> {
        RegState { entries, current, history_rev, next_seq, committed }
    }

    /// Emit a synchronous registry gen-call extracting one ReloadRegResp variant, returning default on nil/other.
    // macro
    pub fn reg_rpc(reg: Val, msg_form: Val, timeout_expr: Val, default: Val, pat: Val, expr: Val) -> Val {
        vec![
            sym("let"),
            vec![vec![sym("__resp"), vec![sym("otp/gen-call"), reg, msg_form, timeout_expr]]],
            vec![
                sym("if"),
                vec![sym("null"), sym("__resp")],
                default,
                vec![sym("match"), sym("__resp"), vec![pat, expr], vec![sym("_"), default]]
            ]
        ]
    }

    /// Append a timestamped audit entry to the registry state.
    // local
    // !caps: !io
    fn reg_append_audit<S, Q, R, K, X>(st: RegState<S, Q, R, K, X>, action: Symbol, from_vsn: Option<Symbol>, to_vsn: Symbol, outcome: Symbol, detail: String) -> RegState<S, Q, R, K, X> {
        let seq = regstate_next_seq(st);
        let entry = make_reloadauditentry(seq, sys_time_ns(), action, from_vsn, to_vsn, outcome, detail);
        make_regstate(
            regstate_entries(st),
            regstate_current(st),
            cons(entry, regstate_history_rev(st)),
            al_wrap((seq + 1)),
            regstate_committed(st)
        )
    }

    /// Stop all behavior module actors registered in entries.
    // local
    // !caps: !actors
    fn reg_stop_mods_loop<S, Q, R, K, X>(ks: Vec<Symbol>, entries: HashMap<Symbol, RegModEntry<S, Q, R, K, X>>) -> bool {
        if ks.is_none() {
            true
        } else {
            let ent = al_map_get_or(entries, head(ks), None);
            if (!ent.is_none()) {
                send(regmodentry_mod_pid(ent), acr_reload::ModActorMsg::ModStop);
            }
            reg_stop_mods_loop(tail(ks), entries)
        }
    }

    /// Handle synchronous registry requests inside the acr_otp GenServer loop.
    // local
    // !caps: (!io !actors)
    fn reg_handle_call<S, Q, R, K, X>(st: RegState<S, Q, R, K, X>, req: ReloadRegReq<S, Q, R, K, X>) -> (RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>) {
        match req {
            acr_reload::ReloadRegReq::RegRegister(entry, action, detail) => {
                let vsn = regmodentry_version(entry);
                if regstate_entries(st).contains_key(vsn) {
                    cons(st, acr_reload::ReloadRegResp::RegErr("reload: version already registered"))
                } else {
                    let entries = map_put(regstate_entries(st), vsn, entry);
                    let cur = (if regstate_current(st).is_none() { vsn } else { regstate_current(st) });
                    let next = make_regstate(entries, cur, regstate_history_rev(st), regstate_next_seq(st), regstate_committed(st));
                    cons(
                        reg_append_audit(next, action, regstate_current(st), vsn, sym("ok"), detail),
                        acr_reload::ReloadRegResp::RegOk(vsn)
                    )
                }
            }
            acr_reload::ReloadRegReq::RegGetEntry(vsn) => {
                cons(st, acr_reload::ReloadRegResp::RegEntry(al_map_get_or(regstate_entries(st), vsn, None)))
            }
            acr_reload::ReloadRegReq::RegSetCurrent(vsn, deadline) => {
                reg_publish(st, vsn, deadline, regstate_committed(st))
            }
            acr_reload::ReloadRegReq::RegCommitFleet(owner, vsn, deadline) => {
                reg_publish(st, vsn, deadline, cons(owner, regstate_committed(st)))
            }
            acr_reload::ReloadRegReq::RegFleetCommitted(owner) => {
                cons(
                    st,
                    if al_truthy(&(member(owner, regstate_committed(st)))) {
                        acr_reload::ReloadRegResp::RegOk(sym("committed"))
                    } else {
                        acr_reload::ReloadRegResp::RegErr("not committed")
                    }
                )
            }
            acr_reload::ReloadRegReq::RegForgetFleet(owner) => {
                cons(
                    make_regstate(
                        regstate_entries(st),
                        regstate_current(st),
                        regstate_history_rev(st),
                        regstate_next_seq(st),
                        forget_fleet(regstate_committed(st), owner, None)
                    ),
                    acr_reload::ReloadRegResp::RegOk(sym("forgotten"))
                )
            }
            acr_reload::ReloadRegReq::RegGetCurrent => {
                cons(st, acr_reload::ReloadRegResp::RegCurrent(regstate_current(st)))
            }
            acr_reload::ReloadRegReq::RegRecordAudit(action, from_vsn, to_vsn, outcome, detail) => {
                let st2 = reg_append_audit(st, action, from_vsn, to_vsn, outcome, detail);
                cons(st2, acr_reload::ReloadRegResp::RegOk(to_vsn))
            }
            acr_reload::ReloadRegReq::RegGetHistory => {
                cons(st, acr_reload::ReloadRegResp::RegHistory(reverse(regstate_history_rev(st))))
            }
            acr_reload::ReloadRegReq::RegShutdownMods => {
                reg_stop_mods_loop(map_keys(regstate_entries(st)), regstate_entries(st));
                cons(st, acr_reload::ReloadRegResp::RegOk(sym("stopped")))
            }
        }
    }

    /// Remove a resolved fleet decision after all of its workers acknowledged release.
    // local
    fn forget_fleet(xs: Vec<Pid<Symbol>>, owner: Pid<Symbol>, rev: Vec<Pid<Symbol>>) -> Vec<Pid<Symbol>> {
        if xs.is_none() {
            reverse(rev)
        } else if (head(xs) == owner) {
            append(reverse(rev), tail(xs))
        } else {
            forget_fleet(tail(xs), owner, cons(head(xs), rev))
        }
    }

    /// Publish only a registered version before the request deadline.
    // local
    // !caps: !io
    fn reg_publish<S, Q, R, K, X>(st: RegState<S, Q, R, K, X>, vsn: Symbol, deadline: i64, owners: Vec<Pid<Symbol>>) -> (RegState<S, Q, R, K, X>, ReloadRegResp<S, Q, R, K, X>) {
        if ((deadline > 0) && (remaining_ms(deadline) == 0)) {
            cons(st, acr_reload::ReloadRegResp::RegErr("registry deadline expired"))
        } else if (!regstate_entries(st).contains_key(vsn)) {
            cons(st, acr_reload::ReloadRegResp::RegErr("unknown version"))
        } else {
            cons(
                make_regstate(regstate_entries(st), vsn, regstate_history_rev(st), regstate_next_seq(st), owners),
                acr_reload::ReloadRegResp::RegOk(vsn)
            )
        }
    }

    /// Send local audit events without waiting on the registry from inside the server loop.
    // local
    // !caps: (!actors !try)
    fn reg_audit_async<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, action: Symbol, from: Option<Symbol>, to: Symbol, outcome: Symbol, detail: String) -> bool {
        let r = xa_try(
            (|| -> bool {
                otp::gen_cast(reg, acr_reload::ReloadRegReq::RegRecordAudit(action, from, to, outcome, detail))
            })
        );
        (vecp(r) && al_eq(al_at(r, 0), sym("ok")))
    }

    /// Apply fire-and-forget registry messages through the same state transition as calls.
    // local
    // !caps: (!io !actors)
    fn reg_handle_cast<S, Q, R, K, X>(st: RegState<S, Q, R, K, X>, msg: ReloadRegReq<S, Q, R, K, X>) -> RegState<S, Q, R, K, X> {
        head(reg_handle_call(st, msg))
    }

    /// Start a new versioned code registry actor backed by acr_otp GenServer.
    // !caps: (!io !actors)
    pub fn reload_registry_start<S, Q, R, K, X>() -> ReloadRegPid<S, Q, R, K, X> {
        let empty_entries: HashMap<Symbol, RegModEntry<S, Q, R, K, X>> = HashMap::new();
        let empty_hist: Vec<ReloadAuditEntry> = None;
        let init = make_regstate(empty_entries, None, empty_hist, 1, None);
        otp::gen_start(init, reg_handle_call, reg_handle_cast)
    }

    /// Append a lifecycle audit event to the registry.
    // local
    // !caps: (!io !actors)
    fn reg_record_audit<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, action: Symbol, from_vsn: Option<Symbol>, to_vsn: Symbol, outcome: Symbol, detail: String) -> bool {
        let resp = otp::gen_call(
            reg,
            acr_reload::ReloadRegReq::RegRecordAudit(action, from_vsn, to_vsn, outcome, detail),
            5000
        );
        (!resp.is_none())
    }

    /// Spawn a behavior actor for spec and register it under action/detail, stopping the actor on rejection.
    // local
    // !caps: (!io !actors !try !e)
    fn reg_install_version<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, spec: VersionSpecE<S, Q, R, K, X>, xao: Option<XaoInfo>, action: Symbol, detail: String) -> res::Result<Symbol, String> {
        let vsn = versionspece_version(spec);
        let mpid = spawn_mod_actor(spec);
        let ent = make_regmodentry(vsn, mpid, versionspece_metadata(spec), xao);
        let resp = otp::gen_call(reg, acr_reload::ReloadRegReq::RegRegister(ent, action, detail), 5000);
        if resp.is_none() {
            send(mpid, acr_reload::ModActorMsg::ModStop);
            res::err("registry call failed")
        } else {
            match resp {
                acr_reload::ReloadRegResp::RegOk(v) => {
                    res::ok(v)
                }
                acr_reload::ReloadRegResp::RegErr(reason) => {
                    send(mpid, acr_reload::ModActorMsg::ModStop);
                    res::err(reason)
                }
                _ => {
                    send(mpid, acr_reload::ModActorMsg::ModStop);
                    res::err("unexpected registry reply")
                }
            }
        }
    }

    /// Register an immutable version identity. Reusing a version name would invalidate saved entries.
    /// The spec's !e instantiation carries the callbacks' capabilities to this caller, so installing them
    /// needs no dynamic dispatch.
    // !caps: (!io !actors !try !e)
    pub fn reload_register_version<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, spec: VersionSpecE<S, Q, R, K, X>) -> res::Result<Symbol, String> {
        reg_install_version(reg, spec, versionspece_xao_info(spec), sym("register"), "registered")
    }

    /// Verify the compiled artifact manifest/checksum alongside the registered in-process behavior.
    /// This neither loads the XAO's code nor proves that the behavior was built from the artifact.
    // !caps: (!io !fs-ro !actors !try !e)
    pub fn reload_load_xao_version<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, spec: VersionSpecE<S, Q, R, K, X>, xao_path: String, expected_sha256: Option<String>, expected_arch: Option<Symbol>) -> res::Result<XaoInfo, String> {
        let vsn = versionspece_version(spec);
        let __xar_m = reload_validate_xao_file(xao_path, expected_sha256, expected_arch);
        if false {
            reg_record_audit(reg, sym("load-xao"), reload_current_version(reg), vsn, sym("rejected"), reason);
            res::err(reason)
        } else if false {
            let detail = concat("manifest-only (behavior registered separately): xao=", xaoinfo_obj_id(info), " sha256=", xaoinfo_sha256_hex(info));
            let __xar_m_2 = reg_install_version(reg, spec, info, sym("load-xao"), detail);
            if false {
                res::ok(info)
            } else if false {
                res::err(e)
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Look up a registered module entry by version symbol, returning nil if absent.
    // !caps: (!io !actors)
    pub fn reload_get_version<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, vsn: Symbol) -> Option<RegModEntry<S, Q, R, K, X>> {
        reg_rpc(reg, acr_reload::ReloadRegReq::RegGetEntry(vsn), 5000, None, acr_reload::ReloadRegResp::RegEntry(ent), ent)
    }

    /// Query the registry's current active version symbol.
    // !caps: (!io !actors)
    pub fn reload_current_version<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>) -> Option<Symbol> {
        reg_rpc(reg, acr_reload::ReloadRegReq::RegGetCurrent, 5000, None, acr_reload::ReloadRegResp::RegCurrent(vsn), vsn)
    }

    /// Return the chronological audit history of all registry and reload events.
    // !caps: (!io !actors)
    pub fn reload_history<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>) -> Vec<ReloadAuditEntry> {
        reg_rpc(reg, acr_reload::ReloadRegReq::RegGetHistory, 5000, None, acr_reload::ReloadRegResp::RegHistory(entries), entries)
    }

    /// Read the entry using only the remaining shared transition budget.
    // local
    // !caps: (!io !actors)
    fn reg_get_before<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, vsn: Symbol, deadline: i64) -> Option<RegModEntry<S, Q, R, K, X>> {
        reg_rpc(reg, acr_reload::ReloadRegReq::RegGetEntry(vsn), remaining_ms(deadline), None, acr_reload::ReloadRegResp::RegEntry(ent), ent)
    }

    /// Recover the fleet decision, keeping absence distinct from a failed registry query.
    // local
    // !caps: (!io !actors)
    fn reg_fleet_decision<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, owner: Pid<Symbol>) -> Symbol {
        let answer = otp::gen_call(reg, acr_reload::ReloadRegReq::RegFleetCommitted(owner), 500);
        if answer.is_none() {
            sym("unknown")
        } else {
            match answer {
                acr_reload::ReloadRegResp::RegOk(_) => {
                    sym("committed")
                }
                _ => {
                    sym("aborted")
                }
            }
        }
    }

    /// Record the commit decision atomically with publication. On missing reply, re-read it.
    // local
    // !caps: (!io !actors)
    fn reg_commit_fleet<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, owner: Pid<Symbol>, vsn: Symbol, timeout: i64) -> Symbol {
        let answer = otp::gen_call(
            reg,
            acr_reload::ReloadRegReq::RegCommitFleet(owner, vsn, deadline_in(timeout)),
            timeout
        );
        if answer.is_none() {
            reg_fleet_decision(reg, owner)
        } else {
            match answer {
                acr_reload::ReloadRegResp::RegOk(_) => {
                    sym("committed")
                }
                _ => {
                    sym("aborted")
                }
            }
        }
    }

    /// Stop all registered behavior module actors and cleanly stop the registry GenServer.
    // !caps: (!io !actors)
    pub fn reload_registry_stop<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>) -> bool {
        otp::gen_call(reg, acr_reload::ReloadRegReq::RegShutdownMods, 5000);
        otp::gen_stop(reg, 5000)
    }

    /// Buffered business traffic is separate from control messages, with a fixed capacity.
    #[derive(Debug, Clone, PartialEq)]
    pub enum ReloadPending<Q, R, K> {
        PendCall(i64, Pid<ReloadSrvReply<R>>, Q),
        PendCast(K),
    }

    /// Two-list FIFO keeps takes and pushes amortized constant time.
    pub struct ReloadQueue<Q, R, K> {
        pub front: Vec<ReloadPending<Q, R, K>>,
        pub back: Vec<ReloadPending<Q, R, K>>,
        pub count: i64,
    }

    pub fn make_reloadqueue<Q, R, K>(front: Vec<ReloadPending<Q, R, K>>, back: Vec<ReloadPending<Q, R, K>>, count: i64) -> ReloadQueue<Q, R, K> {
        ReloadQueue { front, back, count }
    }

    /// Keep the exact old behavior and state plus a continuously replayed old-schema state.
    pub struct RollbackSnap<S, Q, R, K, X> {
        pub old_entry: RegModEntry<S, Q, R, K, X>,
        pub old_state: S,
        pub replayed_state: S,
        pub canary_deadline: i64,
        pub restored: bool,
    }

    pub fn make_rollbacksnap<S, Q, R, K, X>(old_entry: RegModEntry<S, Q, R, K, X>, old_state: S, replayed_state: S, canary_deadline: i64, restored: bool) -> RollbackSnap<S, Q, R, K, X> {
        RollbackSnap { old_entry, old_state, replayed_state, canary_deadline, restored }
    }

    /// Reserve a server for a coordinator and release it automatically when its lease expires.
    pub struct Lease {
        pub owner: Option<Pid<Symbol>>,
        pub deadline: i64,
        pub hold: bool,
    }

    pub fn make_lease(owner: Option<Pid<Symbol>>, deadline: i64, hold: bool) -> Lease {
        Lease { owner, deadline, hold }
    }

    /// Complete server state; the receive loop serializes all changes to these fields.
    pub struct SrvState<S, Q, R, K, X> {
        pub reg: ReloadRegPid<S, Q, R, K, X>,
        pub entry: RegModEntry<S, Q, R, K, X>,
        pub app: S,
        pub lease: Option<Lease>,
        pub queue: ReloadQueue<Q, R, K>,
        pub snap: Option<RollbackSnap<S, Q, R, K, X>>,
        pub ups: i64,
        pub downs: i64,
        pub rollbacks: i64,
        pub last_error: String,
        pub divergences: i64,
    }

    pub fn make_srvstate<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, entry: RegModEntry<S, Q, R, K, X>, app: S, lease: Option<Lease>, queue: ReloadQueue<Q, R, K>, snap: Option<RollbackSnap<S, Q, R, K, X>>, ups: i64, downs: i64, rollbacks: i64, last_error: String, divergences: i64) -> SrvState<S, Q, R, K, X> {
        SrvState { reg, entry, app, lease, queue, snap, ups, downs, rollbacks, last_error, divergences }
    }

    /// Check whether this lease currently holds business traffic.
    // local
    fn srv_held<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>) -> bool {
        let lease = srvstate_lease(st);
        (if (!lease.is_none()) { lease_hold(lease) } else { None })
    }

    /// Identify a fleet reservation without treating a manual lease as a transaction.
    // local
    fn srv_owner<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>) -> Option<Pid<Symbol>> {
        let lease = srvstate_lease(st);
        if lease.is_none() {
            None
        } else {
            lease_owner(lease)
        }
    }

    /// A local canary can expire; a fleet canary protects writes until the transaction decides.
    // local
    // !caps: !io
    fn srv_canary_active<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>) -> bool {
        let snap = srvstate_snap(st);
        (
            (!snap.is_none()) &&
            (
                (!al_truthy(&(rollbacksnap_restored(snap)))) &&
                ((!srv_owner(st).is_none()) || (remaining_ms(rollbacksnap_canary_deadline(snap)) > 0))
            )
        )
    }

    /// Report committed state, including while an isolated rollback hook is still running.
    // local
    // !caps: !io
    fn srv_make_status<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>) -> ReloadStatus {
        make_reloadstatus(
            regmodentry_version(srvstate_entry(st)),
            srv_held(st),
            reloadqueue_count(srvstate_queue(st)),
            srvstate_ups(st),
            srvstate_downs(st),
            srvstate_rollbacks(st),
            srv_canary_active(st),
            srvstate_last_error(st),
            srvstate_divergences(st)
        )
    }

    /// Emit a make-SrvState expression replacing only the specified (:field expr) pairs on st.
    // macro
    pub fn upd_srvstate(st: Val, updates: Val) -> Val {
        let fields = vec![
            cons(sym(":reg"), sym("srvstate-reg")),
            cons(sym(":entry"), sym("srvstate-entry")),
            cons(sym(":app"), sym("srvstate-app")),
            cons(sym(":lease"), sym("srvstate-lease")),
            cons(sym(":queue"), sym("srvstate-queue")),
            cons(sym(":snap"), sym("srvstate-snap")),
            cons(sym(":ups"), sym("srvstate-ups")),
            cons(sym(":downs"), sym("srvstate-downs")),
            cons(sym(":rollbacks"), sym("srvstate-rollbacks")),
            cons(sym(":last-error"), sym("srvstate-last-error")),
            cons(sym(":divergences"), sym("srvstate-divergences"))
        ];
        let find_u = (|self_, f, acc_fn, us| {
            if us.is_none() {
                vec![acc_fn, st]
            } else if al_eq(head(head(us)), f) {
                head(tail(head(us)))
            } else {
                self_(self_, f, acc_fn, tail(us))
            }
        });
        let args = (|self_, fs, acc| {
            if fs.is_none() {
                reverse(acc)
            } else {
                self_(self_, tail(fs), cons(find_u(find_u, head(head(fs)), tail(head(fs)), updates), acc))
            }
        });
        cons(sym("make-srvstate"), args(args, fields, None))
    }

    /// Emit a synchronous server RPC via srv-rpc (using __from in msg-form), returning default on nil/mismatch.
    // macro
    pub fn srv_call_rpc(srv: Val, msg_form: Val, deadline_expr: Val, default: Val, pat: Val, expr: Val) -> Val {
        vec![
            sym("let"),
            vec![
                vec![
                    sym("__reply"),
                    vec![
                        sym("srv-rpc"),
                        srv,
                        vec![sym("lambda"), vec![sym("__from")], vec![sym("send"), srv, msg_form]],
                        deadline_expr
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("null"), sym("__reply")],
                default,
                vec![sym("match"), sym("__reply"), vec![pat, expr], vec![sym("_"), default]]
            ]
        ]
    }

    /// Change only the lease and queue, preserving the exact committed application state.
    // local
    fn srv_flow<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, lease: Option<Lease>, qu: ReloadQueue<Q, R, K>) -> SrvState<S, Q, R, K, X> {
        upd_srvstate(st, _lease(lease), _queue(qu))
    }

    /// Commit application state or update the rollback shadow without changing queue order.
    // local
    fn srv_app<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, app: S, snap: Option<RollbackSnap<S, Q, R, K, X>>, err: String) -> SrvState<S, Q, R, K, X> {
        upd_srvstate(st, _app(app), _snap(snap), _last_error(err))
    }

    /// Count one canary request the old version could not replay and record why as the last error.
    // local
    fn srv_diverged<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, why: String) -> SrvState<S, Q, R, K, X> {
        upd_srvstate(st, _last_error(concat("canary shadow diverged: ", why)), _divergences(al_wrap((srvstate_divergences(st) + 1))))
    }

    /// Send from a long-lived server without letting a failed send (a message nested past the wire
    /// encoder's depth limit, a full mailbox) raise and kill it: t when the runtime took the message, nil
    /// when the send raised. A send to a dead pid is taken and dropped; links detect dead peers instead.
    // local
    // !caps: (!actors !try)
    fn srv_send<M>(p: Pid<M>, msg: M) -> bool {
        let r = xa_try(
            (|| -> bool {
                send(p, msg)
            })
        );
        (vecp(r) && al_eq(al_at(r, 0), sym("ok")))
    }

    /// Fire-and-forget registry update that can never raise inside the server loop.
    // local
    // !caps: (!actors !try)
    fn srv_reg_cast<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, msg: ReloadRegReq<S, Q, R, K, X>) -> bool {
        let r = xa_try(
            (|| -> bool {
                otp::gen_cast(reg, msg)
            })
        );
        (vecp(r) && al_eq(al_at(r, 0), sym("ok")))
    }

    /// Reject overflow explicitly for calls; fire-and-forget casts may be dropped and leave a status error.
    // local
    // !caps: (!actors !try)
    fn srv_enqueue<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, item: ReloadPending<Q, R, K>) -> SrvState<S, Q, R, K, X> {
        let qu = srvstate_queue(st);
        if (reloadqueue_count(qu) >= 4096) {
            let err = "reload: suspended queue full";
            {
                match item {
                    acr_reload::ReloadPending::PendCall(ref_, from, _) => {
                        srv_send(from, acr_reload::ReloadSrvReply::SrvCallFailed(ref_, err));
                    }
                    _ => {
                        None;
                    }
                }
            }
            srv_app(st, srvstate_app(st), srvstate_snap(st), err)
        } else {
            srv_flow(st, srvstate_lease(st), make_reloadqueue(
                reloadqueue_front(qu),
                cons(item, reloadqueue_back(qu)),
                al_wrap((reloadqueue_count(qu) + 1))
            ))
        }
    }

    /// The worker is monitored only once and is always killed on timeout.
    // local
    // !caps: (!io !actors !try)
    fn srv_await_work<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, ref_: i64, worker: Pid<Symbol>, deadline: i64, phase: String, status_ok: bool) -> res::Result<WorkValue<S, R>, String> {
        let ms = remaining_ms(deadline);
        let timeout = concat(phase, " timed out");
        if (ms == 0) {
            res::err(timeout)
        } else {
            let __xar_msg = recv_timeout(ms); // recv-match
            match __xar_msg {
                None => {
                    res::err(timeout)
                }
                Some(__xar_m) => {
                    if (matches!(__xar_m, acr_reload::ReloadSrvMsg::SrvWorkDone(..)) &&
                        (|got, outcome| (got == ref_))(__xar_m.ref_, __xar_m.outcome)) {
                        let got = __xar_m.ref_;
                        let outcome = __xar_m.outcome;
                        outcome
                    } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (p == worker))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        let __xar_msg_2 = recv_timeout(0); // recv-match
                        match __xar_msg_2 {
                            None => {
                                res::err(concat(phase, " worker exited"))
                            }
                            Some(__xar_m_2) => {
                                match __xar_m_2 {
                                    acr_reload::ReloadSrvMsg::SrvWorkDone(got, outcome) if (got == ref_) => {
                                        outcome
                                    }
                                    _ => None
                                }
                            }
                        }
                    } else if (matches!(__xar_m, acr_reload::ReloadSrvMsg::SrvGetStatus(..)) &&
                        (|ticket, from| al_truthy(&(status_ok)))(__xar_m.ref_, __xar_m.from)) {
                        let ticket = __xar_m.ref_;
                        let from = __xar_m.from;
                        srv_send(from, acr_reload::ReloadSrvReply::SrvStatusReply(ticket, srv_make_status(st)));
                        srv_await_work(st, ref_, worker, deadline, phase, status_ok)
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Watch the dispatcher through a removable link until its parked worker has been announced.
    // local
    // !caps: (!io !actors !try)
    fn srv_await_worker<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, ref_: i64, mp: ModActorPid<S, Q, R, K, X>, deadline: i64, status_ok: bool) -> Option<Pid<Symbol>> {
        let ms = remaining_ms(deadline);
        if (ms == 0) {
            None
        } else {
            let __xar_msg = recv_timeout(ms); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    if (matches!(__xar_m, acr_reload::ReloadSrvMsg::SrvWorkStarted(..)) &&
                        (|got, worker| (got == ref_))(__xar_m.ref_, __xar_m.worker)) {
                        let got = __xar_m.ref_;
                        let worker = __xar_m.worker;
                        worker
                    } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (p == mp))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        None
                    } else if (matches!(__xar_m, acr_reload::ReloadSrvMsg::SrvGetStatus(..)) &&
                        (|ticket, from| al_truthy(&(status_ok)))(__xar_m.ref_, __xar_m.from)) {
                        let ticket = __xar_m.ref_;
                        let from = __xar_m.from;
                        srv_send(from, acr_reload::ReloadSrvReply::SrvStatusReply(ticket, srv_make_status(st)));
                        srv_await_worker(st, ref_, mp, deadline, status_ok)
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Leave all business and mutating control traffic in the native FIFO mailbox during work. An operation
    /// the runtime cannot forward (its payload nested past the wire depth limit) is WorkRefused: no user code ran.
    // local
    // !caps: (!io !actors !try)
    fn srv_work<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, ent: RegModEntry<S, Q, R, K, X>, ref_: i64, op: WorkOp<S, Q, K, X>, deadline: i64, phase: String, status_ok: bool) -> res::Result<WorkValue<S, R>, String> {
        if (remaining_ms(deadline) == 0) {
            res::err(concat(phase, " timed out"))
        } else {
            let me: ReloadSrvPid<S, Q, R, K, X> = self_();
            let mp = regmodentry_mod_pid(ent);
            let _watch = sup::link(mp);
            let sent = xa_try(
                (|| -> bool {
                    send(mp, acr_reload::ModActorMsg::ModWork(ref_, me, deadline, op))
                })
            );
            let refused = (!(vecp(sent) && al_eq(al_at(sent, 0), sym("ok"))));
            let worker = (if al_truthy(&(refused)) { None } else { srv_await_worker(st, ref_, mp, deadline, status_ok) });
            sup::unlink(mp);
            if al_truthy(&(refused)) {
                res::ok(acr_reload::WorkValue::WorkRefused(concat(phase, " request not deliverable: ", try_err_str(sent))))
            } else if worker.is_none() {
                res::err(concat(phase, (if (remaining_ms(deadline) == 0) { " timed out" } else { " module unavailable" })))
            } else if (remaining_ms(deadline) == 0) {
                sup::exit_actor(worker, sym("kill"));
                res::err(concat(phase, " timed out"))
            } else {
                monitor(worker);
                send(worker, sym("run"));
                let outcome = srv_await_work(st, ref_, worker, deadline, phase, status_ok);
                sup::exit_actor(worker, sym("kill"));
                if (remaining_ms(deadline) == 0) {
                    res::err(concat(phase, " timed out"))
                } else {
                    outcome
                }
            }
        }
    }

    /// Snapshot restoration never runs code-change. The failed version's rollback hook, when it has one,
    /// sees the CURRENT live state and must preserve its writes (local and fleet restores alike); without
    /// a successful hook the pre-ack replay shadow is restored.
    // local
    // !caps: (!io !actors !try)
    fn srv_restore<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, snap: RollbackSnap<S, Q, R, K, X>, ref_: i64, reason: String) -> SrvState<S, Q, R, K, X> {
        let ent = srvstate_entry(st);
        let old = rollbacksnap_old_entry(snap);
        let failed = regmodentry_version(ent);
        let vsn = regmodentry_version(old);
        let fallback = rollbacksnap_replayed_state(snap);
        let app = {
            let __xar_m = srv_work(st, ent, ref_, acr_reload::WorkOp::DoRollback(failed, vsn, srvstate_app(st)), deadline_in(2000), "rollback hook", true);
            if false {
                v
            } else {
                fallback
            }
        };
        let reg = srvstate_reg(st);
        let owner = srv_owner(st);
        let saved = if owner.is_none() {
            None
        } else {
            make_rollbacksnap(old, rollbacksnap_old_state(snap), app, rollbacksnap_canary_deadline(snap), true)
        };
        if owner.is_none() {
            srv_reg_cast(reg, acr_reload::ReloadRegReq::RegSetCurrent(vsn, 0));
        }
        reg_audit_async(reg, sym("rollback"), failed, vsn, sym("rolled-back"), reason);
        upd_srvstate(st, _entry(old), _app(app), _snap(saved), _rollbacks(al_wrap((srvstate_rollbacks(st) + 1))), _last_error(reason))
    }

    /// Replay an operation the new version already served on the old version, advancing the rollback
    /// shadow. The replay is diagnostic only: when the old version cannot handle it, the divergence is
    /// reported (second) and the shadow keeps its last replayed state.
    // local
    // !caps: (!io !actors !try)
    fn srv_shadow<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, snap: RollbackSnap<S, Q, R, K, X>, item: ReloadPending<Q, R, K>, ref_: i64, deadline: i64) -> (RollbackSnap<S, Q, R, K, X>, Option<String>) {
        let old_app = rollbacksnap_replayed_state(snap);
        let old_op = {
            match item {
                acr_reload::ReloadPending::PendCall(_, _, req) => {
                    acr_reload::WorkOp::DoCall(old_app, req)
                }
                acr_reload::ReloadPending::PendCast(msg) => {
                    acr_reload::WorkOp::DoCast(old_app, msg)
                }
            }
        };
        let shadow = srv_work(st, rollbacksnap_old_entry(snap), ref_, old_op, deadline, "canary replay", None);
        let __xar_m = shadow;
        if false {
            cons(srv_replayed(snap, v), None)
        } else if false {
            cons(srv_replayed(snap, v), None)
        } else if false {
            cons(snap, why)
        } else if false {
            cons(snap, "unexpected replay reply")
        } else if false {
            cons(snap, why)
        } else {
            None
        }
    }

    /// Advance the old-schema shadow state, keeping the snapshot's entry, base state and canary window.
    // local
    fn srv_replayed<S, Q, R, K, X>(snap: RollbackSnap<S, Q, R, K, X>, replayed: S) -> RollbackSnap<S, Q, R, K, X> {
        make_rollbacksnap(
            rollbacksnap_old_entry(snap),
            rollbacksnap_old_state(snap),
            replayed,
            rollbacksnap_canary_deadline(snap),
            None
        )
    }

    /// Run on the new behavior, then replay each successful operation on the old behavior before
    /// acknowledging it, so a throwing or timed-out rollback hook cannot discard acknowledged writes.
    /// A handler failure during the canary rolls back and retries on the old version; an operation that
    /// could not be forwarded is rejected without a rollback (the new version never saw it).
    // local
    // !caps: (!io !actors !try)
    fn srv_business<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, item: ReloadPending<Q, R, K>, ref_: i64, retry: bool) -> SrvState<S, Q, R, K, X> {
        let ent = srvstate_entry(st);
        let app = srvstate_app(st);
        let snap = srvstate_snap(st);
        let canary = (if (!snap.is_none()) { srv_canary_active(st) } else { None });
        let deadline = deadline_in(5000);
        let op = {
            match item {
                acr_reload::ReloadPending::PendCall(_, _, req) => {
                    acr_reload::WorkOp::DoCall(app, req)
                }
                acr_reload::ReloadPending::PendCast(msg) => {
                    acr_reload::WorkOp::DoCast(app, msg)
                }
            }
        };
        let result = srv_work(st, ent, ref_, op, deadline, "handler", None);
        let __xar_m = result;
        if false {
            srv_reject(st, item, why)
        } else if false {
            if (al_truthy(&(retry)) && al_truthy(&(canary)) && (!snap.is_none())) {
                srv_business(srv_restore(st, snap, al_wrap((ref_ + 1)), concat("canary-crash: ", reason)), item, al_wrap((ref_ + 2)), None)
            } else {
                srv_reject(st, item, reason)
            }
        } else if false {
            if (al_truthy(&(canary)) && (!snap.is_none())) {
                let sh = srv_shadow(st, snap, item, al_wrap((ref_ + 1)), deadline);
                let why = tail(sh);
                srv_accept((if why.is_none() { st } else { srv_diverged(st, why) }), item, value, head(sh))
            } else {
                srv_accept(st, item, value, snap)
            }
        } else {
            None
        }
    }

    /// Report a rejected operation without changing either application state.
    // local
    // !caps: (!actors !try)
    fn srv_reject<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, item: ReloadPending<Q, R, K>, reason: String) -> SrvState<S, Q, R, K, X> {
        {
            match item {
                acr_reload::ReloadPending::PendCall(ref_, from, _) => {
                    srv_send(from, acr_reload::ReloadSrvReply::SrvCallFailed(ref_, reason));
                }
                _ => {
                    None;
                }
            }
        }
        srv_app(st, srvstate_app(st), srvstate_snap(st), reason)
    }

    /// Publish the result only after both new and rollback states have been computed.
    // local
    // !caps: (!actors !try)
    fn srv_accept<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, item: ReloadPending<Q, R, K>, value: WorkValue<S, R>, snap: Option<RollbackSnap<S, Q, R, K, X>>) -> SrvState<S, Q, R, K, X> {
        match value {
            acr_reload::WorkValue::WorkCall(app, answer) => {
                {
                    match item {
                        acr_reload::ReloadPending::PendCall(ref_, from, _) => {
                            srv_send(from, acr_reload::ReloadSrvReply::SrvCallReply(ref_, answer));
                        }
                        _ => {
                            None;
                        }
                    }
                }
                srv_app(st, app, snap, srvstate_last_error(st))
            }
            acr_reload::WorkValue::WorkState(app) => {
                srv_app(st, app, snap, srvstate_last_error(st))
            }
            _ => {
                srv_reject(st, item, "reload: unexpected handler reply")
            }
        }
    }

    /// Keep the original state on failed validation and record the reason without blocking the server.
    // local
    // !caps: (!actors !try)
    fn srv_transition_error<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, vsn: Symbol, reason: String) -> (SrvState<S, Q, R, K, X>, res::Result<Symbol, String>) {
        reg_audit_async(srvstate_reg(st), sym("rollback"), regmodentry_version(srvstate_entry(st)), vsn, sym("rolled-back"), reason);
        cons(
            upd_srvstate(st, _rollbacks(al_wrap((srvstate_rollbacks(st) + 1))), _last_error(reason)),
            res::err(reason)
        )
    }

    /// Registry lookup, migration and health check all share the caller's absolute deadline.
    // local
    // !caps: (!io !actors !try)
    fn srv_run_transition<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, target: Symbol, extra: X, deadline: i64, canary_ms: i64, owner: Option<Pid<Symbol>>, down: bool, ref_: i64) -> (SrvState<S, Q, R, K, X>, res::Result<Symbol, String>) {
        let lease = srvstate_lease(st);
        let limit = if (al_truthy(&(owner)) && al_truthy(&(lease)) && (lease_deadline(lease) < deadline)) {
            lease_deadline(lease)
        } else {
            deadline
        };
        let old = srvstate_entry(st);
        let old_vsn = regmodentry_version(old);
        let app = srvstate_app(st);
        let reg = srvstate_reg(st);
        if (!(owner == srv_owner(st))) {
            cons(st, res::err("reload: another fleet owns the server"))
        } else if (remaining_ms(limit) == 0) {
            cons(st, res::err("reload: upgrade deadline expired"))
        } else if (al_truthy(&(owner)) && al_truthy(&(srvstate_snap(st)))) {
            cons(st, res::err("reload: fleet already upgraded this server"))
        } else {
            let ent = reg_get_before(reg, target, limit);
            if ent.is_none() {
                cons(st, res::err(concat("reload: target version unavailable: ", target.to_string())))
            } else {
                let __xar_m = srv_work(st, ent, ref_, acr_reload::WorkOp::DoChange(old_vsn, app, extra), limit, "code-change", None);
                if false {
                    cons(st, res::err(why))
                } else if false {
                    srv_transition_error(st, target, err)
                } else if false {
                    let __xar_m_2 = srv_work(st, ent, al_wrap((ref_ + 1)), acr_reload::WorkOp::DoHealth(migrated), limit, "health-check", None);
                    if false {
                        srv_transition_error(st, target, err)
                    } else if false {
                        srv_transition_error(st, target, why)
                    } else if false {
                        let snap = make_rollbacksnap(old, app, app, deadline_in(canary_ms), None);
                        let next = upd_srvstate(st, _entry(ent), _app(migrated), _snap(snap), _ups(al_wrap((srvstate_ups(st) + (if al_truthy(&(down)) { 0 } else { 1 })))), _downs(al_wrap((srvstate_downs(st) + (if al_truthy(&(down)) { 1 } else { 0 })))), _last_error(""));
                        if (remaining_ms(limit) == 0) {
                            srv_transition_error(st, target, "reload: upgrade deadline expired")
                        } else {
                            if owner.is_none() {
                                srv_reg_cast(reg, acr_reload::ReloadRegReq::RegSetCurrent(target, 0));
                            }
                            reg_audit_async(reg, (if al_truthy(&(down)) { sym("downgrade") } else { sym("upgrade") }), old_vsn, target, sym("ok"), "transition committed");
                            cons(next, res::ok(target))
                        }
                    } else {
                        srv_transition_error(st, target, "invalid health reply")
                    }
                } else {
                    srv_transition_error(st, target, "invalid migration reply")
                }
            }
        }
    }

    /// A single self-tick drains one pending item, then yields to FIFO mailbox controls.
    // local
    // !caps: (!actors !try)
    fn srv_kick<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>) -> bool {
        if (al_truthy(&(srv_held(st))) || (reloadqueue_count(srvstate_queue(st)) == 0)) {
            None
        } else {
            let me: ReloadSrvPid<S, Q, R, K, X> = self_();
            srv_send(me, acr_reload::ReloadSrvMsg::SrvDrain)
        }
    }

    /// With the fleet decision unconfirmed (registry unreachable), keep holding the staged version and its
    /// snapshot and re-check after a short re-lease: guessing either way could split the fleet's versions.
    // local
    // !caps: !io
    fn srv_hold_unconfirmed<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, lease: Lease) -> SrvState<S, Q, R, K, X> {
        srv_app(srv_flow(st, make_lease(lease_owner(lease), deadline_in(1000), lease_hold(lease)), srvstate_queue(st)), srvstate_app(st), srvstate_snap(st), "reload: fleet decision unconfirmed; holding staged version")
    }

    /// An expired fleet lease restores the old snapshot only on a definitive 'aborted decision, keeps the
    /// staged version on 'committed, and keeps holding while the registry answer is 'unknown.
    // local
    // !caps: (!io !actors !try)
    fn srv_expire<S, Q, R, K, X>(st: SrvState<S, Q, R, K, X>, ref_: i64) -> SrvState<S, Q, R, K, X> {
        let lease = srvstate_lease(st);
        let snap = srvstate_snap(st);
        if (al_truthy(&(lease)) && (remaining_ms(lease_deadline(lease)) == 0)) {
            let owner = lease_owner(lease);
            let decision = if (al_truthy(&(owner)) && al_truthy(&(snap)) && (!al_truthy(&(rollbacksnap_restored(snap))))) {
                reg_fleet_decision(srvstate_reg(st), owner)
            } else {
                sym("released")
            };
            if al_eq(decision, sym("unknown")) {
                srv_hold_unconfirmed(st, lease)
            } else {
                let old = if (al_truthy(&(snap)) && al_eq(decision, sym("aborted"))) {
                    srv_restore(st, snap, ref_, "fleet lease expired")
                } else {
                    st
                };
                let released = srv_flow(old, None, srvstate_queue(old));
                let next = if al_truthy(&(owner)) {
                    srv_app(released, srvstate_app(old), None, srvstate_last_error(old))
                } else {
                    released
                };
                srv_kick(next);
                next
            }
        } else if (al_truthy(&(snap)) && srv_owner(st).is_none() && (!al_truthy(&(srv_canary_active(st))))) {
            srv_app(st, srvstate_app(st), None, srvstate_last_error(st))
        } else {
            st
        }
    }

    /// Wait for the next server message: block indefinitely when no lease is active (0% idle CPU),
    /// or bound the wait by the active lease deadline. Discard trapped exit/down notices cleanly.
    // local
    // !caps: (!io !actors)
    fn srv_next_msg<S, Q, R, K, X>(lease: Option<Lease>) -> Option<ReloadSrvMsg<S, Q, R, K, X>> {
        if lease.is_none() {
            let __xar_msg = recv(); // recv-match
            if (is_pair(__xar_msg) && (head(__xar_msg) == sym("exit")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) {
                None
            } else if (is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) {
                None
            } else {
                let m = __xar_msg;
                m
            }
        } else {
            let __xar_msg = recv_timeout(remaining_ms(lease_deadline(lease))); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    if (is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                        None
                    } else if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                        None
                    } else {
                        let m = __xar_m;
                        m
                    }
                }
            }
        }
    }

    /// Receive all public messages in order; only isolated worker completions use selective receive.
    /// Each turn reserves eight monotonic correlation ids, including for shadow and retry workers.
    // local
    // !caps: (!io !actors !try)
    fn srv_loop<S, Q, R, K, X>(st0: SrvState<S, Q, R, K, X>, ref_: i64) -> Symbol {
        let st = srv_expire(st0, ref_);
        let next = al_wrap((ref_ + 8));
        let lease = srvstate_lease(st);
        let qu = srvstate_queue(st);
        let hold = srv_held(st);
        let msg = srv_next_msg(lease);
        if msg.is_none() {
            srv_loop(st, next)
        } else {
            match msg {
                acr_reload::ReloadSrvMsg::SrvCall(ticket, from, req) => {
                    let item = acr_reload::ReloadPending::PendCall(ticket, from, req);
                    srv_loop(if (al_truthy(&(hold)) || (reloadqueue_count(qu) > 0)) {
                        srv_enqueue(st, item)
                    } else {
                        srv_business(st, item, al_wrap((ref_ + 1)), true)
                    }, next)
                }
                acr_reload::ReloadSrvMsg::SrvCast(msg_2) => {
                    let item = acr_reload::ReloadPending::PendCast(msg_2);
                    srv_loop(if (al_truthy(&(hold)) || (reloadqueue_count(qu) > 0)) {
                        srv_enqueue(st, item)
                    } else {
                        srv_business(st, item, al_wrap((ref_ + 1)), true)
                    }, next)
                }
                acr_reload::ReloadSrvMsg::SrvDrain => {
                    if (al_truthy(&(hold)) || (reloadqueue_count(qu) == 0)) {
                        srv_loop(st, next)
                    } else {
                        let front = if reloadqueue_front(qu).is_none() {
                            reverse(reloadqueue_back(qu))
                        } else {
                            reloadqueue_front(qu)
                        };
                        let back = (if reloadqueue_front(qu).is_none() { None } else { reloadqueue_back(qu) });
                        let rest = make_reloadqueue(tail(front), back, al_wrap((reloadqueue_count(qu) - 1)));
                        let after = srv_business(srv_flow(st, lease, rest), head(front), al_wrap((ref_ + 1)), true);
                        srv_kick(after);
                        srv_loop(after, next)
                    }
                }
                acr_reload::ReloadSrvMsg::SrvUpgrade(ticket, from, target, extra, deadline, canary, owner, down) => {
                    let tr = srv_run_transition(st, target, extra, deadline, canary, owner, down, al_wrap((ref_ + 1)));
                    srv_send(from, acr_reload::ReloadSrvReply::SrvUpgradeReply(ticket, tail(tr)));
                    srv_loop(head(tr), next)
                }
                acr_reload::ReloadSrvMsg::SrvSuspend(ticket, from, deadline, expires, owner, new_hold) => {
                    let ok = (
                        (remaining_ms(deadline) > 0) &&
                        ((remaining_ms(expires) > 0) && (lease.is_none() || (owner == lease_owner(lease))))
                    );
                    let base = if (al_truthy(&(ok)) && al_truthy(&(owner)) && lease.is_none()) {
                        srv_app(st, srvstate_app(st), None, srvstate_last_error(st))
                    } else {
                        st
                    };
                    let after = (if al_truthy(&(ok)) { srv_flow(base, make_lease(owner, expires, new_hold), qu) } else { st });
                    srv_send(from, acr_reload::ReloadSrvReply::SrvBoolReply(ticket, ok));
                    if (al_truthy(&(ok)) && al_truthy(&(hold)) && (!al_truthy(&(new_hold)))) {
                        srv_kick(after);
                    }
                    srv_loop(after, next)
                }
                acr_reload::ReloadSrvMsg::SrvRestoreSnapshot(ticket, from, owner) => {
                    let snap = srvstate_snap(st);
                    let belongs = (owner == srv_owner(st));
                    let outcome = (if (!al_truthy(&(belongs))) { sym("restore-failed") } else { (if snap.is_none() { sym("unchanged") } else { (if al_truthy(&(rollbacksnap_restored(snap))) { sym("already-restored") } else { sym("restored") }) }) });
                    let after = if (al_truthy(&(snap)) && al_eq(outcome, sym("restored"))) {
                        srv_restore(st, snap, al_wrap((ref_ + 1)), "fleet aborted")
                    } else {
                        st
                    };
                    srv_send(from, acr_reload::ReloadSrvReply::SrvRestored(ticket, outcome));
                    srv_loop(after, next)
                }
                acr_reload::ReloadSrvMsg::SrvResume(ticket, from, owner, commit) => {
                    let snap = srvstate_snap(st);
                    let ok = if (owner == srv_owner(st)) {
                        if owner.is_none() {
                            true
                        } else {
                            if al_truthy(&(commit)) {
                                commit
                            } else {
                                (if snap.is_none() { true } else { rollbacksnap_restored(snap) })
                            }
                        }
                    } else {
                        None
                    };
                    let base = if (al_truthy(&(ok)) && al_truthy(&(owner))) {
                        srv_app(st, srvstate_app(st), None, srvstate_last_error(st))
                    } else {
                        st
                    };
                    let after = (if al_truthy(&(ok)) { srv_flow(base, None, qu) } else { st });
                    srv_send(from, acr_reload::ReloadSrvReply::SrvBoolReply(ticket, ok));
                    if (al_truthy(&(ok)) && al_truthy(&(hold))) {
                        srv_kick(after);
                    }
                    srv_loop(after, next)
                }
                acr_reload::ReloadSrvMsg::SrvGetStatus(ticket, from) => {
                    srv_send(from, acr_reload::ReloadSrvReply::SrvStatusReply(ticket, srv_make_status(st)));
                    srv_loop(st, next)
                }
                acr_reload::ReloadSrvMsg::SrvGetFleetStatus(ticket, from, owner) => {
                    if (owner == srv_owner(st)) {
                        srv_send(from, acr_reload::ReloadSrvReply::SrvStatusReply(ticket, srv_make_status(st)));
                    } else {
                        srv_send(from, acr_reload::ReloadSrvReply::SrvBoolReply(ticket, None));
                    }
                    srv_loop(st, next)
                }
                acr_reload::ReloadSrvMsg::SrvStop(ticket, from) => {
                    srv_send(from, acr_reload::ReloadSrvReply::SrvStopped(ticket));
                    sym("stopped")
                }
                acr_reload::ReloadSrvMsg::SrvWorkStarted(_, worker) => {
                    sup::exit_actor(worker, sym("kill"));
                    srv_loop(st, next)
                }
                _ => {
                    srv_loop(st, next)
                }
            }
        }
    }

    /// Start a server using the registered version and an empty bounded queue.
    // !caps: (!io !actors !try)
    pub fn reload_server_start<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, init_vsn: Symbol, app: S) -> res::Result<ReloadSrvPid<S, Q, R, K, X>, String> {
        let ent = reload_get_version(reg, init_vsn);
        if ent.is_none() {
            res::err(concat("reload-server-start: unknown version ", init_vsn.to_string()))
        } else {
            let qu: ReloadQueue<Q, R, K> = make_reloadqueue(None, None, 0);
            let st = make_srvstate(reg, ent, app, None, qu, None, 0, 0, 0, "", 0);
            let srv: ReloadSrvPid<S, Q, R, K, X> = spawn(
                (|| {
                    sup::trap_exit(true);
                    srv_loop(st, 1)
                }),
                None
            );
            res::ok(srv)
        }
    }

    /// A one-shot proxy watches the server through a removable link, absorbs late replies and
    /// identifies itself to the caller by pid, so concurrent actors never share a clock-based ref. A request
    /// the runtime cannot send (nested past the wire depth limit) is answered at once with SrvCallFailed.
    // local
    // !caps: (!io !actors !try)
    fn srv_rpc_proxy<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, request: impl Fn(Pid<ReloadSrvReply<R>>) -> bool, caller: Pid<ReloadSrvReply<R>>, deadline: i64) -> Symbol {
        sup::trap_exit(true);
        sup::link(srv);
        let me: Pid<ReloadSrvReply<R>> = self_();
        let tag: Pid<Symbol> = self_();
        let sent = xa_try(
            (|| -> bool {
                request(me)
            })
        );
        let answer = if (vecp(sent) && al_eq(al_at(sent, 0), sym("ok"))) {
            {
                let __xar_msg = recv_timeout(remaining_ms(deadline)); // recv-match
                match __xar_msg {
                    None => {
                        None
                    }
                    Some(__xar_m) => {
                        if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                            (|p| (p == srv))(head(tail(__xar_m)))) {
                            let p = head(tail(__xar_m));
                            None
                        } else {
                            let message = __xar_m;
                            message
                        }
                    }
                }
            }
        } else {
            acr_reload::ReloadSrvReply::SrvCallFailed(
                0,
                concat("reload: request not deliverable: ", try_err_str(sent))
            )
        };
        sup::unlink(srv);
        send(caller, acr_reload::ReloadSrvReply::SrvRpcDone(tag, answer));
        sym("done")
    }

    /// Drain stale proxy completions without mistaking one for this operation or resetting its timer.
    // local
    // !caps: (!io !actors)
    fn srv_await_rpc<R>(proxy: Pid<Symbol>, deadline: i64) -> Option<ReloadSrvReply<R>> {
        let __xar_msg = recv_timeout(remaining_ms(deadline)); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_reload::ReloadSrvReply::SrvRpcDone(p, answer) => {
                        if (p == proxy) {
                            answer
                        } else if (remaining_ms(deadline) == 0) {
                            None
                        } else {
                            srv_await_rpc(proxy, deadline)
                        }
                    }
                }
            }
        }
    }

    /// Use a small bounded grace for scheduling the proxy's final reply.
    // local
    // !caps: (!io !actors !try)
    fn srv_rpc<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, request: impl Fn(Pid<ReloadSrvReply<R>>) -> bool, deadline: i64) -> Option<ReloadSrvReply<R>> {
        let me: Pid<ReloadSrvReply<R>> = self_();
        let proxy: Pid<Symbol> = spawn(
            (|| {
                srv_rpc_proxy(srv, request, me, deadline)
            }),
            None
        );
        srv_await_rpc(proxy, al_wrap((deadline + 100000000)))
    }

    /// Return the failure reason (including queue overflow) rather than conflating errors with nil. A zero
    /// timeout can never observe a reply, so it fails at once without sending (no unobserved state change).
    // !caps: (!io !actors !try)
    pub fn reload_call_result<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, req: Q, timeout_ms: i64) -> res::Result<R, String> {
        if (timeout_ms < 0) {
            res::err("reload: call timeout must be non-negative")
        } else if (timeout_ms == 0) {
            res::err("reload: call timed out (zero timeout; request not sent)")
        } else {
            let reply = srv_rpc(srv, (|from| {
                send(srv, acr_reload::ReloadSrvMsg::SrvCall(0, from, req))
            }), deadline_in(bounded_ms(timeout_ms, 0)));
            let err = "reload: call timed out or server unavailable";
            if reply.is_none() {
                res::err(err)
            } else {
                match reply {
                    acr_reload::ReloadSrvReply::SrvCallReply(_, val) => {
                        res::ok(val)
                    }
                    acr_reload::ReloadSrvReply::SrvCallFailed(_, reason) => {
                        res::err(reason)
                    }
                    _ => {
                        res::err(err)
                    }
                }
            }
        }
    }

    /// Preserve the optional-value call API, rejecting negative timeouts without sending anything.
    // !caps: (!io !actors !try)
    pub fn reload_call<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, req: Q, timeout_ms: i64) -> Option<R> {
        let __xar_m = reload_call_result(srv, req, timeout_ms);
        if false {
            val
        } else {
            None
        }
    }

    /// Fire-and-forget casts acknowledge mailbox delivery, not successful application or buffering.
    // !caps: !actors
    pub fn reload_cast<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, msg: K) -> bool {
        send(srv, acr_reload::ReloadSrvMsg::SrvCast(msg))
    }

    /// Use the deadline computed before enqueue for both the server and its caller.
    // local
    // !caps: (!io !actors !try)
    fn request_upgrade<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, vsn: Symbol, extra: X, timeout_ms: i64, canary: i64, owner: Option<Pid<Symbol>>, down: bool) -> res::Result<Symbol, String> {
        let deadline = deadline_in(bounded_ms(timeout_ms, 5000));
        let window = bounded_ms(canary, 0);
        let err = res::err("reload: upgrade reply timed out or server unavailable");
        srv_call_rpc(srv, acr_reload::ReloadSrvMsg::SrvUpgrade(0, __from, vsn, extra, deadline, window, owner, down), al_wrap((deadline + 100000000)), err, acr_reload::ReloadSrvReply::SrvUpgradeReply(_wild, outcome), outcome)
    }

    /// Migrate and health-check under one caller deadline, optionally protecting canary writes.
    // !caps: (!io !actors !try)
    pub fn reload_upgrade<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, vsn: Symbol, extra: X, timeout_ms: i64, canary_ms: i64) -> res::Result<Symbol, String> {
        request_upgrade(srv, vsn, extra, timeout_ms, canary_ms, None, None)
    }

    /// Explicit downgrade deliberately runs the target code-change, unlike snapshot restoration.
    // !caps: (!io !actors !try)
    pub fn reload_downgrade<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, vsn: Symbol, extra: X, timeout_ms: i64) -> res::Result<Symbol, String> {
        request_upgrade(srv, vsn, extra, timeout_ms, 0, None, true)
    }

    /// Reserve or suspend only while this request's deadline and requested lease are still live.
    // local
    // !caps: (!io !actors !try)
    fn request_suspend<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeout_ms: i64, lease_ms: i64, owner: Option<Pid<Symbol>>, hold: bool) -> bool {
        let deadline = deadline_in(bounded_ms(timeout_ms, 5000));
        let lease = deadline_in(lease_ms);
        srv_call_rpc(srv, acr_reload::ReloadSrvMsg::SrvSuspend(0, __from, deadline, lease, owner, hold), deadline, None, acr_reload::ReloadSrvReply::SrvBoolReply(_wild, ok), ok)
    }

    /// Buffer business traffic until explicitly resumed or the positive suspend lease elapses.
    // !caps: (!io !actors !try)
    pub fn reload_suspend_lease<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeout_ms: i64, lease_ms: i64) -> bool {
        if (lease_ms > 0) {
            request_suspend(srv, timeout_ms, bounded_ms(lease_ms, 30000), None, true)
        } else {
            None
        }
    }

    /// Default suspension leases expire after 30 seconds; an abandoned controller cannot wedge the server.
    // !caps: (!io !actors !try)
    pub fn reload_suspend<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeout_ms: i64) -> bool {
        reload_suspend_lease(srv, timeout_ms, 30000)
    }

    /// End a reservation only for its owner and never release an unrestored abort snapshot.
    // local
    // !caps: (!io !actors !try)
    fn request_resume<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeout_ms: i64, owner: Option<Pid<Symbol>>, commit: bool) -> bool {
        srv_call_rpc(srv, acr_reload::ReloadSrvMsg::SrvResume(0, __from, owner, commit), deadline_in(bounded_ms(timeout_ms, 5000)), None, acr_reload::ReloadSrvReply::SrvBoolReply(_wild, ok), ok)
    }

    /// Resume pending work in FIFO order without waiting for handlers to finish.
    // !caps: (!io !actors !try)
    pub fn reload_resume<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeout_ms: i64) -> bool {
        request_resume(srv, timeout_ms, None, None)
    }

    /// Query committed live status, or return nil if the server does not respond.
    // !caps: (!io !actors !try)
    pub fn reload_status<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeout_ms: i64) -> Option<ReloadStatus> {
        srv_call_rpc(srv, acr_reload::ReloadSrvMsg::SrvGetStatus(0, __from), deadline_in(bounded_ms(timeout_ms, 5000)), None, acr_reload::ReloadSrvReply::SrvStatusReply(_wild, st), st)
    }

    /// Stop at the next FIFO control opportunity, even when business traffic is suspended.
    // !caps: (!io !actors !try)
    pub fn reload_server_stop<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, timeout_ms: i64) -> bool {
        srv_call_rpc(srv, acr_reload::ReloadSrvMsg::SrvStop(0, __from), deadline_in(bounded_ms(timeout_ms, 5000)), None, acr_reload::ReloadSrvReply::SrvStopped(_wild), true)
    }

    /// Kill servers started by a fleet start that failed part-way, so no orphan keeps running.
    // local
    // !caps: !actors
    fn fleet_kill_all<S, Q, R, K, X>(srvs: Vec<ReloadSrvPid<S, Q, R, K, X>>) -> bool {
        if srvs.is_none() {
            true
        } else {
            sup::exit_actor(head(srvs), sym("kill"));
            fleet_kill_all(tail(srvs))
        }
    }

    /// Spawn n hot-upgradeable worker actors initialized at init-vsn; on a failure, the servers already
    /// started are killed before the error is returned.
    // local
    // !caps: (!io !actors !try)
    fn fleet_start_loop<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, init_vsn: Symbol, init_state: S, rem: i64, acc: Vec<ReloadSrvPid<S, Q, R, K, X>>) -> res::Result<Vec<ReloadSrvPid<S, Q, R, K, X>>, String> {
        if (rem <= 0) {
            res::ok(reverse(acc))
        } else {
            let __xar_m = reload_server_start(reg, init_vsn, init_state);
            if false {
                fleet_kill_all(acc);
                res::err(e)
            } else if false {
                fleet_start_loop(reg, init_vsn, init_state, al_wrap((rem - 1)), cons(srv, acc))
            } else {
                None
            }
        }
    }

    /// Start a managed fleet of count hot-upgradeable worker actors on init-vsn (all or none).
    // !caps: (!io !actors !try)
    pub fn reload_fleet_start<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, init_vsn: Symbol, init_state: S, count: i64) -> res::Result<Vec<ReloadSrvPid<S, Q, R, K, X>>, String> {
        if (count <= 0) {
            res::err("reload-fleet-start: count must be positive")
        } else {
            fleet_start_loop(reg, init_vsn, init_state, count, None)
        }
    }

    /// Stop all worker actors in a fleet.
    // !caps: (!io !actors !try)
    pub fn reload_fleet_stop<S, Q, R, K, X>(workers: Vec<ReloadSrvPid<S, Q, R, K, X>>, timeout_ms: i64) -> bool {
        if workers.is_none() {
            true
        } else {
            reload_server_stop(head(workers), timeout_ms);
            reload_fleet_stop(tail(workers), timeout_ms)
        }
    }

    /// Pair each worker with its rollout state, preserving input order in the final report.
    pub struct FleetItem<S, Q, R, K, X> {
        pub worker: ReloadSrvPid<S, Q, R, K, X>,
        pub reserved: bool,
        pub upgrade: Symbol,
        pub error: String,
    }

    pub fn make_fleetitem<S, Q, R, K, X>(worker: ReloadSrvPid<S, Q, R, K, X>, reserved: bool, upgrade: Symbol, error: String) -> FleetItem<S, Q, R, K, X> {
        FleetItem { worker, reserved, upgrade, error }
    }

    /// Scan workers against seen map in O(N) to detect duplicate pids.
    // local
    fn fleet_dup_go<S, Q, R, K, X>(workers: Vec<ReloadSrvPid<S, Q, R, K, X>>, seen: HashMap<ReloadSrvPid<S, Q, R, K, X>, bool>) -> bool {
        if workers.is_none() {
            None
        } else {
            let w = head(workers);
            if seen.contains_key(w) {
                true
            } else {
                fleet_dup_go(tail(workers), map_put(seen, w, true))
            }
        }
    }

    /// True when some pid occurs twice in the worker list in O(N).
    // local
    fn fleet_dup_p<S, Q, R, K, X>(workers: Vec<ReloadSrvPid<S, Q, R, K, X>>) -> bool {
        fleet_dup_go(workers, HashMap::new())
    }

    /// Reserve and query every worker before starting migration; nil status is a failure, not a skip.
    // local
    // !caps: (!io !actors !try)
    fn fleet_reserve<S, Q, R, K, X>(workers: Vec<ReloadSrvPid<S, Q, R, K, X>>, owner: Pid<Symbol>, timeout: i64, lease_ms: i64, probe_first: bool, blocked: bool, rev: Vec<FleetItem<S, Q, R, K, X>>) -> Vec<FleetItem<S, Q, R, K, X>> {
        if workers.is_none() {
            reverse(rev)
        } else {
            let w = head(workers);
            let status = (if al_truthy(&(blocked)) { None } else { reload_status(w, timeout) });
            let reserved = if (!status.is_none()) {
                request_suspend(w, timeout, lease_ms, owner, (!al_truthy(&(probe_first))))
            } else {
                None
            };
            let err = (if al_truthy(&(blocked)) { "" } else { (if status.is_none() { "worker status unavailable" } else { (if (!al_truthy(&(reserved))) { "worker reservation failed" } else { "" }) }) });
            let row = make_fleetitem(w, reserved, sym("not-attempted"), err);
            fleet_reserve(tail(workers), owner, timeout, lease_ms, None, (if al_truthy(&(blocked)) { blocked } else { (!al_truthy(&(reserved))) }), cons(row, rev))
        }
    }

    /// Find the first failed phase, retaining other workers' independent outcomes in the report.
    // local
    fn fleet_first_error<S, Q, R, K, X>(items: Vec<FleetItem<S, Q, R, K, X>>) -> String {
        if items.is_none() {
            ""
        } else if (!(fleetitem_error(head(items)) == "")) {
            fleetitem_error(head(items))
        } else {
            fleet_first_error(tail(items))
        }
    }

    /// Catch probe exceptions and verify the canary still serves the new version after the probe.
    // local
    // !caps: (!io !actors !try)
    fn fleet_probe<S, Q, R, K, X>(w: ReloadSrvPid<S, Q, R, K, X>, target: Symbol, timeout: i64, probe: Option<Box<dyn Fn(ReloadSrvPid<S, Q, R, K, X>) -> res::Result<bool, String>>>) -> String {
        let err = if probe.is_none() {
            ""
        } else {
            {
                let tr = xa_try(
                    (|| {
                        probe(w)
                    })
                );
                if al_eq(al_at(tr, 0), sym("ok")) {
                    let __xar_m = al_at(tr, 1);
                    if false {
                        if al_truthy(&(ok)) {
                            ""
                        } else {
                            "canary probe returned false"
                        }
                    } else if false {
                        e
                    } else {
                        None
                    }
                } else {
                    try_err_str(tr)
                }
            }
        };
        if (!(err == "")) {
            err
        } else {
            let status = reload_status(w, timeout);
            if status.is_none() {
                "canary status unavailable"
            } else if (!(al_eq(target, reloadstatus_version(status)))) {
                "canary rolled back"
            } else {
                ""
            }
        }
    }

    /// Upgrade held workers; only the first canary is allowed to serve traffic before the decision.
    // local
    // !caps: (!io !actors !try)
    fn fleet_migrate<S, Q, R, K, X>(items: Vec<FleetItem<S, Q, R, K, X>>, owner: Pid<Symbol>, target: Symbol, extra: X, timeout: i64, lease_ms: i64, canary_ms: i64, probe_first: bool, probe: Option<Box<dyn Fn(ReloadSrvPid<S, Q, R, K, X>) -> res::Result<bool, String>>>, rev: Vec<FleetItem<S, Q, R, K, X>>) -> Vec<FleetItem<S, Q, R, K, X>> {
        if items.is_none() {
            reverse(rev)
        } else {
            let row = head(items);
            let w = fleetitem_worker(row);
            let __xar_m = request_upgrade(w, target, extra, timeout, canary_ms, owner, None);
            if false {
                append(reverse(cons(make_fleetitem(w, true, sym("failed"), e), rev)), tail(items))
            } else if false {
                let probe_err = (if al_truthy(&(probe_first)) { fleet_probe(w, target, timeout, probe) } else { "" });
                let err = if (al_truthy(&(probe_first)) &&
                        (!(al_truthy(&(request_suspend(w, timeout, lease_ms, owner, true))))) &&
                        (probe_err == "")) {
                    "canary could not be held"
                } else {
                    probe_err
                };
                let next = make_fleetitem(w, true, sym("upgraded"), err);
                if (err == "") {
                    fleet_migrate(tail(items), owner, target, extra, timeout, lease_ms, canary_ms, None, probe, cons(next, rev))
                } else {
                    append(reverse(cons(next, rev)), tail(items))
                }
            } else {
                None
            }
        }
    }

    /// Ensure the held worker still belongs to this transaction when checking its version.
    // local
    // !caps: (!io !actors !try)
    fn request_fleet_status<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, owner: Pid<Symbol>, timeout: i64) -> Option<ReloadStatus> {
        srv_call_rpc(srv, acr_reload::ReloadSrvMsg::SrvGetFleetStatus(0, __from, owner), deadline_in(timeout), None, acr_reload::ReloadSrvReply::SrvStatusReply(_wild, st), st)
    }

    /// Check every held worker and reject missing status or uncommitted versions before publication.
    // local
    // !caps: (!io !actors !try)
    fn fleet_ready<S, Q, R, K, X>(items: Vec<FleetItem<S, Q, R, K, X>>, owner: Pid<Symbol>, target: Symbol, timeout: i64, rev: Vec<FleetItem<S, Q, R, K, X>>) -> Vec<FleetItem<S, Q, R, K, X>> {
        if items.is_none() {
            reverse(rev)
        } else {
            let row = head(items);
            let w = fleetitem_worker(row);
            let st = request_fleet_status(w, owner, timeout);
            let err = (if st.is_none() { "worker status unavailable before commit" } else { (if (!al_truthy(&(reloadstatus_suspended(st)))) { "worker lost its suspension before commit" } else { (if ((!(al_eq(reloadstatus_version(st), target))) ||
                (!al_truthy(&(reloadstatus_canary_active(st))))) { "worker did not retain staged target version" } else { "" }) }) });
            fleet_ready(tail(items), owner, target, timeout, cons(make_fleetitem(w, true, fleetitem_upgrade(row), err), rev))
        }
    }

    /// Ask the worker to restore its own saved entry and state, and distinguish failure from no-op.
    // local
    // !caps: (!io !actors !try)
    fn request_restore<S, Q, R, K, X>(srv: ReloadSrvPid<S, Q, R, K, X>, owner: Pid<Symbol>, timeout: i64) -> Symbol {
        srv_call_rpc(srv, acr_reload::ReloadSrvMsg::SrvRestoreSnapshot(0, __from, owner), deadline_in(timeout), sym("restore-failed"), acr_reload::ReloadSrvReply::SrvRestored(_wild, outcome), outcome)
    }

    /// Verify restore and resume independently, and report unavailable versions explicitly as nil.
    // local
    // !caps: (!io !actors !try)
    fn fleet_finish<S, Q, R, K, X>(items: Vec<FleetItem<S, Q, R, K, X>>, owner: Pid<Symbol>, timeout: i64, decision: Symbol, rev: Vec<FleetWorkerOutcome>) -> Vec<FleetWorkerOutcome> {
        if items.is_none() {
            reverse(rev)
        } else {
            let row = head(items);
            let w = fleetitem_worker(row);
            let reserved = fleetitem_reserved(row);
            let rollback = if (al_truthy(&(reserved)) && al_eq(decision, sym("aborted"))) {
                request_restore(w, owner, timeout)
            } else {
                sym("not-requested")
            };
            let status = reload_status(w, timeout);
            let version = (if status.is_none() { None } else { reloadstatus_version(status) });
            let resumed = (if (!al_truthy(&(reserved))) { sym("not-requested") } else { (if al_eq(decision, sym("unknown")) { sym("deferred-to-lease") } else { (if al_truthy(&(request_resume(w, timeout, owner, al_eq(decision, sym("committed"))))) { sym("resumed") } else { sym("resume-failed") }) }) });
            let outcome = make_fleetworkeroutcome(version, fleetitem_upgrade(row), rollback, resumed, fleetitem_error(row));
            fleet_finish(tail(items), owner, timeout, decision, cons(outcome, rev))
        }
    }

    /// Count only explicit phase acknowledgements and mark unconfirmed cleanup in the report.
    // local
    fn fleet_summary(rows: Vec<FleetWorkerOutcome>, ups: i64, backs: i64, clean: bool) -> (i64, i64, bool) {
        if rows.is_none() {
            (ups, backs, clean)
        } else {
            let row = head(rows);
            let rb = fleetworkeroutcome_rollback(row);
            let resume = fleetworkeroutcome_resume(row);
            fleet_summary(tail(rows), al_wrap((ups + (if al_eq(fleetworkeroutcome_upgrade(row), sym("upgraded")) { 1 } else { 0 }))), al_wrap((backs + (if (al_eq(rb, sym("restored")) || al_eq(rb, sym("already-restored"))) { 1 } else { 0 }))), if al_truthy(&(clean)) {
                (
                    (!(al_eq(rb, sym("restore-failed")))) &&
                    ((!(al_eq(resume, sym("resume-failed")))) && (!fleetworkeroutcome_version(row).is_none()))
                )
            } else {
                None
            })
        }
    }

    /// Roll out atomically or canary-first. The fleet canary protects writes through the decision;
    /// once committed, individual workers do not roll back independently. Invalid requests return Err.
    /// Attempted rollouts return a report in input order. Committed and completed differ if registry
    /// publication succeeded but a worker's resume could not be confirmed.
    // !caps: (!io !actors !try)
    pub fn reload_fleet_upgrade<S, Q, R, K, X>(reg: ReloadRegPid<S, Q, R, K, X>, workers: Vec<ReloadSrvPid<S, Q, R, K, X>>, target: Symbol, extra: X, strategy: Symbol, timeout_ms: i64, canary_ms: i64, probe: Option<Box<dyn Fn(ReloadSrvPid<S, Q, R, K, X>) -> res::Result<bool, String>>>) -> res::Result<FleetUpgradeReport, String> {
        if workers.is_none() {
            res::err("reload-fleet-upgrade: empty worker fleet")
        } else if (!(al_eq(strategy, sym("atomic")) || al_eq(strategy, sym("canary")))) {
            res::err("reload-fleet-upgrade: unknown strategy")
        } else if al_truthy(&(fleet_dup_p(workers))) {
            res::err("reload-fleet-upgrade: duplicate worker pid")
        } else {
            let owner: Pid<Symbol> = spawn(
                (|| {
                    sym("fleet-token")
                }),
                None
            );
            let timeout = (if (timeout_ms <= 0) { 5000 } else { bounded_ms(timeout_ms, 5000) });
            let lease_ms = bounded_ms((30000 + ((8 + (10 * workers.len())) * timeout)), 86400000);
            let canary = al_eq(strategy, sym("canary"));
            let old = reload_current_version(reg);
            let reserved = fleet_reserve(workers, owner, timeout, lease_ms, canary, None, None);
            let migrated = if (fleet_first_error(reserved) == "") {
                fleet_migrate(reserved, owner, target, extra, timeout, lease_ms, canary_ms, canary, probe, None)
            } else {
                reserved
            };
            let ready = if (fleet_first_error(migrated) == "") {
                fleet_ready(migrated, owner, target, timeout, None)
            } else {
                migrated
            };
            let reason = fleet_first_error(ready);
            let decision = (if (reason == "") { reg_commit_fleet(reg, owner, target, timeout) } else { sym("aborted") });
            let committed = al_eq(decision, sym("committed"));
            let rows = fleet_finish(ready, owner, timeout, decision, None);
            let (up, back, clean) = fleet_summary(rows, 0, 0, true);
            let err = (if (!(reason == "")) { reason } else { (if al_eq(decision, sym("unknown")) { "registry decision unconfirmed; cleanup deferred to lease" } else { (if (!al_truthy(&(committed))) { "registry rejected commit" } else { (if (!al_truthy(&(clean))) { "worker cleanup unconfirmed" } else { "" }) }) }) });
            if (al_truthy(&(committed)) && al_truthy(&(clean))) {
                otp::gen_cast(reg, acr_reload::ReloadRegReq::RegForgetFleet(owner));
            }
            reg_record_audit(reg, (if al_truthy(&(committed)) { sym("fleet-upgrade") } else { sym("fleet-abort") }), old, target, (if al_truthy(&(committed)) { sym("ok") } else { sym("aborted") }), concat(err, "; restored=", back.to_string()));
            res::ok(
                make_fleetupgradereport(
                    strategy,
                    target,
                    up,
                    back,
                    committed,
                    (if al_truthy(&(committed)) { clean } else { None }),
                    err,
                    rows
                )
            )
        }
    }

}

