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
      (style tile (bg @card) (fg @fg) (pad 14px) (radius 8px) (border 1px #30363d))))
  (state (clicks i64 0))
  (update (on (Inc) (set clicks (+ clicks 1))))
  (view
    (page :style root
      (h1 "AlienBrowser on AlienOS")
      (p "Pure S-expressions. 20 AlienOS domains. Zero ambient authority.")
      (grid :cols (auto-fit 240px) :gap 12px
        (box :style tile (h2 "Tier 1 Pure") (p "Zero network, zero storage, zero auto-fetch."))
        (box :style tile (h2 "Lean 4 Verified") (p "Capability attenuation & clip safety proven."))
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
      cap = needed;
      outPtr = exp.alien_wasm_alloc(cap);
      nn = invoke(outPtr, cap);
    }
    if (nn < 0) return null;
    return new Uint8Array(exp.memory.buffer, outPtr, nn).slice();
  } finally {
    exp.alien_wasm_free(outPtr, cap);
    if (payloadBytes !== null) exp.alien_wasm_free(inPtr, inAlloc);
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
  const { instance } = await WebAssembly.instantiate(await resp.arrayBuffer(), makeWasmImports());
  const exp = instance.exports;

  const osBytes = callBytes(exp, exp.browser_os_status_json, null, 4096);
  const osInfo = osBytes ? JSON.parse(TD.decode(osBytes)) : { ok: false };

  function runAll() {
    const t0 = performance.now();
    const urlStr = urlInput.value.trim();
    const urlBytes = callBytes(exp, exp.browser_audit_url_json, TE.encode(urlStr), 4096);
    const urlRep = urlBytes ? JSON.parse(TD.decode(urlBytes)) : { ok: false, error: "URL audit failed" };

    const srcBytes = TE.encode(editor.value);
    const mode = modeSel.value;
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
        const rgba = callBytes(exp, exp.browser_render_aml_rgba, srcBytes, 640 * 360 * 4 + 64);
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
        });
        rendered = true;
        tierPill.textContent = safeFlag ? "Safe Reader (Tier 0)" : "Legacy Tier-2";
        tierPill.className = "pill ok";
      } else {
        tierPill.textContent = "HTML BLOCKED";
        tierPill.className = "pill err";
      }
      rep = { ok: rendered, mode, safe_reader: !!safeFlag };
    }

    const dt = (performance.now() - t0).toFixed(2);
    renderTime.textContent = `${dt} ms (${rendered ? "rendered" : "blocked"})`;
    logEl.textContent = JSON.stringify({ url_audit: urlRep, document_audit: rep, alien_os: osInfo }, null, 2);
  }

  document.getElementById("btn-render").addEventListener("click", runAll);
  document.getElementById("btn-audit-url").addEventListener("click", runAll);
  document.querySelectorAll("[data-preset]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const p = PRESETS[btn.dataset.preset];
      modeSel.value = p.mode;
      urlInput.value = p.url;
      editor.value = p.src;
      runAll();
    });
  });

  editor.value = PRESETS.dashboard.src;
  runAll();
}

boot().catch((e) => {
  document.getElementById("inspector-log").textContent = `Boot error: ${e}`;
});
