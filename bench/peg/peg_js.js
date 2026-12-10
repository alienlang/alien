// bench/peg/peg_js.js -- Node.js V8 baseline implementing the exact PBC1 Packrat PEG + Warth LR VM.
// Usage: /usr/bin/node bench/peg/peg_js.js <workload:json|arith> <fx-dir> <reps> [verify-out-path]
'use strict';

const fs = require('fs');
const REPLAY_BASE = -1000000001;

function loadGrammar(path) {
  const buf = fs.readFileSync(path);
  if (buf.toString('ascii', 0, 4) !== 'PBC1') throw new Error('bad header');
  let off = 4;
  const u32 = () => { const v = buf.readUInt32LE(off); off += 4; return v; };
  const i32 = () => { const v = buf.readInt32LE(off); off += 4; return v; };
  const str = () => { const n = u32(); const s = buf.toString('utf8', off, off + n); off += n; return s; };
  const bbuf = () => { const n = u32(); const v = buf.subarray(off, off + n); off += n; return v; };
  const codeLen = u32(), setsLen = u32(), nlits = u32(), nrules = u32(), ncaps = u32(), startRule = u32();
  const code = new Int32Array(codeLen);
  for (let i = 0; i < codeLen; i++) code[i] = i32();
  const sets = new Uint32Array(setsLen);
  for (let i = 0; i < setsLen; i++) sets[i] = u32();
  const ruleLR = new Int32Array(nrules);
  for (let i = 0; i < nrules; i++) ruleLR[i] = i32();
  const lits = [];
  for (let i = 0; i < nlits; i++) lits.push(bbuf());
  const ruleNames = [];
  for (let i = 0; i < nrules; i++) ruleNames.push(str());
  const capNames = [];
  for (let i = 0; i < ncaps; i++) capNames.push(str());
  return { code, sets, lits, ruleLR, ruleNames, capNames, startRule };
}

function growI32(arr, need) {
  let nc = arr.length * 2;
  while (nc < need) nc *= 2;
  const out = new Int32Array(nc);
  out.set(arr);
  return out;
}

function memoBucket(rule, pos, ep, mask) {
  const h = (Math.imul(pos & 67108863, 1315423) ^ Math.imul(rule & 65535, 65599) ^ Math.imul(ep & 1048575, 265443)) >>> 0;
  return (((h ^ (h >>> 11)) & mask) * 12) | 0;
}

function memoProbe2(memo, b, pos, rule, ep) {
  if (memo[b] === pos && memo[b + 1] === rule && memo[b + 2] === ep) return b;
  if (memo[b + 6] === pos && memo[b + 7] === rule && memo[b + 8] === ep) return b + 6;
  return -1;
}

function memoStore2(memo, mask, pos, rule, ep, epos, cs, cc) {
  const b = memoBucket(rule, pos, ep, mask);
  const p0 = memo[b], p1 = memo[b + 6];
  let off;
  if (p0 === pos && memo[b + 1] === rule && memo[b + 2] === ep) off = b;
  else if (p1 === pos && memo[b + 7] === rule && memo[b + 8] === ep) off = b + 6;
  else if (p0 < 0) off = b;
  else if (p1 < 0 || p1 < p0) off = b + 6;
  else off = b;
  memo[off] = pos; memo[off + 1] = rule; memo[off + 2] = ep;
  memo[off + 3] = epos; memo[off + 4] = cs; memo[off + 5] = cc;
}

function runVM(g, inp) {
  const n = inp.length;
  let nb = 4;
  const want = Math.min(32768, Math.max(16, n >> 2));
  while (nb < want) nb <<= 1;
  const mask = nb - 1;
  const memo = new Int32Array(nb * 12);
  memo.fill(-1);
  let stk = new Int32Array(6144), cap = new Int32Array(65536), mcap = new Int32Array(65536), lr = new Int32Array(256);
  const { code, sets, lits, ruleLR } = g;
  let pc = 0, pos = 0, sp = 0, clen = 0, mlen = 0, lrSp = 0, lrEp = 0;

  vm: for (;;) {
    let failed = false;
    switch (code[pc]) {
      case 0: break vm;
      case 1:
        if (pos < n && inp[pos] === code[pc + 1]) { pos++; pc += 3; } else failed = true;
        break;
      case 2: {
        const lit = lits[code[pc + 1]], ll = lit.length;
        if (n - pos >= ll) {
          let ok = true;
          for (let i = 0; i < ll; i++) if (inp[pos + i] !== lit[i]) { ok = false; break; }
          if (ok) { pos += ll; pc += 3; break; }
        }
        failed = true;
        break;
      }
      case 3: {
        const base = code[pc + 1] << 3;
        if (pos < n) {
          const b = inp[pos];
          if ((sets[base + (b >> 5)] & (1 << (b & 31))) !== 0) { pos++; pc += 3; break; }
        }
        failed = true;
        break;
      }
      case 4:
        if (pos < n) { pos++; pc += 3; } else failed = true;
        break;
      case 5: {
        const base = code[pc + 1] << 3;
        while (pos < n) {
          const b = inp[pos];
          if ((sets[base + (b >> 5)] & (1 << (b & 31))) === 0) break;
          pos++;
        }
        pc += 3;
        break;
      }
      case 6: {
        const base = code[pc + 1] << 3, p0 = pos;
        while (pos < n) {
          const b = inp[pos];
          if ((sets[base + (b >> 5)] & (1 << (b & 31))) === 0) break;
          pos++;
        }
        if (pos > p0) pc += 3; else failed = true;
        break;
      }
      case 7:
        if (pos < n && inp[pos] === code[pc + 1]) { pos++; pc += 3; } else pc = code[pc + 2];
        break;
      case 8: {
        const base = code[pc + 1] << 3;
        if (pos < n && (sets[base + (inp[pos] >> 5)] & (1 << (inp[pos] & 31))) !== 0) { pos++; pc += 3; }
        else pc = code[pc + 2];
        break;
      }
      case 9:
        if (pos < n && inp[pos] === code[pc + 1]) pc += 3; else pc = code[pc + 2];
        break;
      case 10: {
        const base = code[pc + 1] << 3;
        if (pos < n && (sets[base + (inp[pos] >> 5)] & (1 << (inp[pos] & 31))) !== 0) pc += 3;
        else pc = code[pc + 2];
        break;
      }
      case 11: pc = code[pc + 1]; break;
      case 12:
        if (sp + 6 > stk.length) stk = growI32(stk, sp + 6);
        stk[sp] = code[pc + 2]; stk[sp + 1] = code[pc + 1]; stk[sp + 2] = pos; stk[sp + 3] = clen; stk[sp + 4] = 0; stk[sp + 5] = 0;
        sp += 6; pc += 3; break;
      case 13: sp -= 6; pc = code[pc + 1]; break;
      case 14:
        if (pos <= stk[sp - 4]) { sp -= 6; pc += 3; }
        else { stk[sp - 4] = pos; stk[sp - 3] = clen; pc = code[pc + 1]; }
        break;
      case 15: sp -= 6; pos = stk[sp + 2]; clen = stk[sp + 3]; pc = code[pc + 1]; break;
      case 16: sp -= 6; pos = stk[sp + 2]; clen = stk[sp + 3]; failed = true; break;
      case 17: failed = true; break;
      case 18: if (sp >= 6 && stk[sp - 6] === 0) stk[sp - 5] = -1; pc += 3; break;
      case 19:
        if (sp + 6 > stk.length) stk = growI32(stk, sp + 6);
        stk[sp] = 4; stk[sp + 1] = pc + 3; stk[sp + 2] = code[pc + 1]; stk[sp + 3] = pos; stk[sp + 4] = clen; stk[sp + 5] = 0;
        sp += 6; pc = code[pc + 2]; break;
      case 20: {
        const rid = code[pc + 1], tpc = code[pc + 2];
        if (ruleLR[rid] === 0) {
          const hit = memoProbe2(memo, memoBucket(rid, pos, 0, mask), pos, rid, 0);
          if (hit >= 0) {
            const ep = memo[hit + 3];
            if (ep < 0) failed = true;
            else {
              const cc = memo[hit + 5];
              if (cc > 0) {
                if (clen + 2 > cap.length) cap = growI32(cap, clen + 2);
                cap[clen] = memo[hit + 4]; cap[clen + 1] = REPLAY_BASE - cc; clen += 2;
              }
              pos = ep; pc += 3;
            }
          } else {
            if (sp + 6 > stk.length) stk = growI32(stk, sp + 6);
            stk[sp] = 5; stk[sp + 1] = pc + 3; stk[sp + 2] = rid; stk[sp + 3] = pos; stk[sp + 4] = clen; stk[sp + 5] = 0;
            sp += 6; pc = tpc;
          }
          break;
        }
        const scc = ruleLR[rid];
        let found = -1, pep = 0;
        for (let idx = lrSp - 8; idx >= 0; idx -= 8) {
          if (lr[idx + 1] < pos) break;
          if (lr[idx + 1] === pos && lr[idx] === rid) { found = idx; break; }
          if (pep === 0 && lr[idx + 1] === pos && ruleLR[lr[idx]] === scc) pep = lr[idx + 6];
        }
        if (found >= 0) {
          lr[found + 2] = 1;
          const send = lr[found + 3];
          if (send < 0) failed = true;
          else {
            const sc = lr[found + 5];
            if (sc > 0) {
              if (clen + 2 > cap.length) cap = growI32(cap, clen + 2);
              cap[clen] = lr[found + 4]; cap[clen + 1] = REPLAY_BASE - sc; clen += 2;
            }
            pos = send; pc += 3;
          }
        } else {
          const hit = memoProbe2(memo, memoBucket(rid, pos, pep, mask), pos, rid, pep);
          if (hit >= 0) {
            const ep = memo[hit + 3];
            if (ep < 0) failed = true;
            else {
              const cc = memo[hit + 5];
              if (cc > 0) {
                if (clen + 2 > cap.length) cap = growI32(cap, clen + 2);
                cap[clen] = memo[hit + 4]; cap[clen + 1] = REPLAY_BASE - cc; clen += 2;
              }
              pos = ep; pc += 3;
            }
          } else {
            const cep = ++lrEp;
            if (lrSp + 8 > lr.length) lr = growI32(lr, lrSp + 8);
            lr[lrSp] = rid; lr[lrSp + 1] = pos; lr[lrSp + 2] = 0;
            lr[lrSp + 3] = -1; lr[lrSp + 4] = 0; lr[lrSp + 5] = 0; lr[lrSp + 6] = cep; lr[lrSp + 7] = tpc;
            if (sp + 6 > stk.length) stk = growI32(stk, sp + 6);
            stk[sp] = 6; stk[sp + 1] = pc + 3; stk[sp + 2] = rid; stk[sp + 3] = pos; stk[sp + 4] = clen; stk[sp + 5] = lrSp;
            sp += 6; lrSp += 8; pc = tpc;
          }
        }
        break;
      }
      case 21: {
        if (sp < 6) break vm;
        sp -= 6;
        const tag = stk[sp], rpc = stk[sp + 1];
        if (tag === 4) { pc = rpc; break; }
        if (tag === 5) {
          const rid = stk[sp + 2], spos = stk[sp + 3], scap = stk[sp + 4], lanes = clen - scap;
          if (lanes === 0) memoStore2(memo, mask, spos, rid, 0, pos, 0, 0);
          else if (lanes === 2 && cap[scap + 1] <= REPLAY_BASE) memoStore2(memo, mask, spos, rid, 0, pos, cap[scap], REPLAY_BASE - cap[scap + 1]);
          else {
            if (mlen + lanes > mcap.length) mcap = growI32(mcap, mlen + lanes);
            mcap.set(cap.subarray(scap, clen), mlen);
            const cs = mlen, cc = lanes >> 1;
            mlen += lanes;
            memoStore2(memo, mask, spos, rid, 0, pos, cs, cc);
            cap[scap] = cs; cap[scap + 1] = REPLAY_BASE - cc; clen = scap + 2;
          }
          pc = rpc; break;
        }
        const rid = stk[sp + 2], spos = stk[sp + 3], scap = stk[sp + 4], lidx = stk[sp + 5], scc = ruleLR[rid];
        if (lr[lidx + 2] !== 0) {
          if (pos > lr[lidx + 3]) {
            const lanes = clen - scap;
            let cs = 0, cc = lanes >> 1;
            if (lanes === 2 && cap[scap + 1] <= REPLAY_BASE) {
              cs = cap[scap]; cc = REPLAY_BASE - cap[scap + 1];
            } else if (lanes > 0) {
              if (mlen + lanes > mcap.length) mcap = growI32(mcap, mlen + lanes);
              mcap.set(cap.subarray(scap, clen), mlen);
              cs = mlen; mlen += lanes;
            }
            lr[lidx + 3] = pos; lr[lidx + 4] = cs; lr[lidx + 5] = cc; lr[lidx + 6] = ++lrEp;
            sp += 6; pos = spos; clen = scap; pc = lr[lidx + 7]; break;
          }
          let sep = 0;
          for (let k = lidx - 8; k >= 0; k -= 8) {
            if (lr[k + 1] < spos) break;
            if (lr[k + 1] === spos && ruleLR[lr[k]] === scc) { sep = lr[k + 6]; break; }
          }
          const send = lr[lidx + 3], ss = lr[lidx + 4], sc = lr[lidx + 5];
          lrSp = lidx;
          memoStore2(memo, mask, spos, rid, sep, send, ss, sc);
          clen = scap;
          if (sc > 0) {
            if (clen + 2 > cap.length) cap = growI32(cap, clen + 2);
            cap[clen] = ss; cap[clen + 1] = REPLAY_BASE - sc; clen += 2;
          }
          pos = send; pc = rpc; break;
        }
        let sep = 0;
        for (let k = lidx - 8; k >= 0; k -= 8) {
          if (lr[k + 1] < spos) break;
          if (lr[k + 1] === spos && ruleLR[lr[k]] === scc) { sep = lr[k + 6]; break; }
        }
        lrSp = lidx;
        const lanes = clen - scap;
        if (lanes === 0) memoStore2(memo, mask, spos, rid, sep, pos, 0, 0);
        else if (lanes === 2 && cap[scap + 1] <= REPLAY_BASE) memoStore2(memo, mask, spos, rid, sep, pos, cap[scap], REPLAY_BASE - cap[scap + 1]);
        else {
          if (mlen + lanes > mcap.length) mcap = growI32(mcap, mlen + lanes);
          mcap.set(cap.subarray(scap, clen), mlen);
          const cs = mlen, cc = lanes >> 1;
          mlen += lanes;
          memoStore2(memo, mask, spos, rid, sep, pos, cs, cc);
          cap[scap] = cs; cap[scap + 1] = REPLAY_BASE - cc; clen = scap + 2;
        }
        pc = rpc; break;
      }
      case 22:
        if (clen + 2 > cap.length) cap = growI32(cap, clen + 2);
        cap[clen] = pos; cap[clen + 1] = code[pc + 1]; clen += 2; pc += 3; break;
      case 23:
        if (clen + 2 > cap.length) cap = growI32(cap, clen + 2);
        cap[clen] = pos; cap[clen + 1] = -1 - code[pc + 1]; clen += 2; pc += 3; break;
    }

    if (failed) {
      for (;;) {
        if (sp < 6) throw new Error('parse failed');
        sp -= 6;
        const tag = stk[sp];
        if (tag <= 3) {
          pos = stk[sp + 2]; clen = stk[sp + 3];
          if (stk[sp + 1] >= 0) { pc = stk[sp + 1]; break; }
        } else if (tag === 4) {
          clen = stk[sp + 4];
        } else if (tag === 5) {
          memoStore2(memo, mask, stk[sp + 3], stk[sp + 2], 0, -1, 0, 0);
          clen = stk[sp + 4];
        } else {
          const rpc = stk[sp + 1], rid = stk[sp + 2], spos = stk[sp + 3], scap = stk[sp + 4], lidx = stk[sp + 5];
          const scc = ruleLR[rid];
          let sep = 0;
          for (let k = lidx - 8; k >= 0; k -= 8) {
            if (lr[k + 1] < spos) break;
            if (lr[k + 1] === spos && ruleLR[lr[k]] === scc) { sep = lr[k + 6]; break; }
          }
          const send = lr[lidx + 3];
          if (lr[lidx + 2] !== 0 && send >= 0) {
            const ss = lr[lidx + 4], sc = lr[lidx + 5];
            lrSp = lidx;
            memoStore2(memo, mask, spos, rid, sep, send, ss, sc);
            clen = scap;
            if (sc > 0) {
              if (clen + 2 > cap.length) cap = growI32(cap, clen + 2);
              cap[clen] = ss; cap[clen + 1] = REPLAY_BASE - sc; clen += 2;
            }
            pos = send; pc = rpc; break;
          }
          lrSp = lidx;
          memoStore2(memo, mask, spos, rid, sep, -1, 0, 0);
          clen = scap;
        }
      }
    }
  }
  if (pos !== n) throw new Error('incomplete parse');

  const wstk = [], frames = [], roots = [];
  let wbuf = 0, widx = 0, wend = clen, ncnt = 0;
  for (;;) {
    if (widx >= wend) {
      if (wstk.length === 0) break;
      wend = wstk.pop(); widx = wstk.pop(); wbuf = wstk.pop();
      continue;
    }
    const src = wbuf === 0 ? cap : mcap;
    const a = src[widx], b = src[widx + 1];
    widx += 2;
    if (b <= REPLAY_BASE) {
      const rlanes = (REPLAY_BASE - b) << 1;
      if (widx < wend) { wstk.push(wbuf, widx, wend); }
      wbuf = 1; widx = a; wend = a + rlanes;
    } else if (b >= 0) {
      frames.push({ rid: b, start: a, kids: [] });
      ncnt++;
    } else if (frames.length > 0) {
      const fr = frames.pop();
      const txt = fr.kids.length === 0 ? inp.toString('utf8', fr.start, a) : '';
      const nd = { rule: g.capNames[fr.rid], start: fr.start, end: a, text: txt, kids: fr.kids };
      if (frames.length > 0) frames[frames.length - 1].kids.push(nd);
      else roots.push(nd);
    }
  }
  const sname = g.ruleNames[g.startRule];
  let root;
  if (roots.length === 1 && roots[0].rule === sname && roots[0].start === 0 && roots[0].end === n) {
    root = roots[0];
  } else {
    ncnt++;
    root = { rule: sname, start: 0, end: n, text: roots.length === 0 ? inp.toString('utf8') : '', kids: roots };
  }
  return { root, ncnt };
}

function writeCanon(path, root) {
  const parts = [];
  const wl = [root];
  while (wl.length > 0) {
    const nd = wl.pop();
    parts.push(`${nd.rule}:${nd.start}:${nd.end}:${nd.kids.length}:${nd.text}\n`);
    for (let i = nd.kids.length - 1; i >= 0; i--) wl.push(nd.kids[i]);
  }
  fs.writeFileSync(path, parts.join(''));
}

const wl = process.argv[2], dir = process.argv[3];
const reps = Math.max(1, parseInt(process.argv[4] || '1', 10));
const vout = process.argv[5] || '';
const isJson = wl === 'json';
const g = loadGrammar(`${dir}/${isJson ? 'json.pegbc' : 'arith.pegbc'}`);
const inp = fs.readFileSync(`${dir}/${isJson ? 'json_2m.json' : 'arith_500k.txt'}`);

let bestNs = BigInt('9223372036854775807');
let last = null;
for (let r = 0; r < reps; r++) {
  const t0 = process.hrtime.bigint();
  last = runVM(g, inp);
  const dt = process.hrtime.bigint() - t0;
  if (dt < bestNs) bestNs = dt;
}
if (vout) writeCanon(vout, last.root);
console.log(`RESULT arm=node wl=${wl} bytes=${inp.length} nodes=${last.ncnt} kernel_ns=${bestNs.toString()}`);
