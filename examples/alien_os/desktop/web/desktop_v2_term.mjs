// examples/alien_os/desktop/web/desktop_v2_term.mjs -- AlienTerm (dom=4, --caps none, TC1)
// isolated Wasm32 Worker runner + Pure-Alien host_ui_term_cmd dispatch + standalone evalTermSexp fallback.

import { domEl, clearChildren } from './desktop_core.mjs';
import { copyPrivateBytes, sha256Hex } from './desktop_store_bridge.mjs';

const I64_MAX = 1152921504606846975n, I64_MIN = -1152921504606846976n, MAX_TERM_BYTES = 2097152;
export const TERM_WATCHDOG_MS = 250, TERM_RESTART_LIMIT = 3, TERM_RESTART_WINDOW_MS = 60000;
export const TERM_DEFAULT_LINES = ['AlienOS Term (dom=4, --caps none, TC1)', "Type 'help' for commands or 'eval (+ 20 22)'."];
const CMP = { '=': (a, b) => a === b, '<': (a, b) => a < b, '>': (a, b) => a > b, '<=': (a, b) => a <= b, '>=': (a, b) => a >= b };
const termLive = (sh) => Boolean(sh.shim && !sh.shim.locked && !sh.shim.halted && !sh.shim.framedRo && sh.shim.appWindows?.has('alien-term')), termErr = (code, out, ex = {}) => ({ ok: false, code, out, ...ex });
const pruneR = (sh, now) => (sh._termRestarts = sh._termRestarts.filter((t) => now - t < TERM_RESTART_WINDOW_MS)), pushLines = (sh, cmd, out) => { sh._termLines.push(`> ${cmd.slice(0, 64)}`, ...out);
  if (sh._termLines.length > 64) sh._termLines = sh._termLines.slice(-64); renderTermPanel(sh); };

export function evalTermSexp(src, deadlineMs = Infinity) {
  if (typeof src !== 'string' || src.length > 512) return { ok: false, err: 'ERR_LIMIT: input > 512 B' };
  const toks = src.match(/[()]|[^\s()]+/g) || []; if (!toks.length) return { ok: false, err: 'ERR_PARSE: empty expression' }; if (toks.length > 128) return { ok: false, err: 'ERR_LIMIT: tokens > 128' };
  let pos = 0, cells = 0, steps = 0; const chk = (v) => { if (v < I64_MIN || v > I64_MAX) throw new Error('ERR_OVERFLOW'); return v; };
  const parse = (d) => { if (d > 32) throw new Error('ERR_LIMIT: depth > 32'); if (cells++ >= 4096) throw new Error('ERR_LIMIT: cells > 4096'); if (pos >= toks.length) throw new Error('ERR_PARSE: unexpected EOF'); const t = toks[pos++];
    if (t === ')') throw new Error('ERR_PARSE: unexpected )');
    if (t === '(') { const a = []; while (pos < toks.length && toks[pos] !== ')') a.push(parse(d + 1)); if (pos >= toks.length) throw new Error('ERR_PARSE: missing )'); pos++;
      return a; } return /^-?[0-9]+$/.test(t) ? chk(BigInt(t)) : { sym: t }; };
  const ev = (n, env, d) => {
    if (d > 32) throw new Error('ERR_LIMIT: depth > 32'); if (++steps > 10000) throw new Error('ERR_LIMIT: steps > 10000'); if ((steps & 255) === 0 && Date.now() > deadlineMs) throw new Error('ERR_TIMEOUT: watchdog 250ms');
    if (typeof n === 'bigint') return n; if (n && typeof n === 'object' && 'sym' in n) { if (Object.hasOwn(env, n.sym)) return env[n.sym]; throw new Error(`ERR_EVAL: unbound ${n.sym}`); }
    if (!Array.isArray(n) || !n[0] || !('sym' in n[0])) throw new Error('ERR_EVAL: invalid application'); const op = n[0].sym;
    if (op === 'if') { if (n.length !== 4) throw new Error('ERR_EVAL: if arity'); return ev(n[1], env, d + 1) !== 0n ? ev(n[2], env, d + 1) : ev(n[3], env, d + 1); }
    if (op === 'let') { if (n.length !== 3 || !Array.isArray(n[1])) throw new Error('ERR_EVAL: let syntax'); const ne = Object.assign(Object.create(null), env);
      for (const b of n[1]) { if (!Array.isArray(b) || b.length !== 2 || !b[0] || !('sym' in b[0])) throw new Error('ERR_EVAL: let binding'); ne[b[0].sym] = ev(b[1], env, d + 1); } return ev(n[2], ne, d + 1); }
    const a = n.slice(1).map((x) => ev(x, env, d + 1));
    if (op === '+') return a.reduce((x, y) => chk(x + y), 0n); if (op === '*') return a.reduce((x, y) => chk(x * y), 1n);
    if (op === '-') { if (a.length === 1) return chk(-a[0]); if (a.length < 2) throw new Error('ERR_EVAL: - arity'); return a.slice(1).reduce((x, y) => chk(x - y), a[0]); }
    if (op === '/' || op === 'mod') { if (a.length !== 2) throw new Error(`ERR_EVAL: ${op} arity`); if (a[1] === 0n) throw new Error('ERR_DIV0'); return op === '/' ? chk(a[0] / a[1]) : chk(a[0] % a[1]); }
    if (op === 'abs' && a.length === 1) return chk(a[0] < 0n ? -a[0] : a[0]); if ((op === 'min' || op === 'max') && a.length) return a.reduce((x, y) => (op === 'min' ? (x < y ? x : y) : (x > y ? x : y)));
    if (CMP[op] && a.length === 2) return CMP[op](a[0], a[1]) ? 1n : 0n; throw new Error(`ERR_EVAL: unknown op ${op}`);
  };
  try { const ast = parse(0); if (pos !== toks.length) return { ok: false, err: 'ERR_PARSE: trailing tokens' };
    return { ok: true, val: ev(ast, Object.create(null), 0).toString() }; } catch (e) { return { ok: false, err: String(e?.message || e) }; }
}

export async function evalTermWasmDirect(wasmBytes, expr) {
  const mem = new WebAssembly.Memory({ initial: 16, maximum: 64 }), { instance } = await WebAssembly.instantiate(wasmBytes, { env: { memory: mem, port_exec: () => 0n, port_read: () => 0n, port_wait: () => 0n } }), ex = instance.exports;
  ex.alien_lib_init?.();
  const enc = new TextEncoder().encode(String(expr || '')); if (enc.length > Number(ex.term_buf_cap())) return termErr('ERR_LIMIT', 'ERR_LIMIT: expression too long', { via: 'alien_term.wasm' });
  new Uint8Array(mem.buffer, Number(ex.term_buf_ptr()), enc.length).set(enc); const n = Number(ex.term_eval_buf(BigInt(enc.length))); if (n < 0) return termErr('ERR_ARG', 'ERR_ARG: invalid expression length', { via: 'alien_term.wasm' });
  const txt = new TextDecoder('utf-8', { fatal: false }).decode(new Uint8Array(mem.buffer, Number(ex.term_out_ptr()), n));
  return txt.startsWith('ERR_') ? termErr(txt.split(':')[0], txt, { via: 'alien_term.wasm' }) : { ok: true, out: txt, via: 'alien_term.wasm' };
}

export async function loadTermWasmBytes(sh, opts = {}) {
  if (opts.termWasmBytes instanceof Uint8Array) return opts.termWasmBytes; if (sh._termWasmBytes instanceof Uint8Array) return sh._termWasmBytes;
  const f = opts.fetchFn || (typeof fetch === 'function' ? fetch.bind(globalThis) : null); if (!f) return null; const resp = await f(opts.termWasmUrl || './alien_term.wasm'); if (!resp?.ok) return null;
  const bytes = copyPrivateBytes(new Uint8Array(await resp.arrayBuffer()), MAX_TERM_BYTES), pin = opts.expectedTermSha256 || sh.shim?.manifest?.workers?.alien_term?.cid;
  if (pin && (await sha256Hex(bytes)) !== pin) throw new Error('ERR_CORRUPT: alien_term.wasm sha256 mismatch'); return (sh._termWasmBytes = bytes);
}

const TERM_WORKER_SRC = `self.onmessage=async(e)=>{try{const m=new WebAssembly.Memory({initial:16,maximum:64});const{instance}=await WebAssembly.instantiate(e.data.wasm,{env:{memory:m,port_exec:()=>0n,port_read:()=>0n,port_wait:()=>0n}});const x=instance.exports;x.alien_lib_init?.();const enc=new TextEncoder().encode(String(e.data.expr||''));if(enc.length>Number(x.term_buf_cap()))return self.postMessage({ok:false,err:'ERR_LIMIT: expression too long'});new Uint8Array(m.buffer,Number(x.term_buf_ptr()),enc.length).set(enc);const n=Number(x.term_eval_buf(BigInt(enc.length)));const t=n<0?'ERR_ARG: invalid expression length':new TextDecoder('utf-8').decode(new Uint8Array(m.buffer,Number(x.term_out_ptr()),n));self.postMessage(t.startsWith('ERR_')?{ok:false,err:t}:{ok:true,val:t});}catch(err){self.postMessage({ok:false,err:'ERR_TRAP: '+String(err?.message||err)});}};`;

export async function evalTermIsolatedAsync(sh, expr, opts = {}) {
  const now = opts.nowMs ?? Date.now(), bump = () => sh._termRestarts.push(now); if (pruneR(sh, now).length >= TERM_RESTART_LIMIT) return termErr('ERR_BUDGET', 'ERR_BUDGET: 3 restarts in 60s exceeded');
  if (opts.simulateTimeout) { bump(); return termErr('ERR_TIMEOUT', 'ERR_TIMEOUT: watchdog 250ms'); } if (opts.simulateTrap) { bump(); return termErr('ERR_TRAP', 'ERR_TRAP: worker terminated'); }
  let wb = null; try { wb = await loadTermWasmBytes(sh, opts); } catch (e) { bump(); return termErr('ERR_CORRUPT', String(e?.message || e)); }
  const WC = opts.WorkerCtor ?? (typeof Worker === 'function' ? Worker : null);
  if (wb && WC && typeof Blob === 'function' && typeof URL?.createObjectURL === 'function' && !opts.forceSync) {
    const url = URL.createObjectURL(new Blob([TERM_WORKER_SRC], { type: 'text/javascript' })); if (sh._termWorker) { try { sh._termWorker.terminate(); } catch (_) {} sh._termWorker = null; }
    const w = (sh._termWorker = new WC(url));
    return new Promise((res) => {
      let done = false; const fin = (r) => { if (done) return; done = true; clearTimeout(t); try { w.terminate(); } catch (_) {} try { URL.revokeObjectURL(url); } catch (_) {} if (sh._termWorker === w) sh._termWorker = null; res(r); };
      const t = setTimeout(() => { bump(); fin(termErr('ERR_TIMEOUT', 'ERR_TIMEOUT: watchdog 250ms', { via: 'alien_term.wasm' })); }, opts.watchdogMs ?? TERM_WATCHDOG_MS);
      w.onmessage = (ev) => { const r = ev.data || { ok: false, err: 'ERR_TRAP: empty reply' }, c = String(r.err || '').split(':')[0]; if (!r.ok && (c === 'ERR_TIMEOUT' || c === 'ERR_TRAP')) bump();
        fin(r.ok ? { ok: true, out: r.val, via: 'alien_term.wasm' } : termErr(c, r.err, { via: 'alien_term.wasm' })); };
      w.onerror = () => { bump(); fin(termErr('ERR_TRAP', 'ERR_TRAP: worker terminated', { via: 'alien_term.wasm' })); }; w.postMessage({ wasm: wb, expr });
    });
  }
  if (wb) { try { const r = await evalTermWasmDirect(wb, expr); if (!r.ok && (r.code === 'ERR_TIMEOUT' || r.code === 'ERR_TRAP')) bump(); return r; } catch (e) { bump();
    return termErr('ERR_TRAP', `ERR_TRAP: ${String(e?.message || e)}`, { via: 'alien_term.wasm' }); } }
  const ev = evalTermSexp(expr, Date.now() + (opts.watchdogMs ?? TERM_WATCHDOG_MS)); if (!ev.ok && (ev.err.startsWith('ERR_TIMEOUT') || ev.err.startsWith('ERR_TRAP'))) bump();
  return ev.ok ? { ok: true, out: ev.val, via: 'js_fallback' } : termErr(ev.err.split(':')[0], ev.err, { via: 'js_fallback' });
}

export async function runTermCommandAsync(sh, rawCmd, opts = {}) {
  if (!termLive(sh)) { const m = 'ERR_STATE: AlienTerm (dom=4) requires an open window in an unlocked session'; return termErr('ERR_STATE', m, { output: [m] }); }
  const cmd = String(rawCmd || '').trim(); if (!cmd.startsWith('eval ')) return runTermCommand(sh, rawCmd, opts);
  const ep0 = sh._termEpoch || 0, ev = await evalTermIsolatedAsync(sh, cmd.slice(5).trim(), opts);
  if (!termLive(sh) || (sh._termEpoch || 0) !== ep0) { const m = 'ERR_STATE: AlienTerm (dom=4) fenced while eval was in flight'; return termErr('ERR_STATE', m, { output: [m] }); }
  pushLines(sh, cmd, [ev.out]);
  return !ev.ok && ev.code === 'ERR_BUDGET' ? termErr('ERR_BUDGET', ev.out, { output: [ev.out], via: ev.via, restartsInWindow: sh._termRestarts.length }) : { ok: true, output: [ev.out], via: ev.via, code: ev.ok ? 'OK' : ev.code,
    restartsInWindow: sh._termRestarts.length };
}

export function runTermCommand(sh, rawCmd, opts = {}) {
  if (!termLive(sh)) { const m = 'ERR_STATE: AlienTerm (dom=4) requires an open window in an unlocked session'; return termErr('ERR_STATE', m, { output: [m] }); }
  const now = opts.nowMs ?? Date.now(); pruneR(sh, now); const cmd = String(rawCmd || '').trim();
  if (!cmd) return { ok: true, output: [] }; if (cmd === 'clear') { sh._termLines = []; renderTermPanel(sh); return { ok: true, output: [] }; }
  let out = [];
  if (cmd.startsWith('eval ')) {
    if (sh._termRestarts.length >= TERM_RESTART_LIMIT) { const m = 'ERR_BUDGET: 3 restarts in 60s exceeded'; pushLines(sh, cmd, [m]); return termErr('ERR_BUDGET', m, { output: [m], restartsInWindow: sh._termRestarts.length }); }
    const ev = opts.simulateTimeout ? { ok: false, err: 'ERR_TIMEOUT: watchdog 250ms' } : opts.simulateTrap ? { ok: false, err: 'ERR_TRAP: worker terminated' } : evalTermSexp(cmd.slice(5).trim(),
      Date.now() + (opts.watchdogMs ?? TERM_WATCHDOG_MS));
    if (ev.ok) out = [ev.val]; else { if (ev.err.startsWith('ERR_TIMEOUT') || ev.err.startsWith('ERR_TRAP')) sh._termRestarts.push(now); out = [ev.err]; }
  } else { const r = sh._execCtrl('host_ui_term_cmd', [], { cmd, req_id: sh.shim.appReqIds['alien-term'] || 1 }); if (Number.isSafeInteger(r?.next_req_id)) sh.shim.appReqIds['alien-term'] = r.next_req_id;
  out = Array.isArray(r?.output) ? r.output : [`ERR: ${r?.code || 'ERR_STATE'}`]; }
  pushLines(sh, cmd, out); return { ok: true, output: out, restartsInWindow: sh._termRestarts.length };
}

export function renderTermPanel(sh) { if (!sh._dom?.termOut) return; clearChildren(sh._dom.termOut); for (const l of sh._termLines.slice(-24)) sh._dom.termOut.appendChild(domEl(sh._dom.doc, 'div', { text: l })); }
export function mountTermPanelDom(doc, panel, onExec) {
  if (!panel || panel.firstChild) return { termOut: null, termInput: null };
  const termOut = domEl(doc, 'div', 'v2-term-out'), run = () => { const v = inp.value; inp.value = '';
    onExec(v); }, inp = domEl(doc, 'input', { type: 'text', cls: 'v2-term-input', 'aria-label': 'AlienTerm command', placeholder: 'help | whoami | eval (+ 20 22)', on: { keydown: (e) => { if (e.key === 'Enter') run(); } } });
  for (const n of [domEl(doc, 'div', { cls: 'v2-modal-title', text: 'AlienTerm (dom=4, --caps none)' }), termOut, domEl(doc, 'div', 'v2-term-row', inp,
    domEl(doc, 'button', { cls: 'v2-btn-confirm', text: 'Run', on: { click: run } }))]) panel.appendChild(n);
  return { termOut, termInput: inp };
}
