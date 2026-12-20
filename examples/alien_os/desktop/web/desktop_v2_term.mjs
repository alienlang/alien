// examples/alien_os/desktop/web/desktop_v2_term.mjs -- AlienTerm (dom=4, --caps none, TC1)
// isolated S-expression evaluator, 64-page Wasm Worker runner, 3/60s restart budget, and DOM helpers.

import { domEl, clearChildren } from './desktop_core.mjs';
import { copyPrivateBytes, sha256Hex } from './desktop_store_bridge.mjs';

const TERM_I64_MAX = 1152921504606846975n, TERM_I64_MIN = -1152921504606846976n, MAX_TERM_WASM_BYTES = 2097152;
export const TERM_WATCHDOG_MS = 250, TERM_RESTART_LIMIT = 3, TERM_RESTART_WINDOW_MS = 60000;
export const TERM_DEFAULT_LINES = ['AlienOS Term (dom=4, --caps none, TC1)', "Type 'help' for commands or 'eval (+ 20 22)'."];
const CMP_OPS = { '=': (a, b) => a === b, '<': (a, b) => a < b, '>': (a, b) => a > b, '<=': (a, b) => a <= b, '>=': (a, b) => a >= b };
const isTermLive = (sh) => Boolean(sh.shim && !sh.shim.locked && !sh.shim.halted && !sh.shim.framedRo && sh.shim.appWindows?.has('alien-term'));
const termErr = (code, out, extra = {}) => ({ ok: false, code, out, ...extra });
const pruneRestarts = (sh, now) => (sh._termRestarts = sh._termRestarts.filter((t) => now - t < TERM_RESTART_WINDOW_MS));
const pushTermLines = (sh, cmd, out) => { sh._termLines.push(`> ${cmd.slice(0, 64)}`, ...out); if (sh._termLines.length > 64) sh._termLines = sh._termLines.slice(-64); renderTermPanel(sh); };

export function evalTermSexp(src, deadlineMs = Infinity) {
  if (typeof src !== 'string' || src.length > 512) return { ok: false, err: 'ERR_LIMIT: input > 512 B' };
  const toks = [];
  for (let i = 0; i < src.length;) {
    const c = src.charCodeAt(i); if (c === 32 || c === 9 || c === 10 || c === 13) { i++; continue; }
    if (toks.length >= 128) return { ok: false, err: 'ERR_LIMIT: tokens > 128' };
    if (c === 40 || c === 41) { toks.push(src[i++]); continue; }
    let j = i; while (j < src.length && ![32, 9, 10, 13, 40, 41].includes(src.charCodeAt(j))) j++;
    toks.push(src.slice(i, j)); i = j;
  }
  if (!toks.length) return { ok: false, err: 'ERR_PARSE: empty expression' };
  let pos = 0, cells = 0, steps = 0;
  const chk = (v) => { if (v < TERM_I64_MIN || v > TERM_I64_MAX) throw new Error('ERR_OVERFLOW'); return v; };
  function parse(depth) {
    if (depth > 32) throw new Error('ERR_LIMIT: depth > 32'); if (cells >= 4096) throw new Error('ERR_LIMIT: cells > 4096');
    if (pos >= toks.length) throw new Error('ERR_PARSE: unexpected EOF');
    const t = toks[pos++]; cells++; if (t === ')') throw new Error('ERR_PARSE: unexpected )');
    if (t === '(') {
      const items = []; while (pos < toks.length && toks[pos] !== ')') items.push(parse(depth + 1));
      if (pos >= toks.length) throw new Error('ERR_PARSE: missing )'); pos++; return items;
    }
    return /^-?[0-9]+$/.test(t) ? chk(BigInt(t)) : { sym: t };
  }
  function ev(node, env, depth) {
    if (depth > 32) throw new Error('ERR_LIMIT: depth > 32'); if (++steps > 10000) throw new Error('ERR_LIMIT: steps > 10000');
    if ((steps & 255) === 0 && Date.now() > deadlineMs) throw new Error('ERR_TIMEOUT: watchdog 250ms');
    if (typeof node === 'bigint') return node;
    if (node && typeof node === 'object' && 'sym' in node) { if (Object.hasOwn(env, node.sym)) return env[node.sym]; throw new Error(`ERR_EVAL: unbound ${node.sym}`); }
    if (!Array.isArray(node) || !node.length || !node[0] || !('sym' in node[0])) throw new Error('ERR_EVAL: invalid application');
    const op = node[0].sym;
    if (op === 'if') { if (node.length !== 4) throw new Error('ERR_EVAL: if arity'); return ev(node[1], env, depth + 1) !== 0n ? ev(node[2], env, depth + 1) : ev(node[3], env, depth + 1); }
    if (op === 'let') {
      if (node.length !== 3 || !Array.isArray(node[1])) throw new Error('ERR_EVAL: let syntax');
      const nextEnv = Object.assign(Object.create(null), env);
      for (const b of node[1]) { if (!Array.isArray(b) || b.length !== 2 || !b[0] || !('sym' in b[0])) throw new Error('ERR_EVAL: let binding'); nextEnv[b[0].sym] = ev(b[1], env, depth + 1); }
      return ev(node[2], nextEnv, depth + 1);
    }
    const args = node.slice(1).map((a) => ev(a, env, depth + 1));
    if (op === '+') return args.reduce((a, b) => chk(a + b), 0n);
    if (op === '*') return args.reduce((a, b) => chk(a * b), 1n);
    if (op === '-') { if (args.length === 1) return chk(-args[0]); if (args.length < 2) throw new Error('ERR_EVAL: - arity'); return args.slice(1).reduce((a, b) => chk(a - b), args[0]); }
    if (op === '/' || op === 'mod') { if (args.length !== 2) throw new Error(`ERR_EVAL: ${op} arity`); if (args[1] === 0n) throw new Error('ERR_DIV0'); return op === '/' ? chk(args[0] / args[1]) : chk(args[0] % args[1]); }
    if (op === 'abs') { if (args.length !== 1) throw new Error('ERR_EVAL: abs arity'); return chk(args[0] < 0n ? -args[0] : args[0]); }
    if ((op === 'min' || op === 'max') && args.length >= 1) return args.reduce((a, b) => (op === 'min' ? (a < b ? a : b) : (a > b ? a : b)));
    if (CMP_OPS[op] && args.length === 2) return CMP_OPS[op](args[0], args[1]) ? 1n : 0n;
    throw new Error(`ERR_EVAL: unknown op ${op}`);
  }
  try { const ast = parse(0); if (pos !== toks.length) return { ok: false, err: 'ERR_PARSE: trailing tokens' }; return { ok: true, val: ev(ast, Object.create(null), 0).toString() }; }
  catch (err) { return { ok: false, err: String(err?.message || err) }; }
}

export async function evalTermWasmDirect(wasmBytes, expr) {
  const mem = new WebAssembly.Memory({ initial: 16, maximum: 64 });
  const { instance } = await WebAssembly.instantiate(wasmBytes, { env: { memory: mem, port_exec: () => 0n, port_read: () => 0n, port_wait: () => 0n } });
  const ex = instance.exports; ex.alien_lib_init?.();
  const enc = new TextEncoder().encode(String(expr || ''));
  if (enc.length > Number(ex.term_buf_cap())) return termErr('ERR_LIMIT', 'ERR_LIMIT: expression too long', { via: 'alien_term.wasm' });
  new Uint8Array(mem.buffer, Number(ex.term_buf_ptr()), enc.length).set(enc);
  const outLen = Number(ex.term_eval_buf(BigInt(enc.length)));
  if (outLen < 0) return termErr('ERR_ARG', 'ERR_ARG: invalid expression length', { via: 'alien_term.wasm' });
  const txt = new TextDecoder('utf-8', { fatal: false }).decode(new Uint8Array(mem.buffer, Number(ex.term_out_ptr()), outLen));
  return txt.startsWith('ERR_') ? termErr(txt.split(':')[0], txt, { via: 'alien_term.wasm' }) : { ok: true, out: txt, via: 'alien_term.wasm' };
}

export async function loadTermWasmBytes(shell, opts = {}) {
  if (opts.termWasmBytes instanceof Uint8Array) return opts.termWasmBytes;
  if (shell._termWasmBytes instanceof Uint8Array) return shell._termWasmBytes;
  const fetchFn = opts.fetchFn || (typeof fetch === 'function' ? fetch.bind(globalThis) : null); if (!fetchFn) return null;
  const resp = await fetchFn(opts.termWasmUrl || './alien_term.wasm'); if (!resp?.ok) return null;
  const bytes = copyPrivateBytes(new Uint8Array(await resp.arrayBuffer()), MAX_TERM_WASM_BYTES);
  const pin = opts.expectedTermSha256 || shell.shim?.manifest?.workers?.alien_term?.cid;
  if (pin && (await sha256Hex(bytes)) !== pin) throw new Error('ERR_CORRUPT: alien_term.wasm sha256 mismatch');
  return (shell._termWasmBytes = bytes);
}

const TERM_WORKER_SRC = `self.onmessage=async(e)=>{try{const m=new WebAssembly.Memory({initial:16,maximum:64});const{instance}=await WebAssembly.instantiate(e.data.wasm,{env:{memory:m,port_exec:()=>0n,port_read:()=>0n,port_wait:()=>0n}});const x=instance.exports;x.alien_lib_init?.();const enc=new TextEncoder().encode(String(e.data.expr||''));if(enc.length>Number(x.term_buf_cap()))return self.postMessage({ok:false,err:'ERR_LIMIT: expression too long'});new Uint8Array(m.buffer,Number(x.term_buf_ptr()),enc.length).set(enc);const n=Number(x.term_eval_buf(BigInt(enc.length)));const t=n<0?'ERR_ARG: invalid expression length':new TextDecoder('utf-8').decode(new Uint8Array(m.buffer,Number(x.term_out_ptr()),n));self.postMessage(t.startsWith('ERR_')?{ok:false,err:t}:{ok:true,val:t});}catch(err){self.postMessage({ok:false,err:'ERR_TRAP: '+String(err?.message||err)});}};`;

export async function evalTermIsolatedAsync(shell, expr, opts = {}) {
  const now = opts.nowMs ?? Date.now();
  if (pruneRestarts(shell, now).length >= TERM_RESTART_LIMIT) return termErr('ERR_BUDGET', 'ERR_BUDGET: 3 restarts in 60s exceeded');
  if (opts.simulateTimeout) { shell._termRestarts.push(now); return termErr('ERR_TIMEOUT', 'ERR_TIMEOUT: watchdog 250ms'); }
  if (opts.simulateTrap) { shell._termRestarts.push(now); return termErr('ERR_TRAP', 'ERR_TRAP: worker terminated'); }
  let wasmBytes = null;
  try { wasmBytes = await loadTermWasmBytes(shell, opts); } catch (err) { shell._termRestarts.push(now); return termErr('ERR_CORRUPT', String(err?.message || err)); }
  const WorkerCtor = opts.WorkerCtor ?? (typeof Worker === 'function' ? Worker : null);
  if (wasmBytes && WorkerCtor && typeof Blob === 'function' && typeof URL?.createObjectURL === 'function' && !opts.forceSync) {
    const url = URL.createObjectURL(new Blob([TERM_WORKER_SRC], { type: 'text/javascript' }));
    if (shell._termWorker) { try { shell._termWorker.terminate(); } catch (_) {} shell._termWorker = null; }
    const w = (shell._termWorker = new WorkerCtor(url));
    return new Promise((resolve) => {
      let done = false;
      const finish = (res) => { if (done) return; done = true; clearTimeout(timer); try { w.terminate(); } catch (_) {} try { URL.revokeObjectURL(url); } catch (_) {} if (shell._termWorker === w) shell._termWorker = null; resolve(res); };
      const timer = setTimeout(() => { shell._termRestarts.push(now); finish(termErr('ERR_TIMEOUT', 'ERR_TIMEOUT: watchdog 250ms', { via: 'alien_term.wasm' })); }, opts.watchdogMs ?? TERM_WATCHDOG_MS);
      w.onmessage = (ev) => { const r = ev.data || { ok: false, err: 'ERR_TRAP: empty reply' }, c = String(r.err || '').split(':')[0]; if (!r.ok && (c === 'ERR_TIMEOUT' || c === 'ERR_TRAP')) shell._termRestarts.push(now); finish(r.ok ? { ok: true, out: r.val, via: 'alien_term.wasm' } : termErr(c, r.err, { via: 'alien_term.wasm' })); };
      w.onerror = () => { shell._termRestarts.push(now); finish(termErr('ERR_TRAP', 'ERR_TRAP: worker terminated', { via: 'alien_term.wasm' })); };
      w.postMessage({ wasm: wasmBytes, expr });
    });
  }
  if (wasmBytes) {
    try { const res = await evalTermWasmDirect(wasmBytes, expr); if (!res.ok && (res.code === 'ERR_TIMEOUT' || res.code === 'ERR_TRAP')) shell._termRestarts.push(now); return res; }
    catch (err) { shell._termRestarts.push(now); return termErr('ERR_TRAP', `ERR_TRAP: ${String(err?.message || err)}`, { via: 'alien_term.wasm' }); }
  }
  const ev = evalTermSexp(expr, Date.now() + (opts.watchdogMs ?? TERM_WATCHDOG_MS));
  if (!ev.ok && (ev.err.startsWith('ERR_TIMEOUT') || ev.err.startsWith('ERR_TRAP'))) shell._termRestarts.push(now);
  return ev.ok ? { ok: true, out: ev.val, via: 'js_fallback' } : termErr(ev.err.split(':')[0], ev.err, { via: 'js_fallback' });
}

export async function runTermCommandAsync(shell, rawCmd, opts = {}) {
  if (!isTermLive(shell)) { const m = 'ERR_STATE: AlienTerm (dom=4) requires an open window in an unlocked session'; return termErr('ERR_STATE', m, { output: [m] }); }
  const cmd = String(rawCmd || '').trim(); if (!cmd.startsWith('eval ')) return runTermCommand(shell, rawCmd, opts);
  const epoch = shell._termEpoch || 0, ev = await evalTermIsolatedAsync(shell, cmd.slice(5).trim(), opts);
  if (!isTermLive(shell) || (shell._termEpoch || 0) !== epoch) { const m = 'ERR_STATE: AlienTerm (dom=4) fenced while eval was in flight'; return termErr('ERR_STATE', m, { output: [m] }); }
  const out = [ev.out]; pushTermLines(shell, cmd, out);
  return !ev.ok && ev.code === 'ERR_BUDGET' ? termErr('ERR_BUDGET', ev.out, { output: out, via: ev.via, restartsInWindow: shell._termRestarts.length }) : { ok: true, output: out, via: ev.via, code: ev.ok ? 'OK' : ev.code, restartsInWindow: shell._termRestarts.length };
}

export function runTermCommand(shell, rawCmd, opts = {}) {
  if (!isTermLive(shell)) { const m = 'ERR_STATE: AlienTerm (dom=4) requires an open window in an unlocked session'; return termErr('ERR_STATE', m, { output: [m] }); }
  const now = opts.nowMs ?? Date.now(); pruneRestarts(shell, now);
  const cmd = String(rawCmd || '').trim(); if (!cmd) return { ok: true, output: [] };
  if (cmd === 'clear') { shell._termLines = []; renderTermPanel(shell); return { ok: true, output: [] }; }
  let out = [];
  if (cmd === 'help') out = ['Commands: help | clear | whoami | caps | wm | clip | fs ls | fs cat <name> | eval <expr> | lock'];
  else if (cmd === 'whoami' || cmd === 'caps' || cmd === 'wm') {
    const si = shell.selfInfo('alien-term');
    out = !si?.ok ? [`ERR: ${si?.code || 'ERR_STATE'}`] : cmd === 'whoami' ? [si.self_label || 'alien-term (dom=4)'] : cmd === 'caps' ? [`caps: ${(Array.isArray(si.active_caps) ? si.active_caps : []).join(', ')}`] : (() => { const g = si.own_window_geom || { x: 0, y: 0, w: 0, h: 0 }; return [`own_window: x=${g.x} y=${g.y} w=${g.w} h=${g.h}`]; })();
  } else if (cmd === 'clip') { const lr = shell.clipRead('alien-term', 0); out = [lr?.ok ? `local_clip: ${lr.payload || '(empty)'}` : 'local_clip: (empty)']; }
  else if (cmd === 'fs ls' || cmd.startsWith('fs cat')) out = ['ERR_PERM: AlienTerm (dom=4) holds zero AlienFS caps'];
  else if (cmd === 'lock') out = ['Hint: Press Ctrl+Alt+L or click Lock / SAK (dom=4 cannot trigger SAK directly).'];
  else if (cmd.startsWith('eval ')) {
    if (shell._termRestarts.length >= TERM_RESTART_LIMIT) { const m = 'ERR_BUDGET: 3 restarts in 60s exceeded'; pushTermLines(shell, cmd, [m]); return termErr('ERR_BUDGET', m, { output: [m], restartsInWindow: shell._termRestarts.length }); }
    const ev = opts.simulateTimeout ? { ok: false, err: 'ERR_TIMEOUT: watchdog 250ms' } : (opts.simulateTrap ? { ok: false, err: 'ERR_TRAP: worker terminated' } : evalTermSexp(cmd.slice(5).trim(), Date.now() + (opts.watchdogMs ?? TERM_WATCHDOG_MS)));
    if (ev.ok) out = [ev.val]; else { if (ev.err.startsWith('ERR_TIMEOUT') || ev.err.startsWith('ERR_TRAP')) shell._termRestarts.push(now); out = [ev.err]; }
  } else out = [`ERR_CMD: unknown command '${cmd.slice(0, 32)}'`];
  pushTermLines(shell, cmd, out); return { ok: true, output: out, restartsInWindow: shell._termRestarts.length };
}

export function renderTermPanel(shell) {
  if (!shell._dom?.termOut) return;
  const doc = shell._dom.doc, out = shell._dom.termOut; clearChildren(out);
  for (const line of shell._termLines.slice(-24)) out.appendChild(domEl(doc, 'div', { text: line }));
}
export function mountTermPanelDom(doc, termPanel, onExec) {
  if (!termPanel || termPanel.firstChild) return { termOut: null, termInput: null };
  const termOut = domEl(doc, 'div', 'v2-term-out'), execInput = () => { const v = inp.value; inp.value = ''; onExec(v); };
  const inp = domEl(doc, 'input', { type: 'text', cls: 'v2-term-input', 'aria-label': 'AlienTerm command', placeholder: 'help | whoami | eval (+ 20 22)', on: { keydown: (ev) => { if (ev.key === 'Enter') execInput(); } } });
  termPanel.appendChild(domEl(doc, 'div', { cls: 'v2-modal-title', text: 'AlienTerm (dom=4, --caps none)' })); termPanel.appendChild(termOut);
  termPanel.appendChild(domEl(doc, 'div', 'v2-term-row', inp, domEl(doc, 'button', { cls: 'v2-btn-confirm', text: 'Run', on: { click: execInput } })));
  return { termOut, termInput: inp };
}
