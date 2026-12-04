// bench/acr/conc_bench/bench_rust.rs -- Multi-language concurrency & HTTP benchmark (Rust std)
use std::env;
use std::io::{self, BufRead, BufReader, Write};
use std::net::{TcpListener, TcpStream};
use std::sync::{mpsc, Arc, Condvar, Mutex};
use std::thread;
use std::time::{Duration, Instant};

const RESP_200_KA: &[u8] =
    b"HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 34\r\nConnection: keep-alive\r\n\r\n{\"ok\":true,\"service\":\"conc_bench\"}";
const RESP_200_CLOSE: &[u8] =
    b"HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 34\r\nConnection: close\r\n\r\n{\"ok\":true,\"service\":\"conc_bench\"}";
const RESP_404_KA: &[u8] =
    b"HTTP/1.1 404 Not Found\r\nContent-Type: text/plain\r\nContent-Length: 9\r\nConnection: keep-alive\r\n\r\nNot Found";

fn parse_pos_or(args: &[String], idx: usize, fallback: i64) -> i64 {
    if args.len() <= idx {
        return fallback;
    }
    match args[idx].parse::<i64>() {
        Ok(v) if v > 0 => v,
        _ => fallback,
    }
}

fn parse_nonneg_or(args: &[String], idx: usize, fallback: u16) -> u16 {
    if args.len() <= idx {
        return fallback;
    }
    args[idx].parse::<u16>().unwrap_or(fallback)
}

fn cmd_pingpong(args: &[String]) {
    let rounds = parse_pos_or(args, 2, 100000);
    let hops = rounds * 2;

    let (to_pong_tx, to_pong_rx) = mpsc::channel::<i64>();
    let (to_ping_tx, to_ping_rx) = mpsc::channel::<i64>();

    let handle = thread::spawn(move || {
        to_ping_tx.send(-1).expect("ready send");
        for _ in 0..rounds {
            let tok = to_pong_rx.recv().expect("pong recv");
            to_ping_tx.send(tok + 1).expect("pong send");
        }
    });

    assert_eq!(to_ping_rx.recv().expect("ready recv"), -1);
    let t0 = Instant::now();
    let mut tok: i64 = 0;
    for _ in 0..rounds {
        to_pong_tx.send(tok).expect("ping send");
        let rep = to_ping_rx.recv().expect("ping recv");
        if rep != tok + 1 {
            eprintln!("bench_rust pingpong FAIL: expected {} got {}", tok + 1, rep);
            std::process::exit(1);
        }
        tok = rep;
    }
    let dt_ns = t0.elapsed().as_nanos().max(1) as i64;
    handle.join().expect("pong join");
    assert_eq!(tok, rounds);
    println!(
        "RESULT workload=pingpong rounds={} hops={} elapsed_ns={} elapsed_ms={:.2} ns_per_hop={:.2} checksum={}",
        rounds,
        hops,
        dt_ns,
        (dt_ns as f64) / 1e6,
        (dt_ns as f64) / (hops as f64),
        tok
    );
}

fn cmd_ring(args: &[String]) {
    let n = parse_pos_or(args, 2, 1000) as usize;
    let m = parse_pos_or(args, 3, 100);
    let hops = (n as i64) * m;

    let t_start = Instant::now();
    let mut txs = Vec::with_capacity(n);
    let mut rxs = Vec::with_capacity(n);
    for _ in 0..n {
        let (tx, rx) = mpsc::channel::<i64>();
        txs.push(Some(tx));
        rxs.push(Some(rx));
    }

    let mut handles = Vec::with_capacity(n - 1);
    for i in 1..n {
        let rx = rxs[i].take().unwrap();
        let tx = txs[(i + 1) % n].take().unwrap();
        let h = thread::Builder::new()
            .stack_size(128 * 1024)
            .spawn(move || {
                let init_tok = rx.recv().expect("ring sync recv");
                tx.send(init_tok).expect("ring sync send");
                for _ in 0..m {
                    let v = rx.recv().expect("ring recv");
                    tx.send(v + 1).expect("ring send");
                }
            })
            .expect("spawn ring thread");
        handles.push(h);
    }

    let rx0 = rxs[0].take().unwrap();
    let tx1 = txs[1].take().unwrap();

    // Readiness sync pass
    tx1.send(0).expect("sync start");
    assert_eq!(rx0.recv().expect("sync done"), 0);

    let t0 = Instant::now();
    let mut tok: i64 = 0;
    for _ in 0..m {
        tx1.send(tok + 1).expect("drive send");
        tok = rx0.recv().expect("drive recv");
    }
    let dt_ns = t0.elapsed().as_nanos().max(1) as i64;
    let tot_ns = t_start.elapsed().as_nanos().max(1) as i64;

    for h in handles {
        h.join().expect("ring join");
    }
    assert_eq!(tok, hops);
    println!(
        "RESULT workload=ring n={} m={} hops={} elapsed_ns={} elapsed_ms={:.2} total_ms={:.2} ns_per_hop={:.2} checksum={}",
        n,
        m,
        hops,
        dt_ns,
        (dt_ns as f64) / 1e6,
        (tot_ns as f64) / 1e6,
        (dt_ns as f64) / (hops as f64),
        tok
    );
}

fn cmd_fanout(args: &[String]) {
    let n = parse_pos_or(args, 2, 1000);
    let expected = n * (n + 1) / 2;

    let state = Arc::new((Mutex::new((0i64, false)), Condvar::new(), Condvar::new()));
    let (res_tx, res_rx) = mpsc::channel::<i64>();
    let mut handles = Vec::with_capacity(n as usize);

    let t0 = Instant::now();
    for id in 1..=n {
        let st = Arc::clone(&state);
        let tx = res_tx.clone();
        let h = thread::Builder::new()
            .stack_size(128 * 1024)
            .spawn(move || {
                let (lock, ready_cv, go_cv) = &*st;
                let mut guard = lock.lock().unwrap();
                guard.0 += 1;
                if guard.0 == n {
                    ready_cv.notify_one();
                }
                while !guard.1 {
                    guard = go_cv.wait(guard).unwrap();
                }
                drop(guard);
                tx.send(id).expect("fanout send");
            })
            .expect("spawn fanout thread");
        handles.push(h);
    }

    {
        let (lock, ready_cv, go_cv) = &*state;
        let mut guard = lock.lock().unwrap();
        while guard.0 < n {
            guard = ready_cv.wait(guard).unwrap();
        }
        guard.1 = true;
        go_cv.notify_all();
    }

    let mut sum: i64 = 0;
    for _ in 0..n {
        sum += res_rx.recv().expect("fanout recv");
    }
    let dt_ns = t0.elapsed().as_nanos().max(1) as i64;

    for h in handles {
        h.join().expect("fanout join");
    }
    assert_eq!(sum, expected);
    println!(
        "RESULT workload=fanout n={} elapsed_ns={} elapsed_ms={:.2} checksum={}",
        n,
        dt_ns,
        (dt_ns as f64) / 1e6,
        sum
    );
}

fn cmd_churn(args: &[String]) {
    let n = parse_pos_or(args, 2, 10000);
    let batch = parse_pos_or(args, 3, 64);
    let expected = 3 * n * (n - 1) / 2 + 7 * n;

    let t0 = Instant::now();
    let mut acc: i64 = 0;
    let mut done: i64 = 0;
    while done < n {
        let k = (n - done).min(batch);
        let (tx, rx) = mpsc::channel::<i64>();
        let mut handles = Vec::with_capacity(k as usize);
        for j in 0..k {
            let id = done + j;
            let txc = tx.clone();
            let h = thread::Builder::new()
                .stack_size(128 * 1024)
                .spawn(move || {
                    txc.send(3 * id + 7).expect("churn send");
                })
                .expect("spawn churn thread");
            handles.push(h);
        }
        drop(tx);
        for _ in 0..k {
            acc += rx.recv().expect("churn recv");
        }
        for h in handles {
            h.join().expect("churn join");
        }
        done += k;
    }
    let dt_ns = t0.elapsed().as_nanos().max(1) as i64;
    assert_eq!(acc, expected);
    println!(
        "RESULT workload=churn n={} batch={} elapsed_ns={} elapsed_ms={:.2} us_per_actor={:.2} checksum={}",
        n,
        batch,
        dt_ns,
        (dt_ns as f64) / 1e6,
        (dt_ns as f64) / ((n as f64) * 1000.0),
        acc
    );
}

fn handle_http_conn(stream: TcpStream) {
    let _ = stream.set_nodelay(true);
    let _ = stream.set_read_timeout(Some(Duration::from_secs(15)));
    let _ = stream.set_write_timeout(Some(Duration::from_secs(15)));
    let mut writer = match stream.try_clone() {
        Ok(s) => s,
        Err(_) => return,
    };
    let mut reader = BufReader::with_capacity(4096, stream);
    let mut line = String::with_capacity(256);

    loop {
        line.clear();
        match reader.read_line(&mut line) {
            Ok(0) | Err(_) => break,
            Ok(_) => {}
        }
        let is_bench = line.starts_with("GET /bench HTTP/1.1");
        let mut want_close = false;
        loop {
            line.clear();
            match reader.read_line(&mut line) {
                Ok(0) | Err(_) => return,
                Ok(_) => {
                    if line == "\r\n" || line == "\n" {
                        break;
                    }
                    if line.len() >= 11 && line[..11].eq_ignore_ascii_case("connection:") {
                        if line[11..].trim().eq_ignore_ascii_case("close") {
                            want_close = true;
                        }
                    }
                }
            }
        }
        let resp = if is_bench {
            if want_close {
                RESP_200_CLOSE
            } else {
                RESP_200_KA
            }
        } else {
            RESP_404_KA
        };
        if writer.write_all(resp).is_err() {
            break;
        }
        if want_close {
            break;
        }
    }
}

fn cmd_http_server(args: &[String]) {
    let port = parse_nonneg_or(args, 2, 0);
    let listener = TcpListener::bind(("127.0.0.1", port)).expect("bind http_server");
    let bound_port = listener.local_addr().expect("local_addr").port();
    println!("READY {}", bound_port);
    let _ = io::stdout().flush();

    for stream in listener.incoming() {
        if let Ok(s) = stream {
            let _ = thread::Builder::new()
                .stack_size(128 * 1024)
                .spawn(move || handle_http_conn(s));
        }
    }
}

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() < 2 {
        eprintln!("Usage: bench_rust <pingpong|ring|fanout|churn|http_server> [args...]");
        std::process::exit(2);
    }
    match args[1].as_str() {
        "pingpong" => cmd_pingpong(&args),
        "ring" => cmd_ring(&args),
        "fanout" => cmd_fanout(&args),
        "churn" => cmd_churn(&args),
        "http_server" => cmd_http_server(&args),
        _ => {
            eprintln!("Usage: bench_rust <pingpong|ring|fanout|churn|http_server> [args...]");
            std::process::exit(2);
        }
    }
}
