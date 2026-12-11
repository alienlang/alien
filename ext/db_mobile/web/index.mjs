/**
 * AlienDB Mobile main-thread zero-dependency Web ESM SDK (Design §§2, 5.4, 5.6; Storage Design §7.1).
 *
 * - Validates the Web feature floor (secure context, WebAssembly tail calls, OPFS sync access
 *   handles, Web Locks) and fails closed with `unsupported-platform` when missing.
 * - Requests `navigator.storage.persist()` from the window thread and forwards the result
 *   to the dedicated Worker.
 * - Exposes `AlienDBMobile`: `create`, `open`, `destroy`, `newId`, `write`, `get`, `query`,
 *   `search`, `vectorSearch`, `subscribe` (returning an `AsyncIterable`), `maintain`, `stats`,
 *   `poll`, `close`.
 */

import {
  ADMP_WASM_TOTAL_CAP,
  AlienDBError,
  DUR_CLASS_NONE,
  DUR_CLASS_POWER,
  DUR_CLASS_TERM,
  DUR_MODE_FULL,
  DUR_MODE_NONE,
  DUR_MODE_NORMAL,
  I61_MAX,
  I61_MIN,
  OP,
  PROFILE_CORE,
  PROFILE_FULL,
  PROFILE_LOCAL,
  PROFILE_SEARCH,
  STATUS,
  U60_MAX,
  assertI61,
  assertU60,
} from './admp_codec.mjs';

export {
  ADMP_WASM_TOTAL_CAP,
  AlienDBError,
  DUR_CLASS_NONE,
  DUR_CLASS_POWER,
  DUR_CLASS_TERM,
  DUR_MODE_FULL,
  DUR_MODE_NONE,
  DUR_MODE_NORMAL,
  I61_MAX,
  I61_MIN,
  OP,
  PROFILE_CORE,
  PROFILE_FULL,
  PROFILE_LOCAL,
  PROFILE_SEARCH,
  STATUS,
  U60_MAX,
  assertI61,
  assertU60,
};

/**
 * Minimal 26-byte valid WebAssembly module containing a `return_call 0` (opcode 0x12).
 * Used to detect WebAssembly tail-call support cleanly without compiling or executing user code.
 */
const WASM_TAIL_CALL_PROBE = new Uint8Array([
  0x00, 0x61, 0x73, 0x6d, // magic
  0x01, 0x00, 0x00, 0x00, // version 1
  0x01, 0x04, 0x01, 0x60, 0x00, 0x00, // type section: () -> ()
  0x03, 0x02, 0x01, 0x00, // func section: func 0 has type 0
  0x0a, 0x06, 0x01, 0x04, 0x00, 0x12, 0x00, 0x0b, // code section: return_call 0; end
]);

/**
 * Verify the Design §2 Web feature floor:
 * secure context, WebAssembly tail calls, OPFS sync access handles, and Web Locks API.
 * Requires explicit `env.isSecureContext === true` (or `allowInsecureTestHost: true` for Node tests).
 */
export function checkPlatformSupport(env = globalThis, { allowInsecureTestHost = false } = {}) {
  const secureContext = allowInsecureTestHost ? true : env.isSecureContext === true;
  let wasmTailCalls = false;
  try {
    wasmTailCalls =
      typeof env.WebAssembly?.validate === 'function' &&
      env.WebAssembly.validate(WASM_TAIL_CALL_PROBE);
  } catch {
    wasmTailCalls = false;
  }

  const nav = env.navigator;
  const hasGetDir = typeof nav?.storage?.getDirectory === 'function';
  const hasSyncHandleProto =
    env.FileSystemSyncAccessHandle !== undefined ||
    typeof env.FileSystemFileHandle?.prototype?.createSyncAccessHandle === 'function';
  const opfs = Boolean(hasGetDir && hasSyncHandleProto);
  const webLocks = typeof nav?.locks?.request === 'function';

  const missing = [];
  if (!secureContext) missing.push('secure-context');
  if (!wasmTailCalls) missing.push('wasm-tail-calls');
  if (!opfs) missing.push('opfs-sync-access-handle');
  if (!webLocks) missing.push('web-locks');

  return {
    supported: missing.length === 0,
    missing,
    details: { secureContext, wasmTailCalls, opfs, webLocks },
  };
}

/** Request `navigator.storage.persist()` from main thread (Workers cannot call it; Design §5.6). */
async function requestPersistentStorage(env = globalThis) {
  try {
    if (typeof env.navigator?.storage?.persist === 'function') {
      return Boolean(await env.navigator.storage.persist());
    }
  } catch {
    // Ignore denied/unavailable persist() calls; report persisted=false to Worker.
  }
  return false;
}

/** AsyncIterable push queue backing `AlienDBMobile.subscribe()`. */
class AsyncEventQueue {
  constructor(onCancel) {
    this._buffer = [];
    this._waiters = [];
    this._ended = false;
    this._onCancel = onCancel;
  }

  push(item) {
    if (this._ended) return;
    if (this._waiters.length > 0) {
      const w = this._waiters.shift();
      w.resolve({ value: item, done: false });
    } else {
      this._buffer.push(item);
    }
  }

  end(finalEvent) {
    if (this._ended) return;
    if (finalEvent !== undefined) {
      this.push(finalEvent);
    }
    this._ended = true;
    while (this._waiters.length > 0) {
      const w = this._waiters.shift();
      w.resolve({ value: undefined, done: true });
    }
  }

  [Symbol.asyncIterator]() {
    const self = this;
    return {
      next() {
        if (self._buffer.length > 0) {
          return Promise.resolve({ value: self._buffer.shift(), done: false });
        }
        if (self._ended) {
          return Promise.resolve({ value: undefined, done: true });
        }
        return new Promise((resolve) => {
          self._waiters.push({ resolve });
        });
      },
      async return() {
        self.end();
        if (self._onCancel) await self._onCancel();
        return { value: undefined, done: true };
      },
    };
  }
}

/** RPC client wrapping either a browser Dedicated Worker / MessagePort or an in-process WorkerHost. */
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
      if (this._port) {
        this._bindPort(this._port);
      } else {
        const Ctor = WorkerCtor ?? globalThis.Worker;
        if (typeof Ctor !== 'function') {
          throw new AlienDBError('unsupported-platform', 'Dedicated Worker constructor is unavailable');
        }
        const url = workerUrl ?? new URL('./worker.mjs', import.meta.url);
        this._worker = new Ctor(url, { type: 'module' });
        this._port = this._worker;
        this._bindPort(this._port);
      }
    }
  }

  get terminated() {
    return this._terminated;
  }

  _failTransport(err) {
    if (this._terminated) return;
    this._terminated = true;
    if (this._worker) {
      try {
        if (typeof this._worker.terminate === 'function') this._worker.terminate();
      } catch {
        // Ignore teardown errors.
      }
      this._worker = null;
      this._port = null;
    }
    if (sharedWorkerState && sharedWorkerState.transport === this) {
      sharedWorkerState = null;
    }
    for (const p of this._pending.values()) {
      p.reject(err);
    }
    this._pending.clear();
    for (const s of this._streams.values()) {
      try { s.end('closed'); } catch { /* ignore */ }
    }
    this._streams.clear();
  }

  terminate() {
    this._failTransport(new AlienDBError('handle-poisoned', 'worker transport terminated'));
  }

  async ensureCapabilities() {
    if (this._capabilitiesChecked) return;
    await this.call('checkCapabilities', {});
    this._capabilitiesChecked = true;
  }

  _bindPort(port) {
    const onMessage = (ev) => {
      const msg = ev.data ?? ev;
      if (!msg || typeof msg !== 'object') return;
      if (msg.type === 'stream-event') {
        const s = this._streams.get(msg.streamId);
        if (s) s.emit(msg.event);
        return;
      }
      if (msg.type === 'stream-end') {
        const s = this._streams.get(msg.streamId);
        if (s) {
          this._streams.delete(msg.streamId);
          s.end(msg.reason);
        }
        return;
      }
      const p = this._pending.get(msg.id);
      if (!p) return;
      this._pending.delete(msg.id);
      if (msg.ok) {
        p.resolve(msg.result);
      } else {
        p.reject(
          new AlienDBError(
            msg.error?.code || 'protocol-error',
            msg.error?.message || 'worker error',
            msg.error?.status || 0,
          ),
        );
      }
    };
    const onTransportError = (ev) => {
      const detail = ev?.message || ev?.type || 'worker transport error';
      this._failTransport(new AlienDBError('handle-poisoned', `worker transport failed: ${detail}`));
    };
    if (typeof port.addEventListener === 'function') {
      port.addEventListener('message', onMessage);
      port.addEventListener('error', onTransportError);
      port.addEventListener('messageerror', onTransportError);
      if (typeof port.start === 'function') port.start();
    } else {
      port.onmessage = onMessage;
      port.onerror = onTransportError;
      port.onmessageerror = onTransportError;
    }
  }

  async call(cmd, args) {
    if (this._terminated) {
      throw new AlienDBError('handle-poisoned', 'worker transport is terminated');
    }
    if (this._host) {
      if (cmd === 'checkCapabilities') {
        return this._host.checkCapabilities();
      }
      if (cmd === 'setPersisted') {
        this._host.setPersisted(Boolean(args?.persisted));
        return { persisted: this._host.persisted };
      }
      if (cmd === 'create') return await this._host.create(args);
      if (cmd === 'open') return await this._host.open(args);
      if (cmd === 'destroy') return await this._host.destroy(args.name);
      if (cmd === 'newId') return await this._host.newId(args.dbId);
      if (cmd === 'write') return await this._host.write(args.dbId, args.ops, args.options);
      if (cmd === 'flush') return await this._host.flush(args.dbId);
      if (cmd === 'get') return await this._host.get(args.dbId, args.tableId, args.pk);
      if (cmd === 'query') return await this._host.query(args.dbId, args.spec);
      if (cmd === 'search') return await this._host.search(args.dbId, args.req);
      if (cmd === 'vectorSearch') return await this._host.vectorSearch(args.dbId, args.req);
      if (cmd === 'maintain') return await this._host.maintain(args.dbId, args.args);
      if (cmd === 'setSegFormat') return await this._host.setSegFormat(args.dbId, args.segFormat);
      if (cmd === 'maintainCheckpoint') {
        return await this._host.maintainCheckpoint(args.dbId, { cancelToken: args.cancelToken });
      }
      if (cmd === 'cancelCheckpoint') {
        return this._host.cancelCheckpoint(args.dbId, args.cancelToken);
      }
      if (cmd === 'syncCreateGroup') return await this._host.syncCreateGroup(args.dbId, args.groupId);
      if (cmd === 'syncJoin') return await this._host.syncJoin(args.dbId, args.groupId);
      if (cmd === 'syncPass') {
        return await this._host.syncPass(args.dbId, args.peerId, args.passId, args.budgetRoundTrips);
      }
      if (cmd === 'syncStep') return await this._host.syncStep(args.dbId, args.req);
      if (cmd === 'syncAbort') return await this._host.syncAbort(args.dbId, args.peerId);
      if (cmd === 'syncSeal') return await this._host.syncSeal(args.dbId, args.direction, args.rawAdmc);
      if (cmd === 'syncOpen') return await this._host.syncOpen(args.dbId, args.expectedDir, args.sealedEnv);
      if (cmd === 'stats') return await this._host.stats(args.dbId);
      if (cmd === 'poll') return await this._host.poll(args.dbId);
      if (cmd === 'unsubscribe') return await this._host.unsubscribe(args.dbId, args.subId);
      if (cmd === 'close') return await this._host.close(args.dbId);
      throw new AlienDBError('bad-argument', `unknown host command ${cmd}`);
    }

    const id = this._nextRpcId++;
    return await new Promise((resolve, reject) => {
      this._pending.set(id, { resolve, reject });
      try {
        this._port.postMessage({ id, cmd, args });
      } catch (err) {
        this._pending.delete(id);
        reject(
          new AlienDBError(
            'handle-poisoned',
            `worker postMessage failed: ${err instanceof Error ? err.message : String(err)}`,
          ),
        );
      }
    });
  }

  /** Allocate a monotonic client-side token (used for out-of-band AbortSignal checkpoint cancellation). */
  nextToken() {
    return this._nextRpcId++;
  }

  /** Post an out-of-band cancel-checkpoint control message bypassing _enqueue (Design §6.2). */
  postCancelCheckpoint(dbId, cancelToken) {
    if (this._terminated) return;
    if (this._host) {
      this._host.cancelCheckpoint(dbId, cancelToken);
      return;
    }
    this._port.postMessage({ type: 'cancel-checkpoint', dbId, cancelToken });
  }

  subscribeStream(dbId, spec, observer) {
    if (this._host) {
      return this._host.subscribe(dbId, spec, observer);
    }
    const streamId = this._nextStreamId++;
    this._streams.set(streamId, observer);
    return this.call('subscribe', { dbId, spec, streamId }).catch((err) => {
      this._streams.delete(streamId);
      throw err;
    });
  }
}

// Shared module-level Worker transport so per-Worker 4-slot / 256 MiB / 64-entry quarantine
// limits are enforced across create(), open(), close(), and destroy() (Storage Design §§6.4, 8).
let sharedWorkerState = null; // { transport, workerUrlKey, activeDbs }

/** Explicitly terminate and clear the shared module-level Worker transport (if created). */
export function disposeSharedWorker() {
  if (sharedWorkerState) {
    const st = sharedWorkerState;
    sharedWorkerState = null;
    st.transport.terminate();
  }
}

function getTransportAndCheckSupport(options = {}) {
  if (options.host) {
    return { transport: new WorkerTransport({ host: options.host }), isShared: false, isTransientWorker: false };
  }
  if (options.port) {
    return { transport: new WorkerTransport({ port: options.port }), isShared: false, isTransientWorker: false };
  }
  const env = options.env ?? globalThis;
  const support = checkPlatformSupport(env, {
    allowInsecureTestHost: Boolean(options.allowInsecureTestHost),
  });
  if (!support.supported) {
    throw new AlienDBError(
      'unsupported-platform',
      `missing required Web platform features: ${support.missing.join(', ')}`,
      0,
      support,
    );
  }

  const workerUrl = options.workerUrl ?? null;
  const workerUrlKey = workerUrl ? String(workerUrl) : 'default';
  const WorkerCtor = env.Worker ?? globalThis.Worker;

  if (options.dedicatedWorker) {
    return {
      transport: new WorkerTransport({ workerUrl, WorkerCtor }),
      isShared: false,
      isTransientWorker: true,
    };
  }

  if (sharedWorkerState && !sharedWorkerState.transport.terminated && sharedWorkerState.workerUrlKey === workerUrlKey) {
    return { transport: sharedWorkerState.transport, isShared: true, isTransientWorker: false };
  }

  if (sharedWorkerState && sharedWorkerState.workerUrlKey !== workerUrlKey) {
    // Different explicit workerUrl requested while another shared worker exists -> transient per-call worker.
    return {
      transport: new WorkerTransport({ workerUrl, WorkerCtor }),
      isShared: false,
      isTransientWorker: true,
    };
  }

  const transport = new WorkerTransport({ workerUrl, WorkerCtor });
  sharedWorkerState = { transport, workerUrlKey, activeDbs: 0 };
  return { transport, isShared: true, isTransientWorker: false };
}

function sanitizeWorkerOptions(options = {}) {
  const clean = { ...options };
  delete clean.host;
  delete clean.port;
  delete clean.env;
  delete clean.workerUrl;
  delete clean.dedicatedWorker;
  delete clean.allowInsecureTestHost;
  if (clean.wasmUrl !== undefined && clean.wasmUrl !== null) {
    clean.wasmUrl = String(clean.wasmUrl);
  }
  if (clean.sealWasmUrl !== undefined && clean.sealWasmUrl !== null) {
    clean.sealWasmUrl = String(clean.sealWasmUrl);
  }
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

  get closed() {
    return this._closed;
  }

  get dbId() {
    return this._dbId;
  }

  static checkPlatformSupport(env = globalThis, opts = undefined) {
    return checkPlatformSupport(env, opts);
  }

  static disposeSharedWorker() {
    disposeSharedWorker();
  }

  static async create(options) {
    const { transport, isTransientWorker } = getTransportAndCheckSupport(options);
    try {
      await transport.ensureCapabilities();
      const persisted = await requestPersistentStorage(options.env ?? globalThis);
      await transport.call('setPersisted', { persisted });
      return await transport.call('create', sanitizeWorkerOptions(options));
    } finally {
      if (isTransientWorker) transport.terminate();
    }
  }

  static async open(options) {
    const { transport, isShared, isTransientWorker } = getTransportAndCheckSupport(options);
    try {
      await transport.ensureCapabilities();
      const persisted = await requestPersistentStorage(options.env ?? globalThis);
      await transport.call('setPersisted', { persisted });
      const meta = await transport.call('open', sanitizeWorkerOptions(options));
      if (isShared && sharedWorkerState && sharedWorkerState.transport === transport) {
        sharedWorkerState.activeDbs++;
      }
      return new AlienDBMobile(transport, meta, { isShared, isTransientWorker });
    } catch (err) {
      if (isTransientWorker) transport.terminate();
      throw err;
    }
  }

  static async destroy(name, options = {}) {
    const { transport, isTransientWorker } = getTransportAndCheckSupport(options);
    try {
      await transport.ensureCapabilities();
      await transport.call('destroy', { name });
    } finally {
      if (isTransientWorker) transport.terminate();
    }
  }

  async newId() {
    return await this._transport.call('newId', { dbId: this._dbId });
  }

  async write(ops, options = {}) {
    return await this._transport.call('write', { dbId: this._dbId, ops, options });
  }

  async flush() {
    return await this._transport.call('flush', { dbId: this._dbId });
  }

  async get(tableId, pk) {
    assertI61(tableId, 'tableId');
    assertI61(pk, 'pk');
    return await this._transport.call('get', { dbId: this._dbId, tableId, pk });
  }

  async query(spec) {
    return await this._transport.call('query', { dbId: this._dbId, spec });
  }

  async search(req) {
    return await this._transport.call('search', { dbId: this._dbId, req });
  }

  async vectorSearch(req) {
    return await this._transport.call('vectorSearch', { dbId: this._dbId, req });
  }

  async maintain(args) {
    return await this._transport.call('maintain', { dbId: this._dbId, args });
  }

  /** Atomically switch runtime checkpoint segment format (1 = ADMS v1, 2 = opt-in ADMS v2). */
  async setSegFormat(segFormat) {
    return await this._transport.call('setSegFormat', { dbId: this._dbId, segFormat });
  }

  /**
   * Run a durable checkpoint with optional standard Web `AbortSignal` cancellation (Design §6.2).
   * Rejects locally before posting any RPC or calling `_host` when `signal?.aborted` is already true.
   */
  async maintainCheckpoint(options = {}) {
    const signal = options?.signal ?? null;
    if (signal && signal.aborted) {
      throw new AlienDBError('aborted', 'checkpoint aborted before dispatch');
    }
    const cancelToken = this._transport.nextToken();
    const onAbort = signal
      ? () => {
          this._transport.postCancelCheckpoint(this._dbId, cancelToken);
        }
      : null;
    if (signal && onAbort) {
      signal.addEventListener('abort', onAbort, { once: true });
    }
    try {
      return await this._transport.call('maintainCheckpoint', { dbId: this._dbId, cancelToken });
    } finally {
      if (signal && onAbort) {
        signal.removeEventListener('abort', onAbort);
      }
    }
  }

  async syncCreateGroup(groupId) {
    assertI61(groupId, 'groupId');
    return await this._transport.call('syncCreateGroup', { dbId: this._dbId, groupId });
  }

  async syncJoin(groupId) {
    assertI61(groupId, 'groupId');
    return await this._transport.call('syncJoin', { dbId: this._dbId, groupId });
  }

  async syncPass(peerId, passId, budgetRoundTrips = 16n) {
    assertI61(passId, 'passId');
    assertI61(budgetRoundTrips, 'budgetRoundTrips');
    return await this._transport.call('syncPass', { dbId: this._dbId, peerId, passId, budgetRoundTrips });
  }

  async syncStep(req) {
    return await this._transport.call('syncStep', { dbId: this._dbId, req });
  }

  async syncAbort(peerId) {
    return await this._transport.call('syncAbort', { dbId: this._dbId, peerId });
  }

  async syncSeal(direction, rawAdmc) {
    return await this._transport.call('syncSeal', { dbId: this._dbId, direction, rawAdmc });
  }

  async syncOpen(expectedDir, sealedEnv) {
    return await this._transport.call('syncOpen', { dbId: this._dbId, expectedDir, sealedEnv });
  }

  async stats() {
    return await this._transport.call('stats', { dbId: this._dbId });
  }

  async poll() {
    return await this._transport.call('poll', { dbId: this._dbId });
  }

  /**
   * Subscribe to a live query, returning an AsyncIterable of SubscribeEvent objects
   * (`initial`, `update`, `durability-lost`, `closed`).
   */
  subscribe(spec) {
    let subId = null;
    let cancelled = false;
    const queue = new AsyncEventQueue(async () => {
      cancelled = true;
      if (subId !== null) {
        const sid = subId;
        subId = null;
        await this._transport.call('unsubscribe', { dbId: this._dbId, subId: sid });
      }
    });

    const observer = {
      emit: (event) => queue.push(event),
      end: (reason) => queue.end({ type: 'closed', reason }),
    };

    this._transport
      .subscribeStream(this._dbId, spec, observer)
      .then((res) => {
        if (cancelled) {
          this._transport.call('unsubscribe', { dbId: this._dbId, subId: res.subscriptionId }).catch(() => {});
        } else {
          subId = res.subscriptionId;
        }
      })
      .catch(() => {
        queue.end({ type: 'closed', reason: 'closed' });
      });

    return queue;
  }

  async close() {
    if (this._closed) return;
    this._closed = true;
    try {
      await this._transport.call('close', { dbId: this._dbId });
    } finally {
      if (this._isTransientWorker) {
        this._transport.terminate();
      } else if (this._isShared && sharedWorkerState && sharedWorkerState.transport === this._transport) {
        sharedWorkerState.activeDbs = Math.max(0, sharedWorkerState.activeDbs - 1);
      }
    }
  }
}
