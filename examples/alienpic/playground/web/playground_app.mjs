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
import { buildTree, pgCoreCall, pgRunScript } from "./playground_core_bridge.mjs";
import {
  buildMultipartBody, createLiveAlienPicHost, packFeedItemEvent,
  renderFunnelChartSvg, renderMlCurveSvg,
} from "./playground_live_host.mjs";

export { packFeedItemEvent, buildMultipartBody, renderFunnelChartSvg, renderMlCurveSvg, createLiveAlienPicHost };

const meta = (n) => document.querySelector(`meta[name="${n}"]`)?.content || "";
const fetchBytes = async (u) => { const r = await fetch(u); if (!r.ok) throw new Error(`HTTP ${r.status} fetching ${u}`); return new Uint8Array(await r.arrayBuffer()); };
const fetchText = async (u) => { const r = await fetch(u); if (!r.ok) throw new Error(`HTTP ${r.status} fetching ${u}`); return r.text(); };
const prettyJson = (s) => { try { return JSON.stringify(JSON.parse(s), null, 2); } catch { return s; } };

function makeWorkerRpc(worker) {
  let nextId = 1, closed = false;
  const inflight = new Map();
  const rejectAll = (msg) => { for (const [, p] of inflight) p.reject(new Error(msg)); inflight.clear(); };
  worker.onmessage = (ev) => { const m = ev.data || {}, p = inflight.get(m.id); if (p) { inflight.delete(m.id); p.resolve(m); } };
  worker.onerror = (err) => { closed = true; rejectAll(err?.message || "Worker error"); };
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
    terminate() { closed = true; rejectAll("Worker terminated"); worker.terminate(); },
  };
}

const runAppScript = (name, args, steps, live) => pgRunScript("app_script", name, args, steps, live);

function createUiRenderers(ctx) {
  const { doc, $, framed } = ctx;
  const statusDot = $("pg-status-dot"), statusText = $("pg-status-text"), statusMetrics = $("pg-status-metrics");
  const errBanner = $("pg-error-banner"), netList = $("pg-net-list"), netDetail = $("pg-net-detail"), dbCards = $("pg-db-cards");
  const setStatus = (kind, msg0, metrics = "") => {
    const msg = kind === "err" && ctx.editor ? ctx.editor.mapDiag(msg0, ctx.diagSnap) : msg0;
    statusDot.className = `pg-status-dot pg-dot-${kind}`; statusText.textContent = msg;
    if (metrics !== undefined) statusMetrics.textContent = metrics;
    errBanner.textContent = kind === "err" ? msg : ""; errBanner.classList.toggle("pg-hidden", kind !== "err");
  };
  const denyFramed = (msg) => { if (!framed) return false; setStatus("err", `${msg} disabled in framed read-only preview.`); return true; };
  const syncBtns = (sel, key, val, cls, aria = null) => {
    for (const b of doc.querySelectorAll(sel)) { const on = b.dataset[key] === val; b.classList.toggle(cls, on); if (aria) b.setAttribute(aria, on ? "true" : "false"); }
  };
  const renderTableInto = (target, parsed) => {
    const { kids = [] } = pgCoreCall("app_table_tree", { parsed }, 262144);
    target.replaceChildren(...kids.map((n) => buildTree(doc, n)));
  };
  function renderDbCards(stats) {
    if (!stats || !ctx.engine) return;
    const st = ctx.engine.getStorageStats(), req = { stats, ckptBytes: st.ckptBytes, walBytes: st.walBytes };
    dbCards.replaceChildren(...(pgCoreCall("app_db_cards", req).kids || []).map((n) => buildTree(doc, n)));
  }
  function recordNet(entry) {
    const nm = pgCoreCall("app_net_row", { method: entry.method, path: entry.path, status: entry.status | 0, route: entry.route || "", txId: entry.txId | 0, ms: entry.ms });
    const row = buildTree(doc, nm.row);
    row.addEventListener("click", () => { netDetail.textContent = `${nm.detailHeader}\n\n${prettyJson(entry.body)}`; });
    netList.prepend(row); while (netList.children.length > 40) netList.lastChild.remove();
    if (entry.stats) renderDbCards(entry.stats);
  }
  const renderWhSummary = (sum) => {
    if (!sum) return;
    const st = ctx.whClient.getState();
    $("pg-wh-stats").textContent = pgCoreCall("app_wh_stats_line", { sum, deltaCount: st.deltaCount, resetEpoch: st.resetEpoch }).text;
    renderFunnelChartSvg(doc, $("pg-wh-chart"), sum.funnel || []);
  };
  return { setStatus, denyFramed, syncBtns, renderTableInto, renderDbCards, recordNet, renderWhSummary };
}

function createMlManager(ctx) {
  const { doc, $, ui } = ctx, mlMetricsEl = $("pg-ml-metrics"), mlChart = $("pg-ml-chart"), mlLog = $("pg-ml-log");
  const mlRankSelect = $("pg-ml-rank-select"), mlRankPill = $("pg-ml-rank-pill");
  const withMlCheckpointLock = (fn) => { const r = ctx.mlCheckpointLock.then(fn, fn); ctx.mlCheckpointLock = r.catch(() => {}); return r; };
  const renderMlEval = (ev) => { if (!ev) return; mlMetricsEl.textContent = pgCoreCall("app_ml_eval_line", { ev }).text; renderMlCurveSvg(doc, mlChart, ctx.mlTrainHistory, ev.base_eng_auc || 0.58); };
  const updateMlPill = () => { mlRankSelect.value = ctx.mlRankMode; mlRankPill.textContent = ctx.mlRankMode === "off" ? "ML Rank: Off" : `ML Rank: ${ctx.mlRankMode}`; mlRankPill.classList.toggle("pg-ml-pill-on", ctx.mlRankMode !== "off"); };

  function evalAndDisplayMl({ rpc, packB64, bootId, wGen, ckptRev, catRev, rows, prefix, seedHistory = false,
    preGate = null, onDone = null }) { // Pure-Alien pg_app_script "ml_eval": publish only while still live
    const live = () => ({ same: ctx.activeCheckpointRev === ckptRev && ctx.mlRpc === rpc
      && ctx.osHost.getBootId() === bootId && ctx.osHost.getDomainGen("alienml") === wGen
      && ctx.whClient.getState().catalogRev === catRev });
    const args = { prefix, seed: Boolean(seedHistory), rows: rows?.length || 0, preGate };
    let ev = null; // the worker reply object is kept in JS (onDone prints it verbatim)
    return runAppScript("ml_eval", args, { ...uiSteps,
      rpc: async (p) => {
        ev = await rpc.call({ ...p, packB64, expectBootId: bootId, expectWorkerGen: wGen, rows }).catch(() => null);
        return ev;
      },
      done: () => onDone?.(ev) }, live);
  }
  async function spawnMlWorker(packB64, bootId, wGen) {
    const rpc = makeWorkerRpc(new Worker(createTrustedWorkerUrl("./playground_ml_worker.mjs", import.meta.url), { type: "module" }));
    ctx.mlPendingRpc = rpc;
    try {
      const ir = await rpc.call({ type: "INIT", wasmUrl: meta("ap-ml-wasm") || "./alienpic_ml.wasm", packB64, bootId, workerGen: wGen });
      if (!ir?.ok) { rpc.terminate(); return { ok: false, error: ir?.error || "ML worker INIT failed" }; }
      return { ok: true, rpc };
    } catch (e) { rpc.terminate(); return { ok: false, error: String(e?.message || e) }; }
    finally { if (ctx.mlPendingRpc === rpc) ctx.mlPendingRpc = null; }
  }
  function resetMlState(bannerText) {
    ctx.mlReady = false; ctx.mlLastEval = null; ctx.mlTrainHistory = [];
    mlMetricsEl.textContent = bannerText; mlChart.replaceChildren(); mlLog.textContent = "";
    if (ctx.mlRpc) { ctx.mlRpc.terminate(); ctx.mlRpc = null; }
    if (ctx.mlPendingRpc) { ctx.mlPendingRpc.terminate(); ctx.mlPendingRpc = null; }
    if (ctx.mlRankMode !== "off") ctx.host?.pushFeedToVm?.().catch(() => {});
  }
  async function ensureSplit(maxTr, maxVa) {
    const rev = ctx.whClient.getState().catalogRev;
    if (!ctx.cachedMlSplit || ctx.cachedMlSplitCatalogRev !== rev || ctx.cachedMlSplitMaxTrain !== maxTr || ctx.cachedMlSplitMaxVal !== maxVa) {
      ctx.cachedMlSplit = await ctx.whClient.extractMlSplit({ maxTrain: maxTr, maxVal: maxVa });
      ctx.cachedMlSplitCatalogRev = rev; ctx.cachedMlSplitMaxTrain = maxTr; ctx.cachedMlSplitMaxVal = maxVa;
    }
    return { split: ctx.cachedMlSplit, catRev: rev };
  }
  async function rankFeedCandidates(posts, _feedData, callerDomain = "alienpic-ui", modeOverride = null) {
    const effMode = modeOverride !== null ? modeOverride : ctx.mlRankMode;
    if (effMode === "off" || !ctx.mlReady || !ctx.mlRpc || !ctx.mlLastPackB64 || !posts.length) return null;
    const g1 = ctx.osHost.checkMlRead("score_online", callerDomain); if (!g1.ok) return { denied: true, error: g1.error || "ERR_CAP_DENIED" };
    const cands = await ctx.engine.getFeedCandidates({ callerDomain }); if (!cands.ok || !cands.posts?.length) return null;
    const g2 = ctx.osHost.checkMlRead("score_online_exec", callerDomain); if (!g2.ok) return { denied: true, error: g2.error || "ERR_CAP_DENIED" };
    if (!ctx.mlReady || !ctx.mlRpc || !ctx.mlLastPackB64) return null;
    const byId = new Set(posts.map((p) => p.id)), scoringPosts = cands.posts.filter((c) => byId.has(c.id));
    if (!scoringPosts.length) return null;
    const scoreRpc = ctx.mlRpc, scoreCkptRev = ctx.activeCheckpointRev;
    const res = await scoreRpc.call({ type: "SCORE_ONLINE", packB64: ctx.mlLastPackB64, mode: effMode, explorerWorld: "Europa", nowUnix: cands.now_unix || Math.floor(Date.now() / 1000), posts: scoringPosts });
    const g3 = ctx.osHost.checkMlRead("score_online_display", callerDomain); if (!g3.ok) return { denied: true, error: g3.error || "ERR_CAP_DENIED" };
    if (!ctx.mlReady || ctx.mlRpc !== scoreRpc || ctx.activeCheckpointRev !== scoreCkptRev || !res.ok || !res.data?.scores) return null;
    const ranked = pgCoreCall("app_rank_posts", { posts, scores: res.data.scores }, 262144);
    const scoreMap = new Map(Object.entries(ranked.scoreMap || {}).map(([k, v]) => [Number(k), Number(v)]));
    return {
      posts: ranked.posts, scoreMap,
      validateCommit: () => {
        const g = ctx.osHost.checkMlRead("score_online_commit", callerDomain);
        if (!g.ok) return { ok: false, denied: true, error: g.error || "ERR_CAP_DENIED" };
        if (!ctx.mlReady || ctx.mlRpc !== scoreRpc || ctx.activeCheckpointRev !== scoreCkptRev) return { ok: false, denied: false, error: "stale scoring checkpoint" };
        return { ok: true };
      },
    };
  }
  const uiSteps = { // shared Pure-Alien pg_app_script ML UI host steps
    gate: (kind, label) => ({ MlRead: ctx.osHost.checkMlRead, MlWrite: ctx.osHost.checkMlWrite })[kind](label),
    log: (t) => { mlLog.textContent = t; }, status: (kind, msg) => ui.setStatus(kind, msg),
    metrics: (t, chart, reset) => { // reset: drop the published eval/history and clear the chart before the banner
      if (reset) { ctx.mlLastEval = null; ctx.mlTrainHistory = []; mlChart.replaceChildren(); }
      mlMetricsEl.textContent = t; if (chart && !reset) mlChart.replaceChildren();
    },
    eval: (hist, ev) => {
      if (hist) ctx.mlTrainHistory = hist;
      if (ev) ctx.mlLastEval = ev;
      renderMlEval(ctx.mlLastEval);
    },
    push: () => { if (ctx.mlRankMode !== "off") ctx.host?.pushFeedToVm?.().catch(() => {}); },
  };
  return { withMlCheckpointLock, renderMlEval, updateMlPill, evalAndDisplayMl, spawnMlWorker, resetMlState, ensureSplit,
    rankFeedCandidates, uiSteps };
}

function bindMlAndWhControls(ctx) {
  const { doc, $, ui, ml } = ctx, mlMetricsEl = $("pg-ml-metrics"), mlChart = $("pg-ml-chart"), mlLog = $("pg-ml-log"), mlRankSelect = $("pg-ml-rank-select");
  $("pg-wh-dl50k-btn").addEventListener("click", async (ev) => {
    if (ui.denyFramed("Optional pack downloads")) return;
    const pre = ctx.osHost.checkDwWrite("wh_dl_50k_preflight"); if (!pre.ok) { ui.setStatus("err", `AlienOS denied 50K Warehouse pack load: ${pre.error}`); return; }
    const btn = ev.currentTarget; btn.disabled = true;
    try {
      ui.setStatus("busy", "Downloading & SHA-256 verifying 50K AlienDW packs (692 KiB)...");
      const gate = () => { const g = ctx.osHost.checkDwWrite("wh_dl_50k_cache"); if (!g.ok) throw new Error(g.error || "ERR_CAP_DENIED"); };
      const [a10k, e40k] = await Promise.all([ctx.packs.loadPack("account_events_10k", { optional: true, preCacheCheck: gate }), ctx.packs.loadPack("engagement_events_40k", { optional: true, preCacheCheck: gate })]);
      ctx.whSummary = await ctx.whClient.loadPacks({ accountBytes: a10k.bytes, engagementBytes: e40k.bytes }); ui.renderWhSummary(ctx.whSummary);
      await ml.ensureSplit(480, 160); btn.textContent = "50K Pack Active";
      ui.setStatus("ok", `Loaded 50K AlienDW pack (${ctx.whSummary.engagement_rows} engagement + ${ctx.whSummary.account_rows} account rows, SHA-256 verified)`);
    } catch (e) { btn.disabled = false; ui.setStatus("err", `50K pack download failed: ${e?.message || e}`); }
  });
  $("pg-wh-import-input").addEventListener("change", async (ev) => {
    const f = ev.target.files?.[0]; ev.target.value = ""; if (!f || ui.denyFramed("Local ALNDW1 imports")) return;
    const pre = ctx.osHost.checkDwWrite("wh_import_preflight"); if (!pre.ok) { ui.setStatus("err", `AlienOS denied ALNDW1 import: ${pre.error}`); return; }
    try {
      ui.setStatus("busy", `Validating local ALNDW1 pack ${f.name} (TrustUntrusted)...`);
      const { validation, summary } = await ctx.whClient.validateAndImportPack((await ctx.packs.readLocalImportFile(f, "alndw")).bytes);
      ctx.whSummary = summary; ctx.cachedMlSplit = null; ctx.cachedMlSplitCatalogRev = -1; ctx.cachedMlSplitMaxTrain = ctx.cachedMlSplitMaxVal = 0;
      ui.renderWhSummary(ctx.whSummary); ui.setStatus("ok", `Imported ${f.name} -> ${validation.table} (${validation.rows} rows, CRC32C verified)`);
    } catch (e) { ui.setStatus("err", `ALNDW1 import rejected: ${e?.message || e}`); }
  });
  $("pg-wh-reset-btn").addEventListener("click", async () => {
    if (ui.denyFramed("Reset")) return;
    ctx.whSummary = await ctx.whClient.resetDeltas(); ui.renderWhSummary(ctx.whSummary); ui.setStatus("ok", "Warehouse deltas cleared (durable resetEpoch bumped)");
  });
  mlRankSelect.addEventListener("change", async () => {
    ctx.mlRankMode = mlRankSelect.value; ml.updateMlPill(); await ctx.host?.pushFeedToVm?.();
    ui.setStatus("ok", ctx.mlRankMode === "off" ? "Live ML feed ranking turned off" : `Live AlienPic feed re-ranked via Alien-ML (${ctx.mlRankMode})`);
  });
  $("pg-ml-train-btn").addEventListener("click", async (ev) => {
    if (ui.denyFramed("Training writes")) return;
    if (!ctx.mlReady || !ctx.mlRpc || !ctx.whReady) { ui.setStatus("busy", "ML/Warehouse Workers still initializing..."); return; }
    const g0 = ctx.osHost.checkMlWrite("train_browser"); if (!g0.ok) { ui.setStatus("err", `AlienOS denied ML training: ${g0.error}`); return; }
    const rpc = ctx.mlRpc, btn = ev.currentTarget;
    let split = null, release = null;
    const live = () => ({ boot: ctx.osHost.getBootId(), gen: ctx.osHost.getDomainGen("alienml"),
      ckpt: ctx.activeCheckpointRev, cat: ctx.whClient.getState().catalogRev, same: ctx.mlRpc === rpc,
      hasEval: Boolean(ctx.mlLastEval) });
    const steps = { // Pure-Alien pg_app_script "ml_train" host steps (rows stay in JS; the flow logic runs in Alien)
      ...ml.uiSteps, rpc: (p) => rpc.call(p), rpcBg: (p) => void rpc.call(p).catch(() => {}),
      rows: (p, key, a, b) => rpc.call(key === "val" ? { ...p, rows: (split.val || []).slice(a, b) }
        : { ...p, batch: (split.train || []).slice(a, b) }),
      split: async (maxTr, maxVa) => {
        const r = await ml.ensureSplit(maxTr, maxVa); split = r.split;
        return { catRev: r.catRev, trLen: (split.train || []).length, valLen: (split.val || []).length,
          priors: JSON.stringify(split.world_priors || {}) };
      },
      lock: () => new Promise((acq, rej) => {
        ml.withMlCheckpointLock(() => new Promise((rel) => { release = rel; acq(); })).catch(rej);
      }),
      commit: (pack) => { ctx.activeCheckpointRev++; ctx.mlLastPackB64 = pack; },
      stat: () => {
        const slot = ctx.osHost.findSlot("workbench", "o_ml", 2);
        if (!slot) return { ok: false, error: "ERR_REVOKED" };
        return ctx.osHost.execAs("workbench", "fs_stat", [slot, "/dev/ml/weights"]);
      },
    };
    btn.disabled = true; ctx.tabs.switchInsp("ml");
    try {
      const modelSrc = ctx.activeTab === "ml" ? ctx.editor.getValue() : ctx.files.ml;
      const r = await runAppScript("ml_train", { modelSrc }, steps, live);
      if (!r.ok) throw new Error(r.error);
    } catch (e) {
      release?.(); release = null;
      await runAppScript("ml_train_abort", { msg: String(e?.message || e) }, steps, live);
    } finally { release?.(); btn.disabled = false; }
  });
  $("pg-ml-eval-btn").addEventListener("click", async () => {
    if (!ctx.mlReady || !ctx.mlRpc || !ctx.whReady) return;
    const g = ctx.osHost.checkMlRead("eval_split"); if (!g.ok) { ui.setStatus("err", `AlienOS denied ML eval: ${g.error}`); return; }
    const evalRpc = ctx.mlRpc, evalBootId = ctx.osHost.getBootId(), evalGen = ctx.osHost.getDomainGen("alienml"), evalCkptRev = ctx.activeCheckpointRev;
    ctx.tabs.switchInsp("ml");
    try {
      const { split, catRev } = await ml.ensureSplit(220, 130);
      const r = await ml.evalAndDisplayMl({
        rpc: evalRpc, packB64: ctx.mlLastPackB64, bootId: evalBootId, wGen: evalGen, ckptRev: evalCkptRev, catRev, rows: split.val || [], prefix: "eval_split",
        onDone: (ev) => { mlLog.textContent = JSON.stringify(ev.data, null, 2); ui.setStatus("ok", `Val Eval: Eng AUC=${ev.data.eng_auc.toFixed(3)}, Vir AUC=${ev.data.vir_auc.toFixed(3)}`, `${ev.ms.toFixed(1)} ms`); },
      });
      if (!r.ok) ui.setStatus("err", r.denied ? `AlienOS denied ML eval: ${r.error}` : r.stale ? "ML eval cancelled: checkpoint, worker, OS boot, or Warehouse catalog changed." : `ML eval failed: ${r.error || "empty split"}`);
    } catch (e) { ui.setStatus("err", `ML eval cancelled: ${e?.message || e}`); }
  });
  $("pg-ml-export-btn").addEventListener("click", () => {
    if (!ctx.mlReady || !ctx.mlRpc || !ctx.mlLastPackB64) return;
    const g = ctx.osHost.checkMlRead("export_alnm"); if (!g.ok) { ui.setStatus("err", `AlienOS denied ML export: ${g.error}`); return; }
    const bytes = base64ToBytes(ctx.mlLastPackB64), url = URL.createObjectURL(new Blob([bytes], { type: "application/octet-stream" }));
    const a = doc.createElement("a"); a.href = url; a.download = "alienpic_recsys_trained.alnm"; a.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000); ui.setStatus("ok", `Exported ${bytes.length} B ALNM1 model pack`);
  });
  $("pg-ml-import-input").addEventListener("change", async (ev) => {
    const f = ev.target.files?.[0]; ev.target.value = ""; if (!f || !ctx.mlReady || !ctx.mlRpc) return;
    let rec;
    try { const g = ctx.osHost.checkMlWrite("import_alnm"); if (!g.ok) throw new Error(g.error || "ERR_CAP_DENIED"); rec = await ctx.packs.readLocalImportFile(f, "alnm"); }
    catch (e) { ui.setStatus("err", `ALNM1 import rejected: ${e?.message || e}`); return; }
    await ml.withMlCheckpointLock(async () => {
      try {
        if (!ctx.mlReady || !ctx.mlRpc) throw new Error("Alien-ML worker not ready");
        const sg = ctx.osHost.checkMlWrite("import_stage"); if (!sg.ok) throw new Error(sg.error || "ERR_CAP_DENIED");
        const impRpc = ctx.mlRpc, impBootId = ctx.osHost.getBootId(), impGen = ctx.osHost.getDomainGen("alienml"), packB64 = bytesToBase64(rec.bytes), txBuf = rec.bytes.slice().buffer;
        const xfer = await ctx.osHost.transferLinearBuffer({
          src: "workbench", dst: "alienml", label: f.name, byteLen: txBuf.byteLength,
          onDetachPost: async (xid) => { const sr = await impRpc.call({ type: "STAGE_TRANSFER", xid, op: "VALIDATE_PACK", transferBuf: txBuf }, [txBuf]); if (!sr?.ok) throw new Error(sr?.error || "ML STAGE_TRANSFER failed"); },
          onDiscard: (xid) => impRpc.call({ type: "IPC_DISCARD", xid }), onRelease: (xid) => impRpc.call({ type: "IPC_RELEASE", xid }),
        });
        if (!xfer.result?.ok) throw new Error(xfer.result?.error || "Invalid ALNM1 pack");
        const cg = ctx.osHost.checkMlWrite("import_commit"); if (!cg.ok) throw new Error(cg.error || "ERR_CAP_DENIED");
        if (ctx.mlRpc !== impRpc || ctx.osHost.getBootId() !== impBootId || ctx.osHost.getDomainGen("alienml") !== impGen) throw new Error("Import aborted: alienml worker or OS boot changed during transfer");
        const ckptRev = ++ctx.activeCheckpointRev, catRev = ctx.whClient.getState().catalogRev;
        ctx.mlLastPackB64 = packB64; ctx.mlLastEval = null; ctx.mlTrainHistory = []; mlMetricsEl.textContent = "Imported ALNM1 checkpoint; evaluating..."; mlChart.replaceChildren(); mlLog.textContent = "";
        await ml.evalAndDisplayMl({ rpc: impRpc, packB64, bootId: impBootId, wGen: impGen, ckptRev, catRev, rows: ctx.cachedMlSplitCatalogRev === catRev ? ctx.cachedMlSplit?.val : null, prefix: "Imported ALNM1 checkpoint" });
        if (ctx.mlRankMode !== "off") ctx.host?.pushFeedToVm?.().catch(() => {});
        ui.setStatus("ok", `Imported ALNM1 weights ${f.name} via AlienOS Linear IPC (${rec.bytes.length} B, CRC32C verified)`);
      } catch (e) { ui.setStatus("err", `ALNM1 import rejected: ${e?.message || e}`); }
    });
  });
}

function createAiManager(ctx) {
  const { doc, $, framed, ui } = ctx, aiStatus = $("pg-ai-status"), aiLog = $("pg-ai-log"), aiInput = $("pg-ai-input");
  const aiLoadBtn = $("pg-ai-load-btn"), aiUnloadBtn = $("pg-ai-unload-btn"), aiSendBtn = $("pg-ai-send-btn"), aiStopBtn = $("pg-ai-stop-btn");
  const appendAiMsg = (text) => aiLog.prepend(buildTree(doc, { tag: "div", cls: "pg-ai-msg", text }));
  const clearPendingConfirmCards = () => { ctx.engine?.invalidateConfirmTokens(); for (const el of aiLog.querySelectorAll(".pg-ai-confirm")) el.remove(); };
  function unloadLlm() {
    ctx.llmGenSeq++; ctx.llmGenerating = false; clearPendingConfirmCards();
    if (ctx.llmRpc) { ctx.llmRpc.terminate(); ctx.llmRpc = null; }
    ctx.llmLoaded = false; aiStatus.textContent = "AlienAI Mini-GPT (2L RoPE SwiGLU, INT8 q8_row, 153 KiB) -- Unloaded";
    aiLoadBtn.classList.remove("pg-hidden"); aiUnloadBtn.classList.add("pg-hidden"); aiSendBtn.disabled = true; aiStopBtn.classList.add("pg-hidden");
  }
  async function executeAgentReadOnly(validated) { // Pure-Alien pg_app_script "agent_ro" (dom:alienai, gated)
    const os = ctx.osHost, gateFns = { DbRead: os.checkDbRead, DwRead: os.checkDwRead, MlRead: os.checkMlRead };
    const gates = (list) => list.reduce((r, [k, l]) => (r.ok ? gateFns[k](l, "alienai") : r), { ok: true });
    const onCommit = (oc) => {
      if (!oc.rank) return ctx.host?.syncWorldFilterToVm?.(oc.world);
      ctx.mlRankMode = oc.rank; ctx.ml.updateMlPill();
    };
    const { action, normalizedArgs: args, summary } = validated;
    const r = await runAppScript("agent_ro", { action, args, summary }, {
      gate: (k, l) => gateFns[k](l, "alienai"), msg: appendAiMsg, insp: (n) => ctx.tabs.switchInsp(n),
      tab: (t) => ctx.tabs.switchTab(t), table: (id, parsed) => ui.renderTableInto($(id), parsed),
      feed: (query, rankMode, commitGates, oc) => ctx.host?.pushFeedToVm?.(query ?? undefined, {
        callerDomain: "alienai", ...(rankMode ? { rankMode } : {}), beforeCommit: () => gates(commitGates),
        onCommit: () => onCommit(oc) }),
      wh: async (preset) => {
        const aql = WAREHOUSE_PRESETS[preset] || WAREHOUSE_PRESETS.funnel;
        try { return { res: await ctx.whClient.queryAql(aql, { callerDomain: "alienai" }) }; }
        catch (e) { return { err: String(e?.message || e) }; }
      },
      db: async (preset) => {
        const r = await ctx.engine.request({ method: "POST", path: "/api/aql", callerDomain: "alienai",
          body: JSON.stringify({ aql: DB_PRESETS[preset] || DB_PRESETS.summary }) });
        try { return JSON.parse(r.body); } catch { return { ok: false, error: r.body || `HTTP ${r.status}` }; }
      },
    }, () => ({ whReady: ctx.whReady }));
    if (r.scriptFailed) appendAiMsg(`AlienAI tool failed closed: ${r.error}`);
  }
  function renderConfirmCard(validated, genId) {
    const tok = ctx.engine.createPendingConfirmToken({ action: validated.action, normalizedArgs: validated.normalizedArgs, llmGenId: genId, aiGen: ctx.osHost.getDomainGen("alienai"), uiGen: ctx.osHost.getDomainGen("alienpic-ui"), osBootId: ctx.osHost.getBootId() });
    const cc = pgCoreCall("app_confirm_card", { summary: validated.summary, args: validated.normalizedArgs });
    const refs = {}, card = buildTree(doc, cc.tree, null, refs), { okBtn, cancelBtn } = refs;
    okBtn.addEventListener("click", async () => { // Pure-Alien pg_app_script "confirm" (one-shot AlienOS capability)
      okBtn.disabled = cancelBtn.disabled = true;
      const { action, normalizedArgs: args } = validated, gen = (d) => ctx.osHost.getDomainGen(d);
      try {
        const r = await runAppScript("confirm", { action, args }, {
          msg: appendAiMsg, push: () => ctx.host?.pushFeedToVm?.(),
          prefill: () => ctx.uploadComposer.prefill(args.world, args.caption),
          like: () => ctx.engine.executeConfirmedLike(tok.nonce, { postId: args.post_id, llmGenId: ctx.llmGenSeq,
            liveAiGen: gen("alienai"), liveLlmGenId: ctx.llmGenSeq }),
          draft: () => ctx.engine.executeConfirmedDraft(tok.nonce, { world: args.world, caption: args.caption,
            llmGenId: ctx.llmGenSeq, liveAiGen: gen("alienai"), liveUiGen: gen("alienpic-ui") }),
        }, () => ({ session: ctx.llmLoaded && genId === ctx.llmGenSeq, composer: Boolean(ctx.uploadComposer) }));
        if (r.scriptFailed) appendAiMsg(`Confirmation failed: ${r.error}`);
      } catch (err) { appendAiMsg(`Confirmation failed: ${String(err?.message || err)}`); } finally { card.remove(); }
    });
    cancelBtn.addEventListener("click", () => { ctx.engine.cancelConfirmToken(tok.nonce); card.remove(); appendAiMsg(`Cancelled mutating tool: ${validated.action}`); });
    aiLog.prepend(card);
  }
  async function askAlienAi() {
    const q = aiInput.value.trim(); if (!q || !ctx.llmLoaded || !ctx.llmRpc || ctx.llmGenerating) return;
    aiInput.value = ""; clearPendingConfirmCards();
    const genId = ++ctx.llmGenSeq; ctx.llmGenerating = true; aiSendBtn.disabled = true; aiStopBtn.classList.remove("pg-hidden");
    try {
      const r = await ctx.llmRpc.call({ type: "GENERATE", llmGenId: genId, prompt: q, maxNewTokens: 32, temperature: 0.0 });
      if (genId !== ctx.llmGenSeq) return;
      appendAiMsg(pgCoreCall("app_ai_qa_line", { q, status: r.status || "", ms: r.ms, tokPerSec: r.tok_per_sec, text: r.text || "" }).text);
      const v = validateAgentToolCall(r.parsedTool, { status: r.status, framedReadOnly: framed });
      if (!v.ok) appendAiMsg(`Guard: ${v.error}`); else if (v.kind === "unknown") appendAiMsg(v.summary);
      else if (v.kind === "readonly") await executeAgentReadOnly(v); else if (v.kind === "mutating") renderConfirmCard(v, genId);
    } catch (e) { if (genId === ctx.llmGenSeq) appendAiMsg(`AlienAI error: ${e?.message || e}`); }
    finally { if (genId === ctx.llmGenSeq) { ctx.llmGenerating = false; aiSendBtn.disabled = !ctx.llmLoaded; aiStopBtn.classList.add("pg-hidden"); } }
  }
  function bindAiControls() {
    aiLoadBtn.addEventListener("click", async () => {
      aiLoadBtn.disabled = true;
      try {
        aiStatus.textContent = "Downloading & SHA-256 verifying Mini-GPT INT8 pack (153 KiB)...";
        const pk = await ctx.packs.loadPack("alienpic_agent_llm_q8", { optional: true });
        ctx.llmRpc = makeWorkerRpc(new Worker(createTrustedWorkerUrl("./playground_llm_worker.mjs", import.meta.url), { type: "module" }));
        const ir = await ctx.llmRpc.call({ type: "INIT", wasmUrl: meta("ap-llm-wasm") || "./alienpic_llm.wasm", packBytes: pk.bytes, packB64: bytesToBase64(pk.bytes) });
        if (!ir.ok) throw new Error(ir.error || "LLM init failed");
        ctx.llmLoaded = true; aiStatus.textContent = `AlienAI Mini-GPT Ready (2L d=64, vocab=${ir.data?.vocab_size}, q8_row, CRC32C verified)`;
        aiLoadBtn.classList.add("pg-hidden"); aiUnloadBtn.classList.remove("pg-hidden"); aiSendBtn.disabled = false;
        ctx.osUi?.refresh(); appendAiMsg("AlienAI Mini-GPT loaded inside dedicated unloadable Web Worker (dom:alienai, strictly read-only).");
      } catch (e) { aiStatus.textContent = `Failed to load AlienAI: ${e?.message || e}`; unloadLlm(); } finally { aiLoadBtn.disabled = false; }
    });
    aiUnloadBtn.addEventListener("click", () => { unloadLlm(); appendAiMsg("Mini-GPT Worker terminated and Wasm heap freed."); });
    aiStopBtn.addEventListener("click", () => { ctx.llmGenSeq++; ctx.llmGenerating = false; clearPendingConfirmCards(); aiStopBtn.classList.add("pg-hidden"); aiSendBtn.disabled = !ctx.llmLoaded; appendAiMsg("Generation cancelled (no tool actions executed)."); });
    aiSendBtn.addEventListener("click", askAlienAi);
    aiInput.addEventListener("keydown", (ev) => { if (ev.key === "Enter") { ev.preventDefault(); askAlienAi(); } });
    $("pg-ai-toggle-btn").addEventListener("click", () => ctx.tabs.switchInsp("ai"));
  }
  return { clearPendingConfirmCards, unloadLlm, bindAiControls };
}

export function createEditorAndTabs(ctx) {
  const { doc, win, $, framed, ui } = ctx, autoChk = $("pg-auto-reload");
  async function applyUiSource(source, mapSnap = null) {
    ctx.diagSnap = mapSnap; // this compile request's immutable ALMAP1 snapshot (null: S-expr / unmapped)
    ui.setStatus("busy", "Compiling alienpic.aln in Wasm...");
    const prevAmbc = ctx.currentAmbc, prevSrc = ctx.lastAppliedUiSrc, prevHash = ctx.currentSchemaHash, res = ctx.engine.compileUi(source);
    const setUiMsg = (ok, kind, rc = 0, ambcLen = 0, sh = "") => { const m = pgCoreCall("app_ui_reload_err", { kind, rc, failedTurn: ctx.host?.devReplayFailedTurn ?? -1, ms: res.ms, ambcLen, schemaHash: sh }); ui.setStatus(ok ? "ok" : "err", m.label, m.metrics); return ok; };
    if (!res.ok) { ui.setStatus("err", `UI compile error: ${res.error}`, `${res.ms.toFixed(1)} ms`); return false; }
    if (ctx.host && res.mode === 0 && prevAmbc) { ctx.lastAppliedUiSrc = source; return setUiMsg(true, "noop", 0, 0, res.schemaHash || ctx.currentSchemaHash || ""); }
    let nextAmbc = res.ambc, deltaUsed = false;
    if (ctx.host && res.mode === 1 && res.amdp?.length && prevAmbc) { const p = applyDeltaAmdp(ctx.host, prevAmbc, res.amdp); if (p?.length) { nextAmbc = p; deltaUsed = true; } }
    if (!nextAmbc?.length) { ctx.engine.setUiBase?.(prevSrc, prevAmbc, prevHash); ui.setStatus("err", "UI compile produced empty AMBC payload", `${res.ms.toFixed(1)} ms`); return false; }
    const liveFlags = RELOAD_FLAG_DIFF | RELOAD_FLAG_AUTO_MIGRATE;
    if (ctx.host) {
      const tapeTurns = gestureTapeCount(ctx.host), rc = tapeTurns > 0 ? hotReloadReplayTape(ctx.host, nextAmbc, liveFlags) : hotReloadLive(ctx.host, nextAmbc, liveFlags);
      if (rc >= 0) {
        const schemaChanged = Boolean(res.schemaHash && ctx.currentSchemaHash && res.schemaHash !== ctx.currentSchemaHash);
        ctx.currentAmbc = nextAmbc; ctx.lastAppliedUiSrc = source; if (res.schemaHash) ctx.currentSchemaHash = res.schemaHash;
        ctx.engine.setUiBase?.(source, nextAmbc, ctx.currentSchemaHash);
        const st = pgCoreCall("app_ui_status", { tapeTurns, schemaChanged, deltaUsed, amdpLen: res.amdp?.length || 0, recompFns: res.recompiledFns || 0, ambcLen: nextAmbc.length, ms: res.ms, schemaHash: res.schemaHash || "" });
        ui.setStatus("ok", st.label, st.metrics); return true;
      }
      if (tapeTurns > 0) { ctx.engine.setUiBase?.(prevSrc, prevAmbc, prevHash); return setUiMsg(false, "tape", rc); }
      if (rc !== -1 && rc !== -14) { ctx.engine.setUiBase?.(prevSrc, prevAmbc, prevHash); return setUiMsg(false, "rollback", rc); }
      if (res.schemaHash && res.schemaHash === ctx.currentSchemaHash && hotReload(ctx.host, nextAmbc) >= 0) {
        ctx.currentAmbc = nextAmbc; ctx.lastAppliedUiSrc = source; ctx.engine.setUiBase?.(source, nextAmbc, ctx.currentSchemaHash);
        return setUiMsg(true, "fallback", 0, nextAmbc.length, res.schemaHash);
      }
    }
    ctx.currentAmbc = nextAmbc; ctx.lastAppliedUiSrc = source; ctx.currentSchemaHash = res.schemaHash; ctx.engine.setUiBase?.(source, nextAmbc, ctx.currentSchemaHash);
    await ctx.mountVm(nextAmbc); return setUiMsg(true, "remount", 0, nextAmbc.length, res.schemaHash || "");
  }
  function applyActiveTab(source, explicitTab = null, mapSnap = null) {
    const tab = explicitTab || ctx.activeTab, scheduledRev = ctx.tabRev[tab];
    const next = ctx.applyChain.then(async () => {
      if (ctx.tabRev[tab] !== scheduledRev) return;
      ctx.diagSnap = mapSnap;
      const tm = pgCoreCall("app_tab_meta", { tab, framedReadOnly: framed });
      if (tm.roBlocked) { ui.setStatus("err", "Framed read-only preview: code edits and live reloads are disabled inside an iframe."); return; }
      ctx.files[tab] = source;
      const writeVfsStrict = () => { if (framed || !tm.vfsPath) return true; const w = ctx.osHost.vfsWrite("workbench", tm.vfsPath, source); if (!w.ok) { ui.setStatus("err", `AlienOS VFS denied ${tm.label} write: ${w.error}`); return false; } return true; };
      if (tab === "ui") { if (writeVfsStrict()) await applyUiSource(source, mapSnap); }
      else if ((await runAppScript("apply_tab", { tab, framed }, { // Pure-Alien pg_app_script "apply_tab"
        status: (k, m, x) => ui.setStatus(k, m, x ?? undefined), insp: switchInsp,
        push: () => ctx.host?.pushFeedToVm?.(),
        vfs: (strict) => {
          if (framed || !tm.vfsPath) return { ok: true };
          const w = ctx.osHost.vfsWrite("workbench", tm.vfsPath, source);
          return strict ? w : null;
        },
        setBackend: () => ctx.engine.setBackendSrc(source), rank: (m) => { ctx.mlRankMode = m; ctx.ml.updateMlPill(); },
        ssr: () => ctx.refreshSsr(ctx.lastSsrPostId), table: (id, parsed) => ui.renderTableInto($(id), parsed),
        aql: async () => {
          const body = JSON.stringify({ aql: source.trim() });
          const r = await ctx.engine.request({ method: "POST", path: "/api/aql", body });
          return { ms: r.ms, txId: r.txId, sse: Boolean(r.sseEvent), parsed: JSON.parse(r.body) };
        },
        wh: async () => {
          try {
            const res = await ctx.whClient.queryAql(source.trim());
            ui.renderTableInto($("pg-wh-out"), res); return { res };
          } catch (e) { return { err: String(e?.message || e) }; }
        },
        gate: (k, l) => ctx.osHost.checkMlRead(l),
        mlCheck: () => ctx.mlRpc.call({ type: "CHECK_CONFIG", modelSrc: source }),
        log: (t) => { $("pg-ml-log").textContent = t; },
      }, () => ({ whReady: ctx.whReady, mlReady: Boolean(ctx.mlReady && ctx.mlRpc),
        rank: ctx.mlRankMode }))).scriptFailed) {
        ui.setStatus("err", `${tm.label} apply failed (fail-closed Pure-Alien flow error).`);
      }
    });
    ctx.applyChain = next.catch(() => {}); return next;
  }
  const saveCur = () => { // canonical .aln only; an invalid Alien-H buffer stays behind as an editor-side tab draft
    const cur = ctx.editor.tryGetValue(), t = ctx.activeTab;
    if (cur.ok && cur.value !== ctx.files[t]) { ctx.tabRev[t]++; ctx.files[t] = cur.value; }
  };
  const enqueueRun = (v, ms, t = ctx.activeTab) => { // save + bump: newest explicit run wins, tab switches keep it
    if (!framed) { ctx.files[t] = v; ctx.tabRev[t]++; }
    return applyActiveTab(v, t, ms);
  };
  const runActive = () => { // Run / Ctrl+Enter: drop any stale debounce, then compile the current input
    ctx.editor.cancelPending();
    const v = ctx.editor.getCompileInput();
    if (v.ok) enqueueRun(v.value, v.mapSnap);
  };
  function openVfsFile(vfsPath) {
    const r = ctx.osHost.vfsRead("workbench", vfsPath);
    if (!r.ok) { ui.setStatus("err", `VFS read failed: ${r.error}`); return; }
    const t = pgCoreCall("app_vfs_tab", { path: vfsPath }).tab;
    if (t && t !== ctx.activeTab) { saveCur(); ctx.editor.saveDraft(); } // keep departing edit/draft
    if (t) { ctx.tabRev[t]++; ctx.files[t] = r.content; switchTab(t, { saveCurrent: false }); }
    ui.setStatus("ok", `Opened ${vfsPath} from AlienOS canonical VFS`);
  }
  function switchTab(tab, { saveCurrent = true } = {}) {
    if (saveCurrent && tab === ctx.activeTab) return; // reselecting never replaces (or discards) the buffer
    ctx.editor.cancelPending();
    if (saveCurrent) saveCur();
    ctx.activeTab = tab; ctx.activeStack = pgCoreCall("app_tab_stack", { tab }).stack;
    for (const [id, st] of [["pg-web-subtabs", "web"], ["pg-db-subtabs", "db"], ["pg-wh-subtabs", "warehouse"], ["pg-ml-subtabs", "ml"]]) $(id).classList.toggle("pg-hidden", ctx.activeStack !== st);
    ui.syncBtns(".pg-stack-tabs .pg-tab", "stack", ctx.activeStack, "pg-tab-active", "aria-selected");
    ui.syncBtns("#pg-web-subtabs .pg-subtab", "tab", ctx.activeTab, "pg-subtab-active");
    ctx.editor.setValue(ctx.files[tab], "aln", { nav: saveCurrent });
  }
  function switchInsp(name) {
    ui.syncBtns(".pg-insp-tabs .pg-tab", "insp", name, "pg-tab-active");
    for (const id of ["net", "db", "ssr", "wh", "ml", "ai"]) $(`pg-insp-${id}`).classList.toggle("pg-hidden", id !== name);
  }
  ctx.editor = createCodeEditor({
    doc, textarea: $("pg-textarea"), highlightEl: $("pg-highlight"), highlightCodeEl: $("pg-highlight-code"), gutterEl: $("pg-gutter"),
    readOnly: framed, getContext: () => ctx.activeTab, onStatus: ui.setStatus,
    onInput: (v, t) => { const tt = t || ctx.activeTab; if (!framed && tt === ctx.activeTab) { ctx.tabRev[tt]++; ctx.files[tt] = v; } },
    onRun: (v, ms) => enqueueRun(v, ms),
    onChange: (v, t, ms = null) => {
      const tt = t || ctx.activeTab, live = autoChk.checked && (tt === "ui" || tt === "backend" || tt === "ml");
      if (!framed && tt === ctx.activeTab) { ctx.files[tt] = v; if (live) applyActiveTab(v, tt, ms); }
    },
  });
  for (const b of doc.querySelectorAll(".pg-stack-tabs .pg-tab")) b.addEventListener("click", () => {
    const s = b.dataset.stack, m = { db: ["aql", "db"], warehouse: ["wh", "wh"], ml: ["ml", "ml"] }[s];
    if (m) { switchTab(m[0]); switchInsp(m[1]); } else switchTab(ctx.activeTab === "backend" ? "backend" : "ui");
  });
  const loadQuery = (t, q) => { if (q) { switchTab(t); ctx.editor.setValue(q, "aln"); enqueueRun(q, null); } };
  const acts = { insp: (n) => switchInsp(n.arg), tab: (n) => switchTab(n.arg), os: (n) => ctx.setPlatform?.(n.arg),
    db: (n) => loadQuery("aql", DB_PRESETS[n.arg]), wh: (n) => loadQuery("wh", WAREHOUSE_PRESETS[n.arg]) };
  for (const m of pgCoreCall("app_static_ui").mounts || []) { // Pure-Alien mount plan
    $(m.host)[m.at === "prepend" ? "prepend" : "append"](...m.kids.map((n) => buildTree(doc, n, acts[m.act])));
  }
  $("pg-run-btn").addEventListener("click", runActive);
  $("pg-revert-tab-btn").addEventListener("click", () => { if (!ui.denyFramed("Revert")) { ctx.tabRev[ctx.activeTab]++; ctx.files[ctx.activeTab] = ctx.presets.default[ctx.activeTab]; ctx.editor.setValue(ctx.files[ctx.activeTab], "aln"); applyActiveTab(ctx.files[ctx.activeTab], ctx.activeTab); } });
  $("pg-preset").addEventListener("change", async (ev) => {
    if (ui.denyFramed("Presets")) return;
    const p = ctx.presets[ev.target.value]; if (!p) return;
    ctx.editor.clearDrafts(); for (const k of Object.keys(ctx.files)) { ctx.tabRev[k]++; ctx.files[k] = p[k]; }
    switchTab(p.tab, { saveCurrent: false }); // replace the editor before any await so no stale draft can be re-saved
    const pSrc = ctx.files[p.tab], pRev = ctx.tabRev[p.tab];
    ctx.engine.setBackendSrc(ctx.files.backend); if (p.mlMode) { ctx.mlRankMode = p.mlMode; ctx.ml.updateMlPill(); }
    if (p.tab !== "ui" && ctx.files.ui !== ctx.lastAppliedUiSrc) await applyActiveTab(ctx.files.ui, "ui"); // rev-gated
    if (ctx.tabRev[p.tab] === pRev) await applyActiveTab(pSrc, p.tab);
    if (p.tab === "ui" || p.mlMode) await ctx.host?.pushFeedToVm?.(); else if (p.testPath) { $("pg-test-path").value = p.testPath; $("pg-test-route-btn").click(); }
  });
  win.__alienTouchDev = {
    startGestureTape: () => (ctx.host ? startGestureTape(ctx.host) : -1), stopGestureTape: () => (ctx.host ? stopGestureTape(ctx.host) : -1),
    gestureTapeCount: () => (ctx.host ? gestureTapeCount(ctx.host) : 0),
    replayTape: () => (ctx.host && ctx.currentAmbc ? hotReloadReplayTape(ctx.host, ctx.currentAmbc, RELOAD_FLAG_DIFF | RELOAD_FLAG_AUTO_MIGRATE) : -1),
  };
  return { applyUiSource, applyActiveTab, switchTab, switchInsp, runActive, openVfsFile };
}

function createDomainCrashHandler(ctx) {
  const { $, ui, ml } = ctx;
  return async function handleCrashDomain(dom) {
    if (dom === "aliendb") {
      const r = await ctx.osHost.crashDomain("aliendb", async ({ phase }) => {
        if (phase === "crash") ctx.engine.invalidateConfirmTokens();
        else if (phase === "recover") await ctx.engine.crashAndRespawnBackend({ onReloadBackendSrc: () => { const vr = ctx.osHost.vfsRead("workbench", "/apps/alienpic/backend.aln"); return vr.ok ? vr.content : ctx.files.backend; } });
      });
      if (r.ok) { await ctx.host?.pushFeedToVm?.(); await ctx.refreshSsr(ctx.lastSsrPostId); }
      return r;
    }
    if (dom === "aliendw") {
      const r = await ctx.osHost.crashDomain("aliendw", async ({ phase }) => { if (phase === "crash" && ctx.whReady) await ctx.whClient.forceCrashAndRespawn(); });
      if (r.ok && ctx.whReady) { ctx.whSummary = await ctx.whClient.summaryFast(); ui.renderWhSummary(ctx.whSummary); }
      return r;
    }
    if (dom === "alienml") {
      let stagedRpc = null, stagedBootId = 0;
      const r = await ctx.osHost.crashDomain("alienml", async ({ phase, newGen }) => {
        if (phase === "crash") ml.resetMlState("Alien-ML domain crashed; respawning replacement checkpoint...");
        else if (phase === "recover" && ctx.mlLastPackB64) { stagedBootId = ctx.osHost.getBootId(); const sr = await ml.spawnMlWorker(ctx.mlLastPackB64, stagedBootId, newGen); if (!sr.ok) throw new Error(sr.error || "ML replacement worker INIT failed"); stagedRpc = sr.rpc; }
      });
      if (r.ok && stagedRpc && ctx.mlLastPackB64 && ctx.osHost.getBootId() === stagedBootId) {
        const g = ctx.osHost.checkMlRead("respawn_eval");
        if (ctx.osHost.getBootId() !== stagedBootId || ctx.osHost.getDomainGen("alienml") !== r.newGen) { stagedRpc.terminate(); return { ok: false, error: "ERR_REBOOTED: OS boot or domain gen changed before publishing ML worker" }; }
        if (ctx.mlRpc && ctx.mlRpc !== stagedRpc) ctx.mlRpc.terminate(); const publishedRpc = stagedRpc; ctx.mlRpc = publishedRpc; ctx.mlReady = true;
        const ckptRev = ++ctx.activeCheckpointRev, catRev = ctx.whClient.getState().catalogRev;
        if (!g.ok) $("pg-ml-metrics").textContent = `Alien-ML respawned (eval hidden: ${g.error})`;
        else ml.evalAndDisplayMl({ rpc: publishedRpc, packB64: ctx.mlLastPackB64, bootId: stagedBootId, wGen: r.newGen, ckptRev, catRev, rows: ctx.cachedMlSplitCatalogRev === catRev ? ctx.cachedMlSplit?.val : null, prefix: "Alien-ML respawned", seedHistory: true, preGate: g }).catch(() => {});
        if (ctx.mlRpc !== publishedRpc || ctx.osHost.getBootId() !== stagedBootId || ctx.osHost.getDomainGen("alienml") !== r.newGen) return { ok: false, error: "ERR_REBOOTED: OS boot or ML domain changed during respawn publication" };
        if (ctx.mlRankMode !== "off") ctx.host?.pushFeedToVm?.().catch(() => {}); return r;
      }
      if (stagedRpc) { stagedRpc.terminate(); if (r.ok) return { ok: false, error: "ERR_REBOOTED: replacement ML worker discarded after boot change" }; }
      return r;
    }
    if (dom === "alienai") return ctx.osHost.crashDomain("alienai", async ({ phase }) => { if (phase === "crash") ctx.ai.unloadLlm(); });
    if (dom === "alienpic-ui") return ctx.osHost.crashDomain("alienpic-ui", async ({ phase }) => { if (phase === "crash") { ctx.host?.destroy(); ctx.host = null; $("app").replaceChildren(); } else if (phase === "recover") await ctx.mountVm(ctx.currentAmbc); });
    return ctx.osHost.crashDomain(dom);
  };
}

export function bindShellControlsAndShare(ctx) {
  const { doc, win, $, framed, ui } = ctx, themeBtn = $("pg-theme-btn");
  function setTheme(theme) {
    const isLight = theme === "light"; doc.documentElement.dataset.theme = isLight ? "light" : "dark";
    themeBtn.textContent = isLight ? "Dark Mode" : "Light Mode"; ctx.host?.syncThemeToVm?.(isLight);
    if (!framed) try { win.localStorage?.setItem("alienpic_pg_theme", theme); } catch {}
  }
  themeBtn.addEventListener("click", () => setTheme(doc.documentElement.dataset.theme === "light" ? "dark" : "light"));
  if (!framed) try { const sv = win.localStorage?.getItem("alienpic_pg_theme"); if (sv === "light" || sv === "dark") setTheme(sv); } catch {}
  function setPlatform(os) {
    const mode = os === "android" ? "android" : "ios";
    if ($("pg-phone-shell")) $("pg-phone-shell").dataset.amPlatform = mode;
    if ($("app")) $("app").dataset.amPlatform = mode;
    ui.syncBtns(".pg-os-btn", "os", mode, "pg-os-active", "aria-pressed"); ctx.host?.viewport();
  }
  ctx.setPlatform = setPlatform;
  $("pg-viewport-btn").addEventListener("click", (ev) => { ev.target.textContent = $("pg-phone-shell").classList.toggle("pg-shell-full") ? "Phone Frame" : "Full Width"; ctx.host?.viewport(); });
  $("pg-ssr-refresh-btn").addEventListener("click", () => ctx.refreshSsr(ctx.lastSsrPostId));
  $("pg-test-route-btn").addEventListener("click", async () => {
    const rt = pgCoreCall("app_parse_route", { raw: $("pg-test-path").value });
    const r = await ctx.engine.request({ method: "GET", path: rt.path, query: rt.query }); ctx.tabs.switchInsp("net");
    $("pg-net-detail").textContent = `GET ${rt.raw}  [${r.status}]  route=${r.route}  (${r.ms.toFixed(1)} ms)\n\n${prettyJson(r.body)}`;
  });
  $("pg-reset-db-btn").addEventListener("click", async () => {
    if (ui.denyFramed("Reset")) return;
    ui.renderDbCards(await ctx.engine.resetDb()); if (ctx.whReady) { ctx.whSummary = await ctx.whClient.resetDeltas(); ui.renderWhSummary(ctx.whSummary); }
    await ctx.packs.clearCache(); await ctx.host?.pushFeedToVm?.(); await ctx.refreshSsr(24);
    ui.setStatus("ok", "Reset complete (AlienDB seeded, Warehouse epoch bumped, pack cache cleared)");
  });
  async function createSharePermalink() {
    ctx.files[ctx.activeTab] = ctx.editor.getValue();
    const t = ctx.activeTab, ws = $("pg-root")?.dataset?.osMode || "playground", syn = ctx.editor.getSyntax();
    const { snap } = pgCoreCall("app_share_diff", { tab: t, ws, cur: ctx.files[t], def: ctx.presets.default[t], syn });
    const hash = await encodeShareHash(snap), fullUrl = `${win.location ? `${win.location.origin}${win.location.pathname}${win.location.search}` : ""}${hash}`;
    if (!framed && win.history?.replaceState) try { win.history.replaceState(null, "", hash); } catch {}
    let copied = false; try { if (win.navigator?.clipboard?.writeText) { await win.navigator.clipboard.writeText(fullUrl); copied = true; } } catch {}
    ui.setStatus("ok", pgCoreCall("app_share_status", { hashLen: hash.length, copied, framed }).text); return fullUrl;
  }
  $("pg-share-btn")?.addEventListener("click", () => { createSharePermalink().catch((e) => ui.setStatus("err", `Share link failed: ${e?.message || e}`)); });
  doc.addEventListener("keydown", (ev) => {
    const skip = ["pg-ai-input", "pg-os-term-input", "pg-textarea"].includes(ev.target?.id);
    if ((ev.ctrlKey || ev.metaKey) && ev.key === "Enter" && !skip) { ev.preventDefault(); ctx.tabs.runActive(); }
  });
  return { setTheme, setPlatform, createSharePermalink };
}

export async function bootPlayground() {
  const doc = document, win = window, $ = (id) => doc.getElementById(id), framed = isFramedReadOnly(win);
  if (framed) $("pg-framed-banner")?.classList.remove("pg-hidden");
  const packsBase = meta("ap-packs-base") || "./packs/";
  const [osWasmBytes, vmBytes, compBytes, backBytes, initAmbc, defaultUiSrc, defaultBackendSrc, defaultModelSrc, packsManifestText] = await Promise.all([
    fetchBytes(meta("ap-os-wasm") || "./alien_os.wasm"), fetchBytes(meta("ap-vm-wasm")), fetchBytes(meta("ap-compiler-wasm")),
    fetchBytes(meta("ap-backend-wasm")), fetchBytes(meta("ap-initial-ambc")), fetchText(meta("ap-ui-src")), fetchText(meta("ap-backend-src")),
    fetchText(meta("ap-model-src")).catch(() => ""), fetchText(`${packsBase}manifest.json`).catch(() => "{\"version\":2,\"packs\":{}}"),
  ]);
  const presets = buildPresets(defaultUiSrc, defaultBackendSrc, defaultModelSrc);
  const ctx = {
    doc, win, $, framed, presets, packs: createPackManager({ packsBase, framedReadOnly: framed }),
    files: { ui: presets.default.ui, backend: presets.default.backend, aql: presets.default.aql, wh: presets.default.wh, ml: presets.default.ml },
    tabRev: { ui: 0, backend: 0, aql: 0, wh: 0, ml: 0 }, activeStack: "web", activeTab: "ui",
    currentAmbc: initAmbc, currentSchemaHash: "", lastAppliedUiSrc: presets.default.ui, applyChain: Promise.resolve(), lastSsrPostId: 24,
    whReady: false, whSummary: null, mlRpc: null, mlPendingRpc: null, mlEverInitialized: false, mlReady: false, mlLastPackB64: "",
    activeCheckpointRev: 0, mlCheckpointLock: Promise.resolve(), mlRankMode: "off", mlLastEval: null, mlTrainHistory: [],
    cachedMlSplit: null, cachedMlSplitCatalogRev: -1, cachedMlSplitMaxTrain: 0, cachedMlSplitMaxVal: 0,
    llmRpc: null, llmLoaded: false, llmGenerating: false, llmGenSeq: 0, uploadComposer: null, osUi: null, host: null,
  };
  ctx.ui = createUiRenderers(ctx); ctx.ml = createMlManager(ctx); ctx.ai = createAiManager(ctx);
  const handleCrashDomain = createDomainCrashHandler(ctx);

  ctx.osHost = await createAlienOsHost({
    osWasmBytes, framedReadOnly: framed,
    initialFiles: {
      "/apps/alienpic/ui.aln": presets.default.ui, "/apps/alienpic/backend.aln": presets.default.backend,
      "/apps/alienpic/model.aln": presets.default.ml, "/apps/alienpic/aql/console.aql": presets.default.aql,
      "/apps/alienpic/aql/warehouse.aql": presets.default.wh, "/data/packs/manifest.json": packsManifestText,
    },
    onStateChange: (snap) => ctx.osUi?.refresh(snap),
    onBootChange: ({ bootId: nextBootId, faulted = false } = {}) => {
      try { ctx.ai.clearPendingConfirmCards(); } catch {}
      try {
        ctx.ml.resetMlState(faulted ? "AlienOS kernel faulted (halted fail-closed)." : "AlienOS rebooted; reloading ML checkpoint...");
        if (!faulted && ctx.mlEverInitialized && ctx.mlLastPackB64) {
          const bId = Number(nextBootId || ctx.osHost.getBootId()), wGen = ctx.osHost.getDomainGen("alienml");
          ctx.ml.spawnMlWorker(ctx.mlLastPackB64, bId, wGen).then(async (sr) => {
            if (!sr.ok) return;
            if (ctx.osHost.getBootId() !== bId || ctx.osHost.getDomainGen("alienml") !== wGen) { sr.rpc.terminate(); return; }
            if (ctx.mlRpc && ctx.mlRpc !== sr.rpc) ctx.mlRpc.terminate(); ctx.mlRpc = sr.rpc; ctx.mlReady = true;
            const ckptRev = ++ctx.activeCheckpointRev, catRev = ctx.whClient.getState().catalogRev;
            await ctx.ml.evalAndDisplayMl({ rpc: sr.rpc, packB64: ctx.mlLastPackB64, bootId: bId, wGen, ckptRev, catRev, rows: ctx.cachedMlSplitCatalogRev === catRev ? ctx.cachedMlSplit?.val : null, prefix: "Alien-ML reloaded", seedHistory: true });
            if (ctx.mlRankMode !== "off" && ctx.mlRpc === sr.rpc) ctx.host?.pushFeedToVm?.().catch(() => {});
          }).catch(() => {});
        }
      } catch {}
    },
    onDomainCrashRequest: handleCrashDomain,
    isDomainLazyIdle: (dom) => (dom === "alienai" ? !ctx.llmLoaded : dom === "aliendw" ? !ctx.whReady : dom === "alienml" ? !ctx.mlReady : false),
  });

  const WH_WRITE_OPS = new Set(["wh_load_packs", "wh_import", "wh_delta_write", "wh_reset"]);
  ctx.whClient = createWarehouseClient({
    wasmUrl: meta("ap-warehouse-wasm") || "./alienpic_warehouse.wasm", framedReadOnly: framed, onStatus: (m) => ctx.ui.setStatus("busy", m),
    osCheckOp: (op, m = {}) => { const d = m && Object.prototype.hasOwnProperty.call(m, "callerDomain") ? m.callerDomain : "workbench"; return WH_WRITE_OPS.has(op) ? ctx.osHost.checkDwWrite(op, d) : ctx.osHost.checkDwRead(op, d); },
    osTransfer: async ({ src, dst, label, bytes, stagePost, releasePost, discardPost }) => {
      const txBuf = bytes.slice().buffer;
      return (await ctx.osHost.transferLinearBuffer({
        src, dst, label, byteLen: txBuf.byteLength,
        onDetachPost: async (xid) => { const r = await stagePost(xid, txBuf); if (!r?.ok) throw new Error(r?.error || "Warehouse STAGE_TRANSFER failed"); },
        onRelease: (xid) => releasePost(xid), onDiscard: (xid) => discardPost(xid),
      })).result;
    },
  });

  ctx.engine = await createPlaygroundEngine({
    compilerWasmBytes: compBytes, backendWasmBytes: backBytes, framedReadOnly: framed,
    onNetwork: ctx.ui.recordNet, onCdc: () => ctx.host?.pushFeedToVm?.(),
    onWarehouseDelta: (t, row) => { if (ctx.whReady) ctx.whClient.appendDeltaEvent(t, row).then(async () => { ctx.whSummary = await ctx.whClient.summaryFast(); ctx.ui.renderWhSummary(ctx.whSummary); }).catch(() => {}); },
    osGate: {
      getDomainGen: (d) => ctx.osHost.getDomainGen(d), probeDbWrite: () => ctx.osHost.probeDbWrite(),
      getBootId: () => ctx.osHost.getBootId(), checkDbRead: (l, d = "workbench") => ctx.osHost.checkDbRead(l, d), checkDbWrite: (l, d = "workbench") => ctx.osHost.checkDbWrite(l, d),
      authorizeConfirmedLike: (rec) => ctx.osHost.authorizeConfirmedLike(rec), authorizeConfirmedDraft: (rec) => ctx.osHost.authorizeConfirmedDraft(rec),
    },
  });
  await ctx.engine.init(defaultBackendSrc);
  ctx.currentSchemaHash = ctx.engine.compileUi(ctx.files.ui).schemaHash || "";
  ctx.refreshSsr = async (pid = ctx.lastSsrPostId) => {
    ctx.lastSsrPostId = pid;
    const r = await ctx.engine.request({ method: "GET", path: `/p/${pid}` }), ssr = pgCoreCall("app_ssr_doc", { pid, status: r.status, contentType: r.contentType || "", body: r.body || "", ms: r.ms }, 131072);
    $("pg-ssr-meta").textContent = ssr.meta; $("pg-ssr-raw").textContent = r.body; $("pg-ssr-frame").setAttribute?.("sandbox", ""); assignTrustedSsrSrcdoc($("pg-ssr-frame"), ssr.html);
  };
  ctx.mountVm = async (ambcBytes) => {
    if (ctx.host) ctx.host.destroy(); $("app").replaceChildren();
    const { instance } = await WebAssembly.instantiate(vmBytes, {});
    ctx.host = createLiveAlienPicHost({
      vmInstance: instance, mount: $("app"), engine: ctx.engine, assetBase: meta("ap-assets"),
      onOpenSsr: (pid) => { ctx.tabs.switchInsp("ssr"); ctx.refreshSsr(pid); }, onRankFeed: ctx.ml.rankFeedCandidates,
      onCheckDbRead: (dom) => ctx.osHost.checkDbRead("feed_commit", dom), onOpenAiPanel: () => ctx.tabs.switchInsp("ai"),
      onPrefillUpload: (api, dead) => { if (api) ctx.uploadComposer = api; else if (!dead || ctx.uploadComposer === dead) ctx.uploadComposer = null; },
    });
    ctx.host.start(ambcBytes); ctx.host.syncThemeToVm(doc.documentElement.dataset.theme === "light");
  };

  await ctx.mountVm(ctx.currentAmbc); ctx.engine.setUiBase?.(defaultUiSrc, ctx.currentAmbc, ctx.currentSchemaHash);
  win.addEventListener("resize", () => ctx.host?.viewport()); await ctx.refreshSsr(24);
  ctx.tabs = createEditorAndTabs(ctx); bindMlAndWhControls(ctx); ctx.ai.bindAiControls();
  const shell = bindShellControlsAndShare(ctx);
  if (framed) for (const id of ["pg-preset", "pg-revert-tab-btn", "pg-reset-db-btn", "pg-wh-dl50k-btn", "pg-wh-import-input", "pg-wh-reset-btn", "pg-ml-train-btn", "pg-ml-import-input", "pg-auto-reload"]) { const el = $(id); if (el) el.disabled = true; }
  ctx.editor.setValue(ctx.files.ui, "aln");
  ctx.ui.setStatus("ok", "Ready: edit Web, DB, Warehouse, or ML tabs live in WebAssembly!", `${initAmbc.length} B AMBC \u00b7 schema ${ctx.currentSchemaHash.slice(0, 8)}`);

  ctx.osUi = createAlienOsUi({
    doc, osHost: ctx.osHost, framedReadOnly: framed, onWorkspaceMode: () => ctx.host?.viewport(),
    onOpenVfsFile: ctx.tabs.openVfsFile,
    onCrashDomain: handleCrashDomain, onRevokeObj: (oid) => ctx.osHost.revokeObj(oid), onRevokeSlot: (cid) => ctx.osHost.revokeSlot(cid),
    onRestoreDefaults: () => ctx.osHost.restoreDefaults(), onRebootOs: () => ctx.osHost.rebootOs(), onShellCommand: (cmd) => ctx.osHost.execShellCommand(cmd),
  });
  ctx.osUi.appendTerminalLine("", "AlienOS microkernel booted in WebAssembly (10 isolated domains, capability-gated). Type 'help' or click a proof scenario.");
  ctx.osUi.refresh();

  (async function bootAnalyticsAndMl() {
    try {
      const [uPack, aPack, ePack, recPack] = await Promise.all(["users_dim_200", "account_events_500", "engagement_events_1500", "recsys_pretrained"].map((k) => ctx.packs.loadPack(k)));
      ctx.whSummary = await ctx.whClient.init({ usersBytes: uPack.bytes, accountBytes: aPack.bytes, engagementBytes: ePack.bytes });
      ctx.whReady = true; ctx.ui.renderWhSummary(ctx.whSummary); ctx.mlLastPackB64 = bytesToBase64(recPack.bytes); ctx.mlEverInitialized = true;
      const bootBId = ctx.osHost.getBootId(), bootGen = ctx.osHost.getDomainGen("alienml"), sr = await ctx.ml.spawnMlWorker(ctx.mlLastPackB64, bootBId, bootGen);
      if (sr.ok && ctx.osHost.getBootId() === bootBId && ctx.osHost.getDomainGen("alienml") === bootGen) {
        if (ctx.mlRpc && ctx.mlRpc !== sr.rpc) ctx.mlRpc.terminate(); ctx.mlRpc = sr.rpc; ctx.mlReady = true;
        const bootCkptRev = ++ctx.activeCheckpointRev, bootCatRev = ctx.whClient.getState().catalogRev;
        ctx.cachedMlSplit = await ctx.whClient.extractMlSplit({ maxTrain: 220, maxVal: 130 });
        ctx.cachedMlSplitCatalogRev = bootCatRev; ctx.cachedMlSplitMaxTrain = 220; ctx.cachedMlSplitMaxVal = 130;
        await ctx.ml.evalAndDisplayMl({ rpc: sr.rpc, packB64: ctx.mlLastPackB64, bootId: bootBId, wGen: bootGen, ckptRev: bootCkptRev, catRev: bootCatRev, rows: ctx.cachedMlSplit.val, prefix: "Alien-ML ready", seedHistory: true });
        ctx.osUi?.refresh();
      } else if (sr.ok) sr.rpc.terminate();
    } catch (e) { $("pg-wh-stats").textContent = `Warehouse/ML init note: ${e?.message || e}`; }
  })();

  if (win.location?.hash && (win.location.hash.startsWith("#pg1=") || win.location.hash.startsWith("#pg1z="))) {
    try {
      const shared = await decodeShareHash(win.location.hash);
      if (shared) {
        for (const k of ["ui", "backend", "aql", "wh", "ml"]) if (typeof shared[k] === "string") ctx.files[k] = shared[k];
        ctx.editor.clearDrafts(); ctx.editor.setValue(ctx.files[ctx.activeTab], "aln");
        const rp = pgCoreCall("app_share_restore", { shared });
        if (rp.ws) { if ($("pg-root")) $("pg-root").dataset.osMode = rp.ws; ctx.ui.syncBtns(".pg-ws-mode-btn", "wsMode", rp.ws, "pg-ws-active", "aria-pressed"); ctx.host?.viewport(); }
        if (rp.tab) { ctx.tabs.switchTab(rp.tab); if (rp.insp) ctx.tabs.switchInsp(rp.insp); }
        const synOk = rp.syn !== "al" || await ctx.editor.setSyntax("al", true).catch(() => false);
        if (synOk) ctx.ui.setStatus("ok", "Loaded shared workspace link (review code and click Run)");
      }
    } catch (e) { ctx.ui.setStatus("err", `Ignored invalid shared link: ${e?.message || e}`); }
  }
  win.__alienPicPlayground = { engine: ctx.engine, whClient: ctx.whClient, packs: ctx.packs, osHost: ctx.osHost, osUi: ctx.osUi, crashDomain: handleCrashDomain, getHost: () => ctx.host, applyActiveTab: ctx.tabs.applyActiveTab, switchTab: ctx.tabs.switchTab, switchInsp: ctx.tabs.switchInsp, setTheme: shell.setTheme, setPlatform: shell.setPlatform, createSharePermalink: shell.createSharePermalink, encodeShareHash, decodeShareHash };
}

if (typeof document !== "undefined" && meta("ap-vm-wasm")) bootPlayground().catch((e) => console.error("playground boot failed", e));
