// examples/alien_os/desktop/web/desktop_v2_term.mjs -- AlienTerm (dom=4, --caps none, TC1)
// isolated S-expression evaluator, 64-page Wasm Worker runner, 3/60s restart budget, and DOM helpers.
//
// Zero external dependencies; zero DOM HTML sinks (createElement/textContent only).

import { copyPrivateBytes, sha256Hex } from './desktop_store_bridge.mjs';

const TERM_I64_MAX = 1152921504606846975n; // 2^60 - 1 (exact Alien fixnum range)
const TERM_I64_MIN = -1152921504606846976n; // -2^60
const MAX_TERM_WASM_BYTES = 2097152; // 2 MiB hard cap on fetched alien_term.wasm
export const TERM_WATCHDOG_MS = 250;
export const TERM_RESTART_LIMIT = 3;
export const TERM_RESTART_WINDOW_MS = 60000;
export const TERM_DEFAULT_LINES = [
  'AlienOS Term (dom=4, --caps none, TC1)',
  "Type 'help' for commands or 'eval (+ 20 22)'.",
];

export function el(doc, tag, text, cls) {
  const n = doc.createElement(tag);
  if (cls) n.className = cls;
  if (text !== undefined && text !== null) n.textContent = String(text);
  return n;
}

export function evalTermSexp(src, deadlineMs = Infinity) {
  if (typeof src !== 'string' || src.length > 512) return { ok: false, err: 'ERR_LIMIT: input > 512 B' };
  const toks = [];
  let i = 0;
  while (i < src.length) {
    const c = src.charCodeAt(i);
    if (c === 32 || c === 9 || c === 10 || c === 13) { i++; continue; }
    if (toks.length >= 128) return { ok: false, err: 'ERR_LIMIT: tokens > 128' };
    if (c === 40 || c === 41) { toks.push(src[i++]); continue; }
    let j = i;
    while (j < src.length) {
      const ch = src.charCodeAt(j);
      if (ch === 32 || ch === 9 || ch === 10 || ch === 13 || ch === 40 || ch === 41) break;
      j++;
    }
    toks.push(src.slice(i, j));
    i = j;
  }
  if (toks.length === 0) return { ok: false, err: 'ERR_PARSE: empty expression' };
  let pos = 0, cells = 0;
  function parse(depth) {
    if (depth > 32) throw new Error('ERR_LIMIT: depth > 32');
    if (cells >= 4096) throw new Error('ERR_LIMIT: cells > 4096');
    if (pos >= toks.length) throw new Error('ERR_PARSE: unexpected EOF');
    const t = toks[pos++];
    cells++;
    if (t === ')') throw new Error('ERR_PARSE: unexpected )');
    if (t === '(') {
      const items = [];
      while (pos < toks.length && toks[pos] !== ')') items.push(parse(depth + 1));
      if (pos >= toks.length) throw new Error('ERR_PARSE: missing )');
      pos++;
      return items;
    }
    if (/^-?[0-9]+$/.test(t)) {
      const v = BigInt(t);
      if (v < TERM_I64_MIN || v > TERM_I64_MAX) throw new Error('ERR_OVERFLOW');
      return v;
    }
    return { sym: t };
  }
  let steps = 0;
  const chk = (v) => { if (v < TERM_I64_MIN || v > TERM_I64_MAX) throw new Error('ERR_OVERFLOW'); return v; };
  function ev(node, env, depth) {
    if (depth > 32) throw new Error('ERR_LIMIT: depth > 32');
    if (++steps > 10000) throw new Error('ERR_LIMIT: steps > 10000');
    if ((steps & 255) === 0 && Date.now() > deadlineMs) throw new Error('ERR_TIMEOUT: watchdog 250ms');
    if (typeof node === 'bigint') return node;
    if (node && typeof node === 'object' && 'sym' in node) {
      if (Object.prototype.hasOwnProperty.call(env, node.sym)) return env[node.sym];
      throw new Error(`ERR_EVAL: unbound ${node.sym}`);
    }
    if (!Array.isArray(node) || node.length === 0 || !node[0] || !('sym' in node[0])) {
      throw new Error('ERR_EVAL: invalid application');
    }
    const op = node[0].sym;
    if (op === 'if') {
      if (node.length !== 4) throw new Error('ERR_EVAL: if arity');
      return ev(node[1], env, depth + 1) !== 0n ? ev(node[2], env, depth + 1) : ev(node[3], env, depth + 1);
    }
    if (op === 'let') {
      if (node.length !== 3 || !Array.isArray(node[1])) throw new Error('ERR_EVAL: let syntax');
      const nextEnv = Object.assign(Object.create(null), env);
      for (const b of node[1]) {
        if (!Array.isArray(b) || b.length !== 2 || !b[0] || !('sym' in b[0])) throw new Error('ERR_EVAL: let binding');
        nextEnv[b[0].sym] = ev(b[1], env, depth + 1);
      }
      return ev(node[2], nextEnv, depth + 1);
    }
    const args = node.slice(1).map((a) => ev(a, env, depth + 1));
    if (op === '+') return args.reduce((a, b) => chk(a + b), 0n);
    if (op === '*') return args.reduce((a, b) => chk(a * b), 1n);
    if (op === '-') {
      if (args.length === 1) return chk(-args[0]);
      if (args.length < 2) throw new Error('ERR_EVAL: - arity');
      return args.slice(1).reduce((a, b) => chk(a - b), args[0]);
    }
    if (op === '/' || op === 'mod') {
      if (args.length !== 2) throw new Error(`ERR_EVAL: ${op} arity`);
      if (args[1] === 0n) throw new Error('ERR_DIV0');
      return op === '/' ? chk(args[0] / args[1]) : chk(args[0] % args[1]);
    }
    if (op === 'abs') { if (args.length !== 1) throw new Error('ERR_EVAL: abs arity'); return chk(args[0] < 0n ? -args[0] : args[0]); }
    if (op === 'min' && args.length >= 1) return args.reduce((a, b) => (a < b ? a : b));
    if (op === 'max' && args.length >= 1) return args.reduce((a, b) => (a > b ? a : b));
    if (op === '=' && args.length === 2) return args[0] === args[1] ? 1n : 0n;
    if (op === '<' && args.length === 2) return args[0] < args[1] ? 1n : 0n;
    if (op === '>' && args.length === 2) return args[0] > args[1] ? 1n : 0n;
    if (op === '<=' && args.length === 2) return args[0] <= args[1] ? 1n : 0n;
    if (op === '>=' && args.length === 2) return args[0] >= args[1] ? 1n : 0n;
    throw new Error(`ERR_EVAL: unknown op ${op}`);
  }
  try {
    const ast = parse(0);
    if (pos !== toks.length) return { ok: false, err: 'ERR_PARSE: trailing tokens' };
    const val = ev(ast, Object.create(null), 0);
    return { ok: true, val: val.toString() };
  } catch (err) {
    return { ok: false, err: String(err?.message || err) };
  }
}

// Instantiate and run the real compiled alien_term.wasm TC1 (64-page max imported memory) evaluator.
export async function evalTermWasmDirect(wasmBytes, expr) {
  const mem = new WebAssembly.Memory({ initial: 16, maximum: 64 });
  const imports = { env: { memory: mem, port_exec: () => 0n, port_read: () => 0n, port_wait: () => 0n } };
  const { instance } = await WebAssembly.instantiate(wasmBytes, imports);
  const ex = instance.exports;
  if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
  const enc = new TextEncoder().encode(String(expr || ''));
  const cap = Number(ex.term_buf_cap());
  if (enc.length > cap) return { ok: false, code: 'ERR_LIMIT', out: 'ERR_LIMIT: expression too long', via: 'alien_term.wasm' };
  const inPtr = Number(ex.term_buf_ptr());
  new Uint8Array(mem.buffer, inPtr, enc.length).set(enc);
  const outLen = Number(ex.term_eval_buf(BigInt(enc.length)));
  if (outLen < 0) return { ok: false, code: 'ERR_ARG', out: 'ERR_ARG: invalid expression length', via: 'alien_term.wasm' };
  const outPtr = Number(ex.term_out_ptr());
  const txt = new TextDecoder('utf-8', { fatal: false }).decode(new Uint8Array(mem.buffer, outPtr, outLen));
  if (txt.startsWith('ERR_')) return { ok: false, code: txt.split(':')[0], out: txt, via: 'alien_term.wasm' };
  return { ok: true, out: txt, via: 'alien_term.wasm' };
}

// Lazily fetch & SHA-256-verify alien_term.wasm bytes from manifest pin (or caller-supplied bytes).
export async function loadTermWasmBytes(shell, opts = {}) {
  if (opts.termWasmBytes instanceof Uint8Array) return opts.termWasmBytes;
  if (shell._termWasmBytes instanceof Uint8Array) return shell._termWasmBytes;
  const fetchFn = opts.fetchFn || (typeof fetch === 'function' ? fetch.bind(globalThis) : null);
  if (!fetchFn) return null;
  const url = opts.termWasmUrl || './alien_term.wasm';
  const resp = await fetchFn(url);
  if (!resp || !resp.ok) return null;
  const bytes = copyPrivateBytes(new Uint8Array(await resp.arrayBuffer()), MAX_TERM_WASM_BYTES);
  const pin = opts.expectedTermSha256 || shell.shim?.manifest?.workers?.alien_term?.cid;
  if (pin) {
    const dg = await sha256Hex(bytes);
    if (dg !== pin) throw new Error('ERR_CORRUPT: alien_term.wasm sha256 mismatch');
  }
  shell._termWasmBytes = bytes;
  return bytes;
}

// Isolated 64-page alien_term.wasm Worker evaluator with hard 250 ms terminate watchdog & 3-in-60s restart budget.
export async function evalTermIsolatedAsync(shell, expr, opts = {}) {
  const now = opts.nowMs ?? Date.now();
  shell._termRestarts = shell._termRestarts.filter((t) => now - t < TERM_RESTART_WINDOW_MS);
  if (shell._termRestarts.length >= TERM_RESTART_LIMIT) {
    return { ok: false, code: 'ERR_BUDGET', out: 'ERR_BUDGET: 3 restarts in 60s exceeded' };
  }
  if (opts.simulateTimeout) {
    shell._termRestarts.push(now);
    return { ok: false, code: 'ERR_TIMEOUT', out: 'ERR_TIMEOUT: watchdog 250ms' };
  }
  if (opts.simulateTrap) {
    shell._termRestarts.push(now);
    return { ok: false, code: 'ERR_TRAP', out: 'ERR_TRAP: worker terminated' };
  }
  let wasmBytes = null;
  try { wasmBytes = await loadTermWasmBytes(shell, opts); } catch (err) {
    shell._termRestarts.push(now);
    return { ok: false, code: 'ERR_CORRUPT', out: String(err?.message || err) };
  }
  const WorkerCtor = opts.WorkerCtor ?? (typeof Worker === 'function' ? Worker : null);
  if (wasmBytes && WorkerCtor && typeof Blob === 'function' && typeof URL?.createObjectURL === 'function' && !opts.forceSync) {
    const code = `self.onmessage = async (e) => { try {
      const mem = new WebAssembly.Memory({ initial: 16, maximum: 64 });
      const { instance } = await WebAssembly.instantiate(e.data.wasm, { env: { memory: mem, port_exec: () => 0n, port_read: () => 0n, port_wait: () => 0n } });
      const ex = instance.exports; if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
      const enc = new TextEncoder().encode(String(e.data.expr || ''));
      if (enc.length > Number(ex.term_buf_cap())) { self.postMessage({ ok: false, err: 'ERR_LIMIT: expression too long' }); return; }
      new Uint8Array(mem.buffer, Number(ex.term_buf_ptr()), enc.length).set(enc);
      const outLen = Number(ex.term_eval_buf(BigInt(enc.length)));
      const txt = outLen < 0 ? 'ERR_ARG: invalid expression length' : new TextDecoder('utf-8').decode(new Uint8Array(mem.buffer, Number(ex.term_out_ptr()), outLen));
      self.postMessage(txt.startsWith('ERR_') ? { ok: false, err: txt } : { ok: true, val: txt });
    } catch (err) { self.postMessage({ ok: false, err: 'ERR_TRAP: ' + String(err?.message || err) }); } };`;
    const url = URL.createObjectURL(new Blob([code], { type: 'text/javascript' }));
    if (shell._termWorker) { try { shell._termWorker.terminate(); } catch (_) {} shell._termWorker = null; }
    const w = new WorkerCtor(url);
    shell._termWorker = w;
    return await new Promise((resolve) => {
      let done = false;
      const finish = (res) => {
        if (done) return;
        done = true;
        clearTimeout(timer);
        try { w.terminate(); } catch (_) {}
        try { URL.revokeObjectURL(url); } catch (_) {}
        if (shell._termWorker === w) shell._termWorker = null;
        resolve(res);
      };
      const timer = setTimeout(() => {
        shell._termRestarts.push(now);
        finish({ ok: false, code: 'ERR_TIMEOUT', out: 'ERR_TIMEOUT: watchdog 250ms', via: 'alien_term.wasm' });
      }, opts.watchdogMs ?? TERM_WATCHDOG_MS);
      w.onmessage = (ev) => {
        const r = ev.data || { ok: false, err: 'ERR_TRAP: empty reply' };
        const codeStr = String(r.err || '').split(':')[0];
        if (!r.ok && (codeStr === 'ERR_TIMEOUT' || codeStr === 'ERR_TRAP')) shell._termRestarts.push(now);
        finish(r.ok ? { ok: true, out: r.val, via: 'alien_term.wasm' } : { ok: false, code: codeStr, out: r.err, via: 'alien_term.wasm' });
      };
      w.onerror = () => { shell._termRestarts.push(now); finish({ ok: false, code: 'ERR_TRAP', out: 'ERR_TRAP: worker terminated', via: 'alien_term.wasm' }); };
      w.postMessage({ wasm: wasmBytes, expr });
    });
  }
  if (wasmBytes) {
    try {
      const res = await evalTermWasmDirect(wasmBytes, expr);
      if (!res.ok && (res.code === 'ERR_TIMEOUT' || res.code === 'ERR_TRAP')) shell._termRestarts.push(now);
      return res;
    } catch (err) {
      shell._termRestarts.push(now);
      return { ok: false, code: 'ERR_TRAP', out: `ERR_TRAP: ${String(err?.message || err)}`, via: 'alien_term.wasm' };
    }
  }
  const ev = evalTermSexp(expr, Date.now() + (opts.watchdogMs ?? TERM_WATCHDOG_MS));
  if (!ev.ok && (ev.err.startsWith('ERR_TIMEOUT') || ev.err.startsWith('ERR_TRAP'))) shell._termRestarts.push(now);
  return ev.ok ? { ok: true, out: ev.val, via: 'js_fallback' } : { ok: false, code: ev.err.split(':')[0], out: ev.err, via: 'js_fallback' };
}

// Async AlienTerm (dom=4) command runner: routes eval <expr> through compiled alien_term.wasm (64-page Worker + 250 ms watchdog).
export async function runTermCommandAsync(shell, rawCmd, opts = {}) {
  const termLive = () => Boolean(shell.shim && !shell.shim.locked && !shell.shim.halted && !shell.shim.framedRo && shell.shim.appWindows?.has('alien-term'));
  if (!termLive()) {
    const msg = 'ERR_STATE: AlienTerm (dom=4) requires an open window in an unlocked session';
    return { ok: false, code: 'ERR_STATE', out: msg, output: [msg] };
  }
  const cmd = String(rawCmd || '').trim();
  if (!cmd.startsWith('eval ')) return runTermCommand(shell, rawCmd, opts);
  const epoch = shell._termEpoch || 0;
  const ev = await evalTermIsolatedAsync(shell, cmd.slice(5).trim(), opts);
  if (!termLive() || (shell._termEpoch || 0) !== epoch) {
    const msg = 'ERR_STATE: AlienTerm (dom=4) fenced while eval was in flight';
    return { ok: false, code: 'ERR_STATE', out: msg, output: [msg] };
  }
  const out = [ev.out];
  shell._termLines.push(`> ${cmd.slice(0, 64)}`, ...out);
  if (shell._termLines.length > 64) shell._termLines = shell._termLines.slice(-64);
  renderTermPanel(shell);
  if (!ev.ok && ev.code === 'ERR_BUDGET') {
    return { ok: false, code: 'ERR_BUDGET', out: ev.out, output: out, via: ev.via, restartsInWindow: shell._termRestarts.length };
  }
  return { ok: true, output: out, via: ev.via, code: ev.ok ? 'OK' : ev.code, restartsInWindow: shell._termRestarts.length };
}

// Synchronous AlienTerm (dom=4) command runner (non-eval commands & Node sync fallback; traps & timeouts both count against 3/60s budget).
export function runTermCommand(shell, rawCmd, opts = {}) {
  if (!shell.shim || shell.shim.locked || shell.shim.halted || shell.shim.framedRo || !shell.shim.appWindows?.has('alien-term')) {
    const msg = 'ERR_STATE: AlienTerm (dom=4) requires an open window in an unlocked session';
    return { ok: false, code: 'ERR_STATE', out: msg, output: [msg] };
  }
  const now = opts.nowMs ?? Date.now();
  shell._termRestarts = shell._termRestarts.filter((t) => now - t < TERM_RESTART_WINDOW_MS);
  const cmd = String(rawCmd || '').trim();
  if (!cmd) return { ok: true, output: [] };
  let out = [];
  if (cmd === 'help') {
    out = [
      'Commands: help | clear | whoami | caps | wm | clip | fs ls | fs cat <name> | eval <expr> | lock',
    ];
  } else if (cmd === 'clear') {
    shell._termLines = [];
    renderTermPanel(shell);
    return { ok: true, output: [] };
  } else if (cmd === 'whoami' || cmd === 'caps' || cmd === 'wm') {
    const si = shell.selfInfo('alien-term');
    if (!si || !si.ok) {
      out = [`ERR: ${si?.code || 'ERR_STATE'}`];
    } else if (cmd === 'whoami') {
      out = [si.self_label || 'alien-term (dom=4)'];
    } else if (cmd === 'caps') {
      out = [`caps: ${(Array.isArray(si.active_caps) ? si.active_caps : []).join(', ')}`];
    } else {
      const g = si.own_window_geom || { x: 0, y: 0, w: 0, h: 0 };
      out = [`own_window: x=${g.x} y=${g.y} w=${g.w} h=${g.h}`];
    }
  } else if (cmd === 'clip') {
    const lr = shell.clipRead('alien-term', 0);
    out = [lr?.ok ? `local_clip: ${lr.payload || '(empty)'}` : 'local_clip: (empty)'];
  } else if (cmd === 'fs ls' || cmd.startsWith('fs cat')) {
    out = ['ERR_PERM: AlienTerm (dom=4) holds zero AlienFS caps'];
  } else if (cmd === 'lock') {
    out = ['Hint: Press Ctrl+Alt+L or click Lock / SAK (dom=4 cannot trigger SAK directly).'];
  } else if (cmd.startsWith('eval ')) {
    if (shell._termRestarts.length >= TERM_RESTART_LIMIT) {
      const msg = 'ERR_BUDGET: 3 restarts in 60s exceeded';
      shell._termLines.push(`> ${cmd.slice(0, 64)}`, msg);
      if (shell._termLines.length > 64) shell._termLines = shell._termLines.slice(-64);
      renderTermPanel(shell);
      return { ok: false, code: 'ERR_BUDGET', out: msg, output: [msg], restartsInWindow: shell._termRestarts.length };
    }
    const expr = cmd.slice(5).trim();
    const ev = opts.simulateTimeout
      ? { ok: false, err: 'ERR_TIMEOUT: watchdog 250ms' }
      : (opts.simulateTrap ? { ok: false, err: 'ERR_TRAP: worker terminated' }
        : evalTermSexp(expr, Date.now() + (opts.watchdogMs ?? TERM_WATCHDOG_MS)));
    if (ev.ok) {
      out = [ev.val];
    } else {
      if (ev.err.startsWith('ERR_TIMEOUT') || ev.err.startsWith('ERR_TRAP')) shell._termRestarts.push(now);
      out = [ev.err];
    }
  } else {
    out = [`ERR_CMD: unknown command '${cmd.slice(0, 32)}'`];
  }
  shell._termLines.push(`> ${cmd.slice(0, 64)}`, ...out);
  if (shell._termLines.length > 64) shell._termLines = shell._termLines.slice(-64);
  renderTermPanel(shell);
  return { ok: true, output: out, restartsInWindow: shell._termRestarts.length };
}

export function renderTermPanel(shell) {
  if (!shell._dom || !shell._dom.termOut) return;
  const doc = shell._dom.doc;
  while (shell._dom.termOut.firstChild) shell._dom.termOut.removeChild(shell._dom.termOut.firstChild);
  for (const line of shell._termLines.slice(-24)) {
    shell._dom.termOut.appendChild(el(doc, 'div', line));
  }
}

export function mountTermPanelDom(doc, termPanel, onExec) {
  if (!termPanel || termPanel.firstChild) return { termOut: null, termInput: null };
  termPanel.appendChild(el(doc, 'div', 'AlienTerm (dom=4, --caps none)', 'v2-modal-title'));
  const termOut = el(doc, 'div', null, 'v2-term-out');
  const row = el(doc, 'div', null, 'v2-term-row');
  const inp = doc.createElement('input');
  inp.type = 'text';
  inp.className = 'v2-term-input';
  inp.setAttribute('aria-label', 'AlienTerm command');
  inp.placeholder = 'help | whoami | eval (+ 20 22)';
  const runBtn = el(doc, 'button', 'Run', 'v2-btn-confirm');
  const execInput = () => {
    const v = inp.value;
    inp.value = '';
    onExec(v);
  };
  runBtn.addEventListener('click', execInput);
  inp.addEventListener('keydown', (ev) => { if (ev.key === 'Enter') execInput(); });
  row.appendChild(inp);
  row.appendChild(runBtn);
  termPanel.appendChild(termOut);
  termPanel.appendChild(row);
  return { termOut, termInput: inp };
}
