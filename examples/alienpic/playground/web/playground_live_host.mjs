// examples/alienpic/playground/web/playground_live_host.mjs
// Live AlienPic Touch host wiring, SVG analytics charts, multipart upload builder,
// and DOM helpers extracted from playground_app.mjs (Profile B CSP compliant).

import { AlienWebHost } from "./am_web_host.mjs";
import { AlienWebNativeRegistry, installStandardServices, scanFlatJson } from "./am_web_native.mjs";

const SAFE_ASSET_RE = /^[A-Za-z0-9_-]{1,64}$/;
const PLAYGROUND_POLICY_MASK = 1 | 2 | 4 | 8 | 16 | 32; // All AM_CAP_*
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

/** Truncate UTF-8 string safely on Unicode codepoint boundaries to <= maxBytes. */
function clampUtf8(s, maxBytes) {
  const te = new TextEncoder();
  let out = "";
  let bytes = 0;
  for (const ch of String(s ?? "")) {
    const n = te.encode(ch).length;
    if (bytes + n > maxBytes) break;
    out += ch;
    bytes += n;
  }
  return out;
}

/** Pack one AlienDB post safely into the 3-int + 1-str AM_EV_NATIVE_EVENT format expected by alienpic_live.aln. */
export function packFeedItemEvent(post) {
  const photo = clampUtf8(String(post.photo || "photo_0").replace(/[^A-Za-z0-9_-]/g, ""), 120) || "photo_0";
  const author = clampUtf8(String(post.author || "@nova").replace(/["\\\x00-\x1f]/g, ""), 120) || "@nova";
  const caption = clampUtf8(String(post.caption || "").replace(/\x00/g, ""), 3500);
  const te = new TextEncoder();
  const plen = te.encode(photo).length;
  const alen = te.encode(author).length;
  const w = Math.abs(post.world_idx | 0) % 6;
  const sv = post.saved ? 1 : 0;
  const cmts = Math.min(63, Math.max(0, post.comments | 0));
  const pid = Math.min(2097151, Math.max(0, Number(post.id) | 0));
  const a0 = 2000000 + plen * 1000 + alen;
  const a1 = pid * 1024 + cmts * 16 + sv * 8 + w;
  const a2 = Math.min(2147483647, Math.max(-2147483648, Number(post.likes) | 0));
  return { a0, a1, a2, str: photo + author + caption };
}

/** Build a small synthetic alien nebula JPEG data URL for 1-click upload testing in the browser. */
function generateNebulaJpeg(doc, worldName) {
  const c = doc.createElement("canvas");
  c.width = 480;
  c.height = 360;
  const ctx = c.getContext("2d");
  const palettes = {
    Europa: ["#0F172A", "#0D9488", "#5EEAD4"],
    Mars: ["#1C0F0A", "#C2410C", "#FDBA74"],
    Kepler: ["#0F172A", "#4F46E5", "#C084FC"],
    Pandora: ["#052E16", "#0D9488", "#6EE7B7"],
    Titan: ["#1C1917", "#B45309", "#FDE047"],
    Gliese: ["#1E1B4B", "#DB2777", "#F9A8D4"],
  };
  const [c0, c1, c2] = palettes[worldName] || palettes.Europa;
  const g = ctx.createLinearGradient(0, 0, 480, 360);
  g.addColorStop(0, c0);
  g.addColorStop(0.55, c1);
  g.addColorStop(1, c2);
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 480, 360);
  ctx.fillStyle = "rgba(255,255,255,0.85)";
  for (let i = 0; i < 45; i++) {
    const x = (i * 97 + worldName.length * 31) % 470 + 5;
    const y = (i * 53 + 19) % 210 + 5;
    ctx.beginPath();
    ctx.arc(x, y, (i % 3) + 1, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.fillStyle = "rgba(15,23,42,0.58)";
  ctx.beginPath();
  ctx.moveTo(0, 360);
  ctx.lineTo(0, 250);
  ctx.quadraticCurveTo(160, 190, 290, 260);
  ctx.quadraticCurveTo(400, 300, 480, 230);
  ctx.lineTo(480, 360);
  ctx.closePath();
  ctx.fill();
  ctx.fillStyle = "#F8FAFC";
  ctx.font = "bold 20px system-ui, sans-serif";
  ctx.fillText(`${worldName} Live Capture`, 22, 330);
  return c.toDataURL("image/jpeg", 0.82);
}

/** Generate a random RFC 2046 boundary token not colliding with payload bytes. */
function makeSafeBoundary(world, caption, photoBytes) {
  const randHex = () => {
    if (globalThis.crypto?.getRandomValues) {
      const b = new Uint8Array(12);
      globalThis.crypto.getRandomValues(b);
      return Array.from(b, (x) => x.toString(16).padStart(2, "0")).join("");
    }
    return Math.random().toString(16).slice(2) + Date.now().toString(16);
  };
  const te = new TextEncoder();
  const hayText = `${world}\n${caption}`;
  for (let attempt = 0; attempt < 8; attempt++) {
    const bnd = `----AlienPic_${randHex()}`;
    if (hayText.includes(bnd)) continue;
    if (photoBytes && photoBytes.length > 0) {
      const needle = te.encode(bnd);
      let hit = false;
      for (let i = 0; i <= photoBytes.length - needle.length; i++) {
        let ok = true;
        for (let j = 0; j < needle.length; j++) if (photoBytes[i + j] !== needle[j]) { ok = false; break; }
        if (ok) { hit = true; break; }
      }
      if (hit) continue;
    }
    return bnd;
  }
  return `----AlienPic_${Date.now()}_${Math.random().toString(36).slice(2)}`;
}

/** Construct exact binary RFC 7578 multipart/form-data bytes for web.upload/multipart-parse. */
export function buildMultipartBody({ world, caption, photoBytes = null }) {
  const boundary = makeSafeBoundary(world, caption, photoBytes);
  const te = new TextEncoder();
  const parts = [
    te.encode(`--${boundary}\r\nContent-Disposition: form-data; name="world"\r\n\r\n${world}\r\n`),
    te.encode(`--${boundary}\r\nContent-Disposition: form-data; name="caption"\r\n\r\n${caption}\r\n`),
  ];
  if (photoBytes && photoBytes.length > 0) {
    parts.push(te.encode(
      `--${boundary}\r\nContent-Disposition: form-data; name="photo"; filename="upload.jpg"\r\nContent-Type: image/jpeg\r\n\r\n`,
    ));
    parts.push(photoBytes);
    parts.push(te.encode("\r\n"));
  }
  parts.push(te.encode(`--${boundary}--\r\n`));
  const total = parts.reduce((a, p) => a + p.length, 0);
  const out = new Uint8Array(total);
  let off = 0;
  for (const p of parts) { out.set(p, off); off += p.length; }
  return { contentType: `multipart/form-data; boundary=${boundary}`, bodyBytes: out };
}

/** Render a crisp Alien-branded SVG bar chart for the Warehouse world conversion funnel (zero innerHTML). */
export function renderFunnelChartSvg(doc, container, funnelRows) {
  container.replaceChildren();
  if (!funnelRows || funnelRows.length === 0) {
    container.append(mkEl(doc, "div", "", "No funnel rows yet."));
    return;
  }
  const w = 310;
  const h = 152;
  const maxExp = Math.max(1, ...funnelRows.map((r) => Number(r.exposures) || 0));
  const svg = mkSvg(doc, "svg", { class: "pg-svg-chart", viewBox: `0 0 ${w} ${h}`, role: "img", "aria-label": "Warehouse World Funnel" });
  svg.append(mkSvg(doc, "text", { x: 6, y: 13, fill: "#94A3B8", "font-size": 10, "font-family": "var(--mono)" },
    "World Funnel: Exposures (slate) · Engaged (teal) · Saved (bright)"));
  funnelRows.slice(0, 6).forEach((row, idx) => {
    const y = 22 + idx * 21;
    const expW = Math.max(2, ((Number(row.exposures) || 0) / maxExp) * 190);
    const engW = Math.max(1, ((Number(row.engaged) || 0) / maxExp) * 190);
    const savW = Math.max(1, ((Number(row.saved) || 0) / maxExp) * 190);
    svg.append(
      mkSvg(doc, "text", { x: 6, y: y + 11, fill: "#CBD5E1", "font-size": 10, "font-family": "var(--mono)" }, String(row.world || "").slice(0, 8)),
      mkSvg(doc, "rect", { x: 66, y: y + 2, width: expW.toFixed(1), height: 12, rx: 2, fill: "#334155" }),
      mkSvg(doc, "rect", { x: 66, y: y + 2, width: engW.toFixed(1), height: 12, rx: 2, fill: "#0D9488" }),
      mkSvg(doc, "rect", { x: 66, y: y + 2, width: savW.toFixed(1), height: 12, rx: 2, fill: "#5EEAD4" }),
      mkSvg(doc, "text", { x: 262, y: y + 11, fill: "#94A3B8", "font-size": 9, "font-family": "var(--mono)" },
        `${row.engaged}/${row.exposures}`),
    );
  });
  container.append(svg);
}

/** Render a live Alien-ML SVG Loss & Validation AUC curve (zero innerHTML). */
export function renderMlCurveSvg(doc, container, history, baselineAuc = 0.58) {
  container.replaceChildren();
  const w = 310;
  const h = 152;
  const svg = mkSvg(doc, "svg", { class: "pg-svg-chart", viewBox: `0 0 ${w} ${h}`, role: "img", "aria-label": "Alien-ML Training Curve" });
  svg.append(
    mkSvg(doc, "text", { x: 6, y: 13, fill: "#94A3B8", "font-size": 10, "font-family": "var(--mono)" },
      "Loss (amber) · Val Eng AUC (teal) · Baseline (dashed)"),
    mkSvg(doc, "line", { x1: 28, y1: 22, x2: 28, y2: 132, stroke: "#334155", "stroke-width": 1 }),
    mkSvg(doc, "line", { x1: 28, y1: 132, x2: 298, y2: 132, stroke: "#334155", "stroke-width": 1 }),
  );
  const yBase = 132 - Math.min(1, Math.max(0, baselineAuc)) * 105;
  svg.append(
    mkSvg(doc, "line", { x1: 28, y1: yBase.toFixed(1), x2: 298, y2: yBase.toFixed(1), stroke: "#64748B", "stroke-dasharray": "4 3", "stroke-width": 1 }),
    mkSvg(doc, "text", { x: 230, y: Math.max(24, yBase - 3).toFixed(1), fill: "#94A3B8", "font-size": 9, "font-family": "var(--mono)" }, `base ${baselineAuc.toFixed(2)}`),
  );
  if (history.length >= 1) {
    const maxStep = Math.max(1, history.length - 1);
    const toX = (i) => 30 + (i / maxStep) * 264;
    const toY = (v) => 132 - Math.min(1, Math.max(0, v)) * 105;
    const lossPts = history.map((pt, i) => `${toX(i).toFixed(1)},${toY(Math.min(1, pt.loss)).toFixed(1)}`).join(" ");
    const aucPts = history.map((pt, i) => `${toX(i).toFixed(1)},${toY(pt.auc).toFixed(1)}`).join(" ");
    svg.append(
      mkSvg(doc, "polyline", { fill: "none", stroke: "#F59E0B", "stroke-width": 2, points: lossPts }),
      mkSvg(doc, "polyline", { fill: "none", stroke: "#2DD4BF", "stroke-width": 2.2, points: aucPts }),
    );
    const last = history[history.length - 1];
    svg.append(
      mkSvg(doc, "circle", { cx: toX(history.length - 1).toFixed(1), cy: toY(last.auc).toFixed(1), r: 3.5, fill: "#5EEAD4" }),
      mkSvg(doc, "text", { x: 34, y: 146, fill: "#2DD4BF", "font-size": 10, "font-family": "var(--mono)" },
        `Step ${last.step}: loss=${last.loss.toFixed(3)} · val_auc=${last.auc.toFixed(3)}`),
    );
  }
  container.append(svg);
}

/** Create the configured AlienWebHost wired to the in-browser AlienWeb + AlienDB + Alien-ML Wasm stack. */
export function createLiveAlienPicHost({
  vmInstance,
  mount,
  engine,
  assetBase = "./assets/",
  onOpenSsr = null,
  onSyncBridgeReady = null,
  onRankFeed = null,
  onOpenAiPanel = null,
  onPrefillUpload = null,
  onCheckDbRead = null,
  win = window,
  doc = document,
  measurer,
  raf,
  timers,
  now,
} = {}) {
  const reg = installStandardServices(new AlienWebNativeRegistry(), { navigator: win.navigator, document: doc });
  let syncEmit = null;
  let uploadComposerApi = null;

  // 1. Live AlienDB + Alien-ML sync bridge view (top status bar + push channel into alienpic_live.aln)
  reg.registerView("alienpic.sync_bridge", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-sync");
      const left = mkEl(doc, "span", "", "");
      const dot = mkEl(doc, "span", "ap-sync-dot", "● ");
      const txt = mkEl(doc, "span", "", "AlienDB Wasm Ready");
      left.append(dot, txt);
      const right = mkEl(doc, "span", "", "WAL 0 B");
      root.append(left, right);
      syncEmit = (a0, a1, a2, s = "") => ctx.emitEvent(a0, a1, a2, s);
      onSyncBridgeReady?.(syncEmit);
      queueMicrotask(() => { pushFeedToVm().catch(() => {}); });
      return {
        el: root,
        updateConfig(cfg) {
          const m = scanFlatJson(cfg);
          const st = engine.getStorageStats();
          if (m) txt.textContent = `AlienDB tx=#${m.get("tx") || "0"} · ${m.get("posts") || "0"} posts`;
          right.textContent = `WAL ${st.walBytes}B · 0 server`;
        },
        setFrame(w, h) { root.style.width = w + "px"; root.style.height = h + "px"; },
        destroy() { syncEmit = null; root.replaceChildren(); },
      };
    },
  });

  // 2. Detail Sheet telemetry + bookmark + live AlienDB comments + SSR link
  reg.registerView("alienpic.world_card", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-wc");
      const top = mkEl(doc, "div", "ap-wc-top");
      const titles = mkEl(doc, "div");
      const hTitle = mkEl(doc, "div", "ap-wc-title");
      const hSub = mkEl(doc, "div", "ap-wc-sub");
      titles.append(hTitle, hSub);
      const acts = mkEl(doc, "div", "ap-wc-actions");
      const saveBtn = mkEl(doc, "button", "ap-wc-btn", "Save");
      saveBtn.type = "button";
      const ssrBtn = mkEl(doc, "button", "ap-wc-btn", "SSR /p/:id");
      ssrBtn.type = "button";
      acts.append(saveBtn, ssrBtn);
      top.append(titles, acts);
      const cmtsEl = mkEl(doc, "div", "ap-wc-cmts");
      const form = mkEl(doc, "div", "ap-wc-form");
      const input = mkEl(doc, "input", "ap-wc-input");
      input.type = "text";
      input.placeholder = "Add a comment to AlienDB...";
      const sendBtn = mkEl(doc, "button", "ap-wc-btn", "Post");
      sendBtn.type = "button";
      form.append(input, sendBtn);
      root.append(top, cmtsEl, form);

      let postId = 0;
      let saved = false;
      let loadedFor = -1;
      let commentSeq = 0;

      async function loadComments(pid) {
        const mySeq = ++commentSeq;
        const r = await engine.request({ method: "GET", path: `/api/posts/${pid}` });
        if (r.status !== 200 || mySeq !== commentSeq || pid !== postId || ctx.signal?.aborted) return;
        const data = JSON.parse(r.body);
        cmtsEl.replaceChildren();
        const list = data.comments || [];
        if (list.length === 0) {
          cmtsEl.append(mkEl(doc, "div", "ap-wc-cmt", "No comments yet. Write one below!"));
        } else {
          for (const c of list) {
            cmtsEl.append(mkEl(doc, "div", "ap-wc-cmt", `${c.author}: ${c.body}`));
          }
        }
      }

      saveBtn.addEventListener("click", (ev) => {
        ctx.emitEvent(1, postId, 0, JSON.stringify({ bookmarked: saved ? "0" : "1" }), ev);
      }, { signal: ctx.signal });

      ssrBtn.addEventListener("click", () => onOpenSsr?.(postId), { signal: ctx.signal });

      sendBtn.addEventListener("click", async () => {
        const text = input.value.trim();
        const targetPid = postId;
        if (!text || !targetPid) return;
        input.value = "";
        const r = await engine.request({
          method: "POST",
          path: `/api/posts/${targetPid}/comments`,
          body: JSON.stringify({ body: text }),
        });
        if (r.status === 201) {
          if (targetPid === postId && !ctx.signal?.aborted) await loadComments(targetPid);
          await pushFeedToVm();
        }
      }, { signal: ctx.signal });

      return {
        el: root,
        updateConfig(cfg) {
          const m = scanFlatJson(cfg);
          if (!m) return;
          postId = parseInt(m.get("post_id") || "0", 10) | 0;
          saved = m.get("bookmarked") === "1";
          hTitle.textContent = `${m.get("world") || "World"} · Post #${postId}`;
          hSub.textContent = `${m.get("author") || "@nova"} · ${m.get("likes") || "0"} likes · AlienDB + AlienGraph`;
          saveBtn.textContent = saved ? "Saved ★" : "Save";
          saveBtn.className = saved ? "ap-wc-btn ap-wc-saved" : "ap-wc-btn";
          if (postId > 0 && loadedFor !== postId) {
            loadedFor = postId;
            loadComments(postId).catch(() => {});
          }
        },
        setFrame(w, h) { root.style.width = w + "px"; root.style.height = h + "px"; },
        destroy() { root.replaceChildren(); },
      };
    },
  });

  // 3. Real RFC 7578 multipart/form-data Photo Upload Composer
  reg.registerView("alienpic.upload_composer", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-up");
      const preview = mkEl(doc, "img", "ap-up-preview");
      preview.alt = "Upload preview";
      let currentDataUrl = generateNebulaJpeg(doc, "Europa");
      preview.src = currentDataUrl;

      const worldLbl = mkEl(doc, "label", "", "Alien World");
      const worldSel = mkEl(doc, "select");
      for (const w of ["Europa", "Mars", "Kepler", "Pandora", "Titan", "Gliese"]) {
        const opt = mkEl(doc, "option", "", w);
        opt.value = w;
        worldSel.append(opt);
      }
      worldLbl.append(worldSel);

      const capLbl = mkEl(doc, "label", "", "Caption (stored in AlienDB, auto-escaped in SafeHtml SSR)");
      const capIn = mkEl(doc, "input");
      capIn.type = "text";
      capIn.value = "Captured live via AlienWeb multipart upload!";
      capLbl.append(capIn);

      const fileLbl = mkEl(doc, "label", "", "Choose image file (optional, <= 2 MiB, or generate nebula photo)");
      const fileIn = mkEl(doc, "input");
      fileIn.type = "file";
      fileIn.accept = "image/*";
      if (engine.isFramedReadOnly?.()) fileIn.disabled = true;
      fileLbl.append(fileIn);

      const row = mkEl(doc, "div", "ap-up-row");
      const genBtn = mkEl(doc, "button", "pg-btn", "Generate Nebula Photo");
      genBtn.type = "button";
      const submitBtn = mkEl(doc, "button", "pg-btn pg-btn-primary", "Upload Multipart -> AlienDB");
      submitBtn.type = "button";
      if (engine.isFramedReadOnly?.()) submitBtn.disabled = true;
      row.append(genBtn, submitBtn);
      const msg = mkEl(doc, "div", "ap-up-msg", engine.isFramedReadOnly?.()
        ? "Framed read-only preview: uploads and local files are disabled."
        : "Uses real web.upload RFC 7578 multipart parser in Wasm.");
      root.append(preview, worldLbl, capLbl, fileLbl, row, msg);

      uploadComposerApi = {
        prefill(world, caption) {
          worldSel.value = world;
          capIn.value = caption;
          currentDataUrl = generateNebulaJpeg(doc, world);
          preview.src = currentDataUrl;
          msg.textContent = `Drafted by AlienAI for ${world}. Review and click Upload to commit.`;
        },
      };
      onPrefillUpload?.(uploadComposerApi);

      genBtn.addEventListener("click", () => {
        currentDataUrl = generateNebulaJpeg(doc, worldSel.value);
        preview.src = currentDataUrl;
        msg.textContent = `Generated ${worldSel.value} JPEG preview.`;
      }, { signal: ctx.signal });

      worldSel.addEventListener("change", () => {
        if (!fileIn.files?.length) {
          currentDataUrl = generateNebulaJpeg(doc, worldSel.value);
          preview.src = currentDataUrl;
        }
      }, { signal: ctx.signal });

      fileIn.addEventListener("change", () => {
        if (engine.isFramedReadOnly?.()) { fileIn.value = ""; return; }
        const f = fileIn.files?.[0];
        if (!f) return;
        if (f.size > 2 * 1024 * 1024) {
          fileIn.value = "";
          msg.textContent = `Image ${f.name} (${f.size} B) exceeds 2 MiB limit.`;
          return;
        }
        const reader = new FileReader();
        reader.onload = () => {
          currentDataUrl = String(reader.result || "");
          preview.src = currentDataUrl;
          msg.textContent = `Selected ${f.name} (${f.size} B)`;
        };
        reader.readAsDataURL(f);
      }, { signal: ctx.signal });

      submitBtn.addEventListener("click", async () => {
        msg.textContent = "Uploading via RFC 7578 multipart -> AlienDB...";
        const b64 = currentDataUrl.includes(",") ? currentDataUrl.split(",")[1] : "";
        let photoBytes = null;
        if (b64) {
          const bin = atob(b64);
          photoBytes = new Uint8Array(bin.length);
          for (let i = 0; i < bin.length; i++) photoBytes[i] = bin.charCodeAt(i);
        }
        const mp = buildMultipartBody({
          world: worldSel.value,
          caption: capIn.value.trim() || "AlienPic live upload",
          photoBytes,
        });
        const r = await engine.request({
          method: "POST",
          path: "/api/posts",
          contentType: mp.contentType,
          bodyBytes: mp.bodyBytes,
          callerDomain: "alienpic-ui",
        });
        if (r.status === 201) {
          const j = JSON.parse(r.body);
          msg.textContent = `Committed post #${j.id} at AlienDB tx=#${j.tx_id}!`;
          ctx.emitEvent(5000000, j.id, j.tx_id, `Uploaded #${j.id} (tx=#${j.tx_id})`);
        } else {
          msg.textContent = `Upload failed (${r.status}): ${r.body}`;
        }
      }, { signal: ctx.signal });

      return {
        el: root,
        updateConfig() {},
        setFrame(w, h) { root.style.width = w + "px"; root.style.height = h + "px"; },
        destroy() {
          const deadApi = uploadComposerApi;
          uploadComposerApi = null;
          onPrefillUpload?.(null, deadApi);
          root.replaceChildren();
        },
      };
    },
  });

  // 4. In-app AlienAI Mini-GPT sheet view mounted when user clicks the "AI" header pill in AlienPic
  reg.registerView("alienpic.ai_assistant", {
    create(_kind, ctx) {
      const root = mkEl(doc, "div", "ap-ai-sheet");
      root.append(
        mkEl(doc, "div", "ap-ai-sheet-hdr", "AlienAI Mini-GPT Agent (Zero-Server Wasm)"),
        mkEl(doc, "div", "ap-ai-sheet-sub", "Runs quantized 2L RoPE SwiGLU Mini-GPT inside a dedicated Web Worker. Use the AlienAI inspector drawer below to load or ask questions."),
      );
      const openBtn = mkEl(doc, "button", "pg-btn pg-btn-primary pg-btn-sm", "Open AlienAI Drawer");
      openBtn.type = "button";
      openBtn.addEventListener("click", () => onOpenAiPanel?.(), { signal: ctx.signal });
      root.append(openBtn);
      return {
        el: root,
        updateConfig() {},
        setFrame(w, h) { root.style.width = w + "px"; root.style.height = h + "px"; },
        destroy() { root.replaceChildren(); },
      };
    },
  });

  let lastFeedQuery = "";
  let feedSeq = 0;
  let explicitFilterInFlight = 0;
  let backgroundRefreshInFlight = 0;
  let pendingBackgroundRefresh = false;
  async function pushFeedToVm(query = undefined, { callerDomain = "alienpic-ui", rankMode = null, beforeCommit = null, onCommit = null } = {}) {
    const isExplicit = query !== undefined || rankMode !== null || onCommit !== null;
    // Never let a background no-argument refresh supersede an in-flight explicit filter or rank-mode change;
    // coalesce it into pendingBackgroundRefresh so it runs against the winning filter as soon as it settles!
    if (!isExplicit && explicitFilterInFlight > 0) {
      pendingBackgroundRefresh = true;
      return { status: 200, applied: false, body: "" };
    }
    const effQuery = query !== undefined ? query : lastFeedQuery;
    const mySeq = ++feedSeq;
    const emit = syncEmit;
    if (isExplicit) {
      // If an explicit call supersedes an already-running background refresh, preserve the refresh obligation
      // in case the explicit call fails authorization or aborts before committing!
      if (backgroundRefreshInFlight > 0) pendingBackgroundRefresh = true;
      explicitFilterInFlight++;
    } else {
      backgroundRefreshInFlight++;
    }
    try {
      const r = await engine.request({ method: "GET", path: "/api/feed", query: effQuery, callerDomain });
      if (r.status !== 200 || !emit || mySeq !== feedSeq || syncEmit !== emit) return { ...r, applied: false };
      const data = JSON.parse(r.body);
      const basePosts = data.posts || [];
      let posts = basePosts;
      let scoreMap = null;
      let validateRankCommit = null;
      if (typeof onRankFeed === "function") {
        try {
          const ranked = await onRankFeed(posts, data, callerDomain, rankMode);
          if (ranked && ranked.denied) {
            // Explicit rank-mode change fails closed on denial; ordinary feed refreshes gracefully fall back to unranked DB order!
            if (rankMode !== null) {
              return { ...r, status: 403, body: ranked.error || "ERR_CAP_DENIED", applied: false };
            }
          } else if (ranked && Array.isArray(ranked.posts)) {
            posts = ranked.posts;
            scoreMap = ranked.scoreMap || null;
            validateRankCommit = typeof ranked.validateCommit === "function" ? ranked.validateCommit : null;
          }
        } catch { /* fall back to unranked order */ }
      }
      if (mySeq !== feedSeq || syncEmit !== emit) return { ...r, applied: false };
      // Validate ML authority & scoring-checkpoint FIRST (so any trap/fallback still passes through the final DB check right below!).
      if (scoreMap !== null && validateRankCommit) {
        const rankChk = validateRankCommit();
        if (!rankChk || !rankChk.ok) {
          if (rankMode !== null && rankChk?.denied) {
            return { ...r, status: 403, body: rankChk.error || "ERR_CAP_DENIED", applied: false };
          }
          posts = basePosts;
          scoreMap = null;
        }
      }
      if (mySeq !== feedSeq || syncEmit !== emit) return { ...r, applied: false };
      // Common synchronous DB read re-check for EVERY caller runs AFTER ranking validation/fallback, immediately before emit!
      if (typeof onCheckDbRead === "function") {
        const dbChk = onCheckDbRead(callerDomain);
        if (dbChk && dbChk.ok === false) {
          return { ...r, status: 403, body: dbChk.error || "ERR_CAP_DENIED", applied: false };
        }
      }
      // Optional caller-specific synchronous zero-await authorization check immediately before committing query, mode, and VM feed!
      if (typeof beforeCommit === "function") {
        const chk = beforeCommit();
        if (chk && chk.ok === false) {
          return { ...r, status: 403, body: chk.error || "ERR_CAP_DENIED", applied: false };
        }
      }
      if (mySeq !== feedSeq || syncEmit !== emit) return { ...r, applied: false };
      // Emit VM feed FIRST; only commit remembered query & caller UI hooks after the VM accepts every emitted event!
      emit(1000000, data.total | 0, data.tx_id | 0, "");
      for (let i = 0; i < posts.length; i++) {
        const p = posts[i];
        const ev = packFeedItemEvent(p);
        emit(ev.a0, ev.a1, ev.a2, ev.str);
        if (scoreMap && scoreMap.has(p.id)) {
          emit(6000000, i, scoreMap.get(p.id) | 0, "");
        }
      }
      const label = scoreMap
        ? `ML Ranked ${posts.length} posts (tx=#${data.tx_id})`
        : `Synced ${posts.length} posts (tx=#${data.tx_id})`;
      emit(3000000, posts.length, data.tx_id | 0, label);
      lastFeedQuery = effQuery;
      onCommit?.();
      return { ...r, applied: true };
    } finally {
      if (isExplicit) {
        explicitFilterInFlight--;
        if (explicitFilterInFlight === 0 && pendingBackgroundRefresh) {
          pendingBackgroundRefresh = false;
          queueMicrotask(() => { pushFeedToVm().catch(() => {}); });
        }
      } else {
        backgroundRefreshInFlight--;
      }
    }
  }

  function syncThemeToVm(isLight) {
    syncEmit?.(7000000, isLight ? 1 : 0, 0, "");
  }

  function syncWorldFilterToVm(worldIdx) {
    syncEmit?.(8000000, worldIdx | 0, 0, "");
  }

  const pendingTimers = new Set();
  const clearT = timers?.clearTimeout || clearTimeout;
  if (mount) {
    const icons = {
      feed: "M4 5h16v14H4zM4 15l4-4 3 3 4-4 5 5",
      worlds: "M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM2 12h20",
      studio: "M4 6h16M4 12h16M4 18h16",
    };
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
        el.remove?.();
        el = r.el = r.box = sp;
      }
      if (el.dataset.amIcon !== nm) {
        el.dataset.amIcon = nm;
        const d = icons[nm];
        if (d && doc?.createElementNS) {
          const sv = mkSvg(doc, "svg", { viewBox: "0 0 24 24" });
          sv.append(mkSvg(doc, "path", { d, fill: "none", stroke: "currentColor", "stroke-width": 2 }));
          el.replaceChildren(sv);
        }
      }
      return el;
    };
  }
  const host = new AlienWebHost({
    wasm: vmInstance,
    mount,
    win,
    doc,
    navigator: win.navigator,
    history: win.history,
    measurer,
    raf,
    timers,
    now,
    profile: 2,
    policy: PLAYGROUND_POLICY_MASK,
    tier: 2,
    registry: reg,
    assetUrl: (id) => {
      const uploaded = engine.getMediaUrl(id);
      if (uploaded) return uploaded;
      return SAFE_ASSET_RE.test(id) ? assetBase + id + ".jpg" : "";
    },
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
          const text = asText(payload);
          const sp = text.indexOf(" ");
          const method = sp > 0 ? text.slice(0, sp) : "GET";
          const rest = sp > 0 ? text.slice(sp + 1) : text;
          const qpos = rest.indexOf("?");
          const path = qpos >= 0 ? rest.slice(0, qpos) : rest;
          const query = qpos >= 0 ? rest.slice(qpos + 1) : "";
          if (method === "GET" && path === "/api/feed") {
            const r = await pushFeedToVm(query);
            ctx.complete(r.applied ? 0 : -1, r.applied ? `Feed tx=#${r.txId}` : (r.status === 200 ? "Superseded" : `HTTP ${r.status}`));
            return;
          }
          const r = await engine.request({ method, path, query, callerDomain: "alienpic-ui" });
          if (r.status >= 200 && r.status < 300) {
            const body = JSON.parse(r.body);
            if (path.endsWith("/like") || path.endsWith("/bookmark")) {
              await pushFeedToVm(lastFeedQuery);
            }
            ctx.complete(0, `${path.split("/").pop()} ok (tx=#${body.tx_id ?? r.txId})`);
          } else {
            ctx.complete(-r.status, `HTTP ${r.status}`);
          }
        } catch (e) {
          ctx.complete(-1, String(e?.message || e).slice(0, 120));
        }
      },
    },
  });

  const origDestroy = host.destroy.bind(host);
  host.destroy = () => {
    for (const t of pendingTimers) clearT(t);
    pendingTimers.clear();
    origDestroy();
  };
  host.pushFeedToVm = pushFeedToVm;
  host.syncThemeToVm = syncThemeToVm;
  host.syncWorldFilterToVm = syncWorldFilterToVm;
  return host;
}

export {
  SAFE_ASSET_RE,
  PLAYGROUND_POLICY_MASK,
  SVG_NS,
  asText,
  mkEl,
  mkSvg,
  clampUtf8,
  generateNebulaJpeg,
  makeSafeBoundary,
};
