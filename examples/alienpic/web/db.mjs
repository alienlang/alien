// AlienPic's browser and Node bridge to alienpic_db.wasm, persisted as ADML v1 WAL hex.

const TE = new TextEncoder();
const TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
const KEY = "alienpic:adml:v1";
const SPAN_MAX = 1 << 24;
const FNS = ["alien_lib_init", "alien_wasm_alloc", "alien_wasm_free", "alienpic_db_call"];
const fail = (m) => { throw new Error("alienpic_db: " + m); };
const T = { i: Number.isSafeInteger, s: (v) => typeof v === "string", a: (v) => Array.isArray(v) && v.every(T.i) };
const has = (o, spec) => o instanceof Object && Object.entries(spec).every(([k, t]) => T[t](o[k]));
const rows = (a, spec) => Array.isArray(a) && a.every((x) => has(x, spec));
const LONE = /[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(^|[^\uD800-\uDBFF])[\uDC00-\uDFFF]/;
const ROW = { id: "i", world: "i", creator: "i", title: "s" }, PHOTO = { ...ROW, likes: "i" };
const STATE = { tx: "i", photos: "i", wal_bytes: "i", sync_merges: "i", wal_hex: "s", label: "s", likes: "a",
  unlikes: "a", saved: "a", follows: "a" };
const isEv = (e) => Array.isArray(e) && e.length === 4 && e[0] >= 1 && e[0] <= 8
  && e.slice(0, 3).every((v) => v === (v | 0)) && T.s(e[3]);
const evs = (a) => Array.isArray(a) && a.every(isEv);
const isErr = (r) => r?.ok === false && T.s(r.error);
const isState = (s) => s?.ok === true && has(s, STATE) && rows(s.comments, { pid: "i", body: "s" })
  && s.wal_bytes > 0 && s.wal_hex.length === 2 * s.wal_bytes && /^[0-9a-f]*$/.test(s.wal_hex)
  && evs(s.ev) && `${s.ev.at(-1)}` === `5,${s.tx},${s.photos},`;
const isBridge = (r) => T.s(r?.detail) && evs(r.ev) && (r.status === 0
  ? r.state === undefined || isState(r.state) : r.status === -26 && !r.detail && !r.ev.length && r.state == null);
const isOpen = (r) => isState(r) || isErr(r), isPhotos = (r) => rows(r, PHOTO) || isErr(r);
const isSearch = (r) => T.i(r?.count) && rows(r.hits, { ...ROW, score_milli: "i" })
  && (r.ok === true ? r.count >= r.hits.length : isErr(r) && !r.count && !r.hits.length);

/** Instantiate a zero-import core. */
function bootCore(mod) {
  if (WebAssembly.Module.imports(mod).length) fail("imports");
  const ex = new WebAssembly.Instance(mod, {}).exports;
  if (!(ex.memory instanceof WebAssembly.Memory) || !FNS.every((f) => typeof ex[f] === "function")) fail("exports");
  ex.alien_lib_init();
  return ex;
}

/** Call over checked spans, wiped then freed (ptr, size); faults drop the core; a short cap reruns once. */
function callCore(h, input, need) {
  const inB = TE.encode(input), inN = Math.max(1, inB.length);
  if (inN > SPAN_MAX) fail("input too large");
  const c = (h.core ??= bootCore(h.mod)), mem = () => c.memory.buffer;
  const guard = (f) => { try { return f(); } catch (e) { h.core = null; throw e; } };
  const cap = need || 65536 + 2 * inN;
  let inP = 0, outP = 0, clean = true, out, n;
  const wipe = (p, n) => p && new Uint8Array(mem(), p, n).fill(0);
  const alloc = (n) => {
    const p = c.alien_wasm_alloc(n);
    if (!Number.isInteger(p) || p <= 0) fail("alloc");
    if (inP && p < inP + inN && inP < p + n) { clean = false; fail("overlap"); }
    return p + n > mem().byteLength ? fail("OOB") : p;
  };
  try {
    out = guard(() => {
      inP = alloc(inN);
      new Uint8Array(mem(), inP, inB.length).set(inB);
      outP = alloc(cap);
      const r = c.alienpic_db_call(inP, BigInt(inB.length), outP, BigInt(cap));
      n = typeof r === "bigint" ? Number(r) : r;
      if (!need && T.i(n) && -1 - n > cap && -1 - n <= SPAN_MAX) return null;
      if (!T.i(n) || n < 0 || n > cap) fail("bad length " + n);
      try { return TD.decode(new Uint8Array(mem(), outP, n)); } catch { return fail("invalid UTF-8"); }
    });
  } finally {
    if (clean) { wipe(inP, inN); wipe(outP, cap); }
  }
  guard(() => { c.alien_wasm_free(outP, cap); c.alien_wasm_free(inP, inN); });
  return out ?? callCore(h, input, -1 - n);
}

/** Compile alienpic_db.wasm. */
export async function instantiateAlienPicDb(wasmBytes) {
  const h = { mod: await WebAssembly.compile(wasmBytes), core: null };
  const call = (op, env, ok) => {
    if (!T.s(env.wal_hex) || Object.values(env).some((v) => T.s(v) && LONE.test(v))) fail(op + ": string");
    const out = callCore(h, JSON.stringify({ op, ...env }));
    try {
      const r = JSON.parse(out);
      if (ok(r)) return r;
    } catch {}
    h.core = null;
    return fail(op + ": malformed");
  };
  const ints = (...xs) => xs.every(T.i) || fail("non-integer");
  return {
    h,
    open: (walHex) => call("open", { wal_hex: walHex }, isOpen),
    bridge: (walHex, body) => call("bridge", { wal_hex: walHex, body: String(body) }, isBridge),
    search: (walHex, query, limit) => ints(limit)
      && call("search", { wal_hex: walHex, query: String(query), limit }, isSearch),
    photos: (walHex, after, limit) => {
      const r = ints(after, limit) && call("photos", { wal_hex: walHex, after, limit }, isPhotos);
      return isErr(r) ? fail("photos: " + r.error) : r;
    },
  };
}

/** Attach AlienDB. A WAL is replaced only if corrupt, never after a trap. */
export async function attachAlienPicDb(opts = {}) {
  const { host, storage = globalThis.localStorage, key = KEY } = opts;
  const res = opts.db || opts.wasmBytes ? null : await fetch(new URL("./alienpic_db.wasm", import.meta.url));
  if (res && !res.ok) fail("fetch " + res.status);
  const db = opts.db || await instantiateAlienPicDb(opts.wasmBytes || await res.arrayBuffer());
  let cur, persist = true;
  try { cur = db.open(storage?.getItem?.(key) || ""); } catch { persist = false; }
  if (!cur?.ok && !(cur = db.open("")).ok) fail("fresh open");
  const saveWal = () => { try { if (persist) storage?.setItem?.(key, cur.wal_hex); } catch {} };
  saveWal();

  const findDbNode = () => {
    const nodes = host.rec?.committed?.nodes;
    for (const [id, r] of (nodes && host.rec.els) || []) {
      const node = nodes.get(id);
      if (node?.s?.[108] === "alienpic.db_bridge") return { id, el: r.el, node };
    }
  };

  const updateEl = () => {
    const el = findDbNode()?.el;
    if (!el) return;
    Object.assign(el.style, { padding: "0 12px", display: "flex", alignItems: "center", fontSize: "11px",
      fontWeight: "600", color: "#2dd4bf" });
    el.textContent = cur.label;
  };

  const seq = new Map();
  const send = ([op, a1, a2, s]) => {
    const hit = findDbNode();
    if (hit && host.state === "READY")
      host.enqueue({ kind: 18, target: hit.id, handler: hit.node.b?.[18] ?? 80,
        arg0: op, arg1: a1, arg2: a2, arg3: host.epoch(), str: s });
  };
  // A like, save or follow waits a microtask, and a newer write of the same field drops its answer.
  const emit = (evs) => evs.forEach((e) => {
    const key = [1, 2, 3, 6].includes(e[0]) && `${e[0] === 6 ? 1 : e[0]}:${e[1]}`;
    if (!key) return send(e);
    const n = (seq.get(key) || 0) + 1;
    seq.set(key, n);
    queueMicrotask(() => seq.get(key) === n && send(e));
  });

  const sess = {
    state: () => cur, walHex: () => cur.wal_hex,
    photos: (afterPk = 0, limit = 24) => db.photos(cur.wal_hex, afterPk, limit),
    search: (query, limit = 12) => db.search(cur.wal_hex, query, limit),
    applyFlatJson(body) {
      let r;
      try { r = db.bridge(cur.wal_hex, body); } catch { r = { status: -26, detail: "", ev: [] }; }
      const [json, ...text] = body.split("\n");
      if (r.status && !json.includes('"query":"search:')) {
        // A comment refusal sends no lists or comments. 10001 names no photo.
        let photo = 0;
        try { photo = Math.min(+/^comment:([0-9]+):/.exec(JSON.parse(json).query)[1] + 1, 10001); } catch {}
        emit([[9, photo, 0, text.join("\n")], ...cur.ev.filter((e) => photo ? e[0] === 5 || e[0] === 8 : e[0] !== 4)]);
        return { status: r.status, detail: "db:" };
      }
      if (r.state) { cur = r.state; saveWal(); updateEl(); }
      emit(r.ev);
      return { status: r.status, detail: r.detail };
    },
  };

  host.registry?.registerEffect("touch.bridge.db.v1", (b) => sess.applyFlatJson(b));
  emit(cur.ev);
  updateEl();
  return sess;
}
export function a(host, win) { return attachAlienPicDb({ host, storage: win?.localStorage }); }
