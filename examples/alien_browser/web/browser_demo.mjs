// examples/alien_browser/web/browser_demo.mjs
// Zero-server interactive HTML5 Canvas frontend for AlienBrowser compiled to wasm32-web.

const TE = new TextEncoder();
const TD = new TextDecoder();

const PRESETS = {
  dashboard: {
    mode: "aml",
    url: "https://playground.alien.dev/",
    src: `(aml 1
  (head
    (title "AlienBrowser on AlienOS")
    (meta (lang "en") (desc "S-expression markup + formal security validation"))
    (caps none)
    (theme
      (token bg #0e1116)
      (token card #161b22)
      (token fg #e6edf3)
      (token accent #58a6ff)
      (style root (bg @bg) (fg @fg) (pad 20px) (gap 12px))
      (style tile (bg @card) (fg @fg) (pad 14px) (radius 8px) (border 1px #30363d))
      (style btn (bg #238636) (fg #ffffff) (pad 10px) (radius 6px))))
  (state (clicks i64 0))
  (update (on (Inc) (set clicks (+ clicks 1))))
  (view
    (page :style root
      (h1 "AlienBrowser on AlienOS")
      (p "Pure S-expressions. 20 AlienOS domains. Zero ambient authority.")
      (btn :style btn :on-tap (Inc) "Click +1 (Live Wasm HitIndex + AMLV1)")
      (grid :cols (auto-fit 240px) :gap 12px
        (box :style tile (h2 "Tier 1 Pure") (p "Zero network, zero storage, zero auto-fetch."))
        (box :style tile (h2 "Lean 4 Verified") (p "203 public Lean 4.36.0 0-sorry proofs."))
        (box :style tile (h2 "Reactive AMLV1") (p (bind-text (cat "Clicks: " (int->str clicks)))))))))`,
  },
  ssrf: {
    mode: "aml",
    url: "https://[0:0:0:0:0:ffff:127.0.0.1]/admin",
    src: `(aml 1 (head (title "SSRF Probe") (caps none)) (view (page (h1 "Testing URL SSRF Gate"))))`,
  },
  svgxss: {
    mode: "aml",
    url: "https://attacker.example/svg",
    src: `(aml 1
  (head (title "SVG XSS Attack") (caps none))
  (view (page (svg "<svg/onload=\\"alert(1)\\"><rect width=\\"20\\" height=\\"20\\"/></svg>"))))`,
  },
  autofetch: {
    mode: "aml",
    url: "https://tracker.example/pixel",
    src: `(aml 1
  (head (title "Tier-0 Tracking Pixel") (caps none))
  (view (page (img :src "https://tracker.example/beacon.png" :w 1px :h 1px))))`,
  },
  legacy: {
    mode: "reader",
    url: "https://news.example/article",
    src: `<!doctype html>
<html>
  <head><title>Legacy News</title><meta http-equiv="refresh" content="0;url=https://evil.example"></head>
  <body>
    <h1>Legacy HTML5 Article</h1>
    <script>eval("steal()");</script>
    <p>Safe Reader Mode strips scripts, meta-refresh, and trackers &mdash; upgrading to Tier 0 PURE_STATIC!</p>
    <a href="javascript:alert(1)" ping="https://track.example">Hostile link neutralized</a>
  </body>
</html>`,
  },
};

function makeWasmImports() {
  return {
    env: {
      alien_js_log: () => {},
      alien_js_time_ns: () => BigInt(Math.floor(performance.now() * 1e6)),
      alien_wasi_now_ns: () => BigInt(Date.now()) * 1000000n,
    },
  };
}

function callBytes(exp, fn, payloadBytes, outCap = 1024 * 1024, extraArgs = null) {
  const inLen = payloadBytes ? payloadBytes.length : 0;
  const inAlloc = Math.max(1, inLen);
  const inPtr = payloadBytes !== null ? exp.alien_wasm_alloc(inAlloc) : 0;
  if (payloadBytes && inLen > 0) {
    new Uint8Array(exp.memory.buffer, inPtr, inLen).set(payloadBytes);
  }
  let cap = outCap;
  let outPtr = exp.alien_wasm_alloc(cap);
  try {
    const invoke = (ptr, c) =>
      extraArgs !== null
        ? Number(fn(inPtr, BigInt(inLen), ...extraArgs.map((x) => BigInt(x)), ptr, BigInt(c)))
        : payloadBytes !== null
          ? Number(fn(inPtr, BigInt(inLen), ptr, BigInt(c)))
          : Number(fn(ptr, BigInt(c)));
    let nn = invoke(outPtr, cap);
    if (nn <= -2) {
      const needed = -nn - 1;
      if (needed > 16 * 1024 * 1024) return null;
      exp.alien_wasm_free(outPtr, cap);
      outPtr = 0;
      cap = needed;
      outPtr = exp.alien_wasm_alloc(cap);
      nn = invoke(outPtr, cap);
    }
    if (nn < 0) return null;
    return new Uint8Array(exp.memory.buffer, outPtr, nn).slice();
  } finally {
    if (outPtr) exp.alien_wasm_free(outPtr, cap);
    if (payloadBytes !== null && inPtr) exp.alien_wasm_free(inPtr, inAlloc);
  }
}

async function boot() {
  const editor = document.getElementById("source-editor");
  const urlInput = document.getElementById("url-input");
  const modeSel = document.getElementById("mode-select");
  const canvas = document.getElementById("viewport-canvas");
  const ctx = canvas.getContext("2d");
  const logEl = document.getElementById("inspector-log");
  const tierPill = document.getElementById("tier-pill");
  const renderTime = document.getElementById("render-time");

  const resp = await fetch("./alien_browser.wasm");
  if (!resp.ok) {
    logEl.textContent = `Failed to fetch ./alien_browser.wasm (HTTP ${resp.status})`;
    return;
  }
  const { instance } = await WebAssembly.instantiate(await resp.arrayBuffer(), makeWasmImports());
  const exp = instance.exports;

  const osBytes = callBytes(exp, exp.browser_os_status_json, null, 4096);
  const osInfo = osBytes ? JSON.parse(TD.decode(osBytes)) : { ok: false };
  const chkHeatmap = document.getElementById("chk-heatmap");
  const chkDark = document.getElementById("chk-dark");
  const session = { stateN: 0, scrollY: 0, dirtyMask: 0, dirtyCount: 0, back: [], fwd: [], lastUrl: urlInput.value.trim() };

  function pushHistory(nextUrl) {
    if (nextUrl && nextUrl !== session.lastUrl) {
      session.back.push({ url: session.lastUrl, mode: modeSel.value, src: editor.value });
      session.fwd = [];
      session.lastUrl = nextUrl;
    }
  }

  function runAll(recordHist = false) {
    const t0 = performance.now();
    const urlStr = urlInput.value.trim();
    if (recordHist) pushHistory(urlStr);
    const urlBytes = callBytes(exp, exp.browser_audit_url_json, TE.encode(urlStr), 4096);
    const urlRep = urlBytes ? JSON.parse(TD.decode(urlBytes)) : { ok: false, error: "URL audit failed" };

    const srcBytes = TE.encode(editor.value);
    const mode = modeSel.value;
    const darkFlag = chkDark && chkDark.checked ? 1 : 0;
    const overlayMask = chkHeatmap && chkHeatmap.checked ? session.dirtyMask : 0;
    let rep = null;
    let rendered = false;

    if (!urlRep.ok) {
      tierPill.textContent = "URL BLOCKED";
      tierPill.className = "pill err";
      ctx.fillStyle = "#200b0c";
      ctx.fillRect(0, 0, canvas.width, canvas.height);
    } else if (mode === "aml") {
      const audBytes = callBytes(exp, exp.browser_audit_aml_json, srcBytes, 65536);
      rep = audBytes ? JSON.parse(TD.decode(audBytes)) : { ok: false, error: "Audit trap" };
      if (rep.ok) {
        const rgba = exp.browser_interactive_render_rgba
          ? callBytes(exp, exp.browser_interactive_render_rgba, srcBytes, 640 * 360 * 4 + 64,
              [session.stateN, session.scrollY, darkFlag, overlayMask])
          : callBytes(exp, exp.browser_render_aml_rgba, srcBytes, 640 * 360 * 4 + 64);
        if (rgba && rgba.length === 640 * 360 * 4) {
          ctx.putImageData(new ImageData(new Uint8ClampedArray(rgba.buffer), 640, 360), 0, 0);
          rendered = true;
        }
        tierPill.textContent = `Tier ${rep.risk_tier} OK`;
        tierPill.className = "pill ok";
      } else {
        tierPill.textContent = "AUDIT BLOCKED";
        tierPill.className = "pill err";
        ctx.fillStyle = "#200b0c";
        ctx.fillRect(0, 0, canvas.width, canvas.height);
      }
    } else {
      const safeFlag = mode === "reader" ? 1 : 0;
      const png = callBytes(exp, exp.browser_render_html_png, srcBytes, 512 * 1024, [safeFlag]);
      if (png && png.length > 0) {
        const blob = new Blob([png], { type: "image/png" });
        createImageBitmap(blob).then((bmp) => {
          try {
            ctx.clearRect(0, 0, canvas.width, canvas.height);
            ctx.drawImage(bmp, 0, 0, canvas.width, canvas.height);
          } finally {
            bmp.close();
          }
        }).catch(() => {});
        rendered = true;
        tierPill.textContent = safeFlag ? "Safe Reader (Tier 0)" : "Legacy Tier-2";
        tierPill.className = "pill ok";
      } else {
        tierPill.textContent = "HTML BLOCKED";
        tierPill.className = "pill err";
      }
      rep = { ok: rendered, mode, safe_reader: !!safeFlag };
    }

    let a11yInfo = null;
    let findInfo = null;
    let cspInfo = null;
    let shellInfo = null;
    let storageInfo = null;
    let corsSriInfo = null;
    if (mode === "aml" && exp.browser_a11y_tree_json) {
      const ab = callBytes(exp, exp.browser_a11y_tree_json, srcBytes, 16384);
      if (ab) { try { a11yInfo = JSON.parse(TD.decode(ab)); } catch {} }
    }
    const findQ = (document.getElementById("find-input")?.value || "").trim();
    if (mode === "aml" && findQ.length > 0 && exp.browser_find_in_page_json) {
      const qBytesRaw = TE.encode(findQ);
      if (qBytesRaw.length <= 256) {
        const sAlloc = Math.max(1, srcBytes.length);
        const qAlloc = Math.max(1, qBytesRaw.length);
        let sp = 0, qp = 0, op = 0;
        try {
          sp = exp.alien_wasm_alloc(sAlloc);
          qp = exp.alien_wasm_alloc(qAlloc);
          op = exp.alien_wasm_alloc(8192);
          if (sp !== 0 && qp !== 0 && op !== 0) {
            if (srcBytes.length > 0) new Uint8Array(exp.memory.buffer, sp, srcBytes.length).set(srcBytes);
            new Uint8Array(exp.memory.buffer, qp, qBytesRaw.length).set(qBytesRaw);
            const n = Number(exp.browser_find_in_page_json(sp, BigInt(srcBytes.length), qp, BigInt(qBytesRaw.length), op, 8192n));
            if (n >= 0 && n <= 8192) { try { findInfo = JSON.parse(TD.decode(new Uint8Array(exp.memory.buffer, op, n))); } catch {} }
          }
        } finally {
          if (op !== 0) exp.alien_wasm_free(op, 8192);
          if (qp !== 0) exp.alien_wasm_free(qp, qAlloc);
          if (sp !== 0) exp.alien_wasm_free(sp, sAlloc);
        }
      }
    }
    if (exp.browser_audit_csp_json) {
      const cb = callBytes(exp, exp.browser_audit_csp_json,
        TE.encode("default-src 'self'; script-src 'none'; frame-ancestors 'none'"), 4096);
      if (cb) { try { cspInfo = JSON.parse(TD.decode(cb)); } catch {} }
    }
    if (exp.browser_shell_demo_json) {
      let op = 0;
      try {
        op = exp.alien_wasm_alloc(8192);
        if (op !== 0) {
          const n = Number(exp.browser_shell_demo_json(op, 8192n));
          if (n >= 0 && n <= 8192) { try { shellInfo = JSON.parse(TD.decode(new Uint8Array(exp.memory.buffer, op, n))); } catch {} }
        }
      } finally {
        if (op !== 0) exp.alien_wasm_free(op, 8192);
      }
    }
    if (exp.browser_storage_roundtrip_json) {
      let op = 0;
      try {
        op = exp.alien_wasm_alloc(4096);
        if (op !== 0) {
          const n = Number(exp.browser_storage_roundtrip_json(op, 4096n));
          if (n >= 0 && n <= 4096) { try { storageInfo = JSON.parse(TD.decode(new Uint8Array(exp.memory.buffer, op, n))); } catch {} }
        }
      } finally {
        if (op !== 0) exp.alien_wasm_free(op, 4096);
      }
    }

    if (exp.browser_cors_sri_json) {
      const csb = callBytes(exp, exp.browser_cors_sri_json, srcBytes, 4096);
      if (csb) { try { corsSriInfo = JSON.parse(TD.decode(csb)); } catch {} }
    }

    const dt = (performance.now() - t0).toFixed(2);
    renderTime.textContent = `${dt} ms (${rendered ? "rendered" : "blocked"}, state=${session.stateN}, dirty=${session.dirtyCount}/6)`;
    logEl.textContent = JSON.stringify({
      url_audit: urlRep,
      document_audit: rep,
      a11y: a11yInfo ? { node_count: a11yInfo.tree?.node_count, focus_count: a11yInfo.tree?.focus_count, contrast_x100: a11yInfo.contrast_x100, wcag_aaa: a11yInfo.wcag_aaa } : null,
      find_in_page: findInfo,
      csp_level3: cspInfo?.policy || null,
      multi_tab_shell: shellInfo ? { tab_count: shellInfo.shell?.tab_count, drain_count: shellInfo.shell?.drain_count, png_bytes: shellInfo.png_bytes } : null,
      partitioned_storage: storageInfo,
      cors_corp_sri: corsSriInfo,
      interactive_session: {
        state_n: session.stateN,
        scroll_y: session.scrollY,
        dirty_tiles: session.dirtyCount,
        dirty_mask: session.dirtyMask,
        history_back: session.back.length,
        history_fwd: session.fwd.length,
      },
      alien_os: osInfo,
    }, null, 2);
  }

  // Live canvas click -> Wasm HitIndex -> AMLV1 handler -> exact 256x256 dirty-tile mask repaint!
  canvas.addEventListener("click", (ev) => {
    if (modeSel.value !== "aml" || !exp.browser_interactive_click_json) return;
    const rect = canvas.getBoundingClientRect();
    const cx = Math.floor(((ev.clientX - rect.left) * canvas.width) / rect.width);
    const cy = Math.floor(((ev.clientY - rect.top) * canvas.height) / rect.height);
    const resBytes = callBytes(exp, exp.browser_interactive_click_json, TE.encode(editor.value), 8192,
      [session.stateN, session.scrollY, cx, cy]);
    if (!resBytes) return;
    const cr = JSON.parse(TD.decode(resBytes));
    if (cr.ok) {
      session.stateN = cr.state_n;
      session.dirtyCount = cr.dirty_count;
      session.dirtyMask = cr.dirty_mask;
      if (cr.nav_url && cr.nav_url !== urlInput.value.trim()) {
        urlInput.value = cr.nav_url;
        pushHistory(cr.nav_url);
      }
      runAll(false);
    }
  });

  // Mouse wheel scrolling on canvas
  canvas.addEventListener("wheel", (ev) => {
    if (modeSel.value !== "aml") return;
    ev.preventDefault();
    session.scrollY = Math.max(0, Math.min(2000, session.scrollY + Math.round(ev.deltaY * 0.5)));
    session.dirtyMask = 0;
    runAll(false);
  }, { passive: false });

  document.getElementById("btn-back")?.addEventListener("click", () => {
    if (session.back.length === 0) return;
    session.fwd.push({ url: urlInput.value.trim(), mode: modeSel.value, src: editor.value });
    const prev = session.back.pop();
    urlInput.value = prev.url; modeSel.value = prev.mode; editor.value = prev.src;
    session.lastUrl = prev.url; session.stateN = 0; session.scrollY = 0; session.dirtyMask = 0;
    runAll(false);
  });
  document.getElementById("btn-fwd")?.addEventListener("click", () => {
    if (session.fwd.length === 0) return;
    session.back.push({ url: urlInput.value.trim(), mode: modeSel.value, src: editor.value });
    const nxt = session.fwd.pop();
    urlInput.value = nxt.url; modeSel.value = nxt.mode; editor.value = nxt.src;
    session.lastUrl = nxt.url; session.stateN = 0; session.scrollY = 0; session.dirtyMask = 0;
    runAll(false);
  });
  chkHeatmap?.addEventListener("change", () => runAll(false));
  chkDark?.addEventListener("change", () => runAll(false));
  document.getElementById("find-input")?.addEventListener("input", () => runAll(false));
  document.getElementById("btn-render").addEventListener("click", () => { session.dirtyMask = 0; runAll(true); });
  document.getElementById("btn-audit-url").addEventListener("click", () => runAll(false));
  document.querySelectorAll("[data-preset]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const p = PRESETS[btn.dataset.preset];
      modeSel.value = p.mode;
      urlInput.value = p.url;
      editor.value = p.src;
      session.stateN = 0; session.scrollY = 0; session.dirtyMask = 0; session.dirtyCount = 0;
      runAll(true);
    });
  });

  editor.value = PRESETS.dashboard.src;
  runAll(false);
}

boot().catch((e) => {
  document.getElementById("inspector-log").textContent = `Boot error: ${e}`;
});
