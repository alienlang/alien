// touch_demo.mjs -- Live Direct-Wasm32-AOT Showcase for AlienTouch
// Runs freestanding dead-stripped alien_touch_core.wasm (zero AMBC bytecode VM)
// linked directly to pure-Alien compiled *.aot.wasm apps via AlienWebHost.
import { AlienWebHost, WASM_EXPORTS } from "./am_web_host.mjs";
import { decodeAmbp, decodeAmmq, encodeAmmr, encodeEvBatch } from "./am_web_codec.mjs";
import {
  AM_EV_TAP, AM_EV_VIEWPORT, AM_PROFILE_UI_V1,
  AM_STATUS_MEASURE_PENDING, AM_STATUS_PATCH_PENDING,
} from "./am_web_protocol.mjs";

export const APPS = {
  studio: {
    name: "AlienTouch Studio",
    wasm: "./studio.aot.wasm",
    src: "./sources/studio.aln",
    lightCanvas: false,
    benchHandler: 12,
    benchLabel: "Studio +1 tap (61 nodes)",
  },
  pulse_feed: {
    name: "10k Pulse Feed",
    wasm: "./pulse_feed.aot.wasm",
    src: "./sources/pulse_feed.aln",
    lightCanvas: true,
    benchHandler: 0,
    benchLabel: "10k Pulse Feed viewport turn",
  },
  counter: {
    name: "Counter",
    wasm: "./counter.aot.wasm",
    src: "./sources/counter.aln",
    lightCanvas: true,
    benchHandler: 1,
    benchLabel: "Counter +1 tap (3 nodes)",
  },
};

const OP_NAMES = {
  1: "CREATE", 2: "SET_ROOT", 3: "PRESENT", 4: "DETACH", 5: "REMOVE",
  6: "MOVE", 7: "ATTACH", 8: "SET_PROP", 9: "SET_STR", 10: "CLR_PROP",
  11: "BIND", 12: "LAYOUT", 13: "LIST_WIN", 14: "SCROLL", 15: "SCROLL_RST",
};

const fmtBytes = (n) => (n >= 1024 ? `${(n / 1024).toFixed(1)} KiB` : `${n} B`);
const fmtLatency = (ms) => (ms < 1 ? `${Math.round(ms * 1000)} us` : `${ms.toFixed(2)} ms`);

export async function instantiateAotPair(coreBytes, appBytes) {
  let appExp = null;
  const { instance: coreInst } = await WebAssembly.instantiate(coreBytes, {
    app: {
      init: (c, o) => appExp.init(c, o),
      update: (c, s, e, o) => appExp.update(c, s, e, o),
      view: (c, s, o) => appExp.view(c, s, o),
      render_row: (c, s, l, i, o) => appExp.render_row(c, s, l, i, o),
      meta: (w) => appExp.meta(w),
    },
  });
  const core = coreInst.exports;
  const mem = core.memory;
  const roGlobal = new WebAssembly.Global({ value: "i32", mutable: false }, core.am_wasm_rodata_base());
  const spGlobal = new WebAssembly.Global({ value: "i32", mutable: true }, core.am_wasm_argstack_base());
  const envImports = { memory: mem, rodata_base: roGlobal, aot_sp: spGlobal };
  for (const k of Object.keys(core)) {
    if (k !== "memory") envImports[k] = core[k];
  }
  const { instance: appInst } = await WebAssembly.instantiate(appBytes, { env: envImports });
  appExp = appInst.exports;
  return { core, mem, app: appExp };
}

export function buildHostAdapter(core, mem, onPatch) {
  const adapter = { memory: mem };
  for (const k of WASM_EXPORTS) {
    if (typeof core[k] === "function") adapter[k] = core[k];
  }
  adapter.am_wasm_buf_cap = (k) => (k === 0 ? 1 : core.am_wasm_buf_cap(k));
  adapter.am_wasm_load_bytecode = () => core.am_wasm_register_aot();

  let turnStart = 0;
  const capturePatch = () => {
    const dtMs = performance.now() - turnStart;
    const outPtr = core.am_wasm_out_ptr() >>> 0;
    const dv = new DataView(mem.buffer, outPtr, 32);
    const flags = dv.getUint32(4, true);
    if (flags !== 1) return;
    const ptr = dv.getUint32(16, true);
    const len = dv.getUint32(20, true);
    if (ptr + len > mem.buffer.byteLength) return;
    const bytes = new Uint8Array(mem.buffer).slice(ptr, ptr + len);
    try {
      const dec = decodeAmbp(bytes, AM_PROFILE_UI_V1);
      onPatch({ dtMs, byteLen: len, dec });
    } catch {
      onPatch({ dtMs, byteLen: len, dec: null });
    }
  };

  adapter.am_wasm_step = (len) => {
    turnStart = performance.now();
    const rc = core.am_wasm_step(len);
    if (rc === AM_STATUS_PATCH_PENDING) capturePatch();
    return rc;
  };
  adapter.am_wasm_provide_measures = (tok, len) => {
    const rc = core.am_wasm_provide_measures(tok, len);
    if (rc === AM_STATUS_PATCH_PENDING) capturePatch();
    return rc;
  };
  return adapter;
}

export async function runLocalBenchmark(coreBytes, appBytes, handlerId, iterations = 500) {
  const { core, mem } = await instantiateAotPair(coreBytes, appBytes);
  if (core.am_wasm_init(AM_PROFILE_UI_V1, 0xffffffff, 2) !== 0) throw new Error("bench init failed");
  if (core.am_wasm_register_aot() !== 0) throw new Error("bench register_aot failed");

  const runTurn = (evs) => {
    const batch = encodeEvBatch(0, core.am_wasm_committed_view_epoch(), core.am_wasm_committed_frame_seq(), evs);
    new Uint8Array(mem.buffer, core.am_wasm_buf_ptr(1), batch.length).set(batch);
    let st = core.am_wasm_step(batch.length);
    const outPtr = core.am_wasm_out_ptr() >>> 0;
    while (st === AM_STATUS_MEASURE_PENDING) {
      const dv = new DataView(mem.buffer, outPtr, 32);
      const tok = dv.getBigUint64(8, true);
      const q = decodeAmmq(new Uint8Array(mem.buffer, dv.getUint32(16, true), dv.getUint32(20, true)));
      const res = q.reqs.map((r) => ({
        id: r.id,
        w: Math.min(r.maxWQ4 > 0 ? r.maxWQ4 : 360 * 16, Math.max(16, r.text.length * 8 * 16)),
        h: 20 * 16,
      }));
      const mr = encodeAmmr(dv.getUint32(28, true), tok, dv.getUint32(24, true), res);
      new Uint8Array(mem.buffer, core.am_wasm_buf_ptr(2), mr.length).set(mr);
      st = core.am_wasm_provide_measures(tok, mr.length);
    }
    if (st !== AM_STATUS_PATCH_PENDING) throw new Error(`bench step rc=${st}`);
    const dv = new DataView(mem.buffer, outPtr, 32);
    const tok = dv.getBigUint64(8, true);
    const bytes = new Uint8Array(mem.buffer, dv.getUint32(16, true), dv.getUint32(20, true)).slice();
    core.am_wasm_commit(tok);
    core.am_wasm_read_effects();
    core.am_wasm_ack_effects();
    return bytes;
  };

  const vpEv = [{ kind: AM_EV_VIEWPORT, target: 0, handler: 0, ts: 0, arg0: 16n, arg1: 390 * 16, arg2: 720 * 16, arg3: 0, arg4: 0, aux: 1 }];
  const bootPatch = runTurn(vpEv);
  let targetId = 0;
  if (handlerId > 0) {
    const dec = decodeAmbp(bootPatch, AM_PROFILE_UI_V1);
    for (const op of dec.ops) {
      if (op.op === 11 && op.ev === AM_EV_TAP && op.handler === handlerId) {
        targetId = op.id;
        break;
      }
    }
  }

  const samples = [];
  let lastBytes = 0;
  const wallStart = performance.now();
  for (let i = 0; i < iterations; i++) {
    const t0 = performance.now();
    const evs = targetId > 0
      ? [{ kind: AM_EV_TAP, target: targetId, handler: handlerId, ts: i + 1, arg0: 0n, arg1: 0, arg2: 0, arg3: core.am_wasm_committed_view_epoch(), arg4: 0, aux: 0 }]
      : vpEv;
    const pb = runTurn(evs);
    samples.push((performance.now() - t0) * 1000);
    lastBytes = pb.length;
  }
  const wallMs = performance.now() - wallStart;
  core.am_wasm_destroy();
  samples.sort((a, b) => a - b);
  return {
    iterations,
    p50Us: samples[Math.floor(samples.length * 0.5)],
    p95Us: samples[Math.floor(samples.length * 0.95)],
    fps: Math.round((iterations / Math.max(0.1, wallMs)) * 1000),
    wallMs,
    patchBytes: lastBytes,
  };
}

function initBrowserUi() {
  const doc = globalThis.document;
  if (!doc) return;

  const $ = (id) => doc.getElementById(id);
  const mount = $("app");
  const screenBox = $("screen-box");
  const statusText = $("status-text");
  const sizePill = $("size-pill");
  const frameBadge = $("frame-badge");
  const kpiLat = $("kpi-latency");
  const kpiBytes = $("kpi-bytes");
  const kpiOps = $("kpi-ops");
  const kpiNodes = $("kpi-nodes");
  const opPills = $("op-pills");
  const logPane = $("pane-log");
  const srcPane = $("pane-src");
  const benchBtn = $("btn-bench");
  const benchOut = $("bench-out");
  const feedJumpBar = $("feed-jump-bar");
  const deviceFrame = $("device-frame");
  const platformLabel = $("platform-label");

  const wasmCache = new Map();
  const srcCache = new Map();
  let coreBytes = null;
  let activeKey = "studio";
  let host = null;
  let patchLogs = [];

  async function fetchBytes(url) {
    if (wasmCache.has(url)) return wasmCache.get(url);
    const res = await fetch(url);
    if (!res.ok) throw new Error(`HTTP ${res.status} fetching ${url}`);
    const buf = new Uint8Array(await res.arrayBuffer());
    wasmCache.set(url, buf);
    return buf;
  }

  async function fetchSource(url) {
    if (srcCache.has(url)) return srcCache.get(url);
    const res = await fetch(url);
    if (!res.ok) return `; Could not load ${url} (HTTP ${res.status})`;
    const txt = await res.text();
    srcCache.set(url, txt);
    return txt;
  }

  function renderTelemetry({ dtMs, byteLen, dec }) {
    const ops = dec ? dec.ops : [];
    const counts = new Map();
    for (const o of ops) {
      const lbl = OP_NAMES[o.op] || `OP_${o.op}`;
      counts.set(lbl, (counts.get(lbl) || 0) + 1);
    }

    kpiLat.textContent = fmtLatency(dtMs);
    kpiBytes.textContent = fmtBytes(byteLen);
    kpiOps.textContent = String(ops.length);
    const frameSeq = dec ? dec.frameSeq : 0;
    const viewEpoch = dec ? dec.viewEpoch : 0;
    frameBadge.textContent = `frame #${frameSeq} · epoch ${viewEpoch}`;

    // Read committed node count right after host commits
    queueMicrotask(() => {
      if (host?.rec?.committed) {
        kpiNodes.textContent = String(host.rec.committed.nodes.size);
      }
    });

    opPills.replaceChildren();
    for (const [k, v] of counts.entries()) {
      const span = doc.createElement("span");
      span.className = "op-pill";
      span.innerHTML = `${k} <b>${v}</b>`;
      opPills.appendChild(span);
    }

    const summary = [...counts.entries()].slice(0, 4).map(([k, v]) => `${k}:${v}`).join(" ");
    patchLogs.unshift({ frameSeq, dtMs, byteLen, opCount: ops.length, reset: !!dec?.reset, summary });
    if (patchLogs.length > 14) patchLogs.length = 14;
    logPane.replaceChildren();
    for (const r of patchLogs) {
      const row = doc.createElement("div");
      row.className = "log-row";
      row.innerHTML = `<span><span class="tag">#${r.frameSeq}</span> ${r.reset ? "RESET" : "DIFF"} · ${fmtBytes(r.byteLen)} (${r.opCount} ops)</span><span class="dim">${fmtLatency(r.dtMs)} · ${r.summary || "noop"}</span>`;
      logPane.appendChild(row);
    }
  }

  async function mountApp(key) {
    const cfg = APPS[key] || APPS.studio;
    activeKey = key;
    statusText.textContent = `Booting ${cfg.name}...`;
    patchLogs = [];
    logPane.replaceChildren();
    screenBox.classList.toggle("light-canvas", cfg.lightCanvas);
    feedJumpBar.classList.toggle("hidden", key !== "pulse_feed");

    if (host) {
      host.destroy();
      host = null;
    }
    mount.replaceChildren();

    try {
      if (!coreBytes) coreBytes = await fetchBytes("./alien_touch_core.wasm");
      const [appBytes, srcText] = await Promise.all([fetchBytes(cfg.wasm), fetchSource(cfg.src)]);
      srcPane.textContent = srcText;

      sizePill.innerHTML = `Wasm32 AOT: <strong>${fmtBytes(coreBytes.length)}</strong> core + <strong>${fmtBytes(appBytes.length)}</strong> app`;

      const { core, mem } = await instantiateAotPair(coreBytes, appBytes);
      const adapter = buildHostAdapter(core, mem, renderTelemetry);
      host = new AlienWebHost({
        wasm: adapter,
        mount,
        profile: AM_PROFILE_UI_V1,
        policy: 0xffffffff,
        tier: 2,
        onFault: (r) => { statusText.textContent = `Fault: ${r}`; },
      });
      host.start(new Uint8Array(0));
      statusText.textContent = `Live Wasm32 AOT · ${cfg.name}`;
    } catch (err) {
      statusText.textContent = `Error: ${err.message || err}`;
      console.error(err);
    }
  }

  // App switcher tabs
  for (const btn of doc.querySelectorAll(".seg button[data-app]")) {
    btn.addEventListener("click", () => {
      for (const b of doc.querySelectorAll(".seg button[data-app]")) {
        const on = b === btn;
        b.classList.toggle("on", on);
        b.setAttribute("aria-selected", String(on));
      }
      mountApp(btn.dataset.app);
    });
  }

  // Bezel toggle (iPhone / Android)
  for (const btn of doc.querySelectorAll("button[data-bezel]")) {
    btn.addEventListener("click", () => {
      const isAnd = btn.dataset.bezel === "android";
      deviceFrame.classList.toggle("android", isAnd);
      platformLabel.textContent = isAnd ? "AOT · Android" : "AOT · iOS";
      for (const b of doc.querySelectorAll("button[data-bezel]")) b.classList.toggle("on", b === btn);
      setTimeout(() => host?.viewport?.(), 280);
    });
  }

  $("btn-reset-app").addEventListener("click", () => mountApp(activeKey));

  // Pulse Feed quick scroll jumps
  for (const btn of doc.querySelectorAll("button[data-jump]")) {
    btn.addEventListener("click", () => {
      const listEl = mount.querySelector('[role="list"]');
      if (listEl) listEl.scrollTop = Number(btn.dataset.jump) * 40;
    });
  }

  // Sub-pane toggle (AMBP Log vs .aln Source)
  for (const btn of doc.querySelectorAll(".sub-tabs button[data-pane]")) {
    btn.addEventListener("click", () => {
      const pane = btn.dataset.pane;
      for (const b of doc.querySelectorAll(".sub-tabs button[data-pane]")) b.classList.toggle("on", b === btn);
      logPane.classList.toggle("hidden", pane !== "log");
      srcPane.classList.toggle("hidden", pane !== "src");
    });
  }

  // 500-turn live browser benchmark
  benchBtn.addEventListener("click", async () => {
    const cfg = APPS[activeKey];
    benchBtn.disabled = true;
    benchOut.textContent = `Running 500 live Wasm32 AOT turns for ${cfg.benchLabel}...`;
    await new Promise((r) => setTimeout(r, 20));
    try {
      if (!coreBytes) coreBytes = await fetchBytes("./alien_touch_core.wasm");
      const appBytes = await fetchBytes(cfg.wasm);
      const r = await runLocalBenchmark(coreBytes, appBytes, cfg.benchHandler, 500);
      benchOut.textContent = `${cfg.benchLabel} · 500 real Wasm32 AOT turns in ${r.wallMs.toFixed(1)} ms | p50=${r.p50Us.toFixed(1)} us · p95=${r.p95Us.toFixed(1)} us · ${r.fps.toLocaleString()} turns/sec · ${r.patchBytes} B AMBP diff`;
    } catch (err) {
      benchOut.textContent = `Benchmark error: ${err.message || err}`;
    } finally {
      benchBtn.disabled = false;
    }
  });

  // Resize observer keeps Wasm layout crisp on viewport changes
  if (typeof ResizeObserver !== "undefined") {
    new ResizeObserver(() => host?.viewport?.()).observe(mount);
  }

  const startApp = new URLSearchParams(globalThis.location?.search || "").get("app");
  mountApp(APPS[startApp] ? startApp : "studio");
}

initBrowserUi();
