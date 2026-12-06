'use strict';
// Node.js comparator for bench/json_web: standard library only (JSON, crypto, Buffer, RegExp).
// Usage: node baseline.js WORK INPUT [VERIFY_FILE]
const fs = require('fs');
const crypto = require('crypto');

const NOW = 1767226000;

// 64 evenly spaced output bytes, the same signature every arm prints.
function signature(buf) {
  let acc = 0;
  const n = buf.length;
  if (n === 0) return 0;
  for (let i = 0; i < 64; i++) acc = (acc * 33 + buf[Math.floor((i * (n - 1)) / 63)]) % 2147483648;
  return acc;
}

function jsonRoundtrip(text) {
  return JSON.stringify(JSON.parse(text));
}

function keepLog(r) {
  const s = r.http && typeof r.http.status === 'number' ? r.http.status : 0;
  return r.level === 'warn' || r.level === 'error' || s >= 500 || (typeof r.latency_ms === 'number' && r.latency_ms >= 950.0);
}

function jsonlFilter(text) {
  const out = [];
  let pos = 0;
  while (pos < text.length) {
    let nl = text.indexOf('\n', pos);
    if (nl < 0) nl = text.length;
    if (nl > pos) {
      const rec = JSON.parse(text.slice(pos, nl));
      if (keepLog(rec)) out.push(JSON.stringify(rec));
    }
    pos = nl + 1;
  }
  return out.length ? out.join('\n') + '\n' : '';
}

const VERSION_MSG = 'invalid or missing jsonrpc version (expected "2.0")';

function rpcError(id, code, message) {
  return JSON.stringify({ jsonrpc: '2.0', id, error: { code, message } });
}

// Mirrors exp.jsonrpc frame validation for the shapes the fixture contains, then the handler.
function rpcOne(frame) {
  if (frame === null || typeof frame !== 'object' || Array.isArray(frame))
    return rpcError(null, -32600, 'JSON-RPC frame must be a JSON object');
  const hasId = Object.prototype.hasOwnProperty.call(frame, 'id');
  const id = hasId ? frame.id : null;
  const idOk = id === null || typeof id === 'string' || (typeof id === 'number' && Number.isFinite(id));
  const safeId = idOk ? id : null;
  if (frame.jsonrpc !== '2.0') return rpcError(safeId, -32600, VERSION_MSG);
  if (!idOk) return rpcError(null, -32600, 'invalid id type (expected number, string, or null)');
  if (typeof frame.method !== 'string') return rpcError(safeId, -32600, 'method must be a string');
  const p = frame.params;
  let reply;
  switch (frame.method) {
    case 'sum': reply = { jsonrpc: '2.0', id: safeId, result: p.reduce((a, b) => a + b, 0) }; break;
    case 'echo': reply = { jsonrpc: '2.0', id: safeId, result: p }; break;
    case 'lower': reply = { jsonrpc: '2.0', id: safeId, result: p[0].toLowerCase() }; break;
    case 'log': return null;
    default: reply = { jsonrpc: '2.0', id: safeId, error: { code: -32601, message: 'Method not found' } };
  }
  return hasId ? JSON.stringify(reply) : null;
}

function rpcLines(text) {
  const out = [];
  let pos = 0;
  while (pos < text.length) {
    let nl = text.indexOf('\n', pos);
    if (nl < 0) nl = text.length;
    const v = JSON.parse(text.slice(pos, nl));
    if (Array.isArray(v)) {
      const rs = [];
      for (const item of v) { const r = rpcOne(item); if (r !== null) rs.push(r); }
      if (rs.length) out.push('[' + rs.join(',') + ']');
    } else {
      const r = rpcOne(v);
      if (r !== null) out.push(r);
    }
    pos = nl + 1;
  }
  return out.length ? out.join('\n') + '\n' : '';
}

// WHATWG SSE over LF-terminated lines, then OpenAI delta and tool-call accumulation.
function sseAccumulate(text) {
  const content = [];
  const calls = new Map();
  let data = null;
  let done = false;
  let pos = 0;
  const dispatch = (d) => {
    if (done) return;
    if (d.trim() === '[DONE]') { done = true; return; }
    const obj = JSON.parse(d);
    for (const ch of obj.choices || []) {
      const delta = ch.delta;
      if (!delta) continue;
      if (typeof delta.content === 'string') content.push(delta.content);
      for (const tc of delta.tool_calls || []) {
        const idx = tc.index == null ? 0 : tc.index;
        let slot = calls.get(idx);
        if (!slot) { slot = { id: '', type: 'function', name: '', args: '' }; calls.set(idx, slot); }
        if (tc.id) slot.id = tc.id;
        if (tc.type) slot.type = tc.type;
        if (tc.function) {
          if (tc.function.name) slot.name += tc.function.name;
          if (tc.function.arguments) slot.args += tc.function.arguments;
        }
      }
    }
  };
  while (pos < text.length) {
    let nl = text.indexOf('\n', pos);
    if (nl < 0) break;
    const line = text.slice(pos, nl);
    pos = nl + 1;
    if (line.length === 0) { if (data !== null) { dispatch(data); data = null; } continue; }
    if (line.charCodeAt(0) === 58) continue;
    const c = line.indexOf(':');
    const field = c < 0 ? line : line.slice(0, c);
    let val = c < 0 ? '' : line.slice(c + 1);
    if (val.charCodeAt(0) === 32) val = val.slice(1);
    if (field === 'data') data = data === null ? val : data + '\n' + val;
  }
  if (!done) throw new Error('missing [DONE]');
  const tools = [...calls.keys()].sort((a, b) => a - b).map((i) => {
    const s = calls.get(i);
    return { arguments: s.args, function: { arguments: s.args, name: s.name }, id: s.id, index: i, name: s.name, type: s.type };
  });
  return JSON.stringify({ content: content.join(''), tool_calls: tools });
}

function b64u(buf) { return buf.toString('base64url'); }

function dateOk(v) { return typeof v === 'number' && Math.abs(v) < 9007199254740992; }

// Registered-claim shape checks shared by signing and verification.
function claimsOk(c) {
  if (c === null || typeof c !== 'object' || Array.isArray(c)) return false;
  if ('iss' in c && typeof c.iss !== 'string') return false;
  if ('sub' in c && typeof c.sub !== 'string') return false;
  if ('aud' in c && typeof c.aud !== 'string' && !(Array.isArray(c.aud) && c.aud.every((x) => typeof x === 'string'))) return false;
  for (const k of ['exp', 'nbf', 'iat']) if (k in c && !dateOk(c[k])) return false;
  return true;
}

function jwtRun(text, eddsa) {
  const lines = text.split('\n');
  const keyHex = eddsa ? lines[1] : lines[0];
  const key = Buffer.from(keyHex, 'hex');
  const claims = lines.slice(2, eddsa ? 1002 : 20002).filter((l) => l.length > 0);
  const header = b64u(Buffer.from(eddsa ? '{"alg":"EdDSA","typ":"JWT"}' : '{"alg":"HS256","typ":"JWT"}'));
  let priv = null;
  let pub = null;
  if (eddsa) {
    priv = crypto.createPrivateKey({ key: Buffer.concat([Buffer.from('302e020100300506032b657004220420', 'hex'), key]), format: 'der', type: 'pkcs8' });
    pub = crypto.createPublicKey(priv);
  }
  const sign = (input) => (eddsa ? crypto.sign(null, Buffer.from(input), priv) : crypto.createHmac('sha256', key).update(input).digest());
  const out = [];
  let ok = 0;
  for (const c of claims) {
    if (!claimsOk(JSON.parse(c))) throw new Error('bad claims');
    const input = header + '.' + b64u(Buffer.from(c));
    const token = input + '.' + b64u(sign(input));
    out.push(token);
    const parts = token.split('.');
    if (parts.length !== 3) throw new Error('segments');
    const hdr = JSON.parse(Buffer.from(parts[0], 'base64url').toString());
    if (hdr.alg !== (eddsa ? 'EdDSA' : 'HS256') || 'crit' in hdr || 'b64' in hdr) throw new Error('header');
    const sig = Buffer.from(parts[2], 'base64url');
    const signed = parts[0] + '.' + parts[1];
    const good = eddsa ? crypto.verify(null, Buffer.from(signed), pub, sig)
      : sig.length === 32 && crypto.timingSafeEqual(sig, crypto.createHmac('sha256', key).update(signed).digest());
    if (!good) throw new Error('signature');
    const body = Buffer.from(parts[1], 'base64url').toString();
    const cl = JSON.parse(body);
    if (!claimsOk(cl)) throw new Error('claims');
    if ('exp' in cl && !(cl.exp > NOW)) throw new Error('expired');
    if ('nbf' in cl && cl.nbf > NOW) throw new Error('nbf');
    if (body === c) ok++;
  }
  return out.join('\n') + '\nverified ' + ok + '\n';
}

const SEMVER = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-((?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*)(?:\.(?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*))*))?(?:\+([0-9a-zA-Z-]+(?:\.[0-9a-zA-Z-]+)*))?$/;

function cmpIdent(a, b) {
  const da = /^\d+$/.test(a);
  const db = /^\d+$/.test(b);
  if (da && db) return a.length !== b.length ? a.length - b.length : (a < b ? -1 : a > b ? 1 : 0);
  if (da) return -1;
  if (db) return 1;
  return a < b ? -1 : a > b ? 1 : 0;
}

function cmpSemver(x, y) {
  for (let i = 0; i < 3; i++) if (x.n[i] !== y.n[i]) return x.n[i] < y.n[i] ? -1 : 1;
  if (!x.pre && !y.pre) return 0;
  if (!x.pre) return 1;
  if (!y.pre) return -1;
  const n = Math.min(x.pre.length, y.pre.length);
  for (let i = 0; i < n; i++) { const c = cmpIdent(x.pre[i], y.pre[i]); if (c !== 0) return c; }
  return x.pre.length - y.pre.length;
}

function semverSort(text) {
  const vs = [];
  for (const line of text.split('\n')) {
    if (line.length === 0) continue;
    const m = SEMVER.exec(line);
    if (!m || line.length > 256) throw new Error('bad version ' + line);
    vs.push({ text: line, n: [Number(m[1]), Number(m[2]), Number(m[3])], pre: m[4] ? m[4].split('.') : null });
  }
  vs.sort(cmpSemver);
  return vs.map((v) => v.text).join('\n') + '\n';
}

// Glob to anchored RegExp: ** spans segments, * and ? stay inside one, braces alternate, classes pass through.
function globRegex(p) {
  let re = '';
  let i = 0;
  let depth = 0;
  while (i < p.length) {
    const c = p[i];
    if (c === '*') {
      if (p[i + 1] === '*') {
        const slash = p[i + 2] === '/';
        const start = i === 0 || p[i - 1] === '/';
        if (start && slash) { re += '(?:.*/)?'; i += 3; continue; }
        if (start && i + 2 === p.length) { re += '.*'; i += 2; continue; }
      }
      re += '[^/]*'; i++;
    } else if (c === '?') { re += '[^/]'; i++; }
    else if (c === '[') {
      const j = p.indexOf(']', i + 2);
      re += '[' + p.slice(i + 1, j).replace(/^!/, '^') + ']'; i = j + 1;
    } else if (c === '{') { re += '(?:'; depth++; i++; }
    else if (c === '}' && depth > 0) { re += ')'; depth--; i++; }
    else if (c === ',' && depth > 0) { re += '|'; i++; }
    else { re += c.replace(/[.+^$()|\\]/g, '\\$&'); i++; }
  }
  return new RegExp('^' + re + '$');
}

function globMatch(text) {
  const blank = text.indexOf('\n\n');
  const pats = text.slice(0, blank).split('\n');
  const paths = text.slice(blank + 2).split('\n').filter((l) => l.length > 0);
  const out = [];
  for (const p of pats) {
    const re = globRegex(p);
    const bits = Buffer.allocUnsafe(paths.length);
    for (let i = 0; i < paths.length; i++) bits[i] = re.test(paths[i]) ? 49 : 48;
    out.push(bits.toString('latin1'));
  }
  return out.join('\n') + '\n';
}

function run(work, text) {
  switch (work) {
    case 'json':
    case 'sjson': return jsonRoundtrip(text);
    case 'jsonl': return jsonlFilter(text);
    case 'jsonrpc': return rpcLines(text);
    case 'sse': return sseAccumulate(text);
    case 'jwt-hs256': return jwtRun(text, false);
    case 'jwt-eddsa': return jwtRun(text, true);
    case 'semver': return semverSort(text);
    case 'glob': return globMatch(text);
    default: throw new Error('unknown workload ' + work);
  }
}

function main() {
  const [work, input, verify] = process.argv.slice(2);
  const text = fs.readFileSync(input, 'utf8');
  const t0 = process.hrtime.bigint();
  const out = Buffer.from(run(work, text), 'utf8');
  const ns = process.hrtime.bigint() - t0;
  if (verify) fs.writeFileSync(verify, out);
  else process.stdout.write(out.length + ':' + signature(out) + ' ' + ns + '\n');
}

main();
