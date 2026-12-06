'use strict';
const fs = require('fs');

function qstr(s) {
  return '"' + s.replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\n/g, '\\n').replace(/\r/g, '\\r').replace(/\t/g, '\\t') + '"';
}

function fmtF64Milli(x) {
  const v = x * 1000.0;
  return String(v < 0 ? Math.trunc(v - 0.5) : Math.trunc(v + 0.5));
}

function dumpVal(v, out) {
  if (v === null) { out.push('N'); return; }
  if (typeof v === 'boolean') { out.push(v ? 'T' : 'F'); return; }
  if (typeof v === 'number') {
    if (Number.isInteger(v) && !Object.is(v, -0)) out.push('I' + v);
    else out.push('D' + fmtF64Milli(v));
    return;
  }
  if (typeof v === 'string') { out.push('S' + qstr(v)); return; }
  if (v && v.__float !== undefined) { out.push('D' + fmtF64Milli(v.__float)); return; }
  if (v && v.__dt !== undefined) { out.push('T' + qstr(v.__dt)); return; }
  if (Array.isArray(v)) {
    out.push('[');
    for (let i = 0; i < v.length; i++) { if (i) out.push(','); dumpVal(v[i], out); }
    out.push(']');
    return;
  }
  out.push('{');
  const ks = Object.keys(v);
  for (let i = 0; i < ks.length; i++) {
    if (i) out.push(',');
    out.push(qstr(ks[i]) + ':');
    dumpVal(v[ks[i]], out);
  }
  out.push('}');
}

// ---------- YAML ----------
function parseYamlJs(src) {
  let pos = 0;
  const n = src.length;
  const anchors = Object.create(null);

  function skipBlanks() {
    while (pos < n) {
      const ls = pos;
      while (pos < n && (src.charCodeAt(pos) === 32 || src.charCodeAt(pos) === 9)) pos++;
      if (pos >= n) return;
      if (src.charCodeAt(pos) === 35) { while (pos < n && src.charCodeAt(pos) !== 10) pos++; }
      if (pos < n && src.charCodeAt(pos) === 10) { pos++; continue; }
      pos = ls;
      return;
    }
  }
  function indent() {
    let i = pos;
    while (i < n && src.charCodeAt(i) === 32) i++;
    return [i - pos, i];
  }
  function dquote() {
    pos++;
    let out = '', st = pos;
    while (pos < n) {
      const c = src.charCodeAt(pos);
      if (c === 34) { out += src.slice(st, pos); pos++; return out; }
      if (c === 92) {
        out += src.slice(st, pos); pos++;
        const e = src.charCodeAt(pos++);
        out += e === 110 ? '\n' : e === 116 ? '\t' : e === 114 ? '\r' : String.fromCharCode(e);
        st = pos; continue;
      }
      pos++;
    }
    return out;
  }
  function squote() {
    pos++;
    let out = '', st = pos;
    while (pos < n) {
      if (src.charCodeAt(pos) === 39) {
        out += src.slice(st, pos);
        if (pos + 1 < n && src.charCodeAt(pos + 1) === 39) { out += "'"; pos += 2; st = pos; continue; }
        pos++; return out;
      }
      pos++;
    }
    return out;
  }
  function resolveScalar(raw) {
    const t = raw.trim();
    if (t === '' || t === '~' || t === 'null' || t === 'Null' || t === 'NULL') return null;
    if (t === 'true' || t === 'True' || t === 'TRUE') return true;
    if (t === 'false' || t === 'False' || t === 'FALSE') return false;
    if (/^[+-]?\d+$/.test(t)) return Number(t);
    if (/^[+-]?(\d+\.\d*|\.\d+)([eE][+-]?\d+)?$/.test(t)) return { __float: Number(t) };
    return t;
  }
  function skipFlowWS() { while (pos < n && (src.charCodeAt(pos) === 32 || src.charCodeAt(pos) === 9 || src.charCodeAt(pos) === 10 || src.charCodeAt(pos) === 13)) pos++; }
  function parseFlow() {
    skipFlowWS();
    const c = src.charCodeAt(pos);
    if (c === 91) {
      pos++; const xs = [];
      for (;;) {
        skipFlowWS();
        if (pos >= n || src.charCodeAt(pos) === 93) { if (pos < n) pos++; return xs; }
        xs.push(parseFlow()); skipFlowWS();
        if (pos < n && src.charCodeAt(pos) === 44) pos++;
      }
    }
    if (c === 123) {
      pos++; const m = Object.create(null);
      for (;;) {
        skipFlowWS();
        if (pos >= n || src.charCodeAt(pos) === 125) { if (pos < n) pos++; return m; }
        let k;
        if (src.charCodeAt(pos) === 34) k = dquote();
        else if (src.charCodeAt(pos) === 39) k = squote();
        else { const st = pos; while (pos < n && src.charCodeAt(pos) !== 58 && src.charCodeAt(pos) !== 44 && src.charCodeAt(pos) !== 125) pos++; k = src.slice(st, pos).trim(); }
        skipFlowWS(); if (pos < n && src.charCodeAt(pos) === 58) pos++;
        m[k] = parseFlow(); skipFlowWS(); if (pos < n && src.charCodeAt(pos) === 44) pos++;
      }
    }
    if (c === 34) return dquote();
    if (c === 39) return squote();
    const st = pos;
    while (pos < n && src.charCodeAt(pos) !== 44 && src.charCodeAt(pos) !== 93 && src.charCodeAt(pos) !== 125 && src.charCodeAt(pos) !== 10) pos++;
    return resolveScalar(src.slice(st, pos));
  }
  function blockScalar(parentInd, folded) {
    while (pos < n && src.charCodeAt(pos) !== 10) pos++;
    if (pos < n) pos++;
    let cind = -1, scan = pos;
    while (scan < n) {
      const ls = scan;
      while (scan < n && src.charCodeAt(scan) === 32) scan++;
      if (scan >= n) break;
      if (src.charCodeAt(scan) === 10) { scan++; continue; }
      if (scan - ls > parentInd) cind = scan - ls;
      break;
    }
    if (cind < 0) return '';
    let out = '', pend = 0, started = false;
    while (pos < n) {
      const ls = pos; let sp = ls;
      while (sp < n && src.charCodeAt(sp) === 32) sp++;
      let eol = src.indexOf('\n', sp); if (eol < 0) eol = n;
      if (sp === eol) { pend++; pos = eol < n ? eol + 1 : eol; continue; }
      if (sp - ls < cind) break;
      if (started) {
        if (!folded) out += '\n'.repeat(pend + 1);
        else if (pend === 0) out += ' ';
        else out += '\n'.repeat(pend);
      } else { out += '\n'.repeat(pend); started = true; }
      pend = 0;
      out += src.slice(ls + cind, eol);
      pos = eol < n ? eol + 1 : eol;
    }
    if (started) out += '\n';
    return out;
  }
  function lineHasColon(i) {
    while (i < n && src.charCodeAt(i) !== 10) {
      const c = src.charCodeAt(i);
      if (c === 58 && (i + 1 >= n || src.charCodeAt(i + 1) === 32 || src.charCodeAt(i + 1) === 9 || src.charCodeAt(i + 1) === 10)) return true;
      if (c === 34 || c === 39 || c === 91 || c === 123) return false;
      i++;
    }
    return false;
  }
  function parseInlineVal(parentInd) {
    const c = src.charCodeAt(pos);
    let v;
    if (c === 124) return blockScalar(parentInd, false);
    if (c === 62) return blockScalar(parentInd, true);
    if (c === 42) {
      pos++; const st = pos; while (pos < n && src.charCodeAt(pos) > 32) pos++;
      v = anchors[src.slice(st, pos)];
    } else if (c === 91 || c === 123) v = parseFlow();
    else if (c === 34) v = dquote();
    else if (c === 39) v = squote();
    else {
      const st = pos; let nl = src.indexOf('\n', pos); if (nl < 0) nl = n;
      pos = nl; v = resolveScalar(src.slice(st, pos));
    }
    while (pos < n && src.charCodeAt(pos) !== 10) pos++;
    if (pos < n) pos++;
    return v;
  }
  function parseSeq(seqInd) {
    const xs = [];
    for (;;) {
      skipBlanks(); if (pos >= n) break;
      const [ind, at] = indent();
      if (ind !== seqInd || src.charCodeAt(at) !== 45 || (at + 1 < n && src.charCodeAt(at + 1) !== 32 && src.charCodeAt(at + 1) !== 10)) break;
      const ls = pos; pos = at + 1;
      while (pos < n && src.charCodeAt(pos) === 32) pos++;
      if (pos < n && src.charCodeAt(pos) === 10) { pos++; xs.push(parseBlock(seqInd + 1)); continue; }
      const col = pos - ls;
      if (lineHasColon(pos)) xs.push(parseMap(col, true));
      else xs.push(parseInlineVal(seqInd));
    }
    return xs;
  }
  function parseMapEntry(m, mapInd) {
    const st = pos; while (pos < n && src.charCodeAt(pos) !== 58 && src.charCodeAt(pos) !== 10) pos++;
    const k = src.slice(st, pos).trim();
    if (pos < n && src.charCodeAt(pos) === 58) pos++;
    while (pos < n && (src.charCodeAt(pos) === 32 || src.charCodeAt(pos) === 9)) pos++;
    let anc = '';
    if (pos < n && src.charCodeAt(pos) === 38) {
      pos++; const ast = pos; while (pos < n && src.charCodeAt(pos) > 32) pos++;
      anc = src.slice(ast, pos);
      while (pos < n && (src.charCodeAt(pos) === 32 || src.charCodeAt(pos) === 9)) pos++;
    }
    let val;
    if (pos >= n || src.charCodeAt(pos) === 10) {
      if (pos < n) pos++;
      skipBlanks();
      if (pos < n) {
        const [nind, nat] = indent();
        if (nind > mapInd) val = parseBlock(nind);
        else if (nind === mapInd && src.charCodeAt(nat) === 45 && (nat + 1 >= n || src.charCodeAt(nat + 1) === 32 || src.charCodeAt(nat + 1) === 10))
          val = parseSeq(mapInd);
        else val = null;
      } else val = null;
    } else val = parseInlineVal(mapInd);
    if (anc) anchors[anc] = val;
    m[k] = val;
  }
  function parseMap(mapInd, firstInline) {
    const m = Object.create(null);
    if (firstInline) parseMapEntry(m, mapInd);
    for (;;) {
      skipBlanks(); if (pos >= n) break;
      const [ind, at] = indent();
      if (ind !== mapInd) break;
      pos = at; parseMapEntry(m, mapInd);
    }
    return m;
  }
  function parseBlock(minInd) {
    skipBlanks(); if (pos >= n) return null;
    const [ind, at] = indent();
    if (ind < minInd) return null;
    if (src.charCodeAt(at) === 45 && (at + 1 >= n || src.charCodeAt(at + 1) === 32 || src.charCodeAt(at + 1) === 10))
      return parseSeq(ind);
    return parseMap(ind, false);
  }
  return parseBlock(0);
}

// ---------- TOML ----------
function parseTomlJs(src) {
  let pos = 0; const n = src.length;
  function skipWS() { while (pos < n && (src.charCodeAt(pos) === 32 || src.charCodeAt(pos) === 9)) pos++; }
  function skipAll() {
    while (pos < n) {
      const c = src.charCodeAt(pos);
      if (c === 32 || c === 9 || c === 10 || c === 13) { pos++; continue; }
      if (c === 35) { const nl = src.indexOf('\n', pos); pos = nl < 0 ? n : nl; continue; }
      break;
    }
  }
  function basicStr(ml) {
    if (ml) { pos += 3; if (pos < n && src.charCodeAt(pos) === 10) pos++; } else pos++;
    let out = '', st = pos;
    while (pos < n) {
      const c = src.charCodeAt(pos);
      if (c === 34) {
        if (!ml) { out += src.slice(st, pos); pos++; return out; }
        if (pos + 2 < n && src.charCodeAt(pos + 1) === 34 && src.charCodeAt(pos + 2) === 34) { out += src.slice(st, pos); pos += 3; return out; }
      }
      if (c === 92) {
        out += src.slice(st, pos); pos++;
        const e = src.charCodeAt(pos++);
        out += e === 110 ? '\n' : e === 116 ? '\t' : e === 114 ? '\r' : String.fromCharCode(e);
        st = pos; continue;
      }
      pos++;
    }
    return out;
  }
  function litStr(ml) {
    if (ml) {
      pos += 3; if (pos < n && src.charCodeAt(pos) === 10) pos++;
      const end = src.indexOf("'''", pos);
      const r = end < 0 ? src.slice(pos) : src.slice(pos, end);
      pos = end < 0 ? n : end + 3; return r;
    }
    pos++; const end = src.indexOf("'", pos);
    const r = end < 0 ? src.slice(pos) : src.slice(pos, end);
    pos = end < 0 ? n : end + 1; return r;
  }
  function keyPath() {
    const p = [];
    for (;;) {
      skipWS();
      let k;
      if (src.charCodeAt(pos) === 34) k = basicStr(false);
      else if (src.charCodeAt(pos) === 39) k = litStr(false);
      else {
        const st = pos;
        while (pos < n) {
          const c = src.charCodeAt(pos);
          if ((c >= 97 && c <= 122) || (c >= 65 && c <= 90) || (c >= 48 && c <= 57) || c === 95 || c === 45) pos++;
          else break;
        }
        k = src.slice(st, pos);
      }
      p.push(k); skipWS();
      if (pos < n && src.charCodeAt(pos) === 46) { pos++; continue; }
      break;
    }
    return p;
  }
  function insertDotted(cur, kp, v) {
    for (let i = 0; i < kp.length - 1; i++) {
      if (!cur[kp[i]]) cur[kp[i]] = Object.create(null);
      cur = cur[kp[i]];
    }
    cur[kp[kp.length - 1]] = v;
  }
  function normDT(s) {
    const dp = s.indexOf('.'); if (dp < 0) return s;
    let end = dp + 1; while (end < s.length && s.charCodeAt(end) >= 48 && s.charCodeAt(end) <= 57) end++;
    let fend = end; while (fend > dp + 1 && s.charCodeAt(fend - 1) === 48) fend--;
    return fend === dp + 1 ? s.slice(0, dp) + s.slice(end) : s.slice(0, fend) + s.slice(end);
  }
  function parseVal() {
    skipWS();
    const c = src.charCodeAt(pos);
    if (c === 34) return basicStr(pos + 2 < n && src.charCodeAt(pos + 1) === 34 && src.charCodeAt(pos + 2) === 34);
    if (c === 39) return litStr(pos + 2 < n && src.charCodeAt(pos + 1) === 39 && src.charCodeAt(pos + 2) === 39);
    if (c === 91) {
      pos++; const xs = [];
      for (;;) {
        skipAll(); if (pos >= n || src.charCodeAt(pos) === 93) { if (pos < n) pos++; return xs; }
        xs.push(parseVal()); skipAll(); if (pos < n && src.charCodeAt(pos) === 44) pos++;
      }
    }
    if (c === 123) {
      pos++; const m = Object.create(null);
      for (;;) {
        skipWS(); if (pos >= n || src.charCodeAt(pos) === 125) { if (pos < n) pos++; return m; }
        const kp = keyPath(); skipWS(); if (pos < n && src.charCodeAt(pos) === 61) pos++;
        insertDotted(m, kp, parseVal()); skipWS(); if (pos < n && src.charCodeAt(pos) === 44) pos++;
      }
    }
    const st = pos;
    while (pos < n) {
      const ch = src.charCodeAt(pos);
      if (ch === 32 || ch === 9 || ch === 10 || ch === 13 || ch === 44 || ch === 93 || ch === 125 || ch === 35) break;
      pos++;
    }
    const tok = src.slice(st, pos);
    if (tok === 'true') return true;
    if (tok === 'false') return false;
    if ((tok.length >= 10 && tok[4] === '-' && tok[7] === '-') || (tok.length >= 8 && tok[2] === ':' && tok[5] === ':'))
      return { __dt: normDT(tok) };
    const clean = tok.replace(/_/g, '');
    if (clean.startsWith('0x')) return parseInt(clean.slice(2), 16);
    if (clean.startsWith('0o')) return parseInt(clean.slice(2), 8);
    if (clean.startsWith('0b')) return parseInt(clean.slice(2), 2);
    if (clean.includes('.') || clean.includes('e') || clean.includes('E')) return { __float: Number(clean) };
    return parseInt(clean, 10);
  }
  const root = Object.create(null);
  let cur = root;
  for (;;) {
    skipAll(); if (pos >= n) break;
    if (src.charCodeAt(pos) === 91) {
      const aot = pos + 1 < n && src.charCodeAt(pos + 1) === 91;
      pos += aot ? 2 : 1;
      const hp = keyPath(); skipWS(); pos += aot ? 2 : 1;
      let t = root;
      for (let i = 0; i < hp.length - 1; i++) {
        if (!t[hp[i]]) t[hp[i]] = Object.create(null);
        t = Array.isArray(t[hp[i]]) ? t[hp[i]][t[hp[i]].length - 1] : t[hp[i]];
      }
      const last = hp[hp.length - 1];
      if (aot) {
        if (!t[last]) t[last] = [];
        const elem = Object.create(null); t[last].push(elem); cur = elem;
      } else {
        if (!t[last]) t[last] = Object.create(null);
        cur = t[last];
      }
      continue;
    }
    const kp = keyPath(); skipWS(); if (pos < n && src.charCodeAt(pos) === 61) pos++;
    insertDotted(cur, kp, parseVal());
  }
  return root;
}

// ---------- XML ----------
function parseXmlJs(src) {
  let pos = 0; const n = src.length;
  const ns = [];
  function skipWS() { while (pos < n && (src.charCodeAt(pos) === 32 || src.charCodeAt(pos) === 9 || src.charCodeAt(pos) === 10 || src.charCodeAt(pos) === 13)) pos++; }
  function nameEnd() {
    let i = pos;
    while (i < n) {
      const c = src.charCodeAt(i);
      if ((c >= 97 && c <= 122) || (c >= 65 && c <= 90) || (c >= 48 && c <= 57) || c === 95 || c === 45 || c === 46 || c === 58) i++;
      else break;
    }
    return i;
  }
  function decodeRef() {
    const i = pos + 1;
    if (src.startsWith('amp;', i)) { pos = i + 4; return '&'; }
    if (src.startsWith('lt;', i)) { pos = i + 3; return '<'; }
    if (src.startsWith('gt;', i)) { pos = i + 3; return '>'; }
    if (src.startsWith('quot;', i)) { pos = i + 5; return '"'; }
    if (src.startsWith('apos;', i)) { pos = i + 5; return "'"; }
    if (src.charCodeAt(i) === 35) {
      let j = i + 1; const hex = src.charCodeAt(j) === 120; if (hex) j++;
      const semi = src.indexOf(';', j);
      const cp = parseInt(src.slice(j, semi), hex ? 16 : 10);
      pos = semi + 1; return String.fromCodePoint(cp);
    }
    pos++; return '&';
  }
  function readAttrVal() {
    const q = src.charCodeAt(pos++);
    const st = pos; let i = st;
    while (i < n) {
      const c = src.charCodeAt(i);
      if (c === q || c === 38 || c === 13 || c === 10 || c === 9) break;
      i++;
    }
    if (i < n && src.charCodeAt(i) === q) { pos = i + 1; return src.slice(st, i); }
    let out = '', run = st; pos = st;
    while (pos < n && src.charCodeAt(pos) !== q) {
      const c = src.charCodeAt(pos);
      if (c === 38) { out += src.slice(run, pos) + decodeRef(); run = pos; }
      else if (c === 13 || c === 10 || c === 9) {
        out += src.slice(run, pos) + ' ';
        if (c === 13 && src.charCodeAt(pos + 1) === 10) pos += 2; else pos++;
        run = pos;
      } else pos++;
    }
    out += src.slice(run, pos); if (pos < n) pos++;
    return out;
  }
  function lookupNs(pfx) {
    for (let i = ns.length - 1; i >= 0; i--) if (ns[i][0] === pfx) return ns[i][1];
    return '';
  }
  function parseElem() {
    pos++; const ns0 = pos, ne0 = nameEnd(); pos = ne0;
    const rawName = src.slice(ns0, ne0);
    const saved = ns.length;
    const rawAttrs = [];
    for (;;) {
      skipWS(); if (pos >= n || src.charCodeAt(pos) === 62 || src.charCodeAt(pos) === 47) break;
      const ks = pos, ke = nameEnd(); pos = ke;
      const k = src.slice(ks, ke); skipWS(); if (src.charCodeAt(pos) === 61) pos++; skipWS();
      const v = readAttrVal();
      if (k === 'xmlns') ns.push(['', v]);
      else if (k.startsWith('xmlns:')) ns.push([k.slice(6), v]);
      else rawAttrs.push([k, v]);
    }
    const ci = rawName.indexOf(':');
    const uri = ci >= 0 ? lookupNs(rawName.slice(0, ci)) : lookupNs('');
    const local = ci >= 0 ? rawName.slice(ci + 1) : rawName;
    const attrs = rawAttrs.map(([k, v]) => {
      const ac = k.indexOf(':');
      return ac >= 0 ? [lookupNs(k.slice(0, ac)), k.slice(ac + 1), v] : ['', k, v];
    });
    const children = [];
    if (src.charCodeAt(pos) === 47 && src.charCodeAt(pos + 1) === 62) { pos += 2; ns.length = saved; return { uri, local, attrs, children }; }
    if (src.charCodeAt(pos) === 62) pos++;
    function addText(t) {
      if (!t) return;
      if (children.length && typeof children[children.length - 1] === 'string') children[children.length - 1] += t;
      else children.push(t);
    }
    while (pos < n) {
      if (src.charCodeAt(pos) === 60) {
        if (src.charCodeAt(pos + 1) === 47) { const gt = src.indexOf('>', pos); pos = gt < 0 ? n : gt + 1; break; }
        if (src.startsWith('<!--', pos)) { const end = src.indexOf('-->', pos + 4); pos = end < 0 ? n : end + 3; continue; }
        if (src.startsWith('<![CDATA[', pos)) {
          const cs = pos + 9, end = src.indexOf(']]>', cs);
          addText(src.slice(cs, end < 0 ? n : end)); pos = end < 0 ? n : end + 3; continue;
        }
        children.push(parseElem());
      } else {
        const st = pos; let i = st;
        while (i < n && src.charCodeAt(i) !== 60 && src.charCodeAt(i) !== 38 && src.charCodeAt(i) !== 13) i++;
        if (i < n && src.charCodeAt(i) === 60) { addText(src.slice(st, i)); pos = i; }
        else {
          let out = '', run = st;
          while (pos < n && src.charCodeAt(pos) !== 60) {
            const c = src.charCodeAt(pos);
            if (c === 38) { out += src.slice(run, pos) + decodeRef(); run = pos; }
            else if (c === 13) { out += src.slice(run, pos) + '\n'; if (src.charCodeAt(pos + 1) === 10) pos += 2; else pos++; run = pos; }
            else pos++;
          }
          out += src.slice(run, pos); addText(out);
        }
      }
    }
    ns.length = saved;
    return { uri, local, attrs, children };
  }
  for (;;) {
    skipWS();
    if (src.startsWith('<?', pos)) { const e = src.indexOf('?>', pos + 2); pos = e < 0 ? n : e + 2; }
    else if (src.startsWith('<!--', pos)) { const e = src.indexOf('-->', pos + 4); pos = e < 0 ? n : e + 3; }
    else break;
  }
  return parseElem();
}

function dumpXmlElem(el, out) {
  out.push('E:' + (el.uri ? '{' + el.uri + '}' : '') + el.local);
  for (const [u, l, v] of el.attrs) out.push(' ' + (u ? '{' + u + '}' : '') + l + '=' + qstr(v));
  out.push('\n');
  for (const ch of el.children) {
    if (typeof ch === 'string') out.push('T:' + qstr(ch) + '\n');
    else dumpXmlElem(ch, out);
  }
  out.push('/E\n');
}

function xmlTextLen(el) {
  let tot = 0;
  for (const ch of el.children) tot += typeof ch === 'string' ? Buffer.byteLength(ch, 'utf8') : xmlTextLen(ch);
  return tot;
}

// ---------- Markdown ----------
function escHtml(s) {
  if (!/[&<>"']/.test(s)) return s;
  return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#39;');
}

function splitUrlTitle(body) {
  const t = body.trim();
  const sp = t.indexOf(' ');
  if (sp < 0) return [t, ''];
  const rest = t.slice(sp + 1).trim();
  if (rest.length >= 2 && rest[0] === '"' && rest[rest.length - 1] === '"') return [t.slice(0, sp), rest.slice(1, -1)];
  return [t.slice(0, sp), ''];
}

function renderInlineJs(s, refs) {
  const n = s.length; let i = 0, out = '';
  while (i < n) {
    const c = s.charCodeAt(i);
    if (c === 92 && i + 1 < n) {
      const nx = s.charCodeAt(i + 1);
      if ((nx >= 33 && nx <= 47) || (nx >= 58 && nx <= 64) || (nx >= 91 && nx <= 96) || (nx >= 123 && nx <= 126)) {
        out += escHtml(s[i + 1]); i += 2; continue;
      }
    }
    if (c === 38) {
      if (i + 2 < n && s.charCodeAt(i + 1) === 35) {
        const hex = s[i + 2] === 'x' || s[i + 2] === 'X';
        const st = i + (hex ? 3 : 2);
        const semi = s.indexOf(';', st);
        if (semi > st && semi - st <= 8) {
          const cp = parseInt(s.slice(st, semi), hex ? 16 : 10);
          out += escHtml(String.fromCodePoint(cp)); i = semi + 1; continue;
        }
      } else {
        const semi = s.indexOf(';', i + 1);
        if (semi > i + 1 && semi - i <= 16) {
          const nm = s.slice(i + 1, semi);
          const rep = nm === 'amp' || nm === 'AMP' ? '&amp;' : nm === 'lt' || nm === 'LT' ? '&lt;' : nm === 'gt' || nm === 'GT' ? '&gt;' : nm === 'quot' ? '&quot;' : nm === 'mdash' ? '\u2014' : nm === 'ndash' ? '\u2013' : null;
          if (rep) { out += rep; i = semi + 1; continue; }
        }
      }
      out += '&amp;'; i++; continue;
    }
    if (c === 96) {
      const end = s.indexOf('`', i + 1);
      if (end >= 0) { out += '<code>' + escHtml(s.slice(i + 1, end)) + '</code>'; i = end + 1; continue; }
    }
    if (c === 42 && s.charCodeAt(i + 1) === 42) {
      const end = s.indexOf('**', i + 2);
      if (end >= 0) { out += '<strong>' + renderInlineJs(s.slice(i + 2, end), refs) + '</strong>'; i = end + 2; continue; }
    }
    if (c === 42) {
      const end = s.indexOf('*', i + 1);
      if (end >= 0) { out += '<em>' + renderInlineJs(s.slice(i + 1, end), refs) + '</em>'; i = end + 1; continue; }
    }
    if (c === 126 && s.charCodeAt(i + 1) === 126) {
      const end = s.indexOf('~~', i + 2);
      if (end >= 0) { out += '<del>' + renderInlineJs(s.slice(i + 2, end), refs) + '</del>'; i = end + 2; continue; }
    }
    if (c === 60) {
      if (s.startsWith('https://', i + 1) || s.startsWith('http://', i + 1)) {
        const gt = s.indexOf('>', i + 1);
        if (gt > i + 1) { const u = escHtml(s.slice(i + 1, gt)); out += '<a href="' + u + '">' + u + '</a>'; i = gt + 1; continue; }
      }
      out += '&lt;'; i++; continue;
    }
    if (c === 33 && s.charCodeAt(i + 1) === 91) {
      const rb = s.indexOf(']', i + 2);
      if (rb >= 0 && s.charCodeAt(rb + 1) === 40) {
        const rp = s.indexOf(')', rb + 2);
        if (rp >= 0) {
          const [u, t] = splitUrlTitle(s.slice(rb + 2, rp));
          out += '<img src="' + escHtml(u) + '" alt="' + escHtml(s.slice(i + 2, rb)) + '"' + (t ? ' title="' + escHtml(t) + '"' : '') + ' />';
          i = rp + 1; continue;
        }
      }
    }
    if (c === 91) {
      const rb = s.indexOf(']', i + 1);
      if (rb >= 0) {
        const lbl = s.slice(i + 1, rb);
        if (s.charCodeAt(rb + 1) === 40) {
          const rp = s.indexOf(')', rb + 2);
          if (rp >= 0) {
            const [u, t] = splitUrlTitle(s.slice(rb + 2, rp));
            out += '<a href="' + escHtml(u) + '"' + (t ? ' title="' + escHtml(t) + '"' : '') + '>' + renderInlineJs(lbl, refs) + '</a>';
            i = rp + 1; continue;
          }
        } else if (s.charCodeAt(rb + 1) === 91) {
          const rb2 = s.indexOf(']', rb + 2);
          if (rb2 >= 0) {
            const rf = refs[s.slice(rb + 2, rb2).trim().toLowerCase()];
            if (rf) {
              out += '<a href="' + escHtml(rf[0]) + '"' + (rf[1] ? ' title="' + escHtml(rf[1]) + '"' : '') + '>' + renderInlineJs(lbl, refs) + '</a>';
              i = rb2 + 1; continue;
            }
          }
        }
      }
    }
    let j = i + 1;
    while (j < n) {
      const ch = s.charCodeAt(j);
      if (ch === 92 || ch === 38 || ch === 96 || ch === 42 || ch === 126 || ch === 60 || ch === 62 || ch === 34 || ch === 39 || ch === 33 || ch === 91) break;
      j++;
    }
    out += escHtml(s.slice(i, j));
    i = j;
  }
  return out;
}

function splitPipeRow(line) {
  let t = line.trim();
  if (t.startsWith('|')) t = t.slice(1);
  if (t.endsWith('|')) t = t.slice(0, -1);
  return t.split('|').map(x => x.trim());
}

function renderMarkdownJs(src) {
  const rawLines = src.split('\n');
  if (rawLines.length && rawLines[rawLines.length - 1] === '') rawLines.pop();
  const refs = Object.create(null);
  const lines = [];
  for (const ln of rawLines) {
    if (ln.startsWith('[')) {
      const ci = ln.indexOf(']: ');
      if (ci > 1) { refs[ln.slice(1, ci).trim().toLowerCase()] = splitUrlTitle(ln.slice(ci + 3)); continue; }
    }
    lines.push(ln);
  }
  const out = [];
  let i = 0; const n = lines.length;
  while (i < n) {
    const ln = lines[i], tr = ln.trim();
    if (!tr) { i++; continue; }
    if (tr === '---') { out.push('<hr />\n'); i++; continue; }
    if (tr[0] === '#') {
      let lvl = 0; while (lvl < tr.length && tr[lvl] === '#') lvl++;
      if (lvl >= 1 && lvl <= 6 && (lvl === tr.length || tr[lvl] === ' ')) {
        out.push('<h' + lvl + '>' + renderInlineJs(tr.slice(lvl).trim(), refs) + '</h' + lvl + '>\n');
        i++; continue;
      }
    }
    if (tr.startsWith('```')) {
      const lang = tr.slice(3).trim();
      out.push('<pre><code' + (lang ? ' class="language-' + escHtml(lang) + '"' : '') + '>');
      i++;
      while (i < n && lines[i].trim() !== '```') { out.push(escHtml(lines[i]) + '\n'); i++; }
      if (i < n) i++;
      out.push('</code></pre>\n'); continue;
    }
    if (tr.startsWith('> ')) { out.push('<blockquote>\n<p>' + renderInlineJs(tr.slice(2), refs) + '</p>\n</blockquote>\n'); i++; continue; }
    if (tr.startsWith('|') && i + 1 < n && lines[i + 1].trim().startsWith('|')) {
      const hdr = splitPipeRow(tr), dels = splitPipeRow(lines[i + 1]);
      const aligns = dels.map(d => d.startsWith(':') && d.endsWith(':') ? ' align="center"' : d.startsWith(':') ? ' align="left"' : d.endsWith(':') ? ' align="right"' : '');
      out.push('<table>\n<thead>\n<tr>\n');
      for (let k = 0; k < hdr.length; k++) out.push('<th' + (aligns[k] || '') + '>' + renderInlineJs(hdr[k], refs) + '</th>\n');
      out.push('</tr>\n</thead>\n<tbody>\n');
      i += 2;
      while (i < n && lines[i].trim().startsWith('|')) {
        const cells = splitPipeRow(lines[i]);
        out.push('<tr>\n');
        for (let k = 0; k < aligns.length; k++) out.push('<td' + aligns[k] + '>' + (k < cells.length ? renderInlineJs(cells[k], refs) : '') + '</td>\n');
        out.push('</tr>\n'); i++;
      }
      out.push('</tbody>\n</table>\n'); continue;
    }
    if (ln.startsWith('- ')) {
      out.push('<ul>\n');
      while (i < n && lines[i].startsWith('- ')) {
        let it = lines[i].slice(2), cb = '';
        if (it.startsWith('[x] ') || it.startsWith('[X] ')) { cb = '<input type="checkbox" checked="" disabled="" /> '; it = it.slice(4); }
        else if (it.startsWith('[ ] ')) { cb = '<input type="checkbox" disabled="" /> '; it = it.slice(4); }
        out.push('<li>' + cb + renderInlineJs(it, refs));
        i++;
        if (i < n && lines[i].startsWith('  - ')) {
          out.push('\n<ul>\n');
          while (i < n && lines[i].startsWith('  - ')) { out.push('<li>' + renderInlineJs(lines[i].slice(4), refs) + '</li>\n'); i++; }
          out.push('</ul>\n');
        }
        out.push('</li>\n');
      }
      out.push('</ul>\n'); continue;
    }
    out.push('<p>');
    let first = true;
    while (i < n && lines[i].trim() !== '') {
      if (!first) out.push('\n');
      out.push(renderInlineJs(lines[i].trim(), refs));
      first = false; i++;
    }
    out.push('</p>\n');
  }
  return out.join('');
}

function textSample(s) {
  const buf = Buffer.from(s, 'utf8');
  const n = buf.length;
  const sample = Buffer.alloc(n > 0 ? 64 : 0);
  for (let k = 0; k < 64 && n > 0; k++) sample[k] = buf[Math.floor((k * n) / 64)];
  return sample.toString('hex') + ':' + n;
}

const work = process.argv[2], inpath = process.argv[3], verify = process.argv[4] || '';
const src = fs.readFileSync(inpath, 'utf8');
if (work === 'yaml') {
  const t0 = process.hrtime.bigint();
  const doc = parseYamlJs(src);
  const dt = Number((process.hrtime.bigint() - t0) / 1000n);
  const svcs = doc.services;
  let acc = 0;
  for (let i = 0; i < svcs.length; i += 32) acc += svcs[i].name.length + svcs[i].replicas + svcs[i].deploy_script.length;
  if (verify) { const out = []; dumpVal(doc, out); fs.writeFileSync(verify, out.join(''), 'utf8'); }
  console.log(`yaml:${svcs.length}:${acc} ${dt}`);
} else if (work === 'toml') {
  const t0 = process.hrtime.bigint();
  const doc = parseTomlJs(src);
  const dt = Number((process.hrtime.bigint() - t0) / 1000n);
  const pkgs = doc.packages;
  let acc = 0;
  for (let i = 0; i < pkgs.length; i += 32) acc += pkgs[i].name.length + pkgs[i].notes.length + (pkgs[i].max_items % 10000);
  if (verify) { const out = []; dumpVal(doc, out); fs.writeFileSync(verify, out.join(''), 'utf8'); }
  console.log(`toml:${pkgs.length}:${acc} ${dt}`);
} else if (work === 'xml') {
  const t0 = process.hrtime.bigint();
  const root = parseXmlJs(src);
  const dt = Number((process.hrtime.bigint() - t0) / 1000n);
  const kids = root.children.filter(c => typeof c !== 'string');
  let acc = 0;
  for (let i = 0; i < kids.length; i += 32) {
    const el = kids[i];
    acc += el.attrs.length + el.children.filter(c => typeof c !== 'string').length + xmlTextLen(el);
  }
  if (verify) { const out = []; dumpXmlElem(root, out); fs.writeFileSync(verify, out.join(''), 'utf8'); }
  console.log(`xml:${kids.length}:${acc} ${dt}`);
} else if (work === 'markdown') {
  const t0 = process.hrtime.bigint();
  const html = renderMarkdownJs(src);
  const dt = Number((process.hrtime.bigint() - t0) / 1000n);
  if (verify) fs.writeFileSync(verify, html, 'utf8');
  console.log(`${textSample(html)} ${dt}`);
} else {
  process.exit(2);
}
