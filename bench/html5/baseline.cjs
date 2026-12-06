// Node.js (V8) baseline for bench/html5: parse, 200 querySelectorAll queries, and allowlist sanitize + serialize.
// Port of baseline.go: benchmark document profile parser, arena DOM, right-to-left CSS selector matcher and the
// same allowlist rules as exp.html5_sanitize. Works on V8 strings; output is UTF-8 encoded once at the end.
// Usage: node baseline.cjs <dir> <parse|query|sanitize> <verify|time>
'use strict';
const fs = require('fs');

const K_DOC = 0, K_ELEM = 1, K_TEXT = 2, K_COMMENT = 3, K_DOCTYPE = 4;
const tagNames = [], tagIDs = new Map(), voidTab = [], rawTab = [], clsTab = [];
const set = (s) => new Set(s.split(' '));
const voids = set('area base br col embed hr img input link meta source track wbr param keygen');
const allowTags = set('a abbr acronym address article aside b bdi bdo big blockquote br caption center cite code col colgroup data dd del details dfn div dl dt em figcaption figure footer h1 h2 h3 h4 h5 h6 header hgroup hr i img ins kbd li main mark nav ol p picture pre q rp rt ruby s samp section small span strike strong sub summary sup table tbody td tfoot th thead time tr tt u ul var wbr');
const forbidTags = set('script style iframe frame frameset object embed applet noscript noembed noframes template svg math xmp plaintext title textarea select head base link meta param');
const allowAttrs = set('abbr align alt cite class colspan datetime dir headers height href hreflang id lang rel reversed rowspan scope span src start title type valign value width');
const urlAttrs = set('href src cite action formaction background poster longdesc lowsrc data codebase xlink:href ping manifest dynsrc');

function intern(name) {
  let t = tagIDs.get(name);
  if (t !== undefined) return t;
  t = tagNames.length;
  tagNames.push(name); tagIDs.set(name, t);
  voidTab.push(voids.has(name) ? 1 : 0);
  rawTab.push(name === 'script' || name === 'style' || name === 'iframe' ? 1 : name === 'title' || name === 'textarea' ? 2 : 0);
  clsTab.push(forbidTags.has(name) ? 2 : allowTags.has(name) ? 1 : 0);
  return t;
}
const T_HTML = intern('html'), T_HEAD = intern('head'), T_BODY = intern('body');

const ents = [['amp', 38], ['lt', 60], ['gt', 62], ['quot', 34], ['apos', 39], ['nbsp', 160], ['copy', 169], ['mdash', 8212],
  ['ndash', 8211], ['hellip', 8230], ['ldquo', 8220], ['rdquo', 8221], ['lsquo', 8216], ['rsquo', 8217]];

function decode(s, a, b) {
  let j = s.indexOf('&', a);
  if (j < 0 || j >= b) return s.slice(a, b);
  let out = '', i = a;
  while (i < b) {
    if (j < 0 || j >= b) { out += s.slice(i, b); break; }
    out += s.slice(i, j);
    i = j + 1;
    if (i < b && s.charCodeAt(i) === 35) {
      let k = i + 1, hex = false;
      if (k < b && (s[k] === 'x' || s[k] === 'X')) { hex = true; k++; }
      let v = 0, digits = 0;
      for (; k < b; k++) {
        const c = s.charCodeAt(k);
        let dv = -1;
        if (c >= 48 && c <= 57) dv = c - 48;
        else if (hex && c >= 97 && c <= 102) dv = c - 87;
        else if (hex && c >= 65 && c <= 70) dv = c - 55;
        if (dv < 0) break;
        if (v < 0x110000) v = v * (hex ? 16 : 10) + dv;
        digits++;
      }
      if (digits > 0 && k < b && s.charCodeAt(k) === 59) {
        if (v === 0 || v > 0x10FFFF || (v >= 0xD800 && v <= 0xDFFF)) v = 0xFFFD;
        out += String.fromCodePoint(v); i = k + 1;
      } else out += '&';
    } else {
      let done = false;
      for (const [name, cp] of ents) {
        const L = name.length;
        if (i + L < b && s.charCodeAt(i + L) === 59 && s.startsWith(name, i)) { out += String.fromCodePoint(cp); i += L + 1; done = true; break; }
      }
      if (!done) out += '&';
    }
    j = s.indexOf('&', i);
  }
  return out;
}

const isWS = (c) => c === 32 || c === 9 || c === 10 || c === 13 || c === 12;

const FIELDS = ['kind', 'tag', 'parent', 'first', 'last', 'next', 'prev', 'attr0', 'nattr', 'esib', 'nelem'];
class Doc {
  constructor(cap) {
    this.n = 0; this.cap = Math.max(cap, 1024);
    for (const f of FIELDS) this[f] = new Int32Array(this.cap);
    this.data = new Array(this.cap);
    this.anames = []; this.avals = []; this.elems = [];
  }
  newNode(kind) {
    if (this.n === this.cap) {
      this.cap *= 2;
      for (const f of FIELDS) { const a = new Int32Array(this.cap); a.set(this[f]); this[f] = a; }
      this.data.length = this.cap;
    }
    const id = this.n++;
    this.kind[id] = kind; this.tag[id] = -1; this.parent[id] = -1; this.first[id] = -1; this.last[id] = -1;
    this.next[id] = -1; this.prev[id] = -1; this.attr0[id] = 0; this.nattr[id] = 0; this.esib[id] = 0; this.nelem[id] = 0;
    this.data[id] = null;
    return id;
  }
  appendChild(p, c) {
    this.parent[c] = p; this.prev[c] = this.last[p]; this.next[c] = -1;
    if (this.last[p] >= 0) this.next[this.last[p]] = c; else this.first[p] = c;
    this.last[p] = c;
  }
  addText(p, data) {
    if (data.length === 0) return;
    const l = this.last[p];
    if (l >= 0 && this.kind[l] === K_TEXT) { this.data[l] += data; return; }
    const t = this.newNode(K_TEXT);
    this.data[t] = data;
    this.appendChild(p, t);
  }
}

function rawEnd(s, i, name) {
  const L = name.length;
  while (i < s.length) {
    const j = s.indexOf('<', i);
    if (j < 0) return s.length;
    if (j + 2 + L <= s.length && s.charCodeAt(j + 1) === 47 && s.slice(j + 2, j + 2 + L).toLowerCase() === name) {
      const c = s.charCodeAt(j + 2 + L);
      if (j + 2 + L === s.length || isWS(c) || c === 47 || c === 62) return j;
    }
    i = j + 1;
  }
  return s.length;
}

function parse(s, frag) {
  const d = new Doc(s.length >> 4);
  const root = d.newNode(K_DOC);
  const stack = [root];
  const n = s.length;
  let i = 0;
  while (i < n) {
    if (s.charCodeAt(i) !== 60) {
      let j = s.indexOf('<', i);
      if (j < 0) j = n;
      d.addText(stack[stack.length - 1], decode(s, i, j));
      i = j; continue;
    }
    if (s.startsWith('<!--', i)) {
      const e = s.indexOf('-->', i + 4);
      const j = e < 0 ? n : e;
      const c = d.newNode(K_COMMENT);
      d.data[c] = s.slice(i + 4, j);
      d.appendChild(stack[stack.length - 1], c);
      i = e < 0 ? n : j + 3; continue;
    }
    if (s.charCodeAt(i + 1) === 33) {
      let j = s.indexOf('>', i);
      if (j < 0) j = n;
      if (!frag) {
        let k = i + 9;
        while (k < j && isWS(s.charCodeAt(k))) k++;
        let k2 = k;
        while (k2 < j && !isWS(s.charCodeAt(k2))) k2++;
        const c = d.newNode(K_DOCTYPE);
        d.data[c] = s.slice(k, k2).toLowerCase();
        d.appendChild(root, c);
      }
      i = j + 1; continue;
    }
    const end = s.charCodeAt(i + 1) === 47;
    let k = i + 1 + (end ? 1 : 0);
    const k0 = k;
    for (; k < n; k++) { const c = s.charCodeAt(k); if (isWS(c) || c === 62 || c === 47) break; }
    const name = s.slice(k0, k).toLowerCase();
    let t = tagIDs.get(name);
    if (t === undefined) t = intern(name);
    const skip = frag && (t === T_HTML || t === T_HEAD || t === T_BODY);
    if (end) {
      const gt = s.indexOf('>', k);
      i = gt < 0 ? n : gt + 1;
      if (skip) continue;
      for (let q = stack.length - 1; q > 0; q--) if (d.tag[stack[q]] === t) { stack.length = q; break; }
      continue;
    }
    let el = -1;
    if (!skip) { el = d.newNode(K_ELEM); d.tag[el] = t; d.attr0[el] = d.anames.length; }
    for (;;) {
      while (k < n && (isWS(s.charCodeAt(k)) || s.charCodeAt(k) === 47)) k++;
      if (k >= n || s.charCodeAt(k) === 62) break;
      const a0 = k;
      for (; k < n; k++) { const c = s.charCodeAt(k); if (isWS(c) || c === 61 || c === 62 || c === 47) break; }
      const a1 = k;
      while (k < n && isWS(s.charCodeAt(k))) k++;
      let v0 = k, v1 = k;
      if (k < n && s.charCodeAt(k) === 61) {
        k++;
        while (k < n && isWS(s.charCodeAt(k))) k++;
        const qc = s[k];
        if (qc === '"' || qc === "'") {
          const e = s.indexOf(qc, k + 1);
          v0 = k + 1; v1 = e < 0 ? n : e; k = e < 0 ? n : e + 1;
        } else { v0 = k; while (k < n && !isWS(s.charCodeAt(k)) && s.charCodeAt(k) !== 62) k++; v1 = k; }
      }
      if (skip) continue;
      const an = s.slice(a0, a1).toLowerCase();
      let dup = false;
      for (let q = d.attr0[el]; q < d.anames.length; q++) if (d.anames[q] === an) { dup = true; break; }
      if (!dup) { d.anames.push(an); d.avals.push(decode(s, v0, v1)); }
    }
    i = k < n ? k + 1 : n;
    if (skip) continue;
    d.nattr[el] = d.anames.length - d.attr0[el];
    d.appendChild(stack[stack.length - 1], el);
    if (voidTab[t]) continue;
    if (rawTab[t]) {
      const j = rawEnd(s, i, tagNames[t]);
      d.addText(el, rawTab[t] === 1 ? s.slice(i, j) : decode(s, i, j));
      const gt = j < n ? s.indexOf('>', j) : -1;
      i = gt < 0 ? n : gt + 1;
      continue;
    }
    stack.push(el);
  }
  let cur = d.first[root];
  while (cur >= 0) {
    if (d.kind[cur] === K_ELEM) {
      d.elems.push(cur);
      const p = d.parent[cur];
      d.esib[cur] = ++d.nelem[p];
    }
    if (d.first[cur] >= 0) { cur = d.first[cur]; continue; }
    while (cur >= 0 && d.next[cur] < 0) cur = d.parent[cur];
    if (cur >= 0) cur = d.next[cur];
  }
  return d;
}

const ESC_TEXT = /[&<>\u00a0]/g, ESC_ATTR = /[&<>"\u00a0]/g;
const ESC_MAP = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', '\u00a0': '&nbsp;' };
const escRep = (c) => ESC_MAP[c];
function esc(o, s, attr) { o.push(s.replace(attr ? ESC_ATTR : ESC_TEXT, escRep)); }

function serialize(d, o) {
  let cur = d.first[0];
  while (cur >= 0) {
    const k = d.kind[cur];
    if (k === K_ELEM) {
      const t = d.tag[cur];
      o.push('<', tagNames[t]);
      for (let q = 0; q < d.nattr[cur]; q++) {
        const a = d.attr0[cur] + q;
        o.push(' ', d.anames[a], '="'); esc(o, d.avals[a], true); o.push('"');
      }
      o.push('>');
      if (!voidTab[t] && d.first[cur] >= 0) { cur = d.first[cur]; continue; }
    } else if (k === K_TEXT) {
      const p = d.parent[cur];
      if (d.kind[p] === K_ELEM && rawTab[d.tag[p]] === 1) o.push(d.data[cur]);
      else esc(o, d.data[cur], false);
    } else if (k === K_COMMENT) {
      o.push('<!--', d.data[cur], '-->');
    } else if (k === K_DOCTYPE) {
      o.push('<!DOCTYPE ', d.data[cur], '>');
    }
    for (;;) {
      if (d.kind[cur] === K_ELEM && !voidTab[d.tag[cur]]) o.push('</', tagNames[d.tag[cur]], '>');
      if (d.next[cur] >= 0) { cur = d.next[cur]; break; }
      cur = d.parent[cur];
      if (cur <= 0) { cur = -1; break; }
    }
  }
}

// ---------- selectors ----------
const S_TAG = 0, S_ID = 1, S_CLASS = 2, S_ATTR = 3, S_FIRST = 4, S_LAST = 5, S_ONLY = 6, S_EMPTY = 7, S_FIRSTT = 8,
  S_LASTT = 9, S_NTH = 10, S_NTHL = 11, S_NTHT = 12, S_NTHLT = 13, S_NOT = 14;

function identEnd(q, i) {
  while (i < q.length) {
    const c = q.charCodeAt(i);
    if (c === 45 || c === 95 || (c >= 48 && c <= 57) || ((c | 32) >= 97 && (c | 32) <= 122) || c >= 128) i++;
    else break;
  }
  return i;
}
function parseANB(q, i) {
  while (q[i] === ' ') i++;
  if (q.startsWith('odd', i)) return [2, 1, i + 3];
  if (q.startsWith('even', i)) return [2, 0, i + 4];
  let sign = 1;
  if (q[i] === '-') { sign = -1; i++; } else if (q[i] === '+') i++;
  let v = 0, digits = 0;
  while (q[i] >= '0' && q[i] <= '9') { v = v * 10 + (q.charCodeAt(i) - 48); i++; digits++; }
  let a = 0, b = 0;
  if (q[i] === 'n') {
    a = digits ? sign * v : sign; i++;
    while (q[i] === ' ') i++;
    if (q[i] === '+' || q[i] === '-') {
      const s2 = q[i] === '-' ? -1 : 1; i++;
      while (q[i] === ' ') i++;
      let w = 0;
      while (q[i] >= '0' && q[i] <= '9') { w = w * 10 + (q.charCodeAt(i) - 48); i++; }
      b = s2 * w;
    }
  } else b = sign * v;
  while (q[i] === ' ') i++;
  return [a, b, i];
}
function parseCompound(q, i) {
  const out = [];
  if (q[i] === '*') i++;
  else if (i < q.length && ((q.charCodeAt(i) | 32) >= 97 && (q.charCodeAt(i) | 32) <= 122)) {
    const e = identEnd(q, i);
    const t = tagIDs.get(q.slice(i, e));
    out.push({ kind: S_TAG, tag: t === undefined ? -2 : t });
    i = e;
  }
  while (q[i] === '#' || q[i] === '.' || q[i] === '[' || q[i] === ':') {
    const r = parseSimple(q, i); out.push(r[0]); i = r[1];
  }
  return [out, i];
}
function parseSimple(q, i) {
  const c = q[i];
  if (c === '#' || c === '.') {
    const e = identEnd(q, i + 1);
    return [{ kind: c === '#' ? S_ID : S_CLASS, name: q.slice(i + 1, e) }, e];
  }
  if (c === '[') {
    let e = identEnd(q, i + 1);
    const s = { kind: S_ATTR, name: q.slice(i + 1, e), op: 0, val: null };
    i = e;
    if (q[i] === ']') return [s, i + 1];
    const o = q[i];
    if (o === '=') { s.op = 1; i++; } else { s.op = o === '~' ? 2 : o === '|' ? 3 : o === '^' ? 4 : o === '$' ? 5 : 6; i += 2; }
    const qc = q[i]; i++;
    e = q.indexOf(qc, i);
    s.val = q.slice(i, e); i = e + 1;
    while (q[i] === ' ') i++;
    if (q[i] === ']') i++;
    return [s, i];
  }
  const e = identEnd(q, i + 1);
  const nm = q.slice(i + 1, e);
  i = e;
  const simpleKinds = { 'first-child': S_FIRST, 'last-child': S_LAST, 'only-child': S_ONLY, 'empty': S_EMPTY,
    'first-of-type': S_FIRSTT, 'last-of-type': S_LASTT };
  if (nm in simpleKinds) return [{ kind: simpleKinds[nm] }, i];
  if (nm === 'not') {
    const r = parseCompound(q, i + 1);
    i = r[1]; if (q[i] === ')') i++;
    return [{ kind: S_NOT, inner: r[0] }, i];
  }
  const kind = nm === 'nth-child' ? S_NTH : nm === 'nth-last-child' ? S_NTHL : nm === 'nth-of-type' ? S_NTHT : S_NTHLT;
  const r = parseANB(q, i + 1);
  i = r[2]; if (q[i] === ')') i++;
  return [{ kind, a: r[0], b: r[1] }, i];
}
function parseSelector(q) {
  const out = [];
  let i = 0;
  for (;;) {
    const parts = [], combs = [];
    while (q[i] === ' ') i++;
    let r = parseCompound(q, i); parts.push(r[0]); i = r[1];
    for (;;) {
      let j = i;
      while (q[j] === ' ') j++;
      if (j >= q.length || q[j] === ',') { i = j; break; }
      let cb = 0;
      if (q[j] === '>') { cb = 1; j++; } else if (q[j] === '+') { cb = 2; j++; } else if (q[j] === '~') { cb = 3; j++; }
      while (q[j] === ' ') j++;
      combs.push(cb);
      r = parseCompound(q, j); parts.push(r[0]); i = r[1];
    }
    out.push({ parts: parts.reverse(), combs: combs.reverse() });
    if (q[i] === ',') { i++; continue; }
    return out;
  }
}

function attrFind(d, e, nm) {
  const a0 = d.attr0[e], n = d.nattr[e];
  for (let q = 0; q < n; q++) if (d.anames[a0 + q] === nm) return a0 + q;
  return -1;
}
function hasToken(v, w) {
  let i = 0;
  const n = v.length;
  while (i < n) {
    while (i < n && isWS(v.charCodeAt(i))) i++;
    let j = i;
    while (j < n && !isWS(v.charCodeAt(j))) j++;
    if (j - i === w.length && j > i && v.startsWith(w, i)) return true;
    i = j;
  }
  return false;
}
function prevElem(d, e) { let p = d.prev[e]; while (p >= 0 && d.kind[p] !== K_ELEM) p = d.prev[p]; return p; }
function nextElem(d, e) { let p = d.next[e]; while (p >= 0 && d.kind[p] !== K_ELEM) p = d.next[p]; return p; }
function parentElem(d, e) { const p = d.parent[e]; return p >= 0 && d.kind[p] === K_ELEM ? p : -1; }
function nthOK(a, b, i) {
  if (a === 0) return i === b;
  if (a > 0) return i >= b && (i - b) % a === 0;
  return i <= b && (b - i) % (-a) === 0;
}
function typePos(d, e) {
  const t = d.tag[e];
  let before = 0, after = 0;
  for (let s = prevElem(d, e); s >= 0; s = prevElem(d, s)) if (d.tag[s] === t) before++;
  for (let s = nextElem(d, e); s >= 0; s = nextElem(d, s)) if (d.tag[s] === t) after++;
  return [before + 1, before + after + 1];
}
function matchSimple(d, s, e) {
  const p = d.parent[e];
  const cnt = p >= 0 ? d.nelem[p] : 1;
  let r, tp;
  switch (s.kind) {
    case S_TAG: return d.tag[e] === s.tag;
    case S_ID: r = attrFind(d, e, 'id'); return r >= 0 && d.avals[r] === s.name;
    case S_CLASS: r = attrFind(d, e, 'class'); return r >= 0 && hasToken(d.avals[r], s.name);
    case S_ATTR: {
      r = attrFind(d, e, s.name);
      if (r < 0) return false;
      const v = d.avals[r], w = s.val;
      switch (s.op) {
        case 0: return true;
        case 1: return v === w;
        case 2: return w.length > 0 && hasToken(v, w);
        case 3: return v === w || (v.length > w.length && v.startsWith(w) && v.charCodeAt(w.length) === 45);
        case 4: return w.length > 0 && v.startsWith(w);
        case 5: return w.length > 0 && v.endsWith(w);
        default: return w.length > 0 && v.includes(w);
      }
    }
    case S_FIRST: return d.esib[e] === 1;
    case S_LAST: return d.esib[e] === cnt;
    case S_ONLY: return cnt === 1;
    case S_EMPTY:
      for (let c = d.first[e]; c >= 0; c = d.next[c]) if (d.kind[c] === K_ELEM || d.kind[c] === K_TEXT) return false;
      return true;
    case S_FIRSTT: return typePos(d, e)[0] === 1;
    case S_LASTT: tp = typePos(d, e); return tp[0] === tp[1];
    case S_NTH: return nthOK(s.a, s.b, d.esib[e]);
    case S_NTHL: return nthOK(s.a, s.b, cnt - d.esib[e] + 1);
    case S_NTHT: return nthOK(s.a, s.b, typePos(d, e)[0]);
    case S_NTHLT: tp = typePos(d, e); return nthOK(s.a, s.b, tp[1] - tp[0] + 1);
    case S_NOT:
      for (const x of s.inner) if (!matchSimple(d, x, e)) return true;
      return false;
  }
  return false;
}
function matchFrom(d, cx, k, e) {
  for (const s of cx.parts[k]) if (!matchSimple(d, s, e)) return false;
  if (k === cx.parts.length - 1) return true;
  switch (cx.combs[k]) {
    case 0:
      for (let a = parentElem(d, e); a >= 0; a = parentElem(d, a)) if (matchFrom(d, cx, k + 1, a)) return true;
      return false;
    case 1: { const a = parentElem(d, e); return a >= 0 && matchFrom(d, cx, k + 1, a); }
    case 2: { const a = prevElem(d, e); return a >= 0 && matchFrom(d, cx, k + 1, a); }
  }
  for (let a = prevElem(d, e); a >= 0; a = prevElem(d, a)) if (matchFrom(d, cx, k + 1, a)) return true;
  return false;
}
function query(d, sel, lines) {
  let count = 0;
  const idx = [];
  const el = d.elems;
  for (let i = 0; i < el.length; i++) {
    const e = el[i];
    let ok = false;
    for (const cx of sel) if (matchFrom(d, cx, 0, e)) { ok = true; break; }
    if (ok) { if (lines) idx.push(i); count++; }
  }
  if (lines) lines.push(count + ':' + idx.join(','));
  return count;
}

// ---------- sanitizer ----------
function urlSafe(v) {
  const t = v.replace(/[\t\n\r]/g, '');
  let a = 0;
  while (a < t.length && t.charCodeAt(a) <= 32) a++;
  if (a >= t.length || !((t.charCodeAt(a) | 32) >= 97 && (t.charCodeAt(a) | 32) <= 122)) return true;
  let e = a;
  for (; e < t.length; e++) {
    const c = t.charCodeAt(e);
    if (!(((c | 32) >= 97 && (c | 32) <= 122) || (c >= 48 && c <= 57) || c === 43 || c === 45 || c === 46)) break;
  }
  if (e >= t.length || t.charCodeAt(e) !== 58) return true;
  const sch = t.slice(a, e).toLowerCase();
  return sch === 'http' || sch === 'https' || sch === 'mailto';
}
function sanitize(d, o) {
  let cur = d.first[0];
  while (cur >= 0) {
    const k = d.kind[cur];
    if (k === K_ELEM && clsTab[d.tag[cur]] !== 2) {
      const t = d.tag[cur];
      if (clsTab[t] === 1) {
        o.push('<', tagNames[t]);
        for (let q = 0; q < d.nattr[cur]; q++) {
          const a = d.attr0[cur] + q, nm = d.anames[a];
          if (nm.length >= 2 && (nm.charCodeAt(0) | 32) === 111 && (nm.charCodeAt(1) | 32) === 110) continue;
          if (!allowAttrs.has(nm)) continue;
          if (urlAttrs.has(nm) && !urlSafe(d.avals[a])) continue;
          o.push(' ', nm, '="'); esc(o, d.avals[a], true); o.push('"');
        }
        o.push('>');
      }
      if (!voidTab[t] && d.first[cur] >= 0) { cur = d.first[cur]; continue; }
    } else if (k === K_TEXT) esc(o, d.data[cur], false);
    for (;;) {
      if (d.kind[cur] === K_ELEM && clsTab[d.tag[cur]] === 1 && !voidTab[d.tag[cur]]) o.push('</', tagNames[d.tag[cur]], '>');
      if (d.next[cur] >= 0) { cur = d.next[cur]; break; }
      cur = d.parent[cur];
      if (cur <= 0) { cur = -1; break; }
    }
  }
}

function main() {
  const [dir, wl, mode] = process.argv.slice(2);
  const src = fs.readFileSync(dir + '/doc.html', 'utf8');
  const verify = mode === 'verify';
  const now = () => Number(process.hrtime.bigint()) / 1e6;
  const emit = (o) => Buffer.from(o.join(''), 'utf8');
  if (wl === 'parse') {
    if (verify) { const o = []; serialize(parse(src, false), o); fs.writeFileSync(dir + '/node-parse.out', emit(o)); return; }
    parse(src, false);
    const t0 = now(); let acc = 0;
    for (let r = 0; r < 5; r++) acc += parse(src, false).n;
    if (acc > 0) console.log(((now() - t0) / 5).toFixed(3));
  } else if (wl === 'query') {
    const d = parse(src, false);
    const sels = fs.readFileSync(dir + '/queries.txt', 'utf8').replace(/\n+$/, '').split('\n').map(parseSelector);
    if (verify) { const lines = []; for (const s of sels) query(d, s, lines); fs.writeFileSync(dir + '/node-query.out', lines.join('\n')); return; }
    let acc = 0;
    for (const s of sels) acc += query(d, s, null);
    const t0 = now();
    for (let r = 0; r < 3; r++) for (const s of sels) acc += query(d, s, null);
    if (acc > 0) console.log(((now() - t0) / 3).toFixed(3));
  } else {
    if (verify) { const o = []; sanitize(parse(src, true), o); fs.writeFileSync(dir + '/node-sanitize.out', emit(o)); return; }
    let o = []; sanitize(parse(src, true), o); emit(o);
    const t0 = now(); let acc = 0;
    for (let r = 0; r < 5; r++) { o = []; sanitize(parse(src, true), o); acc += emit(o).length; }
    if (acc > 0) console.log(((now() - t0) / 5).toFixed(3));
  }
}
main();
