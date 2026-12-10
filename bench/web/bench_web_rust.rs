// bench/web/bench_web_rust.rs -- Zero-crate matched Rust (-O3) 4-thread SO_REUSEPORT epoll baseline
// for W1 (routed JSON), W3 (ALNR v1 binary RPC), W4 (auto-escaped 100-row SSR HTML), and W8a (10k KV).

use std::collections::HashMap;
use std::env;
use std::fmt::Write as FmtWrite;
use std::io::{self, Write};
use std::mem;
use std::ptr;
use std::sync::Arc;
use std::thread;

const AF_INET: i32 = 2;
const SOCK_STREAM: i32 = 1;
const SOL_SOCKET: i32 = 1;
const SO_REUSEADDR: i32 = 2;
const SO_REUSEPORT: i32 = 15;
const IPPROTO_TCP: i32 = 6;
const TCP_NODELAY: i32 = 1;
const F_GETFL: i32 = 3;
const F_SETFL: i32 = 4;
const O_NONBLOCK: i32 = 0o4000;
const MSG_NOSIGNAL: i32 = 0x4000;
const EPOLLIN: u32 = 0x001;
const EPOLL_CTL_ADD: i32 = 1;
const EPOLL_CTL_DEL: i32 = 2;
const EINTR: i32 = 4;
const EAGAIN: i32 = 11;

#[repr(C)]
struct SockAddrIn {
    sin_family: u16,
    sin_port: u16,
    sin_addr: u32,
    sin_zero: [u8; 8],
}

#[repr(C, packed)]
#[derive(Copy, Clone)]
struct EpollEvent {
    events: u32,
    data: u64,
}

extern "C" {
    fn socket(domain: i32, ty: i32, protocol: i32) -> i32;
    fn setsockopt(fd: i32, level: i32, optname: i32, optval: *const u8, optlen: u32) -> i32;
    fn bind(fd: i32, addr: *const SockAddrIn, addrlen: u32) -> i32;
    fn listen(fd: i32, backlog: i32) -> i32;
    fn getsockname(fd: i32, addr: *mut SockAddrIn, addrlen: *mut u32) -> i32;
    fn accept(fd: i32, addr: *mut SockAddrIn, addrlen: *mut u32) -> i32;
    fn recv(fd: i32, buf: *mut u8, len: usize, flags: i32) -> isize;
    fn send(fd: i32, buf: *const u8, len: usize, flags: i32) -> isize;
    fn close(fd: i32) -> i32;
    fn fcntl(fd: i32, cmd: i32, ...) -> i32;
    fn epoll_create1(flags: i32) -> i32;
    fn epoll_ctl(epfd: i32, op: i32, fd: i32, event: *mut EpollEvent) -> i32;
    fn epoll_wait(epfd: i32, events: *mut EpollEvent, maxevents: i32, timeout: i32) -> i32;
    fn sched_yield() -> i32;
    fn __errno_location() -> *mut i32;
}

fn last_errno() -> i32 {
    unsafe { *__errno_location() }
}

fn set_nonblock(fd: i32) {
    unsafe {
        let fl = fcntl(fd, F_GETFL, 0);
        if fl >= 0 {
            fcntl(fd, F_SETFL, fl | O_NONBLOCK);
        }
    }
}

fn write_all_nb(fd: i32, data: &[u8]) {
    let mut off = 0usize;
    let mut retries = 0u32;
    while off < data.len() {
        let n = unsafe { send(fd, data.as_ptr().add(off), data.len() - off, MSG_NOSIGNAL) };
        if n > 0 {
            off += n as usize;
            retries = 0;
        } else if n < 0 {
            let err = last_errno();
            if err == EINTR {
                continue;
            }
            if err == EAGAIN && retries < 10_000 {
                retries += 1;
                unsafe { sched_yield(); }
                continue;
            }
            break;
        } else {
            break;
        }
    }
}

fn esc_html(dst: &mut String, s: &str) {
    for c in s.chars() {
        match c {
            '&' => dst.push_str("&amp;"),
            '<' => dst.push_str("&lt;"),
            '>' => dst.push_str("&gt;"),
            '"' => dst.push_str("&quot;"),
            '\'' => dst.push_str("&#x27;"),
            _ => dst.push(c),
        }
    }
}

fn safe_url(u: &str) -> &str {
    if u.is_empty() {
        return "#blocked-url";
    }
    for &b in u.as_bytes() {
        if b <= 31 || b == 127 || b == b'\\' {
            return "#blocked-url";
        }
    }
    if u.starts_with("//") {
        return "#blocked-url";
    }
    let bytes = u.as_bytes();
    let has_ci_prefix = |p: &[u8]| -> bool {
        bytes.len() >= p.len()
            && bytes[..p.len()]
                .iter()
                .zip(p.iter())
                .all(|(a, b)| a.to_ascii_lowercase() == *b)
    };
    if has_ci_prefix(b"http://")
        || has_ci_prefix(b"https://")
        || has_ci_prefix(b"mailto:")
        || u.starts_with('/')
        || u.starts_with("./")
        || u.starts_with("../")
        || u.starts_with('#')
        || u.starts_with('?')
    {
        return u;
    }
    "#blocked-url"
}

fn find_subslice(haystack: &[u8], needle: &[u8]) -> Option<usize> {
    if needle.is_empty() || haystack.len() < needle.len() {
        return None;
    }
    haystack.windows(needle.len()).position(|w| w == needle)
}

struct Conn {
    fd: i32,
    rbuf: [u8; 8192],
    rlen: usize,
}

fn handle_alnr_data(c: &mut Conn) {
    let mut resp = [0u8; 38];
    resp[0..4].copy_from_slice(b"ALNR");
    resp[4] = 1;
    resp[5] = 2;
    resp[6..8].copy_from_slice(&1u16.to_le_bytes());
    resp[12..16].copy_from_slice(&22u32.to_le_bytes());
    resp[16..20].copy_from_slice(&1u32.to_le_bytes());
    resp[20..24].copy_from_slice(&65536u32.to_le_bytes());
    resp[24..26].copy_from_slice(&0u16.to_le_bytes());
    resp[26..30].copy_from_slice(&8u32.to_le_bytes());

    let mut off = 0usize;
    while c.rlen - off >= 16 {
        let plen = u32::from_le_bytes([
            c.rbuf[off + 12],
            c.rbuf[off + 13],
            c.rbuf[off + 14],
            c.rbuf[off + 15],
        ]) as usize;
        if plen < 42 || plen > c.rbuf.len() - 16 {
            c.rlen = 0;
            return;
        }
        if c.rlen - off < 16 + plen {
            break;
        }
        let x = i64::from_le_bytes([
            c.rbuf[off + 50],
            c.rbuf[off + 51],
            c.rbuf[off + 52],
            c.rbuf[off + 53],
            c.rbuf[off + 54],
            c.rbuf[off + 55],
            c.rbuf[off + 56],
            c.rbuf[off + 57],
        ]);
        let y = x.wrapping_mul(3).wrapping_add(7);
        resp[8..12].copy_from_slice(&c.rbuf[off + 8..off + 12]);
        resp[30..38].copy_from_slice(&y.to_le_bytes());
        write_all_nb(c.fd, &resp);
        off += 16 + plen;
    }
    if off > 0 {
        c.rbuf.copy_within(off..c.rlen, 0);
        c.rlen -= off;
    }
}

fn handle_http_data(
    c: &mut Conn,
    kv: &HashMap<i64, String>,
    out_buf: &mut Vec<u8>,
    body_buf: &mut String,
    tmp_name: &mut String,
    tmp_url: &mut String,
) {
    loop {
        let hend = match find_subslice(&c.rbuf[..c.rlen], b"\r\n\r\n") {
            Some(pos) => pos,
            None => break,
        };
        let req_len = hend + 4;
        let line = &c.rbuf[..hend];
        let sp1 = match line.iter().position(|&b| b == b' ') {
            Some(p) => p,
            None => break,
        };
        let sp2 = match line[sp1 + 1..].iter().position(|&b| b == b' ') {
            Some(p) => sp1 + 1 + p,
            None => break,
        };
        let target = &line[sp1 + 1..sp2];
        let (path_bytes, query_bytes) = match target.iter().position(|&b| b == b'?') {
            Some(q) => (&target[..q], Some(&target[q + 1..])),
            None => (target, None),
        };
        let path = std::str::from_utf8(path_bytes).unwrap_or("/");
        body_buf.clear();
        out_buf.clear();

        if let Some(rest) = path.strip_prefix("/users/") {
            if let Some(pidx) = rest.find("/posts/") {
                let id_str = &rest[..pidx];
                let slug = &rest[pidx + 7..];
                let fmt = match query_bytes.and_then(|q| std::str::from_utf8(q).ok()) {
                    Some(q) if q.starts_with("fmt=") && q.len() > 4 => &q[4..],
                    _ => "full",
                };
                let _ = write!(
                    body_buf,
                    "{{\"id\":{},\"slug\":\"{}\",\"fmt\":\"{}\",\"ok\":true}}",
                    id_str, slug, fmt
                );
                let _ = write!(
                    out_buf,
                    "HTTP/1.1 200 OK\r\ncontent-type: application/json; charset=utf-8\r\n\
                     x-content-type-options: nosniff\r\nx-frame-options: DENY\r\n\
                     content-length: {}\r\nconnection: keep-alive\r\n\r\n",
                    body_buf.len()
                );
                out_buf.extend_from_slice(body_buf.as_bytes());
                write_all_nb(c.fd, out_buf);
            }
        } else if let Some(pg_str) = path.strip_prefix("/table/") {
            let pg: i64 = pg_str.parse().unwrap_or(0);
            let _ = write!(
                body_buf,
                "<!doctype html><html><head><title>Page {}</title></head><body><table><tbody>",
                pg
            );
            for i in 0..100i64 {
                let uid = pg * 100 + i;
                tmp_name.clear();
                let _ = write!(tmp_name, "User <{}> & \"quote\" 'x'", uid);
                tmp_url.clear();
                if (i & 7) == 0 {
                    tmp_url.push_str("java\tscript:alert(1)");
                } else {
                    let _ = write!(tmp_url, "https://example.com/u/{}", uid);
                }
                let su = safe_url(tmp_url);
                let _ = write!(body_buf, "<tr><td>{}</td><td>", uid);
                esc_html(body_buf, tmp_name);
                body_buf.push_str("</td><td><a href=\"");
                esc_html(body_buf, su);
                body_buf.push_str("\">profile</a></td></tr>");
            }
            body_buf.push_str("</tbody></table></body></html>");
            let _ = write!(
                out_buf,
                "HTTP/1.1 200 OK\r\ncontent-type: text/html; charset=utf-8\r\n\
                 x-content-type-options: nosniff\r\ncontent-length: {}\r\n\
                 connection: keep-alive\r\n\r\n",
                body_buf.len()
            );
            out_buf.extend_from_slice(body_buf.as_bytes());
            write_all_nb(c.fd, out_buf);
        } else if let Some(id_str) = path.strip_prefix("/kv/") {
            let id: i64 = id_str.parse().unwrap_or(0);
            let v = kv.get(&id).map(|s| s.as_str()).unwrap_or("missing");
            let _ = write!(body_buf, "{{\"k\":{},\"v\":\"{}\"}}", id, v);
            let _ = write!(
                out_buf,
                "HTTP/1.1 200 OK\r\ncontent-type: application/json; charset=utf-8\r\n\
                 content-length: {}\r\nconnection: keep-alive\r\n\r\n",
                body_buf.len()
            );
            out_buf.extend_from_slice(body_buf.as_bytes());
            write_all_nb(c.fd, out_buf);
        } else {
            let resp = b"HTTP/1.1 404 Not Found\r\ncontent-length: 9\r\nconnection: keep-alive\r\n\r\nNot Found";
            write_all_nb(c.fd, resp);
        }

        c.rbuf.copy_within(req_len..c.rlen, 0);
        c.rlen -= req_len;
    }
}

fn make_listener(port: u16) -> (i32, u16) {
    unsafe {
        let fd = socket(AF_INET, SOCK_STREAM, 0);
        if fd < 0 {
            panic!("socket failed");
        }
        let one: i32 = 1;
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one as *const i32 as *const u8, 4);
        setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &one as *const i32 as *const u8, 4);
        let mut sa = SockAddrIn {
            sin_family: AF_INET as u16,
            sin_port: port.to_be(),
            sin_addr: 0x7f00_0001u32.to_be(),
            sin_zero: [0; 8],
        };
        if bind(fd, &sa, mem::size_of::<SockAddrIn>() as u32) != 0 || listen(fd, 1024) != 0 {
            panic!("bind/listen failed");
        }
        let mut sl = mem::size_of::<SockAddrIn>() as u32;
        getsockname(fd, &mut sa, &mut sl);
        let bound = u16::from_be(sa.sin_port);
        set_nonblock(fd);
        (fd, bound)
    }
}

fn worker_loop(lfd: i32, mode_alnr: bool, kv: Arc<HashMap<i64, String>>) {
    unsafe {
        let ep = epoll_create1(0);
        let mut ev = EpollEvent { events: EPOLLIN, data: 0 };
        epoll_ctl(ep, EPOLL_CTL_ADD, lfd, &mut ev);
        let mut evs = [EpollEvent { events: 0, data: 0 }; 128];
        let mut conns: HashMap<i32, Box<Conn>> = HashMap::new();
        let mut out_buf = Vec::<u8>::with_capacity(65536);
        let mut body_buf = String::with_capacity(32768);
        let mut tmp_name = String::with_capacity(128);
        let mut tmp_url = String::with_capacity(128);

        loop {
            let n = epoll_wait(ep, evs.as_mut_ptr(), 128, -1);
            if n < 0 {
                if last_errno() == EINTR {
                    continue;
                }
                break;
            }
            for i in 0..(n as usize) {
                let tag = evs[i].data;
                if tag == 0 {
                    loop {
                        let cfd = accept(lfd, ptr::null_mut(), ptr::null_mut());
                        if cfd < 0 {
                            break;
                        }
                        let one: i32 = 1;
                        setsockopt(cfd, IPPROTO_TCP, TCP_NODELAY, &one as *const i32 as *const u8, 4);
                        set_nonblock(cfd);
                        conns.insert(cfd, Box::new(Conn { fd: cfd, rbuf: [0u8; 8192], rlen: 0 }));
                        let mut cev = EpollEvent { events: EPOLLIN, data: cfd as u64 };
                        epoll_ctl(ep, EPOLL_CTL_ADD, cfd, &mut cev);
                    }
                } else {
                    let cfd = tag as i32;
                    let mut should_close = false;
                    if let Some(c) = conns.get_mut(&cfd) {
                        let r = recv(
                            c.fd,
                            c.rbuf.as_mut_ptr().add(c.rlen),
                            c.rbuf.len() - c.rlen,
                            0,
                        );
                        if r <= 0 {
                            let err = last_errno();
                            if r < 0 && (err == EAGAIN || err == EINTR) {
                                continue;
                            }
                            should_close = true;
                        } else {
                            c.rlen += r as usize;
                            if mode_alnr {
                                handle_alnr_data(c);
                            } else {
                                handle_http_data(c, &kv, &mut out_buf, &mut body_buf, &mut tmp_name, &mut tmp_url);
                            }
                        }
                    }
                    if should_close {
                        epoll_ctl(ep, EPOLL_CTL_DEL, cfd, ptr::null_mut());
                        close(cfd);
                        conns.remove(&cfd);
                    }
                }
            }
        }
    }
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let mode_alnr = args.get(1).map(|s| s == "alnr").unwrap_or(false);
    let req_port: u16 = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(0);

    let mut kv_map = HashMap::with_capacity(10000);
    for i in 0..10000i64 {
        kv_map.insert(i, format!("val-{}-tier{}", i, i & 7));
    }
    let kv = Arc::new(kv_map);

    let mut lfds = [0i32; 4];
    let mut bound = req_port;
    for i in 0..4 {
        let (fd, p) = make_listener(if i == 0 { req_port } else { bound });
        lfds[i] = fd;
        bound = p;
    }

    if mode_alnr {
        println!("READY {} 1 1", bound);
    } else {
        println!("READY {}", bound);
    }
    let _ = io::stdout().flush();

    let mut handles = Vec::with_capacity(3);
    for i in 1..4 {
        let fd = lfds[i];
        let kv_c = Arc::clone(&kv);
        handles.push(thread::spawn(move || worker_loop(fd, mode_alnr, kv_c)));
    }
    worker_loop(lfds[0], mode_alnr, kv);
    for h in handles {
        let _ = h.join();
    }
}
