// examples/alienpic/web/db.mjs -- Browser & Node Wasm32 bridge connecting
// standalone AlienPic's touch.bridge.db.v1 native effect & alienpic.db_bridge view directly to
// pure AlienDB Mobile (ADML v1 WAL + 60-bit HLC LWW registers + fold-v1 BM25 search, alienpic_db.wasm).
// Zero server, persisted via ADML v1 WAL hex in localStorage (swappable 1:1 to AlienDB Mobile OPFS).

import { scanFlatJson } from "./am_web_native.mjs";

const TE = new TextEncoder();
const TD = new TextDecoder("utf-8", { ignoreBOM: true });
const WAL_STORAGE_KEY = "alienpic:adml:v1";
const MAX_WASM_OUT_BYTES = 16 * 1024 * 1024;

/** Instantiate alienpic_db.wasm and return a clean synchronous open/apply/photos/search handle. */
export async function instantiateAlienPicDb(wasmBytes) {
  const { instance } = await WebAssembly.instantiate(wasmBytes, {});
  const ex = instance.exports;
  ex.alien_lib_init();

  const callWasm = (argStr, invoke, fallback = null) => {
    const inB = TE.encode(String(argStr ?? ""));
    const inAlloc = Math.max(1, inB.length);
    let inPtr = 0, outPtr = 0, cap = 65536;
    const allocOut = (sz, tag) => {
      const p = ex.alien_wasm_alloc(sz);
      if (typeof p !== "number" || !Number.isInteger(p) || p <= 0 || p + sz > ex.memory.buffer.byteLength) {
        throw new Error(`alienpic_db: ${tag} alloc OOB`);
      }
      if (p + sz > inPtr && inPtr + inAlloc > p) throw new Error(`alienpic_db: ${tag} alloc overlaps input`);
      return p;
    };
    try {
      const pIn = ex.alien_wasm_alloc(inAlloc);
      if (typeof pIn !== "number" || !Number.isInteger(pIn) || pIn <= 0 || pIn + inAlloc > ex.memory.buffer.byteLength) {
        throw new Error("alienpic_db: input alloc OOB");
      }
      inPtr = pIn;
      if (inB.length) new Uint8Array(ex.memory.buffer, inPtr, inB.length).set(inB);
      outPtr = allocOut(cap, "output");
      let n = Number(invoke(inPtr, BigInt(inB.length), outPtr, BigInt(cap)));
      if (n < -1) {
        const nextCap = -1 - n + 16;
        if (!Number.isSafeInteger(nextCap) || nextCap <= cap || nextCap > MAX_WASM_OUT_BYTES) throw new Error(`alienpic_db: invalid resize cap=${nextCap}`);
        ex.alien_wasm_free(outPtr, cap);
        outPtr = 0; cap = nextCap;
        outPtr = allocOut(cap, "resize");
        n = Number(invoke(inPtr, BigInt(inB.length), outPtr, BigInt(cap)));
      }
      if (n >= 0 && n <= cap) return TD.decode(new Uint8Array(ex.memory.buffer, outPtr, n));
      return fallback;
    } finally {
      if (outPtr) ex.alien_wasm_free(outPtr, cap);
      if (inPtr) ex.alien_wasm_free(inPtr, inAlloc);
    }
  };

  return {
    open(walHex = "") {
      return JSON.parse(callWasm(walHex || "", (ip, il, op, oc) => ex.alienpic_db_open(ip, il, op, oc)));
    },
    apply(walHex, store, mode, query) {
      const env = JSON.stringify({ wal_hex: walHex || "", store, mode, query });
      return JSON.parse(callWasm(env, (ip, il, op, oc) => ex.alienpic_db_apply(ip, il, op, oc)));
    },
    search(walHex = "", query = "", limit = 12) {
      const env = JSON.stringify({ wal_hex: walHex || "", query: String(query || ""), limit: limit | 0 });
      return JSON.parse(callWasm(env, (ip, il, op, oc) => ex.alienpic_db_search(ip, il, op, oc)));
    },
    photos(walHex = "", afterPk = 0, limit = 24) {
      const ap = BigInt(afterPk), lm = BigInt(limit);
      return JSON.parse(callWasm(walHex || "", (ip, il, op, oc) => ex.alienpic_db_photos(ip, il, ap, lm, op, oc), "[]"));
    },
  };
}

/** Attach live AlienDB + ADML v1 persistence to an AlienPicHost via touch.bridge.db.v1. */
export async function attachAlienPicDb(opts = {}) {
  const host = opts.host;
  let wasmBytes = opts.wasmBytes;
  const rawStorage = opts.storage, storage = rawStorage !== undefined ? rawStorage : globalThis.localStorage;
  const rawKey = opts.key, key = rawKey !== undefined ? rawKey : WAL_STORAGE_KEY;
  if (!wasmBytes) {
    const res = await fetch(new URL("./alienpic_db.wasm", import.meta.url));
    if (!res.ok) throw new Error("alienpic_db.wasm fetch " + res.status);
    wasmBytes = await res.arrayBuffer();
  }
  const db = await instantiateAlienPicDb(wasmBytes);
  let walHex = "";
  try { walHex = storage?.getItem?.(key) || ""; } catch {}
  let cur = db.open(walHex);
  if (!cur?.ok) cur = db.open("");
  walHex = cur.wal_hex || "";
  const saveWal = () => { try { storage?.setItem?.(key, walHex); } catch {} };
  saveWal();

  const findDbNode = () => {
    const els = host.rec?.els, nodes = host.rec?.committed?.nodes;
    if (!els || !nodes) return null;
    for (const [id, r] of els) {
      const node = nodes.get(id);
      if (node?.s?.[108] === "alienpic.db_bridge") return { id, r: { ...r, node } };
    }
    return null;
  };

  const updateEl = (st) => {
    const el = findDbNode()?.r?.el;
    if (el && st?.ok) {
      Object.assign(el.style, { padding: "0 12px", display: "flex", alignItems: "center", fontSize: "11px", fontWeight: "600", color: "#2dd4bf" });
      el.textContent = `AlienDB Mobile \u00b7 ${st.photos} \u00b7 tx #${st.tx}${st.sync_merges ? ` \u00b7 HLC ${st.sync_merges}` : ""} \u00b7 ADML v1 (${st.wal_bytes}B)`;
    }
  };

  const emitDbEvent = (op, a1, a2, txt = "") => {
    const hit = findDbNode();
    if (!hit || host.state !== "READY") return;
    host.enqueue({ kind: 18, target: hit.id, handler: hit.r.node.b?.[18] ?? 80, arg0: op, arg1: a1, arg2: a2, arg3: host.epoch(), str: txt });
  };

  const pushStateToUi = (st) => {
    if (!st?.ok) return;
    for (const pid of st.likes || []) emitDbEvent(1, pid, 0, "");
    for (const pid of st.unlikes || []) emitDbEvent(6, pid, 0, "");
    for (const pid of st.saved || []) emitDbEvent(2, pid, 0, "");
    for (const uid of st.follows || []) emitDbEvent(3, uid, 0, "");
    for (const cm of st.comments || []) emitDbEvent(4, cm.pid | 0, 0, String(cm.body || ""));
    if (st.sync_merges > 0) emitDbEvent(8, st.sync_merges | 0, 0, "");
    emitDbEvent(5, st.tx | 0, st.photos | 0, "");
    updateEl(st);
  };

  const sess = {
    state: () => cur, walHex: () => walHex,
    photos: (afterPk = 0, limit = 24) => db.photos(walHex, afterPk, limit),
    search: (query, limit = 12) => db.search(walHex, query, limit),
    hydrate: () => pushStateToUi(cur), upd: () => updateEl(cur),
    applyFlatJson(body) {
      const m = scanFlatJson(body);
      if (!m || m.size > 3) return { status: -26, detail: "" };
      const store = m.get("store") || "", mode = m.get("mode") || "", query = m.get("query") || "";
      if (!store || !mode || !query) return { status: -26, detail: "" };
      if (query.startsWith("search:")) {
        const res = db.search(walHex, query.slice(7), 12);
        if (!res?.ok) return { status: -26, detail: "" };
        const top = res.hits?.[0];
        emitDbEvent(7, res.count | 0, top ? (top.id | 0) : -1, top ? String(top.title || "") : "");
        return { status: 0, detail: `bm25:${res.count | 0}` };
      }
      const next = db.apply(walHex, store, mode, query);
      if (!next?.ok) return { status: -26, detail: "" };
      cur = next; walHex = next.wal_hex || walHex; saveWal(); updateEl(cur);
      if (query.startsWith("sync_remote:")) {
        const parts = query.split(":"), pid = Number(parts[2]) | 0;
        if (parts[1] === "like") emitDbEvent(parts[3] === "1" ? 1 : 6, pid, 0, "");
        emitDbEvent(8, cur.sync_merges | 0, pid, "");
      }
      return { status: 0, detail: `db:tx=${cur.tx}` };
    },
  };

  host._dbS = host._dbSession = sess;
  host.registry?.registerEffect("touch.bridge.db.v1", (b) => sess.applyFlatJson(b));
  pushStateToUi(cur);
  return sess;
}
export function a(host, win) { return attachAlienPicDb({ host, storage: win?.localStorage }); }
