'use strict';
// Node.js GraphQL October 2021 parser + 12-rule validator + graphql-js canonical printer comparator (stdlib only).
const fs = require('fs');
const path = require('path');

const IS_NAME_START = new Uint8Array(256);
const IS_NAME_CONT = new Uint8Array(256);
for (let c = 65; c <= 90; c++) { IS_NAME_START[c] = 1; IS_NAME_CONT[c] = 1; }
for (let c = 97; c <= 122; c++) { IS_NAME_START[c] = 1; IS_NAME_CONT[c] = 1; }
IS_NAME_START[95] = 1; IS_NAME_CONT[95] = 1;
for (let c = 48; c <= 57; c++) IS_NAME_CONT[c] = 1;

function parseGraphQL(s) {
  const n = s.length;
  let pos = 0;

  function skipIgnored() {
    while (pos < n) {
      const c = s.charCodeAt(pos);
      if (c === 32 || c === 9 || c === 10 || c === 13 || c === 44 || c === 0xfeff) { pos++; continue; }
      if (c === 35) {
        pos++;
        while (pos < n && s.charCodeAt(pos) !== 10 && s.charCodeAt(pos) !== 13) pos++;
        continue;
      }
      break;
    }
  }
  function peek() { return pos < n ? s.charCodeAt(pos) : -1; }
  function kw(w) {
    if (!s.startsWith(w, pos)) return false;
    const e = pos + w.length;
    return e >= n || !IS_NAME_CONT[s.charCodeAt(e)];
  }
  function expectByte(b) {
    if (peek() !== b) throw new Error(`Expected ${String.fromCharCode(b)} at ${pos}`);
    pos++; skipIgnored();
  }
  function expectKw(w) {
    if (!kw(w)) throw new Error(`Expected ${w} at ${pos}`);
    pos += w.length; skipIgnored();
  }
  function pName() {
    const start = pos;
    if (pos >= n || !IS_NAME_START[s.charCodeAt(pos)]) throw new Error(`Expected Name at ${pos}`);
    pos++;
    while (pos < n && IS_NAME_CONT[s.charCodeAt(pos)]) pos++;
    const out = s.slice(start, pos);
    skipIgnored();
    return out;
  }
  function pString() {
    if (s.startsWith('"""', pos)) {
      pos += 3;
      const start = pos;
      let hasEsc = false;
      while (pos < n) {
        if (s.startsWith('\\"""', pos)) { hasEsc = true; pos += 4; continue; }
        if (s.startsWith('"""', pos)) break;
        pos++;
      }
      if (!s.startsWith('"""', pos)) throw new Error('Unterminated block string');
      let raw = s.slice(start, pos);
      pos += 3; skipIgnored();
      if (hasEsc) raw = raw.replace(/\\"""/g, '"""');
      const lines = raw.split(/\r\n|\r|\n/);
      let cmin = Infinity;
      for (let i = 1; i < lines.length; i++) {
        let ind = 0;
        while (ind < lines[i].length && (lines[i][ind] === ' ' || lines[i][ind] === '\t')) ind++;
        if (ind < lines[i].length && ind < cmin) cmin = ind;
      }
      if (cmin !== Infinity) {
        for (let i = 1; i < lines.length; i++) lines[i] = lines[i].slice(cmin);
      }
      let f = 0, l = lines.length - 1;
      while (f <= l && /^[ \t]*$/.test(lines[f])) f++;
      while (l >= f && /^[ \t]*$/.test(lines[l])) l--;
      return { k: 'str', v: f > l ? '' : lines.slice(f, l + 1).join('\n'), block: true };
    }
    pos++;
    let out = '';
    const start = pos;
    let esc = false;
    while (pos < n) {
      const c = s.charCodeAt(pos);
      if (c === 34) break;
      if (c === 92) { esc = true; pos += 2; continue; }
      pos++;
    }
    if (pos >= n) throw new Error('Unterminated string');
    if (!esc) { out = s.slice(start, pos); }
    else { out = JSON.parse(s.slice(start - 1, pos + 1)); }
    pos++; skipIgnored();
    return { k: 'str', v: out, block: false };
  }
  function pNumber() {
    const start = pos;
    if (s.charCodeAt(pos) === 45) pos++;
    while (pos < n && s.charCodeAt(pos) >= 48 && s.charCodeAt(pos) <= 57) pos++;
    let fl = false;
    if (pos < n && s.charCodeAt(pos) === 46) {
      fl = true; pos++;
      while (pos < n && s.charCodeAt(pos) >= 48 && s.charCodeAt(pos) <= 57) pos++;
    }
    if (pos < n && (s.charCodeAt(pos) === 101 || s.charCodeAt(pos) === 69)) {
      fl = true; pos++;
      if (pos < n && (s.charCodeAt(pos) === 43 || s.charCodeAt(pos) === 45)) pos++;
      while (pos < n && s.charCodeAt(pos) >= 48 && s.charCodeAt(pos) <= 57) pos++;
    }
    const raw = s.slice(start, pos);
    skipIgnored();
    return { k: fl ? 'float' : 'int', v: raw };
  }
  function pValue(isConst) {
    const c = peek();
    if (c === 91) {
      pos++; skipIgnored();
      const items = [];
      while (peek() !== 93) items.push(pValue(isConst));
      pos++; skipIgnored();
      return { k: 'list', items };
    }
    if (c === 123) {
      pos++; skipIgnored();
      const fields = [];
      while (peek() !== 125) {
        const name = pName();
        expectByte(58);
        fields.push({ name, value: pValue(isConst) });
      }
      pos++; skipIgnored();
      return { k: 'obj', fields };
    }
    if (c === 36) {
      if (isConst) throw new Error('var in const');
      pos++; skipIgnored();
      return { k: 'var', name: pName() };
    }
    if (c === 34) return pString();
    if (c === 45 || (c >= 48 && c <= 57)) return pNumber();
    if (c >= 0 && IS_NAME_START[c]) {
      const name = pName();
      if (name === 'true') return { k: 'bool', v: true };
      if (name === 'false') return { k: 'bool', v: false };
      if (name === 'null') return { k: 'null' };
      return { k: 'enum', name };
    }
    throw new Error(`Unexpected char at ${pos}`);
  }
  function pArgs(isConst) {
    if (peek() !== 40) return [];
    pos++; skipIgnored();
    const args = [];
    do {
      const name = pName();
      expectByte(58);
      args.push({ name, value: pValue(isConst) });
    } while (peek() !== 41);
    pos++; skipIgnored();
    return args;
  }
  function pDirs(isConst) {
    const dirs = [];
    while (peek() === 64) {
      pos++; skipIgnored();
      const name = pName();
      dirs.push({ name, args: pArgs(isConst) });
    }
    return dirs;
  }
  function pType() {
    let t;
    if (peek() === 91) {
      pos++; skipIgnored();
      t = { k: 'list', of: pType() };
      expectByte(93);
    } else {
      t = { k: 'named', name: pName() };
    }
    if (peek() === 33) { pos++; skipIgnored(); t = { k: 'nn', of: t }; }
    return t;
  }
  function pSelSet() {
    expectByte(123);
    const sels = [];
    do {
      if (s.startsWith('...', pos)) {
        pos += 3; skipIgnored();
        if (kw('on')) {
          pos += 2; skipIgnored();
          const on = pName();
          const dirs = pDirs(false);
          sels.push({ k: 'inline', on, dirs, sub: pSelSet() });
        } else if (peek() >= 0 && IS_NAME_START[peek()]) {
          const name = pName();
          sels.push({ k: 'spread', name, dirs: pDirs(false) });
        } else {
          const dirs = pDirs(false);
          sels.push({ k: 'inline', on: '', dirs, sub: pSelSet() });
        }
      } else {
        const n1 = pName();
        let alias = '', name = n1;
        if (peek() === 58) { pos++; skipIgnored(); alias = n1; name = pName(); }
        const args = pArgs(false);
        const dirs = pDirs(false);
        const sub = peek() === 123 ? pSelSet() : null;
        sels.push({ k: 'field', alias, name, args, dirs, sub });
      }
    } while (peek() !== 125);
    pos++; skipIgnored();
    return sels;
  }
  function pVarDefs() {
    if (peek() !== 40) return [];
    pos++; skipIgnored();
    const vars = [];
    do {
      expectByte(36);
      const name = pName();
      expectByte(58);
      const type = pType();
      let defVal = null;
      if (peek() === 61) { pos++; skipIgnored(); defVal = pValue(true); }
      vars.push({ name, type, defVal, dirs: pDirs(true) });
    } while (peek() !== 41);
    pos++; skipIgnored();
    return vars;
  }
  function pDesc() { return peek() === 34 ? pString() : null; }
  function pInputBlock(openB, closeB) {
    if (peek() !== openB) return [];
    pos++; skipIgnored();
    const items = [];
    do {
      const desc = pDesc();
      const name = pName();
      expectByte(58);
      const type = pType();
      let defVal = null;
      if (peek() === 61) { pos++; skipIgnored(); defVal = pValue(true); }
      items.push({ desc, name, type, defVal, dirs: pDirs(true) });
    } while (peek() !== closeB);
    pos++; skipIgnored();
    return items;
  }
  function pDelimited(delim) {
    if (peek() === delim) { pos++; skipIgnored(); }
    const out = [pName()];
    while (peek() === delim) { pos++; skipIgnored(); out.push(pName()); }
    return out;
  }
  function pDef() {
    if (peek() === 123) return { k: 'op', op: 'query', name: '', vars: [], dirs: [], sel: pSelSet() };
    const desc = pDesc();
    let ext = false;
    if (!desc && kw('extend')) { ext = true; pos += 6; skipIgnored(); }
    if (!desc && !ext && (kw('query') || kw('mutation') || kw('subscription'))) {
      const op = pName();
      const name = (peek() >= 0 && IS_NAME_START[peek()]) ? pName() : '';
      const vars = pVarDefs();
      const dirs = pDirs(false);
      return { k: 'op', op, name, vars, dirs, sel: pSelSet() };
    }
    if (!desc && !ext && kw('fragment')) {
      pos += 8; skipIgnored();
      const name = pName();
      expectKw('on');
      const on = pName();
      const dirs = pDirs(false);
      return { k: 'frag', name, on, dirs, sel: pSelSet() };
    }
    if (kw('schema')) {
      pos += 6; skipIgnored();
      const dirs = pDirs(true);
      const ops = [];
      if (peek() === 123) {
        pos++; skipIgnored();
        do { const op = pName(); expectByte(58); ops.push({ op, type: pName() }); } while (peek() !== 125);
        pos++; skipIgnored();
      }
      return { k: 'schema', ext, desc, dirs, ops };
    }
    if (kw('scalar')) {
      pos += 6; skipIgnored();
      return { k: 'scalar', ext, desc, name: pName(), dirs: pDirs(true) };
    }
    if (kw('type') || kw('interface')) {
      const iface = kw('interface');
      pos += iface ? 9 : 4; skipIgnored();
      const name = pName();
      let ifs = [];
      if (kw('implements')) { pos += 10; skipIgnored(); ifs = pDelimited(38); }
      const dirs = pDirs(true);
      const fields = [];
      if (peek() === 123) {
        pos++; skipIgnored();
        do {
          const fdesc = pDesc();
          const fname = pName();
          const args = pInputBlock(40, 41);
          expectByte(58);
          const type = pType();
          fields.push({ desc: fdesc, name: fname, args, type, dirs: pDirs(true) });
        } while (peek() !== 125);
        pos++; skipIgnored();
      }
      return { k: 'obj', ext, iface, desc, name, ifs, dirs, fields };
    }
    if (kw('union')) {
      pos += 5; skipIgnored();
      const name = pName();
      const dirs = pDirs(true);
      let types = [];
      if (peek() === 61) { pos++; skipIgnored(); types = pDelimited(124); }
      return { k: 'union', ext, desc, name, dirs, types };
    }
    if (kw('enum')) {
      pos += 4; skipIgnored();
      const name = pName();
      const dirs = pDirs(true);
      const vals = [];
      if (peek() === 123) {
        pos++; skipIgnored();
        do { vals.push({ desc: pDesc(), name: pName(), dirs: pDirs(true) }); } while (peek() !== 125);
        pos++; skipIgnored();
      }
      return { k: 'enum', ext, desc, name, dirs, vals };
    }
    if (kw('input')) {
      pos += 5; skipIgnored();
      const name = pName();
      const dirs = pDirs(true);
      return { k: 'input', ext, desc, name, dirs, fields: pInputBlock(123, 125) };
    }
    if (kw('directive')) {
      pos += 9; skipIgnored();
      expectByte(64);
      const name = pName();
      const args = pInputBlock(40, 41);
      let rep = false;
      if (kw('repeatable')) { rep = true; pos += 10; skipIgnored(); }
      expectKw('on');
      return { k: 'dir', desc, name, args, rep, locs: pDelimited(124) };
    }
    throw new Error(`Unexpected definition at ${pos}: ${s.slice(pos, pos + 20)}`);
  }

  skipIgnored();
  const defs = [];
  while (pos < n) defs.push(pDef());
  return defs;
}

function validateGraphQL(defs) {
  let errCount = 0;
  const frags = new Map();
  const opNames = new Set();
  const fragNames = new Set();
  const uniqDirs = new Map([['include', true], ['skip', true], ['deprecated', true], ['specifiedBy', true]]);
  let opCount = 0;

  function collectUsesAndSpreads(sels, uses, spreads) {
    const stack = [sels];
    while (stack.length > 0) {
      const cur = stack.pop();
      for (let i = 0; i < cur.length; i++) {
        const s = cur[i];
        if (s.k === 'spread') {
          spreads.push(s.name);
          collectDirsUses(s.dirs, uses);
        } else if (s.k === 'field') {
          collectArgsUses(s.args, uses);
          collectDirsUses(s.dirs, uses);
          if (s.sub) stack.push(s.sub);
        } else {
          collectDirsUses(s.dirs, uses);
          stack.push(s.sub);
        }
      }
    }
  }
  function collectValUses(v, uses) {
    if (v.k === 'var') uses.push(v.name);
    else if (v.k === 'list') for (let i = 0; i < v.items.length; i++) collectValUses(v.items[i], uses);
    else if (v.k === 'obj') for (let i = 0; i < v.fields.length; i++) collectValUses(v.fields[i].value, uses);
  }
  function collectArgsUses(args, uses) {
    for (let i = 0; i < args.length; i++) collectValUses(args[i].value, uses);
  }
  function collectDirsUses(dirs, uses) {
    for (let i = 0; i < dirs.length; i++) collectArgsUses(dirs[i].args, uses);
  }

  for (const d of defs) {
    if (d.k === 'dir') uniqDirs.set(d.name, !d.rep);
    else if (d.k === 'op') {
      opCount++;
      if (d.name) { if (opNames.has(d.name)) errCount++; else opNames.add(d.name); }
    } else if (d.k === 'frag') {
      if (fragNames.has(d.name)) errCount++; else fragNames.add(d.name);
      const uses = [], spreads = [];
      collectDirsUses(d.dirs, uses);
      collectUsesAndSpreads(d.sel, uses, spreads);
      frags.set(d.name, { uses, spreads });
    }
  }
  if (opCount > 1) {
    for (const d of defs) if (d.k === 'op' && !d.name) errCount++;
  }
  const usedFrags = new Set();
  for (const d of defs) {
    if (d.k === 'op') {
      const ownUses = [], spreads = [];
      collectDirsUses(d.dirs, ownUses);
      collectUsesAndSpreads(d.sel, ownUses, spreads);
      const seen = new Set();
      const st = spreads.slice();
      while (st.length > 0) {
        const f = st.pop();
        if (seen.has(f)) continue;
        seen.add(f);
        usedFrags.add(f);
        const fi = frags.get(f);
        if (fi) {
          for (const u of fi.uses) ownUses.push(u);
          for (const sp of fi.spreads) st.push(sp);
        }
      }
      const varMap = new Map();
      for (const v of d.vars) varMap.set(v.name, (varMap.get(v.name) || 0) + 1);
      for (const c of varMap.values()) if (c > 1) errCount++;
      for (const u of ownUses) if (!varMap.has(u)) errCount++;
      const usedSet = new Set(ownUses);
      for (const v of d.vars) if (!usedSet.has(v.name)) errCount++;
    }
  }
  // KnownFragmentNames + NoUnusedFragments + NoFragmentCycles
  for (const d of defs) {
    if (d.k === 'op' || d.k === 'frag') {
      const sp = [];
      collectUsesAndSpreads(d.sel, [], sp);
      for (const f of sp) if (!frags.has(f)) errCount++;
    }
    if (d.k === 'frag' && !usedFrags.has(d.name)) errCount++;
  }
  const state = new Map();
  for (const [name] of frags) {
    if (state.get(name)) continue;
    const st = [[name, frags.get(name).spreads, 0]];
    state.set(name, 1);
    while (st.length > 0) {
      const top = st[st.length - 1];
      if (top[2] >= top[1].length) { state.set(top[0], 2); st.pop(); continue; }
      const nxt = top[1][top[2]++];
      const k = state.get(nxt) || 0;
      if (k === 1) errCount++;
      else if (k === 0 && frags.has(nxt)) { state.set(nxt, 1); st.push([nxt, frags.get(nxt).spreads, 0]); }
    }
  }
  // UniqueArgumentNames, UniqueInputFieldNames, UniqueDirectivesPerLocation
  const groups = new Map();
  function checkVal(v) {
    if (v.k === 'list') for (const x of v.items) checkVal(x);
    else if (v.k === 'obj') {
      if (v.fields.length > 1) {
        const s = new Set();
        for (const f of v.fields) { if (s.has(f.name)) errCount++; else s.add(f.name); }
      }
      for (const f of v.fields) checkVal(f.value);
    }
  }
  function checkArgs(args) {
    if (args.length > 1) {
      const c = new Map();
      for (const a of args) c.set(a.name, (c.get(a.name) || 0) + 1);
      for (const v of c.values()) if (v > 1) errCount++;
    }
    for (const a of args) checkVal(a.value);
  }
  function checkDirs(dirs, key) {
    if (dirs.length === 0) return;
    let seen = key ? groups.get(key) : null;
    if (!seen) { seen = new Set(); if (key) groups.set(key, seen); }
    for (const d of dirs) {
      if (uniqDirs.get(d.name)) { if (seen.has(d.name)) errCount++; else seen.add(d.name); }
      checkArgs(d.args);
    }
  }
  function checkSels(sels) {
    for (const s of sels) {
      if (s.k === 'field') { checkArgs(s.args); checkDirs(s.dirs, ''); if (s.sub) checkSels(s.sub); }
      else if (s.k === 'spread') checkDirs(s.dirs, '');
      else { checkDirs(s.dirs, ''); checkSels(s.sub); }
    }
  }
  for (const d of defs) {
    if (d.k === 'op') {
      for (const v of d.vars) { if (v.defVal) checkVal(v.defVal); checkDirs(v.dirs, ''); }
      checkDirs(d.dirs, ''); checkSels(d.sel);
    } else if (d.k === 'frag') { checkDirs(d.dirs, ''); checkSels(d.sel); }
    else if (d.k === 'schema') checkDirs(d.dirs, '!schema');
    else if (d.k === 'scalar' || d.k === 'union') checkDirs(d.dirs, d.name);
    else if (d.k === 'obj') {
      checkDirs(d.dirs, d.name);
      for (const f of d.fields) {
        checkDirs(f.dirs, '');
        for (const a of f.args) { if (a.defVal) checkVal(a.defVal); checkDirs(a.dirs, ''); }
      }
    } else if (d.k === 'enum') {
      checkDirs(d.dirs, d.name);
      for (const v of d.vals) checkDirs(v.dirs, '');
    } else if (d.k === 'input') {
      checkDirs(d.dirs, d.name);
      for (const f of d.fields) { if (f.defVal) checkVal(f.defVal); checkDirs(f.dirs, ''); }
    } else if (d.k === 'dir') {
      for (const a of d.args) { if (a.defVal) checkVal(a.defVal); checkDirs(a.dirs, ''); }
    }
  }
  return errCount;
}

function printGraphQL(defs) {
  function indent(lvl) { return '  '.repeat(lvl); }
  function pBlockStr(v, lvl) {
    const escaped = v.replace(/"""/g, '\\"""');
    const lines = escaped.split('\n');
    const single = lines.length === 1;
    const leadOk = !single && lines.slice(1).every((l) => l.length === 0 || l[0] === ' ' || l[0] === '\t');
    const last = escaped.length > 0 ? escaped[escaped.length - 1] : '';
    const forceTrail = (last === '"' && !escaped.endsWith('\\"""')) || last === '\\';
    const multi = !single || v.length > 70 || forceTrail || leadOk || escaped.endsWith('\\"""');
    const skipLead = single && (v[0] === ' ' || v[0] === '\t');
    const lead = (multi && !skipLead) || leadOk;
    const trail = multi || forceTrail;
    const pad = '\n' + indent(lvl);
    return '"""' + (lead ? pad : '') + lines.join(pad) + (trail ? pad : '') + '"""';
  }
  function pStr(v) { return JSON.stringify(v); }
  function pVal(v, lvl) {
    switch (v.k) {
      case 'var': return '$' + v.name;
      case 'int': case 'float': return v.v;
      case 'str': return v.block ? pBlockStr(v.v, lvl) : pStr(v.v);
      case 'bool': return v.v ? 'true' : 'false';
      case 'null': return 'null';
      case 'enum': return v.name;
      case 'list': return '[' + v.items.map((x) => pVal(x, lvl)).join(', ') + ']';
      case 'obj': return '{' + v.fields.map((f) => f.name + ': ' + pVal(f.value, lvl)).join(', ') + '}';
    }
  }
  function pType(t) {
    if (t.k === 'named') return t.name;
    if (t.k === 'list') return '[' + pType(t.of) + ']';
    return pType(t.of) + '!';
  }
  function pDirs(dirs, lvl) {
    if (dirs.length === 0) return '';
    return ' ' + dirs.map((d) => '@' + d.name + (d.args.length ? '(' + d.args.map((a) => a.name + ': ' + pVal(a.value, lvl)).join(', ') + ')' : '')).join(' ');
  }
  function pDesc(d, lvl) {
    if (!d) return '';
    return (d.block ? pBlockStr(d.v, lvl) : pStr(d.v)) + '\n' + indent(lvl);
  }
  function pInput(a, lvl) {
    return pDesc(a.desc, lvl) + a.name + ': ' + pType(a.type) + (a.defVal ? ' = ' + pVal(a.defVal, lvl) : '') + pDirs(a.dirs, lvl);
  }
  function pArgDefs(args, lvl) {
    if (args.length === 0) return '';
    const multi = args.some((a) => a.desc || (a.defVal && pVal(a.defVal, 0).includes('\n')) || pDirs(a.dirs, 0).includes('\n'));
    if (multi) return '(\n' + args.map((a) => indent(lvl + 1) + pInput(a, lvl + 1)).join('\n') + '\n' + indent(lvl) + ')';
    return '(' + args.map((a) => pInput(a, lvl)).join(', ') + ')';
  }
  function pSelSet(sels, lvl) {
    const pad = indent(lvl + 1);
    return '{\n' + sels.map((s) => {
      if (s.k === 'spread') return pad + '...' + s.name + pDirs(s.dirs, lvl + 1);
      if (s.k === 'inline') return pad + '...' + (s.on ? ' on ' + s.on : '') + pDirs(s.dirs, lvl + 1) + ' ' + pSelSet(s.sub, lvl + 1);
      const head = (s.alias ? s.alias + ': ' : '') + s.name;
      let aStr = '';
      if (s.args.length) {
        const oneLine = '(' + s.args.map((a) => a.name + ': ' + pVal(a.value, lvl + 1)).join(', ') + ')';
        if (head.length + oneLine.length > 80) {
          aStr = '(\n' + s.args.map((a) => indent(lvl + 2) + a.name + ': ' + pVal(a.value, lvl + 2)).join('\n') + '\n' + pad + ')';
        } else aStr = oneLine;
      }
      return pad + head + aStr + pDirs(s.dirs, lvl + 1) + (s.sub ? ' ' + pSelSet(s.sub, lvl + 1) : '');
    }).join('\n') + '\n' + indent(lvl) + '}';
  }
  function pDef(d, afterOpen) {
    if (d.k === 'op') {
      if (d.op === 'query' && !d.name && d.vars.length === 0 && d.dirs.length === 0 && !afterOpen) return pSelSet(d.sel, 0);
      const vStr = d.vars.length ? '(' + d.vars.map((v) => '$' + v.name + ': ' + pType(v.type) + (v.defVal ? ' = ' + pVal(v.defVal, 0) : '') + pDirs(v.dirs, 0)).join(', ') + ')' : '';
      return d.op + (d.name || vStr ? ' ' + d.name + vStr : '') + pDirs(d.dirs, 0) + ' ' + pSelSet(d.sel, 0);
    }
    if (d.k === 'frag') return 'fragment ' + d.name + ' on ' + d.on + pDirs(d.dirs, 0) + ' ' + pSelSet(d.sel, 0);
    if (d.k === 'schema') {
      return pDesc(d.desc, 0) + (d.ext ? 'extend schema' : 'schema') + pDirs(d.dirs, 0) +
        (d.ops.length ? ' {\n' + d.ops.map((o) => '  ' + o.op + ': ' + o.type).join('\n') + '\n}' : '');
    }
    if (d.k === 'scalar') return pDesc(d.desc, 0) + (d.ext ? 'extend scalar ' : 'scalar ') + d.name + pDirs(d.dirs, 0);
    if (d.k === 'obj') {
      const kw = (d.ext ? 'extend ' : '') + (d.iface ? 'interface ' : 'type ');
      return pDesc(d.desc, 0) + kw + d.name + (d.ifs.length ? ' implements ' + d.ifs.join(' & ') : '') + pDirs(d.dirs, 0) +
        (d.fields.length ? ' {\n' + d.fields.map((f) => '  ' + pDesc(f.desc, 1) + f.name + pArgDefs(f.args, 1) + ': ' + pType(f.type) + pDirs(f.dirs, 1)).join('\n') + '\n}' : '');
    }
    if (d.k === 'union') return pDesc(d.desc, 0) + (d.ext ? 'extend union ' : 'union ') + d.name + pDirs(d.dirs, 0) + (d.types.length ? ' = ' + d.types.join(' | ') : '');
    if (d.k === 'enum') return pDesc(d.desc, 0) + (d.ext ? 'extend enum ' : 'enum ') + d.name + pDirs(d.dirs, 0) +
      (d.vals.length ? ' {\n' + d.vals.map((v) => '  ' + pDesc(v.desc, 1) + v.name + pDirs(v.dirs, 1)).join('\n') + '\n}' : '');
    if (d.k === 'input') return pDesc(d.desc, 0) + (d.ext ? 'extend input ' : 'input ') + d.name + pDirs(d.dirs, 0) +
      (d.fields.length ? ' {\n' + d.fields.map((f) => '  ' + pInput(f, 1)).join('\n') + '\n}' : '');
    return pDesc(d.desc, 0) + 'directive @' + d.name + pArgDefs(d.args, 0) + (d.rep ? ' repeatable' : '') + ' on ' + d.locs.join(' | ');
  }
  const parts = [];
  let prevOpen = false;
  for (const d of defs) {
    parts.push(pDef(d, prevOpen));
    prevOpen = (d.k === 'schema' && d.ops.length === 0) || (d.k === 'obj' && d.fields.length === 0) ||
               (d.k === 'enum' && d.vals.length === 0) || (d.k === 'input' && d.fields.length === 0);
  }
  return parts.join('\n\n');
}

function emitResult(str, verifyPath) {
  const buf = Buffer.from(str, 'utf8');
  if (verifyPath) { fs.writeFileSync(verifyPath, buf); return; }
  const n = buf.length;
  const sample = Buffer.alloc(64);
  for (let i = 0; i < 64; i++) sample[i] = buf[Math.floor((i * (n - 1)) / 63)];
  process.stdout.write(`${n}:${sample.toString('hex')}\n`);
}

function main() {
  if (process.argv.length < 4 || process.argv[2] !== 'graphql') {
    process.stderr.write('usage: bench_graphql.js graphql DIR [VERIFY_PATH]\n');
    process.exit(1);
  }
  const bundle = fs.readFileSync(path.join(process.argv[3], 'graphql.txt'), 'utf8');
  const docs = bundle.split('\x1e');
  const out = [];
  for (let i = 0; i < docs.length; i++) {
    const ast = parseGraphQL(docs[i]);
    const errs = validateGraphQL(ast);
    out.push(String(errs), printGraphQL(ast));
  }
  emitResult(out.join('\n') + '\n', process.argv[4]);
}

main();
