#!/usr/bin/env node
// bench/playground/run_bench.mjs -- Reproducible Wasm32 size, memory & latency benchmark
// for the Zero-Server AlienPic Full-Stack Playground on AlienOS.
// Usage: node bench/playground/run_bench.mjs <dist-dir> [--out bench/playground/results.json]

import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { performance } from "node:perf_hooks";
import { pathToFileURL } from "node:url";

const TE = new TextEncoder();
const args = process.argv.slice(2);
const distDir = path.resolve(args[0] || "dist/alienpic-playground");
const outIdx = args.indexOf("--out");
const outPath = outIdx >= 0 && args[outIdx + 1] ? path.resolve(args[outIdx + 1]) : null;
const mergeIdx = args.indexOf("--merge");
const mergePath = mergeIdx >= 0 && args[mergeIdx + 1] ? path.resolve(args[mergeIdx + 1]) : null;

const runtimeName = typeof Bun !== "undefined" ? `bun-${Bun.version}` : `node-${process.version}`;

function gz9Len(buf) {
  return zlib.gzipSync(buf, { level: 9 }).length;
}

async function medianMs(fn, runs = 5) {
  const sample = await fn();
  const ts = [];
  for (let i = 0; i < runs; i++) {
    const t0 = performance.now();
    await fn();
    ts.push(performance.now() - t0);
  }
  ts.sort((a, b) => a - b);
  return { ms: Number(ts[Math.floor(runs / 2)].toFixed(2)), sample };
}

const { createStatelessWasmCaller, compileWasmModule } = await import(
  pathToFileURL(path.join(distDir, "playground_wasm_rt.mjs")).href
);
const { createPlaygroundEngine } = await import(
  pathToFileURL(path.join(distDir, "playground_engine.mjs")).href
);
const { createAlienOsHost } = await import(
  pathToFileURL(path.join(distDir, "playground_os_host.mjs")).href
);
const { WAREHOUSE_PRESETS } = await import(
  pathToFileURL(path.join(distDir, "playground_editor.mjs")).href
);

// 1. Measure all 7 Wasm32 binaries (raw, gz9, 0-import check, initial linear RAM)
const wasmFiles = [
  "alien_os.wasm",
  "alien_touch_vm_dev.wasm",
  "alien_touch_compiler.wasm",
  "alienpic_backend.wasm",
  "alienpic_warehouse.wasm",
  "alienpic_ml.wasm",
  "alienpic_llm.wasm",
];
const modules = {};
let totalWasmRaw = 0;
let totalWasmGz9 = 0;
let totalInitRamBytes = 0;
for (const f of wasmFiles) {
  const bytes = fs.readFileSync(path.join(distDir, f));
  const mod = new WebAssembly.Module(bytes);
  const imports = WebAssembly.Module.imports(mod).length;
  if (imports !== 0) throw new Error(`${f} has ${imports} unexpected Wasm imports`);
  const inst = new WebAssembly.Instance(mod, {});
  const initRamBytes = inst.exports.memory.buffer.byteLength;
  const gz = gz9Len(bytes);
  modules[f] = {
    raw_bytes: bytes.length,
    gz9_bytes: gz,
    init_ram_mib: Number((initRamBytes / 1048576).toFixed(2)),
    imports,
  };
  totalWasmRaw += bytes.length;
  totalWasmGz9 += gz;
  totalInitRamBytes += initRamBytes;
}

// Measure web shell (HTML + CSS + all shipped .mjs) and packs
let webShellRaw = 0;
let webShellGz9 = 0;
for (const name of fs.readdirSync(distDir)) {
  if (!/\.(html|css|mjs)$/.test(name)) continue;
  const b = fs.readFileSync(path.join(distDir, name));
  webShellRaw += b.length;
  webShellGz9 += gz9Len(b);
}
const manifest = JSON.parse(fs.readFileSync(path.join(distDir, "packs/manifest.json"), "utf8"));
const readPackB64 = (k) =>
  Buffer.from(fs.readFileSync(path.join(distDir, "packs", manifest.packs[k].file))).toString("base64");
const packsTotalBytes = Object.values(manifest.packs).reduce((s, p) => s + Number(p.bytes || 0), 0);

// 2. Measure runtime latencies (every arm asserts ok === true!)
const compMod = await compileWasmModule(fs.readFileSync(path.join(distDir, "alien_touch_compiler.wasm")));
const compCaller = createStatelessWasmCaller({ module: compMod, label: "bench_compiler" });
const uiSrcBytes = fs.readFileSync(path.join(distDir, "alienpic_live.aln"));
const compBench = await medianMs(() => {
  const r = compCaller.callBytes("ambc_compile", uiSrcBytes, { initCap: 65536, hasErrSentinel: true });
  if (!r.ok || r.bytes.length < 1000) throw new Error(`ambc_compile failed rc=${r.rc}`);
  return r.bytes.length;
}, 5);

const engine = await createPlaygroundEngine({
  compilerWasmBytes: fs.readFileSync(path.join(distDir, "alien_touch_compiler.wasm")),
  backendWasmBytes: fs.readFileSync(path.join(distDir, "alienpic_backend.wasm")),
  framedReadOnly: true,
});
await engine.init(fs.readFileSync(path.join(distDir, "backend_default.aln"), "utf8"));

const beAqlBench = await medianMs(async () => {
  const r = await engine.request({
    method: "POST",
    path: "/api/aql",
    body: JSON.stringify({
      aql: "(query :from posts :select (id author world likes) :order ((desc likes)) :limit 10)",
    }),
  });
  const j = JSON.parse(r.body);
  if (r.status !== 200 || !j.ok || !j.rows?.length) throw new Error(`backend aql failed: ${r.body}`);
  return j.rows.length;
}, 7);

const beSsrBench = await medianMs(async () => {
  const r = await engine.request({ method: "GET", path: "/p/24" });
  if (r.status !== 200 || !r.body.includes("<article")) throw new Error(`backend ssr failed: ${r.status}`);
  return r.body.length;
}, 7);

const whMod = await compileWasmModule(fs.readFileSync(path.join(distDir, "alienpic_warehouse.wasm")));
const whCaller = createStatelessWasmCaller({
  module: whMod,
  maxLinearBytes: 64 * 1024 * 1024,
  largePayloadThreshold: 48 * 1024 * 1024,
  label: "bench_wh",
});
const uB64 = readPackB64("users_dim_200");
const a10kB64 = readPackB64("account_events_10k");
const e40kB64 = readPackB64("engagement_events_40k");
const e1500B64 = readPackB64("engagement_events_1500");

const runWh = (aql, caller = whCaller) => {
  const r = caller.callJson("wh_query_aql", TE.encode(JSON.stringify({
    users_dim_b64: uB64, account_events_b64: a10kB64, engagement_events_b64: e40kB64, aql,
  })));
  if (!r.ok || !r.rows?.length) throw new Error(`wh_query_aql failed: ${r.error}`);
  return r.rows.length;
};
const coldOnceMs = (fn) => {
  const t0 = performance.now();
  fn();
  return Number((performance.now() - t0).toFixed(2));
};
const whFunnelColdMs = coldOnceMs(() => runWh(WAREHOUSE_PRESETS.funnel, createStatelessWasmCaller({ module: whMod, maxLinearBytes: 64 * 1024 * 1024, largePayloadThreshold: 48 * 1024 * 1024, label: "wh_cold_f" })));
const whJoinColdMs = coldOnceMs(() => runWh(WAREHOUSE_PRESETS.top_users, createStatelessWasmCaller({ module: whMod, maxLinearBytes: 64 * 1024 * 1024, largePayloadThreshold: 48 * 1024 * 1024, label: "wh_cold_j" })));
const whCteColdMs = coldOnceMs(() => runWh(WAREHOUSE_PRESETS.cte_window, createStatelessWasmCaller({ module: whMod, maxLinearBytes: 64 * 1024 * 1024, largePayloadThreshold: 48 * 1024 * 1024, label: "wh_cold_c" })));
const whFunnelBench = await medianMs(() => runWh(WAREHOUSE_PRESETS.funnel), 5);
const whJoinBench = await medianMs(() => runWh(WAREHOUSE_PRESETS.top_users), 5);
const whCteBench = await medianMs(() => runWh(WAREHOUSE_PRESETS.cte_window), 5);

const mlSplit = whCaller.callJson("wh_extract_ml_split", TE.encode(JSON.stringify({
  engagement_events_b64: e1500B64, max_train: 200, max_val: 120,
})));
if (!mlSplit.ok) throw new Error("wh_extract_ml_split failed");

const mlMod = await compileWasmModule(fs.readFileSync(path.join(distDir, "alienpic_ml.wasm")));
const mlCaller = createStatelessWasmCaller({ module: mlMod, label: "bench_ml" });
const recB64 = readPackB64("recsys_pretrained");
const mlStepBench = await medianMs(() => {
  const r = mlCaller.callJson("ml_train_step", TE.encode(JSON.stringify({
    pack_b64: recB64, batch: mlSplit.train.slice(0, 48), lr: 0.05, optimizer: "adamw",
  })));
  if (!r.ok || !Number.isFinite(r.eng_loss)) throw new Error(`ml_train_step failed: ${r.error}`);
  return Number(r.eng_loss.toFixed(4));
}, 5);

const llmMod = await compileWasmModule(fs.readFileSync(path.join(distDir, "alienpic_llm.wasm")));
const llmCaller = createStatelessWasmCaller({
  module: llmMod,
  maxLinearBytes: 64 * 1024 * 1024,
  largePayloadThreshold: 48 * 1024 * 1024,
  label: "bench_llm",
});
const llmB64 = readPackB64("alienpic_agent_llm_q8");
const llmColdMs = coldOnceMs(() => {
  const c = createStatelessWasmCaller({ module: llmMod, maxLinearBytes: 64 * 1024 * 1024, largePayloadThreshold: 48 * 1024 * 1024, label: "llm_cold" });
  const r = c.callJson("llm_generate", TE.encode(JSON.stringify({
    pack_b64: llmB64, prompt: "U: show europa photos\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7,
  })), { initCap: 131072 });
  if (!r.ok || !r.text) throw new Error(`llm_generate cold failed: ${r.error}`);
});
const llmBench = await medianMs(() => {
  const r = llmCaller.callJson("llm_generate", TE.encode(JSON.stringify({
    pack_b64: llmB64, prompt: "U: show europa photos\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7,
  })), { initCap: 131072 });
  if (!r.ok || !r.text) throw new Error(`llm_generate failed: ${r.error}`);
  return r.gen_tokens || 1;
}, 5);

const osHost = await createAlienOsHost({
  osWasmBytes: fs.readFileSync(path.join(distDir, "alien_os.wasm")),
  initialFiles: {
    "/apps/alienpic/ui.aln": fs.readFileSync(path.join(distDir, "alienpic_live.aln"), "utf8"),
    "/apps/alienpic/backend.aln": fs.readFileSync(path.join(distDir, "backend_default.aln"), "utf8"),
    "/apps/alienpic/model.aln": fs.readFileSync(path.join(distDir, "model_default.aln"), "utf8"),
  },
});
const osSnapBench = await medianMs(() => {
  const s = osHost.refreshSnapshot({ notify: false });
  const n = Object.keys(s?.domains || {}).length;
  if (n !== 10) throw new Error(`expected 10 OS domains, got ${n}`);
  return n;
}, 9);

engine.close();

const runMetrics = {
  runtime: runtimeName,
  compiler_ambc_ms: compBench.ms,
  compiler_ambc_bytes: compBench.sample,
  backend_aql_ms: beAqlBench.ms,
  backend_ssr_ms: beSsrBench.ms,
  warehouse_40k_funnel_ms: whFunnelBench.ms,
  warehouse_40k_join_ms: whJoinBench.ms,
  warehouse_40k_cte_window_ms: whCteBench.ms,
  warehouse_40k_funnel_cold_ms: whFunnelColdMs,
  warehouse_40k_join_cold_ms: whJoinColdMs,
  warehouse_40k_cte_window_cold_ms: whCteColdMs,
  ml_dcnv2_step48_ms: mlStepBench.ms,
  llm_minigpt_gen_ms: llmBench.ms,
  llm_minigpt_gen_cold_ms: llmColdMs,
  llm_minigpt_tokens: llmBench.sample,
  llm_minigpt_tok_per_sec: Number(((llmBench.sample * 1000) / Math.max(0.1, llmBench.ms)).toFixed(1)),
  os_snapshot_10dom_ms: osSnapBench.ms,
};

let result = {
  schema_version: 1,
  opt_level: "-O1 --verify-ir --wasm-strip --wasm-min-pages 16 (eager: --wasm-compact --wasm-stack-size 512; warehouse/ml: --wasm-compact --wasm-stack-size 256; llm: --wasm-stack-size 256)",
  bundle_sizes: {
    wasm_modules: modules,
    wasm_total_raw_bytes: totalWasmRaw,
    wasm_total_gz9_bytes: totalWasmGz9,
    wasm_total_init_ram_mib: Number((totalInitRamBytes / 1048576).toFixed(2)),
    web_shell_raw_bytes: webShellRaw,
    web_shell_gz9_bytes: webShellGz9,
    packs_total_bytes: packsTotalBytes,
  },
  runtimes: { [runtimeName]: runMetrics },
};

const browserIdx = args.indexOf("--browser-report");
if (browserIdx >= 0 && args[browserIdx + 1] && fs.existsSync(args[browserIdx + 1])) {
  result.browser_validation = JSON.parse(fs.readFileSync(args[browserIdx + 1], "utf8"));
}

if (mergePath && fs.existsSync(mergePath)) {
  const prev = JSON.parse(fs.readFileSync(mergePath, "utf8"));
  result.runtimes = { ...(prev.runtimes || {}), [runtimeName]: runMetrics };
}

const jsonOut = JSON.stringify(result, null, 2) + "\n";
if (outPath) {
  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  fs.writeFileSync(outPath, jsonOut, "utf8");
}
console.log(jsonOut);
process.exit(0);
