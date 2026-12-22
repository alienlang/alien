// examples/alienpic/playground/web/playground_app.mjs
// Thin browser DOM/Worker orchestrator backed by Pure-Alien pg_wh_app_core.aln
// (Profile B CSP + Trusted Types compliant, zero innerHTML).

import {
  RELOAD_FLAG_AUTO_MIGRATE, RELOAD_FLAG_DIFF, applyDeltaAmdp, gestureTapeCount,
  hotReload, hotReloadLive, hotReloadReplayTape, startGestureTape, stopGestureTape,
} from "./am_web_dev_client.mjs";
import { createPlaygroundEngine, validateAgentToolCall } from "./playground_engine.mjs";
import { buildPresets, createCodeEditor, DB_PRESETS, WAREHOUSE_PRESETS } from "./playground_editor.mjs";
import { base64ToBytes, bytesToBase64, createPackManager, isFramedReadOnly } from "./playground_packs.mjs";
import { createWarehouseClient } from "./playground_wh_client.mjs";
import { createAlienOsHost } from "./playground_os_host.mjs";
import { assignTrustedSsrSrcdoc, createTrustedWorkerUrl } from "./playground_wasm_rt.mjs";
import { decodeShareHash, encodeShareHash } from "./playground_share.mjs";
import { createAlienOsUi } from "./playground_os_ui.mjs";
import { pgCoreCall } from "./playground_core_bridge.mjs";
import {
  buildMultipartBody, createLiveAlienPicHost, mkEl, packFeedItemEvent,
  renderFunnelChartSvg, renderMlCurveSvg,
} from "./playground_live_host.mjs";

export { packFeedItemEvent, buildMultipartBody, renderFunnelChartSvg, renderMlCurveSvg, createLiveAlienPicHost };

const meta = (n) => document.querySelector(`meta[name="${n}"]`)?.content || "";
const fetchBytes = async (u) => { const r = await fetch(u); if (!r.ok) throw new Error(`HTTP ${r.status} fetching ${u}`); return new Uint8Array(await r.arrayBuffer()); };
const fetchText = async (u) => { const r = await fetch(u); if (!r.ok) throw new Error(`HTTP ${r.status} fetching ${u}`); return r.text(); };

function makeWorkerRpc(worker) {
  let nextId = 1, closed = false;
  const inflight = new Map();
  worker.onmessage = (ev) => { const m = ev.data || {}, p = inflight.get(m.id); if (p) { inflight.delete(m.id); p.resolve(m); } };
  worker.onerror = (err) => { closed = true; for (const [, p] of inflight) p.reject(new Error(err?.message || "Worker error")); inflight.clear(); };
  return {
    call(payload, transfer = []) {
      if (closed) return Promise.reject(new Error("Worker terminated"));
      const id = nextId++;
      return new Promise((resolve, reject) => {
        inflight.set(id, { resolve, reject });
        try { transfer?.length ? worker.postMessage({ ...payload, id }, transfer) : worker.postMessage({ ...payload, id }); }
        catch (err) { inflight.delete(id); reject(err); }
      });
    },
    terminate() { closed = true; for (const [, p] of inflight) p.reject(new Error("Worker terminated")); inflight.clear(); worker.terminate(); },
  };
}

export async function bootPlayground() {
  const doc = document, win = window, $ = (id) => doc.getElementById(id);
  const framed = isFramedReadOnly(win);
  if (framed) $("pg-framed-banner")?.classList.remove("pg-hidden");

  const statusDot = $("pg-status-dot"), statusText = $("pg-status-text"), statusMetrics = $("pg-status-metrics");
  const errBanner = $("pg-error-banner"), netList = $("pg-net-list"), netDetail = $("pg-net-detail");
  const dbCards = $("pg-db-cards"), sqlOut = $("pg-sql-out"), ssrMeta = $("pg-ssr-meta");
  const ssrFrame = $("pg-ssr-frame"), ssrRaw = $("pg-ssr-raw"), whStats = $("pg-wh-stats");
  const whChart = $("pg-wh-chart"), whOut = $("pg-wh-out"), mlMetricsEl = $("pg-ml-metrics");
  const mlChart = $("pg-ml-chart"), mlLog = $("pg-ml-log"), mlRankSelect = $("pg-ml-rank-select");
  const mlRankPill = $("pg-ml-rank-pill"), aiStatus = $("pg-ai-status"), aiLog = $("pg-ai-log");
  const aiInput = $("pg-ai-input"), aiLoadBtn = $("pg-ai-load-btn"), aiUnloadBtn = $("pg-ai-unload-btn");
  const aiSendBtn = $("pg-ai-send-btn"), aiStopBtn = $("pg-ai-stop-btn"), mount = $("app");

  function setStatus(kind, msg, metrics = "") {
    statusDot.className = `pg-status-dot pg-dot-${kind}`;
    statusText.textContent = msg;
    if (metrics !== undefined) statusMetrics.textContent = metrics;
    errBanner.textContent = kind === "err" ? msg : "";
    errBanner.classList.toggle("pg-hidden", kind !== "err");
  }

  function renderTableInto(target, parsed) {
    target.replaceChildren();
    if (!parsed.ok) { target.append(mkEl(doc, "div", "", `AlienQL error: ${parsed.error}`)); return; }
    const tbl = mkEl(doc, "table", "pg-sql-table"), thead = mkEl(doc, "thead"), hr = mkEl(doc, "tr");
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
      det.append(mkEl(doc, "summary", "", "Rendered SQL (Export Only via sql_render)"), mkEl(doc, "pre", "pg-sql-export-code", parsed.rendered_sql));
      const parts = [];
      if (parsed.rendered_params?.length) parts.push(`params=[${parsed.rendered_params.join(", ")}]`);
      if (parsed.explain) parts.push(`plan: ${parsed.explain.replace(/\n/g, " -> ")}`);
      if (parts.length) det.append(mkEl(doc, "div", "pg-sql-export-meta", parts.join(" \u00b7 ")));
      target.append(det);
    }
  }

  function renderDbCards(stats) {
    if (!stats) return;
    const st = engine.getStorageStats();
    const { cards = [] } = pgCoreCall("app_db_cards", { stats, ckptBytes: st.ckptBytes, walBytes: st.walBytes });
    dbCards.replaceChildren(...cards.map(([k, v]) => {
      const c = mkEl(doc, "div", "pg-db-card");
      c.append(mkEl(doc, "span", "pg-db-card-k", k), mkEl(doc, "span", "pg-db-card-v", v));
      return c;
    }));
  }

  function recordNet(entry) {
    const row = mkEl(doc, "div", "pg-net-row");
    const cls = entry.status < 300 ? "pg-code-2xx" : entry.status < 500 ? "pg-code-4xx" : "pg-code-5xx";
    row.append(mkEl(doc, "span", `pg-net-code ${cls}`, String(entry.status)), mkEl(doc, "span", "", entry.method),
      mkEl(doc, "span", "pg-net-path", entry.path), mkEl(doc, "span", "pg-net-ms", `${entry.ms.toFixed(1)}ms`));
    row.addEventListener("click", () => {
      let pretty = entry.body;
      try { pretty = JSON.stringify(JSON.parse(entry.body), null, 2); } catch { /* raw html */ }
      netDetail.textContent = `${entry.method} ${entry.path}  [${entry.status}]  route=${entry.route}  tx=#${entry.txId}  (${entry.ms.toFixed(1)} ms)\n\n${pretty}`;
    });
    netList.prepend(row);
    while (netList.children.length > 40) netList.lastChild.remove();
    if (entry.stats) renderDbCards(entry.stats);
  }

  const packsBase = meta("ap-packs-base") || "./packs/";
  const [osWasmBytes, vmBytes, compBytes, backBytes, initAmbc, defaultUiSrc, defaultBackendSrc, defaultModelSrc, packsManifestText] = await Promise.all([
    fetchBytes(meta("ap-os-wasm") || "./alien_os.wasm"), fetchBytes(meta("ap-vm-wasm")),
    fetchBytes(meta("ap-compiler-wasm")), fetchBytes(meta("ap-backend-wasm")), fetchBytes(meta("ap-initial-ambc")),
    fetchText(meta("ap-ui-src")), fetchText(meta("ap-backend-src")),
    fetchText(meta("ap-model-src")).catch(() => ""), fetchText(`${packsBase}manifest.json`).catch(() => "{\"version\":2,\"packs\":{}}"),
  ]);

  const packs = createPackManager({ packsBase, framedReadOnly: framed });
  let whReady = false, whSummary = null, mlRpc = null, mlPendingRpc = null, mlEverInitialized = false;
  let mlReady = false, mlLastPackB64 = "", activeCheckpointRev = 0, mlCheckpointLock = Promise.resolve();
  let mlRankMode = "off", mlLastEval = null, mlTrainHistory = [];
  let cachedMlSplit = null, cachedMlSplitCatalogRev = -1, cachedMlSplitMaxTrain = 0, cachedMlSplitMaxVal = 0;
  let llmRpc = null, llmLoaded = false, llmGenerating = false, llmGenSeq = 0;
  let uploadComposer = null, osUi = null, host = null, lastSsrPostId = 24;
  const withMlCheckpointLock = (fn) => { const r = mlCheckpointLock.then(fn, fn); mlCheckpointLock = r.catch(() => {}); return r; };
  const presets = buildPresets(defaultUiSrc, defaultBackendSrc, defaultModelSrc);

  function renderMlEval(ev) {
    if (!ev) return;
    mlMetricsEl.textContent = pgCoreCall("app_ml_eval_line", { ev }).text;
    renderMlCurveSvg(doc, mlChart, mlTrainHistory, ev.base_eng_auc || 0.58);
  }

  /** Shared generation/boot/checkpoint-fenced ML validation & display helper (zero TOCTOU). */
  async function evalAndDisplayMl({ rpc, packB64, bootId, wGen, ckptRev, catRev, rows, prefix, seedHistory = false, preGate = null }) {
    const stillLive = () => activeCheckpointRev === ckptRev && mlRpc === rpc && osHost.getBootId() === bootId &&
      osHost.getDomainGen("alienml") === wGen && whClient.getState().catalogRev === catRev;
    const gate = preGate || osHost.checkMlRead(`${prefix}_eval`);
    if (!gate.ok) { if (stillLive()) { mlMetricsEl.textContent = `${prefix} (eval hidden: ${gate.error})`; mlChart.replaceChildren(); } return; }
    if (!rows?.length) { if (stillLive()) mlMetricsEl.textContent = `${prefix} (click Eval to score validation split)`; return; }
    const ev = await rpc.call({ type: "EVAL_SPLIT", packB64, expectBootId: bootId, expectWorkerGen: wGen, rows }).catch(() => null);
    if (!stillLive()) return;
    if (!ev?.ok || !ev.data) { mlMetricsEl.textContent = `${prefix} (validation unavailable)`; mlChart.replaceChildren(); return; }
    const dispGate = osHost.checkMlRead(`${prefix}_eval_display`);
    if (!stillLive()) return;
    if (!dispGate.ok) { mlMetricsEl.textContent = `${prefix} (eval hidden: ${dispGate.error})`; mlChart.replaceChildren(); return; }
    mlLastEval = ev.data;
    if (seedHistory) {
      mlTrainHistory = [{ step: 0, loss: Number.isFinite(ev.data.eng_logloss) ? ev.data.eng_logloss : 0.55, auc: Number.isFinite(ev.data.eng_auc) ? ev.data.eng_auc : 0.72 }];
    }
    renderMlEval(ev.data);
  }

  const osHost = await createAlienOsHost({
    osWasmBytes, framedReadOnly: framed,
    initialFiles: {
      "/apps/alienpic/ui.aln": presets.default.ui, "/apps/alienpic/backend.aln": presets.default.backend,
      "/apps/alienpic/model.aln": presets.default.ml, "/apps/alienpic/aql/console.aql": presets.default.aql,
      "/apps/alienpic/aql/warehouse.aql": presets.default.wh, "/data/packs/manifest.json": packsManifestText,
    },
    onStateChange: (snap) => osUi?.refresh(snap),
    onBootChange: ({ bootId: nextBootId, faulted = false } = {}) => {
      try { clearPendingConfirmCards(); } catch { /* ignore */ }
      try {
        mlReady = false;
        if (mlRpc) { mlRpc.terminate(); mlRpc = null; }
        if (mlPendingRpc) { mlPendingRpc.terminate(); mlPendingRpc = null; }
        mlLastEval = null; mlTrainHistory = [];
        mlMetricsEl.textContent = faulted ? "AlienOS kernel faulted (halted fail-closed)." : "AlienOS rebooted; reloading ML checkpoint...";
        mlChart.replaceChildren(); mlLog.textContent = "";
        if (mlRankMode !== "off") host?.pushFeedToVm?.().catch(() => {});
        if (!faulted && mlEverInitialized && mlLastPackB64) {
          const bId = Number(nextBootId || osHost.getBootId()), wGen = osHost.getDomainGen("alienml");
          const freshRpc = makeWorkerRpc(new Worker(createTrustedWorkerUrl("./playground_ml_worker.mjs", import.meta.url), { type: "module" }));
          mlPendingRpc = freshRpc;
          freshRpc.call({ type: "INIT", wasmUrl: meta("ap-ml-wasm") || "./alienpic_ml.wasm", packB64: mlLastPackB64, bootId: bId, workerGen: wGen }).then(async (ir) => {
            if (mlPendingRpc === freshRpc) mlPendingRpc = null;
            if (ir?.ok && osHost.getBootId() === bId && osHost.getDomainGen("alienml") === wGen) {
              if (mlRpc && mlRpc !== freshRpc) mlRpc.terminate();
              mlRpc = freshRpc; mlReady = true;
              const ckptRev = ++activeCheckpointRev, catRev = whClient.getState().catalogRev;
              const rows = cachedMlSplitCatalogRev === catRev ? cachedMlSplit?.val : null;
              await evalAndDisplayMl({ rpc: freshRpc, packB64: mlLastPackB64, bootId: bId, wGen, ckptRev, catRev, rows, prefix: "Alien-ML reloaded", seedHistory: true });
              if (mlRankMode !== "off" && mlRpc === freshRpc) host?.pushFeedToVm?.().catch(() => {});
            } else freshRpc.terminate();
          }).catch(() => { if (mlPendingRpc === freshRpc) mlPendingRpc = null; freshRpc.terminate(); });
        }
      } catch { /* ignore */ }
    },
    onDomainCrashRequest: (dom) => handleCrashDomain(dom),
    isDomainLazyIdle: (dom) => (dom === "alienai" ? !llmLoaded : dom === "aliendw" ? !whReady : dom === "alienml" ? !mlReady : false),
  });

  const WH_WRITE_OPS = new Set(["wh_load_packs", "wh_import", "wh_delta_write", "wh_reset"]);
  const whClient = createWarehouseClient({
    wasmUrl: meta("ap-warehouse-wasm") || "./alienpic_warehouse.wasm",
    framedReadOnly: framed,
    onStatus: (m) => setStatus("busy", m),
    osCheckOp: (op, m = {}) => {
      const dom = m && Object.prototype.hasOwnProperty.call(m, "callerDomain") ? m.callerDomain : "workbench";
      return WH_WRITE_OPS.has(op) ? osHost.checkDwWrite(op, dom) : osHost.checkDwRead(op, dom);
    },
    osTransfer: async ({ src, dst, label, bytes, stagePost, releasePost, discardPost }) => {
      const txBuf = bytes.slice().buffer;
      const xfer = await osHost.transferLinearBuffer({
        src, dst, label, byteLen: txBuf.byteLength,
        onDetachPost: async (xid) => { const r = await stagePost(xid, txBuf); if (!r?.ok) throw new Error(r?.error || "Warehouse STAGE_TRANSFER failed"); },
        onRelease: (xid) => releasePost(xid), onDiscard: (xid) => discardPost(xid),
      });
      return xfer.result;
    },
  });

  const engine = await createPlaygroundEngine({
    compilerWasmBytes: compBytes, backendWasmBytes: backBytes, framedReadOnly: framed,
    onNetwork: recordNet, onCdc: () => host?.pushFeedToVm?.(),
    onWarehouseDelta: (table, row) => {
      if (!whReady) return;
      whClient.appendDeltaEvent(table, row).then(async () => { whSummary = await whClient.summaryFast(); renderWhSummary(whSummary); }).catch(() => {});
    },
    osGate: {
      getBootId: () => osHost.getBootId(),
      checkDbRead: (l, d = "workbench") => osHost.checkDbRead(l, d),
      checkDbWrite: (l, d = "workbench") => osHost.checkDbWrite(l, d),
      authorizeConfirmedLike: (rec) => osHost.authorizeConfirmedLike(rec),
      authorizeConfirmedDraft: (rec) => osHost.authorizeConfirmedDraft(rec),
    },
  });
  await engine.init(defaultBackendSrc);

  function renderWhSummary(sum) {
    if (!sum) return;
    const st = whClient.getState();
    whStats.textContent = pgCoreCall("app_wh_stats_line", { sum, deltaCount: st.deltaCount, resetEpoch: st.resetEpoch }).text;
    renderFunnelChartSvg(doc, whChart, sum.funnel || []);
  }

  function updateMlPill() {
    mlRankSelect.value = mlRankMode;
    mlRankPill.textContent = mlRankMode === "off" ? "ML Rank: Off" : `ML Rank: ${mlRankMode}`;
    mlRankPill.classList.toggle("pg-ml-pill-on", mlRankMode !== "off");
  }

  async function rankFeedCandidates(posts, _feedData, callerDomain = "alienpic-ui", modeOverride = null) {
    const effMode = modeOverride !== null ? modeOverride : mlRankMode;
    if (effMode === "off" || !mlReady || !mlRpc || !mlLastPackB64 || !posts.length) return null;
    const g1 = osHost.checkMlRead("score_online", callerDomain);
    if (!g1.ok) return { denied: true, error: g1.error || "ERR_CAP_DENIED" };
    const cands = await engine.getFeedCandidates({ callerDomain });
    if (!cands.ok || !cands.posts?.length) return null;
    const g2 = osHost.checkMlRead("score_online_exec", callerDomain);
    if (!g2.ok) return { denied: true, error: g2.error || "ERR_CAP_DENIED" };
    if (!mlReady || !mlRpc || !mlLastPackB64) return null;
    const byId = new Set(posts.map((p) => p.id));
    const scoringPosts = cands.posts.filter((c) => byId.has(c.id));
    if (!scoringPosts.length) return null;
    const scoreRpc = mlRpc, scoreCkptRev = activeCheckpointRev;
    const res = await scoreRpc.call({
      type: "SCORE_ONLINE", packB64: mlLastPackB64, mode: effMode, explorerWorld: "Europa",
      nowUnix: cands.now_unix || Math.floor(Date.now() / 1000), posts: scoringPosts,
    });
    const g3 = osHost.checkMlRead("score_online_display", callerDomain);
    if (!g3.ok) return { denied: true, error: g3.error || "ERR_CAP_DENIED" };
    if (!mlReady || mlRpc !== scoreRpc || activeCheckpointRev !== scoreCkptRev || !res.ok || !res.data?.scores) return null;
    const ranked = pgCoreCall("app_rank_posts", { posts, scores: res.data.scores }, 262144);
    const scoreMap = new Map(Object.entries(ranked.scoreMap || {}).map(([k, v]) => [Number(k), Number(v)]));
    return {
      posts: ranked.posts, scoreMap,
      validateCommit: () => {
        const g = osHost.checkMlRead("score_online_commit", callerDomain);
        if (!g.ok) return { ok: false, denied: true, error: g.error || "ERR_CAP_DENIED" };
        if (!mlReady || mlRpc !== scoreRpc || activeCheckpointRev !== scoreCkptRev) return { ok: false, denied: false, error: "stale scoring checkpoint" };
        return { ok: true };
      },
    };
  }

  const files = { ui: presets.default.ui, backend: presets.default.backend, aql: presets.default.aql, wh: presets.default.wh, ml: presets.default.ml };
  let activeStack = "web", activeTab = "ui", currentAmbc = initAmbc, currentSchemaHash = engine.compileUi(files.ui).schemaHash || "";

  async function refreshSsr(pid = lastSsrPostId) {
    lastSsrPostId = pid;
    const r = await engine.request({ method: "GET", path: `/p/${pid}` });
    const ssr = pgCoreCall("app_ssr_doc", { pid, status: r.status, contentType: r.contentType || "", body: r.body || "", ms: r.ms }, 131072);
    ssrMeta.textContent = ssr.meta;
    ssrRaw.textContent = r.body;
    ssrFrame.setAttribute?.("sandbox", "");
    assignTrustedSsrSrcdoc(ssrFrame, ssr.html);
  }

  async function mountVm(ambcBytes) {
    if (host) host.destroy();
    mount.replaceChildren();
    const { instance } = await WebAssembly.instantiate(vmBytes, {});
    host = createLiveAlienPicHost({
      vmInstance: instance, mount, engine, assetBase: meta("ap-assets"),
      onOpenSsr: (pid) => { switchInsp("ssr"); refreshSsr(pid); },
      onRankFeed: rankFeedCandidates,
      onCheckDbRead: (dom) => osHost.checkDbRead("feed_commit", dom),
      onOpenAiPanel: () => switchInsp("ai"),
      onPrefillUpload: (api, dead) => { if (api) uploadComposer = api; else if (!dead || uploadComposer === dead) uploadComposer = null; },
    });
    host.start(ambcBytes);
    host.syncThemeToVm(doc.documentElement.dataset.theme === "light");
  }

  await mountVm(currentAmbc);
  engine.setUiBase?.(defaultUiSrc, currentAmbc, currentSchemaHash);
  win.addEventListener("resize", () => host?.viewport());
  await refreshSsr(24);

  (async function bootAnalyticsAndMl() {
    try {
      const [uPack, aPack, ePack, recPack] = await Promise.all([
        packs.loadPack("users_dim_200"), packs.loadPack("account_events_500"),
        packs.loadPack("engagement_events_1500"), packs.loadPack("recsys_pretrained"),
      ]);
      whSummary = await whClient.init({ usersBytes: uPack.bytes, accountBytes: aPack.bytes, engagementBytes: ePack.bytes });
      whReady = true; renderWhSummary(whSummary);
      const bootRpc = makeWorkerRpc(new Worker(createTrustedWorkerUrl("./playground_ml_worker.mjs", import.meta.url), { type: "module" }));
      mlPendingRpc = bootRpc; mlLastPackB64 = bytesToBase64(recPack.bytes); mlEverInitialized = true;
      const bootBId = osHost.getBootId(), bootGen = osHost.getDomainGen("alienml");
      const initMl = await bootRpc.call({ type: "INIT", wasmUrl: meta("ap-ml-wasm") || "./alienpic_ml.wasm", packB64: mlLastPackB64, bootId: bootBId, workerGen: bootGen });
      if (mlPendingRpc === bootRpc) mlPendingRpc = null;
      if (initMl.ok && osHost.getBootId() === bootBId && osHost.getDomainGen("alienml") === bootGen) {
        if (mlRpc && mlRpc !== bootRpc) mlRpc.terminate();
        mlRpc = bootRpc; mlReady = true;
        const bootCkptRev = ++activeCheckpointRev, bootCatRev = whClient.getState().catalogRev;
        cachedMlSplit = await whClient.extractMlSplit({ maxTrain: 220, maxVal: 130 });
        cachedMlSplitCatalogRev = bootCatRev; cachedMlSplitMaxTrain = 220; cachedMlSplitMaxVal = 130;
        await evalAndDisplayMl({ rpc: bootRpc, packB64: mlLastPackB64, bootId: bootBId, wGen: bootGen, ckptRev: bootCkptRev, catRev: bootCatRev, rows: cachedMlSplit.val, prefix: "Alien-ML ready", seedHistory: true });
        osUi?.refresh();
      } else bootRpc.terminate();
    } catch (e) { whStats.textContent = `Warehouse/ML init note: ${e?.message || e}`; }
  })();

  let applyChain = Promise.resolve(), lastAppliedUiSrc = files.ui;
  async function applyUiSource(source) {
    setStatus("busy", "Compiling alienpic.aln in Wasm...");
    const prevAmbc = currentAmbc, prevSrc = lastAppliedUiSrc, prevHash = currentSchemaHash;
    const res = engine.compileUi(source);
    if (!res.ok) { setStatus("err", `UI compile error: ${res.error}`, `${res.ms.toFixed(1)} ms`); return false; }
    if (host && res.mode === 0 && prevAmbc) {
      lastAppliedUiSrc = source;
      setStatus("ok", "No-op edit (0 fns recompiled)", `${res.ms.toFixed(2)} ms \u00b7 0 B delta \u00b7 schema ${(res.schemaHash || currentSchemaHash || "").slice(0, 8)}`);
      return true;
    }
    let nextAmbc = res.ambc, deltaUsed = false;
    if (host && res.mode === 1 && res.amdp?.length && prevAmbc) {
      const patched = applyDeltaAmdp(host, prevAmbc, res.amdp);
      if (patched?.length) { nextAmbc = patched; deltaUsed = true; }
    }
    if (!nextAmbc?.length) { engine.setUiBase?.(prevSrc, prevAmbc, prevHash); setStatus("err", "UI compile produced empty AMBC payload", `${res.ms.toFixed(1)} ms`); return false; }
    const liveFlags = RELOAD_FLAG_DIFF | RELOAD_FLAG_AUTO_MIGRATE;
    if (host) {
      const tapeTurns = gestureTapeCount(host);
      const rc = tapeTurns > 0 ? hotReloadReplayTape(host, nextAmbc, liveFlags) : hotReloadLive(host, nextAmbc, liveFlags);
      if (rc >= 0) {
        const schemaChanged = Boolean(res.schemaHash && currentSchemaHash && res.schemaHash !== currentSchemaHash);
        currentAmbc = nextAmbc; lastAppliedUiSrc = source;
        if (res.schemaHash) currentSchemaHash = res.schemaHash;
        engine.setUiBase?.(source, nextAmbc, currentSchemaHash);
        const st = pgCoreCall("app_ui_status", { tapeTurns, schemaChanged, deltaUsed, amdpLen: res.amdp?.length || 0, recompFns: res.recompiledFns || 0, ambcLen: nextAmbc.length, ms: res.ms, schemaHash: res.schemaHash || "" });
        setStatus("ok", st.label, st.metrics);
        return true;
      }
      if (tapeTurns > 0) {
        engine.setUiBase?.(prevSrc, prevAmbc, prevHash);
        setStatus("err", `Gesture tape replay rolled back${host.devReplayFailedTurn >= 0 ? ` at turn ${host.devReplayFailedTurn}` : ""} (rc=${rc}); prior frame preserved`, `${res.ms.toFixed(2)} ms`);
        return false;
      }
      if (rc !== -1 && rc !== -14) { engine.setUiBase?.(prevSrc, prevAmbc, prevHash); setStatus("err", `Live hot-reload rolled back (rc=${rc}); prior frame preserved`, `${res.ms.toFixed(2)} ms`); return false; }
      if (res.schemaHash && res.schemaHash === currentSchemaHash && hotReload(host, nextAmbc) >= 0) {
        currentAmbc = nextAmbc; lastAppliedUiSrc = source; engine.setUiBase?.(source, nextAmbc, currentSchemaHash);
        setStatus("ok", "Hot-reloaded alienpic.aln (state preserved!)", `${res.ms.toFixed(1)} ms \u00b7 ${nextAmbc.length} B AMBC \u00b7 schema ${res.schemaHash.slice(0, 8)}`);
        return true;
      }
    }
    currentAmbc = nextAmbc; lastAppliedUiSrc = source; currentSchemaHash = res.schemaHash;
    engine.setUiBase?.(source, nextAmbc, currentSchemaHash);
    await mountVm(nextAmbc);
    setStatus("ok", "Recompiled & remounted alienpic.aln (new State schema)", `${res.ms.toFixed(1)} ms \u00b7 ${nextAmbc.length} B AMBC \u00b7 schema ${(res.schemaHash || "").slice(0, 8)}`);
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
    const tab = explicitTab || activeTab, scheduledRev = tabRev[tab];
    const next = applyChain.then(async () => {
      if (tabRev[tab] !== scheduledRev) return;
      if (framed && (tab === "ui" || tab === "backend" || tab === "ml")) { setStatus("err", "Framed read-only preview: code edits and live reloads are disabled inside an iframe."); return; }
      files[tab] = source;
      if (tab === "ui") {
        if (!framed) { const w = osHost.vfsWrite("workbench", "/apps/alienpic/ui.aln", source); if (!w.ok) { setStatus("err", `AlienOS VFS denied ui.aln write: ${w.error}`); return; } }
        await applyUiSource(source);
      } else if (tab === "backend") {
        setStatus("busy", "Validating backend.aln via web.router...");
        if (!framed) { const w = osHost.vfsWrite("workbench", "/apps/alienpic/backend.aln", source); if (!w.ok) { setStatus("err", `AlienOS VFS denied backend.aln write: ${w.error}`); return; } }
        const chk = engine.setBackendSrc(source);
        if (!chk.ok) { setStatus("err", `backend.aln error: ${chk.error}`, `${chk.ms.toFixed(1)} ms`); return; }
        if (chk.ml_rank_mode && chk.ml_rank_mode !== mlRankMode) { mlRankMode = chk.ml_rank_mode; updateMlPill(); }
        await host?.pushFeedToVm?.(); await refreshSsr(lastSsrPostId);
        setStatus("ok", `Applied backend.aln live (${chk.routes} custom routes, like_step=+${chk.like_step})`, `${chk.ms.toFixed(1)} ms \u00b7 sort=${chk.default_sort} \u00b7 ml=${mlRankMode}`);
      } else if (tab === "aql") {
        setStatus("busy", "Running OLTP AlienQL (AQL) on AlienDB Wasm...");
        if (!framed) osHost.vfsWrite("workbench", "/apps/alienpic/aql/console.aql", source);
        const r = await engine.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: source.trim() }) });
        const parsed = JSON.parse(r.body);
        switchInsp("db"); renderTableInto(sqlOut, parsed);
        if (!parsed.ok) { setStatus("err", `AlienQL error: ${parsed.error}`, `${r.ms.toFixed(1)} ms`); return; }
        if (r.sseEvent) await host?.pushFeedToVm?.();
        setStatus("ok", `AlienDB AlienQL OK (${parsed.affected} row(s), tx=#${r.txId})`, `${r.ms.toFixed(1)} ms`);
      } else if (tab === "wh") {
        if (!whReady) { setStatus("busy", "Warehouse Worker still booting..."); return; }
        setStatus("busy", "Running Wave 7 AlienQL on AlienDW Worker (5 s watchdog)..."); switchInsp("wh");
        try {
          if (!framed) osHost.vfsWrite("workbench", "/apps/alienpic/aql/warehouse.aql", source);
          const res = await whClient.queryAql(source.trim());
          renderTableInto(whOut, res);
          if (!res.ok) { setStatus("err", `Warehouse AlienQL error: ${res.error}`, `${(res.ms || 0).toFixed(1)} ms`); return; }
          setStatus("ok", `AlienDW AlienQL OK (${(res.rows || []).length} rows)`, `${(res.ms || 0).toFixed(1)} ms`);
        } catch (e) { setStatus("err", `Warehouse query failed: ${e?.message || e}`); }
      } else if (tab === "ml") {
        if (!mlReady || !mlRpc) { setStatus("busy", "Alien-ML Worker still booting..."); return; }
        const g = osHost.checkMlRead("check_config");
        if (!g.ok) { setStatus("err", `AlienOS denied ML check: ${g.error}`); return; }
        setStatus("busy", "Checking model.aln configuration..."); switchInsp("ml");
        if (!framed) { const w = osHost.vfsWrite("workbench", "/apps/alienpic/model.aln", source); if (!w.ok) { setStatus("err", `AlienOS VFS denied model.aln write: ${w.error}`); return; } }
        const chk = await mlRpc.call({ type: "CHECK_CONFIG", modelSrc: source });
        if (!chk.ok) { setStatus("err", `model.aln error: ${chk.error}`, `${(chk.ms || 0).toFixed(1)} ms`); return; }
        const cfg = chk.data;
        mlLog.textContent = `Validated model.aln: arch=${cfg.arch}, hidden=${JSON.stringify(cfg.hidden_dims)}, lr=${cfg.lr}, opt=${cfg.optimizer}, steps=${cfg.steps}. Click "Train in Browser" to train fresh weights!`;
        setStatus("ok", `model.aln valid (arch=${cfg.arch}, lr=${cfg.lr})`, `${(chk.ms || 0).toFixed(1)} ms`);
      }
    });
    applyChain = next.catch(() => {});
    return next;
  }

  const autoChk = $("pg-auto-reload");
  const editor = createCodeEditor({
    doc, textarea: $("pg-textarea"), highlightEl: $("pg-highlight"), highlightCodeEl: $("pg-highlight-code"), gutterEl: $("pg-gutter"),
    readOnly: framed, getContext: () => activeTab,
    onInput: (v, t) => { const tt = t || activeTab; if (!framed && tt === activeTab) { tabRev[tt]++; files[tt] = v; } },
    onRun: (v) => applyActiveTab(v, activeTab),
    onChange: (v, t) => { const tt = t || activeTab; if (!framed && tt === activeTab) { files[tt] = v; if (autoChk.checked && (tt === "ui" || tt === "backend" || tt === "ml")) applyActiveTab(v, tt); } },
  });
  if (framed) for (const id of ["pg-preset", "pg-revert-tab-btn", "pg-reset-db-btn", "pg-wh-dl50k-btn", "pg-wh-import-input", "pg-wh-reset-btn", "pg-ml-train-btn", "pg-ml-import-input", "pg-auto-reload"]) { const el = $(id); if (el) el.disabled = true; }
  editor.setValue(files.ui, "aln");
  setStatus("ok", "Ready: edit Web, DB, Warehouse, or ML tabs live in WebAssembly!", `${initAmbc.length} B AMBC \u00b7 schema ${currentSchemaHash.slice(0, 8)}`);

  function switchTab(tab, { saveCurrent = true } = {}) {
    editor.cancelPending();
    if (saveCurrent) { const cur = editor.getValue(); if (cur !== files[activeTab]) { tabRev[activeTab]++; files[activeTab] = cur; } }
    activeTab = tab;
    activeStack = pgCoreCall("app_tab_stack", { tab }).stack;
    for (const [id, st] of [["pg-web-subtabs", "web"], ["pg-db-subtabs", "db"], ["pg-wh-subtabs", "warehouse"], ["pg-ml-subtabs", "ml"]]) {
      $(id).classList.toggle("pg-hidden", activeStack !== st);
    }
    for (const b of doc.querySelectorAll(".pg-stack-tabs .pg-tab")) {
      const on = b.dataset.stack === activeStack;
      b.classList.toggle("pg-tab-active", on); b.setAttribute("aria-selected", on ? "true" : "false");
    }
    for (const b of doc.querySelectorAll("#pg-web-subtabs .pg-subtab")) b.classList.toggle("pg-subtab-active", b.dataset.tab === activeTab);
    editor.setValue(files[tab], "aln");
  }

  function switchInsp(name) {
    for (const b of doc.querySelectorAll(".pg-insp-tabs .pg-tab")) b.classList.toggle("pg-tab-active", b.dataset.insp === name);
    for (const id of ["net", "db", "ssr", "wh", "ml", "ai"]) $(`pg-insp-${id}`).classList.toggle("pg-hidden", id !== name);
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
  for (const b of doc.querySelectorAll("#pg-web-subtabs .pg-subtab")) b.addEventListener("click", () => switchTab(b.dataset.tab));
  for (const b of doc.querySelectorAll(".pg-insp-tabs .pg-tab")) b.addEventListener("click", () => switchInsp(b.dataset.insp));
  for (const b of doc.querySelectorAll("[data-db-preset]")) b.addEventListener("click", () => { const a = DB_PRESETS[b.dataset.dbPreset]; if (a) { switchTab("aql"); editor.setValue(a, "aln"); applyActiveTab(a); } });
  for (const b of doc.querySelectorAll("[data-wh-preset]")) b.addEventListener("click", () => { const a = WAREHOUSE_PRESETS[b.dataset.whPreset]; if (a) { switchTab("wh"); editor.setValue(a, "aln"); applyActiveTab(a); } });

  const themeBtn = $("pg-theme-btn");
  function setTheme(theme) {
    const isLight = theme === "light";
    doc.documentElement.dataset.theme = isLight ? "light" : "dark";
    themeBtn.textContent = isLight ? "Dark Mode" : "Light Mode";
    host?.syncThemeToVm?.(isLight);
    if (!framed) try { win.localStorage?.setItem("alienpic_pg_theme", theme); } catch { /* ignore */ }
  }
  themeBtn.addEventListener("click", () => setTheme(doc.documentElement.dataset.theme === "light" ? "dark" : "light"));
  if (!framed) try { const sv = win.localStorage?.getItem("alienpic_pg_theme"); if (sv === "light" || sv === "dark") setTheme(sv); } catch { /* ignore */ }

  $("pg-wh-dl50k-btn").addEventListener("click", async (ev) => {
    if (framed) { setStatus("err", "Optional pack downloads disabled in framed read-only preview."); return; }
    const pre = osHost.checkDwWrite("wh_dl_50k_preflight");
    if (!pre.ok) { setStatus("err", `AlienOS denied 50K Warehouse pack load: ${pre.error}`); return; }
    const btn = ev.currentTarget; btn.disabled = true;
    try {
      setStatus("busy", "Downloading & SHA-256 verifying 50K AlienDW packs (692 KiB)...");
      const gate = () => { const g = osHost.checkDwWrite("wh_dl_50k_cache"); if (!g.ok) throw new Error(g.error || "ERR_CAP_DENIED"); };
      const [a10k, e40k] = await Promise.all([packs.loadPack("account_events_10k", { optional: true, preCacheCheck: gate }), packs.loadPack("engagement_events_40k", { optional: true, preCacheCheck: gate })]);
      whSummary = await whClient.loadPacks({ accountBytes: a10k.bytes, engagementBytes: e40k.bytes });
      renderWhSummary(whSummary);
      const rev = whClient.getState().catalogRev;
      cachedMlSplit = await whClient.extractMlSplit({ maxTrain: 480, maxVal: 160 });
      cachedMlSplitCatalogRev = rev; cachedMlSplitMaxTrain = 480; cachedMlSplitMaxVal = 160;
      btn.textContent = "50K Pack Active";
      setStatus("ok", `Loaded 50K AlienDW pack (${whSummary.engagement_rows} engagement + ${whSummary.account_rows} account rows, SHA-256 verified)`);
    } catch (e) { btn.disabled = false; setStatus("err", `50K pack download failed: ${e?.message || e}`); }
  });

  $("pg-wh-import-input").addEventListener("change", async (ev) => {
    const f = ev.target.files?.[0]; ev.target.value = ""; if (!f) return;
    if (framed) { setStatus("err", "Local ALNDW1 imports disabled in framed read-only preview."); return; }
    const pre = osHost.checkDwWrite("wh_import_preflight");
    if (!pre.ok) { setStatus("err", `AlienOS denied ALNDW1 import: ${pre.error}`); return; }
    try {
      setStatus("busy", `Validating local ALNDW1 pack ${f.name} (TrustUntrusted)...`);
      const rec = await packs.readLocalImportFile(f, "alndw");
      const { validation, summary } = await whClient.validateAndImportPack(rec.bytes);
      whSummary = summary; cachedMlSplit = null; cachedMlSplitCatalogRev = -1; cachedMlSplitMaxTrain = 0; cachedMlSplitMaxVal = 0;
      renderWhSummary(whSummary);
      setStatus("ok", `Imported ${f.name} -> ${validation.table} (${validation.rows} rows, CRC32C verified)`);
    } catch (e) { setStatus("err", `ALNDW1 import rejected: ${e?.message || e}`); }
  });

  $("pg-wh-reset-btn").addEventListener("click", async () => {
    if (framed) { setStatus("err", "Reset disabled in framed read-only preview."); return; }
    whSummary = await whClient.resetDeltas(); renderWhSummary(whSummary);
    setStatus("ok", "Warehouse deltas cleared (durable resetEpoch bumped)");
  });

  mlRankSelect.addEventListener("change", async () => {
    mlRankMode = mlRankSelect.value; updateMlPill(); await host?.pushFeedToVm?.();
    setStatus("ok", mlRankMode === "off" ? "Live ML feed ranking turned off" : `Live AlienPic feed re-ranked via Alien-ML (${mlRankMode})`);
  });

  async function ensureSplit(maxTr, maxVa) {
    const rev = whClient.getState().catalogRev;
    if (!cachedMlSplit || cachedMlSplitCatalogRev !== rev || cachedMlSplitMaxTrain !== maxTr || cachedMlSplitMaxVal !== maxVa) {
      cachedMlSplit = await whClient.extractMlSplit({ maxTrain: maxTr, maxVal: maxVa });
      cachedMlSplitCatalogRev = rev; cachedMlSplitMaxTrain = maxTr; cachedMlSplitMaxVal = maxVa;
    }
    return { split: cachedMlSplit, catRev: rev };
  }

  $("pg-ml-train-btn").addEventListener("click", async (ev) => {
    if (framed) { setStatus("err", "Training writes disabled in framed read-only preview."); return; }
    if (!mlReady || !mlRpc || !whReady) { setStatus("busy", "ML/Warehouse Workers still initializing..."); return; }
    const g0 = osHost.checkMlWrite("train_browser");
    if (!g0.ok) { setStatus("err", `AlienOS denied ML training: ${g0.error}`); return; }
    const trainBootId = osHost.getBootId(), trainWorkerGen = osHost.getDomainGen("alienml");
    const trainStartCkptRev = activeCheckpointRev, trainRpc = mlRpc, btn = ev.currentTarget;
    const sameRun = () => mlRpc === trainRpc && osHost.getBootId() === trainBootId && osHost.getDomainGen("alienml") === trainWorkerGen;
    btn.disabled = true; switchInsp("ml");
    try {
      const modelSrc = activeTab === "ml" ? editor.getValue() : files.ml;
      const chk = await trainRpc.call({ type: "CHECK_CONFIG", modelSrc });
      if (!chk.ok) throw new Error(chk.error || "Invalid model.aln");
      const cfg = chk.data;
      const { split: runSplit, catRev: curCatRev } = await ensureSplit(Math.min(1200, Math.max(100, cfg.train_rows || 480)), 160);
      const gi = osHost.checkMlWrite("train_init");
      if (!gi.ok) throw new Error(`AlienOS revoked ML write before init: ${gi.error}`);
      if (!sameRun()) throw new Error("alienml domain or OS boot changed before training init");
      const initR = await trainRpc.call({ type: "INIT_PACK", staged: true, expectBootId: trainBootId, expectWorkerGen: trainWorkerGen, modelSrc, worldPriorsJson: JSON.stringify(runSplit.world_priors || {}), seed: 42 });
      if (!initR.ok || !sameRun()) throw new Error(initR.error || "Training aborted during INIT_PACK");
      let ownedModelGen = initR.modelGen;
      const epochs = Math.min(30, Math.max(1, cfg.epochs || 1)), bsz = Math.min(64, Math.max(16, cfg.batch_size || 48));
      const trRows = runSplit.train || [], valRows = runSplit.val || [];
      if (!trRows.length) throw new Error("No training rows available from Warehouse");
      const stagedHistory = [], lines = [`Training ${cfg.arch} (lr=${cfg.lr}, opt=${cfg.optimizer}, ${epochs} epoch(s), ${trRows.length} rows, batch=${bsz})...`];
      mlLog.textContent = lines.join("\n");
      let stepIdx = 0, finalEpochEval = null;
      for (let ep = 0; ep < epochs; ep++) {
        finalEpochEval = null;
        const eg = osHost.checkMlWrite(`train_ep${ep + 1}`);
        if (!eg.ok) throw new Error(`AlienOS revoked ML write at epoch ${ep + 1}: ${eg.error}`);
        let epLossW = 0, epRows = 0, epBatches = 0, epMs = 0;
        for (let off = 0; off < trRows.length; off += bsz) {
          const wSlot = osHost.findSlot("workbench", "o_ml", 2);
          const sc = wSlot ? osHost.execAs("workbench", "fs_stat", [wSlot, "/dev/ml/weights"]) : { ok: false, error: "ERR_REVOKED" };
          if (!sc.ok) throw new Error(`AlienOS revoked ML write during training: ${sc.error || "ERR_REVOKED"}`);
          if (!sameRun()) throw new Error("Training aborted: alienml domain or OS boot changed mid-run");
          const batch = trRows.slice(off, Math.min(trRows.length, off + bsz));
          const tr = await trainRpc.call({ type: "TRAIN_STEP", staged: true, expectBootId: trainBootId, expectWorkerGen: trainWorkerGen, expectModelGen: ownedModelGen, batch, lr: cfg.lr, optimizer: cfg.optimizer });
          if (!tr.ok || !sameRun()) throw new Error(tr.error || "Training aborted while TRAIN_STEP was in flight");
          ownedModelGen = tr.modelGen; stepIdx++; epLossW += tr.data.eng_loss * batch.length; epRows += batch.length; epBatches++; epMs += tr.ms || 0;
        }
        const evGate = osHost.checkMlRead(`train_ep${ep + 1}_eval`);
        if (evGate.ok && valRows.length && whClient.getState().catalogRev === curCatRev) {
          const evR = await trainRpc.call({ type: "EVAL_SPLIT", staged: true, expectBootId: trainBootId, expectWorkerGen: trainWorkerGen, expectModelGen: ownedModelGen, rows: valRows });
          if (!evR.ok || !evR.data || evR.modelGen !== ownedModelGen || activeCheckpointRev !== trainStartCkptRev || !sameRun()) {
            throw new Error(evR.error || "Training aborted: validation failed or state changed");
          }
          const dg = osHost.checkMlRead(`train_ep${ep + 1}_eval_display`);
          if (!dg.ok) { lines.length = 0; mlMetricsEl.textContent = `Alien-ML metrics hidden (${dg.error})`; mlChart.replaceChildren(); lines.push(`epoch ${ep + 1}/${epochs} (${epBatches} batches, step=${stepIdx}): eval hidden (${dg.error})`); }
          else if (whClient.getState().catalogRev === curCatRev) {
            finalEpochEval = evR.data; const avgLoss = epLossW / Math.max(1, epRows);
            stagedHistory.push({ step: ep + 1, loss: avgLoss, auc: evR.data.eng_auc });
            lines.push(`epoch ${ep + 1}/${epochs} (${epBatches} batches, step=${stepIdx}): eng_loss=${avgLoss.toFixed(3)} \u00b7 val_eng_auc=${evR.data.eng_auc.toFixed(3)} \u00b7 val_vir_auc=${evR.data.vir_auc.toFixed(3)} (${epMs.toFixed(0)} ms)`);
          } else lines.push(`epoch ${ep + 1}/${epochs} (${epBatches} batches, step=${stepIdx}): eval skipped (Warehouse catalog superseded)`);
        } else {
          if (!evGate.ok) { lines.length = 0; mlMetricsEl.textContent = `Alien-ML metrics hidden (${evGate.error})`; mlChart.replaceChildren(); }
          lines.push(`epoch ${ep + 1}/${epochs} (${epBatches} batches, step=${stepIdx}): eval skipped (${!evGate.ok ? evGate.error : (!valRows.length ? "empty validation split" : "Warehouse catalog superseded")})`);
        }
        mlLog.textContent = lines.slice(-10).join("\n");
      }
      await withMlCheckpointLock(async () => {
        const prep = await trainRpc.call({ type: "PREPARE_STAGED", expectBootId: trainBootId, expectWorkerGen: trainWorkerGen, expectModelGen: ownedModelGen });
        if (!prep.ok || prep.modelGen !== ownedModelGen || !prep.pack_b64) throw new Error(prep.error || "Staged checkpoint failed prepare validation");
        const cg = osHost.checkMlWrite("train_commit");
        if (!cg.ok) throw new Error(`AlienOS revoked ML write before commit: ${cg.error}`);
        if (activeCheckpointRev !== trainStartCkptRev || !sameRun()) throw new Error("Training aborted: state changed before commit");
        const dg = osHost.checkMlRead("train_commit_eval_display");
        if (activeCheckpointRev !== trainStartCkptRev || !sameRun()) throw new Error("Training aborted: state changed during commit check");
        activeCheckpointRev++; mlLastPackB64 = prep.pack_b64;
        const fresh = finalEpochEval && dg.ok && whClient.getState().catalogRev === curCatRev;
        if (fresh) { mlTrainHistory = stagedHistory; mlLastEval = finalEpochEval; renderMlEval(finalEpochEval); }
        else {
          mlLastEval = null; mlTrainHistory = []; mlChart.replaceChildren();
          mlMetricsEl.textContent = dg.ok ? `arch=${cfg.arch} \u00b7 committed (validation unavailable)` : `arch=${cfg.arch} \u00b7 committed (eval hidden: ${dg.error})`;
          if (!dg.ok) mlLog.textContent = `Trained ${cfg.arch} committed (metrics hidden: ${dg.error})`;
        }
        trainRpc.call({ type: "DISCARD_STAGED" }).catch(() => {});
        setStatus("ok", `Trained ${cfg.arch} in browser (${epochs} epoch(s), ${stepIdx} batches): ${fresh ? `val Eng AUC=${finalEpochEval.eng_auc.toFixed(3)} vs base ${finalEpochEval.base_eng_auc.toFixed(3)}` : (dg.ok ? "validation unavailable" : "metrics hidden (ML read revoked)")}`);
        if (mlRankMode !== "off") host?.pushFeedToVm?.().catch(() => {});
      });
    } catch (e) {
      if (mlRpc === trainRpc) trainRpc.call({ type: "DISCARD_STAGED" }).catch(() => {});
      const ag = osHost.checkMlRead("train_abort_display");
      if (ag.ok && mlLastEval) renderMlEval(mlLastEval);
      else if (!ag.ok) { mlMetricsEl.textContent = `Alien-ML metrics hidden (${ag.error})`; mlChart.replaceChildren(); }
      mlLog.textContent = `Training aborted (live checkpoint untouched): ${e?.message || e}`;
      setStatus("err", `ML training error: ${e?.message || e}`);
    } finally { btn.disabled = false; }
  });

  $("pg-ml-eval-btn").addEventListener("click", async () => {
    if (!mlReady || !mlRpc || !whReady) return;
    const g = osHost.checkMlRead("eval_split");
    if (!g.ok) { setStatus("err", `AlienOS denied ML eval: ${g.error}`); return; }
    const evalRpc = mlRpc, evalBootId = osHost.getBootId(), evalGen = osHost.getDomainGen("alienml"), evalCkptRev = activeCheckpointRev;
    switchInsp("ml");
    try {
      const { split, catRev } = await ensureSplit(220, 130);
      const stillLive = () => mlReady && activeCheckpointRev === evalCkptRev && mlRpc === evalRpc && osHost.getBootId() === evalBootId && osHost.getDomainGen("alienml") === evalGen && whClient.getState().catalogRev === catRev;
      const g2 = osHost.checkMlRead("eval_split_exec");
      if (!g2.ok) { setStatus("err", `AlienOS denied ML eval: ${g2.error}`); return; }
      if (!stillLive()) { setStatus("err", "ML eval cancelled: checkpoint, worker, OS boot, or Warehouse catalog changed."); return; }
      const ev = await evalRpc.call({ type: "EVAL_SPLIT", packB64: mlLastPackB64, expectBootId: evalBootId, expectWorkerGen: evalGen, rows: split.val || [] });
      if (!stillLive()) { setStatus("err", "ML eval cancelled: checkpoint, worker, OS boot, or Warehouse catalog changed."); return; }
      if (!ev.ok || !ev.data) { setStatus("err", `ML eval failed: ${ev.error || "unknown error"}`); return; }
      const g3 = osHost.checkMlRead("eval_split_display");
      if (!g3.ok) { setStatus("err", `AlienOS denied ML eval display: ${g3.error}`); return; }
      if (!stillLive()) { setStatus("err", "ML eval cancelled: checkpoint, worker, OS boot, or Warehouse catalog changed."); return; }
      mlLastEval = ev.data; renderMlEval(ev.data); mlLog.textContent = JSON.stringify(ev.data, null, 2);
      setStatus("ok", `Val Eval: Eng AUC=${ev.data.eng_auc.toFixed(3)}, Vir AUC=${ev.data.vir_auc.toFixed(3)}`, `${ev.ms.toFixed(1)} ms`);
    } catch (e) { setStatus("err", `ML eval cancelled: ${e?.message || e}`); }
  });

  $("pg-ml-export-btn").addEventListener("click", () => {
    if (!mlReady || !mlRpc || !mlLastPackB64) return;
    const g = osHost.checkMlRead("export_alnm");
    if (!g.ok) { setStatus("err", `AlienOS denied ML export: ${g.error}`); return; }
    const bytes = base64ToBytes(mlLastPackB64), url = URL.createObjectURL(new Blob([bytes], { type: "application/octet-stream" }));
    const a = mkEl(doc, "a"); a.href = url; a.download = "alienpic_recsys_trained.alnm"; a.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
    setStatus("ok", `Exported ${bytes.length} B ALNM1 model pack`);
  });

  $("pg-ml-import-input").addEventListener("change", async (ev) => {
    const f = ev.target.files?.[0]; ev.target.value = "";
    if (!f || !mlReady || !mlRpc) return;
    let rec;
    try {
      const g = osHost.checkMlWrite("import_alnm");
      if (!g.ok) throw new Error(g.error || "ERR_CAP_DENIED");
      rec = await packs.readLocalImportFile(f, "alnm");
    } catch (e) { setStatus("err", `ALNM1 import rejected: ${e?.message || e}`); return; }
    await withMlCheckpointLock(async () => {
      try {
        if (!mlReady || !mlRpc) throw new Error("Alien-ML worker not ready");
        const sg = osHost.checkMlWrite("import_stage");
        if (!sg.ok) throw new Error(sg.error || "ERR_CAP_DENIED");
        const impRpc = mlRpc, impBootId = osHost.getBootId(), impGen = osHost.getDomainGen("alienml");
        const packB64 = bytesToBase64(rec.bytes), txBuf = rec.bytes.slice().buffer;
        const xfer = await osHost.transferLinearBuffer({
          src: "workbench", dst: "alienml", label: f.name, byteLen: txBuf.byteLength,
          onDetachPost: async (xid) => { const sr = await impRpc.call({ type: "STAGE_TRANSFER", xid, op: "VALIDATE_PACK", transferBuf: txBuf }, [txBuf]); if (!sr?.ok) throw new Error(sr?.error || "ML STAGE_TRANSFER failed"); },
          onDiscard: (xid) => impRpc.call({ type: "IPC_DISCARD", xid }), onRelease: (xid) => impRpc.call({ type: "IPC_RELEASE", xid }),
        });
        if (!xfer.result?.ok) throw new Error(xfer.result?.error || "Invalid ALNM1 pack");
        const cg = osHost.checkMlWrite("import_commit");
        if (!cg.ok) throw new Error(cg.error || "ERR_CAP_DENIED");
        if (mlRpc !== impRpc || osHost.getBootId() !== impBootId || osHost.getDomainGen("alienml") !== impGen) throw new Error("Import aborted: alienml worker or OS boot changed during transfer");
        const ckptRev = ++activeCheckpointRev, catRev = whClient.getState().catalogRev;
        mlLastPackB64 = packB64; mlLastEval = null; mlTrainHistory = [];
        mlMetricsEl.textContent = "Imported ALNM1 checkpoint; evaluating..."; mlChart.replaceChildren(); mlLog.textContent = "";
        const rows = cachedMlSplitCatalogRev === catRev ? cachedMlSplit?.val : null;
        await evalAndDisplayMl({ rpc: impRpc, packB64, bootId: impBootId, wGen: impGen, ckptRev, catRev, rows, prefix: "Imported ALNM1 checkpoint" });
        if (mlRankMode !== "off") host?.pushFeedToVm?.().catch(() => {});
        setStatus("ok", `Imported ALNM1 weights ${f.name} via AlienOS Linear IPC (${rec.bytes.length} B, CRC32C verified)`);
      } catch (e) { setStatus("err", `ALNM1 import rejected: ${e?.message || e}`); }
    });
  });

  const appendAiMsg = (text) => aiLog.prepend(mkEl(doc, "div", "pg-ai-msg", text));
  const clearPendingConfirmCards = () => { engine.invalidateConfirmTokens(); for (const el of aiLog.querySelectorAll(".pg-ai-confirm")) el.remove(); };
  function unloadLlm() {
    llmGenSeq++; llmGenerating = false; clearPendingConfirmCards();
    if (llmRpc) { llmRpc.terminate(); llmRpc = null; }
    llmLoaded = false;
    aiStatus.textContent = "AlienAI Mini-GPT (2L RoPE SwiGLU, INT8 q8_row, 153 KiB) -- Unloaded";
    aiLoadBtn.classList.remove("pg-hidden"); aiUnloadBtn.classList.add("pg-hidden");
    aiSendBtn.disabled = true; aiStopBtn.classList.add("pg-hidden");
  }

  aiLoadBtn.addEventListener("click", async () => {
    aiLoadBtn.disabled = true;
    try {
      aiStatus.textContent = "Downloading & SHA-256 verifying Mini-GPT INT8 pack (153 KiB)...";
      const pk = await packs.loadPack("alienpic_agent_llm_q8", { optional: true });
      llmRpc = makeWorkerRpc(new Worker(createTrustedWorkerUrl("./playground_llm_worker.mjs", import.meta.url), { type: "module" }));
      const ir = await llmRpc.call({ type: "INIT", wasmUrl: meta("ap-llm-wasm") || "./alienpic_llm.wasm", packBytes: pk.bytes, packB64: bytesToBase64(pk.bytes) });
      if (!ir.ok) throw new Error(ir.error || "LLM init failed");
      llmLoaded = true;
      aiStatus.textContent = `AlienAI Mini-GPT Ready (2L d=64, vocab=${ir.data?.vocab_size}, q8_row, CRC32C verified)`;
      aiLoadBtn.classList.add("pg-hidden"); aiUnloadBtn.classList.remove("pg-hidden"); aiSendBtn.disabled = false;
      osUi?.refresh(); appendAiMsg("AlienAI Mini-GPT loaded inside dedicated unloadable Web Worker (dom:alienai, strictly read-only).");
    } catch (e) { aiStatus.textContent = `Failed to load AlienAI: ${e?.message || e}`; unloadLlm(); }
    finally { aiLoadBtn.disabled = false; }
  });
  aiUnloadBtn.addEventListener("click", () => { unloadLlm(); appendAiMsg("Mini-GPT Worker terminated and Wasm heap freed."); });
  aiStopBtn.addEventListener("click", () => { llmGenSeq++; llmGenerating = false; clearPendingConfirmCards(); aiStopBtn.classList.add("pg-hidden"); aiSendBtn.disabled = !llmLoaded; appendAiMsg("Generation cancelled (no tool actions executed)."); });

  async function executeAgentReadOnly(validated) {
    const { action: a, normalizedArgs: args } = validated;
    if (a === "filter_world") {
      const g = osHost.checkDbRead("agent_filter_world", "alienai");
      if (!g.ok) { appendAiMsg(`AlienOS denied alienai filter_world: ${g.error}`); return; }
      const plan = pgCoreCall("app_agent_ro_plan", { action: a, args });
      const r = await host?.pushFeedToVm?.(plan.query, {
        callerDomain: "alienai", beforeCommit: () => osHost.checkDbRead("agent_filter_world_commit", "alienai"),
        onCommit: () => host?.syncWorldFilterToVm?.(plan.worldIdx),
      });
      if (!r || r.status !== 200) appendAiMsg(`AlienOS denied alienai feed read: ${r?.body || "unavailable"}`);
      else appendAiMsg(r.applied ? `Executed read-only tool: ${validated.summary}` : `Superseded read-only tool (newer feed refresh won): ${validated.summary}`);
    } else if (a === "query_warehouse_preset") {
      if (!whReady) { appendAiMsg("Warehouse Worker still booting..."); return; }
      switchInsp("wh");
      try {
        const res = await whClient.queryAql(WAREHOUSE_PRESETS[args.preset] || WAREHOUSE_PRESETS.funnel, { callerDomain: "alienai" });
        const dg = osHost.checkDwRead("agent_wh_display", "alienai");
        if (!dg.ok) { appendAiMsg(`AlienOS denied alienai Warehouse display: ${dg.error}`); return; }
        renderTableInto(whOut, res);
        appendAiMsg(res.ok ? `Executed read-only tool (dom:alienai): ${validated.summary} (${(res.rows || []).length} rows)` : `Warehouse tool error: ${res.error}`);
      } catch (e) { appendAiMsg(`AlienOS denied alienai Warehouse query: ${e?.message || e}`); }
    } else if (a === "query_db_preset") {
      switchInsp("db");
      const r = await engine.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: DB_PRESETS[args.preset] || DB_PRESETS.summary }), callerDomain: "alienai" });
      const dg = osHost.checkDbRead("agent_db_display", "alienai");
      if (!dg.ok) { appendAiMsg(`AlienOS denied alienai DB display: ${dg.error}`); return; }
      let parsed; try { parsed = JSON.parse(r.body); } catch { parsed = { ok: false, error: r.body || `HTTP ${r.status}` }; }
      renderTableInto(sqlOut, parsed);
      appendAiMsg(parsed.ok ? `Executed read-only tool (dom:alienai): ${validated.summary} (${parsed.affected} row(s))` : `AlienOS / AlienDB denied alienai query: ${parsed.error}`);
    } else if (a === "inspect_ml") {
      const g = osHost.checkMlRead("agent_inspect_ml", "alienai");
      if (!g.ok) { appendAiMsg(`AlienOS denied alienai ML inspect: ${g.error}`); return; }
      switchTab("ml"); switchInsp("ml"); appendAiMsg(`Executed read-only tool: ${validated.summary}`);
    } else if (a === "set_ml_rank") {
      const mg = osHost.checkMlRead("agent_set_ml_rank", "alienai"), dg = osHost.checkDbRead("agent_set_ml_rank_feed", "alienai");
      if (!mg.ok) { appendAiMsg(`AlienOS denied alienai ML rank: ${mg.error}`); return; }
      if (!dg.ok) { appendAiMsg(`AlienOS denied alienai feed read for ML rank: ${dg.error}`); return; }
      const r = await host?.pushFeedToVm?.(undefined, {
        callerDomain: "alienai", rankMode: args.mode,
        beforeCommit: () => { const m = osHost.checkMlRead("agent_set_ml_rank_commit", "alienai"); return m.ok ? osHost.checkDbRead("agent_set_ml_rank_db_commit", "alienai") : m; },
        onCommit: () => { mlRankMode = args.mode; updateMlPill(); },
      });
      if (!r || r.status !== 200) appendAiMsg(`AlienOS denied alienai ML rank refresh: ${r?.body || "unavailable"}`);
      else appendAiMsg(r.applied ? `Executed read-only tool (dom:alienai): ${validated.summary}` : `Superseded ML rank refresh (newer feed refresh won): ${validated.summary}`);
    }
  }

  function renderConfirmCard(validated, genId) {
    const tok = engine.createPendingConfirmToken({
      action: validated.action, normalizedArgs: validated.normalizedArgs, llmGenId: genId,
      aiGen: osHost.getDomainGen("alienai"), uiGen: osHost.getDomainGen("alienpic-ui"), osBootId: osHost.getBootId(),
    });
    const card = mkEl(doc, "div", "pg-ai-confirm"), btns = mkEl(doc, "div", "pg-ai-confirm-btns");
    const okBtn = mkEl(doc, "button", "pg-btn pg-btn-sm pg-btn-primary", "Confirm"); okBtn.type = "button";
    const cancelBtn = mkEl(doc, "button", "pg-btn pg-btn-sm", "Cancel"); cancelBtn.type = "button";
    btns.append(okBtn, cancelBtn);
    card.append(mkEl(doc, "span", "", `Confirm mutating tool: ${validated.summary} (${JSON.stringify(validated.normalizedArgs)})`), btns);
    okBtn.addEventListener("click", async () => {
      okBtn.disabled = cancelBtn.disabled = true;
      try {
        if (!llmLoaded || genId !== llmGenSeq) { appendAiMsg("Confirmation rejected: AlienAI session changed or was unloaded."); return; }
        if (validated.action === "like_post") {
          const res = await engine.executeConfirmedLike(tok.nonce, { postId: validated.normalizedArgs.post_id, llmGenId: llmGenSeq, liveAiGen: osHost.getDomainGen("alienai"), liveLlmGenId: llmGenSeq });
          if (!res.ok) appendAiMsg(`Confirmation rejected: ${res.error}`);
          else { await host?.pushFeedToVm?.(); appendAiMsg(`Confirmed & committed like_post #${validated.normalizedArgs.post_id} via AlienOS one-shot cap (HTTP ${res.response.status}, tx=#${res.response.txId})`); }
        } else if (validated.action === "draft_caption") {
          if (!uploadComposer) { appendAiMsg("Confirmation rejected: upload composer is not mounted."); return; }
          const check = engine.executeConfirmedDraft(tok.nonce, { world: validated.normalizedArgs.world, caption: validated.normalizedArgs.caption, llmGenId: llmGenSeq, liveAiGen: osHost.getDomainGen("alienai"), liveUiGen: osHost.getDomainGen("alienpic-ui") });
          if (!check.ok) appendAiMsg(`Confirmation rejected: ${check.error}`);
          else { uploadComposer.prefill(validated.normalizedArgs.world, validated.normalizedArgs.caption); appendAiMsg(`Confirmed draft_caption via one-shot o_ui cap for ${validated.normalizedArgs.world}: "${validated.normalizedArgs.caption}"`); }
        }
      } catch (err) { appendAiMsg(`Confirmation failed: ${String(err?.message || err)}`); }
      finally { card.remove(); }
    });
    cancelBtn.addEventListener("click", () => { engine.cancelConfirmToken(tok.nonce); card.remove(); appendAiMsg(`Cancelled mutating tool: ${validated.action}`); });
    aiLog.prepend(card);
  }

  async function askAlienAi() {
    const q = aiInput.value.trim();
    if (!q || !llmLoaded || !llmRpc || llmGenerating) return;
    aiInput.value = ""; clearPendingConfirmCards();
    const genId = ++llmGenSeq; llmGenerating = true; aiSendBtn.disabled = true; aiStopBtn.classList.remove("pg-hidden");
    try {
      const r = await llmRpc.call({ type: "GENERATE", llmGenId: genId, prompt: q, maxNewTokens: 32, temperature: 0.0 });
      if (genId !== llmGenSeq) return;
      appendAiMsg(`Q: "${q}" -> [${r.status}, ${r.ms.toFixed(0)} ms, ${r.tok_per_sec.toFixed(0)} tok/s] ${r.text}`);
      const v = validateAgentToolCall(r.parsedTool, { status: r.status, framedReadOnly: framed });
      if (!v.ok) appendAiMsg(`Guard: ${v.error}`);
      else if (v.kind === "unknown") appendAiMsg(v.summary);
      else if (v.kind === "readonly") await executeAgentReadOnly(v);
      else if (v.kind === "mutating") renderConfirmCard(v, genId);
    } catch (e) { if (genId === llmGenSeq) appendAiMsg(`AlienAI error: ${e?.message || e}`); }
    finally { if (genId === llmGenSeq) { llmGenerating = false; aiSendBtn.disabled = !llmLoaded; aiStopBtn.classList.add("pg-hidden"); } }
  }

  aiSendBtn.addEventListener("click", askAlienAi);
  aiInput.addEventListener("keydown", (ev) => { if (ev.key === "Enter") { ev.preventDefault(); askAlienAi(); } });
  $("pg-ai-toggle-btn").addEventListener("click", () => switchInsp("ai"));
  $("pg-run-btn").addEventListener("click", () => applyActiveTab(editor.getValue()));
  $("pg-revert-tab-btn").addEventListener("click", () => {
    if (framed) { setStatus("err", "Revert disabled in framed read-only preview."); return; }
    tabRev[activeTab]++; files[activeTab] = presets.default[activeTab]; editor.setValue(files[activeTab], "aln"); applyActiveTab(files[activeTab], activeTab);
  });
  $("pg-reset-db-btn").addEventListener("click", async () => {
    if (framed) { setStatus("err", "Reset disabled in framed read-only preview."); return; }
    renderDbCards(await engine.resetDb());
    if (whReady) { whSummary = await whClient.resetDeltas(); renderWhSummary(whSummary); }
    await packs.clearCache(); await host?.pushFeedToVm?.(); await refreshSsr(24);
    setStatus("ok", "Reset complete (AlienDB seeded, Warehouse epoch bumped, pack cache cleared)");
  });

  function setPlatform(os) {
    const mode = os === "android" ? "android" : "ios";
    if ($("pg-phone-shell")) $("pg-phone-shell").dataset.amPlatform = mode;
    if ($("app")) $("app").dataset.amPlatform = mode;
    for (const b of doc.querySelectorAll(".pg-os-btn")) { const on = b.dataset.os === mode; b.classList.toggle("pg-os-active", on); b.setAttribute("aria-pressed", on ? "true" : "false"); }
    host?.viewport();
  }
  for (const b of doc.querySelectorAll(".pg-os-btn")) b.addEventListener("click", () => setPlatform(b.dataset.os));
  $("pg-viewport-btn").addEventListener("click", (ev) => { const full = $("pg-phone-shell").classList.toggle("pg-shell-full"); ev.target.textContent = full ? "Phone Frame" : "Full Width"; host?.viewport(); });
  $("pg-ssr-refresh-btn").addEventListener("click", () => refreshSsr(lastSsrPostId));
  $("pg-test-route-btn").addEventListener("click", async () => {
    const raw = $("pg-test-path").value.trim() || "/api/stats", qpos = raw.indexOf("?");
    const r = await engine.request({ method: "GET", path: qpos >= 0 ? raw.slice(0, qpos) : raw, query: qpos >= 0 ? raw.slice(qpos + 1) : "" });
    switchInsp("net");
    let pretty = r.body; try { pretty = JSON.stringify(JSON.parse(r.body), null, 2); } catch { /* html */ }
    netDetail.textContent = `GET ${raw}  [${r.status}]  route=${r.route}  (${r.ms.toFixed(1)} ms)\n\n${pretty}`;
  });
  $("pg-preset").addEventListener("change", async (ev) => {
    if (framed) { setStatus("err", "Presets are disabled in framed read-only preview."); return; }
    const p = presets[ev.target.value]; if (!p) return;
    editor.cancelPending();
    for (const k of ["ui", "backend", "aql", "wh", "ml"]) { tabRev[k]++; files[k] = p[k]; }
    engine.setBackendSrc(files.backend);
    if (p.mlMode) { mlRankMode = p.mlMode; updateMlPill(); }
    if (files.ui !== lastAppliedUiSrc) { const nextUi = files.ui; applyChain = applyChain.then(() => applyUiSource(nextUi)); await applyChain; }
    switchTab(p.tab, { saveCurrent: false }); await applyActiveTab(files[p.tab], p.tab);
    if (p.tab === "ui" || p.mlMode) await host?.pushFeedToVm?.();
    else if (p.testPath) { $("pg-test-path").value = p.testPath; $("pg-test-route-btn").click(); }
  });

  async function handleCrashDomain(dom) {
    if (dom === "aliendb") {
      const r = await osHost.crashDomain("aliendb", async ({ phase }) => {
        if (phase === "crash") engine.invalidateConfirmTokens();
        else if (phase === "recover") await engine.crashAndRespawnBackend({ onReloadBackendSrc: () => { const vr = osHost.vfsRead("workbench", "/apps/alienpic/backend.aln"); return vr.ok ? vr.content : files.backend; } });
      });
      if (r.ok) { await host?.pushFeedToVm?.(); await refreshSsr(lastSsrPostId); }
      return r;
    }
    if (dom === "aliendw") {
      const r = await osHost.crashDomain("aliendw", async ({ phase }) => { if (phase === "crash" && whReady) await whClient.forceCrashAndRespawn(); });
      if (r.ok && whReady) { whSummary = await whClient.summaryFast(); renderWhSummary(whSummary); }
      return r;
    }
    if (dom === "alienml") {
      let stagedRpc = null, stagedBootId = 0;
      const r = await osHost.crashDomain("alienml", async ({ phase, newGen }) => {
        if (phase === "crash") {
          mlReady = false; mlLastEval = null; mlTrainHistory = [];
          mlMetricsEl.textContent = "Alien-ML domain crashed; respawning replacement checkpoint...";
          mlChart.replaceChildren(); mlLog.textContent = "";
          if (mlRpc) { mlRpc.terminate(); mlRpc = null; }
          if (mlPendingRpc) { mlPendingRpc.terminate(); mlPendingRpc = null; }
          if (mlRankMode !== "off") host?.pushFeedToVm?.().catch(() => {});
        } else if (phase === "recover" && mlLastPackB64) {
          stagedBootId = osHost.getBootId();
          const recRpc = makeWorkerRpc(new Worker(createTrustedWorkerUrl("./playground_ml_worker.mjs", import.meta.url), { type: "module" }));
          stagedRpc = recRpc; mlPendingRpc = recRpc;
          try {
            const ir = await recRpc.call({ type: "INIT", wasmUrl: meta("ap-ml-wasm") || "./alienpic_ml.wasm", packB64: mlLastPackB64, bootId: stagedBootId, workerGen: newGen });
            if (!ir?.ok) { recRpc.terminate(); stagedRpc = null; throw new Error(ir?.error || "ML replacement worker INIT failed"); }
          } finally { if (mlPendingRpc === recRpc) mlPendingRpc = null; }
        }
      });
      if (r.ok && stagedRpc && mlLastPackB64 && osHost.getBootId() === stagedBootId) {
        const g = osHost.checkMlRead("respawn_eval");
        if (osHost.getBootId() !== stagedBootId || osHost.getDomainGen("alienml") !== r.newGen) { stagedRpc.terminate(); return { ok: false, error: "ERR_REBOOTED: OS boot or domain gen changed before publishing ML worker" }; }
        if (mlRpc && mlRpc !== stagedRpc) mlRpc.terminate();
        const publishedRpc = stagedRpc; mlRpc = publishedRpc; mlReady = true;
        const ckptRev = ++activeCheckpointRev, catRev = whClient.getState().catalogRev;
        if (!g.ok) mlMetricsEl.textContent = `Alien-ML respawned (eval hidden: ${g.error})`;
        else evalAndDisplayMl({ rpc: publishedRpc, packB64: mlLastPackB64, bootId: stagedBootId, wGen: r.newGen, ckptRev, catRev, rows: cachedMlSplitCatalogRev === catRev ? cachedMlSplit?.val : null, prefix: "Alien-ML respawned", seedHistory: true, preGate: g }).catch(() => {});
        if (mlRpc !== publishedRpc || osHost.getBootId() !== stagedBootId || osHost.getDomainGen("alienml") !== r.newGen) {
          return { ok: false, error: "ERR_REBOOTED: OS boot or ML domain changed during respawn publication" };
        }
        if (mlRankMode !== "off") host?.pushFeedToVm?.().catch(() => {});
        return r;
      }
      if (stagedRpc) { stagedRpc.terminate(); if (r.ok) return { ok: false, error: "ERR_REBOOTED: replacement ML worker discarded after boot change" }; }
      return r;
    }
    if (dom === "alienai") return osHost.crashDomain("alienai", async ({ phase }) => { if (phase === "crash") unloadLlm(); });
    if (dom === "alienpic-ui") return osHost.crashDomain("alienpic-ui", async ({ phase }) => { if (phase === "crash") { host?.destroy(); host = null; mount.replaceChildren(); } else if (phase === "recover") await mountVm(currentAmbc); });
    return osHost.crashDomain(dom);
  }

  osUi = createAlienOsUi({
    doc, osHost, framedReadOnly: framed, onWorkspaceMode: () => host?.viewport(),
    onOpenVfsFile: (vfsPath) => {
      const r = osHost.vfsRead("workbench", vfsPath);
      if (!r.ok) { setStatus("err", `VFS read failed: ${r.error}`); return; }
      const targetTab = pgCoreCall("app_vfs_tab", { path: vfsPath }).tab;
      if (targetTab) {
        if (targetTab !== activeTab) { const cur = editor.getValue(); if (cur !== files[activeTab]) { tabRev[activeTab]++; files[activeTab] = cur; } }
        tabRev[targetTab]++; files[targetTab] = r.content; switchTab(targetTab, { saveCurrent: false });
      }
      setStatus("ok", `Opened ${vfsPath} from AlienOS canonical VFS`);
    },
    onCrashDomain: handleCrashDomain, onRevokeObj: (oid) => osHost.revokeObj(oid),
    onRevokeSlot: (cid) => osHost.revokeSlot(cid), onRestoreDefaults: () => osHost.restoreDefaults(),
    onRebootOs: () => osHost.rebootOs(), onShellCommand: (cmd) => osHost.execShellCommand(cmd),
  });
  osUi.appendTerminalLine("", "AlienOS microkernel booted in WebAssembly (10 isolated domains, capability-gated). Type 'help' or click a proof scenario.");
  osUi.refresh();

  async function createSharePermalink() {
    files[activeTab] = editor.getValue();
    const { snap } = pgCoreCall("app_share_diff", { tab: activeTab, ws: $("pg-root")?.dataset?.osMode || "playground", cur: files[activeTab], def: presets.default[activeTab] });
    const hash = await encodeShareHash(snap);
    const fullUrl = `${win.location ? `${win.location.origin}${win.location.pathname}${win.location.search}` : ""}${hash}`;
    if (!framed && win.history?.replaceState) try { win.history.replaceState(null, "", hash); } catch { /* ignore */ }
    let copied = false;
    try { if (win.navigator?.clipboard?.writeText) { await win.navigator.clipboard.writeText(fullUrl); copied = true; } } catch { /* ignore */ }
    setStatus("ok", copied ? `Copied zero-server share link (${hash.length} chars) to clipboard`
      : framed ? `Share link generated (${hash.length} chars) in framed read-only mode` : `Share link ready (${hash.length} chars) in URL fragment`);
    return fullUrl;
  }
  $("pg-share-btn")?.addEventListener("click", () => { createSharePermalink().catch((e) => setStatus("err", `Share link failed: ${e?.message || e}`)); });
  doc.addEventListener("keydown", (ev) => {
    if ((ev.ctrlKey || ev.metaKey) && ev.key === "Enter" && !["pg-ai-input", "pg-os-term-input", "pg-textarea"].includes(ev.target?.id)) {
      ev.preventDefault(); applyActiveTab(editor.getValue());
    }
  });

  if (win.location?.hash && (win.location.hash.startsWith("#pg1=") || win.location.hash.startsWith("#pg1z="))) {
    try {
      const shared = await decodeShareHash(win.location.hash);
      if (shared) {
        for (const k of ["ui", "backend", "aql", "wh", "ml"]) if (typeof shared[k] === "string") files[k] = shared[k];
        editor.setValue(files[activeTab], "aln");
        if (shared.ws) {
          if ($("pg-root")) $("pg-root").dataset.osMode = shared.ws;
          for (const b of doc.querySelectorAll(".pg-ws-mode-btn")) { const on = b.dataset.wsMode === shared.ws; b.classList.toggle("pg-ws-active", on); b.setAttribute("aria-pressed", on ? "true" : "false"); }
          host?.viewport();
        }
        if (shared.tab) { switchTab(shared.tab); if (shared.tab === "aql") switchInsp("db"); else if (shared.tab === "wh") switchInsp("wh"); else if (shared.tab === "ml") switchInsp("ml"); }
        setStatus("ok", "Loaded shared workspace link (review code and click Run)");
      }
    } catch (e) { setStatus("err", `Ignored invalid shared link: ${e?.message || e}`); }
  }

  win.__alienPicPlayground = { engine, whClient, packs, osHost, osUi, crashDomain: handleCrashDomain, getHost: () => host, applyActiveTab, switchTab, switchInsp, setTheme, setPlatform, createSharePermalink, encodeShareHash, decodeShareHash };
}

if (typeof document !== "undefined" && meta("ap-vm-wasm")) bootPlayground().catch((e) => console.error("playground boot failed", e));
