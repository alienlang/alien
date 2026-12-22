// examples/alienpic/playground/web/playground_live_host.mjs
// Thin DOM/Canvas Touch host shim backed by Pure-Alien pg_live_core.aln (Profile B CSP compliant).

import { AlienWebHost } from "./am_web_host.mjs";
import { AlienWebNativeRegistry, installStandardServices, scanFlatJson } from "./am_web_native.mjs";
import { base64ToBytes } from "./playground_wasm_rt.mjs";
import { pgBuildMultipart, pgCoreCall } from "./playground_core_bridge.mjs";

const SAFE_ASSET_RE = /^[A-Za-z0-9_-]{1,64}$/;
const PLAYGROUND_POLICY_MASK = 1 | 2 | 4 | 8 | 16 | 32;
const SVG_NS = "http://www.w3.org/2000/svg";
const TD = new TextDecoder("utf-8", { ignoreBOM: true });
const asText = (p) => (p instanceof Uint8Array ? TD.decode(p) : String(p ?? ""));

function mkEl(doc, tag, cls, text) {
  const el = doc.createElement(tag);
  if (cls) el.className = cls;
  if (text !== undefined) el.textContent = text;
  return el;
}

function mkSvg(doc, tag, attrs = {}, text) {
  const el = doc.createElementNS(SVG_NS, tag);
  for (const [k, v] of Object.entries(attrs)) el.setAttribute(k, String(v));
  if (text !== undefined) el.textContent = text;
  return el;
}

function renderSvgSpec(doc, container, spec) {
  container.replaceChildren();
  if (spec.empty) { container.append(mkEl(doc, "div", "", spec.emptyText || "")); return; }
  const svg = mkSvg(doc, "svg", spec.attrs);
  for (const e of spec.elems || []) svg.append(mkSvg(doc, e.tag, e.attrs, e.text));
  container.append(svg);
}

/** Pack one AlienDB post into AM_EV_NATIVE_EVENT format via Pure-Alien pg_live_core.aln. */
export function packFeedItemEvent(post) { return pgCoreCall("pack_feed_event", { post: post || {} }).event; }

/** Construct exact binary RFC 7578 multipart/form-data bytes via Pure-Alien pg_live_core.aln. */
export function buildMultipartBody({ world, caption, photoBytes = null }) {
  const seeds = [];
  for (let i = 0; i < 8; i++) {
    if (globalThis.crypto?.getRandomValues) {
      const b = new Uint8Array(12); globalThis.crypto.getRandomValues(b);
      seeds.push(Array.from(b, (x) => x.toString(16).padStart(2, "0")).join(""));
    } else seeds.push(Math.random().toString(16).slice(2) + Date.now().toString(16));
  }
  return pgBuildMultipart({ world: String(world ?? ""), caption: String(caption ?? ""), seeds, fallback: `----AlienPic_${Date.now()}_${Math.random().toString(36).slice(2)}` }, photoBytes);
}

/** Render a crisp Alien-branded SVG bar chart for the Warehouse world conversion funnel. */
export function renderFunnelChartSvg(doc, container, funnelRows) {
  renderSvgSpec(doc, container, pgCoreCall("funnel_chart_spec", { rows: funnelRows || [] }));
}

/** Render a live Alien-ML SVG Loss & Validation AUC curve. */
export function renderMlCurveSvg(doc, container, history, baselineAuc = 0.58) {
  renderSvgSpec(doc, container, pgCoreCall("ml_curve_spec", { history: history || [], baselineAuc }));
}

/** Execute Pure-Alien nebula Canvas 2D draw spec for 1-click upload preview in the browser. */
function generateNebulaJpeg(doc, worldName) {
  const spec = pgCoreCall("live_nebula_spec", { world: String(worldName || "Europa") });
  const c = doc.createElement("canvas"); c.width = 480; c.height = 360;
  const ctx = c.getContext("2d"), [c0, c1, c2] = spec.stops || ["#0F172A", "#0D9488", "#5EEAD4"];
  const g = ctx.createLinearGradient(0, 0, 480, 360);
  g.addColorStop(0, c0); g.addColorStop(0.55, c1); g.addColorStop(1, c2);
  ctx.fillStyle = g; ctx.fillRect(0, 0, 480, 360);
  ctx.fillStyle = "rgba(255,255,255,0.85)";
  for (const [x, y, r] of spec.stars || []) { ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill(); }
  ctx.fillStyle = "rgba(15,23,42,0.58)";
  ctx.beginPath(); ctx.moveTo(0, 360); ctx.lineTo(0, 250);
  ctx.quadraticCurveTo(160, 190, 290, 260); ctx.quadraticCurveTo(400, 300, 480, 230);
  ctx.lineTo(480, 360); ctx.closePath(); ctx.fill();
  ctx.fillStyle = "#F8FAFC"; ctx.font = "bold 20px system-ui, sans-serif"; ctx.fillText(spec.label || "", 22, 330);
  return c.toDataURL("image/jpeg", 0.82);
}

function registerLiveViews(reg, st, { doc, engine, onOpenSsr, onSyncBridgeReady, onOpenAiPanel, onPrefillUpload, pushFeedToVm }) {
  const setBox = (el) => (w, h) => { el.style.width = `${w}px`; el.style.height = `${h}px`; };
  const mkBtn = (cls, txt) => { const b = mkEl(doc, "button", cls, txt); b.type = "button"; return b; };

  reg.registerView("alienpic.sync_bridge", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-sync"), left = mkEl(doc, "span", "", "");
      const txt = mkEl(doc, "span", "", "AlienDB Wasm Ready"), right = mkEl(doc, "span", "", "WAL 0 B");
      left.append(mkEl(doc, "span", "ap-sync-dot", "* "), txt); root.append(left, right);
      st.syncEmit = (a0, a1, a2, s = "") => ctx.emitEvent(a0, a1, a2, s);
      onSyncBridgeReady?.(st.syncEmit);
      queueMicrotask(() => { pushFeedToVm().catch(() => {}); });
      return {
        el: root, setFrame: setBox(root), destroy() { st.syncEmit = null; root.replaceChildren(); },
        updateConfig(cfg) {
          const m = scanFlatJson(cfg), s = pgCoreCall("live_sync_status", { tx: m?.get("tx") || "0", posts: m?.get("posts") || "0", walBytes: engine.getStorageStats().walBytes });
          if (m) txt.textContent = s.left; right.textContent = s.right;
        },
      };
    },
  });

  reg.registerView("alienpic.world_card", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-wc"), top = mkEl(doc, "div", "ap-wc-top"), titles = mkEl(doc, "div");
      const hTitle = mkEl(doc, "div", "ap-wc-title"), hSub = mkEl(doc, "div", "ap-wc-sub"), acts = mkEl(doc, "div", "ap-wc-actions");
      const saveBtn = mkBtn("ap-wc-btn", "Save"), ssrBtn = mkBtn("ap-wc-btn", "SSR /p/:id");
      const cmtsEl = mkEl(doc, "div", "ap-wc-cmts"), form = mkEl(doc, "div", "ap-wc-form");
      const input = mkEl(doc, "input", "ap-wc-input"), sendBtn = mkBtn("ap-wc-btn", "Post");
      input.type = "text"; input.placeholder = "Add a comment to AlienDB...";
      titles.append(hTitle, hSub); acts.append(saveBtn, ssrBtn); top.append(titles, acts);
      form.append(input, sendBtn); root.append(top, cmtsEl, form);
      let postId = 0, saved = false, loadedFor = -1, commentSeq = 0;

      async function loadComments(pid) {
        const mySeq = ++commentSeq, r = await engine.request({ method: "GET", path: `/api/posts/${pid}` });
        if (r.status !== 200 || mySeq !== commentSeq || pid !== postId || ctx.signal?.aborted) return;
        const list = JSON.parse(r.body).comments || [];
        cmtsEl.replaceChildren(...(list.length ? list.map((c) => mkEl(doc, "div", "ap-wc-cmt", `${c.author}: ${c.body}`))
          : [mkEl(doc, "div", "ap-wc-cmt", "No comments yet. Write one below!")]));
      }
      saveBtn.addEventListener("click", (ev) => ctx.emitEvent(1, postId, 0, JSON.stringify({ bookmarked: saved ? "0" : "1" }), ev), { signal: ctx.signal });
      ssrBtn.addEventListener("click", () => onOpenSsr?.(postId), { signal: ctx.signal });
      sendBtn.addEventListener("click", async () => {
        const text = input.value.trim(), targetPid = postId; if (!text || !targetPid) return;
        input.value = "";
        const r = await engine.request({ method: "POST", path: `/api/posts/${targetPid}/comments`, body: JSON.stringify({ body: text }) });
        if (r.status === 201) { if (targetPid === postId && !ctx.signal?.aborted) await loadComments(targetPid); await pushFeedToVm(); }
      }, { signal: ctx.signal });
      return {
        el: root, setFrame: setBox(root), destroy() { root.replaceChildren(); },
        updateConfig(cfg) {
          const m = scanFlatJson(cfg); if (!m) return;
          postId = parseInt(m.get("post_id") || "0", 10) | 0; saved = m.get("bookmarked") === "1";
          const vm = pgCoreCall("live_world_card", { postId, world: m.get("world") || "", author: m.get("author") || "", likes: m.get("likes") || "0", saved });
          hTitle.textContent = vm.title; hSub.textContent = vm.sub; saveBtn.textContent = vm.saveText; saveBtn.className = vm.saveCls;
          if (postId > 0 && loadedFor !== postId) { loadedFor = postId; loadComments(postId).catch(() => {}); }
        },
      };
    },
  });

  reg.registerView("alienpic.upload_composer", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-up"), preview = mkEl(doc, "img", "ap-up-preview"), ro = Boolean(engine.isFramedReadOnly?.());
      preview.alt = "Upload preview";
      let currentDataUrl = generateNebulaJpeg(doc, "Europa"); preview.src = currentDataUrl;
      const worldLbl = mkEl(doc, "label", "", "Alien World"), worldSel = mkEl(doc, "select");
      for (const w of pgCoreCall("live_upload_worlds").worlds || []) { const o = mkEl(doc, "option", "", w); o.value = w; worldSel.append(o); }
      worldLbl.append(worldSel);
      const capLbl = mkEl(doc, "label", "", "Caption (stored in AlienDB, auto-escaped in SafeHtml SSR)"), capIn = mkEl(doc, "input");
      capIn.type = "text"; capIn.value = "Captured live via AlienWeb multipart upload!"; capLbl.append(capIn);
      const fileLbl = mkEl(doc, "label", "", "Choose image file (optional, <= 2 MiB, or generate nebula photo)"), fileIn = mkEl(doc, "input");
      fileIn.type = "file"; fileIn.accept = "image/*"; if (ro) fileIn.disabled = true; fileLbl.append(fileIn);
      const row = mkEl(doc, "div", "ap-up-row"), genBtn = mkBtn("pg-btn", "Generate Nebula Photo"), submitBtn = mkBtn("pg-btn pg-btn-primary", "Upload Multipart -> AlienDB");
      if (ro) submitBtn.disabled = true; row.append(genBtn, submitBtn);
      const msg = mkEl(doc, "div", "ap-up-msg", ro ? "Framed read-only preview: uploads and local files are disabled." : "Uses real web.upload RFC 7578 multipart parser in Wasm.");
      root.append(preview, worldLbl, capLbl, fileLbl, row, msg);
      const regen = (w) => { currentDataUrl = generateNebulaJpeg(doc, w); preview.src = currentDataUrl; };
      st.uploadComposerApi = { prefill(world, caption) { worldSel.value = world; capIn.value = caption; regen(world); msg.textContent = `Drafted by AlienAI for ${world}. Review and click Upload to commit.`; } };
      onPrefillUpload?.(st.uploadComposerApi);
      genBtn.addEventListener("click", () => { regen(worldSel.value); msg.textContent = `Generated ${worldSel.value} JPEG preview.`; }, { signal: ctx.signal });
      worldSel.addEventListener("change", () => { if (!fileIn.files?.length) regen(worldSel.value); }, { signal: ctx.signal });
      fileIn.addEventListener("change", () => {
        if (ro) { fileIn.value = ""; return; }
        const f = fileIn.files?.[0]; if (!f) return;
        if (f.size > 2 * 1024 * 1024) { fileIn.value = ""; msg.textContent = `Image ${f.name} (${f.size} B) exceeds 2 MiB limit.`; return; }
        const reader = new FileReader();
        reader.onload = () => { currentDataUrl = String(reader.result || ""); preview.src = currentDataUrl; msg.textContent = `Selected ${f.name} (${f.size} B)`; };
        reader.readAsDataURL(f);
      }, { signal: ctx.signal });
      submitBtn.addEventListener("click", async () => {
        msg.textContent = "Uploading via RFC 7578 multipart -> AlienDB...";
        const b64 = currentDataUrl.includes(",") ? currentDataUrl.split(",")[1] : "";
        const mp = buildMultipartBody({ world: worldSel.value, caption: capIn.value.trim() || "AlienPic live upload", photoBytes: b64 ? base64ToBytes(b64) : null });
        const r = await engine.request({ method: "POST", path: "/api/posts", contentType: mp.contentType, bodyBytes: mp.bodyBytes, callerDomain: "alienpic-ui" });
        if (r.status === 201) { const j = JSON.parse(r.body); msg.textContent = `Committed post #${j.id} at AlienDB tx=#${j.tx_id}!`; ctx.emitEvent(5000000, j.id, j.tx_id, `Uploaded #${j.id} (tx=#${j.tx_id})`); }
        else msg.textContent = `Upload failed (${r.status}): ${r.body}`;
      }, { signal: ctx.signal });
      return { el: root, updateConfig() {}, setFrame: setBox(root), destroy() { const d = st.uploadComposerApi; st.uploadComposerApi = null; onPrefillUpload?.(null, d); root.replaceChildren(); } };
    },
  });

  reg.registerView("alienpic.ai_assistant", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-ai-sheet"), openBtn = mkBtn("pg-btn pg-btn-primary pg-btn-sm", "Open AlienAI Drawer");
      openBtn.addEventListener("click", () => onOpenAiPanel?.(), { signal: ctx.signal });
      root.append(mkEl(doc, "div", "ap-ai-sheet-hdr", "AlienAI Mini-GPT Agent (Zero-Server Wasm)"),
        mkEl(doc, "div", "ap-ai-sheet-sub", "Runs quantized 2L RoPE SwiGLU Mini-GPT inside a dedicated Web Worker. Use the AlienAI inspector drawer below to load or ask questions."), openBtn);
      return { el: root, updateConfig() {}, setFrame: setBox(root), destroy() { root.replaceChildren(); } };
    },
  });
}

function createFeedPusher(st, { engine, onRankFeed, onCheckDbRead }) {
  return async function pushFeedToVm(query = undefined, { callerDomain = "alienpic-ui", rankMode = null, beforeCommit = null, onCommit = null } = {}) {
    const isExplicit = query !== undefined || rankMode !== null || onCommit !== null;
    if (!isExplicit && st.explicitFilterInFlight > 0) { st.pendingBackgroundRefresh = true; return { status: 200, applied: false, body: "" }; }
    const effQuery = query !== undefined ? query : st.lastFeedQuery, mySeq = ++st.feedSeq, emit = st.syncEmit;
    if (isExplicit) { if (st.backgroundRefreshInFlight > 0) st.pendingBackgroundRefresh = true; st.explicitFilterInFlight++; } else st.backgroundRefreshInFlight++;
    const stale = () => mySeq !== st.feedSeq || st.syncEmit !== emit;
    try {
      const r = await engine.request({ method: "GET", path: "/api/feed", query: effQuery, callerDomain });
      if (r.status !== 200 || !emit || stale()) return { ...r, applied: false };
      const data = JSON.parse(r.body), basePosts = data.posts || [];
      let posts = basePosts, scoreMap = null, validateRankCommit = null;
      if (typeof onRankFeed === "function") {
        try {
          const ranked = await onRankFeed(posts, data, callerDomain, rankMode);
          if (ranked?.denied) { if (rankMode !== null) return { ...r, status: 403, body: ranked.error || "ERR_CAP_DENIED", applied: false }; }
          else if (ranked && Array.isArray(ranked.posts)) { posts = ranked.posts; scoreMap = ranked.scoreMap || null; validateRankCommit = typeof ranked.validateCommit === "function" ? ranked.validateCommit : null; }
        } catch {}
      }
      if (stale()) return { ...r, applied: false };
      if (scoreMap !== null && validateRankCommit) {
        const rc = validateRankCommit();
        if (!rc?.ok) { if (rankMode !== null && rc?.denied) return { ...r, status: 403, body: rc.error || "ERR_CAP_DENIED", applied: false }; posts = basePosts; scoreMap = null; }
      }
      if (stale()) return { ...r, applied: false };
      const dbChk = onCheckDbRead?.(callerDomain);
      if (dbChk && dbChk.ok === false) return { ...r, status: 403, body: dbChk.error || "ERR_CAP_DENIED", applied: false };
      const preChk = beforeCommit?.();
      if (preChk && preChk.ok === false) return { ...r, status: 403, body: preChk.error || "ERR_CAP_DENIED", applied: false };
      if (stale()) return { ...r, applied: false };
      const scoresObj = scoreMap ? Object.fromEntries(Array.from(scoreMap.entries(), ([k, v]) => [String(k), v])) : {};
      const syncRes = pgCoreCall("build_feed_sync", { posts, total: data.total | 0, txId: data.tx_id | 0, scores: scoresObj, hasScores: scoreMap !== null }, 262144);
      for (const [a0, a1, a2, s] of syncRes.events || []) emit(a0, a1, a2, s);
      st.lastFeedQuery = effQuery; onCommit?.();
      return { ...r, applied: true };
    } finally {
      if (isExplicit) { if (--st.explicitFilterInFlight === 0 && st.pendingBackgroundRefresh) { st.pendingBackgroundRefresh = false; queueMicrotask(() => { pushFeedToVm().catch(() => {}); }); } }
      else st.backgroundRefreshInFlight--;
    }
  };
}

/** Create the configured AlienWebHost wired to the in-browser AlienWeb + AlienDB + Alien-ML Wasm stack. */
export function createLiveAlienPicHost({
  vmInstance, mount, engine, assetBase = "./assets/",
  onOpenSsr = null, onSyncBridgeReady = null, onRankFeed = null,
  onOpenAiPanel = null, onPrefillUpload = null, onCheckDbRead = null,
  win = window, doc = document, measurer, raf, timers, now,
} = {}) {
  const reg = installStandardServices(new AlienWebNativeRegistry(), { navigator: win.navigator, document: doc });
  const st = { syncEmit: null, uploadComposerApi: null, lastFeedQuery: "", feedSeq: 0, explicitFilterInFlight: 0, backgroundRefreshInFlight: 0, pendingBackgroundRefresh: false };
  const pushFeedToVm = createFeedPusher(st, { engine, onRankFeed, onCheckDbRead });
  registerLiveViews(reg, st, { doc, engine, onOpenSsr, onSyncBridgeReady, onOpenAiPanel, onPrefillUpload, pushFeedToVm });
  const pendingTimers = new Set(), clearT = timers?.clearTimeout || clearTimeout;
  if (mount) {
    mount.amHook = (n, r) => {
      if (n.s[104] === "chrome:root" && n.p[1]) mount.dataset.amSurface = (n.p[1] >>> 24) < 80 ? "dark" : "light";
      if (n.kind !== 7 || !n.s[102]?.startsWith("icon:")) return r.el;
      const nm = n.s[102].slice(5); let el = r.el;
      if (el.tagName === "IMG") {
        const sp = mkEl(doc, "span", ""); Object.assign(sp.style, { position: "absolute", display: "flex" }); sp.dataset.amId = n.id;
        el.parentNode?.insertBefore ? el.parentNode.insertBefore(sp, el) : el.parentNode?.appendChild(sp);
        el.remove?.(); el = r.el = r.box = sp;
      }
      if (el.dataset.amIcon !== nm) {
        el.dataset.amIcon = nm;
        const d = doc?.createElementNS ? pgCoreCall("live_icon_path", { name: nm }).d : "";
        if (d) { const sv = mkSvg(doc, "svg", { viewBox: "0 0 24 24" }); sv.append(mkSvg(doc, "path", { d, fill: "none", stroke: "currentColor", "stroke-width": 2 })); el.replaceChildren(sv); }
      }
      return el;
    };
  }
  const host = new AlienWebHost({
    wasm: vmInstance, mount, win, doc, navigator: win.navigator, history: win.history,
    measurer, raf, timers, now, profile: 2, policy: PLAYGROUND_POLICY_MASK, tier: 2, registry: reg,
    assetUrl: (id) => engine.getMediaUrl(id) || (SAFE_ASSET_RE.test(id) ? `${assetBase}${id}.jpg` : ""),
    effects: {
      1(payload, ctx) {
        const t = (timers?.setTimeout || setTimeout)(() => { pendingTimers.delete(t); if (host.state === "READY") host.enqueue({ kind: 8, arg1: ctx.id, arg3: ctx.codeEpoch }); }, Math.max(0, Math.min(60000, parseInt(asText(payload), 10) || 0)));
        pendingTimers.add(t);
      },
      3() { try { win.navigator?.vibrate?.(12); } catch {} },
      async 4(payload, ctx) {
        try {
          const { method, path, query } = pgCoreCall("parse_effect4", { text: asText(payload) });
          if (method === "GET" && path === "/api/feed") {
            const r = await pushFeedToVm(query);
            ctx.complete(r.applied ? 0 : -1, r.applied ? `Feed tx=#${r.txId}` : (r.status === 200 ? "Superseded" : `HTTP ${r.status}`));
            return;
          }
          const r = await engine.request({ method, path, query, callerDomain: "alienpic-ui" });
          if (r.status >= 200 && r.status < 300) {
            const body = JSON.parse(r.body);
            if (path.endsWith("/like") || path.endsWith("/bookmark")) await pushFeedToVm(st.lastFeedQuery);
            ctx.complete(0, `${path.split("/").pop()} ok (tx=#${body.tx_id ?? r.txId})`);
          } else ctx.complete(-r.status, `HTTP ${r.status}`);
        } catch (e) { ctx.complete(-1, String(e?.message || e).slice(0, 120)); }
      },
    },
  });
  const origDestroy = host.destroy.bind(host);
  host.destroy = () => { for (const t of pendingTimers) clearT(t); pendingTimers.clear(); origDestroy(); };
  host.pushFeedToVm = pushFeedToVm;
  host.syncThemeToVm = (isLight) => st.syncEmit?.(7000000, isLight ? 1 : 0, 0, "");
  host.syncWorldFilterToVm = (worldIdx) => st.syncEmit?.(8000000, worldIdx | 0, 0, "");
  return host;
}

export { SAFE_ASSET_RE, PLAYGROUND_POLICY_MASK, SVG_NS, asText, mkEl, mkSvg, generateNebulaJpeg };
