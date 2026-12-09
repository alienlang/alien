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
 */
export function checkPlatformSupport(env = globalThis) {
  const secureContext = env.isSecureContext !== false;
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
    typeof env.FileSystemFileHandle?.prototype?.createSyncAccessHandle === 'function' ||
    typeof env.Worker === 'function';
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
  constructor({ host = null, port = null, workerUrl = null } = {}) {
    this._host = host;
    this._port = port;
    this._worker = null;
    this._nextRpcId = 1;
    this._nextStreamId = 1;
    this._pending = new Map();
    this._streams = new Map();

    if (!this._host) {
      if (this._port) {
        this._bindPort(this._port);
      } else {
        const url = workerUrl ?? new URL('./worker.mjs', import.meta.url);
        this._worker = new Worker(url, { type: 'module' });
        this._port = this._worker;
        this._bindPort(this._port);
      }
    }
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
    if (typeof port.addEventListener === 'function') {
      port.addEventListener('message', onMessage);
      if (typeof port.start === 'function') port.start();
    } else {
      port.onmessage = onMessage;
    }
  }

  async call(cmd, args) {
    if (this._host) {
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
      if (cmd === 'stats') return await this._host.stats(args.dbId);
      if (cmd === 'poll') return await this._host.poll(args.dbId);
      if (cmd === 'unsubscribe') return await this._host.unsubscribe(args.dbId, args.subId);
      if (cmd === 'close') return await this._host.close(args.dbId);
      throw new AlienDBError('bad-argument', `unknown host command ${cmd}`);
    }

    const id = this._nextRpcId++;
    return await new Promise((resolve, reject) => {
      this._pending.set(id, { resolve, reject });
      this._port.postMessage({ id, cmd, args });
    });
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

function getTransportAndCheckSupport(options = {}) {
  if (options.host) {
    return new WorkerTransport({ host: options.host });
  }
  if (options.port) {
    return new WorkerTransport({ port: options.port });
  }
  const support = checkPlatformSupport(options.env ?? globalThis);
  if (!support.supported) {
    throw new AlienDBError(
      'unsupported-platform',
      `missing required Web platform features: ${support.missing.join(', ')}`,
      0,
      support,
    );
  }
  return new WorkerTransport({ workerUrl: options.workerUrl });
}

function sanitizeWorkerOptions(options = {}) {
  const clean = { ...options };
  delete clean.host;
  delete clean.port;
  delete clean.env;
  delete clean.workerUrl;
  if (clean.wasmUrl !== undefined && clean.wasmUrl !== null) {
    clean.wasmUrl = String(clean.wasmUrl);
  }
  return clean;
}

export class AlienDBMobile {
  constructor(transport, meta) {
    this._transport = transport;
    this._dbId = meta.dbId;
    this.name = meta.name;
    this.profile = meta.profile;
    this.readOnly = Boolean(meta.readOnly);
    this.durabilityDegraded = Boolean(meta.durabilityDegraded);
    this.persisted = Boolean(meta.persisted);
    this._closed = false;
  }

  get closed() {
    return this._closed;
  }

  get dbId() {
    return this._dbId;
  }

  static checkPlatformSupport(env = globalThis) {
    return checkPlatformSupport(env);
  }

  static async create(options) {
    const transport = getTransportAndCheckSupport(options);
    const persisted = await requestPersistentStorage(options.env ?? globalThis);
    await transport.call('setPersisted', { persisted });
    return await transport.call('create', sanitizeWorkerOptions(options));
  }

  static async open(options) {
    const transport = getTransportAndCheckSupport(options);
    const persisted = await requestPersistentStorage(options.env ?? globalThis);
    await transport.call('setPersisted', { persisted });
    const meta = await transport.call('open', sanitizeWorkerOptions(options));
    return new AlienDBMobile(transport, meta);
  }

  static async destroy(name, options = {}) {
    const transport = getTransportAndCheckSupport(options);
    await transport.call('destroy', { name });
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
    await this._transport.call('close', { dbId: this._dbId });
  }
}
