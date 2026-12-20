/**
 * AlienDB Mobile main-thread zero-dependency Web ESM SDK (Design sections 2, 5.4, 5.6; Storage Design section 7.1).
 * Thin browser API shim: feature-floor probe, `navigator.storage.persist()`, Dedicated Worker /
 * MessagePort RPC transport, `AbortSignal` cancellation forwarding, and `AsyncIterable` live queries.
 */

import { AlienDBError, assertI61 } from './admp_codec.mjs';
export {
  ADMP_WASM_TOTAL_CAP, AlienDBError, DUR_CLASS_NONE, DUR_CLASS_POWER, DUR_CLASS_TERM,
  DUR_MODE_FULL, DUR_MODE_NONE, DUR_MODE_NORMAL, I61_MAX, I61_MIN, OP,
  PROFILE_CORE, PROFILE_FULL, PROFILE_LOCAL, PROFILE_SEARCH, STATUS, U60_MAX,
  assertI61, assertU60, hasWebCodec, initWebCodec,
} from './admp_codec.mjs';

// Minimal 26-byte valid WebAssembly module containing `return_call 0` (opcode 0x12).
const WASM_TAIL_CALL_PROBE = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 1, 4, 1, 96, 0, 0, 3, 2, 1, 0, 10, 6, 1, 4, 0, 18, 0, 11]);

export function checkPlatformSupport(env = globalThis, { allowInsecureTestHost = false } = {}) {
  const secureContext = allowInsecureTestHost ? true : env.isSecureContext === true;
  let wasmTailCalls = false;
  try { wasmTailCalls = typeof env.WebAssembly?.validate === 'function' && env.WebAssembly.validate(WASM_TAIL_CALL_PROBE); } catch {}
  const nav = env.navigator;
  const opfs = Boolean(typeof nav?.storage?.getDirectory === 'function' &&
    (env.FileSystemSyncAccessHandle !== undefined || typeof env.FileSystemFileHandle?.prototype?.createSyncAccessHandle === 'function'));
  const webLocks = typeof nav?.locks?.request === 'function';
  const missing = [['secure-context', secureContext], ['wasm-tail-calls', wasmTailCalls], ['opfs-sync-access-handle', opfs], ['web-locks', webLocks]].filter(([, ok]) => !ok).map(([k]) => k);
  return { supported: missing.length === 0, missing, details: { secureContext, wasmTailCalls, opfs, webLocks } };
}

async function requestPersistentStorage(env = globalThis) {
  try { if (typeof env.navigator?.storage?.persist === 'function') return Boolean(await env.navigator.storage.persist()); } catch {}
  return false;
}

function takeHead(q) {
  const v = q.a[q.h++]; q.a[q.h - 1] = undefined;
  if (q.h === q.a.length) { q.a.length = 0; q.h = 0; }
  else if (q.h >= 64 && q.h * 2 >= q.a.length) { q.a = q.a.slice(q.h); q.h = 0; }
  return v;
}

class AsyncEventQueue {
  constructor(onCancel) { this._buf = { a: [], h: 0 }; this._wait = { a: [], h: 0 }; this._ended = false; this._onCancel = onCancel; }
  push(item) { if (!this._ended) { if (this._wait.h < this._wait.a.length) takeHead(this._wait)({ value: item, done: false }); else this._buf.a.push(item); } }
  end(finalEvent) {
    if (this._ended) return;
    if (finalEvent !== undefined) this.push(finalEvent);
    this._ended = true;
    while (this._wait.h < this._wait.a.length) takeHead(this._wait)({ value: undefined, done: true });
  }
  [Symbol.asyncIterator]() {
    const self = this;
    return {
      next() {
        if (self._buf.h < self._buf.a.length) return Promise.resolve({ value: takeHead(self._buf), done: false });
        return self._ended ? Promise.resolve({ value: undefined, done: true }) : new Promise((r) => self._wait.a.push(r));
      },
      async return() { self.end(); if (self._onCancel) await self._onCancel(); return { value: undefined, done: true }; },
    };
  }
}

const HOST_DISPATCH = Object.assign(Object.create(null), {
  checkCapabilities: (h) => h.checkCapabilities(), initCodec: (h, a) => h.initCodec(a), create: (h, a) => h.create(a), open: (h, a) => h.open(a), destroy: (h, a) => h.destroy(a.name),
  setPersisted: (h, a) => { h.setPersisted(Boolean(a?.persisted)); return { persisted: h.persisted }; },
  maintainCheckpoint: (h, a) => h.maintainCheckpoint(a.dbId, { cancelToken: a.cancelToken }),
  syncPass: (h, a) => h.syncPass(a.dbId, a.peerId, a.passId, a.budgetRoundTrips),
});
for (const k of ['newId', 'flush', 'stats', 'poll', 'close']) HOST_DISPATCH[k] = (h, a) => h[k](a.dbId);
for (const [k, f] of [['query', 'spec'], ['search', 'req'], ['vectorSearch', 'req'], ['maintain', 'args'], ['setSegFormat', 'segFormat'], ['cancelCheckpoint', 'cancelToken'], ['syncCreateGroup', 'groupId'], ['syncJoin', 'groupId'], ['syncStep', 'req'], ['syncAbort', 'peerId'], ['unsubscribe', 'subId']]) {
  HOST_DISPATCH[k] = (h, a) => h[k](a.dbId, a[f]);
}
for (const [k, f1, f2] of [['write', 'ops', 'options'], ['get', 'tableId', 'pk'], ['syncSeal', 'direction', 'rawAdmc'], ['syncOpen', 'expectedDir', 'sealedEnv']]) {
  HOST_DISPATCH[k] = (h, a) => h[k](a.dbId, a[f1], a[f2]);
}

class WorkerTransport {
  constructor({ host = null, port = null, workerUrl = null, WorkerCtor = null } = {}) {
    Object.assign(this, { _host: host, _port: port, _worker: null, _nextRpcId: 1, _nextStreamId: 1, _pending: new Map(), _streams: new Map(), _capabilitiesChecked: false, _terminated: false });
    if (!host) {
      if (!port) {
        const Ctor = WorkerCtor ?? globalThis.Worker;
        if (typeof Ctor !== 'function') throw new AlienDBError('unsupported-platform', 'Dedicated Worker constructor is unavailable');
        this._port = this._worker = new Ctor(workerUrl ?? new URL('./worker.mjs', import.meta.url), { type: 'module' });
      }
      this._bindPort(this._port);
    }
  }
  get terminated() { return this._terminated; }

  _failTransport(err) {
    if (this._terminated) return;
    this._terminated = true;
    if (this._worker) { try { if (typeof this._worker.terminate === 'function') this._worker.terminate(); } catch {} this._worker = this._port = null; }
    if (sharedWorkerState && sharedWorkerState.transport === this) sharedWorkerState = null;
    for (const p of this._pending.values()) p.reject(err); this._pending.clear();
    for (const s of this._streams.values()) try { s.end('closed'); } catch {} this._streams.clear();
  }
  terminate() { this._failTransport(new AlienDBError('handle-poisoned', 'worker transport terminated')); }
  async ensureCapabilities() { if (!this._capabilitiesChecked) { await this.call('checkCapabilities', {}); this._capabilitiesChecked = true; } }

  _bindPort(port) {
    const onMessage = (ev) => {
      const msg = ev.data ?? ev;
      if (!msg || typeof msg !== 'object') return;
      if (msg.type === 'stream-event') { this._streams.get(msg.streamId)?.emit(msg.event); return; }
      if (msg.type === 'stream-end') { const s = this._streams.get(msg.streamId); if (s) { this._streams.delete(msg.streamId); s.end(msg.reason); } return; }
      const p = this._pending.get(msg.id);
      if (!p) return;
      this._pending.delete(msg.id);
      if (msg.ok) p.resolve(msg.result);
      else p.reject(new AlienDBError(msg.error?.code || 'protocol-error', msg.error?.message || 'worker error', msg.error?.status || 0));
    };
    const onErr = (ev) => this._failTransport(new AlienDBError('handle-poisoned', `worker transport failed: ${ev?.message || ev?.type || 'worker transport error'}`));
    if (typeof port.addEventListener === 'function') {
      port.addEventListener('message', onMessage); port.addEventListener('error', onErr); port.addEventListener('messageerror', onErr);
      if (typeof port.start === 'function') port.start();
    } else { port.onmessage = onMessage; port.onerror = onErr; port.onmessageerror = onErr; }
  }

  async call(cmd, args) {
    if (this._terminated) throw new AlienDBError('handle-poisoned', 'worker transport is terminated');
    if (this._host) {
      if (typeof cmd !== 'string' || !Object.hasOwn(HOST_DISPATCH, cmd)) throw new AlienDBError('bad-argument', `unknown host command ${cmd}`);
      return await HOST_DISPATCH[cmd](this._host, args);
    }
    const id = this._nextRpcId++;
    return await new Promise((resolve, reject) => {
      this._pending.set(id, { resolve, reject });
      try { this._port.postMessage({ id, cmd, args }); } catch (err) {
        this._pending.delete(id); reject(new AlienDBError('handle-poisoned', `worker postMessage failed: ${err instanceof Error ? err.message : String(err)}`));
      }
    });
  }
  nextToken() { return this._nextRpcId++; }
  postCancelCheckpoint(dbId, cancelToken) { if (!this._terminated) { if (this._host) this._host.cancelCheckpoint(dbId, cancelToken); else this._port.postMessage({ type: 'cancel-checkpoint', dbId, cancelToken }); } }
  async subscribeStream(dbId, spec, observer) {
    if (this._host) return await this._host.subscribe(dbId, spec, observer);
    const streamId = this._nextStreamId++; this._streams.set(streamId, observer);
    try { return await this.call('subscribe', { dbId, spec, streamId }); } catch (err) { this._streams.delete(streamId); throw err; }
  }
}

let sharedWorkerState = null;
export function disposeSharedWorker() { if (sharedWorkerState) { const st = sharedWorkerState; sharedWorkerState = null; st.transport.terminate(); } }

function getTransportAndCheckSupport(options = {}) {
  if (options.host) return { transport: new WorkerTransport({ host: options.host }), isShared: false, isTransientWorker: false };
  if (options.port) return { transport: new WorkerTransport({ port: options.port }), isShared: false, isTransientWorker: false };
  const env = options.env ?? globalThis, support = checkPlatformSupport(env, { allowInsecureTestHost: Boolean(options.allowInsecureTestHost) });
  if (!support.supported) throw new AlienDBError('unsupported-platform', `missing required Web platform features: ${support.missing.join(', ')}`, 0, support);
  const workerUrl = options.workerUrl ?? null, key = workerUrl ? String(workerUrl) : 'default', WorkerCtor = env.Worker ?? globalThis.Worker;
  if (options.dedicatedWorker || (sharedWorkerState && sharedWorkerState.workerUrlKey !== key)) return { transport: new WorkerTransport({ workerUrl, WorkerCtor }), isShared: false, isTransientWorker: true };
  if (sharedWorkerState && !sharedWorkerState.transport.terminated) return { transport: sharedWorkerState.transport, isShared: true, isTransientWorker: false };
  const transport = new WorkerTransport({ workerUrl, WorkerCtor });
  sharedWorkerState = { transport, workerUrlKey: key, activeDbs: 0 };
  return { transport, isShared: true, isTransientWorker: false };
}

function sanitizeWorkerOptions(options = {}) {
  const clean = { ...options };
  for (const k of ['host', 'port', 'env', 'workerUrl', 'dedicatedWorker', 'allowInsecureTestHost']) delete clean[k];
  for (const k of ['wasmUrl', 'sealWasmUrl', 'codecWasmUrl']) if (clean[k] != null) clean[k] = String(clean[k]);
  return clean;
}

export class AlienDBMobile {
  constructor(transport, meta, { isShared = false, isTransientWorker = false } = {}) {
    Object.assign(this, {
      _transport: transport, _isShared: isShared, _isTransientWorker: isTransientWorker, _dbId: meta.dbId, name: meta.name, profile: meta.profile,
      readOnly: Boolean(meta.readOnly), durabilityDegraded: Boolean(meta.durabilityDegraded), persisted: Boolean(meta.persisted),
      manifestGeneration: meta.manifestGeneration ?? 0n, _closed: false,
    });
  }
  get closed() { return this._closed; }
  get dbId() { return this._dbId; }
  static checkPlatformSupport(env = globalThis, opts) { return checkPlatformSupport(env, opts); }
  static disposeSharedWorker() { disposeSharedWorker(); }

  static async _prep(options, persist) {
    const info = getTransportAndCheckSupport(options);
    try {
      await info.transport.ensureCapabilities();
      if (persist) await info.transport.call('setPersisted', { persisted: await requestPersistentStorage(options.env ?? globalThis) });
      return info;
    } catch (err) { if (info.isTransientWorker) info.transport.terminate(); throw err; }
  }
  static async create(options) {
    const { transport, isTransientWorker } = await AlienDBMobile._prep(options, true);
    try { return await transport.call('create', sanitizeWorkerOptions(options)); } finally { if (isTransientWorker) transport.terminate(); }
  }
  static async open(options) {
    const { transport, isShared, isTransientWorker } = await AlienDBMobile._prep(options, true);
    try {
      const meta = await transport.call('open', sanitizeWorkerOptions(options));
      if (isShared && sharedWorkerState && sharedWorkerState.transport === transport) sharedWorkerState.activeDbs++;
      return new AlienDBMobile(transport, meta, { isShared, isTransientWorker });
    } catch (err) { if (isTransientWorker) transport.terminate(); throw err; }
  }
  static async destroy(name, options = {}) {
    const { transport, isTransientWorker } = await AlienDBMobile._prep(options, false);
    try { await transport.call('destroy', { name }); } finally { if (isTransientWorker) transport.terminate(); }
  }

  _c(cmd, extra) { return this._transport.call(cmd, extra ? { dbId: this._dbId, ...extra } : { dbId: this._dbId }); }
  newId() { return this._c('newId'); }
  write(ops, options = {}) { return this._c('write', { ops, options }); }
  flush() { return this._c('flush'); }
  async get(tableId, pk) { assertI61(tableId, 'tableId'); assertI61(pk, 'pk'); return await this._c('get', { tableId, pk }); }
  query(spec) { return this._c('query', { spec }); }
  search(req) { return this._c('search', { req }); }
  vectorSearch(req) { return this._c('vectorSearch', { req }); }
  maintain(args) { return this._c('maintain', { args }); }
  setSegFormat(segFormat) { return this._c('setSegFormat', { segFormat }); }
  stats() { return this._c('stats'); }
  poll() { return this._c('poll'); }
  async syncCreateGroup(groupId) { assertI61(groupId, 'groupId'); return await this._c('syncCreateGroup', { groupId }); }
  async syncJoin(groupId) { assertI61(groupId, 'groupId'); return await this._c('syncJoin', { groupId }); }
  async syncPass(peerId, passId, budgetRoundTrips = 16n) { assertI61(passId, 'passId'); assertI61(budgetRoundTrips, 'budgetRoundTrips'); return await this._c('syncPass', { peerId, passId, budgetRoundTrips }); }
  syncStep(req) { return this._c('syncStep', { req }); }
  syncAbort(peerId) { return this._c('syncAbort', { peerId }); }
  syncSeal(direction, rawAdmc) { return this._c('syncSeal', { direction, rawAdmc }); }
  syncOpen(expectedDir, sealedEnv) { return this._c('syncOpen', { expectedDir, sealedEnv }); }

  async maintainCheckpoint(options = {}) {
    const signal = options?.signal ?? null;
    if (signal && signal.aborted) throw new AlienDBError('aborted', 'checkpoint aborted before dispatch');
    const cancelToken = this._transport.nextToken(), onAbort = signal ? () => this._transport.postCancelCheckpoint(this._dbId, cancelToken) : null;
    if (signal && onAbort) signal.addEventListener('abort', onAbort, { once: true });
    try { return await this._c('maintainCheckpoint', { cancelToken }); } finally { if (signal && onAbort) signal.removeEventListener('abort', onAbort); }
  }

  subscribe(spec) {
    let subId = null, cancelled = false;
    const queue = new AsyncEventQueue(async () => { cancelled = true; if (subId !== null) { const sid = subId; subId = null; await this._c('unsubscribe', { subId: sid }); } });
    const obs = { emit: (ev) => queue.push(ev), end: (reason) => queue.end({ type: 'closed', reason }) };
    this._transport.subscribeStream(this._dbId, spec, obs).then(
      (res) => { if (cancelled) this._c('unsubscribe', { subId: res.subscriptionId }).catch(() => {}); else subId = res.subscriptionId; },
      () => queue.end({ type: 'closed', reason: 'closed' }),
    );
    return queue;
  }

  async close() {
    if (this._closed) return;
    this._closed = true;
    try { await this._c('close'); } finally {
      if (this._isTransientWorker) this._transport.terminate();
      else if (this._isShared && sharedWorkerState && sharedWorkerState.transport === this._transport) sharedWorkerState.activeDbs = Math.max(0, sharedWorkerState.activeDbs - 1);
    }
  }
}
