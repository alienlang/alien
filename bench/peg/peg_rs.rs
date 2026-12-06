// bench/peg/peg_rs.rs -- Rust -O baseline implementing the exact PBC1 Packrat PEG + Warth LR VM.
// Usage: peg_rs <workload:json|arith> <fx-dir> <reps> [verify-out-path]

use std::env;
use std::fs::{self, File};
use std::io::{BufWriter, Write};
use std::time::Instant;

const REPLAY_BASE: i32 = -1_000_000_001;

struct Grammar {
    code: Vec<i32>,
    sets: Vec<u32>,
    lits: Vec<Vec<u8>>,
    rule_lr: Vec<i32>,
    rule_names: Vec<String>,
    cap_names: Vec<String>,
    start_rule: usize,
}

struct AstNode {
    rule: String,
    start: usize,
    end: usize,
    text: Vec<u8>,
    kids: Vec<AstNode>,
}

fn rd_u32(buf: &[u8], off: &mut usize) -> u32 {
    let b = &buf[*off..*off + 4];
    *off += 4;
    u32::from_le_bytes([b[0], b[1], b[2], b[3]])
}

fn rd_bytes(buf: &[u8], off: &mut usize) -> Vec<u8> {
    let n = rd_u32(buf, off) as usize;
    let v = buf[*off..*off + n].to_vec();
    *off += n;
    v
}

fn load_grammar(path: &str) -> Grammar {
    let raw = fs::read(path).expect("read pegbc");
    assert!(&raw[0..4] == b"PBC1");
    let mut off = 4usize;
    let code_len = rd_u32(&raw, &mut off) as usize;
    let sets_len = rd_u32(&raw, &mut off) as usize;
    let nlits = rd_u32(&raw, &mut off) as usize;
    let nrules = rd_u32(&raw, &mut off) as usize;
    let ncaps = rd_u32(&raw, &mut off) as usize;
    let start_rule = rd_u32(&raw, &mut off) as usize;
    let mut code = Vec::with_capacity(code_len);
    for _ in 0..code_len { code.push(rd_u32(&raw, &mut off) as i32); }
    let mut sets = Vec::with_capacity(sets_len);
    for _ in 0..sets_len { sets.push(rd_u32(&raw, &mut off)); }
    let mut rule_lr = Vec::with_capacity(nrules);
    for _ in 0..nrules { rule_lr.push(rd_u32(&raw, &mut off) as i32); }
    let mut lits = Vec::with_capacity(nlits);
    for _ in 0..nlits { lits.push(rd_bytes(&raw, &mut off)); }
    let mut rule_names = Vec::with_capacity(nrules);
    for _ in 0..nrules { rule_names.push(String::from_utf8(rd_bytes(&raw, &mut off)).unwrap()); }
    let mut cap_names = Vec::with_capacity(ncaps);
    for _ in 0..ncaps { cap_names.push(String::from_utf8(rd_bytes(&raw, &mut off)).unwrap()); }
    Grammar { code, sets, lits, rule_lr, rule_names, cap_names, start_rule }
}

#[inline(always)]
fn memo_bucket(rule: i32, pos: i32, ep: i32, mask: usize) -> usize {
    let h = ((pos as u64 & 67108863).wrapping_mul(1315423))
        ^ ((rule as u64 & 65535).wrapping_mul(65599))
        ^ ((ep as u64 & 1048575).wrapping_mul(265443));
    (((h ^ (h >> 11)) as usize) & mask) * 12
}

#[inline(always)]
fn memo_probe2(memo: &[i32], b: usize, pos: i32, rule: i32, ep: i32) -> isize {
    if memo[b] == pos && memo[b + 1] == rule && memo[b + 2] == ep { return b as isize; }
    if memo[b + 6] == pos && memo[b + 7] == rule && memo[b + 8] == ep { return (b + 6) as isize; }
    -1
}

#[inline(always)]
fn memo_store2(memo: &mut [i32], mask: usize, pos: i32, rule: i32, ep: i32, epos: i32, cs: i32, cc: i32) {
    let b = memo_bucket(rule, pos, ep, mask);
    let p0 = memo[b];
    let p1 = memo[b + 6];
    let off = if p0 == pos && memo[b + 1] == rule && memo[b + 2] == ep { b }
        else if p1 == pos && memo[b + 7] == rule && memo[b + 8] == ep { b + 6 }
        else if p0 < 0 { b }
        else if p1 < 0 || p1 < p0 { b + 6 }
        else { b };
    memo[off] = pos; memo[off + 1] = rule; memo[off + 2] = ep;
    memo[off + 3] = epos; memo[off + 4] = cs; memo[off + 5] = cc;
}

fn run_vm(g: &Grammar, inp: &[u8]) -> (AstNode, usize) {
    let n = inp.len();
    let mut nb = 4usize;
    let want = (n >> 2).clamp(16, 32768);
    while nb < want { nb <<= 1; }
    let mask = nb - 1;
    let mut memo = vec![-1i32; nb * 12];
    let mut stk: Vec<i32> = Vec::with_capacity(6144);
    let mut cap: Vec<i32> = Vec::with_capacity(65536);
    let mut mcap: Vec<i32> = Vec::with_capacity(65536);
    let mut lr: Vec<i32> = Vec::with_capacity(256);

    let code = &g.code;
    let sets = &g.sets;
    let rlr = &g.rule_lr;
    let mut pc = 0usize;
    let mut pos = 0usize;
    let mut lr_ep = 0i32;

    'vm: loop {
        let mut failed = false;
        match code[pc] {
            0 => break 'vm,
            1 => {
                if pos < n && inp[pos] == code[pc + 1] as u8 { pos += 1; pc += 3; } else { failed = true; }
            }
            2 => {
                let lit = &g.lits[code[pc + 1] as usize];
                if n - pos >= lit.len() && &inp[pos..pos + lit.len()] == lit.as_slice() {
                    pos += lit.len(); pc += 3;
                } else { failed = true; }
            }
            3 => {
                let base = (code[pc + 1] as usize) << 3;
                if pos < n {
                    let b = inp[pos] as usize;
                    if (sets[base + (b >> 5)] & (1u32 << (b & 31))) != 0 { pos += 1; pc += 3; } else { failed = true; }
                } else { failed = true; }
            }
            4 => { if pos < n { pos += 1; pc += 3; } else { failed = true; } }
            5 => {
                let base = (code[pc + 1] as usize) << 3;
                while pos < n {
                    let b = inp[pos] as usize;
                    if (sets[base + (b >> 5)] & (1u32 << (b & 31))) == 0 { break; }
                    pos += 1;
                }
                pc += 3;
            }
            6 => {
                let base = (code[pc + 1] as usize) << 3;
                let p0 = pos;
                while pos < n {
                    let b = inp[pos] as usize;
                    if (sets[base + (b >> 5)] & (1u32 << (b & 31))) == 0 { break; }
                    pos += 1;
                }
                if pos > p0 { pc += 3; } else { failed = true; }
            }
            7 => {
                if pos < n && inp[pos] == code[pc + 1] as u8 { pos += 1; pc += 3; }
                else { pc = code[pc + 2] as usize; }
            }
            8 => {
                let base = (code[pc + 1] as usize) << 3;
                if pos < n && (sets[base + ((inp[pos] as usize) >> 5)] & (1u32 << (inp[pos] & 31))) != 0 {
                    pos += 1; pc += 3;
                } else { pc = code[pc + 2] as usize; }
            }
            9 => {
                if pos < n && inp[pos] == code[pc + 1] as u8 { pc += 3; }
                else { pc = code[pc + 2] as usize; }
            }
            10 => {
                let base = (code[pc + 1] as usize) << 3;
                if pos < n && (sets[base + ((inp[pos] as usize) >> 5)] & (1u32 << (inp[pos] & 31))) != 0 {
                    pc += 3;
                } else { pc = code[pc + 2] as usize; }
            }
            11 => { pc = code[pc + 1] as usize; }
            12 => {
                stk.extend_from_slice(&[code[pc + 2], code[pc + 1], pos as i32, cap.len() as i32, 0, 0]);
                pc += 3;
            }
            13 => { stk.truncate(stk.len() - 6); pc = code[pc + 1] as usize; }
            14 => {
                let sp = stk.len();
                if (pos as i32) <= stk[sp - 4] { stk.truncate(sp - 6); pc += 3; }
                else { stk[sp - 4] = pos as i32; stk[sp - 3] = cap.len() as i32; pc = code[pc + 1] as usize; }
            }
            15 => {
                let nsp = stk.len() - 6;
                pos = stk[nsp + 2] as usize; cap.truncate(stk[nsp + 3] as usize);
                stk.truncate(nsp); pc = code[pc + 1] as usize;
            }
            16 => {
                let nsp = stk.len() - 6;
                pos = stk[nsp + 2] as usize; cap.truncate(stk[nsp + 3] as usize);
                stk.truncate(nsp); failed = true;
            }
            17 => { failed = true; }
            18 => {
                let sp = stk.len();
                if sp >= 6 && stk[sp - 6] == 0 { stk[sp - 5] = -1; }
                pc += 3;
            }
            19 => {
                stk.extend_from_slice(&[4, (pc + 3) as i32, code[pc + 1], pos as i32, cap.len() as i32, 0]);
                pc = code[pc + 2] as usize;
            }
            20 => {
                let rid = code[pc + 1];
                let tpc = code[pc + 2] as usize;
                let posi = pos as i32;
                if rlr[rid as usize] == 0 {
                    let b = memo_bucket(rid, posi, 0, mask);
                    let hit = memo_probe2(&memo, b, posi, rid, 0);
                    if hit >= 0 {
                        let h = hit as usize;
                        let ep = memo[h + 3];
                        if ep < 0 { failed = true; }
                        else {
                            let cc = memo[h + 5];
                            if cc > 0 { cap.push(memo[h + 4]); cap.push(REPLAY_BASE - cc); }
                            pos = ep as usize; pc += 3;
                        }
                    } else {
                        stk.extend_from_slice(&[5, (pc + 3) as i32, rid, posi, cap.len() as i32, 0]);
                        pc = tpc;
                    }
                } else {
                    let scc = rlr[rid as usize];
                    let mut found: isize = -1;
                    let mut pep = 0i32;
                    let mut idx = lr.len() as isize - 8;
                    while idx >= 0 {
                        let u = idx as usize;
                        if lr[u + 1] < posi { break; }
                        if lr[u + 1] == posi && lr[u] == rid { found = idx; break; }
                        if pep == 0 && lr[u + 1] == posi && rlr[lr[u] as usize] == scc { pep = lr[u + 6]; }
                        idx -= 8;
                    }
                    if found >= 0 {
                        let f = found as usize;
                        lr[f + 2] = 1;
                        let send = lr[f + 3];
                        if send < 0 { failed = true; }
                        else {
                            let sc = lr[f + 5];
                            if sc > 0 { cap.push(lr[f + 4]); cap.push(REPLAY_BASE - sc); }
                            pos = send as usize; pc += 3;
                        }
                    } else {
                        let hit = memo_probe2(&memo, memo_bucket(rid, posi, pep, mask), posi, rid, pep);
                        if hit >= 0 {
                            let h = hit as usize;
                            let ep = memo[h + 3];
                            if ep < 0 { failed = true; }
                            else {
                                let cc = memo[h + 5];
                                if cc > 0 { cap.push(memo[h + 4]); cap.push(REPLAY_BASE - cc); }
                                pos = ep as usize; pc += 3;
                            }
                        } else {
                            lr_ep += 1;
                            let cep = lr_ep;
                            let lidx = lr.len() as i32;
                            lr.extend_from_slice(&[rid, posi, 0, -1, 0, 0, cep, tpc as i32]);
                            stk.extend_from_slice(&[6, (pc + 3) as i32, rid, posi, cap.len() as i32, lidx]);
                            pc = tpc;
                        }
                    }
                }
            }
            21 => {
                if stk.len() < 6 { break 'vm; }
                let nsp = stk.len() - 6;
                let tag = stk[nsp];
                let rpc = stk[nsp + 1] as usize;
                let rid = stk[nsp + 2];
                let spos = stk[nsp + 3];
                let scap = stk[nsp + 4] as usize;
                let lidx = stk[nsp + 5] as usize;
                stk.truncate(nsp);
                if tag == 4 {
                    pc = rpc;
                } else if tag == 5 {
                    let lanes = cap.len() - scap;
                    if lanes == 0 {
                        memo_store2(&mut memo, mask, spos, rid, 0, pos as i32, 0, 0);
                    } else if lanes == 2 && cap[scap + 1] <= REPLAY_BASE {
                        memo_store2(&mut memo, mask, spos, rid, 0, pos as i32, cap[scap], REPLAY_BASE - cap[scap + 1]);
                    } else {
                        let cs = mcap.len() as i32;
                        let cc = (lanes >> 1) as i32;
                        mcap.extend_from_slice(&cap[scap..]);
                        memo_store2(&mut memo, mask, spos, rid, 0, pos as i32, cs, cc);
                        cap.truncate(scap);
                        cap.push(cs); cap.push(REPLAY_BASE - cc);
                    }
                    pc = rpc;
                } else {
                    let scc = rlr[rid as usize];
                    if lr[lidx + 2] != 0 {
                        if (pos as i32) > lr[lidx + 3] {
                            let lanes = cap.len() - scap;
                            let (cs, cc) = if lanes == 2 && cap[scap + 1] <= REPLAY_BASE {
                                (cap[scap], REPLAY_BASE - cap[scap + 1])
                            } else if lanes > 0 {
                                let s = mcap.len() as i32;
                                mcap.extend_from_slice(&cap[scap..]);
                                (s, (lanes >> 1) as i32)
                            } else { (0, 0) };
                            lr_ep += 1;
                            lr[lidx + 3] = pos as i32; lr[lidx + 4] = cs; lr[lidx + 5] = cc; lr[lidx + 6] = lr_ep;
                            stk.extend_from_slice(&[6, rpc as i32, rid, spos, scap as i32, lidx as i32]);
                            pos = spos as usize; cap.truncate(scap); pc = lr[lidx + 7] as usize;
                        } else {
                            let mut sep = 0i32;
                            let mut k = lidx as isize - 8;
                            while k >= 0 {
                                let ku = k as usize;
                                if lr[ku + 1] < spos { break; }
                                if lr[ku + 1] == spos && rlr[lr[ku] as usize] == scc { sep = lr[ku + 6]; break; }
                                k -= 8;
                            }
                            let send = lr[lidx + 3]; let ss = lr[lidx + 4]; let sc = lr[lidx + 5];
                            lr.truncate(lidx);
                            memo_store2(&mut memo, mask, spos, rid, sep, send, ss, sc);
                            cap.truncate(scap);
                            if sc > 0 { cap.push(ss); cap.push(REPLAY_BASE - sc); }
                            pos = send as usize; pc = rpc;
                        }
                    } else {
                        let mut sep = 0i32;
                        let mut k = lidx as isize - 8;
                        while k >= 0 {
                            let ku = k as usize;
                            if lr[ku + 1] < spos { break; }
                            if lr[ku + 1] == spos && rlr[lr[ku] as usize] == scc { sep = lr[ku + 6]; break; }
                            k -= 8;
                        }
                        lr.truncate(lidx);
                        let lanes = cap.len() - scap;
                        if lanes == 0 { memo_store2(&mut memo, mask, spos, rid, sep, pos as i32, 0, 0); }
                        else if lanes == 2 && cap[scap + 1] <= REPLAY_BASE {
                            memo_store2(&mut memo, mask, spos, rid, sep, pos as i32, cap[scap], REPLAY_BASE - cap[scap + 1]);
                        } else {
                            let cs = mcap.len() as i32;
                            let cc = (lanes >> 1) as i32;
                            mcap.extend_from_slice(&cap[scap..]);
                            memo_store2(&mut memo, mask, spos, rid, sep, pos as i32, cs, cc);
                            cap.truncate(scap); cap.push(cs); cap.push(REPLAY_BASE - cc);
                        }
                        pc = rpc;
                    }
                }
            }
            22 => { cap.push(pos as i32); cap.push(code[pc + 1]); pc += 3; }
            23 => { cap.push(pos as i32); cap.push(-1 - code[pc + 1]); pc += 3; }
            _ => panic!("unknown op"),
        }

        if failed {
            loop {
                if stk.len() < 6 { panic!("parse failed"); }
                let nsp = stk.len() - 6;
                let tag = stk[nsp];
                let a1 = stk[nsp + 1];
                let a2 = stk[nsp + 2];
                let a3 = stk[nsp + 3];
                let a4 = stk[nsp + 4];
                let a5 = stk[nsp + 5];
                stk.truncate(nsp);
                if tag <= 3 {
                    pos = a2 as usize; cap.truncate(a3 as usize);
                    if a1 >= 0 { pc = a1 as usize; break; }
                } else if tag == 4 {
                    cap.truncate(a4 as usize);
                } else if tag == 5 {
                    memo_store2(&mut memo, mask, a3, a2, 0, -1, 0, 0);
                    cap.truncate(a4 as usize);
                } else {
                    let lidx = a5 as usize;
                    let scc = rlr[a2 as usize];
                    let mut sep = 0i32;
                    let mut k = lidx as isize - 8;
                    while k >= 0 {
                        let ku = k as usize;
                        if lr[ku + 1] < a3 { break; }
                        if lr[ku + 1] == a3 && rlr[lr[ku] as usize] == scc { sep = lr[ku + 6]; break; }
                        k -= 8;
                    }
                    let send = lr[lidx + 3];
                    if lr[lidx + 2] != 0 && send >= 0 {
                        let ss = lr[lidx + 4]; let sc = lr[lidx + 5];
                        lr.truncate(lidx);
                        memo_store2(&mut memo, mask, a3, a2, sep, send, ss, sc);
                        cap.truncate(a4 as usize);
                        if sc > 0 { cap.push(ss); cap.push(REPLAY_BASE - sc); }
                        pos = send as usize; pc = a1 as usize; break;
                    }
                    lr.truncate(lidx);
                    memo_store2(&mut memo, mask, a3, a2, sep, -1, 0, 0);
                    cap.truncate(a4 as usize);
                }
            }
        }
    }
    assert_eq!(pos, n, "incomplete parse");

    let mut wstk: Vec<(usize, usize, usize)> = Vec::with_capacity(64);
    let mut frames: Vec<(usize, usize, Vec<AstNode>)> = Vec::with_capacity(64);
    let mut roots: Vec<AstNode> = Vec::new();
    let (mut wbuf, mut widx, mut wend) = (0usize, 0usize, cap.len());
    let mut ncnt = 0usize;
    loop {
        if widx >= wend {
            if let Some((b, i, e)) = wstk.pop() { wbuf = b; widx = i; wend = e; continue; }
            break;
        }
        let src = if wbuf == 0 { &cap } else { &mcap };
        let a = src[widx];
        let b = src[widx + 1];
        widx += 2;
        if b <= REPLAY_BASE {
            let rlanes = ((REPLAY_BASE - b) as usize) << 1;
            if widx < wend { wstk.push((wbuf, widx, wend)); }
            wbuf = 1; widx = a as usize; wend = a as usize + rlanes;
        } else if b >= 0 {
            frames.push((b as usize, a as usize, Vec::new()));
            ncnt += 1;
        } else if let Some((rid, st, kids)) = frames.pop() {
            let en = a as usize;
            let text = if kids.is_empty() { inp[st..en].to_vec() } else { Vec::new() };
            let nd = AstNode { rule: g.cap_names[rid].clone(), start: st, end: en, text, kids };
            if let Some(p) = frames.last_mut() { p.2.push(nd); } else { roots.push(nd); }
        }
    }
    let sname = &g.rule_names[g.start_rule];
    let root = if roots.len() == 1 && &roots[0].rule == sname && roots[0].start == 0 && roots[0].end == n {
        roots.pop().unwrap()
    } else {
        ncnt += 1;
        let text = if roots.is_empty() { inp.to_vec() } else { Vec::new() };
        AstNode { rule: sname.clone(), start: 0, end: n, text, kids: roots }
    };
    (root, ncnt)
}

fn write_canon(path: &str, root: &AstNode) {
    let mut w = BufWriter::new(File::create(path).expect("create out"));
    let mut wl: Vec<&AstNode> = vec![root];
    while let Some(nd) = wl.pop() {
        write!(w, "{}:{}:{}:{}:", nd.rule, nd.start, nd.end, nd.kids.len()).unwrap();
        w.write_all(&nd.text).unwrap();
        w.write_all(b"\n").unwrap();
        for c in nd.kids.iter().rev() { wl.push(c); }
    }
    w.flush().unwrap();
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let wl = &args[1];
    let dir = &args[2];
    let reps: usize = args[3].parse().unwrap_or(1).max(1);
    let vout = args.get(4).map(|s| s.as_str()).unwrap_or("");
    let is_json = wl == "json";
    let g = load_grammar(&format!("{}/{}", dir, if is_json { "json.pegbc" } else { "arith.pegbc" }));
    let inp = fs::read(&format!("{}/{}", dir, if is_json { "json_2m.json" } else { "arith_500k.txt" })).expect("read inp");

    let mut best_ns = u128::MAX;
    let mut last_ast: Option<(AstNode, usize)> = None;
    for _ in 0..reps {
        let t0 = Instant::now();
        let res = run_vm(&g, &inp);
        let dt = t0.elapsed().as_nanos();
        if dt < best_ns { best_ns = dt; }
        last_ast = Some(res);
    }
    let (ast, ncnt) = last_ast.unwrap();
    if !vout.is_empty() { write_canon(vout, &ast); }
    println!("RESULT arm=rust wl={} bytes={} nodes={} kernel_ns={}", wl, inp.len(), ncnt, best_ns);
}
