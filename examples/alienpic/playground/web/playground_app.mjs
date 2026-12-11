// examples/alienpic/playground/web/playground_app.mjs
// Browser orchestrator for the Zero-Server AlienPic Full-Stack Wasm Playground v2:
//   - Alien Brand Cosmic Dark / Crisp Light theming
//   - 4-Tab Stack Workbench: Web (UI + Backend), DB (AlienDB OLTP), Warehouse (AlienDW), ML (Alien-ML + AlienAI)
//   - 3 Dedicated ES-Module Workers (Warehouse with 5s watchdog, ML RecSys, unloadable Mini-GPT LLM)
//   - Profile B CSP compliant (zero innerHTML / outerHTML / insertAdjacentHTML, zero inline JS/CSS).

import { AlienWebHost } from "./am_web_host.mjs";
import {
  RELOAD_FLAG_AUTO_MIGRATE,
  RELOAD_FLAG_DIFF,
  applyDeltaAmdp,
  gestureTapeCount,
  hotReload,
  hotReloadLive,
  hotReloadReplayTape,
  startGestureTape,
  stopGestureTape,
} from "./am_web_dev_client.mjs";
import { AlienWebNativeRegistry, installStandardServices, scanFlatJson } from "./am_web_native.mjs";
import { createPlaygroundEngine, validateAgentToolCall } from "./playground_engine.mjs";
import { buildPresets, createCodeEditor, DB_PRESETS, WAREHOUSE_PRESETS } from "./playground_editor.mjs";
import { bytesToBase64, base64ToBytes, createPackManager, isFramedReadOnly } from "./playground_packs.mjs";
import { createWarehouseClient } from "./playground_wh_client.mjs";
import { createAlienOsHost } from "./playground_os_host.mjs";
import { assignTrustedSsrSrcdoc, createTrustedWorkerUrl } from "./playground_wasm_rt.mjs";
import { encodeShareHash, decodeShareHash } from "./playground_share.mjs";
import { createAlienOsUi } from "./playground_os_ui.mjs";

import {
  SAFE_ASSET_RE,
  PLAYGROUND_POLICY_MASK,
  SVG_NS,
  asText,
  mkEl,
  mkSvg,
  clampUtf8,
  generateNebulaJpeg,
  packFeedItemEvent,
  buildMultipartBody,
  renderFunnelChartSvg,
  renderMlCurveSvg,
  createLiveAlienPicHost,
} from "./playground_live_host.mjs";
export {
  packFeedItemEvent,
  buildMultipartBody,
  renderFunnelChartSvg,
  renderMlCurveSvg,
  createLiveAlienPicHost,
};

const meta = (n) => document.querySelector(`meta[name="${n}"]`)?.content || "";

async function fetchBytes(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(`HTTP ${r.status} fetching ${url}`);
  return new Uint8Array(await r.arrayBuffer());
}

async function fetchText(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(`HTTP ${r.status} fetching ${url}`);
  return r.text();
}

/** Simple promise RPC wrapper for ML and LLM ES-module Web Workers. */
function makeWorkerRpc(worker) {
  let nextId = 1;
  const inflight = new Map();
  worker.onmessage = (ev) => {
    const m = ev.data || {};
    const p = inflight.get(m.id);
    if (!p) return;
    inflight.delete(m.id);
    p.resolve(m);
  };
  worker.onerror = (err) => {
    for (const [, p] of inflight) p.reject(new Error(err?.message || "Worker error"));
    inflight.clear();
  };
  return {
    call(payload, transfer = []) {
      const id = nextId++;
      return new Promise((resolve, reject) => {
        inflight.set(id, { resolve, reject });
        if (transfer && transfer.length > 0) worker.postMessage({ ...payload, id }, transfer);
        else worker.postMessage({ ...payload, id });
      });
    },
    terminate() {
      for (const [, p] of inflight) p.reject(new Error("Worker terminated"));
      inflight.clear();
      worker.terminate();
    },
  };
}

export async function bootPlayground() {
  const doc = document;
  const win = window;
  const framed = isFramedReadOnly(win);
  if (framed) {
    doc.getElementById("pg-framed-banner")?.classList.remove("pg-hidden");
  }

  const statusDot = doc.getElementById("pg-status-dot");
  const statusText = doc.getElementById("pg-status-text");
  const statusMetrics = doc.getElementById("pg-status-metrics");
  const errBanner = doc.getElementById("pg-error-banner");
  const netList = doc.getElementById("pg-net-list");
  const netDetail = doc.getElementById("pg-net-detail");
  const dbCards = doc.getElementById("pg-db-cards");
  const sqlOut = doc.getElementById("pg-sql-out");
  const ssrMeta = doc.getElementById("pg-ssr-meta");
  const ssrFrame = doc.getElementById("pg-ssr-frame");
  const ssrRaw = doc.getElementById("pg-ssr-raw");
  const whStats = doc.getElementById("pg-wh-stats");
  const whChart = doc.getElementById("pg-wh-chart");
  const whOut = doc.getElementById("pg-wh-out");
  const mlMetricsEl = doc.getElementById("pg-ml-metrics");
  const mlChart = doc.getElementById("pg-ml-chart");
  const mlLog = doc.getElementById("pg-ml-log");
  const mlRankSelect = doc.getElementById("pg-ml-rank-select");
  const mlRankPill = doc.getElementById("pg-ml-rank-pill");
  const aiStatus = doc.getElementById("pg-ai-status");
  const aiLog = doc.getElementById("pg-ai-log");
  const aiInput = doc.getElementById("pg-ai-input");
  const aiLoadBtn = doc.getElementById("pg-ai-load-btn");
  const aiUnloadBtn = doc.getElementById("pg-ai-unload-btn");
  const aiSendBtn = doc.getElementById("pg-ai-send-btn");
  const aiStopBtn = doc.getElementById("pg-ai-stop-btn");
  const mount = doc.getElementById("app");

  function setStatus(kind, msg, metrics = "") {
    statusDot.className = `pg-status-dot pg-dot-${kind}`;
    statusText.textContent = msg;
    if (metrics !== undefined) statusMetrics.textContent = metrics;
    if (kind === "err") {
      errBanner.textContent = msg;
      errBanner.classList.remove("pg-hidden");
    } else {
      errBanner.classList.add("pg-hidden");
    }
  }

  function renderTableInto(target, parsed) {
    target.replaceChildren();
    if (!parsed.ok) {
      target.append(mkEl(doc, "div", "", `AlienQL error: ${parsed.error}`));
      return;
    }
    const tbl = mkEl(doc, "table", "pg-sql-table");
    const thead = mkEl(doc, "thead");
    const hr = mkEl(doc, "tr");
    for (const c of parsed.cols || []) hr.append(mkEl(doc, "th", "", c));
    thead.append(hr);
    const tbody = mkEl(doc, "tbody");
    for (const row of parsed.rows || []) {
      const tr = mkEl(doc, "tr");
      for (const cell of row) tr.append(mkEl(doc, "td", "", String(cell)));
      tbody.append(tr);
    }
    tbl.append(thead, tbody);
    target.append(tbl);
    if (parsed.rendered_sql) {
      const det = mkEl(doc, "details", "pg-sql-export");
      det.append(mkEl(doc, "summary", "", "Rendered SQL (Export Only via sql_render)"));
      det.append(mkEl(doc, "pre", "pg-sql-export-code", parsed.rendered_sql));
      const parts = [];
      if (Array.isArray(parsed.rendered_params) && parsed.rendered_params.length > 0) {
        parts.push(`params=[${parsed.rendered_params.join(", ")}]`);
      }
      if (parsed.explain) parts.push(`plan: ${parsed.explain.replace(/\n/g, " -> ")}`);
      if (parts.length > 0) det.append(mkEl(doc, "div", "pg-sql-export-meta", parts.join(" · ")));
      target.append(det);
    }
  }

  function renderDbCards(stats) {
    if (!stats) return;
    const st = engine.getStorageStats();
    const items = [
      ["MVCC tx_id", `#${stats.tx_id}`],
      ["Posts", stats.posts],
      ["Comments", stats.comments],
      ["Total Likes", stats.total_likes],
      ["AlienGraph Edges", stats.graph_bookmarks],
      ["ADBC Ckpt", `${st.ckptBytes} B`],
      ["ADBW WAL", `${st.walBytes} B`],
      ["like_step", `+${stats.like_step}`],
    ];
    dbCards.replaceChildren(...items.map(([k, v]) => {
      const c = mkEl(doc, "div", "pg-db-card");
      c.append(mkEl(doc, "span", "pg-db-card-k", k), mkEl(doc, "span", "pg-db-card-v", String(v)));
      return c;
    }));
  }

  const netLog = [];
  function recordNet(entry) {
    netLog.unshift(entry);
    if (netLog.length > 40) netLog.pop();
    const row = mkEl(doc, "div", "pg-net-row");
    const codeCls = entry.status < 300 ? "pg-code-2xx" : entry.status < 500 ? "pg-code-4xx" : "pg-code-5xx";
    row.append(
      mkEl(doc, "span", `pg-net-code ${codeCls}`, String(entry.status)),
      mkEl(doc, "span", "", entry.method),
      mkEl(doc, "span", "pg-net-path", entry.path),
      mkEl(doc, "span", "pg-net-ms", `${entry.ms.toFixed(1)}ms`),
    );
    row.addEventListener("click", () => {
      let pretty = entry.body;
      try { pretty = JSON.stringify(JSON.parse(entry.body), null, 2); } catch { /* raw html */ }
      netDetail.textContent = `${entry.method} ${entry.path}  [${entry.status}]  route=${entry.route}  tx=#${entry.txId}  (${entry.ms.toFixed(1)} ms)\n\n${pretty}`;
    });
    netList.prepend(row);
    while (netList.children.length > 40) netList.lastChild.remove();
    if (entry.stats) renderDbCards(entry.stats);
  }

  // 1. Boot AlienOS microkernel + core Web/DB Wasm modules + source templates in parallel
  const packsBase = meta("ap-packs-base") || "./packs/";
  const [osWasmBytes, vmBytes, compBytes, backBytes, initAmbc, defaultUiSrc, defaultBackendSrc, defaultModelSrc, packsManifestText] = await Promise.all([
    fetchBytes(meta("ap-os-wasm") || "./alien_os.wasm"),
    fetchBytes(meta("ap-vm-wasm")),
    fetchBytes(meta("ap-compiler-wasm")),
    fetchBytes(meta("ap-backend-wasm")),
    fetchBytes(meta("ap-initial-ambc")),
    fetchText(meta("ap-ui-src")),
    fetchText(meta("ap-backend-src")),
    fetchText(meta("ap-model-src")).catch(() => ""),
    fetchText(`${packsBase}manifest.json`).catch(() => "{\"version\":2,\"packs\":{}}"),
  ]);

  const packs = createPackManager({ packsBase, framedReadOnly: framed });

  // 2. Initialize Warehouse client & ML worker lazily in parallel
  let whReady = false;
  let whSummary = null;
  let mlRpc = null;
  let mlReady = false;
  let mlLastPackB64 = "";
  let mlRankMode = "off";
  let mlLastEval = null;
  let mlTrainHistory = [];
  let cachedMlSplit = null;
  let llmRpc = null;
  let llmLoaded = false;
  let llmGenerating = false;
  let llmGenSeq = 0;
  let uploadComposer = null;
  let osUi = null;

  const presets = buildPresets(defaultUiSrc, defaultBackendSrc, defaultModelSrc);

  // Boot the stateful AlienOS microkernel FIRST so every Playground domain is governed from tick 1!
  const osHost = await createAlienOsHost({
    osWasmBytes,
    framedReadOnly: framed,
    initialFiles: {
      "/apps/alienpic/ui.aln": presets.default.ui,
      "/apps/alienpic/backend.aln": presets.default.backend,
      "/apps/alienpic/model.aln": presets.default.ml,
      "/apps/alienpic/aql/console.aql": presets.default.aql,
      "/apps/alienpic/aql/warehouse.aql": presets.default.wh,
      "/data/packs/manifest.json": packsManifestText,
    },
    onStateChange: (snap) => osUi?.refresh(snap),
    onDomainCrashRequest: (dom) => handleCrashDomain(dom),
    isDomainLazyIdle: (dom) => {
      if (dom === "alienai") return !llmLoaded;
      if (dom === "aliendw") return !whReady;
      if (dom === "alienml") return !mlReady;
      return false;
    },
  });

  const WH_WRITE_OPS = new Set(["wh_load_packs", "wh_import", "wh_delta_write", "wh_reset"]);
  const whClient = createWarehouseClient({
    wasmUrl: meta("ap-warehouse-wasm") || "./alienpic_warehouse.wasm",
    framedReadOnly: framed,
    onStatus: (m) => setStatus("busy", m),
    osCheckOp: (op) => (WH_WRITE_OPS.has(op) ? osHost.checkDwWrite(op) : osHost.checkDwRead(op)),
    osTransfer: async ({ src, dst, label, bytes, stagePost, releasePost, discardPost }) => {
      const txBuf = bytes.slice().buffer;
      const xfer = await osHost.transferLinearBuffer({
        src,
        dst,
        label,
        byteLen: txBuf.byteLength,
        onDetachPost: async (xid) => {
          const r = await stagePost(xid, txBuf);
          if (!r?.ok) throw new Error(r?.error || "Warehouse STAGE_TRANSFER failed");
        },
        onRelease: (xid) => releasePost(xid),
        onDiscard: (xid) => discardPost(xid),
      });
      return xfer.result;
    },
  });

  const engine = await createPlaygroundEngine({
    compilerWasmBytes: compBytes,
    backendWasmBytes: backBytes,
    framedReadOnly: framed,
    onNetwork: recordNet,
    onCdc: () => host?.pushFeedToVm?.(),
    onWarehouseDelta: (table, row) => {
      if (!whReady) return;
      whClient.appendDeltaEvent(table, row).then(async () => {
        whSummary = await whClient.summaryFast();
        renderWhSummary(whSummary);
      }).catch(() => {});
    },
    osGate: {
      checkDbRead: (label) => osHost.checkDbRead(label),
      checkDbWrite: (label) => osHost.checkDbWrite(label),
      authorizeConfirmedLike: (rec) => osHost.authorizeConfirmedLike(rec),
      authorizeConfirmedDraft: (rec) => osHost.authorizeConfirmedDraft(rec),
    },
  });
  await engine.init(defaultBackendSrc);

  function renderWhSummary(sum) {
    if (!sum) return;
    const st = whClient.getState();
    whStats.textContent = `users=${sum.users_rows} · acct=${sum.account_rows} · eng=${sum.engagement_rows} · deltas=+${st.deltaCount} (epoch=${st.resetEpoch})`;
    renderFunnelChartSvg(doc, whChart, sum.funnel || []);
  }

  function updateMlPill() {
    mlRankSelect.value = mlRankMode;
    mlRankPill.textContent = mlRankMode === "off" ? "ML Rank: Off" : `ML Rank: ${mlRankMode}`;
    mlRankPill.classList.toggle("pg-ml-pill-on", mlRankMode !== "off");
  }

  async function rankFeedCandidates(posts, feedData) {
    if (mlRankMode === "off" || !mlReady || !mlRpc || posts.length === 0) return null;
    const mlGate = osHost.checkMlRead("score_online");
    if (!mlGate.ok) return null;
    const cands = await engine.getFeedCandidates({});
    if (!cands.ok || !cands.posts?.length) return null;
    const byId = new Map(posts.map((p) => [p.id, p]));
    const scoringPosts = cands.posts.filter((c) => byId.has(c.id));
    if (scoringPosts.length === 0) return null;
    const res = await mlRpc.call({
      type: "SCORE_ONLINE",
      mode: mlRankMode,
      explorerWorld: "Europa",
      nowUnix: cands.now_unix || Math.floor(Date.now() / 1000),
      posts: scoringPosts,
    });
    if (!res.ok || !res.data?.scores) return null;
    const scoreMap = new Map();
    for (const s of res.data.scores) scoreMap.set(s.id, s.score_pm | 0);
    const ordered = [...posts].sort((a, b) => (scoreMap.get(b.id) ?? 0) - (scoreMap.get(a.id) ?? 0));
    return { posts: ordered, scoreMap };
  }

  const files = {
    ui: presets.default.ui,
    backend: presets.default.backend,
    aql: presets.default.aql,
    wh: presets.default.wh,
    ml: presets.default.ml,
  };
  let activeStack = "web";
  let activeTab = "ui";
  let currentAmbc = initAmbc;
  let currentSchemaHash = engine.compileUi(files.ui).schemaHash || "";
  let host = null;
  let lastSsrPostId = 24;

  async function refreshSsr(pid = lastSsrPostId) {
    lastSsrPostId = pid;
    const r = await engine.request({ method: "GET", path: `/p/${pid}` });
    ssrMeta.textContent = `GET /p/${pid} -> HTTP ${r.status} (${r.ms.toFixed(1)} ms) via web.html SafeHtml`;
    ssrRaw.textContent = r.body;
    const isSafeHtml = r.status >= 200 && r.status < 300
      && typeof r.contentType === "string" && r.contentType.toLowerCase().includes("text/html");
    ssrFrame.setAttribute?.("sandbox", "");
    if (isSafeHtml) {
      assignTrustedSsrSrcdoc(
        ssrFrame,
        `<!doctype html><html><head><meta charset="utf-8"><title>AlienWeb SafeHtml SSR</title></head><body>${r.body}</body></html>`
      );
    } else {
      const esc = String(r.body ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
      assignTrustedSsrSrcdoc(
        ssrFrame,
        `<!doctype html><html><head><meta charset="utf-8"><title>AlienWeb Plain Response</title></head><body><pre>${esc}</pre></body></html>`
      );
    }
  }

  async function mountVm(ambcBytes) {
    if (host) host.destroy();
    mount.replaceChildren();
    const { instance } = await WebAssembly.instantiate(vmBytes, {});
    host = createLiveAlienPicHost({
      vmInstance: instance,
      mount,
      engine,
      assetBase: meta("ap-assets"),
      onOpenSsr: (pid) => { switchInsp("ssr"); refreshSsr(pid); },
      onRankFeed: rankFeedCandidates,
      onOpenAiPanel: () => switchInsp("ai"),
      onPrefillUpload: (api, deadApi) => {
        if (api) uploadComposer = api;
        else if (!deadApi || uploadComposer === deadApi) uploadComposer = null;
      },
    });
    host.start(ambcBytes);
    host.syncThemeToVm(doc.documentElement.dataset.theme === "light");
  }

  await mountVm(currentAmbc);
  engine.setUiBase?.(defaultUiSrc, currentAmbc, currentSchemaHash);
  win.addEventListener("resize", () => host?.viewport());
  await refreshSsr(24);

  // 3. Boot Warehouse starter 2K packs + ML pretrained RecSys worker in background (non-blocking UI!)
  async function bootAnalyticsAndMl() {
    try {
      const [uPack, aPack, ePack, recPack] = await Promise.all([
        packs.loadPack("users_dim_200"),
        packs.loadPack("account_events_500"),
        packs.loadPack("engagement_events_1500"),
        packs.loadPack("recsys_pretrained"),
      ]);
      whSummary = await whClient.init({
        usersBytes: uPack.bytes,
        accountBytes: aPack.bytes,
        engagementBytes: ePack.bytes,
      });
      whReady = true;
      renderWhSummary(whSummary);

      const mlW = new Worker(createTrustedWorkerUrl("./playground_ml_worker.mjs", import.meta.url), { type: "module" });
      mlRpc = makeWorkerRpc(mlW);
      mlLastPackB64 = bytesToBase64(recPack.bytes);
      const initMl = await mlRpc.call({
        type: "INIT",
        wasmUrl: meta("ap-ml-wasm") || "./alienpic_ml.wasm",
        packB64: mlLastPackB64,
        workerGen: osHost.getDomainGen("alienml"),
      });
      if (initMl.ok) {
        mlReady = true;
        cachedMlSplit = await whClient.extractMlSplit({ maxTrain: 220, maxVal: 130 });
        const ev = await mlRpc.call({ type: "EVAL_SPLIT", rows: cachedMlSplit.val || [] });
        if (ev.ok && ev.data) {
          mlLastEval = ev.data;
          mlTrainHistory = [{ step: 0, loss: ev.data.eng_logloss || 0.55, auc: ev.data.eng_auc || 0.72 }];
          renderMlEval(ev.data);
        }
        osUi?.refresh();
      }
    } catch (e) {
      whStats.textContent = `Warehouse/ML init note: ${e?.message || e}`;
    }
  }
  bootAnalyticsAndMl();

  function renderMlEval(ev) {
    if (!ev) return;
    mlMetricsEl.textContent = `arch=${ev.arch} · Eng AUC=${ev.eng_auc.toFixed(3)} (base ${ev.base_eng_auc.toFixed(3)}) · Vir AUC=${ev.vir_auc.toFixed(3)} (base ${ev.base_vir_auc.toFixed(3)})`;
    renderMlCurveSvg(doc, mlChart, mlTrainHistory, ev.base_eng_auc || 0.58);
  }

  let applyChain = Promise.resolve();
  let lastAppliedUiSrc = files.ui;

  async function applyUiSource(source) {
    setStatus("busy", "Compiling alienpic.aln in Wasm...");
    const prevAmbc = currentAmbc;
    const prevSrc = lastAppliedUiSrc;
    const prevSchemaHash = currentSchemaHash;
    const res = engine.compileUi(source);
    if (!res.ok) {
      setStatus("err", `UI compile error: ${res.error}`, `${res.ms.toFixed(1)} ms`);
      return false;
    }
    if (host && res.mode === 0 && prevAmbc) {
      lastAppliedUiSrc = source;
      setStatus("ok", "No-op edit (0 fns recompiled)",
        `${res.ms.toFixed(2)} ms · 0 B delta · schema ${(res.schemaHash || currentSchemaHash || "").slice(0, 8)}`);
      return true;
    }
    let nextAmbc = res.ambc;
    let deltaUsed = false;
    if (host && res.mode === 1 && res.amdp && res.amdp.length > 0 && prevAmbc) {
      const patched = applyDeltaAmdp(host, prevAmbc, res.amdp);
      if (patched && patched.length > 0) {
        nextAmbc = patched;
        deltaUsed = true;
      }
    }
    if (!nextAmbc || nextAmbc.length === 0) {
      engine.setUiBase?.(prevSrc, prevAmbc, prevSchemaHash);
      setStatus("err", "UI compile produced empty AMBC payload", `${res.ms.toFixed(1)} ms`);
      return false;
    }
    const liveFlags = RELOAD_FLAG_DIFF | RELOAD_FLAG_AUTO_MIGRATE;
    if (host) {
      const tapeTurns = gestureTapeCount(host);
      const rc = tapeTurns > 0
        ? hotReloadReplayTape(host, nextAmbc, liveFlags)
        : hotReloadLive(host, nextAmbc, liveFlags);
      if (rc >= 0) {
        const schemaChanged = Boolean(res.schemaHash && currentSchemaHash && res.schemaHash !== currentSchemaHash);
        currentAmbc = nextAmbc;
        lastAppliedUiSrc = source;
        if (res.schemaHash) currentSchemaHash = res.schemaHash;
        engine.setUiBase?.(source, nextAmbc, currentSchemaHash);
        const label = tapeTurns > 0
          ? `Replayed ${tapeTurns} gesture turns on live edit!`
          : schemaChanged
            ? "Auto-migrated State schema in-place (0 view resets!)"
            : deltaUsed
              ? "Incremental AMDP hot-reload (state preserved!)"
              : "Hot-reloaded alienpic.aln (state preserved!)";
        const wireStat = deltaUsed
          ? `${res.amdp.length} B AMDP delta (${res.recompiledFns} fn)`
          : `${nextAmbc.length} B AMBC`;
        setStatus("ok", label,
          `${res.ms.toFixed(2)} ms · ${wireStat} · schema ${(res.schemaHash || "").slice(0, 8)}`);
        return true;
      }
      if (tapeTurns > 0) {
        engine.setUiBase?.(prevSrc, prevAmbc, prevSchemaHash);
        const failTurn = host.devReplayFailedTurn >= 0 ? ` at turn ${host.devReplayFailedTurn}` : "";
        setStatus("err", `Gesture tape replay rolled back${failTurn} (rc=${rc}); prior frame preserved`,
          `${res.ms.toFixed(2)} ms`);
        return false;
      }
      if (rc !== -1 && rc !== -14) {
        engine.setUiBase?.(prevSrc, prevAmbc, prevSchemaHash);
        setStatus("err", `Live hot-reload rolled back (rc=${rc}); prior frame preserved`,
          `${res.ms.toFixed(2)} ms`);
        return false;
      }
      if (res.schemaHash && res.schemaHash === currentSchemaHash) {
        const fb = hotReload(host, nextAmbc);
        if (fb >= 0) {
          currentAmbc = nextAmbc;
          lastAppliedUiSrc = source;
          engine.setUiBase?.(source, nextAmbc, currentSchemaHash);
          setStatus("ok", "Hot-reloaded alienpic.aln (state preserved!)",
            `${res.ms.toFixed(1)} ms · ${nextAmbc.length} B AMBC · schema ${res.schemaHash.slice(0, 8)}`);
          return true;
        }
      }
    }
    currentAmbc = nextAmbc;
    lastAppliedUiSrc = source;
    currentSchemaHash = res.schemaHash;
    engine.setUiBase?.(source, nextAmbc, currentSchemaHash);
    await mountVm(nextAmbc);
    setStatus("ok", "Recompiled & remounted alienpic.aln (new State schema)",
      `${res.ms.toFixed(1)} ms · ${nextAmbc.length} B AMBC · schema ${(res.schemaHash || "").slice(0, 8)}`);
    return true;
  }

  win.__alienTouchDev = {
    startGestureTape: () => (host ? startGestureTape(host) : -1),
    stopGestureTape: () => (host ? stopGestureTape(host) : -1),
    gestureTapeCount: () => (host ? gestureTapeCount(host) : 0),
    replayTape: () => (host && currentAmbc ? hotReloadReplayTape(host, currentAmbc, RELOAD_FLAG_DIFF | RELOAD_FLAG_AUTO_MIGRATE) : -1),
  };

  function applyActiveTab(source) {
    const tab = activeTab;
    const next = applyChain.then(async () => {
      files[tab] = source;
      if (tab === "ui") {
        if (!framed) {
          const w = osHost.vfsWrite("workbench", "/apps/alienpic/ui.aln", source);
          if (!w.ok) {
            setStatus("err", `AlienOS VFS denied ui.aln write: ${w.error}`);
            return;
          }
        }
        await applyUiSource(source);
      } else if (tab === "backend") {
        setStatus("busy", "Validating backend.aln via web.router...");
        if (!framed) {
          const w = osHost.vfsWrite("workbench", "/apps/alienpic/backend.aln", source);
          if (!w.ok) {
            setStatus("err", `AlienOS VFS denied backend.aln write: ${w.error}`);
            return;
          }
        }
        const chk = engine.setBackendSrc(source);
        if (!chk.ok) {
          setStatus("err", `backend.aln error: ${chk.error}`, `${chk.ms.toFixed(1)} ms`);
          return;
        }
        if (chk.ml_rank_mode && chk.ml_rank_mode !== mlRankMode) {
          mlRankMode = chk.ml_rank_mode;
          updateMlPill();
        }
        await host?.pushFeedToVm?.();
        await refreshSsr(lastSsrPostId);
        setStatus("ok", `Applied backend.aln live (${chk.routes} custom routes, like_step=+${chk.like_step})`,
          `${chk.ms.toFixed(1)} ms · sort=${chk.default_sort} · ml=${mlRankMode}`);
      } else if (tab === "aql") {
        setStatus("busy", "Running OLTP AlienQL (AQL) on AlienDB Wasm...");
        if (!framed) osHost.vfsWrite("workbench", "/apps/alienpic/aql/console.aql", source);
        const r = await engine.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: source.trim() }) });
        const parsed = JSON.parse(r.body);
        switchInsp("db");
        renderTableInto(sqlOut, parsed);
        if (!parsed.ok) {
          setStatus("err", `AlienQL error: ${parsed.error}`, `${r.ms.toFixed(1)} ms`);
          return;
        }
        if (r.sseEvent) await host?.pushFeedToVm?.();
        setStatus("ok", `AlienDB AlienQL OK (${parsed.affected} row(s), tx=#${r.txId})`, `${r.ms.toFixed(1)} ms`);
      } else if (tab === "wh") {
        if (!whReady) { setStatus("busy", "Warehouse Worker still booting..."); return; }
        setStatus("busy", "Running Wave 7 AlienQL on AlienDW Worker (5 s watchdog)...");
        switchInsp("wh");
        try {
          // Running read-only Warehouse AlienQL succeeds even if o_vfs W is revoked; VFS save is best-effort for query buffer
          if (!framed) osHost.vfsWrite("workbench", "/apps/alienpic/aql/warehouse.aql", source);
          const res = await whClient.queryAql(source.trim());
          renderTableInto(whOut, res);
          if (!res.ok) {
            setStatus("err", `Warehouse AlienQL error: ${res.error}`, `${(res.ms || 0).toFixed(1)} ms`);
            return;
          }
          setStatus("ok", `AlienDW AlienQL OK (${(res.rows || []).length} rows)`, `${(res.ms || 0).toFixed(1)} ms`);
        } catch (e) {
          setStatus("err", `Warehouse query failed: ${e?.message || e}`);
        }
      } else if (tab === "ml") {
        if (!mlReady || !mlRpc) { setStatus("busy", "Alien-ML Worker still booting..."); return; }
        const mlGate = osHost.checkMlRead("check_config");
        if (!mlGate.ok) { setStatus("err", `AlienOS denied ML check: ${mlGate.error}`); return; }
        setStatus("busy", "Checking model.aln configuration...");
        switchInsp("ml");
        if (!framed) {
          const w = osHost.vfsWrite("workbench", "/apps/alienpic/model.aln", source);
          if (!w.ok) {
            setStatus("err", `AlienOS VFS denied model.aln write: ${w.error}`);
            return;
          }
        }
        const chk = await mlRpc.call({ type: "CHECK_CONFIG", modelSrc: source });
        if (!chk.ok) {
          setStatus("err", `model.aln error: ${chk.error}`, `${(chk.ms || 0).toFixed(1)} ms`);
          return;
        }
        const cfg = chk.data;
        mlLog.textContent = `Validated model.aln: arch=${cfg.arch}, hidden=${JSON.stringify(cfg.hidden_dims)}, lr=${cfg.lr}, opt=${cfg.optimizer}, steps=${cfg.steps}. Click "Train in Browser" to train fresh weights!`;
        setStatus("ok", `model.aln valid (arch=${cfg.arch}, lr=${cfg.lr})`, `${(chk.ms || 0).toFixed(1)} ms`);
      }
    });
    applyChain = next.catch(() => {});
    return next;
  }

  const autoChk = doc.getElementById("pg-auto-reload");
  const editor = createCodeEditor({
    doc,
    textarea: doc.getElementById("pg-textarea"),
    highlightEl: doc.getElementById("pg-highlight"),
    highlightCodeEl: doc.getElementById("pg-highlight-code"),
    gutterEl: doc.getElementById("pg-gutter"),
    onRun: (v) => applyActiveTab(v),
    onChange: (v) => {
      files[activeTab] = v;
      if (!framed && autoChk.checked && (activeTab === "ui" || activeTab === "backend" || activeTab === "ml")) {
        applyActiveTab(v);
      }
    },
  });
  editor.setValue(files.ui, "aln");
  setStatus("ok", "Ready: edit Web, DB, Warehouse, or ML tabs live in WebAssembly!",
    `${initAmbc.length} B AMBC · schema ${currentSchemaHash.slice(0, 8)}`);

  function syncSubtabVisibility() {
    doc.getElementById("pg-web-subtabs").classList.toggle("pg-hidden", activeStack !== "web");
    doc.getElementById("pg-db-subtabs").classList.toggle("pg-hidden", activeStack !== "db");
    doc.getElementById("pg-wh-subtabs").classList.toggle("pg-hidden", activeStack !== "warehouse");
    doc.getElementById("pg-ml-subtabs").classList.toggle("pg-hidden", activeStack !== "ml");
    for (const b of doc.querySelectorAll(".pg-stack-tabs .pg-tab")) {
      const on = b.dataset.stack === activeStack;
      b.classList.toggle("pg-tab-active", on);
      b.setAttribute("aria-selected", on ? "true" : "false");
    }
    for (const b of doc.querySelectorAll("#pg-web-subtabs .pg-subtab")) {
      b.classList.toggle("pg-subtab-active", b.dataset.tab === activeTab);
    }
  }

  function switchTab(tab) {
    files[activeTab] = editor.getValue();
    activeTab = tab;
    if (tab === "ui" || tab === "backend") activeStack = "web";
    else if (tab === "aql") activeStack = "db";
    else if (tab === "wh") activeStack = "warehouse";
    else if (tab === "ml") activeStack = "ml";
    syncSubtabVisibility();
    editor.setValue(files[tab], "aln");
  }

  function switchInsp(name) {
    for (const b of doc.querySelectorAll(".pg-insp-tabs .pg-tab")) {
      b.classList.toggle("pg-tab-active", b.dataset.insp === name);
    }
    for (const id of ["net", "db", "ssr", "wh", "ml", "ai"]) {
      doc.getElementById(`pg-insp-${id}`).classList.toggle("pg-hidden", id !== name);
    }
  }

  for (const b of doc.querySelectorAll(".pg-stack-tabs .pg-tab")) {
    b.addEventListener("click", () => {
      const s = b.dataset.stack;
      if (s === "web") switchTab(activeTab === "backend" ? "backend" : "ui");
      else if (s === "db") { switchTab("aql"); switchInsp("db"); }
      else if (s === "warehouse") { switchTab("wh"); switchInsp("wh"); }
      else if (s === "ml") { switchTab("ml"); switchInsp("ml"); }
    });
  }
  for (const b of doc.querySelectorAll("#pg-web-subtabs .pg-subtab")) {
    b.addEventListener("click", () => switchTab(b.dataset.tab));
  }
  for (const b of doc.querySelectorAll(".pg-insp-tabs .pg-tab")) {
    b.addEventListener("click", () => switchInsp(b.dataset.insp));
  }
  for (const b of doc.querySelectorAll("[data-db-preset]")) {
    b.addEventListener("click", () => {
      const aql = DB_PRESETS[b.dataset.dbPreset];
      if (!aql) return;
      switchTab("aql");
      editor.setValue(aql, "aln");
      applyActiveTab(aql);
    });
  }
  for (const b of doc.querySelectorAll("[data-wh-preset]")) {
    b.addEventListener("click", () => {
      const aql = WAREHOUSE_PRESETS[b.dataset.whPreset];
      if (!aql) return;
      switchTab("wh");
      editor.setValue(aql, "aln");
      applyActiveTab(aql);
    });
  }

  // Theme toggle (Cosmic Dark <-> Crisp Light) synced with live AlienPic Wasm UI!
  const themeBtn = doc.getElementById("pg-theme-btn");
  function setTheme(theme) {
    const isLight = theme === "light";
    doc.documentElement.dataset.theme = isLight ? "light" : "dark";
    themeBtn.textContent = isLight ? "Dark Mode" : "Light Mode";
    host?.syncThemeToVm?.(isLight);
    if (!framed) {
      try { win.localStorage?.setItem("alienpic_pg_theme", theme); } catch { /* ignore */ }
    }
  }
  themeBtn.addEventListener("click", () => {
    setTheme(doc.documentElement.dataset.theme === "light" ? "dark" : "light");
  });
  if (!framed) {
    try {
      const savedTheme = win.localStorage?.getItem("alienpic_pg_theme");
      if (savedTheme === "light" || savedTheme === "dark") setTheme(savedTheme);
    } catch { /* ignore */ }
  }

  // Warehouse 50K optional pack download, local .alndw import, and Reset Deltas
  doc.getElementById("pg-wh-dl50k-btn").addEventListener("click", async (ev) => {
    const btn = ev.currentTarget;
    btn.disabled = true;
    try {
      setStatus("busy", "Downloading & SHA-256 verifying 50K AlienDW packs (692 KiB)...");
      const [a10k, e40k] = await Promise.all([
        packs.loadPack("account_events_10k", { optional: true }),
        packs.loadPack("engagement_events_40k", { optional: true }),
      ]);
      whSummary = await whClient.loadPacks({ accountBytes: a10k.bytes, engagementBytes: e40k.bytes });
      renderWhSummary(whSummary);
      cachedMlSplit = await whClient.extractMlSplit({ maxTrain: 280, maxVal: 160 });
      btn.textContent = "50K Pack Active";
      setStatus("ok", `Loaded 50K AlienDW pack (${whSummary.engagement_rows} engagement + ${whSummary.account_rows} account rows, SHA-256 verified)`);
    } catch (e) {
      btn.disabled = false;
      setStatus("err", `50K pack download failed: ${e?.message || e}`);
    }
  });

  doc.getElementById("pg-wh-import-input").addEventListener("change", async (ev) => {
    const f = ev.target.files?.[0];
    ev.target.value = "";
    if (!f) return;
    try {
      setStatus("busy", `Validating local ALNDW1 pack ${f.name} (TrustUntrusted)...`);
      const rec = await packs.readLocalImportFile(f, "alndw");
      const { validation, summary } = await whClient.validateAndImportPack(rec.bytes);
      whSummary = summary;
      renderWhSummary(whSummary);
      setStatus("ok", `Imported ${f.name} -> ${validation.table} (${validation.rows} rows, CRC32C verified)`);
    } catch (e) {
      setStatus("err", `ALNDW1 import rejected: ${e?.message || e}`);
    }
  });

  doc.getElementById("pg-wh-reset-btn").addEventListener("click", async () => {
    if (framed) { setStatus("err", "Reset disabled in framed read-only preview."); return; }
    whSummary = await whClient.resetDeltas();
    renderWhSummary(whSummary);
    setStatus("ok", "Warehouse deltas cleared (durable resetEpoch bumped)");
  });

  // Alien-ML live browser training, eval, online ranking toggle, and .alnm export/import
  mlRankSelect.addEventListener("change", async () => {
    mlRankMode = mlRankSelect.value;
    updateMlPill();
    await host?.pushFeedToVm?.();
    setStatus("ok", mlRankMode === "off" ? "Live ML feed ranking turned off" : `Live AlienPic feed re-ranked via Alien-ML (${mlRankMode})`);
  });

  doc.getElementById("pg-ml-train-btn").addEventListener("click", async (ev) => {
    if (framed) { setStatus("err", "Training writes disabled in framed read-only preview."); return; }
    if (!mlReady || !mlRpc || !whReady) { setStatus("busy", "ML/Warehouse Workers still initializing..."); return; }
    const mlGate = osHost.checkMlWrite("train_browser");
    if (!mlGate.ok) { setStatus("err", `AlienOS denied ML training: ${mlGate.error}`); return; }
    const btn = ev.currentTarget;
    btn.disabled = true;
    switchInsp("ml");
    try {
      const modelSrc = activeTab === "ml" ? editor.getValue() : files.ml;
      const chk = await mlRpc.call({ type: "CHECK_CONFIG", modelSrc });
      if (!chk.ok) throw new Error(chk.error || "Invalid model.aln");
      const cfg = chk.data;
      if (!cachedMlSplit) cachedMlSplit = await whClient.extractMlSplit({ maxTrain: 220, maxVal: 130 });
      const initR = await mlRpc.call({
        type: "INIT_PACK",
        modelSrc,
        worldPriorsJson: JSON.stringify(cachedMlSplit.world_priors || {}),
        seed: 42,
      });
      if (!initR.ok) throw new Error(initR.error || "INIT_PACK failed");
      let ownedModelGen = initR.modelGen;

      const steps = Math.min(30, Math.max(2, cfg.epochs || cfg.steps || 10));
      const bsz = Math.min(64, Math.max(16, cfg.batch_size || 48));
      const maxTr = Math.min(1200, Math.max(100, cfg.train_rows || 480));
      const trRows = (cachedMlSplit.train || []).slice(0, maxTr);
      const valRows = cachedMlSplit.val || [];
      mlTrainHistory = [];
      const lines = [`Training ${cfg.arch} (lr=${cfg.lr}, opt=${cfg.optimizer}, ${steps} epochs, ${trRows.length} rows)...`];
      mlLog.textContent = lines.join("\n");

      for (let s = 0; s < steps; s++) {
        const start = (s * bsz) % Math.max(1, trRows.length);
        const batch = [];
        for (let i = 0; i < bsz && trRows.length > 0; i++) batch.push(trRows[(start + i) % trRows.length]);
        const tr = await mlRpc.call({
          type: "TRAIN_STEP",
          expectModelGen: ownedModelGen,
          batch,
          lr: cfg.lr,
          optimizer: cfg.optimizer,
        });
        if (!tr.ok) throw new Error(tr.error || "TRAIN_STEP failed");
        ownedModelGen = tr.modelGen;
        const evR = await mlRpc.call({ type: "EVAL_SPLIT", rows: valRows });
        if (evR.ok && evR.data) {
          mlLastEval = evR.data;
          mlTrainHistory.push({ step: s + 1, loss: tr.data.eng_loss, auc: evR.data.eng_auc });
          renderMlEval(evR.data);
          lines.push(`step ${s + 1}/${steps}: eng_loss=${tr.data.eng_loss.toFixed(3)} · val_eng_auc=${evR.data.eng_auc.toFixed(3)} · val_vir_auc=${evR.data.vir_auc.toFixed(3)} (${tr.ms.toFixed(0)} ms)`);
          mlLog.textContent = lines.slice(-10).join("\n");
        }
      }
      if (mlRankMode !== "off") await host?.pushFeedToVm?.();
      setStatus("ok", `Trained ${cfg.arch} in browser: val Eng AUC=${mlLastEval?.eng_auc?.toFixed(3)} vs base ${mlLastEval?.base_eng_auc?.toFixed(3)}`);
    } catch (e) {
      setStatus("err", `ML training error: ${e?.message || e}`);
    } finally {
      btn.disabled = false;
    }
  });

  doc.getElementById("pg-ml-eval-btn").addEventListener("click", async () => {
    if (!mlReady || !mlRpc || !whReady) return;
    const mlGate = osHost.checkMlRead("eval_split");
    if (!mlGate.ok) { setStatus("err", `AlienOS denied ML eval: ${mlGate.error}`); return; }
    switchInsp("ml");
    if (!cachedMlSplit) cachedMlSplit = await whClient.extractMlSplit({ maxTrain: 220, maxVal: 130 });
    const ev = await mlRpc.call({ type: "EVAL_SPLIT", rows: cachedMlSplit.val || [] });
    if (ev.ok && ev.data) {
      mlLastEval = ev.data;
      renderMlEval(ev.data);
      mlLog.textContent = JSON.stringify(ev.data, null, 2);
      setStatus("ok", `Val Eval: Eng AUC=${ev.data.eng_auc.toFixed(3)}, Vir AUC=${ev.data.vir_auc.toFixed(3)}`, `${ev.ms.toFixed(1)} ms`);
    }
  });

  doc.getElementById("pg-ml-export-btn").addEventListener("click", async () => {
    if (!mlReady || !mlRpc) return;
    const mlGate = osHost.checkMlRead("export_alnm");
    if (!mlGate.ok) { setStatus("err", `AlienOS denied ML export: ${mlGate.error}`); return; }
    const r = await mlRpc.call({ type: "GET_PACK" });
    if (!r.ok || !r.pack_b64) return;
    const bytes = base64ToBytes(r.pack_b64);
    const url = URL.createObjectURL(new Blob([bytes], { type: "application/octet-stream" }));
    const a = mkEl(doc, "a");
    a.href = url;
    a.download = "alienpic_recsys_trained.alnm";
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
    setStatus("ok", `Exported ${bytes.length} B ALNM1 model pack`);
  });

  doc.getElementById("pg-ml-import-input").addEventListener("change", async (ev) => {
    const f = ev.target.files?.[0];
    ev.target.value = "";
    if (!f || !mlReady || !mlRpc) return;
    try {
      const mlGate = osHost.checkMlWrite("import_alnm");
      if (!mlGate.ok) throw new Error(mlGate.error || "ERR_CAP_DENIED");
      const rec = await packs.readLocalImportFile(f, "alnm");
      const packB64 = bytesToBase64(rec.bytes);
      const txBuf = rec.bytes.slice().buffer;
      const xfer = await osHost.transferLinearBuffer({
        src: "workbench",
        dst: "alienml",
        label: f.name,
        byteLen: txBuf.byteLength,
        onDetachPost: async (xid) => {
          const sr = await mlRpc.call({ type: "STAGE_TRANSFER", xid, op: "SET_PACK", transferBuf: txBuf }, [txBuf]);
          if (!sr?.ok) throw new Error(sr?.error || "ML STAGE_TRANSFER failed");
        },
        onDiscard: (xid) => mlRpc.call({ type: "IPC_DISCARD", xid }),
        onRelease: (xid) => mlRpc.call({ type: "IPC_RELEASE", xid }),
      });
      const r = xfer.result;
      if (!r?.ok) throw new Error(r?.error || "Invalid ALNM1 pack");
      mlLastPackB64 = packB64;
      if (cachedMlSplit) {
        const evR = await mlRpc.call({ type: "EVAL_SPLIT", rows: cachedMlSplit.val || [] });
        if (evR.ok && evR.data) renderMlEval(evR.data);
      }
      if (mlRankMode !== "off") await host?.pushFeedToVm?.();
      setStatus("ok", `Imported ALNM1 weights ${f.name} via AlienOS Linear IPC (${rec.bytes.length} B, CRC32C verified)`);
    } catch (e) {
      setStatus("err", `ALNM1 import rejected: ${e?.message || e}`);
    }
  });

  // AlienAI On-Demand Unloadable Mini-GPT Agentic Assistant
  function appendAiMsg(text) {
    aiLog.prepend(mkEl(doc, "div", "pg-ai-msg", text));
  }

  function clearPendingConfirmCards() {
    engine.invalidateConfirmTokens();
    for (const el of aiLog.querySelectorAll(".pg-ai-confirm")) el.remove();
  }

  function unloadLlm() {
    llmGenSeq++;
    llmGenerating = false;
    clearPendingConfirmCards();
    if (llmRpc) {
      llmRpc.terminate();
      llmRpc = null;
    }
    llmLoaded = false;
    aiStatus.textContent = "AlienAI Mini-GPT (2L RoPE SwiGLU, INT8 q8_row, 153 KiB) — Unloaded";
    aiLoadBtn.classList.remove("pg-hidden");
    aiUnloadBtn.classList.add("pg-hidden");
    aiSendBtn.disabled = true;
    aiStopBtn.classList.add("pg-hidden");
  }

  aiLoadBtn.addEventListener("click", async () => {
    aiLoadBtn.disabled = true;
    try {
      aiStatus.textContent = "Downloading & SHA-256 verifying Mini-GPT INT8 pack (153 KiB)...";
      const pk = await packs.loadPack("alienpic_agent_llm_q8", { optional: true });
      const w = new Worker(createTrustedWorkerUrl("./playground_llm_worker.mjs", import.meta.url), { type: "module" });
      llmRpc = makeWorkerRpc(w);
      const initR = await llmRpc.call({
        type: "INIT",
        wasmUrl: meta("ap-llm-wasm") || "./alienpic_llm.wasm",
        packBytes: pk.bytes,
        packB64: bytesToBase64(pk.bytes),
      });
      if (!initR.ok) throw new Error(initR.error || "LLM init failed");
      llmLoaded = true;
      aiStatus.textContent = `AlienAI Mini-GPT Ready (2L d=64, vocab=${initR.data?.vocab_size}, q8_row, CRC32C verified)`;
      aiLoadBtn.classList.add("pg-hidden");
      aiUnloadBtn.classList.remove("pg-hidden");
      aiSendBtn.disabled = false;
      osUi?.refresh();
      appendAiMsg("AlienAI Mini-GPT loaded inside dedicated unloadable Web Worker (dom:alienai, strictly read-only).");
    } catch (e) {
      aiStatus.textContent = `Failed to load AlienAI: ${e?.message || e}`;
      unloadLlm();
    } finally {
      aiLoadBtn.disabled = false;
    }
  });

  aiUnloadBtn.addEventListener("click", () => {
    unloadLlm();
    appendAiMsg("Mini-GPT Worker terminated and Wasm heap freed.");
  });

  aiStopBtn.addEventListener("click", () => {
    // Advance llmGenSeq, clear pending Confirm cards, and restore single-flight UI controls cleanly!
    llmGenSeq++;
    llmGenerating = false;
    clearPendingConfirmCards();
    aiStopBtn.classList.add("pg-hidden");
    aiSendBtn.disabled = !llmLoaded;
    appendAiMsg("Generation cancelled (no tool actions executed).");
  });

  async function executeAgentReadOnly(validated) {
    const a = validated.action;
    const args = validated.normalizedArgs;
    if (a === "filter_world") {
      const worlds = ["All", "Europa", "Mars", "Kepler", "Pandora", "Titan", "Gliese"];
      const idx = Math.max(0, worlds.indexOf(args.world));
      host?.syncWorldFilterToVm?.(idx);
      const q = args.world === "All" ? `sort=${args.sort}` : `world=${encodeURIComponent(args.world)}&sort=${args.sort}`;
      await host?.pushFeedToVm?.(q);
      appendAiMsg(`Executed read-only tool: ${validated.summary}`);
    } else if (a === "query_warehouse_preset") {
      const aql = WAREHOUSE_PRESETS[args.preset] || WAREHOUSE_PRESETS.funnel;
      switchTab("wh");
      editor.setValue(aql, "aln");
      await applyActiveTab(aql);
      appendAiMsg(`Executed read-only tool: ${validated.summary}`);
    } else if (a === "query_db_preset") {
      const aql = DB_PRESETS[args.preset] || DB_PRESETS.summary;
      switchTab("aql");
      editor.setValue(aql, "aln");
      await applyActiveTab(aql);
      appendAiMsg(`Executed read-only tool: ${validated.summary}`);
    } else if (a === "inspect_ml") {
      switchTab("ml");
      switchInsp("ml");
      appendAiMsg(`Executed read-only tool: ${validated.summary}`);
    } else if (a === "set_ml_rank") {
      mlRankMode = args.mode;
      updateMlPill();
      await host?.pushFeedToVm?.();
      appendAiMsg(`Executed read-only tool: ${validated.summary}`);
    }
  }

  function renderConfirmCard(validated, genId) {
    const tok = engine.createPendingConfirmToken({
      action: validated.action,
      normalizedArgs: validated.normalizedArgs,
      llmGenId: genId,
      aiGen: osHost.getDomainGen("alienai"),
      uiGen: osHost.getDomainGen("alienpic-ui"),
    });
    const card = mkEl(doc, "div", "pg-ai-confirm");
    const info = mkEl(doc, "span", "", `Confirm mutating tool: ${validated.summary} (${JSON.stringify(validated.normalizedArgs)})`);
    const btns = mkEl(doc, "div", "pg-ai-confirm-btns");
    const okBtn = mkEl(doc, "button", "pg-btn pg-btn-sm pg-btn-primary", "Confirm");
    okBtn.type = "button";
    const cancelBtn = mkEl(doc, "button", "pg-btn pg-btn-sm", "Cancel");
    cancelBtn.type = "button";
    btns.append(okBtn, cancelBtn);
    card.append(info, btns);

    okBtn.addEventListener("click", async () => {
      okBtn.disabled = true;
      cancelBtn.disabled = true;
      try {
        // Enforce live generation & loaded-worker check BEFORE consuming token!
        if (!llmLoaded || genId !== llmGenSeq) {
          appendAiMsg("Confirmation rejected: AlienAI session changed or was unloaded.");
          return;
        }
        if (validated.action === "like_post") {
          // Atomically verify & consume Confirm token + kernel one-shot o_db W cap + commit DB like inside engine's withDbLock!
          const res = await engine.executeConfirmedLike(tok.nonce, {
            postId: validated.normalizedArgs.post_id,
            llmGenId: llmGenSeq,
            liveAiGen: osHost.getDomainGen("alienai"),
            liveLlmGenId: llmGenSeq,
          });
          if (!res.ok) {
            appendAiMsg(`Confirmation rejected: ${res.error}`);
          } else {
            await host?.pushFeedToVm?.();
            appendAiMsg(`Confirmed & committed like_post #${validated.normalizedArgs.post_id} via AlienOS one-shot cap (HTTP ${res.response.status}, tx=#${res.response.txId})`);
          }
        } else if (validated.action === "draft_caption") {
          if (!uploadComposer) {
            appendAiMsg("Confirmation rejected: upload composer is not mounted.");
            return;
          }
          // UI-only draft_caption consumes one-shot o_ui W cap on /dev/ui/composer — NEVER mints o_db W!
          const check = engine.executeConfirmedDraft(tok.nonce, {
            world: validated.normalizedArgs.world,
            caption: validated.normalizedArgs.caption,
            llmGenId: llmGenSeq,
            liveAiGen: osHost.getDomainGen("alienai"),
            liveUiGen: osHost.getDomainGen("alienpic-ui"),
          });
          if (!check.ok) {
            appendAiMsg(`Confirmation rejected: ${check.error}`);
          } else {
            uploadComposer?.prefill?.(validated.normalizedArgs.world, validated.normalizedArgs.caption);
            appendAiMsg(`Confirmed draft_caption via one-shot o_ui cap for ${validated.normalizedArgs.world}: "${validated.normalizedArgs.caption}"`);
          }
        }
      } catch (err) {
        appendAiMsg(`Confirmation failed: ${String(err?.message || err)}`);
      } finally {
        card.remove();
      }
    });

    cancelBtn.addEventListener("click", () => {
      engine.cancelConfirmToken(tok.nonce);
      card.remove();
      appendAiMsg(`Cancelled mutating tool: ${validated.action}`);
    });
    aiLog.prepend(card);
  }

  async function askAlienAi() {
    const q = aiInput.value.trim();
    if (!q || !llmLoaded || !llmRpc || llmGenerating) return;
    aiInput.value = "";
    clearPendingConfirmCards();
    const genId = ++llmGenSeq;
    llmGenerating = true;
    aiSendBtn.disabled = true;
    aiStopBtn.classList.remove("pg-hidden");
    try {
      const r = await llmRpc.call({ type: "GENERATE", llmGenId: genId, prompt: q, maxNewTokens: 32, temperature: 0.0 });
      // Strictly ignore replies from cancelled generations or non-complete statuses!
      if (genId !== llmGenSeq) return;
      appendAiMsg(`Q: "${q}" -> [${r.status}, ${r.ms.toFixed(0)} ms, ${r.tok_per_sec.toFixed(0)} tok/s] ${r.text}`);
      const validated = validateAgentToolCall(r.parsedTool, { status: r.status, framedReadOnly: framed });
      if (!validated.ok) {
        appendAiMsg(`Guard: ${validated.error}`);
      } else if (validated.kind === "unknown") {
        appendAiMsg(validated.summary);
      } else if (validated.kind === "readonly") {
        await executeAgentReadOnly(validated);
      } else if (validated.kind === "mutating") {
        renderConfirmCard(validated, genId);
      }
    } catch (e) {
      if (genId === llmGenSeq) appendAiMsg(`AlienAI error: ${e?.message || e}`);
    } finally {
      if (genId === llmGenSeq) {
        llmGenerating = false;
        aiSendBtn.disabled = !llmLoaded;
        aiStopBtn.classList.add("pg-hidden");
      }
    }
  }

  aiSendBtn.addEventListener("click", askAlienAi);
  aiInput.addEventListener("keydown", (ev) => { if (ev.key === "Enter") { ev.preventDefault(); askAlienAi(); } });
  doc.getElementById("pg-ai-toggle-btn").addEventListener("click", () => switchInsp("ai"));

  // Topbar actions
  doc.getElementById("pg-run-btn").addEventListener("click", () => applyActiveTab(editor.getValue()));
  doc.getElementById("pg-revert-tab-btn").addEventListener("click", () => {
    files[activeTab] = presets.default[activeTab];
    editor.setValue(files[activeTab], "aln");
    applyActiveTab(files[activeTab]);
  });
  doc.getElementById("pg-reset-db-btn").addEventListener("click", async () => {
    if (framed) { setStatus("err", "Reset disabled in framed read-only preview."); return; }
    const stats = await engine.resetDb();
    renderDbCards(stats);
    if (whReady) {
      whSummary = await whClient.resetDeltas();
      renderWhSummary(whSummary);
    }
    await packs.clearCache();
    await host?.pushFeedToVm?.();
    await refreshSsr(24);
    setStatus("ok", "Reset complete (AlienDB seeded, Warehouse epoch bumped, pack cache cleared)");
  });
  function setPlatform(os) {
    const mode = os === "android" ? "android" : "ios";
    const shell = doc.getElementById("pg-phone-shell");
    const appEl = doc.getElementById("app");
    if (shell) shell.dataset.amPlatform = mode;
    if (appEl) appEl.dataset.amPlatform = mode;
    for (const b of doc.querySelectorAll(".pg-os-btn")) {
      const on = b.dataset.os === mode;
      b.classList.toggle("pg-os-active", on);
      b.setAttribute("aria-pressed", on ? "true" : "false");
    }
    host?.viewport();
  }
  for (const b of doc.querySelectorAll(".pg-os-btn")) {
    b.addEventListener("click", () => setPlatform(b.dataset.os));
  }
  doc.getElementById("pg-viewport-btn").addEventListener("click", (ev) => {
    const shell = doc.getElementById("pg-phone-shell");
    const full = shell.classList.toggle("pg-shell-full");
    ev.target.textContent = full ? "Phone Frame" : "Full Width";
    host?.viewport();
  });
  doc.getElementById("pg-ssr-refresh-btn").addEventListener("click", () => refreshSsr(lastSsrPostId));
  doc.getElementById("pg-test-route-btn").addEventListener("click", async () => {
    const raw = doc.getElementById("pg-test-path").value.trim() || "/api/stats";
    const qpos = raw.indexOf("?");
    const path = qpos >= 0 ? raw.slice(0, qpos) : raw;
    const query = qpos >= 0 ? raw.slice(qpos + 1) : "";
    const r = await engine.request({ method: "GET", path, query });
    switchInsp("net");
    let pretty = r.body;
    try { pretty = JSON.stringify(JSON.parse(r.body), null, 2); } catch { /* html */ }
    netDetail.textContent = `GET ${raw}  [${r.status}]  route=${r.route}  (${r.ms.toFixed(1)} ms)\n\n${pretty}`;
  });
  doc.getElementById("pg-preset").addEventListener("change", async (ev) => {
    const p = presets[ev.target.value];
    if (!p) return;
    files.ui = p.ui;
    files.backend = p.backend;
    files.aql = p.aql;
    files.wh = p.wh;
    files.ml = p.ml;
    engine.setBackendSrc(files.backend);
    if (p.mlMode) {
      mlRankMode = p.mlMode;
      updateMlPill();
    }
    if (files.ui !== lastAppliedUiSrc) {
      const nextUi = files.ui;
      applyChain = applyChain.then(() => applyUiSource(nextUi));
      await applyChain;
    }
    switchTab(p.tab);
    await applyActiveTab(files[p.tab]);
    if (p.tab === "ui" || p.mlMode) {
      await host?.pushFeedToVm?.();
    } else if (p.testPath) {
      doc.getElementById("pg-test-path").value = p.testPath;
      doc.getElementById("pg-test-route-btn").click();
    }
  });

  // --- AlienOS Multi-Domain Crash & Supervisor Respawn Orchestration ---
  async function handleCrashDomain(dom) {
    if (dom === "aliendb") {
      const r = await osHost.crashDomain("aliendb", async ({ phase }) => {
        if (phase === "crash") {
          engine.invalidateConfirmTokens();
        } else if (phase === "recover") {
          await engine.crashAndRespawnBackend({
            onReloadBackendSrc: () => {
              const vr = osHost.vfsRead("workbench", "/apps/alienpic/backend.aln");
              return vr.ok ? vr.content : files.backend;
            },
          });
        }
      });
      if (r.ok) {
        await host?.pushFeedToVm?.();
        await refreshSsr(lastSsrPostId);
      }
      return r;
    }
    if (dom === "aliendw") {
      const r = await osHost.crashDomain("aliendw", async ({ phase }) => {
        if (phase === "crash" && whReady) {
          await whClient.forceCrashAndRespawn();
        }
      });
      if (r.ok && whReady) {
        whSummary = await whClient.summaryFast();
        renderWhSummary(whSummary);
      }
      return r;
    }
    if (dom === "alienml") {
      return osHost.crashDomain("alienml", async ({ phase, newGen }) => {
        if (phase === "crash") {
          mlReady = false;
          if (mlRpc) { mlRpc.terminate(); mlRpc = null; }
        } else if (phase === "recover") {
          const mlW = new Worker(createTrustedWorkerUrl("./playground_ml_worker.mjs", import.meta.url), { type: "module" });
          mlRpc = makeWorkerRpc(mlW);
          if (mlLastPackB64) {
            const initR = await mlRpc.call({
              type: "INIT",
              wasmUrl: meta("ap-ml-wasm") || "./alienpic_ml.wasm",
              packB64: mlLastPackB64,
              workerGen: newGen,
            });
            if (initR.ok) mlReady = true;
          }
        }
      });
    }
    if (dom === "alienai") {
      return osHost.crashDomain("alienai", async ({ phase }) => {
        if (phase === "crash") {
          unloadLlm();
        }
      });
    }
    if (dom === "alienpic-ui") {
      return osHost.crashDomain("alienpic-ui", async ({ phase }) => {
        if (phase === "crash") {
          if (host) { host.destroy(); host = null; }
          mount.replaceChildren();
        } else if (phase === "recover") {
          await mountVm(currentAmbc);
        }
      });
    }
    return osHost.crashDomain(dom);
  }

  // Mount the zero-innerHTML AlienOS Top Bar, Domain Health Strip, Terminal & 5-tab Kernel Inspector!
  osUi = createAlienOsUi({
    doc,
    osHost,
    framedReadOnly: framed,
    onWorkspaceMode: () => host?.viewport(),
    onOpenVfsFile: (vfsPath) => {
      const r = osHost.vfsRead("workbench", vfsPath);
      if (!r.ok) { setStatus("err", `VFS read failed: ${r.error}`); return; }
      if (vfsPath === "/apps/alienpic/ui.aln") { files.ui = r.content; switchTab("ui"); }
      else if (vfsPath === "/apps/alienpic/backend.aln") { files.backend = r.content; switchTab("backend"); }
      else if (vfsPath === "/apps/alienpic/model.aln") { files.ml = r.content; switchTab("ml"); }
      else if (vfsPath === "/apps/alienpic/aql/console.aql") { files.aql = r.content; switchTab("aql"); }
      else if (vfsPath === "/apps/alienpic/aql/warehouse.aql") { files.wh = r.content; switchTab("wh"); }
      setStatus("ok", `Opened ${vfsPath} from AlienOS canonical VFS`);
    },
    onCrashDomain: (dom) => handleCrashDomain(dom),
    onRevokeObj: (oid) => osHost.revokeObj(oid),
    onRevokeSlot: (cid) => osHost.revokeSlot(cid),
    onRestoreDefaults: () => osHost.restoreDefaults(),
    onRebootOs: () => osHost.rebootOs(),
    onShellCommand: (cmd) => osHost.execShellCommand(cmd),
  });
  osUi.appendTerminalLine("", "AlienOS microkernel booted in WebAssembly (10 isolated domains, capability-gated). Type 'help' or click a proof scenario.");
  osUi.refresh();

  // Zero-server shareable workspace permalinks (#pg1= / #pg1z=) + global Ctrl/Cmd+Enter run shortcut.
  const shareBtn = doc.getElementById("pg-share-btn");
  async function createSharePermalink() {
    files[activeTab] = editor.getValue();
    const wsMode = doc.getElementById("pg-root")?.dataset?.osMode || "playground";
    const snap = { tab: activeTab, ws: wsMode };
    snap[activeTab] = files[activeTab];
    const hash = await encodeShareHash(snap);
    const baseHref = win.location ? `${win.location.origin}${win.location.pathname}${win.location.search}` : "";
    const fullUrl = `${baseHref}${hash}`;
    if (!framed && win.history && typeof win.history.replaceState === "function") {
      try { win.history.replaceState(null, "", hash); } catch { /* ignore */ }
    }
    let copied = false;
    try {
      if (win.navigator?.clipboard?.writeText) {
        await win.navigator.clipboard.writeText(fullUrl);
        copied = true;
      }
    } catch { /* clipboard may be unavailable in non-secure or headless contexts */ }
    setStatus("ok", copied
      ? `Copied zero-server share link (${hash.length} chars) to clipboard`
      : framed
        ? `Share link generated (${hash.length} chars) in framed read-only mode`
        : `Share link ready (${hash.length} chars) in URL fragment`);
    return fullUrl;
  }
  if (shareBtn) {
    shareBtn.addEventListener("click", () => {
      createSharePermalink().catch((e) => setStatus("err", `Share link failed: ${e?.message || e}`));
    });
  }
  doc.addEventListener("keydown", (ev) => {
    if ((ev.ctrlKey || ev.metaKey) && ev.key === "Enter") {
      const target = ev.target;
      if (target && (target.id === "pg-ai-input" || target.id === "pg-os-term-input" || target.id === "pg-textarea")) return;
      ev.preventDefault();
      applyActiveTab(editor.getValue());
    }
  });

  // Hydrate validated #pg1= / #pg1z= shared workspace link (strictly read-only on load: never auto-executes or mutates storage).
  if (win.location?.hash && (win.location.hash.startsWith("#pg1=") || win.location.hash.startsWith("#pg1z="))) {
    try {
      const shared = await decodeShareHash(win.location.hash);
      if (shared) {
        for (const k of ["ui", "backend", "aql", "wh", "ml"]) {
          if (typeof shared[k] === "string") files[k] = shared[k];
        }
        // Sync active editor buffer BEFORE switchTab() so switchTab() does not overwrite files[activeTab] with stale default text!
        editor.setValue(files[activeTab], "aln");
        if (shared.ws) {
          const rootEl = doc.getElementById("pg-root");
          if (rootEl) rootEl.dataset.osMode = shared.ws;
          for (const b of doc.querySelectorAll(".pg-ws-mode-btn")) {
            const on = b.dataset.wsMode === shared.ws;
            b.classList.toggle("pg-ws-active", on);
            b.setAttribute("aria-pressed", on ? "true" : "false");
          }
          host?.viewport();
        }
        if (shared.tab) {
          switchTab(shared.tab);
          if (shared.tab === "aql") switchInsp("db");
          else if (shared.tab === "wh") switchInsp("wh");
          else if (shared.tab === "ml") switchInsp("ml");
        }
        setStatus("ok", "Loaded shared workspace link (review code and click Run)");
      }
    } catch (e) {
      setStatus("err", `Ignored invalid shared link: ${e?.message || e}`);
    }
  }

  win.__alienPicPlayground = {
    engine,
    whClient,
    packs,
    osHost,
    osUi,
    crashDomain: handleCrashDomain,
    getHost: () => host,
    applyActiveTab,
    switchTab,
    switchInsp,
    setTheme,
    setPlatform,
    createSharePermalink,
    encodeShareHash,
    decodeShareHash,
  };
}

if (typeof document !== "undefined" && meta("ap-vm-wasm")) {
  bootPlayground().catch((e) => console.error("playground boot failed", e));
}
