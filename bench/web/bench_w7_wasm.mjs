// bench/web/bench_w7_wasm.mjs -- W7: end-to-end wasm32-web Browser RPC vs Node JSON
// Usage: /usr/bin/node bench/web/bench_w7_wasm.mjs <parent-dir> <3|5>
// Creates a unique mkdtempSync scratch directory under <parent-dir> and
// removes only that directory when done. Both arms are live end-to-end HTTP/1.1
// keep-alive requests at matched 16-way concurrency (1 HTTP POST per RPC):
// the wasm arm encodes/decodes with the pure-Alien wasm32-web client and
// calls the live native ACR server, while the JSON arm uses a matched
// persistent HTTP/1.1 keep-alive client against a live local Node HTTP
// server serving the same triple operation.
// Latencies are in microseconds (us), server peak memory in KiB (VmHWM).

import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdtempSync, readFileSync, rmSync, statSync } from 'node:fs';
import { access } from 'node:fs/promises';
import { createServer } from 'node:http';
import { createConnection } from 'node:net';
import { gzipSync } from 'node:zlib';
import { constants as fsConstants } from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const NODE_BIN = '/usr/bin/node';
const CONCURRENCY = 16;
const PER_WORKER = 200;
const WARMUP_PER_WORKER = 16;
const TOTAL = CONCURRENCY * PER_WORKER;
const WARMUP_TOTAL = CONCURRENCY * WARMUP_PER_WORKER;
const I61_MIN = -(1n << 60n);
const I61_MAX = (1n << 60n) - 1n;
// Largest |x| whose triple still fits in signed 61-bit: floor((2^60 - 1) / 3).
const SAFE_MAX = 384307168202282325n;
const RPC_PATH = '/aln-rpc/alien.demo.v1.Math/triple';
const READY_TIMEOUT_MS = 15000;
const STOP_TIMEOUT_MS = 5000;

const scriptPath = fileURLToPath(import.meta.url);
const root = path.resolve(path.dirname(scriptPath), '..', '..');

// Hidden mode: live local Node HTTP JSON triple baseline server, spawned
// as an exact tracked child PID. Decimal strings preserve >53-bit values.
async function serveJson() {
  const send = (res, code, obj) => {
    const body = Buffer.from(JSON.stringify(obj), 'utf8');
    res.writeHead(code, { 'content-type': 'application/json', 'content-length': body.byteLength });
    res.end(body);
  };
  const server = createServer(async (req, res) => {
    if (req.method !== 'POST' || req.url !== RPC_PATH) return send(res, 404, { code: 5, message: 'Not Found' });
    const chunks = [];
    let total = 0;
    try {
      for await (const chunk of req) {
        total += chunk.length;
        if (total <= 1024 * 1024) chunks.push(chunk);
      }
    } catch {
      return; // A canceled request has no response stream left to write.
    }
    if (total > 1024 * 1024) return send(res, 413, { code: 8, message: 'body too large' });
    let parsed;
    try { parsed = JSON.parse(Buffer.concat(chunks).toString('utf8')); } catch {
      return send(res, 400, { code: 3, message: 'invalid JSON' });
    }
    const raw = parsed && typeof parsed === 'object' ? parsed.value : undefined;
    if (typeof raw !== 'string' || !/^-?[0-9]+$/.test(raw)) {
      return send(res, 400, { code: 3, message: 'value must be a decimal string' });
    }
    const value = BigInt(raw);
    const result = value * 3n;
    if (value < I61_MIN || value > I61_MAX || result < I61_MIN || result > I61_MAX) {
      return send(res, 400, { code: 3, message: 'value outside signed 61-bit range' });
    }
    send(res, 200, { result: result.toString() });
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  console.log(`READY ${server.address().port}`);
  const shutdown = () => { server.close(() => process.exit(0)); setTimeout(() => process.exit(0), 1000).unref(); };
  process.on('SIGTERM', shutdown);
  process.on('SIGINT', shutdown);
  await new Promise(() => {});
}

if (process.argv[2] === '--serve-json') {
  await serveJson();
  process.exit(0);
}

// Percentiles/medians computed here from raw samples; none is taken from a server/library.
const percentileOfSorted = (sorted, p) => {
  if (!sorted.length) throw new Error('percentile of empty sample');
  return sorted[Math.min(sorted.length - 1, Math.max(0, Math.ceil((p / 100) * sorted.length) - 1))];
};
const medianOf = (values) => {
  const s = [...values].sort((a, b) => a - b);
  const mid = Math.floor(s.length / 2);
  return s.length % 2 ? s[mid] : (s[mid - 1] + s[mid]) / 2;
};
const fmt = (n, digits = 3) => Number(n).toFixed(digits);

// Deterministic inputs per run; both arms use the same sequence, so their
// full checksums must agree. Every 256th input is an edge value.
function inputsForRun(runIndex) {
  const edges = [0n, 1n, -1n, 42n, -123456n, 384307168202282320n, -384307168202282320n,
    SAFE_MAX, -SAFE_MAX, 123456789012345678n, -98765432109876543n];
  let state = (0x9e3779b97f4a7c15n ^ BigInt(runIndex + 1) * 0x100000001b3n) & ((1n << 64n) - 1n);
  const span = 2n * SAFE_MAX + 1n;
  const out = new Array(TOTAL);
  for (let i = 0; i < TOTAL; i++) {
    state = (state * 6364136223846793005n + 1442695040888963407n) & ((1n << 64n) - 1n);
    out[i] = (state % span) - SAFE_MAX;
    if (i % 256 === 0) out[i] = edges[(i / 256) % edges.length];
  }
  return out;
}

function checksumOf(results) {
  const hash = createHash('sha256').update(results.join('\n'), 'utf8').digest('hex');
  let sum = 0n;
  for (const r of results) sum += BigInt(r);
  return { hash, sum: sum.toString() };
}

// Exact tracked children only: no scan of unrelated processes, no pkill.
const children = new Set();
const stopping = new Map();
let workdir = null;

const exited = (child) => child.exitCode !== null || child.signalCode !== null;

function waitForExit(child, ms) {
  if (exited(child)) return Promise.resolve(true);
  return new Promise((resolve) => {
    const timer = setTimeout(() => { child.off('exit', onExit); resolve(false); }, ms);
    const onExit = () => { clearTimeout(timer); resolve(true); };
    child.once('exit', onExit);
  });
}

function stopChild(child, label) {
  if (stopping.has(child)) return stopping.get(child);
  const p = (async () => {
    if (!child.pid || exited(child)) return;
    try { child.kill('SIGTERM'); } catch { /* already gone */ }
    if (await waitForExit(child, 1100)) return;
    try { child.kill('SIGKILL'); } catch { /* already gone */ }
    if (!await waitForExit(child, STOP_TIMEOUT_MS)) {
      throw new Error(`[FAIL] ${label} pid=${child.pid} did not exit after SIGKILL`);
    }
  })().finally(() => stopping.delete(child));
  stopping.set(child, p);
  return p;
}

async function stopAllChildren() {
  for (const child of [...children]) {
    try { await stopChild(child, 'tracked child'); } catch { /* exit code reports the failure */ }
  }
}

function removeWorkdir() {
  if (!workdir) return;
  const dir = workdir;
  workdir = null;
  rmSync(dir, { recursive: true, force: true });
}

async function handleSignal(sig) {
  await stopAllChildren();
  removeWorkdir();
  process.exit(sig === 'SIGINT' ? 130 : 143);
}

// Wait for the READY line via stdout data events; fail fast on spawn errors
// and on exit before READY. All readiness timers/listeners are cleared.
function startChild(cmd, args, label) {
  return new Promise((resolve, reject) => {
    // Match Node's single JS request lane with one ACR scheduler worker.
    const child = spawn(cmd, args, {
      cwd: root,
      env: { ...process.env, ALIEN_ACR_WORKERS: '1' },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    children.add(child);
    child.once('close', () => children.delete(child));
    let out = '';
    let err = '';
    let done = false;
    const cleanup = () => {
      clearTimeout(timer);
      child.stdout.off('data', onOut);
      child.stderr.off('data', onErr);
      child.off('exit', onExit);
      child.off('error', onError);
    };
    const fail = (e) => {
      if (done) return;
      done = true;
      cleanup();
      try { child.kill('SIGKILL'); } catch { /* already gone */ }
      reject(e);
    };
    const onOut = (d) => {
      out += d;
      if (out.length > 65536) out = out.slice(-65536);
      const m = out.match(/^READY (\d+)(?: (\S+))?\r?\n/m);
      if (m) { done = true; cleanup(); resolve({ child, port: Number(m[1]), schemaHash: m[2] ?? null }); }
    };
    const onErr = (d) => { err += d; if (err.length > 65536) err = err.slice(-65536); };
    const onExit = () => fail(new Error(`[FAIL] ${label} exited before READY (pid=${child.pid}): ${err.trim()} ${out.trim()}`));
    const onError = (e) => fail(new Error(`[FAIL] ${label} spawn failed: ${e.message}`));
    const timer = setTimeout(() => fail(new Error(`[FAIL] ${label}: no READY line within ${READY_TIMEOUT_MS} ms`)), READY_TIMEOUT_MS);
    child.stdout.setEncoding('utf8');
    child.stderr.setEncoding('utf8');
    child.stdout.on('data', onOut);
    child.stderr.on('data', onErr);
    child.once('exit', onExit);
    child.once('error', onError);
  });
}

// Peak memory of the known single server PID only; a missing VmHWM is an
// error, never a false zero.
function vmHwmKiB(pid) {
  const m = readFileSync(`/proc/${pid}/status`, 'utf8').match(/^VmHWM:\s+(\d+)\s+kB$/m);
  if (!m) throw new Error(`[FAIL] VmHWM not found for server pid=${pid}`);
  return Number(m[1]);
}

function compile(alienBin, args, label) {
  const r = spawnSync(alienBin, args, { cwd: root, encoding: 'utf8', timeout: 300000, killSignal: 'SIGKILL' });
  if (r.error) throw r.error;
  if (r.status !== 0) throw new Error(`[FAIL] ${label} compile failed (rc=${r.status}):\n${r.stdout || ''}\n${r.stderr || ''}`);
}

// Drive `count` requests at 16-way concurrency, verifying every answer
// exactly against input * 3. With lat/results given, records us latencies.
async function drive(inputs, callOne, count, lat, results) {
  const workers = [];
  for (let w = 0; w < CONCURRENCY; w++) {
    workers.push((async () => {
      for (let i = w; i < count; i += CONCURRENCY) {
        const input = inputs[i];
        const t0 = performance.now() * 1000;
        const got = await callOne(w, input);
        const elapsed = performance.now() * 1000 - t0;
        const expected = (input * 3n).toString();
        if (got !== expected) throw new Error(`[FAIL] wrong answer: input=${input} expected=${expected} got=${String(got)}`);
        if (lat) { lat[i] = elapsed; results[i] = got; }
      }
    })());
  }
  await Promise.all(workers);
}

// Matched persistent HTTP/1.1 keep-alive pool for the Node JSON arm (16 sockets,
// 1 HTTP POST per RPC, validating status, content-type, <= 1 MiB cap, and decimal string).
function parseJsonRespHeader(hdrStr) {
  const firstEnd = hdrStr.indexOf('\r\n');
  const statusLine = firstEnd >= 0 ? hdrStr.slice(0, firstEnd) : hdrStr;
  const sp1 = statusLine.indexOf(' ');
  const statusStr = sp1 >= 0 ? statusLine.slice(sp1 + 1, sp1 + 4) : '';
  const status = /^[0-9]{3}$/.test(statusStr) ? Number(statusStr) : 0;
  let cl = -1;
  let seenCl = false;
  let badCl = false;
  let ct = '';
  let pos = firstEnd >= 0 ? firstEnd + 2 : hdrStr.length;
  while (pos < hdrStr.length) {
    const next = hdrStr.indexOf('\r\n', pos);
    const end = next >= 0 ? next : hdrStr.length;
    const colon = hdrStr.indexOf(':', pos);
    if (colon > pos && colon < end) {
      const name = hdrStr.slice(pos, colon).trim().toLowerCase();
      const val = hdrStr.slice(colon + 1, end).trim();
      if (name === 'content-length') {
        if (seenCl || !/^[0-9]+$/.test(val)) {
          badCl = true;
        } else {
          seenCl = true;
          const n = Number(val);
          if (!Number.isSafeInteger(n)) badCl = true;
          else cl = n;
        }
      } else if (name === 'content-type') {
        ct = val.split(';')[0].trim().toLowerCase();
      }
    }
    if (next < 0) break;
    pos = next + 2;
  }
  if (badCl) cl = -1;
  return { status, cl, ct };
}

async function createJsonKeepAlivePool(port, poolSize) {
  const prefix = `POST ${RPC_PATH} HTTP/1.1\r\nHost: 127.0.0.1:${port}\r\nContent-Type: application/json\r\nConnection: keep-alive\r\nContent-Length: `;
  function openSlot() {
    return new Promise((resolve, reject) => {
      const sock = createConnection({ host: '127.0.0.1', port });
      sock.setNoDelay(true);
      let rxBuf = Buffer.alloc(0);
      let pending = null;
      let dead = false;
      let connected = false;
      const killSlot = (err) => {
        dead = true;
        rxBuf = Buffer.alloc(0);
        sock.destroy();
        if (!pending) return;
        const p = pending;
        pending = null;
        clearTimeout(p.timer);
        p.reject(err);
      };
      const tryParse = () => {
        if (!pending) return;
        const hdrEnd = rxBuf.indexOf('\r\n\r\n');
        if (hdrEnd < 0) {
          if (rxBuf.length > 65536) killSlot(new Error('[FAIL] JSON baseline response header exceeds 64 KiB'));
          return;
        }
        if (hdrEnd > 65536) return killSlot(new Error('[FAIL] JSON baseline response header exceeds 64 KiB'));
        const { status, cl, ct } = parseJsonRespHeader(rxBuf.subarray(0, hdrEnd).toString('latin1'));
        if (cl < 0 || cl > 1024 * 1024) return killSlot(new Error(`[FAIL] JSON baseline invalid content-length ${cl}`));
        const total = hdrEnd + 4 + cl;
        if (rxBuf.length < total) return;
        if (rxBuf.length > total) return killSlot(new Error('[FAIL] JSON baseline unsolicited trailing bytes'));
        const body = rxBuf.subarray(hdrEnd + 4, total);
        rxBuf = Buffer.alloc(0);
        const p = pending;
        pending = null;
        clearTimeout(p.timer);
        if (status < 200 || status >= 300) return p.reject(new Error(`[FAIL] JSON baseline HTTP ${status}`));
        if (ct !== 'application/json') return p.reject(new Error(`[FAIL] JSON baseline unexpected content-type ${ct}`));
        try {
          const data = JSON.parse(body.toString('utf8'));
          if (!data || typeof data.result !== 'string' || !/^-?[0-9]+$/.test(data.result)) {
            return p.reject(new Error('[FAIL] JSON baseline result is not a decimal string'));
          }
          p.resolve(data.result);
        } catch (e) {
          p.reject(e);
        }
      };
      sock.on('data', (chunk) => {
        if (dead || !pending) return killSlot(new Error('[FAIL] JSON baseline unsolicited data on idle socket'));
        rxBuf = rxBuf.length === 0 ? chunk : Buffer.concat([rxBuf, chunk]);
        tryParse();
      });
      sock.on('error', (err) => { dead = true; if (pending) killSlot(err); else if (!connected) reject(err); });
      sock.on('close', () => { dead = true; if (pending) killSlot(new Error('[FAIL] JSON baseline keep-alive closed')); else if (!connected) reject(new Error('[FAIL] JSON baseline closed before connect')); });
      sock.on('connect', () => {
        connected = true;
        resolve({
          call(val) {
            if (dead || sock.destroyed) return Promise.reject(new Error('[FAIL] JSON baseline keep-alive slot is closed'));
            if (pending) return Promise.reject(new Error('[FAIL] JSON baseline slot already busy'));
            const b = JSON.stringify({ value: val.toString() });
            const reqStr = `${prefix}${Buffer.byteLength(b)}\r\n\r\n${b}`;
            return new Promise((res, rej) => {
              const timer = setTimeout(() => killSlot(new Error('[FAIL] JSON baseline deadline exceeded')), 30000);
              pending = { resolve: res, reject: rej, timer };
              sock.write(reqStr);
            });
          },
          close() {
            killSlot(new Error('[FAIL] JSON baseline keep-alive pool closed'));
          },
        });
      });
    });
  }
  const slots = await Promise.all(Array.from({ length: poolSize }, () => openSlot()));
  return {
    callSlot(slotIdx, val) {
      if (!Number.isInteger(slotIdx) || slotIdx < 0 || slotIdx >= slots.length) {
        return Promise.reject(new RangeError(`[FAIL] JSON baseline invalid slot index ${slotIdx}`));
      }
      return slots[slotIdx].call(val);
    },
    close() { for (const s of slots) s.close(); },
  };
}

async function runArm(kind, inputs, ctx) {
  const isWasm = kind === 'wasm';
  const label = isWasm ? 'Alien ACR server' : 'Node JSON server';
  const { child, port, schemaHash } = isWasm
    ? await startChild(ctx.srvBin, [], label)
    : await startChild(NODE_BIN, [scriptPath, '--serve-json'], label);
  let pool = null;
  try {
    if (isWasm && !schemaHash) throw new Error('[FAIL] Alien server READY line had no schema hash');
    const url = `http://127.0.0.1:${port}${RPC_PATH}`;
    pool = isWasm
      ? await ctx.wasmClient.createHttpKeepAlivePool(url, schemaHash, CONCURRENCY)
      : await createJsonKeepAlivePool(port, CONCURRENCY);
    const callOne = (w, input) => pool.callSlot(w, input);
    // Repeated warmup, identical for both arms on every run.
    await drive(inputs, callOne, WARMUP_TOTAL);
    const lat = new Array(TOTAL);
    const results = new Array(TOTAL);
    const t0 = performance.now();
    await drive(inputs, callOne, TOTAL, lat, results);
    const elapsedMs = performance.now() - t0;
    const hwmKiB = vmHwmKiB(child.pid);
    const sorted = [...lat].sort((a, b) => a - b);
    return {
      throughput: TOTAL / (elapsedMs / 1000),
      p50: percentileOfSorted(sorted, 50),
      p99: percentileOfSorted(sorted, 99),
      results,
      checksum: checksumOf(results),
      hwmKiB,
    };
  } finally {
    if (pool) pool.close();
    await stopChild(child, label);
  }
}

async function main() {
  const [parentArg, runsArg] = process.argv.slice(2);
  if (!parentArg || (runsArg !== '3' && runsArg !== '5')) {
    console.error('Usage: /usr/bin/node bench/web/bench_w7_wasm.mjs <parent-dir> <3|5>');
    process.exit(2);
  }
  const runs = Number(runsArg);
  const parent = path.resolve(parentArg);
  if (!existsSync(parent) || !statSync(parent).isDirectory()) {
    console.error(`[FAIL] parent-dir must be an existing directory: ${parent}`);
    process.exit(2);
  }
  process.on('SIGINT', () => { void handleSignal('SIGINT'); });
  process.on('SIGTERM', () => { void handleSignal('SIGTERM'); });

  // Preflight: every required program and input must exist before any work.
  for (const rel of ['build/alien', 'tests/web/wasm_rpc_srv.aln', 'lib/exp/web/wasm_rpc.aln', 'lib/exp/web/wasm_bridge.mjs']) {
    if (!existsSync(path.join(root, rel))) { console.error(`[FAIL] preflight: ${rel} not found`); process.exit(1); }
  }
  try { await access(NODE_BIN, fsConstants.X_OK); await access(path.join(root, 'build/alien'), fsConstants.X_OK); } catch {
    console.error('[FAIL] preflight: node or build/alien not found or not executable');
    process.exit(1);
  }
  if (typeof WebAssembly?.validate !== 'function' || typeof fetch !== 'function') {
    console.error('[FAIL] preflight: this Node build lacks WebAssembly.validate or fetch');
    process.exit(1);
  }
  console.error(`[preflight] node=${NODE_BIN} ${process.version} root=${root} parent=${parent} runs=${runs}`);

  workdir = mkdtempSync(path.join(parent, 'w7-'));
  try {
    const alienBin = path.join(root, 'build/alien');
    const srvBin = path.join(workdir, 'wasm_rpc_srv');
    const wasmPath = path.join(workdir, 'client.wasm');
    compile(alienBin, ['--acr', '--strict-types', '-O2', '--lib-dir', 'lib',
      '--file', 'tests/web/wasm_rpc_srv.aln', '--out-elf', srvBin], 'native Alien server');
    compile(alienBin, ['--target', 'wasm32-web', '--lib-dir', 'lib',
      '--file', 'lib/exp/web/wasm_rpc.aln', '--out-obj', wasmPath], 'wasm32-web client');
    const wasmBytes = readFileSync(wasmPath);
    if (!WebAssembly.validate(wasmBytes)) throw new Error('[FAIL] compiled .wasm failed WebAssembly.validate');
    const { createAlienRpcWasmClient } = await import(pathToFileURL(path.join(root, 'lib/exp/web/wasm_bridge.mjs')).href);
    const ctx = { srvBin, wasmClient: await createAlienRpcWasmClient(wasmBytes) };
    try {

    // Pair arms by run and alternate which arm runs first, so neither arm
    // systematically benefits from cache/thermal ordering.
    const wasmRuns = [];
    const jsonRuns = [];
    for (let run = 0; run < runs; run++) {
      const inputs = inputsForRun(run);
      const order = run % 2 ? ['json', 'wasm'] : ['wasm', 'json'];
      const byKind = {};
      for (const kind of order) {
        byKind[kind] = await runArm(kind, inputs, ctx);
        const b = byKind[kind];
        console.error(`[run ${run + 1}/${runs}] ${kind} ${fmt(b.throughput, 1)} req/s p50=${fmt(b.p50, 0)}us p99=${fmt(b.p99, 0)}us hwm=${b.hwmKiB}KiB checksum=${b.checksum.hash}`);
      }
      wasmRuns.push(byKind.wasm);
      jsonRuns.push(byKind.json);
    }

    for (let run = 0; run < runs; run++) {
      if (wasmRuns[run].checksum.hash !== jsonRuns[run].checksum.hash
        || wasmRuns[run].checksum.sum !== jsonRuns[run].checksum.sum) {
        throw new Error(`[FAIL] run ${run + 1} checksum mismatch: wasm=${wasmRuns[run].checksum.hash} json=${jsonRuns[run].checksum.hash}`);
      }
    }

    const summarize = (rs) => ({
      throughput: medianOf(rs.map((r) => r.throughput)),
      p50: medianOf(rs.map((r) => r.p50)),
      p99: medianOf(rs.map((r) => r.p99)),
      hwmKiB: medianOf(rs.map((r) => r.hwmKiB)),
    });
    const wasmMed = summarize(wasmRuns);
    const jsonMed = summarize(jsonRuns);
    const verified = runs * TOTAL;

    const perRun = wasmRuns.map((w, i) => [['Wasm ALNR bridge', w], ['Node JSON', jsonRuns[i]]].map(([arm, r]) =>
      `| ${i + 1} | ${arm} | ${fmt(r.throughput, 1)} | ${fmt(r.p50, 0)} | ${fmt(r.p99, 0)} | ${fmt(r.hwmKiB, 0)} | ${r.checksum.hash} | ${r.checksum.sum} |`).join('\n')).join('\n');
    console.log([
      '### W7: wasm32-web Browser RPC (ALNR BigInt) vs Node JSON', '',
      `Live end-to-end triple RPCs with 16 concurrent calls and one server request worker per arm. ${TOTAL} requests per run, median of ${runs} runs. Every answer verified exactly against input * 3 as a decimal string. Inputs are 61-bit BigInts with |input| <= 384307168202282325 so every triple stays in the signed 61-bit range.`, '',
      '#### Sizes', '', '| Artifact | Bytes |', '| --- | ---: |',
      `| wasm32-web client .wasm (\`lib/exp/web/wasm_rpc.aln\`) | ${wasmBytes.length} |`,
      `| wasm32-web client .wasm.gz | ${gzipSync(wasmBytes).length} |`,
      `| wasm bridge (\`lib/exp/web/wasm_bridge.mjs\`) | ${statSync(path.join(root, 'lib/exp/web/wasm_bridge.mjs')).size} |`,
      `| Native ACR server ELF (\`tests/web/wasm_rpc_srv.aln\`, --acr -O2) | ${statSync(srvBin).size} |`, '',
      '#### Results (median)', '', '| Arm | Throughput (req/s) | p50 (us) | p99 (us) | Server peak VmHWM (KiB) | Verified |', '| --- | ---: | ---: | ---: | ---: | ---: |',
      `| Wasm ALNR bridge (HTTP/1.1 keep-alive) + Alien ACR server | ${fmt(wasmMed.throughput, 1)} | ${fmt(wasmMed.p50, 0)} | ${fmt(wasmMed.p99, 0)} | ${fmt(wasmMed.hwmKiB, 0)} | ${verified} |`,
      `| Node JSON (HTTP/1.1 keep-alive, decimal strings) + local Node HTTP server | ${fmt(jsonMed.throughput, 1)} | ${fmt(jsonMed.p50, 0)} | ${fmt(jsonMed.p99, 0)} | ${fmt(jsonMed.hwmKiB, 0)} | ${verified} |`, '',
      `Speedup (wasm throughput / JSON throughput): **${(wasmMed.throughput / jsonMed.throughput).toFixed(2)}x**`, '',
      '#### Per-run samples', '', '| Run | Arm | Throughput (req/s) | p50 (us) | p99 (us) | Server peak VmHWM (KiB) | Checksum (SHA-256, input order) | Result sum |', '| ---: | --- | ---: | ---: | ---: | ---: | --- | ---: |', perRun, '',
      '#### Raw samples (run 1, first 5 inputs, identical for both arms)', '',
      ...inputsForRun(0).slice(0, 5).map((input, i) => `- ${input} -> ${wasmRuns[0].results[i]}`), '',
      `[PASS] W7: ${verified} verified requests per arm, ${runs} runs, checksums agree on every run.`,
    ].join('\n'));
    } finally {
      ctx.wasmClient.close();
    }
  } finally {
    await stopAllChildren();
    removeWorkdir();
  }
}

try {
  await main();
} catch (err) {
  await stopAllChildren();
  removeWorkdir();
  console.error(err instanceof Error ? err.message : String(err));
  process.exit(1);
}
