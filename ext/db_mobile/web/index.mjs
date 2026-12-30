// AlienDB Mobile page and Worker RPC. Only the dedicated worker can prove sync access via checkCapabilities.
import * as C from './admp_codec.mjs';
export { ADMP_WASM_TOTAL_CAP, AlienDBError, DUR_CLASS_NONE, DUR_CLASS_POWER, DUR_CLASS_TERM, DUR_MODE_FULL,
  DUR_MODE_NONE, DUR_MODE_NORMAL, I61_MAX, I61_MIN, OP, PROFILE_CORE, PROFILE_FULL, PROFILE_LOCAL, PROFILE_SEARCH,
  STATUS, U60_MAX, assertI61, assertU60, hasWebCodec, initWebCodec } from './admp_codec.mjs';
const { assertI61, dbErr, toOwnedBytes, takeHead } = C;
const poisoned = (m = 'transport terminated') => dbErr('handle-poisoned', m), isFn = (v) => typeof v === 'function';
const queued = (q) => q.h < q.a.length, step = (value, done = false) => ({ value, done });
const TAIL_CALL_PROBE = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 1, 4, 1, 96, 0, 0, 3, 2, 1, 0,
  10, 6, 1, 4, 0, 18, 0, 11]);
export function checkPlatformSupport(env = globalThis, { allowInsecureTestHost = false } = {}) {
  const secureContext = !!allowInsecureTestHost || env.isSecureContext === true, nav = env.navigator;
  let wasmTailCalls = false;
  try { wasmTailCalls = env.WebAssembly?.validate?.(TAIL_CALL_PROBE) === true; } catch {}
  const opfs = isFn(nav?.storage?.getDirectory) && (env.window != null || C.hasSyncAccessHandle(env));
  const webLocks = isFn(nav?.locks?.request), worker = env.window == null || isFn(env.Worker);
  const missing = [!secureContext && 'secure-context', !wasmTailCalls && 'wasm-tail-calls',
    !opfs && 'opfs-sync-access-handle', !webLocks && 'web-locks', !worker && 'worker'].filter(Boolean);
  return { supported: !missing.length, missing, details: { secureContext, wasmTailCalls, opfs, webLocks, worker } };
}
async function persist(e) { try { return await e.navigator?.storage?.persist?.() === true; } catch { return false; } }
class AsyncEventQueue {
  constructor(c) { this._buf = { a: [], h: 0 }; this._wait = { a: [], h: 0 }; this._ended = false; this._onCancel = c; }
  push(v) { if (!this._ended) { if (queued(this._wait)) takeHead(this._wait)(step(v)); else this._buf.a.push(v); } }
  end(fin) {
    if (this._ended) return;
    if (fin !== undefined) this.push(fin); this._ended = true;
    while (queued(this._wait)) takeHead(this._wait)(step(undefined, true));
  }
  [Symbol.asyncIterator]() {
    const s = this;
    return {
      next: () => queued(s._buf) ? Promise.resolve(step(takeHead(s._buf)))
        : s._ended ? Promise.resolve(step(undefined, true)) : new Promise((r) => s._wait.a.push(r)),
      async return() { if (!s._ended) { s.end(); await s._onCancel(); } return step(undefined, true); },
    };
  }
}
class WorkerTransport {
  constructor({ host = null, port = null, workerUrl: url = null, WorkerCtor = null, transient = false } = {}) {
    const dispatch = host ? C.buildRpcDispatch(host, { destroy: (a) => host.destroy(a.name, a),
      maintainCheckpoint: (a) => host.maintainCheckpoint(a.dbId, { cancelToken: a.cancelToken }) }) : null;
    Object.defineProperty(this, 'transient', { __proto__: null, value: transient });
    Object.assign(this, { _host: host, _dispatch: dispatch, _port: port, _worker: null, _nextRpcId: 1,
      _nextStreamId: 1, _pending: new Map(), _streams: new Map(), _capabilitiesChecked: false, _terminated: false });
    if (!host && !port) {
      if (!isFn(WorkerCtor)) throw dbErr('unsupported-platform', 'Worker unavailable');
      this._port = this._worker = new WorkerCtor(url ?? new URL('./worker.mjs', import.meta.url), { type: 'module' });
    }
    if (!host) this._bindPort(this._port);
  }
  _fail(err, reason = 'trapped') {
    if (this._terminated) return; this._terminated = reason;
    if (shared?.transport === this) shared = null; const w = this._worker;
    if (w) { try { if (isFn(w.terminate)) w.terminate(); } catch {} this._worker = this._port = null; }
    for (const p of this._pending.values()) p.reject(err); this._pending.clear();
    for (const s of this._streams.values()) { try { s.end(reason); } catch {} } this._streams.clear();
  }
  terminate() { this._fail(poisoned(), 'closed'); }
  async ensureCapabilities() {
    if (!this._capabilitiesChecked) { await this.call('checkCapabilities', {}); this._capabilitiesChecked = true; }
  }
  _bindPort(port) {
    const onMsg = (ev) => {
      const msg = ev && typeof ev === 'object' && 'data' in ev ? ev.data : ev;
      if (!msg || typeof msg !== 'object') return; const type = msg.type;
      if (type === 'stream-event' || type === 'stream-end') { const id = msg.streamId, s = this._streams.get(id);
        if (type === 'stream-event') s?.emit(msg.event); else if (s) { this._streams.delete(id); s.end(msg.reason); }
        return; }
      const p = this._pending.get(msg.id); if (!p) return; this._pending.delete(msg.id);
      if (msg.ok === true) p.resolve(msg.result);
      else { const e = msg.error; p.reject(dbErr(e?.code || 'protocol-error', e?.message || 'err', e?.status || 0)); }
    };
    const onErr = (ev) => this._fail(poisoned(`worker: ${ev?.message || ev?.type || 'error'}`));
    if (isFn(port.addEventListener)) {
      port.addEventListener('message', onMsg); port.addEventListener('error', onErr);
      port.addEventListener('messageerror', onErr); if (isFn(port.start)) port.start();
    } else Object.assign(port, { onmessage: onMsg, onerror: onErr, onmessageerror: onErr });
  }
  async call(cmd, args) {
    if (this._terminated) throw poisoned(); const d = this._dispatch;
    if (d && (typeof cmd !== 'string' || !Object.hasOwn(d, cmd))) throw dbErr('bad-argument', `cmd ${cmd}`);
    if (d) return await d[cmd](args); const id = this._nextRpcId++;
    return await new Promise((resolve, reject) => {
      this._pending.set(id, { resolve, reject });
      try { this._port.postMessage({ id, cmd, args }); } catch (e) {
        this._pending.delete(id); reject(poisoned(`postMessage: ${C.errStr(e)}`)); }
    });
  }
  nextToken() { return this._nextRpcId++; }
  postCancelCheckpoint(dbId, tok) {
    if (this._terminated) return; if (this._host) this._host.cancelCheckpoint(dbId, tok);
    else this._port.postMessage({ type: 'cancel-checkpoint', dbId, cancelToken: tok });
  }
  async subscribeStream(dbId, spec, obs) {
    if (this._host) return await this._host.subscribe(dbId, spec, obs);
    const id = this._nextStreamId++; this._streams.set(id, obs);
    try { return await this.call('subscribe', { dbId, spec, streamId: id }); } catch (e) {
      this._streams.delete(id); throw e; }
  }
}
let shared = null;
export function disposeSharedWorker() { shared?.transport.terminate(); }
function getTransport(options = {}) {
  const o = options ?? {}, host = o.host, port = host ? null : o.port;
  if (host || port) return new WorkerTransport({ host, port, transient: false });
  const env = o.env ?? globalThis;
  const sup = checkPlatformSupport(env, { allowInsecureTestHost: !!o.allowInsecureTestHost });
  if (!sup.supported) throw dbErr('unsupported-platform', `missing: ${sup.missing.join(', ')}`, 0, sup);
  const url = o.workerUrl ?? null, key = url ? String(url) : 'default';
  const share = !o.dedicatedWorker && (!shared || shared.key === key);
  if (share && shared) return shared.transport;
  const transport = new WorkerTransport({ workerUrl: url, WorkerCtor: env.Worker, transient: !share });
  if (share && !transport._terminated) shared = { transport, key }; return transport;
}
const OPT_CLS = { __proto__: null, host: 0, port: 0, env: 0, workerUrl: 0, dedicatedWorker: 0, allowInsecureTestHost: 0,
  wasmUrl: 1, codecWasmUrl: 1, sealWasmUrl: 1, wasmBytes: 2, codecWasmBytes: 2, sealWasmBytes: 2, seal: 3 };
function sanitizeOptions(options = {}) {
  const clean = { __proto__: null }, src = options ?? {};
  try {
    for (const k of Object.keys(src)) {
      const c = OPT_CLS[k] ?? 4; if (c === 0) continue; const v = src[k];
      clean[k] = c === 1 && v != null ? String(v)
        : c === 2 && v != null && !(v instanceof WebAssembly.Module) ? toOwnedBytes(v) : c === 3 ? C.snapSealCfg(v) : v;
    }
    return clean;
  } catch (e) { C.wipeSealCfg(clean.seal); throw e; }
}
export class AlienDBMobile {
  constructor(t, meta, { isTransientWorker = t instanceof WorkerTransport && t.transient } = { __proto__: null }) {
    Object.assign(this, { _transport: t, _isTransientWorker: isTransientWorker, _dbId: meta.dbId, name: meta.name,
      profile: meta.profile, readOnly: !!meta.readOnly, durabilityDegraded: !!meta.durabilityDegraded,
      persisted: !!meta.persisted, manifestGeneration: meta.manifestGeneration ?? 0n, _closed: false });
  }
  static checkPlatformSupport(env = globalThis, opts) { return checkPlatformSupport(env, opts); }
  static disposeSharedWorker() { disposeSharedWorker(); }
  static async _withClean(opts, wantPersist, keepOpen, fn) {
    let clean = null, transport = null, ok = false;
    try {
      clean = sanitizeOptions(opts); transport = getTransport(opts); await transport.ensureCapabilities();
      if (wantPersist) await transport.call('setPersisted', { persisted: await persist(opts?.env ?? globalThis) });
      const res = await fn(transport, clean); ok = true; return res;
    } finally { if (transport?.transient && (!ok || !keepOpen)) transport.terminate(); C.wipeSealCfg(clean?.seal); }
  }
  static create(opts) { return AlienDBMobile._withClean(opts, true, false, (t, c) => t.call('create', c)); }
  static open(opts) {
    return AlienDBMobile._withClean(opts, true, true, async (t, c) => new AlienDBMobile(t, await t.call('open', c))); }
  static destroy(name, opts = {}) {
    return AlienDBMobile._withClean(opts, false, false, (t, c) => (c.name = name, t.call('destroy', c))); }
  _c(cmd, ex) { return this._transport.call(cmd, { dbId: this._dbId, ...ex }); }
  write(ops, options = {}) { return this._c('write', { ops, options }); }
  async get(t, pk) { assertI61(t, 'tableId'); assertI61(pk, 'pk'); return await this._c('get', { tableId: t, pk }); }
  async syncCreateGroup(g) { assertI61(g, 'groupId'); return await this._c('syncCreateGroup', { groupId: g }); }
  async syncJoin(g) { assertI61(g, 'groupId'); return await this._c('syncJoin', { groupId: g }); }
  async syncPass(peerId, passId, budgetRoundTrips = 16n) {
    assertI61(passId, 'passId'); assertI61(budgetRoundTrips, 'budgetRoundTrips');
    return await this._c('syncPass', { peerId, passId, budgetRoundTrips });
  }
  async maintainCheckpoint(options = {}) {
    const t = this._transport, sig = options?.signal ?? null;
    if (sig?.aborted) throw dbErr('aborted', 'checkpoint aborted');
    const tok = t.nextToken(), onAb = sig ? () => t.postCancelCheckpoint(this._dbId, tok) : null;
    if (onAb) sig.addEventListener('abort', onAb, { once: true });
    try { return await this._c('maintainCheckpoint', { cancelToken: tok }); } finally {
      if (onAb) sig.removeEventListener('abort', onAb); }
  }
  subscribe(spec) {
    let subId = null, cancelled = false; const unsub = (s) => this._c('unsubscribe', { subId: s });
    const q = new AsyncEventQueue(async () => { cancelled = true;
      if (subId !== null) { const s = subId; subId = null; await unsub(s); } });
    const obs = { emit: (ev) => q.push(ev), end: (reason) => q.end({ type: 'closed', reason }) };
    this._transport.subscribeStream(this._dbId, spec, obs).then(
      (r) => { if (cancelled) unsub(r.subscriptionId).catch(() => {}); else subId = r.subscriptionId; },
      () => obs.end(this._transport._terminated || 'closed'));
    return q;
  }
  async close() {
    if (this._closed) return; this._closed = true;
    try { await this._c('close'); } finally { if (this._isTransientWorker) this._transport.terminate(); }
  }
}
C.roProps(AlienDBMobile, 'closed dbId', true); // configurable, as class getters are
for (const s of C.RPC_SPEC.join(' ').split(' ')) { const [k, x, y] = s.split(':');
  AlienDBMobile.prototype[k] = y ? function (a, b) { return this._c(k, { [x]: a, [y]: b }); }
    : x ? function (a) { return this._c(k, { [x]: a }); } : function () { return this._c(k); }; }
