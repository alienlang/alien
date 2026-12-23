// examples/alienpic/playground/web/playground_live_host.mjs
// Thin DOM/Canvas Touch host shim over Pure-Alien pg_live_core.aln (Profile B CSP).

import { AlienWebHost } from "./am_web_host.mjs";
import { AlienWebNativeRegistry, installStandardServices, scanFlatJson } from "./am_web_native.mjs";
import { base64ToBytes } from "./playground_wasm_rt.mjs";
import { buildTree, pgBuildMultipart, pgCoreCall, pgRunScript } from "./playground_core_bridge.mjs";

const SAFE_ASSET_RE = /^[A-Za-z0-9_-]{1,64}$/;
const PLAYGROUND_POLICY_MASK = 1 | 2 | 4 | 8 | 16 | 32;
const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { ignoreBOM: true });
const WEBCRYPTO = globalThis.crypto ?? (await import("node:crypto")).webcrypto; // Node 18
const asText = (p) => (p instanceof Uint8Array ? TD.decode(p) : String(p ?? ""));
const clampUtf8 = (s, n, b = new Uint8Array(n)) => TD.decode(b.subarray(0, TE.encodeInto(String(s), b).written));
const safe = (f, d) => { try { return f(); } catch { return d; } }; // a throwing getter yields d
const deny = (x, e = x.error) => ({ denied: true, error: typeof e === "string" ? clampUtf8(e, 1024) : "" });

/** Pack one AlienDB post as an AM_EV_NATIVE_EVENT (Pure-Alien pg_live_core). */
export function packFeedItemEvent(post) { return pgCoreCall("pack_feed_event", { post: post || {} }).event; }

/** Exact binary RFC 7578 multipart/form-data bytes (Pure-Alien pg_live_core). */
export function buildMultipartBody({ world, caption, photoBytes = null }) {
  const rnd = WEBCRYPTO.getRandomValues(new Uint8Array(112)); // 8 x 12 B boundary seeds + 16 B fallback
  return pgBuildMultipart({ world: String(world ?? ""), caption: String(caption ?? ""), rnd: [...rnd] }, photoBytes);
}

/** Render the Warehouse world conversion funnel as an Alien-branded SVG bar chart. */
export function renderFunnelChartSvg(doc, container, funnelRows) {
  container.replaceChildren(buildTree(doc, pgCoreCall("funnel_chart_spec", { rows: funnelRows || [] }).tree));
}

/** Render a live Alien-ML SVG Loss & Validation AUC curve. */
export function renderMlCurveSvg(doc, container, history, baselineAuc = 0.58) {
  container.replaceChildren(buildTree(doc, pgCoreCall("ml_curve_spec", { history: history || [], baselineAuc }).tree));
}

const CANVAS_OPS = new Set(["fillRect", "beginPath", "arc", "fill", "moveTo", "lineTo", "quadraticCurveTo", "closePath",
  "fillText"]);

/** Run the Pure-Alien nebula Canvas 2D op list (allowlisted ops only) for the 1-click upload preview. */
function generateNebulaJpeg(doc, worldName) {
  const { ops = [] } = pgCoreCall("live_nebula_spec", { world: String(worldName || "Europa") });
  const c = doc.createElement("canvas"); c.width = 480; c.height = 360;
  const ctx = c.getContext("2d");
  for (const [op, ...a] of ops) {
    if (op === "gradient") {
      const g = ctx.createLinearGradient(0, 0, 480, 360);
      a.forEach(([at, col]) => g.addColorStop(at, col)); ctx.fillStyle = g;
    } else if (op === "fillStyle" || op === "font") ctx[op] = a[0];
    else if (CANVAS_OPS.has(op)) ctx[op](...a);
  }
  return c.toDataURL("image/jpeg", 0.82);
}

function registerLiveViews(reg, st, { doc, engine, onOpenSsr, onSyncBridgeReady, onOpenAiPanel, onPrefillUpload, pushFeedToVm }) {
  const setBox = (el) => (w, h) => { el.style.width = `${w}px`; el.style.height = `${h}px`; };
  const ro = Boolean(engine.isFramedReadOnly?.()), viewTree = (v) => pgCoreCall("live_view_tree", { view: v, ro }).tree;
  const view = (v, onAct = null, refs = {}) => [buildTree(doc, viewTree(v), onAct, refs), refs];

  reg.registerView("alienpic.sync_bridge", {
    create(_kind, ctx) {
      const [root, { txt, right }] = view("sync");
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
      const [root, { hTitle, hSub, saveBtn, ssrBtn, cmtsEl, input, sendBtn }] = view("world_card");
      let postId = 0, saved = false, loadedFor = -1, commentSeq = 0;

      async function loadComments(pid) {
        const mySeq = ++commentSeq, r = await engine.request({ method: "GET", path: `/api/posts/${pid}` });
        if (r.status !== 200 || mySeq !== commentSeq || pid !== postId || ctx.signal?.aborted) return;
        const c = pgCoreCall("live_comments", { body: r.body }); // a malformed reply renders no comments
        cmtsEl.replaceChildren(...(Array.isArray(c?.kids) ? c.kids : []).map((n) => buildTree(doc, n)));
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
      const [root, { preview, worldSel, capIn, fileIn, genBtn, submitBtn, msg }] = view("upload");
      let currentDataUrl = generateNebulaJpeg(doc, "Europa"); preview.src = currentDataUrl;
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
        const u = pgCoreCall("live_upload_reply", { status: r.status, body: r.body });
        msg.textContent = u.text;
        if (Array.isArray(u.ev)) ctx.emitEvent(...u.ev);
      }, { signal: ctx.signal });
      return { el: root, updateConfig() {}, setFrame: setBox(root), destroy() { const d = st.uploadComposerApi; st.uploadComposerApi = null; onPrefillUpload?.(null, d); root.replaceChildren(); } };
    },
  });

  reg.registerView("alienpic.ai_assistant", {
    create(_kind, ctx) {
      const [root] = view("ai", () => { if (!ctx.signal?.aborted) onOpenAiPanel?.(); });
      return { el: root, updateConfig() {}, setFrame: setBox(root), destroy() { root.replaceChildren(); } };
    },
  });
}

function createFeedPusher(st, { engine, onRankFeed, onCheckDbRead }) {
  return async function pushFeedToVm(query = undefined, { callerDomain = "alienpic-ui", rankMode = null,
    beforeCommit = null, onCommit = null } = {}) { // in-flight bookkeeping here; Pure-Alien "feed_push" body
    const isExplicit = query !== undefined || rankMode !== null || onCommit !== null;
    if (!isExplicit && st.explicitFilterInFlight > 0) { st.pendingBackgroundRefresh = true; return { status: 200, applied: false, body: "" }; }
    const effQuery = query !== undefined ? query : st.lastFeedQuery, mySeq = ++st.feedSeq, emit = st.syncEmit;
    if (isExplicit) { if (st.backgroundRefreshInFlight > 0) st.pendingBackgroundRefresh = true; st.explicitFilterInFlight++; } else st.backgroundRefreshInFlight++;
    let r, data, validate, denied = false, last, rk;
    try {
      const args = { rankMode, hasRank: typeof onRankFeed === "function" };
      const res = await pgRunScript("app_script", "feed_push", args, {
        req: async () => {
          r = await engine.request({ method: "GET", path: "/api/feed", query: effQuery, callerDomain });
          return { status: r.status };
        },
        parse: () => safe(() => (data = JSON.parse(r.body)), null), // bad JSON: 502
        rank: async () => {
          rk = last.k;
          try { // only what feed_push reads
            const ranked = await onRankFeed(data.posts, data, callerDomain, rankMode);
            if ((denied = !!ranked?.denied)) return deny(ranked); // truthy, read first
            const posts = ranked && typeof ranked === "object" ? ranked.posts : 0; // non-array: rest unread
            if (!Array.isArray(posts)) return {};
            const { scores, validateCommit: vc } = ranked;
            return { posts, scores, hasVal: typeof (validate = vc) === "function" };
          } catch { return denied ? { denied } : {}; } // still 403
        },
        validate: (x = validate(), no = safe(() => !!x?.denied, true),
          later = safe(() => typeof x?.then === "function" && Promise.resolve(x).catch(() => {}), 1)) => // sync
          (no ? safe(() => deny(x), { denied: no }) // a denial wins before ok is read
            : { ok: safe(() => !later && typeof x === "object" && Object.hasOwn(x ?? 0, "ok") && x.ok === true) }),
        dbChk: () => onCheckDbRead?.(callerDomain), pre: () => beforeCommit?.(),
        emit: (events) => { for (const [a0, a1, a2, s] of events) emit(a0, a1, a2, s); },
        commit: () => { st.lastFeedQuery = effQuery; onCommit?.(); },
      }, () => ({ stale: mySeq !== st.feedSeq || st.syncEmit !== emit, emitOk: !!emit }),
      (op, p, rank = p.k === rk, res = rank ? (denied ? { denied } : {}) : p.res) => { // failed resumes retry on rk
        try { return (last = pgCoreCall(op, p)); } catch (e) { if (!rk || !(rank || e instanceof RangeError)) throw e; }
        const bare = p.k.pc < 5 && typeof rankMode === "string" && p.res?.denied; // explicit 403: drop the feed
        return pgCoreCall(op, { ...p, k: { ...p.k, v: bare ? { $s: "feed_push", rankMode: "1" } : rk.v }, res });
      });
      if (res.scriptFailed) return { ...r, status: 500, body: res.error, applied: false }; // never "Superseded"
      return { ...r, ...res };
    } finally {
      if (isExplicit) { if (--st.explicitFilterInFlight === 0 && st.pendingBackgroundRefresh) { st.pendingBackgroundRefresh = false; queueMicrotask(() => { pushFeedToVm().catch(() => {}); }); } }
      else st.backgroundRefreshInFlight--;
    }
  };
}

/** Create the AlienWebHost wired to the in-browser AlienWeb + AlienDB + Alien-ML Wasm stack. */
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
        const sp = buildTree(doc, { tag: "span" }); sp.dataset.amId = n.id;
        Object.assign(sp.style, { position: "absolute", display: "flex" });
        el.parentNode?.insertBefore ? el.parentNode.insertBefore(sp, el) : el.parentNode?.appendChild(sp);
        el.remove?.(); el = r.el = r.box = sp;
      }
      if (el.dataset.amIcon !== nm) {
        el.dataset.amIcon = nm;
        const ic = doc?.createElementNS ? pgCoreCall("live_icon_path", { name: nm }) : {};
        if (ic.tree) el.replaceChildren(buildTree(doc, ic.tree));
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
      async 4(payload, ctx) { // Pure-Alien "effect4": feed refresh via the pusher, else the engine
        let completed = false;
        const complete = (code, msg) => { if (!completed) { completed = true; ctx.complete(code, msg); } };
        try {
          const r = await pgRunScript("app_script", "effect4", { text: asText(payload) }, {
            feed: (q) => pushFeedToVm(q ?? st.lastFeedQuery), complete,
            req: (method, path, query) => engine.request({ method, path, query, callerDomain: "alienpic-ui" }),
          });
          if (r.ok === false) complete(-1, clampUtf8(r.error || "effect failed", 120));
        } catch (e) { complete(-1, clampUtf8(e?.message || e, 120)); }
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
