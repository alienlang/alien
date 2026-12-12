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
  let closed = false;
  const inflight = new Map();
  worker.onmessage = (ev) => {
    const m = ev.data || {};
    const p = inflight.get(m.id);
    if (!p) return;
    inflight.delete(m.id);
    p.resolve(m);
  };
  worker.onerror = (err) => {
    closed = true;
    for (const [, p] of inflight) p.reject(new Error(err?.message || "Worker error"));
    inflight.clear();
  };
  return {
    call(payload, transfer = []) {
      if (closed) return Promise.reject(new Error("Worker terminated"));
      const id = nextId++;
      return new Promise((resolve, reject) => {
        inflight.set(id, { resolve, reject });
        try {
          if (transfer && transfer.length > 0) worker.postMessage({ ...payload, id }, transfer);
          else worker.postMessage({ ...payload, id });
        } catch (err) {
          inflight.delete(id);
          reject(err);
        }
      });
    },
    terminate() {
      closed = true;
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
  let mlPendingRpc = null;
  let mlEverInitialized = false;
  let mlReady = false;
  let mlLastPackB64 = "";
  let activeCheckpointRev = 0;
  let mlCheckpointLock = Promise.resolve();
  function withMlCheckpointLock(fn) {
    const run = mlCheckpointLock.then(fn, fn);
    mlCheckpointLock = run.catch(() => {});
    return run;
  }
  let mlRankMode = "off";
  let mlLastEval = null;
  let mlTrainHistory = [];
  let cachedMlSplit = null;
  let cachedMlSplitCatalogRev = -1;
  let cachedMlSplitMaxTrain = 0;
  let cachedMlSplitMaxVal = 0;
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
    onBootChange: ({ bootId: nextBootId, faulted = false } = {}) => {
      try { clearPendingConfirmCards(); } catch { /* ignore */ }
      // Terminate both any active AND any in-flight pending old-boot ML worker immediately on boot change or terminal fault!
      // Only spawn a replacement ML worker after a verified live boot (!faulted).
      try {
        mlReady = false;
        if (mlRpc) { mlRpc.terminate(); mlRpc = null; }
        if (mlPendingRpc) { mlPendingRpc.terminate(); mlPendingRpc = null; }
        mlLastEval = null;
        mlTrainHistory = [];
        mlMetricsEl.textContent = faulted
          ? "AlienOS kernel faulted (halted fail-closed)."
          : "AlienOS rebooted; reloading ML checkpoint...";
        mlChart.replaceChildren();
        mlLog.textContent = "";
        if (mlRankMode !== "off") host?.pushFeedToVm?.().catch(() => {});
        if (!faulted && mlEverInitialized && mlLastPackB64) {
          const bId = Number(nextBootId || osHost.getBootId());
          const wGen = osHost.getDomainGen("alienml");
          const freshW = new Worker(createTrustedWorkerUrl("./playground_ml_worker.mjs", import.meta.url), { type: "module" });
          const freshRpc = makeWorkerRpc(freshW);
          mlPendingRpc = freshRpc;
          freshRpc.call({
            type: "INIT",
            wasmUrl: meta("ap-ml-wasm") || "./alienpic_ml.wasm",
            packB64: mlLastPackB64,
            bootId: bId,
            workerGen: wGen,
          }).then(async (initR) => {
            if (mlPendingRpc === freshRpc) mlPendingRpc = null;
            if (initR?.ok && osHost.getBootId() === bId && osHost.getDomainGen("alienml") === wGen) {
              if (mlRpc && mlRpc !== freshRpc) mlRpc.terminate();
              mlRpc = freshRpc;
              mlReady = true;
              const reloadCkptRev = ++activeCheckpointRev;
              const evalGate = osHost.checkMlRead("reboot_eval");
              const liveCatRev = whClient.getState().catalogRev;
              if (!evalGate.ok) {
                mlMetricsEl.textContent = `Alien-ML reloaded (eval hidden: ${evalGate.error})`;
              } else if (cachedMlSplit?.val?.length && cachedMlSplitCatalogRev === liveCatRev) {
                const ev = await freshRpc.call({
                  type: "EVAL_SPLIT",
                  packB64: mlLastPackB64,
                  expectBootId: bId,
                  expectWorkerGen: wGen,
                  rows: cachedMlSplit.val,
                }).catch(() => null);
                if (ev?.ok && ev.data && activeCheckpointRev === reloadCkptRev && mlRpc === freshRpc && osHost.getBootId() === bId && osHost.getDomainGen("alienml") === wGen && whClient.getState().catalogRev === liveCatRev) {
                  const dispGate = osHost.checkMlRead("reboot_eval_display");
                  if (!dispGate.ok) {
                    mlMetricsEl.textContent = `Alien-ML reloaded (eval hidden: ${dispGate.error})`;
                  } else if (activeCheckpointRev === reloadCkptRev && mlRpc === freshRpc && osHost.getBootId() === bId) {
                    mlLastEval = ev.data;
                    mlTrainHistory = [{
                      step: 0,
                      loss: Number.isFinite(ev.data.eng_logloss) ? ev.data.eng_logloss : 0.55,
                      auc: Number.isFinite(ev.data.eng_auc) ? ev.data.eng_auc : 0.72,
                    }];
                    renderMlEval(ev.data);
                  }
                } else if (mlRpc === freshRpc && activeCheckpointRev === reloadCkptRev) {
                  mlMetricsEl.textContent = "Alien-ML checkpoint reloaded (validation unavailable)";
                }
              } else {
                mlMetricsEl.textContent = "Alien-ML checkpoint reloaded (click Eval to score validation split)";
              }
              if (mlRankMode !== "off" && mlRpc === freshRpc) host?.pushFeedToVm?.().catch(() => {});
            } else {
              freshRpc.terminate();
            }
          }).catch(() => {
            if (mlPendingRpc === freshRpc) mlPendingRpc = null;
            freshRpc.terminate();
          });
        }
      } catch { /* ignore */ }
    },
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
    osCheckOp: (op, meta = {}) => {
      const dom = meta && Object.prototype.hasOwnProperty.call(meta, "callerDomain") ? meta.callerDomain : "workbench";
      return WH_WRITE_OPS.has(op) ? osHost.checkDwWrite(op, dom) : osHost.checkDwRead(op, dom);
    },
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
      getBootId: () => osHost.getBootId(),
      checkDbRead: (label, dom = "workbench") => osHost.checkDbRead(label, dom),
      checkDbWrite: (label, dom = "workbench") => osHost.checkDbWrite(label, dom),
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

  async function rankFeedCandidates(posts, feedData, callerDomain = "alienpic-ui", modeOverride = null) {
    const effMode = modeOverride !== null ? modeOverride : mlRankMode;
    if (effMode === "off" || !mlReady || !mlRpc || !mlLastPackB64 || posts.length === 0) return null;
    const mlGate = osHost.checkMlRead("score_online", callerDomain);
    if (!mlGate.ok) return { denied: true, error: mlGate.error || "ERR_CAP_DENIED" };
    const cands = await engine.getFeedCandidates({ callerDomain });
    if (!cands.ok || !cands.posts?.length) return null;
    // Re-authorize the same caller immediately before dispatching the ML RPC (closes await TOCTOU)!
    const mlGatePost = osHost.checkMlRead("score_online_exec", callerDomain);
    if (!mlGatePost.ok) return { denied: true, error: mlGatePost.error || "ERR_CAP_DENIED" };
    if (!mlReady || !mlRpc || !mlLastPackB64) return null;
    const byId = new Map(posts.map((p) => [p.id, p]));
    const scoringPosts = cands.posts.filter((c) => byId.has(c.id));
    if (scoringPosts.length === 0) return null;
    const scoreRpc = mlRpc;
    const scoreCkptRev = activeCheckpointRev;
    const res = await scoreRpc.call({
      type: "SCORE_ONLINE",
      packB64: mlLastPackB64,
      mode: effMode,
      explorerWorld: "Europa",
      nowUnix: cands.now_unix || Math.floor(Date.now() / 1000),
      posts: scoringPosts,
    });
    // Synchronously re-check caller ML read authority & checkpoint/worker identity AFTER awaiting SCORE_ONLINE!
    const mlGateDisp = osHost.checkMlRead("score_online_display", callerDomain);
    if (!mlGateDisp.ok) return { denied: true, error: mlGateDisp.error || "ERR_CAP_DENIED" };
    if (!mlReady || mlRpc !== scoreRpc || activeCheckpointRev !== scoreCkptRev) return null;
    if (!res.ok || !res.data?.scores) return null;
    const scoreMap = new Map();
    for (const s of res.data.scores) scoreMap.set(s.id, s.score_pm | 0);
    const ordered = [...posts].sort((a, b) => (scoreMap.get(b.id) ?? 0) - (scoreMap.get(a.id) ?? 0));
    return {
      posts: ordered,
      scoreMap,
      validateCommit: () => {
        const g = osHost.checkMlRead("score_online_commit", callerDomain);
        if (!g.ok) return { ok: false, denied: true, error: g.error || "ERR_CAP_DENIED" };
        if (!mlReady || mlRpc !== scoreRpc || activeCheckpointRev !== scoreCkptRev) {
          return { ok: false, denied: false, error: "stale scoring checkpoint" };
        }
        return { ok: true };
      },
    };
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
      onCheckDbRead: (dom) => osHost.checkDbRead("feed_commit", dom),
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
      const bootRpc = makeWorkerRpc(mlW);
      mlPendingRpc = bootRpc;
      mlLastPackB64 = bytesToBase64(recPack.bytes);
      mlEverInitialized = true;
      const bootBId = osHost.getBootId();
      const bootGen = osHost.getDomainGen("alienml");
      const initMl = await bootRpc.call({
        type: "INIT",
        wasmUrl: meta("ap-ml-wasm") || "./alienpic_ml.wasm",
        packB64: mlLastPackB64,
        bootId: bootBId,
        workerGen: bootGen,
      });
      if (mlPendingRpc === bootRpc) mlPendingRpc = null;
      if (initMl.ok && osHost.getBootId() === bootBId && osHost.getDomainGen("alienml") === bootGen) {
        if (mlRpc && mlRpc !== bootRpc) mlRpc.terminate();
        mlRpc = bootRpc;
        mlReady = true;
        const bootCkptRev = ++activeCheckpointRev;
        const bootCatRev = whClient.getState().catalogRev;
        const split = await whClient.extractMlSplit({ maxTrain: 220, maxVal: 130 });
        cachedMlSplit = split;
        cachedMlSplitCatalogRev = bootCatRev;
        cachedMlSplitMaxTrain = 220;
        cachedMlSplitMaxVal = 130;
        if (activeCheckpointRev === bootCkptRev && mlRpc === bootRpc && osHost.getBootId() === bootBId && osHost.getDomainGen("alienml") === bootGen && whClient.getState().catalogRev === bootCatRev) {
          const bootMlGate = osHost.checkMlRead("boot_eval");
          if (!bootMlGate.ok) {
            mlMetricsEl.textContent = `Alien-ML ready (eval hidden: ${bootMlGate.error})`;
          } else {
            const ev = await bootRpc.call({
              type: "EVAL_SPLIT",
              packB64: mlLastPackB64,
              expectBootId: bootBId,
              expectWorkerGen: bootGen,
              rows: split.val || [],
            });
            if (ev.ok && ev.data && activeCheckpointRev === bootCkptRev && mlRpc === bootRpc && osHost.getBootId() === bootBId && osHost.getDomainGen("alienml") === bootGen && whClient.getState().catalogRev === bootCatRev) {
              const dispGate = osHost.checkMlRead("boot_eval_display");
              if (!dispGate.ok) {
                mlMetricsEl.textContent = `Alien-ML ready (eval hidden: ${dispGate.error})`;
              } else if (activeCheckpointRev === bootCkptRev && mlRpc === bootRpc && osHost.getBootId() === bootBId) {
                mlLastEval = ev.data;
                mlTrainHistory = [{
                  step: 0,
                  loss: Number.isFinite(ev.data.eng_logloss) ? ev.data.eng_logloss : 0.55,
                  auc: Number.isFinite(ev.data.eng_auc) ? ev.data.eng_auc : 0.72,
                }];
                renderMlEval(ev.data);
              }
            }
          }
        }
        osUi?.refresh();
      } else {
        bootRpc.terminate();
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

  const tabRev = { ui: 0, backend: 0, aql: 0, wh: 0, ml: 0 };

  function applyActiveTab(source, explicitTab = null) {
    const tab = explicitTab || activeTab;
    const scheduledRev = tabRev[tab];
    const next = applyChain.then(async () => {
      if (tabRev[tab] !== scheduledRev) return;
      if (framed && (tab === "ui" || tab === "backend" || tab === "ml")) {
        setStatus("err", "Framed read-only preview: code edits and live reloads are disabled inside an iframe.");
        return;
      }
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
    readOnly: framed,
    getContext: () => activeTab,
    onInput: (v, editTab) => {
      const targetTab = editTab || activeTab;
      if (framed || targetTab !== activeTab) return;
      tabRev[targetTab]++;
      files[targetTab] = v;
    },
    onRun: (v) => applyActiveTab(v, activeTab),
    onChange: (v, scheduledTab) => {
      const targetTab = scheduledTab || activeTab;
      if (framed || targetTab !== activeTab) return;
      files[targetTab] = v;
      if (autoChk.checked && (targetTab === "ui" || targetTab === "backend" || targetTab === "ml")) {
        applyActiveTab(v, targetTab);
      }
    },
  });
  if (framed) {
    for (const id of [
      "pg-preset", "pg-revert-tab-btn", "pg-reset-db-btn",
      "pg-wh-dl50k-btn", "pg-wh-import-input", "pg-wh-reset-btn",
      "pg-ml-train-btn", "pg-ml-import-input", "pg-auto-reload",
    ]) {
      const el = doc.getElementById(id);
      if (el) el.disabled = true;
    }
  }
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

  function switchTab(tab, { saveCurrent = true } = {}) {
    editor.cancelPending();
    if (saveCurrent) {
      const curVal = editor.getValue();
      if (curVal !== files[activeTab]) {
        tabRev[activeTab]++;
        files[activeTab] = curVal;
      }
    }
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
    if (framed) { setStatus("err", "Optional pack downloads disabled in framed read-only preview."); return; }
    const preAuth = osHost.checkDwWrite("wh_dl_50k_preflight");
    if (!preAuth.ok) { setStatus("err", `AlienOS denied 50K Warehouse pack load: ${preAuth.error}`); return; }
    const btn = ev.currentTarget;
    btn.disabled = true;
    try {
      setStatus("busy", "Downloading & SHA-256 verifying 50K AlienDW packs (692 KiB)...");
      const liveCacheGate = () => {
        const g = osHost.checkDwWrite("wh_dl_50k_cache");
        if (!g.ok) throw new Error(g.error || "ERR_CAP_DENIED");
      };
      const [a10k, e40k] = await Promise.all([
        packs.loadPack("account_events_10k", { optional: true, preCacheCheck: liveCacheGate }),
        packs.loadPack("engagement_events_40k", { optional: true, preCacheCheck: liveCacheGate }),
      ]);
      whSummary = await whClient.loadPacks({ accountBytes: a10k.bytes, engagementBytes: e40k.bytes });
      renderWhSummary(whSummary);
      const dlCatRev = whClient.getState().catalogRev;
      cachedMlSplit = await whClient.extractMlSplit({ maxTrain: 480, maxVal: 160 });
      cachedMlSplitCatalogRev = dlCatRev;
      cachedMlSplitMaxTrain = 480;
      cachedMlSplitMaxVal = 160;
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
    if (framed) { setStatus("err", "Local ALNDW1 imports disabled in framed read-only preview."); return; }
    const preAuth = osHost.checkDwWrite("wh_import_preflight");
    if (!preAuth.ok) { setStatus("err", `AlienOS denied ALNDW1 import: ${preAuth.error}`); return; }
    try {
      setStatus("busy", `Validating local ALNDW1 pack ${f.name} (TrustUntrusted)...`);
      const rec = await packs.readLocalImportFile(f, "alndw");
      const { validation, summary } = await whClient.validateAndImportPack(rec.bytes);
      whSummary = summary;
      cachedMlSplit = null;
      cachedMlSplitCatalogRev = -1;
      cachedMlSplitMaxTrain = 0;
      cachedMlSplitMaxVal = 0;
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
    const trainBootId = osHost.getBootId();
    const trainWorkerGen = osHost.getDomainGen("alienml");
    const trainStartCkptRev = activeCheckpointRev;
    const trainRpc = mlRpc;
    const btn = ev.currentTarget;
    btn.disabled = true;
    switchInsp("ml");
    try {
      const modelSrc = activeTab === "ml" ? editor.getValue() : files.ml;
      const chk = await trainRpc.call({ type: "CHECK_CONFIG", modelSrc });
      if (!chk.ok) throw new Error(chk.error || "Invalid model.aln");
      const cfg = chk.data;
      const maxTr = Math.min(1200, Math.max(100, cfg.train_rows || 480));
      const maxVa = 160;
      const curCatRev = whClient.getState().catalogRev;
      let runSplit = cachedMlSplit;
      if (!runSplit || cachedMlSplitCatalogRev !== curCatRev || cachedMlSplitMaxTrain !== maxTr || cachedMlSplitMaxVal !== maxVa) {
        runSplit = await whClient.extractMlSplit({ maxTrain: maxTr, maxVal: maxVa });
        cachedMlSplit = runSplit;
        cachedMlSplitCatalogRev = curCatRev;
        cachedMlSplitMaxTrain = maxTr;
        cachedMlSplitMaxVal = maxVa;
      }
      const initGate = osHost.checkMlWrite("train_init");
      if (!initGate.ok) throw new Error(`AlienOS revoked ML write before init: ${initGate.error}`);
      if (mlRpc !== trainRpc || osHost.getBootId() !== trainBootId || osHost.getDomainGen("alienml") !== trainWorkerGen) {
        throw new Error("alienml domain or OS boot changed before training init");
      }
      const initR = await trainRpc.call({
        type: "INIT_PACK",
        staged: true,
        expectBootId: trainBootId,
        expectWorkerGen: trainWorkerGen,
        modelSrc,
        worldPriorsJson: JSON.stringify(runSplit.world_priors || {}),
        seed: 42,
      });
      if (!initR.ok) throw new Error(initR.error || "INIT_PACK failed");
      if (mlRpc !== trainRpc || osHost.getBootId() !== trainBootId || osHost.getDomainGen("alienml") !== trainWorkerGen) {
        throw new Error("Training aborted: OS boot or alienml generation changed during INIT_PACK");
      }
      let ownedModelGen = initR.modelGen;

      const epochs = Math.min(30, Math.max(1, cfg.epochs || 1));
      const bsz = Math.min(64, Math.max(16, cfg.batch_size || 48));
      const trRows = runSplit.train || [];
      const valRows = runSplit.val || [];
      if (trRows.length === 0) throw new Error("No training rows available from Warehouse");
      // Keep staged run progress strictly separate from committed mlTrainHistory / mlLastEval until atomic commit succeeds!
      const stagedHistory = [];
      const lines = [`Training ${cfg.arch} (lr=${cfg.lr}, opt=${cfg.optimizer}, ${epochs} epoch(s), ${trRows.length} rows, batch=${bsz})...`];
      mlLog.textContent = lines.join("\n");

      let stepIdx = 0;
      let finalEpochEval = null;
      for (let ep = 0; ep < epochs; ep++) {
        finalEpochEval = null;
        const epGate = osHost.checkMlWrite(`train_ep${ep + 1}`);
        if (!epGate.ok) throw new Error(`AlienOS revoked ML write at epoch ${ep + 1}: ${epGate.error}`);
        let epLossWeighted = 0;
        let epRowCount = 0;
        let epBatches = 0;
        let epMs = 0;
        for (let off = 0; off < trRows.length; off += bsz) {
          // Verify live kernel W slot on every batch via non-mutating fs_stat (instant revocation without audit bloat).
          const wSlot = osHost.findSlot("workbench", "o_ml", 2);
          const statChk = wSlot ? osHost.execAs("workbench", "fs_stat", [wSlot, "/dev/ml/weights"]) : { ok: false, error: "ERR_REVOKED" };
          if (!statChk.ok) throw new Error(`AlienOS revoked ML write during training: ${statChk.error || "ERR_REVOKED"}`);
          if (mlRpc !== trainRpc || osHost.getBootId() !== trainBootId || osHost.getDomainGen("alienml") !== trainWorkerGen) {
            throw new Error("Training aborted: alienml domain or OS boot changed mid-run");
          }
          const batch = trRows.slice(off, Math.min(trRows.length, off + bsz));
          const tr = await trainRpc.call({
            type: "TRAIN_STEP",
            staged: true,
            expectBootId: trainBootId,
            expectWorkerGen: trainWorkerGen,
            expectModelGen: ownedModelGen,
            batch,
            lr: cfg.lr,
            optimizer: cfg.optimizer,
          });
          if (!tr.ok) throw new Error(tr.error || "TRAIN_STEP failed");
          // Re-verify live worker, bootId & generation AFTER reply before accepting completion!
          if (mlRpc !== trainRpc || osHost.getBootId() !== trainBootId || osHost.getDomainGen("alienml") !== trainWorkerGen) {
            throw new Error("Training aborted: OS boot or alienml generation changed while TRAIN_STEP was in flight");
          }
          ownedModelGen = tr.modelGen;
          stepIdx++;
          epLossWeighted += tr.data.eng_loss * batch.length;
          epRowCount += batch.length;
          epBatches++;
          epMs += tr.ms || 0;
        }
        const evalGate = osHost.checkMlRead(`train_ep${ep + 1}_eval`);
        if (evalGate.ok && valRows.length > 0 && whClient.getState().catalogRev === curCatRev) {
          const evR = await trainRpc.call({
            type: "EVAL_SPLIT",
            staged: true,
            expectBootId: trainBootId,
            expectWorkerGen: trainWorkerGen,
            expectModelGen: ownedModelGen,
            rows: valRows,
          });
          // Any failed attempted evaluation (e.g. non-finite logits or superseded stage) aborts training instead of committing!
          if (!evR.ok || !evR.data) {
            throw new Error(evR.error || "Staged epoch validation failed");
          }
          if (evR.modelGen !== ownedModelGen || activeCheckpointRev !== trainStartCkptRev || mlRpc !== trainRpc || osHost.getBootId() !== trainBootId || osHost.getDomainGen("alienml") !== trainWorkerGen) {
            throw new Error("Training aborted: checkpoint, domain, or OS boot changed during validation");
          }
          const epDispGate = osHost.checkMlRead(`train_ep${ep + 1}_eval_display`);
          if (!epDispGate.ok) {
            lines.length = 0;
            mlMetricsEl.textContent = `Alien-ML metrics hidden (${epDispGate.error})`;
            mlChart.replaceChildren();
            lines.push(`epoch ${ep + 1}/${epochs} (${epBatches} batches, step=${stepIdx}): eval hidden (${epDispGate.error})`);
          } else if (whClient.getState().catalogRev === curCatRev) {
            finalEpochEval = evR.data;
            const avgLoss = epLossWeighted / Math.max(1, epRowCount);
            stagedHistory.push({ step: ep + 1, loss: avgLoss, auc: evR.data.eng_auc });
            lines.push(`epoch ${ep + 1}/${epochs} (${epBatches} batches, step=${stepIdx}): eng_loss=${avgLoss.toFixed(3)} · val_eng_auc=${evR.data.eng_auc.toFixed(3)} · val_vir_auc=${evR.data.vir_auc.toFixed(3)} (${epMs.toFixed(0)} ms)`);
          } else {
            lines.push(`epoch ${ep + 1}/${epochs} (${epBatches} batches, step=${stepIdx}): eval skipped (Warehouse catalog superseded)`);
          }
          mlLog.textContent = lines.slice(-10).join("\n");
        } else {
          if (!evalGate.ok) {
            lines.length = 0;
            mlMetricsEl.textContent = `Alien-ML metrics hidden (${evalGate.error})`;
            mlChart.replaceChildren();
          }
          const skipWhy = !evalGate.ok ? evalGate.error : (valRows.length === 0 ? "empty validation split" : "Warehouse catalog superseded");
          lines.push(`epoch ${ep + 1}/${epochs} (${epBatches} batches, step=${stepIdx}): eval skipped (${skipWhy})`);
          mlLog.textContent = lines.slice(-10).join("\n");
        }
      }
      // Serialize active checkpoint publication against concurrent imports via withMlCheckpointLock!
      // Authoritative active checkpoint lives strictly in host mlLastPackB64 (passed on every EVAL_SPLIT/SCORE_ONLINE/EXPORT),
      // so the final capability check + publication is ONE synchronous zero-await host step with zero worker-commit TOCTOU!
      await withMlCheckpointLock(async () => {
        // Phase 1: Validate staged pack inside worker WITHOUT mutating activePackB64!
        const prepR = await trainRpc.call({
          type: "PREPARE_STAGED",
          expectBootId: trainBootId,
          expectWorkerGen: trainWorkerGen,
          expectModelGen: ownedModelGen,
        });
        if (!prepR.ok || prepR.modelGen !== ownedModelGen || !prepR.pack_b64) {
          throw new Error(prepR.error || "Training aborted: staged checkpoint failed prepare validation");
        }
        // Phase 2: One synchronous, zero-await live write capability + checkpoint-rev + boot + gen check IMMEDIATELY before authoritative publication!
        const commitGate = osHost.checkMlWrite("train_commit");
        if (!commitGate.ok) throw new Error(`AlienOS revoked ML write before commit: ${commitGate.error}`);
        if (activeCheckpointRev !== trainStartCkptRev || mlRpc !== trainRpc || osHost.getBootId() !== trainBootId || osHost.getDomainGen("alienml") !== trainWorkerGen) {
          throw new Error("Training aborted: active checkpoint, OS boot, or alienml generation changed before commit");
        }
        const dispGate = osHost.checkMlRead("train_commit_eval_display");
        if (activeCheckpointRev !== trainStartCkptRev || mlRpc !== trainRpc || osHost.getBootId() !== trainBootId || osHost.getDomainGen("alienml") !== trainWorkerGen) {
          throw new Error("Training aborted: OS boot or alienml generation changed during commit check");
        }
        activeCheckpointRev++;
        mlLastPackB64 = prepR.pack_b64;
        const evalFresh = finalEpochEval && dispGate.ok && whClient.getState().catalogRev === curCatRev;
        if (evalFresh) {
          mlTrainHistory = stagedHistory;
          mlLastEval = finalEpochEval;
          renderMlEval(finalEpochEval);
        } else {
          mlLastEval = null;
          mlTrainHistory = [];
          mlMetricsEl.textContent = dispGate.ok
            ? `arch=${cfg.arch} · committed (validation unavailable)`
            : `arch=${cfg.arch} · committed (eval hidden: ${dispGate.error})`;
          mlChart.replaceChildren();
          if (!dispGate.ok) mlLog.textContent = `Trained ${cfg.arch} committed (metrics hidden: ${dispGate.error})`;
        }
        // Free worker staged buffer asynchronously; host mlLastPackB64 is already the authoritative active checkpoint!
        trainRpc.call({ type: "DISCARD_STAGED" }).catch(() => {});
        const evalSummary = evalFresh
          ? `val Eng AUC=${finalEpochEval.eng_auc.toFixed(3)} vs base ${finalEpochEval.base_eng_auc.toFixed(3)}`
          : (dispGate.ok ? "validation unavailable" : "metrics hidden (ML read revoked)");
        setStatus("ok", `Trained ${cfg.arch} in browser (${epochs} epoch(s), ${stepIdx} batches): ${evalSummary}`);
        if (mlRankMode !== "off") host?.pushFeedToVm?.().catch(() => {});
      });
    } catch (e) {
      if (mlRpc === trainRpc) trainRpc.call({ type: "DISCARD_STAGED" }).catch(() => {});
      const abortDispGate = osHost.checkMlRead("train_abort_display");
      if (abortDispGate.ok && mlLastEval) {
        renderMlEval(mlLastEval);
      } else if (!abortDispGate.ok) {
        mlMetricsEl.textContent = `Alien-ML metrics hidden (${abortDispGate.error})`;
        mlChart.replaceChildren();
      }
      mlLog.textContent = `Training aborted (live checkpoint untouched): ${e?.message || e}`;
      setStatus("err", `ML training error: ${e?.message || e}`);
    } finally {
      btn.disabled = false;
    }
  });

  doc.getElementById("pg-ml-eval-btn").addEventListener("click", async () => {
    if (!mlReady || !mlRpc || !whReady) return;
    const mlGate = osHost.checkMlRead("eval_split");
    if (!mlGate.ok) { setStatus("err", `AlienOS denied ML eval: ${mlGate.error}`); return; }
    const evalRpc = mlRpc;
    const evalBootId = osHost.getBootId();
    const evalGen = osHost.getDomainGen("alienml");
    const evalCkptRev = activeCheckpointRev;
    switchInsp("ml");
    try {
      const evalMaxTr = 220;
      const evalMaxVa = 130;
      const curCatRev = whClient.getState().catalogRev;
      let evalSplit = cachedMlSplit;
      if (!evalSplit || cachedMlSplitCatalogRev !== curCatRev || cachedMlSplitMaxTrain !== evalMaxTr || cachedMlSplitMaxVal !== evalMaxVa) {
        evalSplit = await whClient.extractMlSplit({ maxTrain: evalMaxTr, maxVal: evalMaxVa });
        cachedMlSplit = evalSplit;
        cachedMlSplitCatalogRev = curCatRev;
        cachedMlSplitMaxTrain = evalMaxTr;
        cachedMlSplitMaxVal = evalMaxVa;
      }
      const postGate = osHost.checkMlRead("eval_split_exec");
      if (!postGate.ok) { setStatus("err", `AlienOS denied ML eval: ${postGate.error}`); return; }
      if (!mlReady || activeCheckpointRev !== evalCkptRev || mlRpc !== evalRpc || osHost.getBootId() !== evalBootId || osHost.getDomainGen("alienml") !== evalGen || whClient.getState().catalogRev !== curCatRev) {
        setStatus("err", "ML eval cancelled: checkpoint, worker, OS boot, or Warehouse catalog changed.");
        return;
      }
      const ev = await evalRpc.call({
        type: "EVAL_SPLIT",
        packB64: mlLastPackB64,
        expectBootId: evalBootId,
        expectWorkerGen: evalGen,
        rows: evalSplit.val || [],
      });
      if (!mlReady || activeCheckpointRev !== evalCkptRev || mlRpc !== evalRpc || osHost.getBootId() !== evalBootId || osHost.getDomainGen("alienml") !== evalGen || whClient.getState().catalogRev !== curCatRev) {
        setStatus("err", "ML eval cancelled: checkpoint, worker, OS boot, or Warehouse catalog changed.");
        return;
      }
      if (ev.ok && ev.data) {
        const dispGate = osHost.checkMlRead("eval_split_display");
        if (!dispGate.ok) {
          setStatus("err", `AlienOS denied ML eval display: ${dispGate.error}`);
          return;
        }
        if (!mlReady || activeCheckpointRev !== evalCkptRev || mlRpc !== evalRpc || osHost.getBootId() !== evalBootId || osHost.getDomainGen("alienml") !== evalGen || whClient.getState().catalogRev !== curCatRev) {
          setStatus("err", "ML eval cancelled: checkpoint, worker, OS boot, or Warehouse catalog changed.");
          return;
        }
        mlLastEval = ev.data;
        renderMlEval(ev.data);
        mlLog.textContent = JSON.stringify(ev.data, null, 2);
        setStatus("ok", `Val Eval: Eng AUC=${ev.data.eng_auc.toFixed(3)}, Vir AUC=${ev.data.vir_auc.toFixed(3)}`, `${ev.ms.toFixed(1)} ms`);
      } else {
        setStatus("err", `ML eval failed: ${ev.error || "unknown error"}`);
      }
    } catch (e) {
      setStatus("err", `ML eval cancelled: ${e?.message || e}`);
    }
  });

  doc.getElementById("pg-ml-export-btn").addEventListener("click", async () => {
    if (!mlReady || !mlRpc || !mlLastPackB64) return;
    const mlGate = osHost.checkMlRead("export_alnm");
    if (!mlGate.ok) { setStatus("err", `AlienOS denied ML export: ${mlGate.error}`); return; }
    const bytes = base64ToBytes(mlLastPackB64);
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
    // Preflight auth & read local file OUTSIDE withMlCheckpointLock so a slow/stalled file read never blocks training or reboots!
    let rec;
    try {
      const mlGate = osHost.checkMlWrite("import_alnm");
      if (!mlGate.ok) throw new Error(mlGate.error || "ERR_CAP_DENIED");
      rec = await packs.readLocalImportFile(f, "alnm");
    } catch (e) {
      setStatus("err", `ALNM1 import rejected: ${e?.message || e}`);
      return;
    }
    await withMlCheckpointLock(async () => {
      try {
        if (!mlReady || !mlRpc) throw new Error("Alien-ML worker not ready");
        // Re-authorize live write capability & capture live worker/boot/gen under the lock before staging transfer!
        const stageGate = osHost.checkMlWrite("import_stage");
        if (!stageGate.ok) throw new Error(stageGate.error || "ERR_CAP_DENIED");
        const impRpc = mlRpc;
        const impBootId = osHost.getBootId();
        const impGen = osHost.getDomainGen("alienml");
        const packB64 = bytesToBase64(rec.bytes);
        const txBuf = rec.bytes.slice().buffer;
        const xfer = await osHost.transferLinearBuffer({
          src: "workbench",
          dst: "alienml",
          label: f.name,
          byteLen: txBuf.byteLength,
          onDetachPost: async (xid) => {
            const sr = await impRpc.call({ type: "STAGE_TRANSFER", xid, op: "VALIDATE_PACK", transferBuf: txBuf }, [txBuf]);
            if (!sr?.ok) throw new Error(sr?.error || "ML STAGE_TRANSFER failed");
          },
          onDiscard: (xid) => impRpc.call({ type: "IPC_DISCARD", xid }),
          onRelease: (xid) => impRpc.call({ type: "IPC_RELEASE", xid }),
        });
        const r = xfer.result;
        if (!r?.ok) throw new Error(r?.error || "Invalid ALNM1 pack");
        // Final synchronous zero-await write capability + worker + boot + gen check IMMEDIATELY before authoritative publication!
        const commitGate = osHost.checkMlWrite("import_commit");
        if (!commitGate.ok) throw new Error(commitGate.error || "ERR_CAP_DENIED");
        if (mlRpc !== impRpc || osHost.getBootId() !== impBootId || osHost.getDomainGen("alienml") !== impGen) {
          throw new Error("Import aborted: alienml worker or OS boot changed during transfer");
        }
        const impCkptRev = ++activeCheckpointRev;
        mlLastPackB64 = packB64;
        mlLastEval = null;
        mlTrainHistory = [];
        // Immediately clear prior checkpoint's rendered metrics, chart, and Eval log at commit point BEFORE awaiting EVAL_SPLIT!
        mlMetricsEl.textContent = "Imported ALNM1 checkpoint; evaluating...";
        mlChart.replaceChildren();
        mlLog.textContent = "";
        const liveCatRev = whClient.getState().catalogRev;
        const readGate = osHost.checkMlRead("import_eval");
        if (readGate.ok && cachedMlSplit?.val?.length && cachedMlSplitCatalogRev === liveCatRev && mlRpc === impRpc && osHost.getBootId() === impBootId && osHost.getDomainGen("alienml") === impGen) {
          const evR = await impRpc.call({
            type: "EVAL_SPLIT",
            packB64,
            expectBootId: impBootId,
            expectWorkerGen: impGen,
            rows: cachedMlSplit.val,
          }).catch(() => null);
          if (evR?.ok && evR.data && activeCheckpointRev === impCkptRev && mlRpc === impRpc && whClient.getState().catalogRev === liveCatRev) {
            const dispGate = osHost.checkMlRead("import_eval_display");
            if (!dispGate.ok) {
              mlMetricsEl.textContent = `Imported ALNM1 checkpoint (eval hidden: ${dispGate.error})`;
              mlChart.replaceChildren();
            } else if (activeCheckpointRev === impCkptRev && mlRpc === impRpc && osHost.getBootId() === impBootId) {
              mlLastEval = evR.data;
              renderMlEval(evR.data);
            }
          } else if (activeCheckpointRev === impCkptRev && mlRpc === impRpc && osHost.getBootId() === impBootId) {
            mlMetricsEl.textContent = "Imported ALNM1 checkpoint (validation unavailable)";
            mlChart.replaceChildren();
          }
        } else if (activeCheckpointRev === impCkptRev && mlRpc === impRpc && osHost.getBootId() === impBootId) {
          mlMetricsEl.textContent = readGate.ok
            ? "Imported ALNM1 checkpoint (click Eval to score validation split)"
            : `Imported ALNM1 checkpoint (eval hidden: ${readGate.error})`;
          mlChart.replaceChildren();
        }
        if (mlRankMode !== "off") host?.pushFeedToVm?.().catch(() => {});
        setStatus("ok", `Imported ALNM1 weights ${f.name} via AlienOS Linear IPC (${rec.bytes.length} B, CRC32C verified)`);
      } catch (e) {
        setStatus("err", `ALNM1 import rejected: ${e?.message || e}`);
      }
    });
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
      const dbGate = osHost.checkDbRead("agent_filter_world", "alienai");
      if (!dbGate.ok) { appendAiMsg(`AlienOS denied alienai filter_world: ${dbGate.error}`); return; }
      const worlds = ["All", "Europa", "Mars", "Kepler", "Pandora", "Titan", "Gliese"];
      const idx = Math.max(0, worlds.indexOf(args.world));
      const q = args.world === "All" ? `sort=${args.sort}` : `world=${encodeURIComponent(args.world)}&sort=${args.sort}`;
      const r = await host?.pushFeedToVm?.(q, {
        callerDomain: "alienai",
        beforeCommit: () => osHost.checkDbRead("agent_filter_world_commit", "alienai"),
        onCommit: () => host?.syncWorldFilterToVm?.(idx),
      });
      if (!r || r.status !== 200) {
        appendAiMsg(`AlienOS denied alienai feed read: ${r?.body || "unavailable"}`);
        return;
      }
      if (r.applied) {
        appendAiMsg(`Executed read-only tool: ${validated.summary}`);
      } else {
        appendAiMsg(`Superseded read-only tool (newer feed refresh won): ${validated.summary}`);
      }
    } else if (a === "query_warehouse_preset") {
      if (!whReady) { appendAiMsg("Warehouse Worker still booting..."); return; }
      const aql = WAREHOUSE_PRESETS[args.preset] || WAREHOUSE_PRESETS.funnel;
      switchInsp("wh");
      try {
        const res = await whClient.queryAql(aql, { callerDomain: "alienai" });
        // Re-check caller DW read authority synchronously immediately before rendering results!
        const dwDispGate = osHost.checkDwRead("agent_wh_display", "alienai");
        if (!dwDispGate.ok) {
          appendAiMsg(`AlienOS denied alienai Warehouse display: ${dwDispGate.error}`);
          return;
        }
        renderTableInto(whOut, res);
        if (!res.ok) { appendAiMsg(`Warehouse tool error: ${res.error}`); return; }
        appendAiMsg(`Executed read-only tool (dom:alienai): ${validated.summary} (${(res.rows || []).length} rows)`);
      } catch (e) {
        appendAiMsg(`AlienOS denied alienai Warehouse query: ${e?.message || e}`);
      }
    } else if (a === "query_db_preset") {
      const aql = DB_PRESETS[args.preset] || DB_PRESETS.summary;
      switchInsp("db");
      const r = await engine.request({
        method: "POST",
        path: "/api/aql",
        body: JSON.stringify({ aql }),
        callerDomain: "alienai",
      });
      const dbDispGate = osHost.checkDbRead("agent_db_display", "alienai");
      if (!dbDispGate.ok) {
        appendAiMsg(`AlienOS denied alienai DB display: ${dbDispGate.error}`);
        return;
      }
      let parsed;
      try { parsed = JSON.parse(r.body); } catch { parsed = { ok: false, error: r.body || `HTTP ${r.status}` }; }
      renderTableInto(sqlOut, parsed);
      if (!parsed.ok) {
        appendAiMsg(`AlienOS / AlienDB denied alienai query: ${parsed.error}`);
        return;
      }
      appendAiMsg(`Executed read-only tool (dom:alienai): ${validated.summary} (${parsed.affected} row(s))`);
    } else if (a === "inspect_ml") {
      const mlGate = osHost.checkMlRead("agent_inspect_ml", "alienai");
      if (!mlGate.ok) { appendAiMsg(`AlienOS denied alienai ML inspect: ${mlGate.error}`); return; }
      switchTab("ml");
      switchInsp("ml");
      appendAiMsg(`Executed read-only tool: ${validated.summary}`);
    } else if (a === "set_ml_rank") {
      const mlGate = osHost.checkMlRead("agent_set_ml_rank", "alienai");
      if (!mlGate.ok) { appendAiMsg(`AlienOS denied alienai ML rank: ${mlGate.error}`); return; }
      const dbGate = osHost.checkDbRead("agent_set_ml_rank_feed", "alienai");
      if (!dbGate.ok) { appendAiMsg(`AlienOS denied alienai feed read for ML rank: ${dbGate.error}`); return; }
      // Stage args.mode via rankMode override; reauthorize alienai ML read synchronously after the last await via beforeCommit
      // (covering "off" as well as "engagement"/"virality") and publish mlRankMode + pill ONLY inside the winning feed commit!
      const r = await host?.pushFeedToVm?.(undefined, {
        callerDomain: "alienai",
        rankMode: args.mode,
        beforeCommit: () => {
          const mg = osHost.checkMlRead("agent_set_ml_rank_commit", "alienai");
          if (!mg.ok) return mg;
          return osHost.checkDbRead("agent_set_ml_rank_db_commit", "alienai");
        },
        onCommit: () => {
          mlRankMode = args.mode;
          updateMlPill();
        },
      });
      if (!r || r.status !== 200) {
        appendAiMsg(`AlienOS denied alienai ML rank refresh: ${r?.body || "unavailable"}`);
        return;
      }
      if (r.applied) {
        appendAiMsg(`Executed read-only tool (dom:alienai): ${validated.summary}`);
      } else {
        appendAiMsg(`Superseded ML rank refresh (newer feed refresh won): ${validated.summary}`);
      }
    }
  }

  function renderConfirmCard(validated, genId) {
    const tok = engine.createPendingConfirmToken({
      action: validated.action,
      normalizedArgs: validated.normalizedArgs,
      llmGenId: genId,
      aiGen: osHost.getDomainGen("alienai"),
      uiGen: osHost.getDomainGen("alienpic-ui"),
      osBootId: osHost.getBootId(),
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
    if (framed) { setStatus("err", "Revert disabled in framed read-only preview."); return; }
    tabRev[activeTab]++;
    files[activeTab] = presets.default[activeTab];
    editor.setValue(files[activeTab], "aln");
    applyActiveTab(files[activeTab], activeTab);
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
    if (framed) { setStatus("err", "Presets are disabled in framed read-only preview."); return; }
    const p = presets[ev.target.value];
    if (!p) return;
    editor.cancelPending();
    for (const k of ["ui", "backend", "aql", "wh", "ml"]) tabRev[k]++;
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
    switchTab(p.tab, { saveCurrent: false });
    await applyActiveTab(files[p.tab], p.tab);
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
      let stagedRpc = null;
      let stagedBootId = 0;
      const r = await osHost.crashDomain("alienml", async ({ phase, newGen }) => {
        if (phase === "crash") {
          mlReady = false;
          mlLastEval = null;
          mlTrainHistory = [];
          mlMetricsEl.textContent = "Alien-ML domain crashed; respawning replacement checkpoint...";
          mlChart.replaceChildren();
          mlLog.textContent = "";
          if (mlRpc) { mlRpc.terminate(); mlRpc = null; }
          if (mlPendingRpc) { mlPendingRpc.terminate(); mlPendingRpc = null; }
          // Clear ML-ranked feed asynchronously on crash so failed/slow feed refresh never blocks supervisor recovery!
          if (mlRankMode !== "off") host?.pushFeedToVm?.().catch(() => {});
        } else if (phase === "recover") {
          if (!mlLastPackB64) return;
          stagedBootId = osHost.getBootId();
          const mlW = new Worker(createTrustedWorkerUrl("./playground_ml_worker.mjs", import.meta.url), { type: "module" });
          const recRpc = makeWorkerRpc(mlW);
          stagedRpc = recRpc;
          // Register in mlPendingRpc BEFORE awaiting INIT so onBootChange immediately terminates & cancels a stalled respawn!
          mlPendingRpc = recRpc;
          try {
            const initR = await recRpc.call({
              type: "INIT",
              wasmUrl: meta("ap-ml-wasm") || "./alienpic_ml.wasm",
              packB64: mlLastPackB64,
              bootId: stagedBootId,
              workerGen: newGen,
            });
            if (!initR?.ok) {
              recRpc.terminate();
              stagedRpc = null;
              throw new Error(initR?.error || "ML replacement worker INIT failed");
            }
          } finally {
            if (mlPendingRpc === recRpc) mlPendingRpc = null;
          }
        }
      });
      // Check ML read capability BEFORE publishing worker so a synchronous trap inside checkMlRead cannot tear down a just-published worker!
      if (r.ok && stagedRpc && mlLastPackB64 && osHost.getBootId() === stagedBootId) {
        const mlReadGate = osHost.checkMlRead("respawn_eval");
        if (osHost.getBootId() !== stagedBootId || osHost.getDomainGen("alienml") !== r.newGen) {
          stagedRpc.terminate();
          stagedRpc = null;
          return { ok: false, error: "ERR_REBOOTED: OS boot or domain gen changed before publishing ML worker" };
        }
        if (mlRpc && mlRpc !== stagedRpc) mlRpc.terminate();
        const publishedRpc = stagedRpc;
        mlRpc = publishedRpc;
        mlReady = true;
        const respawnCkptRev = ++activeCheckpointRev;
        const liveCatRev = whClient.getState().catalogRev;
        if (!mlReadGate.ok) {
          mlMetricsEl.textContent = `Alien-ML respawned (eval hidden: ${mlReadGate.error})`;
        } else if (cachedMlSplit?.val?.length && cachedMlSplitCatalogRev === liveCatRev) {
          // Run post-respawn validation asynchronously so handleCrashDomain returns immediately at worker publication
          // (no post-publication Wasm calls or awaits before returning ok!).
          const valSnap = cachedMlSplit.val;
          publishedRpc.call({
            type: "EVAL_SPLIT",
            packB64: mlLastPackB64,
            expectBootId: stagedBootId,
            expectWorkerGen: r.newGen,
            rows: valSnap,
          }).then((evR) => {
            if (evR?.ok && evR.data && activeCheckpointRev === respawnCkptRev && mlRpc === publishedRpc && osHost.getBootId() === stagedBootId && whClient.getState().catalogRev === liveCatRev) {
              const dispGate = osHost.checkMlRead("respawn_eval_display");
              if (!dispGate.ok) {
                mlMetricsEl.textContent = `Alien-ML respawned (eval hidden: ${dispGate.error})`;
                mlChart.replaceChildren();
              } else if (activeCheckpointRev === respawnCkptRev && mlRpc === publishedRpc && osHost.getBootId() === stagedBootId) {
                mlLastEval = evR.data;
                mlTrainHistory = [{
                  step: 0,
                  loss: Number.isFinite(evR.data.eng_logloss) ? evR.data.eng_logloss : 0.55,
                  auc: Number.isFinite(evR.data.eng_auc) ? evR.data.eng_auc : 0.72,
                }];
                renderMlEval(evR.data);
              }
            } else if (mlRpc === publishedRpc && activeCheckpointRev === respawnCkptRev) {
              mlMetricsEl.textContent = "Alien-ML respawned (validation unavailable)";
            }
          }).catch(() => {
            if (mlRpc === publishedRpc && activeCheckpointRev === respawnCkptRev) {
              mlMetricsEl.textContent = "Alien-ML respawned (validation unavailable)";
            }
          });
        } else {
          mlMetricsEl.textContent = "Alien-ML respawned (click Eval to score validation split)";
        }
        if (mlRankMode !== "off" && mlRpc === publishedRpc) host?.pushFeedToVm?.().catch(() => {});
        return r;
      } else if (stagedRpc) {
        stagedRpc.terminate();
        stagedRpc = null;
        if (r.ok) {
          return { ok: false, error: "ERR_REBOOTED: replacement ML worker discarded after boot change" };
        }
      }
      return r;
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
      const targetTab =
        vfsPath === "/apps/alienpic/ui.aln" ? "ui"
        : vfsPath === "/apps/alienpic/backend.aln" ? "backend"
        : vfsPath === "/apps/alienpic/model.aln" ? "ml"
        : vfsPath === "/apps/alienpic/aql/console.aql" ? "aql"
        : vfsPath === "/apps/alienpic/aql/warehouse.aql" ? "wh"
        : null;
      if (targetTab) {
        if (targetTab !== activeTab) {
          const curVal = editor.getValue();
          if (curVal !== files[activeTab]) {
            tabRev[activeTab]++;
            files[activeTab] = curVal;
          }
        }
        tabRev[targetTab]++;
        files[targetTab] = r.content;
        switchTab(targetTab, { saveCurrent: false });
      }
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
    // Omit fields identical to baseline preset so sharing unchanged workspaces produces a tiny hash,
    // while edited buffers (including full 20.7 KiB ui.aln) fit cleanly under the 32 KiB / 28 KiB caps!
    if (files[activeTab] !== presets.default[activeTab]) {
      snap[activeTab] = files[activeTab];
    }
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
