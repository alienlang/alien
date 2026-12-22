// Line-oriented Node boundary for test_browser_demo_race.aln. One request is one
// JS turn unless the caller explicitly schedules a timer or an asynchronous API.
import fs from "node:fs";
import { spawn } from "node:child_process";
import { createInterface } from "node:readline";
import { isDeepStrictEqual } from "node:util";
import * as demo from "../../examples/alien_browser/web/browser_demo.mjs";
import * as persist from "../../examples/alien_browser/web/browser_persist_alienfs.mjs";
import * as reader from "../../examples/alien_browser/web/browser_reader_ai.mjs";

const [, , binary, ...paths] = process.argv;
const modules = new Map(), instances = new Map(), objects = new Map();
const enc = new TextEncoder(), dec = new TextDecoder();
const bytes = i => fs.readFileSync(paths[i]);
function instance(id) {
  if (!instances.has(id)) throw new Error(`no instance: ${id}`);
  return instances.get(id);
}
function revive(_, x) {
  if (!x || typeof x !== "object") return x;
  if (Object.hasOwn(x, "$wasm")) return instance(x.$wasm);
  if (Object.hasOwn(x, "$profile")) return bytes(x.$profile);
  if (Object.hasOwn(x, "$bytes")) return new Uint8Array(x.$bytes);
  if (Object.hasOwn(x, "$utf8")) return enc.encode(x.$utf8);
  if (Object.hasOwn(x, "$base64")) return Uint8Array.from(Buffer.from(x.$base64, "base64"));
  if (Object.hasOwn(x, "$json")) return JSON.parse(x.$json);
  if (Object.hasOwn(x, "$number")) return Number(x.$number);
  if (Object.hasOwn(x, "$ref")) {
    if (!objects.has(x.$ref)) throw new Error(`no object: ${x.$ref}`);
    return objects.get(x.$ref);
  }
  return x;
}
// Only create a new slot. Never clobber a caller's profile on a bad argv.
let binaryFd;
function blob(data) {
  binaryFd ??= fs.openSync(binary, "wx", 0o600);
  fs.ftruncateSync(binaryFd, data.byteLength);
  let offset = 0;
  while (offset < data.byteLength) {
    const n = fs.writeSync(binaryFd, data, offset, data.byteLength - offset, offset);
    if (!n) throw new Error("short binary write");
    offset += n;
  }
  return offset;
}
async function capture(fn) {
  try { return { ok: true, v: await fn() }; }
  catch (e) { return { ok: false, err: String(e.message || e), name: e.name }; }
}

// Preserve synchronous promise settlement order between explicit tick boundaries.
async function race(names, events, initial, parent) {
  const controls = new Map(), shown = [], ac = parent ? new AbortController() : null;
  const start = ({ name }, signal, emit) => new Promise((resolve, reject) => {
    controls.set(name, { signal, resolve, reject, emit });
  });
  const result = capture(() => demo.raceProxyAttempts(names.map(name => ({ name })), start,
    item => shown.push(item.via), ac?.signal ?? null, initial ? new Error(initial) : null));
  for (const [op, via, html] of events) {
    const ctl = controls.get(via);
    switch (op) {
      case "partial": ctl.emit({ html, via }); break;
      case "ok": ctl.resolve({ html, via }); break;
      case "fail": ctl.reject(new Error(html)); break;
      case "tick": await new Promise(r => setTimeout(r, 0)); break;
      case "abort": ac.abort(); break;
      default: throw new Error(`unknown race event ${op}`);
    }
  }
  return { result: await result, shown, aborted: names.map(n => controls.get(n).signal.aborted) };
}
async function stream(limit, chunks, infinite, fallback) {
  let pulls = 0, canceled = false;
  const body = fallback ? null : new ReadableStream({
    pull(c) {
      const next = infinite || chunks[pulls];
      pulls++;
      if (next) c.enqueue(new Uint8Array(next[0]).fill(next[1])); else c.close();
    },
    cancel() { canceled = true; },
  }, { highWaterMark: 0 });
  const arrayBuffer = async () => {
    if (!fallback) throw new Error("arrayBuffer must not be used");
    return new ArrayBuffer(fallback);
  };
  const result = await capture(() => demo.readBoundedBytes({ body, arrayBuffer }, limit));
  if (result.ok) result.v = Array.from(result.v);
  return { result, pulls, canceled };
}
async function fetchHtml(url, html, init, message) {
  const original = globalThis.fetch;
  let calls = 0;
  try {
    globalThis.fetch = async () => new Response(html, init);
    const result = await demo.fetchUrlHtml(url, null, null, () => {
      calls++; return Promise.reject(new Error(message));
    }, () => null);
    return { calls, html: result.html };
  } finally { globalThis.fetch = original; }
}
function resetField(state, html) {
  const closes = [], el = state.field?.el;
  const changed = demo.resetFieldForNewHtml(state, html, commit => {
    closes.push(commit);
    if (!commit || state.field.kind === "password") el.value = "";
    state.field = null;
  });
  return { changed, state, closes, el };
}
function commit(id, exports, failure) {
  const calls = [], e = {};
  for (const [key, value] of Object.entries(exports)) {
    e[key] = n => { calls.push([key, Number(n)]); return BigInt(value); };
  }
  const ok = demo.atomicHostCommitFrame({ e }, id, () => {
    calls.push(["blit", id]);
    if (failure) throw new Error(failure);
  });
  return { ok, calls };
}
function mockWasm(ptr, inputs, cap, scratch, trap) {
  const freed = [], memory = new WebAssembly.Memory({ initial: 1 });
  let reset = 0, called = false, fatal = null;
  const w = new demo.AlienWasm({ memory,
    alien_wasm_alloc(n) { const p = ptr; if (ptr) ptr += Math.max(16, n); return p; },
    alien_wasm_free(p, n) { freed.push([p, n]); }, alien_wasm_reset() { reset++; },
    test() { called = true; if (trap) throw new Error(trap); return 0n; },
  });
  w.onFatal = msg => { fatal = msg; };
  if (scratch) w.imgScratch = scratch;
  const r = w.withStrings(inputs, (...args) => scratch ? w.recover(trap) : w.call("test", args.flat(), w.json, cap, false));
  return { n: r?.n, reset, called, fatal, freed, ptr: w.imgScratch.ptr };
}

// Marshal interleaved strings (i32 pointer, i64 length) and i64 scalars.
function invoke(w, mode, name, args, cap, max) {
  const isBuf = x => typeof x === "string" || x instanceof Uint8Array;
  return w.withStrings(args.filter(isBuf), (...bufs) => {
    let i = 0;
    const a = args.flatMap(x => isBuf(x) ? bufs[i++] : [BigInt(x)]);
    const raw = () => a.map(x => x.v ?? x);
    switch (mode) {
      case "json": return w.callJson(name, a);
      case "text": return w.callText(name, a, cap, max);
      case "frame": case "pcm": case "bytes": return w.callRawBytes(name, a, mode === "bytes" ? w.json : w[mode], cap, max);
      case "rc": return Number(w.e[name](...raw()));
      case "void": w.e[name](...raw()); return null;
      case "short": return Number(w.e[name](...raw(), cap, BigInt(max)));
      case "put": {
        const [p, n, width, height, src, , size] = raw();
        return Number(w.e[name](p, n, width, height, src, size));
      }
      case "fixed": case "realm": {
        let p = w.e.alien_wasm_alloc(cap);
        try {
          if (!p) throw new Error("alloc failed");
          let n = Number(w.e[name](...raw(), p, BigInt(cap)));
          if (mode === "realm" && n <= -2) {
            w.e.alien_wasm_free(p, cap); p = 0; cap = -2 - n;
            p = w.e.alien_wasm_alloc(cap);
            if (!p) throw new Error("resize failed");
            n = Number(w.e.browser_js_realm_read_last_out_v15(p, BigInt(cap)));
          }
          if (n <= 0 || n > cap) throw new Error(`${name}: invalid JSON length ${n}`);
          return JSON.parse(dec.decode(new Uint8Array(w.e.memory.buffer, p, n)));
        } finally { if (p) w.e.alien_wasm_free(p, cap); }
      }
      default: throw new Error(`unknown ABI: ${mode}`);
    }
  });
}
// A suspended WebAudio context. Alien controls when navigation, close and resume occur.
let pending, resolveResume, ctx, buf, started = 0, closed = 0;
async function audio(op, rate, frames) {
  switch (op) {
    case "resume":
      buf = { rate, channels: [new Float32Array(frames)], frames };
      ctx = { state: "suspended", resume: () => new Promise(r => { resolveResume = r; }),
        createBufferSource: () => ({ start() { started++; } }), close() { closed++; } };
      pending = ctx.resume().then(() => ({ ctx, buf })); return true;
    case "close": ctx.close(); ctx = buf = null; return true;
    case "resolve": resolveResume(); return pending;
    case "start": ctx.createBufferSource().start(0); return true;
    case "counts": return { started, closed };
    default: throw new Error(`unknown audio event: ${op}`);
  }
}
const apis = { demo, persist, reader };
let backend;
async function handle([op, ...a]) {
  const [x, y, z, arg] = a;
  switch (op) {
    case "new": {
      if (!modules.has(y)) modules.set(y, new WebAssembly.Module(bytes(y)));
      instances.set(x, new demo.AlienWasm(new WebAssembly.Instance(modules.get(y), {}).exports));
      return true;
    }
    case "wrap": instances.set(x, new demo.AlienWasm(instance(x).e)); return true;
    case "validate": {
      const candidate = await demo[x](y, arg);
      if (candidate === null) return false;
      if (!candidate?.inst?.exports) throw new Error(`invalid ${x} candidate`);
      if (z) instances.set(z, new demo.AlienWasm(candidate.inst.exports));
      return true;
    }
    case "has": return typeof instance(x).e[y] === "function";
    case "call": {
      if (y === "repaint") {
        const w = instance(x), cap = a[4];
        if (!w.frame.ptr || !Number.isSafeInteger(cap) || cap < 0 || cap > w.frame.cap) throw new Error("invalid repaint capacity");
        const args = [...arg.map(BigInt), w.frame.ptr, BigInt(cap)];
        const t = performance.now(), n = w.e[z](...args);
        return [Number(n), performance.now() - t];
      }
      const t = performance.now(), v = invoke(instance(x), ...a.slice(1)), dt = performance.now() - t;
      if (v == null && y !== "void") throw new Error(`${x}.${z} returned no output`);
      return [v instanceof Uint8Array ? blob(v) : v, dt];
    }
    case "decode": {
      const d = demo[x](y, z, arg);
      return d && { w: d.w, h: d.h, size: blob(d.rgba) };
    }
    case "audio": return audio(...a);
    case "bind": persist.setPersistMediaWasm(x); reader.setReaderAiMediaWasm(x); return true;
    case "api": return apis[x][y](...z);
    case "catch": return capture(() => apis[x][y](...z));
    case "constant": return apis[x][y];
    // Compare before JSON erases undefined, nonfinite numbers, -0, or JS object types.
    case "equal": {
      const v = apis[x][y](...z), w = Array.isArray(arg) ? apis[x][y](...arg) : arg;
      const same = a[4] === "string" ? typeof v === "string" && v === w : isDeepStrictEqual(v, w);
      return a[4] === "value" ? [v, same] : same;
    }
    case "timed": {
      const t = performance.now(), v = apis[x][y](...z);
      return [v, performance.now() - t];
    }
    case "remember": objects.set(x, y); return true;
    case "frame": objects.set(x, persist.encodeOpfsFrame(...y)); return true;
    case "slot": {
      const result = persist.selectAbSlot(...a);
      if (result === null) return null;
      if (result?.slot !== "a" && result?.slot !== "b") throw new Error("invalid OPFS slot result");
      return result.slot;
    }
    case "backend": backend = new persist.MemAbPersistBackend(x); return true;
    case "save": await backend.save(...a); return true;
    case "load": {
      const r = await backend.load(); return r && { gen: r.gen, txt: dec.decode(r.payload) };
    }
    case "url": return new URL(x).href;
    case "race": return race(...a);
    case "stream": return stream(...a);
    case "fetch": return fetchHtml(...a);
    case "reset": return resetField(...a);
    case "commit": return commit(...a);
    case "mock": return mockWasm(...a);
    default: throw new Error(`unknown request: ${op}`);
  }
}

// Kill a synchronous Wasm hang from a separate Node process, without GNU timeout.
function supervise(args) {
  const worker = spawn(process.execPath, [process.argv[1], ...args], { stdio: "inherit" });
  let expired = false;
  const timer = setTimeout(() => { expired = true; worker.kill("SIGKILL"); }, 180000);
  for (const signal of ["SIGINT", "SIGTERM"]) process.once(signal, () => worker.kill("SIGKILL"));
  worker.once("error", e => { fs.writeSync(2, `${e.message}\n`); process.exit(1); });
  worker.once("exit", status => { clearTimeout(timer); process.exit(expired ? 124 : status ?? 1); });
}

// Await each write, including the final acknowledgement, before exiting even if
// browser code left timers or MessagePorts open. Never turn an exception into EOF success.
async function serve() {
  const lines = createInterface({ input: process.stdin, crlfDelay: Infinity });
  const write = data => new Promise((resolve, reject) => process.stdout.write(data, e => e ? reject(e) : resolve()));
  try {
    for await (const line of lines) {
      const request = JSON.parse(line, revive);
      if (!Array.isArray(request)) throw new Error("expected request array");
      const stop = request.length === 1 && request[0] === "shutdown";
      const deadline = setTimeout(() => { throw new Error(`stalled request: ${request[0]}`); }, 15000);
      const value = stop ? "bye" : await handle(request);
      if (value === undefined) throw new Error(`missing result: ${request[0]}`);
      await write(JSON.stringify(value) + "\n");
      clearTimeout(deadline);
      if (stop) break;
    }
    process.exit(0);
  } catch (e) {
    fs.writeSync(2, `${e.stack || e}\n`);
    process.exit(1);
  }
}

if (binary === "--watchdog") supervise(paths);
else await serve();
