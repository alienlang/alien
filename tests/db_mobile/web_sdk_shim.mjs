// Node/Bun platform boundary for web_sdk_suite.aln. Reads one plan to EOF.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { isDeepStrictEqual as exact } from "node:util";
import { MessageChannel } from "node:worker_threads";
import * as C from "../../ext/db_mobile/web/admp_codec.mjs";
import { WasmBridge, WasmSealBridge, profileLevelFromName } from "../../ext/db_mobile/web/wasm_bridge.mjs";
import { ED_STATE, OPFS_ROOT_DIR, OpfsAdapter, OpfsDbSession, QuarantineRegistry, classifyEditionValues, resolveDestroyGate } from "../../ext/db_mobile/web/opfs_adapter.mjs";
import { AlienDBWorkerHost, BOOTSTRAP_ALLOWANCE } from "../../ext/db_mobile/web/worker.mjs";
import { AlienDBMobile, checkPlatformSupport, disposeSharedWorker } from "../../ext/db_mobile/web/index.mjs";
const domErr = (name, msg) => Object.assign(new Error(msg), { name });
class MockWebLocks {
  held = new Set();
  request(name, options, callback) {
    const [opts, cb] = typeof options === "function" ? [{}, options] : [options || {}, callback];
    if (this.held.has(name)) return opts.ifAvailable ? Promise.resolve().then(() => cb(null)) : Promise.reject(domErr("AbortError", `lock ${name} busy`));
    this.held.add(name); return Promise.resolve().then(() => cb({ name, mode: opts.mode || "exclusive" })).finally(() => this.held.delete(name));
  }
}
class MockDirNode { constructor(name) { this.kind = "directory"; this.name = name; this.children = new Map(); this.version = 0; } }
const file = (name, bytes = new Uint8Array(), durable = true) => ({ kind: "file", name, pending: bytes.slice(), durable: durable ? bytes.slice() : new Uint8Array(), openHandle: false });
class MockOpfs {
  root = new MockDirNode(""); locks = new MockWebLocks();
  constructor(estimateValue) { this.estimateValue = estimateValue; this.estimateReject = false; }
  estimateCalls = 0; flushCount = 0; writeCount = 0; openHandleCount = 0; peakOpenHandleCount = 0;
  failRead = new Map(); failList = new Map(); failWrite = new Map(); failFlush = new Map(); failRemove = new Map();
  shortWrite = new Set(); failSyncLocked = new Set(); stallRemove = new Map(); stallSyncOpen = new Map();
  simulateCrashDropUnflushed() {
    const work = [this.root];
    while (work.length) for (const n of work.pop().children.values()) {
      if (n.kind === "directory") work.push(n); else { n.pending = n.durable.slice(); n.openHandle = false; }
    }
    this.openHandleCount = 0;
  }
  getNode(rel) { let n = this.root; for (const p of rel.split("/").filter(Boolean)) n = n?.children?.get(p); return n ?? null; }
  putRawFile(rel, bytes, { durable = true } = {}) {
    const parts = rel.split("/").filter(Boolean), name = parts.pop(); let dir = this.root;
    for (const p of parts) { if (!dir.children.has(p)) { dir.children.set(p, new MockDirNode(p)); dir.version++; } dir = dir.children.get(p); }
    const n = file(name, bytes, durable); dir.children.set(name, n); dir.version++; return n;
  }
  guard(m, full, name) { const e = m.get(full) ?? m.get(name); if (e) throw e; }
  dirHandle(dir, prefix) {
    const o = this, full = n => prefix ? `${prefix}/${n}` : n;
    function get(name, { create = false }, kind) {
      const key = full(name); o.guard(o.failRead, key, name); let n = dir.children.get(name);
      if (n && n.kind !== kind) throw domErr("TypeMismatchError", name);
      if (!n) { if (!create) throw domErr("NotFoundError", name); n = kind === "file" ? file(name) : new MockDirNode(name); dir.children.set(name, n); dir.version++; }
      return kind === "file" ? o.fileHandle(n, key) : o.dirHandle(n, key); }
    return { kind: "directory", name: dir.name,
      async getDirectoryHandle(n, opts = {}) { return get(n, opts, "directory"); },
      async getFileHandle(n, opts = {}) { return get(n, opts, "file"); },
      async removeEntry(name, { recursive = false } = {}) {
        const key = full(name), stall = o.stallRemove.get(key) ?? o.stallRemove.get(name); if (stall) await stall();
        o.guard(o.failRemove, key, name); const n = dir.children.get(name); if (!n) throw domErr("NotFoundError", name);
        if (n.children?.size && !recursive) throw domErr("InvalidModificationError", name); dir.children.delete(name); dir.version++;
      },
      async *entries() {
        o.guard(o.failList, prefix, dir.name); const version = dir.version;
        for (const [k, v] of [...dir.children]) {
          if (dir.version !== version) throw new Error(`OPFS directory ${prefix} mutated during active iteration!`);
          yield [k, v.kind === "directory" ? o.dirHandle(v, full(k)) : o.fileHandle(v, full(k))];
        }
      },
    };
  }
  fileHandle(n, key) {
    const o = this, name = n.name, has = s => s.has(key) || s.has(name);
    return { kind: "file", name, async createSyncAccessHandle() {
      const stall = o.stallSyncOpen.get(key) ?? o.stallSyncOpen.get(name); if (stall) await stall();
      if (n.openHandle || has(o.failSyncLocked)) throw domErr("NoModificationAllowedError", key);
      o.guard(o.failRead, key, name); n.openHandle = true; o.peakOpenHandleCount = Math.max(++o.openHandleCount, o.peakOpenHandleCount);
      let closed = false; const live = () => { if (closed) throw domErr("InvalidStateError", "closed"); };
      const resize = size => { const next = new Uint8Array(size); next.set(n.pending.subarray(0, size)); n.pending = next; };
      return {
        getSize() { live(); return n.pending.byteLength; },
        read(dst, { at = 0 } = {}) { live(); o.guard(o.failRead, key, name); const view = n.pending.subarray(at, at + dst.byteLength); dst.set(view); return view.byteLength; },
        write(src, { at = 0 } = {}) {
          live(); o.writeCount++; o.guard(o.failWrite, key, name);
          const bytes = new Uint8Array(src.buffer, src.byteOffset, src.byteLength), len = Math.max(0, bytes.byteLength - Number(has(o.shortWrite)));
          if (at + len > n.pending.byteLength) resize(at + len); n.pending.set(bytes.subarray(0, len), at); return len;
        },
        truncate(size) { live(); resize(size); },
        flush() { live(); o.flushCount++; o.guard(o.failFlush, key, name); n.durable = n.pending.slice(); },
        close() { if (!closed) { closed = true; n.openHandle = false; o.openHandleCount = Math.max(0, o.openHandleCount - 1); } },
      };
    } };
  }
  get storageProvider() { return {
    getDirectory: async () => this.dirHandle(this.root, ""),
    estimate: async () => { this.estimateCalls++; if (this.estimateReject) throw new Error("estimate rejected"); return this.estimateValue; },
  }; }
}
function workerFactory(counts, makeHost) {
  return function Worker() {
    const { port1, port2 } = new MessageChannel(); let detach = makeHost(++counts.starts).attachPort(port1);
    port2.terminate = () => { if (detach) { counts.stops++; detach(); detach = null; port1.close(); port2.close(); } };
    return port2;
  };
}

// Generators suspend only at explicit awaits, preserving native callback and promise ordering.
const optional = Symbol("optional"), broken = Symbol("break"), refOps = new Set(["ref", "field", "maybe-field"]);
class Result { constructor(value) { this.value = value; } }
const scope = parent => ({ parent, values: new Map() });
function owner(env, name) {
  for (let s = env; s; s = s.parent) if (s.values.has(name)) return s.values;
  throw new Error(`unknown binding: ${name}`);
}
function* target([op, a, b], env) {
  if (op === "ref") { const m = owner(env, a); return [() => m.get(a), v => m.set(a, v)]; }
  const o = yield* step(a, env);
  if (o === optional || (op === "maybe-field" && o == null)) return [() => optional];
  const k = yield* step(b, env);
  if (k === "constructor" || k === "__proto__") throw new Error(`unsupported host member: ${k}`);
  return [() => o[k], v => { o[k] = v; }, o];
}
function* bind(p, v, env) {
  if (p === "skip") return;
  if (typeof p === "string") { env.values.set(p, v); return; }
  const [op, a, b] = p;
  if (op === "default") { yield* bind(a, v === undefined ? yield* step(b, env) : v, env); return; }
  if (op === "fields") { for (const [k, q] of p.slice(1)) yield* bind(q, v[k], env); return; }
  if (op === "items") { const it = v[Symbol.iterator](); try { for (const q of p.slice(1)) yield* bind(q, it.next().value, env); } finally { it.return?.(); } return; }
  throw new Error(`unknown binding pattern: ${op}`);
}
function* values(xs, env) { const out = []; for (const x of xs) { if (Array.isArray(x) && x[0] === "spread") for (const v of yield* step(x[1], env)) out.push(v); else out.push(yield* step(x, env)); } return out; }
function* block(steps, env) { for (const x of steps) yield* step(x, env); }
function* invoke(params, steps, outer, receiver, args) {
  const env = scope(outer); env.values.set("this", receiver); let i = 0;
  for (const p of params) { if (Array.isArray(p) && p[0] === "rest") yield* bind(p[1], args.slice(i), env); else yield* bind(p, args[i++], env); }
  try { yield* block(steps, env); } catch (e) { if (e instanceof Result) return e.value; throw e; }
}
async function run(it) {
  let r = it.next();
  while (!r.done) {
    let v; try { v = await r.value; } catch (e) { r = it.throw(e); continue; }
    r = it.next(v);
  } return r.value;
}
const bin = { same: Object.is, different: (a,b) => !Object.is(a,b), lt: (a,b) => a<b, le: (a,b) => a<=b, gt: (a,b) => a>b, ge: (a,b) => a>=b,
  add: (a,b) => a+b, sub: (a,b) => a-b, mul: (a,b) => a*b, mod: (a,b) => a%b, pow: (a,b) => a**b, band: (a,b) => a&b, xor: (a,b) => a^b, shl: (a,b) => a<<b, ushr: (a,b) => a>>>b, instance: (a,b) => a instanceof b };
function* step(x, env) {
  if (!Array.isArray(x)) return x;
  const [op, a, b, c, d, e] = x, ev = y => step(y, env), sub = y => block(y, scope(env));
  switch (op) {
    case "null": return null; case "undefined": return undefined; case "true": return true; case "false": return false;
    case "big": return BigInt(a); case "text": return String.fromCodePoint(...x.slice(1));
    case "pattern": return new RegExp(a, b); case "bytes": return Uint8Array.from(Buffer.from(a, "base64"));
    case "ref": case "field": case "maybe-field": return (yield* target(x, env))[0]();
    case "optional": { const v = yield* ev(a); return v === optional ? undefined : v; }
    case "call": { const [read,, receiver] = Array.isArray(a) && refOps.has(a[0]) ? yield* target(a, env) : [null];
      const fn = read ? read() : yield* ev(a);
      return fn === optional ? optional : Reflect.apply(fn, receiver, yield* values(x.slice(2), env)); }
    case "new": return Reflect.construct(yield* ev(a), yield* values(x.slice(2), env));
    case "await": return yield (yield* ev(a)); case "array": return yield* values(x.slice(1), env);
    case "object": { const o = {};
      for (const [kind, key, val] of x.slice(1)) {
        if (kind === "spread") { Object.assign(o, yield* ev(key)); continue; }
        const k = yield* ev(key), v = yield* ev(val);
        Object.defineProperty(o, k, { ...(kind === "getter" ? { get: v } : { value: v, writable: true }), enumerable: true, configurable: true });
      } return o; }
    case "interpolate": return (yield* values(x.slice(1), env)).map(String).join("");
    case "callback": return function (...args) { const r = invoke(a, b, env, this, args).next(); if (!r.done) throw new Error("await in a synchronous callback"); return r.value; };
    case "async-callback": return function (...args) { return run(invoke(a, b, env, this, args)); };
    case "bind": yield* bind(a, yield* ev(b), env); return;
    case "set": { const [, write] = yield* target(a, env), v = yield* ev(b); write(v); return v; }
    case "increment": case "post-increment": { const [read, write] = yield* target(a, env); let v = read(); const prev = v++; write(v); return op === "increment" ? v : prev; }
    case "choose": return yield* ev((yield* ev(a)) ? b : c);
    case "and": return (yield* ev(a)) && (yield* ev(b)); case "or": return (yield* ev(a)) || (yield* ev(b)); case "coalesce": return (yield* ev(a)) ?? (yield* ev(b));
    case "not": return !(yield* ev(a)); case "kind": return typeof (yield* ev(a)); case "neg": return -(yield* ev(a));
    case "branch": return yield* sub((yield* ev(a)) ? b : c);
    case "throw": throw (yield* ev(a)); case "return": throw new Result(yield* ev(a)); case "break": throw broken;
    case "attempt": try { return yield* sub(a); } catch (err) {
      if (err === broken || err instanceof Result || e !== "catch") throw err;
      const s = scope(env); yield* bind(b, err, s); return yield* block(c, s);
    } finally { yield* sub(d); }
    case "count": { const s = scope(env); yield* block(a, s); try { while (yield* step(b, s)) { yield* block(d, scope(s)); yield* step(c, s); } } catch (err) { if (err !== broken) throw err; } return; }
    case "each": case "each-async": {
      const src = yield* ev(b), async = op === "each-async", it = async ? src[Symbol.asyncIterator]() : src[Symbol.iterator](); let done = false;
      try { while (!done) { const r = async ? yield it.next() : it.next(); done = r.done; if (!done) { const s = scope(env); yield* bind(a, r.value, s); yield* block(c, s); } } }
      catch (err) { if (err !== broken) throw err; } finally { if (!done && it.return) { if (async) yield it.return(); else it.return(); } } return;
    }
    default: if (Object.hasOwn(bin, op)) return bin[op](yield* ev(a), yield* ev(b)); throw new Error(`unknown host operation: ${op}`);
  }
}
const reportError = e => ({ ok: false, err: String(e?.message || e), code: e?.code || "", status: e?.status ?? null, trapped: Boolean(e?.details?.trapped), isAdm: e instanceof C.AlienDBError });
const trySync = fn => { try { return { ok: true, v: fn() }; } catch (e) { return reportError(e); } };
const tryAsync = async fn => { try { return { ok: true, v: await fn() }; } catch (e) { return reportError(e); } };
function smallBigint(x) { if (typeof x !== "bigint" || !Number.isSafeInteger(Number(x))) throw new TypeError("expected an exactly representable BigInt"); return Number(x); }
function wire(v) {
  if (typeof v === "bigint") return { $bigint: String(v) };
  if (typeof v === "number" && (!Number.isFinite(v) || Object.is(v, -0))) return { $number: Object.is(v, -0) ? "-0" : String(v) };
  if (v === undefined) return { $undefined: true };
  if (ArrayBuffer.isView(v) || v instanceof ArrayBuffer) return { $typed: v.constructor.name, hex: Buffer.from(v.buffer ?? v, v.byteOffset, v.byteLength).toString("hex") };
  if (Array.isArray(v)) return Array.from(v, wire);
  return v && typeof v === "object" ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, wire(x)])) : v;
}
const [, , wasmDir, flag] = process.argv, disableCodec = flag === "--no-codec";
const payload = readFileSync(0, "utf8"); if (!payload.trim()) process.exit(0);
const load = name => new Uint8Array(readFileSync(join(wasmDir, name + ".wasm")));
const webCodecBytes = load("web_codec"), coreWasmBytes = load("profile_core"), sealWasmBytes = load("profile_seal");
const webCodecMod = new WebAssembly.Module(webCodecBytes), coreWasmMod = new WebAssembly.Module(coreWasmBytes);
const searchWasmMod = new WebAssembly.Module(load("profile_search")), fullWasmMod = new WebAssembly.Module(load("profile_full"));
const initCodecRc = C.initWebCodec(disableCodec ? null : webCodecMod), hasCodecInit = C.hasWebCodec();
const globals = { C, AlienDBMobile, WasmBridge, WasmSealBridge, OpfsAdapter, OpfsDbSession, AlienDBWorkerHost, QuarantineRegistry, BOOTSTRAP_ALLOWANCE,
  ED_STATE, OPFS_ROOT_DIR, profileLevelFromName, classifyEditionValues, resolveDestroyGate, checkPlatformSupport, disposeSharedWorker,
  initCodecRc, hasCodecInit, disableCodec, webCodecBytes, webCodecMod, coreWasmBytes, coreWasmMod, searchWasmMod, fullWasmMod, sealWasmBytes,
  MockOpfs, MockDirNode, workerFactory, domErr, exact, trySync, tryAsync, smallBigint, MessageChannel, setImmediate, structuredClone, WebAssembly,
  Buffer, Promise, Error, AbortController, TextEncoder, TextDecoder, Number, BigInt, Boolean, Array, Object, Uint8Array, ArrayBuffer, DataView, Map, Set, Math, Symbol, Infinity, NaN, undefined,
  rejectionEvents: { on: (_, fn) => { process.on("unhandledRejection", fn); }, off: (_, fn) => { process.off("unhandledRejection", fn); } },
  network: { get fetch() { return globalThis.fetch; }, set fetch(fn) { globalThis.fetch = fn; } },
};
const plan = JSON.parse(payload), env = { parent: null, values: new Map(Object.entries(globals)) };
const timeout = Number(process.env.DBM_WEB_SDK_TIMEOUT_MS ?? 120000);
if (!Number.isSafeInteger(timeout) || timeout <= 0 || timeout > 2147483647) throw new Error("invalid DBM_WEB_SDK_TIMEOUT_MS");
const deadline = setTimeout(() => { console.error("web SDK host plan timed out"); process.exit(1); }, timeout).unref();
await run(block(plan.init, env)); const result = [];
for (const expr of plan.cases) result.push(await run(step(["await", expr], env)));
process.stdout.write(JSON.stringify(wire(result)) + "\n", () => { clearTimeout(deadline); process.exit(0); });
