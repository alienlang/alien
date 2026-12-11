#!/usr/bin/env node
/**
 * Automated Node.js E2E & adversarial regression suite for the AlienDB Mobile Interactive Web Playground (/db-mobile/).
 * Verifies the built static bundle (exact 11-file inventory, ^[a-z0-9_.-]+$, zero symlinks, parsed meta CSP without
 * frame-ancestors, zero inline scripts/styles/on*= handlers, zero external URLs, 0-import Wasm32 modules, exact SHA-256
 * manifest) and exercises all 5 live panels + concurrency, integrity, pagination, UTF-8, and OPFS fallback regressions.
 *
 * Usage: node examples/db_mobile/playground/e2e_test.mjs [BUNDLE_DIR]
 */

import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const bundleDir = path.resolve(process.argv[2] || 'build/db-mobile-pages');
assert.ok(fs.existsSync(bundleDir), `missing bundle directory: ${bundleDir}`);
assert.ok(fs.lstatSync(bundleDir).isDirectory(), `bundle path must be a regular directory: ${bundleDir}`);

const REQUIRED_ASSETS = [
  'index.html',
  'playground.css',
  'playground_app.mjs',
  'index.mjs',
  'worker.mjs',
  'wasm_bridge.mjs',
  'opfs_adapter.mjs',
  'admp_codec.mjs',
];

const REQUIRED_MODULES = [
  ['profile_full', 'profile_full.wasm'],
  ['profile_seal', 'profile_seal.wasm'],
];

const EXPECTED_INVENTORY = new Set([
  ...REQUIRED_ASSETS,
  ...REQUIRED_MODULES.map(([, f]) => f),
  'playground_manifest.json',
]);

// Shared forbidden external URL patterns (identical to publish_pages.aln).
const FORBIDDEN_PATTERNS = [
  'http://',
  'https://',
  'wss://',
  'ws://',
  'cdn.',
  'googleapis',
  'unpkg.com',
  'jsdelivr',
  'cdnjs.',
  'fonts.gstatic',
];

const SAFE_FNAME_RE = /^[a-z0-9_.-]+$/;

function sha256Hex(buf) {
  return crypto.createHash('sha256').update(buf).digest('hex');
}

// 1. Exact 11-file directory inventory, strict filename regex, zero symlinks/subdirs
const dirEntries = fs.readdirSync(bundleDir);
assert.equal(dirEntries.length, 11, `expected exact 11 bundle entries, found ${dirEntries.length}: ${dirEntries.join(', ')}`);
for (const entry of dirEntries) {
  assert.ok(SAFE_FNAME_RE.test(entry) && !entry.startsWith('.') && !entry.includes('..'), `invalid filename: ${entry}`);
  assert.ok(EXPECTED_INVENTORY.has(entry), `stray file or directory in bundle: ${entry}`);
  const st = fs.lstatSync(path.join(bundleDir, entry));
  assert.ok(st.isFile() && !st.isSymbolicLink(), `bundle entry must be a regular non-symlink file: ${entry}`);
}
for (const req of EXPECTED_INVENTORY) {
  assert.ok(dirEntries.includes(req), `missing required bundle file: ${req}`);
}

const manifestPath = path.join(bundleDir, 'playground_manifest.json');
const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
assert.equal(manifest.schema, 'alien.db_mobile.playground.v1', 'unexpected manifest schema');
assert.equal(Object.keys(manifest.modules).length, 2, 'manifest.modules must have exact 2 entries');
assert.equal(Object.keys(manifest.assets).length, 8, 'manifest.assets must have exact 8 entries');
assert.equal(manifest.scorecard?.sqljs_source, 'bench/db/results_edge_w10.json', 'sqljs baseline must record benchmark JSON source');
assert.equal(manifest.scorecard?.sizes_source, 'bench/db_mobile/results_sizes.json', 'profile sizes must record benchmark JSON source');
assert.ok(manifest.scorecard?.sqljs_gzip9_bytes > 0, 'sqljs_gzip9_bytes must be positive');

// 2. Verify Wasm32 modules: byte length, SHA-256, magic header, 0 host imports
const fullWasmBytes = new Uint8Array(fs.readFileSync(path.join(bundleDir, 'profile_full.wasm')));
const sealWasmBytes = new Uint8Array(fs.readFileSync(path.join(bundleDir, 'profile_seal.wasm')));

for (const [key, fname] of REQUIRED_MODULES) {
  const bytes = key === 'profile_full' ? fullWasmBytes : sealWasmBytes;
  const entry = manifest.modules[key];
  assert.ok(entry, `manifest missing module ${key}`);
  assert.equal(entry.file, fname, `${key} file mapping mismatch`);
  assert.equal(bytes.byteLength, entry.bytes, `${key} byte length mismatch`);
  assert.equal(sha256Hex(bytes), entry.sha256, `${key} sha256 mismatch`);
  if (entry.gzip9_bytes !== undefined) {
    assert.ok(entry.gzip9_bytes > 0, `${key} gzip9_bytes must never be <= 0 when present`);
  }
  assert.deepEqual(
    Array.from(bytes.subarray(0, 8)),
    [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00],
    `${key} invalid wasm32 magic header`,
  );
  const mod = new WebAssembly.Module(bytes);
  assert.equal(WebAssembly.Module.imports(mod).length, 0, `${key} must have 0 host imports`);
}

// 3. Verify all 8 text assets: digests, zero external URLs, parsed meta CSP & HTML/CSS contracts
function verifyParsedCspAndHtml(html) {
  const metaMatches = [...html.matchAll(/<meta\b[^>]*>/gi)];
  const cspContents = [];
  for (const m of metaMatches) {
    const tag = m[0];
    const heq = /\bhttp-equiv\s*=\s*(?:"([^"]*)"|'([^']*)')/i.exec(tag);
    if (heq && (heq[1] || heq[2]).trim().toLowerCase() === 'content-security-policy') {
      const content = /\bcontent\s*=\s*(?:"([^"]*)"|'([^']*)')/i.exec(tag);
      assert.ok(content && (content[1] || content[2]).trim().length > 0, 'CSP meta missing content attribute');
      cspContents.push((content[1] || content[2]).trim());
    }
  }
  assert.equal(cspContents.length, 1, 'index.html must contain exactly one CSP <meta> tag');
  const cspRaw = cspContents[0];
  const cspLo = cspRaw.toLowerCase();
  for (const bad of ["'unsafe-inline'", "'unsafe-eval'", '*', 'blob:', 'data:']) {
    assert.equal(cspLo.includes(bad), false, `forbidden CSP token "${bad}" in meta CSP`);
  }
  const directives = new Map();
  for (const part of cspRaw.split(';')) {
    const norm = part.trim().replace(/\s+/g, ' ');
    if (!norm) continue;
    const sp = norm.indexOf(' ');
    assert.ok(sp > 0, `malformed CSP directive: ${norm}`);
    const name = norm.slice(0, sp).toLowerCase();
    const val = norm.slice(sp + 1).trim();
    assert.equal(directives.has(name), false, `duplicate CSP directive: ${name}`);
    directives.set(name, val);
  }
  assert.equal(directives.has('frame-ancestors'), false, 'frame-ancestors must not appear in <meta> CSP');
  const expectedDirs = {
    'default-src': "'none'",
    'script-src': "'self' 'wasm-unsafe-eval'",
    'style-src': "'self'",
    'img-src': "'self'",
    'connect-src': "'self'",
    'worker-src': "'self'",
    'base-uri': "'none'",
    'form-action': "'none'",
  };
  assert.equal(directives.size, Object.keys(expectedDirs).length, 'unexpected CSP directive count');
  for (const [k, v] of Object.entries(expectedDirs)) {
    assert.equal(directives.get(k), v, `CSP ${k} mismatch`);
  }
  assert.equal(/<style\b/i.test(html), false, 'inline <style> forbidden under strict CSP');
  assert.equal(/<[^>]*\sstyle\s*=/i.test(html), false, 'inline style= attribute forbidden under strict CSP');
  assert.equal(/<[^>]*\son[a-z]+\s*=/i.test(html), false, 'inline on*= event handler forbidden under strict CSP');

  const scripts = [...html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/gi)];
  assert.ok(scripts.length >= 1, 'index.html must load module script');
  for (const [, attrs, body] of scripts) {
    assert.equal(body.trim(), '', 'inline <script> body forbidden under strict CSP');
    const srcM = /\bsrc\s*=\s*(?:"([^"]*)"|'([^']*)')/i.exec(attrs);
    const src = srcM ? srcM[1] || srcM[2] : '';
    assert.ok(src.startsWith('./') && SAFE_FNAME_RE.test(src.slice(2)), `script src must be local ./ file: ${src}`);
  }
  assert.ok(/<noscript>/i.test(html), 'index.html must include a <noscript> notice');
  assert.ok(html.includes('Top-k:'), 'Panel 1 must label result count as Top-k');
  assert.ok(/id="btn-seal-write"[^>]*disabled/i.test(html), 'Write & Seal button must start disabled');
  assert.ok(/id="btn-tamper-test"[^>]*disabled/i.test(html), 'Tamper button must start disabled');
}

function verifyCssContracts(css) {
  assert.ok(/\[hidden\]\s*\{\s*display:\s*none\s*!important;/s.test(css), 'CSS must enforce [hidden] { display: none !important; }');
  assert.ok(/\.btn-mini\s*\{[^}]*min-height:\s*44px/s.test(css), '.btn-mini must have min-height: 44px');
  assert.ok(/\.text-input\s*\{[^}]*font-size:\s*16px/s.test(css), '.text-input must use font-size: 16px for iOS Safari');
  assert.ok(/\.tele-val\s*\{[^}]*overflow-wrap:\s*anywhere/s.test(css), '.tele-val must wrap with overflow-wrap: anywhere');
  assert.equal(/\.tele-val\s*\{[^}]*white-space:\s*nowrap/s.test(css), false, '.tele-val must not use nowrap clipping');
  assert.equal(/html,\s*body\s*\{[^}]*overflow-x:\s*hidden/s.test(css), false, 'html/body must not hide horizontal overflow');
}

for (const fname of REQUIRED_ASSETS) {
  const fp = path.join(bundleDir, fname);
  const raw = fs.readFileSync(fp);
  const entry = manifest.assets[fname];
  assert.ok(entry, `manifest missing asset ${fname}`);
  assert.equal(raw.byteLength, entry.bytes, `${fname} byte length mismatch`);
  assert.equal(sha256Hex(raw), entry.sha256, `${fname} sha256 mismatch`);

  const text = raw.toString('utf8');
  const lo = text.toLowerCase();
  for (const pat of FORBIDDEN_PATTERNS) {
    assert.equal(lo.includes(pat), false, `forbidden external pattern "${pat}" found in ${fname}`);
  }
  if (fname === 'index.html') verifyParsedCspAndHtml(text);
  if (fname === 'playground.css') verifyCssContracts(text);
  if (fname === 'index.html' || fname === 'playground.css' || fname === 'playground_app.mjs') {
    assert.equal(text.includes('\u2014'), false, `${fname} must not contain em dashes`);
  }
}

// 4. Import bundled playground_app.mjs & SDK
const appMod = await import(pathToFileURL(path.join(bundleDir, 'playground_app.mjs')).href);
const sdkMod = await import(pathToFileURL(path.join(bundleDir, 'index.mjs')).href);
const {
  PlaygroundController,
  createInMemoryOpfsProvider,
  createSearchCoordinator,
  renderScorecardBars,
  validateManifest,
  verifyWasmIntegrity,
} = appMod;
const { AlienDBError } = sdkMod;

// 5. Manifest validation & Wasm integrity verification tests
assert.ok(validateManifest(manifest) !== null, 'valid manifest must pass validateManifest');
assert.equal(validateManifest({ schema: 'wrong' }), null, 'invalid schema must fail validateManifest');
await assert.rejects(
  () => verifyWasmIntegrity(fullWasmBytes.subarray(0, 100), manifest.modules.profile_full, 'profile_full.wasm'),
  (err) => err instanceof AlienDBError && err.code === 'integrity-error',
  'truncated Wasm must fail integrity byte-length check',
);
const badShaMeta = { ...manifest.modules.profile_full, sha256: '0'.repeat(64) };
await assert.rejects(
  () => verifyWasmIntegrity(fullWasmBytes, badShaMeta, 'profile_full.wasm'),
  (err) => err instanceof AlienDBError && err.code === 'integrity-error',
  'mismatched SHA-256 must fail integrity check',
);

// Verify renderScorecardBars never fabricates constants when manifest is missing
{
  const fakeNodes = [];
  const fakeDoc = {
    createElement(tag) {
      const node = {
        tag,
        className: '',
        textContent: '',
        children: [],
        append(...kids) {
          this.children.push(...kids);
        },
      };
      fakeNodes.push(node);
      return node;
    },
  };
  const prevDoc = globalThis.document;
  globalThis.document = fakeDoc;
  try {
    const container = fakeDoc.createElement('div');
    renderScorecardBars(container, null, false);
    const rendered = JSON.stringify(container);
    assert.ok(rendered.includes('unavailable'), 'missing manifest must render unavailable');
    for (const bad of ['500942', '336384', '235220', '322851', '434980', '90000']) {
      assert.equal(rendered.includes(bad), false, `missing manifest must never render fabricated constant ${bad}`);
    }
  } finally {
    globalThis.document = prevDoc;
  }
}

// 6. Core 5-panel E2E + concurrency, pagination, UTF-8, tamper, and race regressions
let sealLoaderCalls = 0;
let sealLoadDelayMs = 0;
const ctrl = new PlaygroundController({
  manifest,
  fullWasmBytes,
  loadSealWasm: async () => {
    sealLoaderCalls++;
    if (sealLoadDelayMs > 0) await new Promise((r) => setTimeout(r, sealLoadDelayMs));
    return sealWasmBytes;
  },
  preferOpfsWorker: false,
});

try {
  // 6a. Boot + 1,000 docs + 256 HNSW vectors (seal stays 0 B)
  const boot = await ctrl.boot({ initialDocs: 1000, initialVecDocs: 256 });
  assert.equal(boot.docCount, 1000, 'initial corpus must have 1,000 docs');
  assert.equal(boot.vecCount, 256, 'initial HNSW sidecar must index 256 vectors');
  assert.equal(sealLoaderCalls, 0, 'profile_seal.wasm must NOT load during boot');
  assert.equal(ctrl.sealLoadedBytes, 0, 'sealLoadedBytes must be 0 before toggling seal');

  // 6b. Panel 1: Instant BM25 prefix search on all 5 sample chips
  for (const chip of ['al', 'wasm', 'sync', 'encrypt', 'vector']) {
    const res = await ctrl.searchBm25(chip, 6n);
    assert.ok(res.hits.length >= 1, `BM25 prefix search for "${chip}" must return hits`);
    assert.ok(res.latencyMs >= 0, `BM25 search latency for "${chip}" must be non-negative`);
  }

  // 6c. Out-of-order keystroke & hybrid mode search race regression (Opus H1 / Sol #8)
  {
    const delaysP1 = new Map([
      ['al', 60],
      ['alzzzq', 20],
      ['', 5],
    ]);
    const delayedCtrl = {
      async searchBm25(q, k, isStale) {
        const d = delaysP1.get(q) ?? 0;
        if (d > 0) await new Promise((r) => setTimeout(r, d));
        if (isStale && isStale()) return null;
        return await ctrl.searchBm25(q, k, isStale);
      },
      async searchVectorOrHybrid(q, mode, k, isStale) {
        const d = mode === 'hybrid' ? 60 : 10;
        await new Promise((r) => setTimeout(r, d));
        if (isStale && isStale()) return null;
        return await ctrl.searchVectorOrHybrid(q, mode, k, isStale);
      },
    };
    const coord = createSearchCoordinator(delayedCtrl);
    const [r1, r2, r3] = await Promise.all([
      coord.runBm25('al', 6n),
      coord.runBm25('alzzzq', 6n),
      coord.runBm25('', 6n),
    ]);
    assert.equal(r1.stale, true, 'slow earlier keystroke "al" must be discarded as stale');
    assert.equal(r2.stale, true, 'superseded keystroke "alzzzq" must be discarded as stale');
    assert.equal(r3.stale, false, 'latest keystroke "" must win');
    assert.equal(r3.result.query, '', 'winning Panel 1 result must match final query');

    const [h1, h2] = await Promise.all([
      coord.runHybrid('offline encrypted sync', 'hybrid', 5n),
      coord.runHybrid('offline encrypted sync', 'vector', 5n),
    ]);
    assert.equal(h1.stale, true, 'slow earlier hybrid mode must be discarded as stale');
    assert.equal(h2.stale, false, 'latest vector mode must win');
    assert.equal(h2.mode, 'vector', 'winning Panel 2 label/mode must be vector');
    assert.equal(h2.result.hits.length, 5, 'winning Panel 2 vector query must return top-5');
  }

  // 6d. Panel 2: Live BM25, Vector ANN, and Hybrid RRF search
  const bm25Only = await ctrl.searchVectorOrHybrid('offline encrypted sync', 'bm25', 5n);
  const vecOnly = await ctrl.searchVectorOrHybrid('offline encrypted sync', 'vector', 5n);
  const hybridRrf = await ctrl.searchVectorOrHybrid('offline encrypted sync', 'hybrid', 5n);
  assert.ok(bm25Only.hits.length >= 1, 'BM25 mode must return hits');
  assert.equal(vecOnly.hits.length, 5, 'Vector ANN (HNSW) mode must return top-5 hits');
  assert.equal(hybridRrf.hits.length, 5, 'Hybrid RRF mode must return top-5 hits');

  // 6e. Panel 3: CJK UTF-8 byte-limit rejection without PK burn (Opus M2 / Sol #9)
  const pkABeforeReject = ctrl.nextNotePkA;
  const pkBBeforeReject = ctrl.nextNotePkB;
  await assert.rejects(
    () => ctrl.addReplicaNote('A', '漢'.repeat(100), 'valid body'),
    (err) => err instanceof AlienDBError && err.code === 'invalid-input' && err.message.includes('UTF-8 bytes'),
    '300-byte CJK title must be rejected before write',
  );
  assert.equal(ctrl.nextNotePkA, pkABeforeReject, 'rejected write on A must NOT burn PK');
  await assert.rejects(
    () => ctrl.addReplicaNote('B', 'valid title', '漢'.repeat(180)),
    (err) => err instanceof AlienDBError && err.code === 'invalid-input' && err.message.includes('UTF-8 bytes'),
    '540-byte CJK body must be rejected before write',
  );
  assert.equal(ctrl.nextNotePkB, pkBBeforeReject, 'rejected write on B must NOT burn PK');

  // 6f. Panel 3: Concurrent syncReplicas() single-flight coalescing (Opus M2 / Sol #10)
  await ctrl.addReplicaNote('A', 'Mobile Offline Draft', 'Written on Replica A while offline');
  await ctrl.addReplicaNote('B', 'Desktop Review Note', 'Written on Replica B while offline');
  await ctrl.editReplicaNote('A', 1n, 'Updated checklist body on Replica A');

  const [syncRes1, syncRes2] = await Promise.all([ctrl.syncReplicas(), ctrl.syncReplicas()]);
  assert.equal(syncRes1.converged, true, 'first concurrent syncReplicas must converge');
  assert.equal(syncRes2.converged, true, 'second concurrent syncReplicas must coalesce and converge');
  assert.equal(syncRes1.notesA.length, 5, 'Replica A must have all 5 merged notes');
  assert.deepEqual(syncRes1.notesA, syncRes1.notesB, 'Replicas A and B must match across all columns (incl. author)');

  // 6g. Panel 3: >64 notes cursor pagination + disjoint parity-lane PK non-collision (Opus L5 / Sol #11/#12)
  const insertedPksA = [];
  const insertedPksB = [];
  for (let i = 0; i < 70; i++) {
    const rA = await ctrl.addReplicaNote('A', `Bulk A #${i}`, `Payload A ${i}`);
    insertedPksA.push(rA.pk);
    const rB = await ctrl.addReplicaNote('B', `Bulk B #${i}`, `Payload B ${i}`);
    insertedPksB.push(rB.pk);
  }
  assert.ok(insertedPksA.every((pk) => pk % 2n === 0n), 'all Replica A PKs must use even parity lane (2*k)');
  assert.ok(insertedPksB.every((pk) => pk % 2n === 1n), 'all Replica B PKs must use odd parity lane (2*k + 1)');
  assert.equal(new Set([...insertedPksA, ...insertedPksB]).size, 140, 'zero PK collisions across 140 notes');

  // Exercise bounded budget / resumable Paused path, then full convergence
  let bulkSync = await ctrl.syncReplicas({ maxRounds: 1, roundBudget: 1n });
  assert.equal(bulkSync.paused, true, '1-round budget on 140 new notes must pause cleanly');
  assert.equal(bulkSync.status, 'paused', 'budget-exhausted pass must report paused status');
  const pausedPassId = bulkSync.passId;
  bulkSync = await ctrl.syncReplicas({ maxRounds: 128, roundBudget: 16n });
  assert.equal(bulkSync.passId, pausedPassId, 'follow-up sync must resume the exact same paused passId');
  assert.equal(bulkSync.converged, true, '>140 notes Merkle sync must converge');
  assert.equal(bulkSync.notesA.length, 145, 'cursor pagination must return all 145 notes (no 64-row cap)');
  assert.equal(bulkSync.notesB.length, 145, 'Replica B must also paginate all 145 notes');
  assert.deepEqual(bulkSync.notesA, bulkSync.notesB, 'all 145 notes must match across pk/title/body/author');

  // 6h. Panel 4: Rapid ON/OFF/ON seal toggle race + ephemeral random keys + strict auth-failed (Opus H3 / Sol #3/#7/#17)
  sealLoadDelayMs = 40;
  const [tOn1, tOff1, tOn2] = await Promise.all([
    ctrl.toggleSeal(true, 'Race payload 1'),
    ctrl.toggleSeal(false),
    ctrl.toggleSeal(true, 'Race payload final'),
  ]);
  sealLoadDelayMs = 0;
  assert.equal(tOn1.enabled, true, 'queued ON #1 must succeed cleanly');
  assert.equal(tOff1.enabled, false, 'queued OFF must succeed cleanly');
  assert.equal(tOn2.enabled, true, 'queued ON #2 must succeed cleanly');
  assert.equal(sealLoaderCalls, 1, 'concurrent seal toggles must share ONE profile_seal.wasm loader promise');
  assert.equal(ctrl.sealEnabled, true, 'final committed state must be ON');
  assert.equal(tOn2.readback, 'Race payload final', 'final readback must match last ON');
  assert.equal(new TextDecoder().decode(tOn2.sealedEnv.subarray(0, 4)), 'ADME', 'sealed envelope must carry ADME header');

  // Verify ephemeral random keys (non-zero while ON, wiped on OFF, fresh random on re-ON)
  const keyRef1 = ctrl._sealCfg.dekAtRest;
  const keyCopy1 = keyRef1.slice();
  assert.ok(keyCopy1.some((b) => b !== 0), 'active ephemeral key must be non-zero');

  // Strict auth-failed tamper check
  const tamperOk = await ctrl.testSealTamper();
  assert.equal(tamperOk.rejected, true, 'bit-flipped ADME envelope must be rejected');
  assert.equal(tamperOk.code, 'auth-failed', 'bit-flipped ADME envelope must report auth-failed');

  // Non-auth-failed exception MUST surface as an error, NEVER pass!
  const origSyncOpen = ctrl.sealedDb.syncOpen.bind(ctrl.sealedDb);
  ctrl.sealedDb.syncOpen = async () => {
    throw new AlienDBError('handle-poisoned', 'simulated transport failure');
  };
  await assert.rejects(
    () => ctrl.testSealTamper(),
    (err) => err instanceof AlienDBError && err.code === 'handle-poisoned',
    'non-auth-failed exception in tamper check must surface as a failure',
  );
  ctrl.sealedDb.syncOpen = origSyncOpen;

  // Toggle OFF -> verify keys zeroed and state cleared
  await ctrl.toggleSeal(false);
  assert.equal(ctrl.sealEnabled, false);
  assert.equal(ctrl.sealedDb, null);
  assert.equal(ctrl._sealCfg, null);
  assert.ok(keyRef1.every((b) => b === 0), 'ephemeral key buffer must be zeroed on OFF');

  // Re-ON -> verify fresh random key differs from previous activation
  await ctrl.toggleSeal(true, 'Re-enabled demo payload');
  assert.notDeepEqual(ctrl._sealCfg.dekAtRest, keyCopy1, 'each activation must generate fresh random 32-byte keys');

  // Rapid ON -> OFF race ends strictly OFF
  const [rOn, rOff] = await Promise.all([ctrl.toggleSeal(true, 'transient'), ctrl.toggleSeal(false)]);
  assert.equal(rOn.enabled, true);
  assert.equal(rOff.enabled, false);
  assert.equal(ctrl.sealEnabled, false, 'rapid ON->OFF must settle strictly OFF');
  assert.equal(ctrl.sealedDb, null);

  // 6i. Scale catalog to 10,000 docs & verify instant search
  const scaleRes = await ctrl.scaleCorpusTo(10000);
  assert.equal(scaleRes.docCount, 10000, 'scaleCorpusTo must reach 10,000 docs');
  const search10k = await ctrl.searchBm25('wasm', 6n);
  assert.equal(search10k.hits.length, 6, '10k corpus BM25 search must return 6 hits');

  // 6j. Panel 5: Matched-query full end-to-end Hybrid RRF micro-benchmark (Opus M5 / Sol #14)
  const bench = await ctrl.runMicroBenchmark(5, 'offline encrypted sync');
  assert.equal(bench.query, 'offline encrypted sync', 'micro-benchmark must run matched query');
  assert.ok(bench.bm25Ms >= 0 && bench.vecMs >= 0 && bench.rrfMs >= 0, 'micro-benchmark timings must be non-negative');

  // 7. Worker error, messageerror, and timeout OPFS fallback regressions (Opus H4/M6 / Sol #4)
  function makeMockWorkerEnv(behavior) {
    class MockWorker {
      constructor() {
        this._listeners = new Map();
        this.terminated = false;
      }
      addEventListener(type, fn) {
        if (!this._listeners.has(type)) this._listeners.set(type, []);
        this._listeners.get(type).push(fn);
      }
      _emit(type, ev) {
        for (const fn of this._listeners.get(type) || []) fn(ev);
      }
      postMessage(msg) {
        if (behavior === 'error') {
          setTimeout(() => this._emit('error', { type: 'error', message: 'worker script failed to load' }), 5);
        } else if (behavior === 'messageerror') {
          setTimeout(() => this._emit('messageerror', { type: 'messageerror', message: 'structured clone failed' }), 5);
        } else if (behavior === 'hang') {
          // Never reply -> forces opfsTimeoutMs deadline fallback
        } else if (behavior === 'fail-after-catalog') {
          if (msg.cmd === 'checkCapabilities') {
            setTimeout(() => this._emit('message', { data: { id: msg.id, ok: true, result: { ok: true } } }), 1);
          } else if (msg.cmd === 'setPersisted') {
            setTimeout(() => this._emit('message', { data: { id: msg.id, ok: true, result: { persisted: false } } }), 1);
          } else {
            setTimeout(
              () =>
                this._emit('message', {
                  data: { id: msg.id, ok: false, error: { code: 'quota-exceeded', message: 'simulated OPFS quota error' } },
                }),
              1,
            );
          }
        }
      }
      terminate() {
        this.terminated = true;
      }
    }
    return {
      isSecureContext: true,
      WebAssembly: globalThis.WebAssembly,
      Worker: MockWorker,
      FileSystemSyncAccessHandle: true,
      navigator: {
        storage: {
          getDirectory: async () => ({}),
          persist: async () => false,
        },
        locks: {
          request: async () => {},
        },
      },
    };
  }

  for (const [mode, expectedReason] of [
    ['error', 'handle-poisoned'],
    ['messageerror', 'handle-poisoned'],
    ['hang', 'timeout'],
    ['fail-after-catalog', 'quota-exceeded'],
  ]) {
    const fbCtrl = new PlaygroundController({
      manifest,
      fullWasmBytes,
      preferOpfsWorker: true,
      opfsTimeoutMs: 120,
      workerEnv: makeMockWorkerEnv(mode),
      workerUrl: 'mock://worker.mjs',
    });
    try {
      const fbBoot = await fbCtrl.boot({ initialDocs: 40, initialVecDocs: 16 });
      assert.equal(fbBoot.isOpfs, false, `Worker ${mode} must fall back to in-memory`);
      assert.equal(fbBoot.storageMode, 'In-Memory Fallback');
      assert.equal(fbBoot.fallbackReason, expectedReason, `Worker ${mode} must record fallbackReason=${expectedReason}`);
      assert.equal(fbBoot.docCount, 40, `fallback boot (${mode}) must still seed catalog cleanly`);
      const q = await fbCtrl.searchBm25('wasm', 4n);
      assert.ok(q.hits.length >= 1, `fallback boot (${mode}) must serve live BM25 search`);
    } finally {
      await fbCtrl.dispose();
    }
  }

  // 8. Non-destructive OPFS reopen + PK counter recovery + Reset Data (Sol #6 / #12)
  {
    const sharedStorage = createInMemoryOpfsProvider();
    const c1 = new PlaygroundController({
      manifest,
      fullWasmBytes,
      preferOpfsWorker: false,
      inMemoryProvider: sharedStorage,
    });
    await c1.boot({ initialDocs: 40, initialVecDocs: 16 });
    const added = await c1.addReplicaNote('A', 'Persisted Across Reload', 'Survives page refresh');
    assert.equal(added.pk, 100n);
    await c1.dispose();

    const c2 = new PlaygroundController({
      manifest,
      fullWasmBytes,
      preferOpfsWorker: false,
      inMemoryProvider: sharedStorage,
    });
    try {
      const b2 = await c2.boot({ initialDocs: 40, initialVecDocs: 16 });
      assert.equal(b2.docCount, 40, 'reopened catalog must preserve existing docs');
      const notesAfterReopen = await c2.listReplicaNotes('A');
      assert.ok(
        notesAfterReopen.some((n) => n.pk === 100n && n.title === 'Persisted Across Reload'),
        'reopened Replica A must preserve notes across reload',
      );
      assert.ok(c2.nextNotePkA > 100n && c2.nextNotePkA % 2n === 0n, 'reopened Replica A must recover even PK > max existing');
      assert.ok(c2.nextNotePkB > 100n && c2.nextNotePkB % 2n === 1n, 'reopened Replica B must recover odd PK > max existing');
      const nextA = await c2.addReplicaNote('A', 'After Reload Note', 'No PK collision');
      assert.notEqual(nextA.pk, 100n, 'post-reload PK must not collide with persisted PK');

      const resetRes = await c2.resetPlayground({ initialDocs: 40, initialVecDocs: 16 });
      assert.equal(resetRes.docCount, 40);
      const notesAfterReset = await c2.listReplicaNotes('A');
      assert.equal(notesAfterReset.length, 2, 'resetPlayground must restore fresh 2-note seed');
    } finally {
      await c2.dispose();
    }
  }

  // 9. Concurrent scaleCorpusTo coalescing, scale-vs-reset race, and uncached integrity failure
  {
    const c3 = new PlaygroundController({
      manifest,
      fullWasmBytes,
      preferOpfsWorker: false,
    });
    try {
      await c3.boot({ initialDocs: 40, initialVecDocs: 16 });
      const [sc1, sc2] = await Promise.all([c3.scaleCorpusTo(600), c3.scaleCorpusTo(600)]);
      assert.equal(sc1.docCount, 600, 'first concurrent scaleCorpusTo must reach 600');
      assert.equal(sc2.docCount, 600, 'second concurrent scaleCorpusTo must coalesce to 600 without PK clash');

      const [scRace, rstRace] = await Promise.all([
        c3.scaleCorpusTo(1600),
        c3.resetPlayground({ initialDocs: 40, initialVecDocs: 16 }),
      ]);
      assert.equal(rstRace.docCount, 40, 'resetPlayground racing scaleCorpusTo must restore 40 docs');
      assert.equal(c3.docCount, 40, 'cancelled scaleCorpusTo must never overwrite post-reset docCount');
      assert.equal(scRace.cancelled, true, 'scaleCorpusTo interrupted by reset must report cancelled=true');
      const postQ = await c3.searchBm25('wasm', 4n);
      assert.ok(postQ.hits.length >= 1, 'catalog must remain healthy after scale-vs-reset race');
    } finally {
      await c3.dispose();
    }

    const badManifest = structuredClone(manifest);
    badManifest.modules.profile_full.sha256 = '0'.repeat(64);
    const prevFetch = globalThis.fetch;
    globalThis.fetch = async () => ({
      ok: true,
      status: 200,
      arrayBuffer: async () => fullWasmBytes.buffer.slice(fullWasmBytes.byteOffset, fullWasmBytes.byteOffset + fullWasmBytes.byteLength),
    });
    try {
      const cBad = new PlaygroundController({
        manifest: badManifest,
        fullWasmUrl: 'mock://profile_full.wasm',
        preferOpfsWorker: false,
      });
      await assert.rejects(() => cBad._ensureFullWasmBytes(), (e) => e instanceof AlienDBError && e.code === 'integrity-error');
      assert.equal(cBad._fullWasmBytes, null, 'failed SHA-256 verification must never cache tampered Wasm bytes');
    } finally {
      globalThis.fetch = prevFetch;
    }
  }

  // Optional browser/simulator preflight reporting (never silently omitted)
  const hasChrome = ['/usr/bin/chromium', '/usr/bin/chromium-browser', '/usr/bin/google-chrome'].some((p) =>
    fs.existsSync(p),
  );
  if (!hasChrome) {
    console.log('[SKIP] Headless Chromium browser E2E: chromium/google-chrome not found');
  }

  const rtName = typeof Bun !== 'undefined' ? `Bun ${Bun.version}` : `Node ${process.version}`;
  console.log(
    `[PASS] AlienDB Mobile Playground E2E (${rtName}): ` +
      `full=${fullWasmBytes.byteLength}B, seal=${sealWasmBytes.byteLength}B (lazy), ` +
      `1k->10k docs, >140 paginated notes, races/UTF-8/fallback/reopen/strict-auth-failed verified, ` +
      `BM25=${bench.bm25Ms.toFixed(2)}ms, HNSW=${bench.vecMs.toFixed(2)}ms, RRF=${bench.rrfMs.toFixed(2)}ms`,
  );
} finally {
  await ctrl.dispose();
}
