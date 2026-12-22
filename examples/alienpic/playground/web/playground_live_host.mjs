// examples/alienpic/playground/web/playground_live_host.mjs
// Thin DOM/Canvas Touch host shim backed by Pure-Alien pg_live_core.aln (Profile B CSP compliant).

import { AlienWebHost } from "./am_web_host.mjs";
import { AlienWebNativeRegistry, installStandardServices, scanFlatJson } from "./am_web_native.mjs";
import { base64ToBytes } from "./playground_wasm_rt.mjs";
import { pgBuildMultipart, pgCoreCall } from "./playground_core_bridge.mjs";

const SAFE_ASSET_RE = /^[A-Za-z0-9_-]{1,64}$/;
const PLAYGROUND_POLICY_MASK = 1 | 2 | 4 | 8 | 16 | 32;
const SVG_NS = "http://www.w3.org/2000/svg";
const TD = new TextDecoder();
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
export function packFeedItemEvent(post) {
  return pgCoreCall("pack_feed_event", { post: post || {} }).event;
}

/** Construct exact binary RFC 7578 multipart/form-data bytes via Pure-Alien pg_live_core.aln. */
export function buildMultipartBody({ world, caption, photoBytes = null }) {
  const seeds = [];
  for (let i = 0; i < 8; i++) {
    if (globalThis.crypto?.getRandomValues) {
      const b = new Uint8Array(12);
      globalThis.crypto.getRandomValues(b);
      seeds.push(Array.from(b, (x) => x.toString(16).padStart(2, "0")).join(""));
    } else {
      seeds.push(Math.random().toString(16).slice(2) + Date.now().toString(16));
    }
  }
  const fallback = `----AlienPic_${Date.now()}_${Math.random().toString(36).slice(2)}`;
  return pgBuildMultipart({ world: String(world ?? ""), caption: String(caption ?? ""), seeds, fallback }, photoBytes);
}

/** Render a crisp Alien-branded SVG bar chart for the Warehouse world conversion funnel. */
export function renderFunnelChartSvg(doc, container, funnelRows) {
  renderSvgSpec(doc, container, pgCoreCall("funnel_chart_spec", { rows: funnelRows || [] }));
}

/** Render a live Alien-ML SVG Loss & Validation AUC curve. */
export function renderMlCurveSvg(doc, container, history, baselineAuc = 0.58) {
  renderSvgSpec(doc, container, pgCoreCall("ml_curve_spec", { history: history || [], baselineAuc }));
}

/** Build a small synthetic alien nebula JPEG data URL for 1-click upload testing in the browser. */
function generateNebulaJpeg(doc, worldName) {
  const c = doc.createElement("canvas");
  c.width = 480; c.height = 360;
  const ctx = c.getContext("2d");
  const palettes = {
    Europa: ["#0F172A", "#0D9488", "#5EEAD4"], Mars: ["#1C0F0A", "#C2410C", "#FDBA74"],
    Kepler: ["#0F172A", "#4F46E5", "#C084FC"], Pandora: ["#052E16", "#0D9488", "#6EE7B7"],
    Titan: ["#1C1917", "#B45309", "#FDE047"], Gliese: ["#1E1B4B", "#DB2777", "#F9A8D4"],
  };
  const [c0, c1, c2] = palettes[worldName] || palettes.Europa;
  const g = ctx.createLinearGradient(0, 0, 480, 360);
  g.addColorStop(0, c0); g.addColorStop(0.55, c1); g.addColorStop(1, c2);
  ctx.fillStyle = g; ctx.fillRect(0, 0, 480, 360);
  ctx.fillStyle = "rgba(255,255,255,0.85)";
  for (let i = 0; i < 45; i++) {
    ctx.beginPath();
    ctx.arc((i * 97 + worldName.length * 31) % 470 + 5, (i * 53 + 19) % 210 + 5, (i % 3) + 1, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.fillStyle = "rgba(15,23,42,0.58)";
  ctx.beginPath(); ctx.moveTo(0, 360); ctx.lineTo(0, 250);
  ctx.quadraticCurveTo(160, 190, 290, 260); ctx.quadraticCurveTo(400, 300, 480, 230);
  ctx.lineTo(480, 360); ctx.closePath(); ctx.fill();
  ctx.fillStyle = "#F8FAFC"; ctx.font = "bold 20px system-ui, sans-serif";
  ctx.fillText(`${worldName} Live Capture`, 22, 330);
  return c.toDataURL("image/jpeg", 0.82);
}

/** Create the configured AlienWebHost wired to the in-browser AlienWeb + AlienDB + Alien-ML Wasm stack. */
export function createLiveAlienPicHost({
  vmInstance, mount, engine, assetBase = "./assets/",
  onOpenSsr = null, onSyncBridgeReady = null, onRankFeed = null,
  onOpenAiPanel = null, onPrefillUpload = null, onCheckDbRead = null,
  win = window, doc = document, measurer, raf, timers, now,
} = {}) {
  const reg = installStandardServices(new AlienWebNativeRegistry(), { navigator: win.navigator, document: doc });
  let syncEmit = null, uploadComposerApi = null;
  const setBox = (el) => (w, h) => { el.style.width = `${w}px`; el.style.height = `${h}px`; };

  reg.registerView("alienpic.sync_bridge", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-sync");
      const left = mkEl(doc, "span", "", "");
      const txt = mkEl(doc, "span", "", "AlienDB Wasm Ready");
      left.append(mkEl(doc, "span", "ap-sync-dot", "* "), txt);
      const right = mkEl(doc, "span", "", "WAL 0 B");
      root.append(left, right);
      syncEmit = (a0, a1, a2, s = "") => ctx.emitEvent(a0, a1, a2, s);
      onSyncBridgeReady?.(syncEmit);
      queueMicrotask(() => { pushFeedToVm().catch(() => {}); });
      return {
        el: root, setFrame: setBox(root),
        updateConfig(cfg) {
          const m = scanFlatJson(cfg);
          if (m) txt.textContent = `AlienDB tx=#${m.get("tx") || "0"} \u00b7 ${m.get("posts") || "0"} posts`;
          right.textContent = `WAL ${engine.getStorageStats().walBytes}B \u00b7 0 server`;
        },
        destroy() { syncEmit = null; root.replaceChildren(); },
      };
    },
  });

  reg.registerView("alienpic.world_card", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-wc");
      const top = mkEl(doc, "div", "ap-wc-top"), titles = mkEl(doc, "div");
      const hTitle = mkEl(doc, "div", "ap-wc-title"), hSub = mkEl(doc, "div", "ap-wc-sub");
      titles.append(hTitle, hSub);
      const acts = mkEl(doc, "div", "ap-wc-actions");
      const saveBtn = mkEl(doc, "button", "ap-wc-btn", "Save"); saveBtn.type = "button";
      const ssrBtn = mkEl(doc, "button", "ap-wc-btn", "SSR /p/:id"); ssrBtn.type = "button";
      acts.append(saveBtn, ssrBtn); top.append(titles, acts);
      const cmtsEl = mkEl(doc, "div", "ap-wc-cmts"), form = mkEl(doc, "div", "ap-wc-form");
      const input = mkEl(doc, "input", "ap-wc-input"); input.type = "text"; input.placeholder = "Add a comment to AlienDB...";
      const sendBtn = mkEl(doc, "button", "ap-wc-btn", "Post"); sendBtn.type = "button";
      form.append(input, sendBtn); root.append(top, cmtsEl, form);
      let postId = 0, saved = false, loadedFor = -1, commentSeq = 0;

      async function loadComments(pid) {
        const mySeq = ++commentSeq;
        const r = await engine.request({ method: "GET", path: `/api/posts/${pid}` });
        if (r.status !== 200 || mySeq !== commentSeq || pid !== postId || ctx.signal?.aborted) return;
        const list = JSON.parse(r.body).comments || [];
        cmtsEl.replaceChildren(...(list.length ? list.map((c) => mkEl(doc, "div", "ap-wc-cmt", `${c.author}: ${c.body}`))
          : [mkEl(doc, "div", "ap-wc-cmt", "No comments yet. Write one below!")]));
      }
      saveBtn.addEventListener("click", (ev) => ctx.emitEvent(1, postId, 0, JSON.stringify({ bookmarked: saved ? "0" : "1" }), ev), { signal: ctx.signal });
      ssrBtn.addEventListener("click", () => onOpenSsr?.(postId), { signal: ctx.signal });
      sendBtn.addEventListener("click", async () => {
        const text = input.value.trim(), targetPid = postId;
        if (!text || !targetPid) return;
        input.value = "";
        const r = await engine.request({ method: "POST", path: `/api/posts/${targetPid}/comments`, body: JSON.stringify({ body: text }) });
        if (r.status === 201) { if (targetPid === postId && !ctx.signal?.aborted) await loadComments(targetPid); await pushFeedToVm(); }
      }, { signal: ctx.signal });

      return {
        el: root, setFrame: setBox(root), destroy() { root.replaceChildren(); },
        updateConfig(cfg) {
          const m = scanFlatJson(cfg);
          if (!m) return;
          postId = parseInt(m.get("post_id") || "0", 10) | 0;
          saved = m.get("bookmarked") === "1";
          hTitle.textContent = `${m.get("world") || "World"} \u00b7 Post #${postId}`;
          hSub.textContent = `${m.get("author") || "@nova"} \u00b7 ${m.get("likes") || "0"} likes \u00b7 AlienDB + AlienGraph`;
          saveBtn.textContent = saved ? "Saved *" : "Save";
          saveBtn.className = saved ? "ap-wc-btn ap-wc-saved" : "ap-wc-btn";
          if (postId > 0 && loadedFor !== postId) { loadedFor = postId; loadComments(postId).catch(() => {}); }
        },
      };
    },
  });

  reg.registerView("alienpic.upload_composer", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-up"), preview = mkEl(doc, "img", "ap-up-preview");
      preview.alt = "Upload preview";
      let currentDataUrl = generateNebulaJpeg(doc, "Europa");
      preview.src = currentDataUrl;
      const worldLbl = mkEl(doc, "label", "", "Alien World"), worldSel = mkEl(doc, "select");
      for (const w of ["Europa", "Mars", "Kepler", "Pandora", "Titan", "Gliese"]) {
        const opt = mkEl(doc, "option", "", w); opt.value = w; worldSel.append(opt);
      }
      worldLbl.append(worldSel);
      const capLbl = mkEl(doc, "label", "", "Caption (stored in AlienDB, auto-escaped in SafeHtml SSR)");
      const capIn = mkEl(doc, "input"); capIn.type = "text"; capIn.value = "Captured live via AlienWeb multipart upload!";
      capLbl.append(capIn);
      const fileLbl = mkEl(doc, "label", "", "Choose image file (optional, <= 2 MiB, or generate nebula photo)");
      const fileIn = mkEl(doc, "input"); fileIn.type = "file"; fileIn.accept = "image/*";
      const ro = Boolean(engine.isFramedReadOnly?.());
      if (ro) fileIn.disabled = true;
      fileLbl.append(fileIn);
      const row = mkEl(doc, "div", "ap-up-row");
      const genBtn = mkEl(doc, "button", "pg-btn", "Generate Nebula Photo"); genBtn.type = "button";
      const submitBtn = mkEl(doc, "button", "pg-btn pg-btn-primary", "Upload Multipart -> AlienDB"); submitBtn.type = "button";
      if (ro) submitBtn.disabled = true;
      row.append(genBtn, submitBtn);
      const msg = mkEl(doc, "div", "ap-up-msg", ro ? "Framed read-only preview: uploads and local files are disabled." : "Uses real web.upload RFC 7578 multipart parser in Wasm.");
      root.append(preview, worldLbl, capLbl, fileLbl, row, msg);

      uploadComposerApi = {
        prefill(world, caption) {
          worldSel.value = world; capIn.value = caption;
          currentDataUrl = generateNebulaJpeg(doc, world); preview.src = currentDataUrl;
          msg.textContent = `Drafted by AlienAI for ${world}. Review and click Upload to commit.`;
        },
      };
      onPrefillUpload?.(uploadComposerApi);
      genBtn.addEventListener("click", () => { currentDataUrl = generateNebulaJpeg(doc, worldSel.value); preview.src = currentDataUrl; msg.textContent = `Generated ${worldSel.value} JPEG preview.`; }, { signal: ctx.signal });
      worldSel.addEventListener("change", () => { if (!fileIn.files?.length) { currentDataUrl = generateNebulaJpeg(doc, worldSel.value); preview.src = currentDataUrl; } }, { signal: ctx.signal });
      fileIn.addEventListener("change", () => {
        if (ro) { fileIn.value = ""; return; }
        const f = fileIn.files?.[0];
        if (!f) return;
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
        if (r.status === 201) {
          const j = JSON.parse(r.body);
          msg.textContent = `Committed post #${j.id} at AlienDB tx=#${j.tx_id}!`;
          ctx.emitEvent(5000000, j.id, j.tx_id, `Uploaded #${j.id} (tx=#${j.tx_id})`);
        } else msg.textContent = `Upload failed (${r.status}): ${r.body}`;
      }, { signal: ctx.signal });

      return {
        el: root, updateConfig() {}, setFrame: setBox(root),
        destroy() { const dead = uploadComposerApi; uploadComposerApi = null; onPrefillUpload?.(null, dead); root.replaceChildren(); },
      };
    },
  });

  reg.registerView("alienpic.ai_assistant", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-ai-sheet");
      root.append(
        mkEl(doc, "div", "ap-ai-sheet-hdr", "AlienAI Mini-GPT Agent (Zero-Server Wasm)"),
        mkEl(doc, "div", "ap-ai-sheet-sub", "Runs quantized 2L RoPE SwiGLU Mini-GPT inside a dedicated Web Worker. Use the AlienAI inspector drawer below to load or ask questions."),
      );
      const openBtn = mkEl(doc, "button", "pg-btn pg-btn-primary pg-btn-sm", "Open AlienAI Drawer"); openBtn.type = "button";
      openBtn.addEventListener("click", () => onOpenAiPanel?.(), { signal: ctx.signal });
      root.append(openBtn);
      return { el: root, updateConfig() {}, setFrame: setBox(root), destroy() { root.replaceChildren(); } };
    },
  });

  let lastFeedQuery = "", feedSeq = 0, explicitFilterInFlight = 0, backgroundRefreshInFlight = 0, pendingBackgroundRefresh = false;
  async function pushFeedToVm(query = undefined, { callerDomain = "alienpic-ui", rankMode = null, beforeCommit = null, onCommit = null } = {}) {
    const isExplicit = query !== undefined || rankMode !== null || onCommit !== null;
    if (!isExplicit && explicitFilterInFlight > 0) { pendingBackgroundRefresh = true; return { status: 200, applied: false, body: "" }; }
    const effQuery = query !== undefined ? query : lastFeedQuery;
    const mySeq = ++feedSeq, emit = syncEmit;
    if (isExplicit) { if (backgroundRefreshInFlight > 0) pendingBackgroundRefresh = true; explicitFilterInFlight++; }
    else backgroundRefreshInFlight++;
    try {
      const r = await engine.request({ method: "GET", path: "/api/feed", query: effQuery, callerDomain });
      if (r.status !== 200 || !emit || mySeq !== feedSeq || syncEmit !== emit) return { ...r, applied: false };
      const data = JSON.parse(r.body);
      const basePosts = data.posts || [];
      let posts = basePosts, scoreMap = null, validateRankCommit = null;
      if (typeof onRankFeed === "function") {
        try {
          const ranked = await onRankFeed(posts, data, callerDomain, rankMode);
          if (ranked?.denied) {
            if (rankMode !== null) return { ...r, status: 403, body: ranked.error || "ERR_CAP_DENIED", applied: false };
          } else if (ranked && Array.isArray(ranked.posts)) {
            posts = ranked.posts; scoreMap = ranked.scoreMap || null;
            validateRankCommit = typeof ranked.validateCommit === "function" ? ranked.validateCommit : null;
          }
        } catch { /* fall back to unranked order */ }
      }
      if (mySeq !== feedSeq || syncEmit !== emit) return { ...r, applied: false };
      if (scoreMap !== null && validateRankCommit) {
        const rc = validateRankCommit();
        if (!rc?.ok) {
          if (rankMode !== null && rc?.denied) return { ...r, status: 403, body: rc.error || "ERR_CAP_DENIED", applied: false };
          posts = basePosts; scoreMap = null;
        }
      }
      if (mySeq !== feedSeq || syncEmit !== emit) return { ...r, applied: false };
      const dbChk = onCheckDbRead?.(callerDomain);
      if (dbChk && dbChk.ok === false) return { ...r, status: 403, body: dbChk.error || "ERR_CAP_DENIED", applied: false };
      const chk = beforeCommit?.();
      if (chk && chk.ok === false) return { ...r, status: 403, body: chk.error || "ERR_CAP_DENIED", applied: false };
      if (mySeq !== feedSeq || syncEmit !== emit) return { ...r, applied: false };
      const scoresObj = scoreMap ? Object.fromEntries(Array.from(scoreMap.entries(), ([k, v]) => [String(k), v])) : {};
      const syncRes = pgCoreCall("build_feed_sync", { posts, total: data.total | 0, txId: data.tx_id | 0, scores: scoresObj, hasScores: scoreMap !== null }, 262144);
      for (const [a0, a1, a2, s] of syncRes.events || []) emit(a0, a1, a2, s);
      lastFeedQuery = effQuery;
      onCommit?.();
      return { ...r, applied: true };
    } finally {
      if (isExplicit) {
        explicitFilterInFlight--;
        if (explicitFilterInFlight === 0 && pendingBackgroundRefresh) { pendingBackgroundRefresh = false; queueMicrotask(() => { pushFeedToVm().catch(() => {}); }); }
      } else backgroundRefreshInFlight--;
    }
  }

  const pendingTimers = new Set();
  const clearT = timers?.clearTimeout || clearTimeout;
  if (mount) {
    const icons = { feed: "M4 5h16v14H4zM4 15l4-4 3 3 4-4 5 5", worlds: "M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM2 12h20", studio: "M4 6h16M4 12h16M4 18h16" };
    mount.amHook = (n, r) => {
      if (n.s[104] === "chrome:root" && n.p[1]) mount.dataset.amSurface = (n.p[1] >>> 24) < 80 ? "dark" : "light";
      if (n.kind !== 7 || !n.s[102]?.startsWith("icon:")) return r.el;
      const nm = n.s[102].slice(5);
      let el = r.el;
      if (el.tagName === "IMG") {
        const sp = mkEl(doc, "span", "");
        Object.assign(sp.style, { position: "absolute", display: "flex" });
        sp.dataset.amId = n.id;
        el.parentNode?.insertBefore ? el.parentNode.insertBefore(sp, el) : el.parentNode?.appendChild(sp);
        el.remove?.(); el = r.el = r.box = sp;
      }
      if (el.dataset.amIcon !== nm) {
        el.dataset.amIcon = nm;
        if (icons[nm] && doc?.createElementNS) {
          const sv = mkSvg(doc, "svg", { viewBox: "0 0 24 24" });
          sv.append(mkSvg(doc, "path", { d: icons[nm], fill: "none", stroke: "currentColor", "stroke-width": 2 }));
          el.replaceChildren(sv);
        }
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
        const ms = Math.max(0, Math.min(60000, parseInt(asText(payload), 10) || 0));
        const t = (timers?.setTimeout || setTimeout)(() => {
          pendingTimers.delete(t);
          if (host.state === "READY") host.enqueue({ kind: 8, arg1: ctx.id, arg3: ctx.codeEpoch });
        }, ms);
        pendingTimers.add(t);
      },
      3() { try { win.navigator?.vibrate?.(12); } catch { /* ignore */ } },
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
            if (path.endsWith("/like") || path.endsWith("/bookmark")) await pushFeedToVm(lastFeedQuery);
            ctx.complete(0, `${path.split("/").pop()} ok (tx=#${body.tx_id ?? r.txId})`);
          } else ctx.complete(-r.status, `HTTP ${r.status}`);
        } catch (e) { ctx.complete(-1, String(e?.message || e).slice(0, 120)); }
      },
    },
  });

  const origDestroy = host.destroy.bind(host);
  host.destroy = () => { for (const t of pendingTimers) clearT(t); pendingTimers.clear(); origDestroy(); };
  host.pushFeedToVm = pushFeedToVm;
  host.syncThemeToVm = (isLight) => syncEmit?.(7000000, isLight ? 1 : 0, 0, "");
  host.syncWorldFilterToVm = (worldIdx) => syncEmit?.(8000000, worldIdx | 0, 0, "");
  return host;
}

export { SAFE_ASSET_RE, PLAYGROUND_POLICY_MASK, SVG_NS, asText, mkEl, mkSvg, generateNebulaJpeg };
