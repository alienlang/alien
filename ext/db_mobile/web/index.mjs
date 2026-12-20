/**
 * AlienDB Mobile main-thread zero-dependency Web ESM SDK (Design sections 2, 5.4, 5.6; Storage Design section 7.1).
 * Thin browser API shim: feature-floor probe, `navigator.storage.persist()`, Dedicated Worker /
 * MessagePort RPC transport, `AbortSignal` cancellation forwarding, and `AsyncIterable` live queries.
 */

import {
  ADMP_WASM_TOTAL_CAP, AlienDBError, DUR_CLASS_NONE, DUR_CLASS_POWER, DUR_CLASS_TERM,
  DUR_MODE_FULL, DUR_MODE_NONE, DUR_MODE_NORMAL, I61_MAX, I61_MIN, OP,
  PROFILE_CORE, PROFILE_FULL, PROFILE_LOCAL, PROFILE_SEARCH, STATUS, U60_MAX,
  assertI61, assertU60, hasWebCodec, initWebCodec,
} from './admp_codec.mjs';

export {
  ADMP_WASM_TOTAL_CAP, AlienDBError, DUR_CLASS_NONE, DUR_CLASS_POWER, DUR_CLASS_TERM,
  DUR_MODE_FULL, DUR_MODE_NONE, DUR_MODE_NORMAL, I61_MAX, I61_MIN, OP,
  PROFILE_CORE, PROFILE_FULL, PROFILE_LOCAL, PROFILE_SEARCH, STATUS, U60_MAX,
  assertI61, assertU60, hasWebCodec, initWebCodec,
};

// Minimal 26-byte valid WebAssembly module containing `return_call 0` (opcode 0x12).
const WASM_TAIL_CALL_PROBE = new Uint8Array([
  0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
  0x01, 0x04, 0x01, 0x60, 0x00, 0x00, 0x03, 0x02, 0x01, 0x00,
  0x0a, 0x06, 0x01, 0x04, 0x00, 0x12, 0x00, 0x0b,
]);

/** Verify Design section 2 Web feature floor (secure context, Wasm tail calls, OPFS sync handles, Web Locks). */
export function checkPlatformSupport(env = globalThis, { allowInsecureTestHost = false } = {}) {
  const secureContext = allowInsecureTestHost ? true : env.isSecureContext === true;
  let wasmTailCalls = false;
  try { wasmTailCalls = typeof env.WebAssembly?.validate === 'function' && env.WebAssembly.validate(WASM_TAIL_CALL_PROBE); } catch { wasmTailCalls = false; }
  const nav = env.navigator;
  const opfs = Boolean(
    typeof nav?.storage?.getDirectory === 'function' &&
    (env.FileSystemSyncAccessHandle !== undefined || typeof env.FileSystemFileHandle?.prototype?.createSyncAccessHandle === 'function'),
  );
  const webLocks = typeof nav?.locks?.request === 'function';
  const missing = [];
  if (!secureContext) missing.push('secure-context');
  if (!wasmTailCalls) missing.push('wasm-tail-calls');
  if (!opfs) missing.push('opfs-sync-access-handle');
  if (!webLocks) missing.push('web-locks');
  return { supported: missing.length === 0, missing, details: { secureContext, wasmTailCalls, opfs, webLocks } };
}

async function requestPersistentStorage(env = globalThis) {
  try { if (typeof env.navigator?.storage?.persist === 'function') return Boolean(await env.navigator.storage.persist()); } catch { /* ignore */ }
  return false;
}

class AsyncEventQueue {
  constructor(onCancel) {
    this._buffer = []; this._bufHead = 0;
    this._waiters = []; this._waitHead = 0;
    this._ended = false; this._onCancel = onCancel;
  }
  _takeWaiter() {
    const w = this._waiters[this._waitHead++];
    this._waiters[this._waitHead - 1] = undefined;
    if (this._waitHead === this._waiters.length) { this._waiters.length = 0; this._waitHead = 0; }
    else if (this._waitHead >= 64 && this._waitHead * 2 >= this._waiters.length) {
      this._waiters = this._waiters.slice(this._waitHead); this._waitHead = 0;
    }
    return w;
  }
  _takeBuffered() {
    const item = this._buffer[this._bufHead++];
    this._buffer[this._bufHead - 1] = undefined;
    if (this._bufHead === this._buffer.length) { this._buffer.length = 0; this._bufHead = 0; }
    else if (this._bufHead >= 64 && this._bufHead * 2 >= this._buffer.length) {
      this._buffer = this._buffer.slice(this._bufHead); this._bufHead = 0;
    }
    return item;
  }
  push(item) {
    if (this._ended) return;
    if (this._waitHead < this._waiters.length) this._takeWaiter().resolve({ value: item, done: false });
    else this._buffer.push(item);
  }
  end(finalEvent) {
    if (this._ended) return;
    if (finalEvent !== undefined) this.push(finalEvent);
    this._ended = true;
    while (this._waitHead < this._waiters.length) this._takeWaiter().resolve({ value: undefined, done: true });
  }
  [Symbol.asyncIterator]() {
    const self = this;
    return {
      next() {
        if (self._bufHead < self._buffer.length) return Promise.resolve({ value: self._takeBuffered(), done: false });
        if (self._ended) return Promise.resolve({ value: undefined, done: true });
        return new Promise((resolve) => self._waiters.push({ resolve }));
      },
      async return() {
        self.end();
        if (self._onCancel) await self._onCancel();
        return { value: undefined, done: true };
      },
    };
  }
}

const HOST_DISPATCH = Object.assign(Object.create(null), {
  checkCapabilities: (h) => h.checkCapabilities(),
  initCodec: (h, a) => h.initCodec(a),
  setPersisted: (h, a) => { h.setPersisted(Boolean(a?.persisted)); return { persisted: h.persisted }; },
  create: (h, a) => h.create(a),
  open: (h, a) => h.open(a),
  destroy: (h, a) => h.destroy(a.name),
  newId: (h, a) => h.newId(a.dbId),
  write: (h, a) => h.write(a.dbId, a.ops, a.options),
  flush: (h, a) => h.flush(a.dbId),
  get: (h, a) => h.get(a.dbId, a.tableId, a.pk),
  query: (h, a) => h.query(a.dbId, a.spec),
  search: (h, a) => h.search(a.dbId, a.req),
  vectorSearch: (h, a) => h.vectorSearch(a.dbId, a.req),
  maintain: (h, a) => h.maintain(a.dbId, a.args),
  setSegFormat: (h, a) => h.setSegFormat(a.dbId, a.segFormat),
  maintainCheckpoint: (h, a) => h.maintainCheckpoint(a.dbId, { cancelToken: a.cancelToken }),
  cancelCheckpoint: (h, a) => h.cancelCheckpoint(a.dbId, a.cancelToken),
  syncCreateGroup: (h, a) => h.syncCreateGroup(a.dbId, a.groupId),
  syncJoin: (h, a) => h.syncJoin(a.dbId, a.groupId),
  syncPass: (h, a) => h.syncPass(a.dbId, a.peerId, a.passId, a.budgetRoundTrips),
  syncStep: (h, a) => h.syncStep(a.dbId, a.req),
  syncAbort: (h, a) => h.syncAbort(a.dbId, a.peerId),
  syncSeal: (h, a) => h.syncSeal(a.dbId, a.direction, a.rawAdmc),
  syncOpen: (h, a) => h.syncOpen(a.dbId, a.expectedDir, a.sealedEnv),
  stats: (h, a) => h.stats(a.dbId),
  poll: (h, a) => h.poll(a.dbId),
  unsubscribe: (h, a) => h.unsubscribe(a.dbId, a.subId),
  close: (h, a) => h.close(a.dbId),
});

class WorkerTransport {
  constructor({ host = null, port = null, workerUrl = null, WorkerCtor = null } = {}) {
    this._host = host;
    this._port = port;
    this._worker = null;
    this._nextRpcId = 1;
    this._nextStreamId = 1;
    this._pending = new Map();
    this._streams = new Map();
    this._capabilitiesChecked = false;
    this._terminated = false;
    if (!this._host) {
      if (!this._port) {
        const Ctor = WorkerCtor ?? globalThis.Worker;
        if (typeof Ctor !== 'function') throw new AlienDBError('unsupported-platform', 'Dedicated Worker constructor is unavailable');
        this._worker = new Ctor(workerUrl ?? new URL('./worker.mjs', import.meta.url), { type: 'module' });
        this._port = this._worker;
      }
      this._bindPort(this._port);
    }
  }

  get terminated() { return this._terminated; }

  _failTransport(err) {
    if (this._terminated) return;
    this._terminated = true;
    if (this._worker) {
      try { if (typeof this._worker.terminate === 'function') this._worker.terminate(); } catch { /* ignore */ }
      this._worker = null; this._port = null;
    }
    if (sharedWorkerState && sharedWorkerState.transport === this) sharedWorkerState = null;
    for (const p of this._pending.values()) p.reject(err);
    this._pending.clear();
    for (const s of this._streams.values()) { try { s.end('closed'); } catch { /* ignore */ } }
    this._streams.clear();
  }

  terminate() { this._failTransport(new AlienDBError('handle-poisoned', 'worker transport terminated')); }

  async ensureCapabilities() {
    if (this._capabilitiesChecked) return;
    await this.call('checkCapabilities', {});
    this._capabilitiesChecked = true;
  }

  _bindPort(port) {
    const onMessage = (ev) => {
      const msg = ev.data ?? ev;
      if (!msg || typeof msg !== 'object') return;
      if (msg.type === 'stream-event') { this._streams.get(msg.streamId)?.emit(msg.event); return; }
      if (msg.type === 'stream-end') {
        const s = this._streams.get(msg.streamId);
        if (s) { this._streams.delete(msg.streamId); s.end(msg.reason); }
        return;
      }
      const p = this._pending.get(msg.id);
      if (!p) return;
      this._pending.delete(msg.id);
      if (msg.ok) p.resolve(msg.result);
      else p.reject(new AlienDBError(msg.error?.code || 'protocol-error', msg.error?.message || 'worker error', msg.error?.status || 0));
    };
    const onErr = (ev) => this._failTransport(new AlienDBError('handle-poisoned', `worker transport failed: ${ev?.message || ev?.type || 'worker transport error'}`));
    if (typeof port.addEventListener === 'function') {
      port.addEventListener('message', onMessage);
      port.addEventListener('error', onErr);
      port.addEventListener('messageerror', onErr);
      if (typeof port.start === 'function') port.start();
    } else { port.onmessage = onMessage; port.onerror = onErr; port.onmessageerror = onErr; }
  }

  async call(cmd, args) {
    if (this._terminated) throw new AlienDBError('handle-poisoned', 'worker transport is terminated');
    if (this._host) {
      if (typeof cmd !== 'string' || !Object.hasOwn(HOST_DISPATCH, cmd)) {
        throw new AlienDBError('bad-argument', `unknown host command ${cmd}`);
      }
      return await HOST_DISPATCH[cmd](this._host, args);
    }
    const id = this._nextRpcId++;
    return await new Promise((resolve, reject) => {
      this._pending.set(id, { resolve, reject });
      try { this._port.postMessage({ id, cmd, args }); } catch (err) {
        this._pending.delete(id);
        reject(new AlienDBError('handle-poisoned', `worker postMessage failed: ${err instanceof Error ? err.message : String(err)}`));
      }
    });
  }

  nextToken() { return this._nextRpcId++; }

  postCancelCheckpoint(dbId, cancelToken) {
    if (this._terminated) return;
    if (this._host) { this._host.cancelCheckpoint(dbId, cancelToken); return; }
    this._port.postMessage({ type: 'cancel-checkpoint', dbId, cancelToken });
  }

  subscribeStream(dbId, spec, observer) {
    if (this._host) return this._host.subscribe(dbId, spec, observer);
    const streamId = this._nextStreamId++;
    this._streams.set(streamId, observer);
    return this.call('subscribe', { dbId, spec, streamId }).catch((err) => { this._streams.delete(streamId); throw err; });
  }
}

let sharedWorkerState = null;

/** Explicitly terminate and clear the shared module-level Worker transport (if created). */
export function disposeSharedWorker() {
  if (sharedWorkerState) { const st = sharedWorkerState; sharedWorkerState = null; st.transport.terminate(); }
}

function getTransportAndCheckSupport(options = {}) {
  if (options.host) return { transport: new WorkerTransport({ host: options.host }), isShared: false, isTransientWorker: false };
  if (options.port) return { transport: new WorkerTransport({ port: options.port }), isShared: false, isTransientWorker: false };
  const env = options.env ?? globalThis;
  const support = checkPlatformSupport(env, { allowInsecureTestHost: Boolean(options.allowInsecureTestHost) });
  if (!support.supported) {
    throw new AlienDBError('unsupported-platform', `missing required Web platform features: ${support.missing.join(', ')}`, 0, support);
  }
  const workerUrl = options.workerUrl ?? null, workerUrlKey = workerUrl ? String(workerUrl) : 'default';
  const WorkerCtor = env.Worker ?? globalThis.Worker;
  if (options.dedicatedWorker) return { transport: new WorkerTransport({ workerUrl, WorkerCtor }), isShared: false, isTransientWorker: true };
  if (sharedWorkerState && !sharedWorkerState.transport.terminated && sharedWorkerState.workerUrlKey === workerUrlKey) {
    return { transport: sharedWorkerState.transport, isShared: true, isTransientWorker: false };
  }
  if (sharedWorkerState && sharedWorkerState.workerUrlKey !== workerUrlKey) {
    return { transport: new WorkerTransport({ workerUrl, WorkerCtor }), isShared: false, isTransientWorker: true };
  }
  const transport = new WorkerTransport({ workerUrl, WorkerCtor });
  sharedWorkerState = { transport, workerUrlKey, activeDbs: 0 };
  return { transport, isShared: true, isTransientWorker: false };
}

function sanitizeWorkerOptions(options = {}) {
  const clean = { ...options };
  for (const k of ['host', 'port', 'env', 'workerUrl', 'dedicatedWorker', 'allowInsecureTestHost']) delete clean[k];
  if (clean.wasmUrl != null) clean.wasmUrl = String(clean.wasmUrl);
  if (clean.sealWasmUrl != null) clean.sealWasmUrl = String(clean.sealWasmUrl);
  if (clean.codecWasmUrl != null) clean.codecWasmUrl = String(clean.codecWasmUrl);
  return clean;
}

export class AlienDBMobile {
  constructor(transport, meta, { isShared = false, isTransientWorker = false } = {}) {
    this._transport = transport;
    this._isShared = isShared;
    this._isTransientWorker = isTransientWorker;
    this._dbId = meta.dbId;
    this.name = meta.name;
    this.profile = meta.profile;
    this.readOnly = Boolean(meta.readOnly);
    this.durabilityDegraded = Boolean(meta.durabilityDegraded);
    this.persisted = Boolean(meta.persisted);
    this.manifestGeneration = meta.manifestGeneration ?? 0n;
    this._closed = false;
  }

  get closed() { return this._closed; }
  get dbId() { return this._dbId; }
  static checkPlatformSupport(env = globalThis, opts = undefined) { return checkPlatformSupport(env, opts); }
  static disposeSharedWorker() { disposeSharedWorker(); }

  static async create(options) {
    const { transport, isTransientWorker } = getTransportAndCheckSupport(options);
    try {
      await transport.ensureCapabilities();
      await transport.call('setPersisted', { persisted: await requestPersistentStorage(options.env ?? globalThis) });
      return await transport.call('create', sanitizeWorkerOptions(options));
    } finally { if (isTransientWorker) transport.terminate(); }
  }

  static async open(options) {
    const { transport, isShared, isTransientWorker } = getTransportAndCheckSupport(options);
    try {
      await transport.ensureCapabilities();
      await transport.call('setPersisted', { persisted: await requestPersistentStorage(options.env ?? globalThis) });
      const meta = await transport.call('open', sanitizeWorkerOptions(options));
      if (isShared && sharedWorkerState && sharedWorkerState.transport === transport) sharedWorkerState.activeDbs++;
      return new AlienDBMobile(transport, meta, { isShared, isTransientWorker });
    } catch (err) { if (isTransientWorker) transport.terminate(); throw err; }
  }

  static async destroy(name, options = {}) {
    const { transport, isTransientWorker } = getTransportAndCheckSupport(options);
    try {
      await transport.ensureCapabilities();
      await transport.call('destroy', { name });
    } finally { if (isTransientWorker) transport.terminate(); }
  }

  newId() { return this._transport.call('newId', { dbId: this._dbId }); }
  write(ops, options = {}) { return this._transport.call('write', { dbId: this._dbId, ops, options }); }
  flush() { return this._transport.call('flush', { dbId: this._dbId }); }
  async get(tableId, pk) { assertI61(tableId, 'tableId'); assertI61(pk, 'pk'); return await this._transport.call('get', { dbId: this._dbId, tableId, pk }); }
  query(spec) { return this._transport.call('query', { dbId: this._dbId, spec }); }
  search(req) { return this._transport.call('search', { dbId: this._dbId, req }); }
  vectorSearch(req) { return this._transport.call('vectorSearch', { dbId: this._dbId, req }); }
  maintain(args) { return this._transport.call('maintain', { dbId: this._dbId, args }); }
  setSegFormat(segFormat) { return this._transport.call('setSegFormat', { dbId: this._dbId, segFormat }); }
  stats() { return this._transport.call('stats', { dbId: this._dbId }); }
  poll() { return this._transport.call('poll', { dbId: this._dbId }); }
  async syncCreateGroup(groupId) { assertI61(groupId, 'groupId'); return await this._transport.call('syncCreateGroup', { dbId: this._dbId, groupId }); }
  async syncJoin(groupId) { assertI61(groupId, 'groupId'); return await this._transport.call('syncJoin', { dbId: this._dbId, groupId }); }
  async syncPass(peerId, passId, budgetRoundTrips = 16n) {
    assertI61(passId, 'passId'); assertI61(budgetRoundTrips, 'budgetRoundTrips');
    return await this._transport.call('syncPass', { dbId: this._dbId, peerId, passId, budgetRoundTrips });
  }
  syncStep(req) { return this._transport.call('syncStep', { dbId: this._dbId, req }); }
  syncAbort(peerId) { return this._transport.call('syncAbort', { dbId: this._dbId, peerId }); }
  syncSeal(direction, rawAdmc) { return this._transport.call('syncSeal', { dbId: this._dbId, direction, rawAdmc }); }
  syncOpen(expectedDir, sealedEnv) { return this._transport.call('syncOpen', { dbId: this._dbId, expectedDir, sealedEnv }); }

  async maintainCheckpoint(options = {}) {
    const signal = options?.signal ?? null;
    if (signal && signal.aborted) throw new AlienDBError('aborted', 'checkpoint aborted before dispatch');
    const cancelToken = this._transport.nextToken();
    const onAbort = signal ? () => this._transport.postCancelCheckpoint(this._dbId, cancelToken) : null;
    if (signal && onAbort) signal.addEventListener('abort', onAbort, { once: true });
    try { return await this._transport.call('maintainCheckpoint', { dbId: this._dbId, cancelToken }); }
    finally { if (signal && onAbort) signal.removeEventListener('abort', onAbort); }
  }

  subscribe(spec) {
    let subId = null, cancelled = false;
    const queue = new AsyncEventQueue(async () => {
      cancelled = true;
      if (subId !== null) { const sid = subId; subId = null; await this._transport.call('unsubscribe', { dbId: this._dbId, subId: sid }); }
    });
    const observer = { emit: (ev) => queue.push(ev), end: (reason) => queue.end({ type: 'closed', reason }) };
    this._transport.subscribeStream(this._dbId, spec, observer).then(
      (res) => { if (cancelled) this._transport.call('unsubscribe', { dbId: this._dbId, subId: res.subscriptionId }).catch(() => {}); else subId = res.subscriptionId; },
      () => queue.end({ type: 'closed', reason: 'closed' }),
    );
    return queue;
  }

  async close() {
    if (this._closed) return;
    this._closed = true;
    try { await this._transport.call('close', { dbId: this._dbId }); } finally {
      if (this._isTransientWorker) this._transport.terminate();
      else if (this._isShared && sharedWorkerState && sharedWorkerState.transport === this._transport) {
        sharedWorkerState.activeDbs = Math.max(0, sharedWorkerState.activeDbs - 1);
      }
    }
  }
}
