'use strict';
// Node.js RFC 9535 JSONPath comparator (stdlib only, real query parser + AST evaluator).
const fs = require('fs');
const path = require('path');

function skipWs(s, i) {
  while (i < s.length && (s[i] === ' ' || s[i] === '\t' || s[i] === '\n' || s[i] === '\r')) i++;
  return i;
}

function parseQuery(src) {
  let i = 0;
  const n = src.length;
  function peek() { return i < n ? src[i] : ''; }
  function parseName() {
    const start = i;
    while (i < n && /[A-Za-z0-9_]/.test(src[i])) i++;
    if (i === start) throw new Error('expected name at ' + i);
    return src.slice(start, i);
  }
  function parseStr() {
    const q = src[i++];
    let out = '';
    while (i < n && src[i] !== q) {
      if (src[i] === '\\') { i++; out += src[i++]; }
      else out += src[i++];
    }
    if (src[i] !== q) throw new Error('unterminated string');
    i++;
    return out;
  }
  function parseNum() {
    const start = i;
    if (src[i] === '-') i++;
    while (i < n && src[i] >= '0' && src[i] <= '9') i++;
    if (i < n && src[i] === '.') {
      i++;
      while (i < n && src[i] >= '0' && src[i] <= '9') i++;
    }
    return Number(src.slice(start, i));
  }
  function parseRelOrRoot() {
    const rel = src[i] === '@';
    i++;
    const segs = parseSegs();
    return { t: 'q', rel, segs };
  }
  function parsePrimary() {
    i = skipWs(src, i);
    const c = peek();
    if (c === '@' || c === '$') return parseRelOrRoot();
    if (c === "'" || c === '"') return { t: 'lit', v: parseStr() };
    if (c === '-' || (c >= '0' && c <= '9')) return { t: 'lit', v: parseNum() };
    if (src.startsWith('true', i)) { i += 4; return { t: 'lit', v: true }; }
    if (src.startsWith('false', i)) { i += 5; return { t: 'lit', v: false }; }
    if (src.startsWith('null', i)) { i += 4; return { t: 'lit', v: null }; }
    throw new Error('unexpected primary at ' + i + ' in ' + src);
  }
  function parseBasic() {
    i = skipWs(src, i);
    if (peek() === '!') { i++; return { t: 'not', e: parseBasic() }; }
    if (peek() === '(') {
      i++;
      const e = parseOr();
      i = skipWs(src, i);
      if (src[i] !== ')') throw new Error('expected )');
      i++;
      return e;
    }
    const l = parsePrimary();
    i = skipWs(src, i);
    let op = null;
    for (const cand of ['==', '!=', '<=', '>=', '<', '>']) {
      if (src.startsWith(cand, i)) { op = cand; i += cand.length; break; }
    }
    if (!op) return { t: 'exists', q: l };
    const r = parsePrimary();
    return { t: 'cmp', op, l, r };
  }
  function parseAnd() {
    const xs = [parseBasic()];
    for (;;) {
      i = skipWs(src, i);
      if (src.startsWith('&&', i)) { i += 2; xs.push(parseBasic()); }
      else break;
    }
    return xs.length === 1 ? xs[0] : { t: 'and', xs };
  }
  function parseOr() {
    const xs = [parseAnd()];
    for (;;) {
      i = skipWs(src, i);
      if (src.startsWith('||', i)) { i += 2; xs.push(parseAnd()); }
      else break;
    }
    return xs.length === 1 ? xs[0] : { t: 'or', xs };
  }
  function parseIntOpt() {
    i = skipWs(src, i);
    if (peek() === '-' || (peek() >= '0' && peek() <= '9')) return parseNum();
    return null;
  }
  function parseBracket() {
    i++; // '['
    const sels = [];
    for (;;) {
      i = skipWs(src, i);
      const c = peek();
      if (c === "'" || c === '"') sels.push({ t: 'name', k: parseStr() });
      else if (c === '*') { i++; sels.push({ t: 'wild' }); }
      else if (c === '?') { i++; sels.push({ t: 'filter', e: parseOr() }); }
      else {
        const start = parseIntOpt();
        i = skipWs(src, i);
        if (peek() === ':') {
          i++;
          const end = parseIntOpt();
          i = skipWs(src, i);
          let step = 1;
          if (peek() === ':') { i++; const st = parseIntOpt(); if (st !== null) step = st; }
          sels.push({ t: 'slice', start, end, step });
        } else {
          sels.push({ t: 'idx', idx: start });
        }
      }
      i = skipWs(src, i);
      if (peek() === ',') { i++; continue; }
      if (peek() === ']') { i++; break; }
      throw new Error('expected , or ] at ' + i);
    }
    return sels;
  }
  function parseSegs() {
    const segs = [];
    while (i < n) {
      if (src[i] === '.' && src[i + 1] === '.') {
        i += 2;
        if (peek() === '[') segs.push({ desc: true, sels: parseBracket() });
        else if (peek() === '*') { i++; segs.push({ desc: true, sels: [{ t: 'wild' }] }); }
        else segs.push({ desc: true, sels: [{ t: 'name', k: parseName() }] });
      } else if (src[i] === '.') {
        i++;
        if (peek() === '*') { i++; segs.push({ desc: false, sels: [{ t: 'wild' }] }); }
        else segs.push({ desc: false, sels: [{ t: 'name', k: parseName() }] });
      } else if (src[i] === '[') {
        segs.push({ desc: false, sels: parseBracket() });
      } else {
        break;
      }
    }
    return segs;
  }
  if (src[i++] !== '$') throw new Error('query must start with $');
  return parseSegs();
}

const NOTHING = Symbol('nothing');

function evalSingular(q, cur, root) {
  let v = q.rel ? cur : root;
  for (let s = 0; s < q.segs.length; s++) {
    const sel = q.segs[s].sels[0];
    if (sel.t === 'name') {
      if (v === null || typeof v !== 'object' || Array.isArray(v)) return NOTHING;
      if (!Object.prototype.hasOwnProperty.call(v, sel.k)) return NOTHING;
      v = v[sel.k];
    } else if (sel.t === 'idx') {
      if (!Array.isArray(v)) return NOTHING;
      const k = sel.idx < 0 ? v.length + sel.idx : sel.idx;
      if (k < 0 || k >= v.length) return NOTHING;
      v = v[k];
    } else return NOTHING;
  }
  return v;
}

function evalOperand(op, cur, root) {
  return op.t === 'lit' ? op.v : evalSingular(op, cur, root);
}

function evalExpr(e, cur, root) {
  switch (e.t) {
    case 'and':
      for (let i = 0; i < e.xs.length; i++) if (!evalExpr(e.xs[i], cur, root)) return false;
      return true;
    case 'or':
      for (let i = 0; i < e.xs.length; i++) if (evalExpr(e.xs[i], cur, root)) return true;
      return false;
    case 'not': return !evalExpr(e.e, cur, root);
    case 'exists': return evalSingular(e.q, cur, root) !== NOTHING;
    case 'cmp': {
      const a = evalOperand(e.l, cur, root);
      const b = evalOperand(e.r, cur, root);
      if (e.op === '==') return a === b;
      if (e.op === '!=') return a !== b;
      if (a === NOTHING || b === NOTHING) return false;
      if ((typeof a === 'number' && typeof b === 'number') || (typeof a === 'string' && typeof b === 'string')) {
        if (e.op === '<') return a < b;
        if (e.op === '<=') return a <= b;
        if (e.op === '>') return a > b;
        if (e.op === '>=') return a >= b;
      }
      return false;
    }
  }
  return false;
}

function applySel(sel, v, root, out) {
  switch (sel.t) {
    case 'name':
      if (v !== null && typeof v === 'object' && !Array.isArray(v) && Object.prototype.hasOwnProperty.call(v, sel.k)) {
        out.push(v[sel.k]);
      }
      break;
    case 'wild':
      if (Array.isArray(v)) {
        for (let i = 0; i < v.length; i++) out.push(v[i]);
      } else if (v !== null && typeof v === 'object') {
        const ks = Object.keys(v).sort();
        for (let i = 0; i < ks.length; i++) out.push(v[ks[i]]);
      }
      break;
    case 'idx':
      if (Array.isArray(v)) {
        const k = sel.idx < 0 ? v.length + sel.idx : sel.idx;
        if (k >= 0 && k < v.length) out.push(v[k]);
      }
      break;
    case 'slice':
      if (Array.isArray(v) && sel.step !== 0) {
        const n = v.length;
        const step = sel.step;
        let st = sel.start === null ? (step >= 0 ? 0 : n - 1) : (sel.start < 0 ? n + sel.start : sel.start);
        let en = sel.end === null ? (step >= 0 ? n : -n - 1) : (sel.end < 0 ? n + sel.end : sel.end);
        if (step > 0) {
          if (st < 0) st = 0; if (st > n) st = n;
          if (en < 0) en = 0; if (en > n) en = n;
          for (let i = st; i < en; i += step) out.push(v[i]);
        } else {
          if (st < -1) st = -1; if (st >= n) st = n - 1;
          if (en < -1) en = -1; if (en >= n) en = n - 1;
          for (let i = st; i > en; i += step) out.push(v[i]);
        }
      }
      break;
    case 'filter':
      if (Array.isArray(v)) {
        for (let i = 0; i < v.length; i++) if (evalExpr(sel.e, v[i], root)) out.push(v[i]);
      } else if (v !== null && typeof v === 'object') {
        const ks = Object.keys(v).sort();
        for (let i = 0; i < ks.length; i++) if (evalExpr(sel.e, v[ks[i]], root)) out.push(v[ks[i]]);
      }
      break;
  }
}

function visitDesc(sels, v, root, out) {
  for (let i = 0; i < sels.length; i++) applySel(sels[i], v, root, out);
  if (Array.isArray(v)) {
    for (let i = 0; i < v.length; i++) visitDesc(sels, v[i], root, out);
  } else if (v !== null && typeof v === 'object') {
    const ks = Object.keys(v).sort();
    for (let i = 0; i < ks.length; i++) visitDesc(sels, v[ks[i]], root, out);
  }
}

function evalQuery(segs, root) {
  let nodes = [root];
  for (let s = 0; s < segs.length; s++) {
    const seg = segs[s];
    const next = [];
    if (seg.desc) {
      for (let i = 0; i < nodes.length; i++) visitDesc(seg.sels, nodes[i], root, next);
    } else {
      for (let i = 0; i < nodes.length; i++) {
        for (let j = 0; j < seg.sels.length; j++) applySel(seg.sels[j], nodes[i], root, next);
      }
    }
    nodes = next;
  }
  return nodes;
}

function emitResult(str, verifyPath) {
  const buf = Buffer.from(str, 'utf8');
  if (verifyPath) {
    fs.writeFileSync(verifyPath, buf);
    return;
  }
  const n = buf.length;
  if (n === 0) throw new Error('empty output');
  const sample = Buffer.alloc(64);
  for (let i = 0; i < 64; i++) sample[i] = buf[Math.floor((i * (n - 1)) / 63)];
  process.stdout.write(`${n}:${sample.toString('hex')}\n`);
}

function main() {
  if (process.argv.length < 4 || process.argv[2] !== 'jsonpath') {
    process.stderr.write('usage: bench_jsonpath.js jsonpath DIR [VERIFY_PATH]\n');
    process.exit(1);
  }
  const dir = process.argv[3];
  const doc = JSON.parse(fs.readFileSync(path.join(dir, 'catalog.json'), 'utf8'));
  const lines = fs.readFileSync(path.join(dir, 'jsonpath_queries.txt'), 'utf8').split('\n').filter(Boolean);
  const results = lines.map((q) => evalQuery(parseQuery(q), doc));
  emitResult(JSON.stringify(results), process.argv[4]);
}

main();
