// [Alien pure view (rust) | 7 fns, 0 structs | 6 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_http_client {
    // export: httpclientresp, format-http-request-wire, read-http-response-loop, http-request-impl, tls-read-http-response-loop, https-fetch-pinned-impl

    use acr_net as net;

    use acr_tls as tls;

    use acr_http_parse::*;

    /// Parsed HTTP/1.1 client response record returned by plain TCP and TLS 1.3 client readers.
    pub type HttpClientResp = HashMap<Val, Val> /* record {:body: String, :headers: HashMap<String, AlienVal<(String, Vec<String>)>>, :reason: String, :status: i64, :version: String} */;

    /// Formats a validated HTTP/1.1 request wire message with sanitized headers, Host, Connection, and Content-Length.
    /// Suppresses Content-Length when Transfer-Encoding is already supplied.
    pub fn format_http_request_wire<K, U>(host: String, port: i64, method: String, req_path: String, headers: Option<HashMap<K, U>>, body: String, keep_alive: bool) -> String {
        let hdrs = (if mapp(headers) { headers } else { HashMap::new() });
        let req_body = (if stringp(body) { body } else { "" });
        let req_line = concat(method, " ", req_path, " HTTP/1.1\r\n");
        let ft = format_headers_tracked(hdrs, map_keys(hdrs), vec![req_line], None, None, None, None, true, None);
        let h1 = al_at(ft, 0);
        let has_cl = al_at(ft, 1);
        let has_conn = al_at(ft, 2);
        let has_te = al_at(ft, 3);
        let has_host = al_at(ft, 4);
        let host_hdr = if ((host.len() > 0) && (bytes_find_byte(host, 0, 58) >= 0) && (!(al_at(host, 0) == 91))) {
            concat("[", host, "]")
        } else {
            host
        };
        let h2 = if al_truthy(&(has_host)) {
            h1
        } else {
            cons(concat("Host: ", host_hdr, ":", port.to_string(), "\r\n"), h1)
        };
        let h3 = if al_truthy(&(has_conn)) {
            h2
        } else {
            cons(
                (if al_truthy(&(keep_alive)) { "Connection: keep-alive\r\n" } else { "Connection: close\r\n" }),
                h2
            )
        };
        let h4 = if (al_truthy(&(has_cl)) ||
                al_truthy(&(has_te)) ||
                ((req_body.len() == 0) && ((method == "GET") || (method == "HEAD")))) {
            h3
        } else {
            cons(concat("Content-Length: ", req_body.len().to_string(), "\r\n"), h3)
        };
        let parts = (if (req_body.len() > 0) { cons(req_body, cons("\r\n", h4)) } else { cons("\r\n", h4) });
        bytes_concat(reverse(parts))
    }

    /// Reads and parses an HTTP/1.1 response from connected socket fd, skipping bounded 1xx interim
    /// responses (other than 101 Switching Protocols) per RFC 9110/9112 before parsing the final response.
    // !caps: !io
    pub fn read_http_response_loop(fd: i64, buf: String, method: String, timeout_ms: i64, rem_1xx: i64) -> (Option<HttpClientResp>, bool) {
        let hr = read_header_block(fd, buf, 65536, timeout_ms, 0);
        if (!(al_eq(al_at(hr, 0), sym("ok")))) {
            cons(None, None)
        } else {
            let hdr_block = al_at(hr, 1);
            let rest0 = al_at(hr, 2);
            let hblen = hdr_block.len();
            let first_crlf = string_find(hdr_block, "\r\n", 0);
            let sline = if (first_crlf >= 0) {
                (&hdr_block[0..first_crlf] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                hdr_block
            };
            let hdr_start = (if (first_crlf >= 0) { al_wrap((first_crlf + 2)) } else { hblen });
            let sl = if al_truthy(&(http_head_framing_ok_p(hdr_block))) {
                parse_status_line(sline)
            } else {
                vec![sym("err"), "invalid header framing", 0, ""]
            };
            if (!(al_eq(al_at(sl, 0), sym("ok")))) {
                cons(None, None)
            } else {
                let version = al_at(sl, 1);
                let status = al_at(sl, 2);
                let reason = al_at(sl, 3);
                let headers0 = http_parse_headers(hdr_block, hdr_start, hblen);
                let headers = (if headers0.is_none() { HashMap::new() } else { headers0 });
                let has_te = headers.contains_key("transfer-encoding");
                let te0 = (if al_truthy(&(has_te)) { headers.get("transfer-encoding") } else { "" });
                let te = (if stringp(te0) { te0 } else { "" });
                let has_cl = headers.contains_key("content-length");
                let is_interim = ((status >= 100) && ((status < 200) && (!(status == 101))));
                let upgrade = ((status == 101) || ((method == "CONNECT") && ((status >= 200) && (status < 300))));
                let no_body = if al_truthy(&(upgrade)) {
                    upgrade
                } else {
                    ((method == "HEAD") || ((status == 204) || (status == 304)))
                };
                if headers0.is_none() {
                    cons(None, None)
                } else if al_truthy(&(is_interim)) {
                    if (rem_1xx <= 0) {
                        cons(None, None)
                    } else {
                        read_http_response_loop(fd, rest0, method, timeout_ms, al_wrap((rem_1xx - 1)))
                    }
                } else if al_truthy(&(no_body)) {
                    cons(
                        HashMap::from([
                            (sym(":status"), status),
                            (sym(":reason"), reason),
                            (sym(":version"), version),
                            (sym(":headers"), headers),
                            (sym(":body"), "")
                        ]),
                        None
                    )
                } else if (al_truthy(&(has_te)) && al_truthy(&(has_cl))) {
                    cons(None, None)
                } else {
                    let cl0 = (if al_truthy(&(has_cl)) { headers.get("content-length") } else { "" });
                    let cl = (if (al_truthy(&(has_cl)) && stringp(cl0)) { http_parse_nonneg_int(cl0) } else { -1 });
                    let br = (if al_truthy(&(has_te)) { if (http_ascii_lower(http_trim_ows(te)) == "chunked") {
                        http_read_chunked(fd, rest0, 16777216, timeout_ms)
                    } else {
                        vec![sym("err"), "unsupported transfer encoding", ""]
                    } } else { (if al_truthy(&(has_cl)) { if ((cl >= 0) && (cl <= 16777216)) {
                        http_read_exact_body(fd, rest0, cl, timeout_ms)
                    } else {
                        vec![sym("err"), "invalid content length", ""]
                    } } else { (if (rest0.len() > 0) { read_until_eof_loop(fd, 16777216, timeout_ms, rest0.len(), vec![rest0]) } else { read_until_eof_loop(fd, 16777216, timeout_ms, 0, None) }) }) });
                    if (!(al_eq(al_at(br, 0), sym("ok")))) {
                        cons(None, None)
                    } else {
                        cons(
                            HashMap::from([
                                (sym(":status"), status),
                                (sym(":reason"), reason),
                                (sym(":version"), version),
                                (sym(":headers"), headers),
                                (sym(":body"), al_at(br, 1))
                            ]),
                            if al_truthy(&((if al_truthy(&(has_te)) { has_te } else { has_cl }))) {
                                if ((al_at(br, 2)).len() == 0) {
                                    if (!(al_truthy(&(has_te)) && (version == "HTTP/1.0"))) {
                                        http_should_keep_alive_p(version, headers)
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        )
                    }
                }
            }
        }
    }

    /// Reads and parses an HTTP/1.1 response from connected socket fd, returning response record or nil.
    // local
    // !caps: !io
    fn read_http_response(fd: i64, method: String, timeout_ms: i64) -> Option<HttpClientResp> {
        head(read_http_response_loop(fd, "", method, timeout_ms, 16))
    }

    /// Validates the request target and performs the request for acr-http-request, returning the response or nil.
    // !caps: !io
    pub fn http_request_impl<K, U>(host: String, port: i64, method: String, path: String, headers: Option<HashMap<K, U>>, body: String, timeout_ms: i64) -> Option<HttpClientResp> {
        let req_path = (if (stringp(path) && (path.len() > 0)) { path } else { "/" });
        if (!(stringp(method) &&
            al_truthy(&(http_token_range_p(method, 0, method.len()))) &&
            al_truthy(&(wire_atom_p(req_path))) &&
            al_truthy(&(wire_atom_p(host))))) {
            None
        } else {
            acr_http_send_request(host, port, method, req_path, headers, body, timeout_ms)
        }
    }

    /// Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request.
    // local
    // !caps: !io
    fn acr_http_send_request<K, U>(host: String, port: i64, method: String, req_path: String, headers: Option<HashMap<K, U>>, body: String, timeout_ms: i64) -> Option<HttpClientResp> {
        let fd = net::acr_tcp_connect_opt(host, port, timeout_ms);
        if fd.is_none() {
            None
        } else {
            let wire = format_http_request_wire(host, port, method, req_path, headers, body, None);
            let nw = net::acr_tcp_write_opt(fd, wire, timeout_ms);
            if (nw.is_none() || (!(nw == wire.len()))) {
                net::acr_tcp_close(fd);
                None
            } else {
                let resp = read_http_response(fd, method, timeout_ms);
                net::acr_tcp_close(fd);
                resp
            }
        }
    }

    /// Reads and parses an HTTP/1.1 response over TLS 1.3, skipping bounded 1xx interim responses
    /// (other than 101 Switching Protocols) per RFC 9110/9112. Returns #('ok resp next-buf conn1)
    /// or #('err nil "" conn1).
    // !caps: !io
    pub fn tls_read_http_response_loop(conn: tls::Tlsconnection, buf: String, method: String, timeout_ms: i64, rem_1xx: i64) -> (Symbol, Option<HttpClientResp>, String, tls::Tlsconnection) {
        let __xar_m = tls_read_header_block(conn, buf, 65536, timeout_ms, 0);
        if false {
            vec![sym("err"), None, "", c1]
        } else if false {
            let hblen = hdr_block.len();
            let first_crlf = string_find(hdr_block, "\r\n", 0);
            let sline = if (first_crlf >= 0) {
                (&hdr_block[0..first_crlf] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                hdr_block
            };
            let hdr_start = (if (first_crlf >= 0) { al_wrap((first_crlf + 2)) } else { hblen });
            let sl = if al_truthy(&(http_head_framing_ok_p(hdr_block))) {
                parse_status_line(sline)
            } else {
                vec![sym("err"), "invalid header framing", 0, ""]
            };
            if (!(al_eq(al_at(sl, 0), sym("ok")))) {
                vec![sym("err"), None, "", c1]
            } else {
                let version = al_at(sl, 1);
                let status = al_at(sl, 2);
                let reason = al_at(sl, 3);
                let headers0 = http_parse_headers(hdr_block, hdr_start, hblen);
                let headers = (if headers0.is_none() { HashMap::new() } else { headers0 });
                let has_te = headers.contains_key("transfer-encoding");
                let te0 = (if al_truthy(&(has_te)) { headers.get("transfer-encoding") } else { "" });
                let te = (if stringp(te0) { te0 } else { "" });
                let has_cl = headers.contains_key("content-length");
                let is_interim = ((status >= 100) && ((status < 200) && (!(status == 101))));
                let upgrade = ((status == 101) || ((method == "CONNECT") && ((status >= 200) && (status < 300))));
                let no_body = if al_truthy(&(upgrade)) {
                    upgrade
                } else {
                    ((method == "HEAD") || ((status == 204) || (status == 304)))
                };
                if headers0.is_none() {
                    vec![sym("err"), None, "", c1]
                } else if al_truthy(&(is_interim)) {
                    if (rem_1xx <= 0) {
                        vec![sym("err"), None, "", c1]
                    } else {
                        tls_read_http_response_loop(c1, rest0, method, timeout_ms, al_wrap((rem_1xx - 1)))
                    }
                } else if al_truthy(&(no_body)) {
                    vec![
                        sym("ok"),
                        HashMap::from([
                            (sym(":status"), status),
                            (sym(":reason"), reason),
                            (sym(":version"), version),
                            (sym(":headers"), headers),
                            (sym(":body"), "")
                        ]),
                        rest0,
                        c1
                    ]
                } else if (al_truthy(&(has_te)) && al_truthy(&(has_cl))) {
                    vec![sym("err"), None, "", c1]
                } else if al_truthy(&(has_te)) {
                    if (!(http_ascii_lower(http_trim_ows(te)) == "chunked")) {
                        vec![sym("err"), None, "", c1]
                    } else {
                        let __xar_m_2 = tls_read_chunked_loop(c1, rest0, 16777216, timeout_ms, 0, None);
                        if false {
                            vec![sym("err"), None, "", c2]
                        } else if false {
                            vec![sym("err"), None, "", c2]
                        } else if false {
                            vec![
                                sym("ok"),
                                HashMap::from([
                                    (sym(":status"), status),
                                    (sym(":reason"), reason),
                                    (sym(":version"), version),
                                    (sym(":headers"), headers),
                                    (sym(":body"), body)
                                ]),
                                rest1,
                                c2
                            ]
                        } else {
                            None
                        }
                    }
                } else if al_truthy(&(has_cl)) {
                    let cl0 = headers.get("content-length");
                    let cl = (if stringp(cl0) { http_parse_nonneg_int(cl0) } else { -1 });
                    if ((cl < 0) || (cl > 16777216)) {
                        vec![sym("err"), None, "", c1]
                    } else {
                        let __xar_m_2 = tls_read_exact_body(c1, rest0, cl, timeout_ms);
                        if false {
                            vec![sym("err"), None, "", c2]
                        } else if false {
                            vec![sym("err"), None, "", c2]
                        } else if false {
                            vec![
                                sym("ok"),
                                HashMap::from([
                                    (sym(":status"), status),
                                    (sym(":reason"), reason),
                                    (sym(":version"), version),
                                    (sym(":headers"), headers),
                                    (sym(":body"), body)
                                ]),
                                rest1,
                                c2
                            ]
                        } else {
                            None
                        }
                    }
                } else {
                    let br = if (rest0.len() > 0) {
                        tls_read_until_eof_loop(c1, 16777216, timeout_ms, rest0.len(), vec![rest0])
                    } else {
                        tls_read_until_eof_loop(c1, 16777216, timeout_ms, 0, None)
                    };
                    let __xar_m_2 = br;
                    if false {
                        vec![sym("err"), None, "", c2]
                    } else if false {
                        vec![sym("err"), None, "", c2]
                    } else if false {
                        vec![
                            sym("ok"),
                            HashMap::from([
                                (sym(":status"), status),
                                (sym(":reason"), reason),
                                (sym(":version"), version),
                                (sym(":headers"), headers),
                                (sym(":body"), body)
                            ]),
                            rest1,
                            c2
                        ]
                    } else {
                        None
                    }
                }
            }
        } else {
            None
        }
    }

    /// Internal implementation of acr-https-fetch-pinned returning (? HttpClientResp).
    // !caps: (!io !fs-ro)
    pub fn https_fetch_pinned_impl<K, U>(host: String, port: i64, method: String, path: String, headers: Option<HashMap<K, U>>, body: String, expected_pub: String, timeout_ms: i64) -> Option<HttpClientResp> {
        let req_path = (if (stringp(path) && (path.len() > 0)) { path } else { "/" });
        if (!(stringp(method) &&
            al_truthy(&(http_token_range_p(method, 0, method.len()))) &&
            al_truthy(&(wire_atom_p(req_path))) &&
            al_truthy(&(wire_atom_p(host))) &&
            (expected_pub.len() == 32))) {
            None
        } else {
            let conn = tls::acr_tls_connect_pinned(host, port, expected_pub, timeout_ms);
            if conn.is_none() {
                None
            } else {
                let wire = format_http_request_wire(host, port, method, req_path, headers, body, None);
                let c2 = tls::acr_tls_write(conn, wire);
                if c2.is_none() {
                    None
                } else {
                    let rr = tls_read_http_response_loop(c2, "", method, timeout_ms, 16);
                    tls::acr_tls_close(al_at(rr, 3));
                    if al_eq(al_at(rr, 0), sym("ok")) {
                        al_at(rr, 1)
                    } else {
                        None
                    }
                }
            }
        }
    }

}

