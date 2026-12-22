#!/usr/bin/env node
/**
 * Automated Node.js live E2E & adversarial regression suite for the AlienDB Mobile Interactive Web Playground.
 * Static bundle, exact 12-file inventory, CSP, HTML/CSS, and offline-URL hygiene are enforced by publish_pages.aln;
 * this suite verifies all 3 zero-import Wasm32 modules (profile_full, profile_seal, playground_core) in V8,
 * SHA-256 integrity, playground_core.wasm pure exports, and all 5 live interactive panels + concurrency regressions.
 *
 * Usage: node examples/db_mobile/playground/e2e_test.mjs [BUNDLE_DIR]
 */

import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const bundleDir = path.resolve(process.argv[2] || 'build/db-mobile-pages');
assert.ok(fs.existsSync(bundleDir) && fs.lstatSync(bundleDir).isDirectory(), `missing bundle directory: ${bundleDir}`);

const sha256Hex = (buf) => crypto.createHash('sha256').update(buf).digest('hex');
const manifest = JSON.parse(fs.readFileSync(path.join(bundleDir, 'playground_manifest.json'), 'utf8'));
assert.equal(manifest.schema, 'alien.db_mobile.playground.v1', 'unexpected manifest schema');
assert.equal(Object.keys(manifest.modules).length, 3, 'manifest.modules must have exact 3 entries');
assert.equal(Object.keys(manifest.assets).length, 8, 'manifest.assets must have exact 8 entries');

// 1. Verify all 3 Wasm32 modules compile cleanly in V8 with 0 host imports and exact SHA-256
const fullWasmBytes = new Uint8Array(fs.readFileSync(path.join(bundleDir, 'profile_full.wasm')));
const sealWasmBytes = new Uint8Array(fs.readFileSync(path.join(bundleDir, 'profile_seal.wasm')));
const coreWasmBytes = new Uint8Array(fs.readFileSync(path.join(bundleDir, 'playground_core.wasm')));

for (const [key, fname, bytes] of [
  ['profile_full', 'profile_full.wasm', fullWasmBytes],
  ['profile_seal', 'profile_seal.wasm', sealWasmBytes],
  ['playground_core', 'playground_core.wasm', coreWasmBytes],
]) {
  const entry = manifest.modules[key];
  assert.ok(entry && entry.file === fname, `manifest missing/mismatched module ${key}`);
  assert.equal(bytes.byteLength, entry.bytes, `${key} byte length mismatch`);
  assert.equal(sha256Hex(bytes), entry.sha256, `${key} sha256 mismatch`);
  const mod = new WebAssembly.Module(bytes);
  assert.equal(WebAssembly.Module.imports(mod).length, 0, `${key} must have 0 host imports`);
}

// 2. Import bundled playground_app.mjs & SDK and verify playground_core.wasm runtime + pure exports
const appMod = await import(pathToFileURL(path.join(bundleDir, 'playground_app.mjs')).href);
const sdkMod = await import(pathToFileURL(path.join(bundleDir, 'index.mjs')).href);
const {
  CATALOG_SCHEMA,
  NOTES_SYNC_SCHEMA,
  SEALED_SCHEMA,
  VEC_DIM,
  PlaygroundController,
  createInMemoryOpfsProvider,
  createSearchCoordinator,
  embedText32,
  ensurePlaygroundCoreLoaded,
  formatBytes,
  formatHexPreview,
  formatLatency,
  generateCatalogDocs,
  hasPlaygroundCore,
  initPlaygroundCore,
  makeSampleAdmcFrame,
  renderScorecardBars,
  utf8ByteLength,
  validateManifest,
  verifyWasmIntegrity,
} = appMod;
const { AlienDBError } = sdkMod;

// H: Zero pre-verify instantiation on fresh load + TOCTOU-immune owned snapshot
initPlaygroundCore(null);
assert.equal(hasPlaygroundCore(), false, 'core must start unloaded');
await assert.rejects(
  () => ensurePlaygroundCoreLoaded({ expectedMeta: { ...manifest.modules.playground_core, sha256: '0'.repeat(64) }, verifyIntegrity: true }),
  (err) => err instanceof AlienDBError && err.code === 'integrity-error',
  'fresh load with mismatched expectedMeta must reject before instantiation',
);
assert.equal(hasPlaygroundCore(), false, 'mismatched fresh load must leave hasPlaygroundCore() === false');
await assert.rejects(
  () => ensurePlaygroundCoreLoaded({ bytes: coreWasmBytes, expectedMeta: { ...manifest.modules.playground_core, sha256: '0'.repeat(64) }, verifyIntegrity: true }),
  (err) => err instanceof AlienDBError && err.code === 'integrity-error',
);
assert.equal(hasPlaygroundCore(), false, 'mismatched bytes load must leave hasPlaygroundCore() === false');
{
  const mut = coreWasmBytes.slice();
  const verP = verifyWasmIntegrity(mut, manifest.modules.playground_core, 'playground_core.wasm');
  mut[0] ^= 0xff;
  const ver = await verP;
  assert.equal(ver.owned[0], coreWasmBytes[0], 'verifyWasmIntegrity must snapshot caller bytes before hashing');
}

await ensurePlaygroundCoreLoaded({ bytes: coreWasmBytes, expectedMeta: manifest.modules.playground_core });
assert.equal(hasPlaygroundCore(), true, 'playground_core.wasm must be instantiated and active');

// H2: Fail-closed integrity checks (including already-loaded core & missing metadata)
await assert.rejects(
  () => verifyWasmIntegrity(coreWasmBytes, null, 'playground_core.wasm'),
  (err) => err instanceof AlienDBError && err.code === 'integrity-error',
  'missing expectedMeta must fail closed with integrity-error',
);
await assert.rejects(
  () => ensurePlaygroundCoreLoaded({ expectedMeta: { ...manifest.modules.playground_core, sha256: '0'.repeat(64) }, verifyIntegrity: true }),
  (err) => err instanceof AlienDBError && err.code === 'integrity-error',
  'already-loaded playground_core.wasm must still fail closed on mismatched expectedMeta',
);

assert.ok(validateManifest(manifest) !== null, 'valid manifest must pass Wasm validateManifest');
assert.equal(validateManifest({ schema: 'wrong' }), null, 'invalid schema must fail Wasm validateManifest');
const missingCoreManifest = structuredClone(manifest);
delete missingCoreManifest.modules.playground_core;
assert.equal(validateManifest(missingCoreManifest), null, 'manifest missing playground_core must fail validateManifest');

for (const [label, bytes, meta] of [
  ['profile_full.wasm', fullWasmBytes, manifest.modules.profile_full],
  ['profile_seal.wasm', sealWasmBytes, manifest.modules.profile_seal],
  ['playground_core.wasm', coreWasmBytes, manifest.modules.playground_core],
]) {
  await verifyWasmIntegrity(bytes, meta, label);
  await assert.rejects(
    () => verifyWasmIntegrity(bytes.subarray(0, 100), meta, label),
    (err) => err instanceof AlienDBError && err.code === 'integrity-error',
    `${label}: truncated Wasm must fail integrity byte-length check`,
  );
  await assert.rejects(
    () => verifyWasmIntegrity(bytes, { ...meta, sha256: '0'.repeat(64) }, label),
    (err) => err instanceof AlienDBError && err.code === 'integrity-error',
    `${label}: mismatched SHA-256 must fail integrity check`,
  );
}

// Verify pure Wasm32 exports + H1/H3/M2/M3/M4 regressions directly
assert.equal(VEC_DIM, 32);
assert.equal(CATALOG_SCHEMA[0].name, 'catalog');
assert.equal(NOTES_SYNC_SCHEMA[0].name, 'notes');
assert.equal(SEALED_SCHEMA[0].name, 'secrets');
assert.equal(utf8ByteLength('\u6f22'.repeat(100)), 300);
assert.equal(utf8ByteLength('a'.repeat(140000)), 140000, 'utf8ByteLength must handle >128 KiB strings');
const sampleDocs = generateCatalogDocs(30);
assert.equal(sampleDocs.length, 30);
assert.equal(sampleDocs[0].title, 'AlienDB Mobile OPFS Storage Engine');
assert.equal(sampleDocs[24].pk, 25n);
const sampleEmb = embedText32('offline encrypted sync');
assert.equal(sampleEmb.length, 32);
assert.ok(Math.abs(sampleEmb.reduce((a, x) => a + x * x, 0) - 1.0) < 1e-4, 'embedText32 must be unit L2-normalized');
const bigEmb = embedText32('offline encrypted sync '.repeat(7000));
assert.equal(bigEmb.length, 32);
assert.ok(Math.abs(bigEmb.reduce((a, x) => a + x * x, 0) - 1.0) < 1e-4, 'embedText32 >128 KiB streaming must normalize cleanly');
// M3: Exact streaming unbroken-token parity (>128 KiB single token + keyword straddling 131,072-byte boundary)
{
  const unbroken = embedText32('a'.repeat(140000));
  const ref = new Float64Array(32);
  const fnv3 = (c0, c1, c2) => {
    let h = 2166136261 >>> 0;
    for (const c of [c0, c1, c2]) h = Math.imul(h ^ c, 16777619) >>> 0;
    return h;
  };
  for (const [c0, c1, c2, cnt] of [[32, 97, 97, 1], [97, 97, 97, 139998], [97, 97, 32, 1]]) {
    const h = fnv3(c0, c1, c2);
    ref[16 + (h & 15)] += ((h & 16) === 0 ? -0.45 : 0.45) * cnt;
  }
  const inv = 1.0 / Math.sqrt(ref.reduce((s, x) => s + x * x, 0));
  const expected = Array.from(ref, (x) => Math.round(x * inv * 1e6) / 1e6);
  assert.deepEqual(unbroken, expected, '140 KiB unbroken token must match exact streaming trigram state');
  assert.deepEqual(
    embedText32(' '.repeat(131070) + 'encrypt'),
    embedText32('encrypt'),
    'concept keyword straddling 131,072-byte chunk boundary must match single-chunk embedding',
  );
}
const highGroupId = (1n << 63n) + 7n;
const sampleFrame = makeSampleAdmcFrame(highGroupId, 1);
assert.equal(sampleFrame.byteLength, 68);
assert.equal(new TextDecoder().decode(sampleFrame.subarray(0, 4)), 'ADMC');
assert.equal(new DataView(sampleFrame.buffer, sampleFrame.byteOffset, 68).getBigUint64(8, true), highGroupId, 'full u64 groupId preserved');
assert.equal(formatBytes(1536), '1.5 KiB');
assert.equal(formatBytes(1e15), '953674316.41 MiB');
assert.equal(formatLatency(0.456), '456 us');
assert.equal(formatLatency(2.675), '2.67 ms');
assert.equal(formatLatency(1e12), '1000000000000.0 ms');
assert.equal(formatLatency(NaN), '--');
assert.ok(formatHexPreview(sampleFrame, 16).includes('41 44 4d 43'));
assert.ok(formatHexPreview(new Uint8Array(100000), 32).includes('(+99968 more authenticated bytes)'), '>64 KiB hex preview must slice leading bytes only');

// Direct Wasm C-ABI H1 (BFPRT worst-case O(N) median + killer seq + NaN/bounds), H3 (PK overflow), M4 (UTF-8 + zero heap secret copy)
{
  const coreInst = new WebAssembly.Instance(new WebAssembly.Module(coreWasmBytes), {}).exports;
  assert.equal(coreInst.alien_lib_init(), 0);
  const p = Number(coreInst.alien_wasm_alloc(33792)) >>> 0;
  const outP = Number(coreInst.alien_wasm_alloc(1024)) >>> 0;
  try {
    assert.ok(Number.isNaN(coreInst.pg_median_f64(p, 0)), 'count=0 must return NaN');
    assert.ok(Number.isNaN(coreInst.pg_median_f64(p, 4097)), 'count>4096 must return NaN');
    new Float64Array(coreInst.memory.buffer, p, 4).set([9.0, 1.0, 5.0, 3.0]);
    assert.equal(coreInst.pg_median_f64(p, 4), 5.0, 'even count upper-median');
    new Float64Array(coreInst.memory.buffer, p, 5).set([7.0, 7.0, 7.0, 7.0, 7.0]);
    assert.equal(coreInst.pg_median_f64(p, 5), 7.0, 'all-equal BFPRT');
    new Float64Array(coreInst.memory.buffer, p, 3).set([1.0, NaN, 2.0]);
    assert.ok(Number.isNaN(coreInst.pg_median_f64(p, 3)), 'any NaN element must yield NaN');
    // M1: Anti-median-of-3 killer sequence of length 4,096
    const killer = new Float64Array(4096);
    for (let i = 0; i < 2048; i++) { killer[i] = i * 2; killer[2048 + i] = i * 2 + 1; }
    for (let i = 1; i < 2048; i += 2) { const tmp = killer[i]; killer[i] = killer[2048 + i]; killer[2048 + i] = tmp; }
    new Float64Array(coreInst.memory.buffer, p, 4096).set(killer);
    assert.equal(coreInst.pg_median_f64(p, 4096), 2048.0, 'BFPRT must solve 4,096-elem anti-median-of-3 killer sequence exactly');
    assert.equal(coreInst.pg_recover_pk_lane_a((1n << 60n) - 3n), (1n << 60n) - 2n, 'max safe odd PK recovers to 2^60-2');
    assert.equal(coreInst.pg_recover_pk_lane_a((1n << 60n) - 2n), -1n, 'overflowing i61 PK lane must fail closed (-1)');
    assert.equal(coreInst.pg_recover_pk_lane_a(1n << 62n), -1n, 'non-fixnum PK must fail closed (-1)');
    for (const bad of [[0xff], [0xc0, 0x80], [0xed, 0xa0, 0x80]]) {
      new Uint8Array(coreInst.memory.buffer, p, bad.length).set(bad);
      assert.equal(coreInst.pg_utf8_byte_len(p, bad.length), -1, 'invalid UTF-8 bytes must return -1');
    }
    // M4: Zero plaintext heap copy in pg_validate_text_input (scan entire linear memory after scratch wipe)
    const canary = new TextEncoder().encode('CANARY_SECRET_ZERO_HEAP_COPY_9F3A7C1D_XY');
    new Uint8Array(coreInst.memory.buffer, p, canary.byteLength).set(canary);
    assert.equal(coreInst.pg_validate_text_input(3, p, canary.byteLength, canary.byteLength, outP, 512), canary.byteLength);
    new Uint8Array(coreInst.memory.buffer, p, canary.byteLength).fill(0);
    new Uint8Array(coreInst.memory.buffer, outP, canary.byteLength).fill(0);
    const mem = new Uint8Array(coreInst.memory.buffer);
    let hits = 0;
    for (let i = 0; i <= mem.byteLength - canary.byteLength; i++) {
      if (mem[i] === canary[0]) {
        let ok = true;
        for (let j = 1; j < canary.byteLength; j++) if (mem[i + j] !== canary[j]) { ok = false; break; }
        if (ok) hits++;
      }
    }
    assert.equal(hits, 0, 'zero sealed plaintext bytes may remain anywhere in Wasm linear memory after scratch wipe');
  } finally {
    coreInst.alien_wasm_free(outP, 1024);
    coreInst.alien_wasm_free(p, 33792);
  }
}

// M3: Geometric-growth in-memory OPFS provider append + truncate parity
{
  const mem = createInMemoryOpfsProvider();
  const rootDir = await mem.storage.getDirectory();
  const fh = await rootDir.getFileHandle('geom.bin', { create: true });
  const sh = await fh.createSyncAccessHandle();
  try {
    const chunk = new Uint8Array(64).fill(0x5a);
    for (let i = 0; i < 200; i++) sh.write(chunk, { at: i * 64 });
    assert.equal(sh.getSize(), 12800);
    sh.truncate(100);
    assert.equal(sh.getSize(), 100);
    sh.truncate(200);
    const out = new Uint8Array(200);
    assert.equal(sh.read(out, { at: 0 }), 200);
    assert.equal(out[99], 0x5a);
    assert.equal(out[100], 0);
  } finally { sh.close(); }
}

// Verify renderScorecardBars never fabricates constants when manifest is missing
{
  const fakeDoc = {
    createElement(tag) {
      return { tag, className: '', textContent: '', children: [], append(...kids) { this.children.push(...kids); } };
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

// 3. Core 5-panel E2E + concurrency, pagination, UTF-8, tamper, and race regressions
let sealLoaderCalls = 0;
let sealLoadDelayMs = 0;
const ctrl = new PlaygroundController({
  manifest,
  coreWasmBytes,
  fullWasmBytes,
  loadSealWasm: async () => {
    sealLoaderCalls++;
    if (sealLoadDelayMs > 0) await new Promise((r) => setTimeout(r, sealLoadDelayMs));
    return sealWasmBytes;
  },
  preferOpfsWorker: false,
});

try {
  // 3a. Boot + 1,000 docs + 256 HNSW vectors (seal stays 0 B)
  const boot = await ctrl.boot({ initialDocs: 1000, initialVecDocs: 256 });
  assert.equal(boot.docCount, 1000, 'initial corpus must have 1,000 docs');
  assert.equal(boot.vecCount, 256, 'initial HNSW sidecar must index 256 vectors');
  assert.equal(sealLoaderCalls, 0, 'profile_seal.wasm must NOT load during boot');
  assert.equal(ctrl.sealLoadedBytes, 0, 'sealLoadedBytes must be 0 before toggling seal');

  // 3b. Panel 1: Instant BM25 prefix search on all 5 sample chips
  for (const chip of ['al', 'wasm', 'sync', 'encrypt', 'vector']) {
    const res = await ctrl.searchBm25(chip, 6n);
    assert.ok(res.hits.length >= 1, `BM25 prefix search for "${chip}" must return hits`);
    assert.ok(res.latencyMs >= 0, `BM25 search latency for "${chip}" must be non-negative`);
  }

  // 3c. Out-of-order keystroke & hybrid mode search race regression
  {
    const delaysP1 = new Map([['al', 60], ['alzzzq', 20], ['', 5]]);
    const delayedCtrl = {
      async searchBm25(q, k, isStale) {
        const d = delaysP1.get(q) ?? 0;
        if (d > 0) await new Promise((r) => setTimeout(r, d));
        if (isStale && isStale()) return null;
        return await ctrl.searchBm25(q, k, isStale);
      },
      async searchVectorOrHybrid(q, mode, k, isStale) {
        await new Promise((r) => setTimeout(r, mode === 'hybrid' ? 60 : 10));
        if (isStale && isStale()) return null;
        return await ctrl.searchVectorOrHybrid(q, mode, k, isStale);
      },
    };
    const coord = createSearchCoordinator(delayedCtrl);
    const [r1, r2, r3] = await Promise.all([coord.runBm25('al', 6n), coord.runBm25('alzzzq', 6n), coord.runBm25('', 6n)]);
    assert.equal(r1.stale, true);
    assert.equal(r2.stale, true);
    assert.equal(r3.stale, false);
    assert.equal(r3.result.query, '');

    const [h1, h2] = await Promise.all([
      coord.runHybrid('offline encrypted sync', 'hybrid', 5n),
      coord.runHybrid('offline encrypted sync', 'vector', 5n),
    ]);
    assert.equal(h1.stale, true);
    assert.equal(h2.stale, false);
    assert.equal(h2.mode, 'vector');
    assert.equal(h2.result.hits.length, 5);
  }

  // 3d. Panel 2: Live BM25, Vector ANN, and Hybrid RRF search
  const bm25Only = await ctrl.searchVectorOrHybrid('offline encrypted sync', 'bm25', 5n);
  const vecOnly = await ctrl.searchVectorOrHybrid('offline encrypted sync', 'vector', 5n);
  const hybridRrf = await ctrl.searchVectorOrHybrid('offline encrypted sync', 'hybrid', 5n);
  assert.ok(bm25Only.hits.length >= 1, 'BM25 mode must return hits');
  assert.equal(vecOnly.hits.length, 5, 'Vector ANN (HNSW) mode must return top-5 hits');
  assert.equal(hybridRrf.hits.length, 5, 'Hybrid RRF mode must return top-5 hits');

  // 3e. Panel 3: CJK UTF-8, Unicode whitespace, and >128 KiB byte-limit rejections without PK burn
  const pkABeforeReject = ctrl.nextNotePkA;
  const pkBBeforeReject = ctrl.nextNotePkB;
  await assert.rejects(
    () => ctrl.addReplicaNote('A', '\u6f22'.repeat(100), 'valid body'),
    (err) => err instanceof AlienDBError && err.code === 'invalid-input' && err.message.includes('UTF-8 bytes'),
  );
  await assert.rejects(
    () => ctrl.addReplicaNote('A', '\u00A0\uFEFF\u3000', 'valid body'),
    (err) => err instanceof AlienDBError && err.code === 'invalid-input' && err.message.includes('empty'),
  );
  await assert.rejects(
    () => ctrl.addReplicaNote('A', 'a'.repeat(140000), 'valid body'),
    (err) => err instanceof AlienDBError && err.code === 'invalid-input' && err.message.includes('140000 B'),
  );
  assert.equal(ctrl.nextNotePkA, pkABeforeReject, 'rejected writes on A must NOT burn PK');
  await assert.rejects(
    () => ctrl.addReplicaNote('B', 'valid title', '\u6f22'.repeat(180)),
    (err) => err instanceof AlienDBError && err.code === 'invalid-input' && err.message.includes('UTF-8 bytes'),
  );
  assert.equal(ctrl.nextNotePkB, pkBBeforeReject, 'rejected write on B must NOT burn PK');

  // 3f. Panel 3: Concurrent syncReplicas() single-flight coalescing
  await ctrl.addReplicaNote('A', 'Mobile Offline Draft', 'Written on Replica A while offline');
  await ctrl.addReplicaNote('B', 'Desktop Review Note', 'Written on Replica B while offline');
  await ctrl.editReplicaNote('A', 1n, 'Updated checklist body on Replica A');

  const [syncRes1, syncRes2] = await Promise.all([ctrl.syncReplicas(), ctrl.syncReplicas()]);
  assert.equal(syncRes1.converged, true);
  assert.equal(syncRes2.converged, true);
  assert.equal(syncRes1.notesA.length, 5);
  assert.deepEqual(syncRes1.notesA, syncRes1.notesB);

  // 3g. Panel 3: >64 notes cursor pagination + disjoint parity-lane PK non-collision + pause/resume
  const insertedPksA = [];
  const insertedPksB = [];
  for (let i = 0; i < 70; i++) {
    insertedPksA.push((await ctrl.addReplicaNote('A', `Bulk A #${i}`, `Payload A ${i}`)).pk);
    insertedPksB.push((await ctrl.addReplicaNote('B', `Bulk B #${i}`, `Payload B ${i}`)).pk);
  }
  assert.ok(insertedPksA.every((pk) => pk % 2n === 0n), 'Replica A PKs must be even');
  assert.ok(insertedPksB.every((pk) => pk % 2n === 1n), 'Replica B PKs must be odd');
  assert.equal(new Set([...insertedPksA, ...insertedPksB]).size, 140, 'zero PK collisions across 140 notes');

  let bulkSync = await ctrl.syncReplicas({ maxRounds: 1, roundBudget: 1n });
  assert.equal(bulkSync.paused, true);
  assert.equal(bulkSync.status, 'paused');
  const pausedPassId = bulkSync.passId;
  bulkSync = await ctrl.syncReplicas({ maxRounds: 128, roundBudget: 16n });
  assert.equal(bulkSync.passId, pausedPassId);
  assert.equal(bulkSync.converged, true);
  assert.equal(bulkSync.notesA.length, 145);
  assert.deepEqual(bulkSync.notesA, bulkSync.notesB);

  // 3h. Panel 4: Rapid ON/OFF/ON seal toggle race + ephemeral random keys + strict auth-failed
  sealLoadDelayMs = 40;
  const [tOn1, tOff1, tOn2] = await Promise.all([
    ctrl.toggleSeal(true, 'Race payload 1'),
    ctrl.toggleSeal(false),
    ctrl.toggleSeal(true, 'Race payload final'),
  ]);
  sealLoadDelayMs = 0;
  assert.equal(tOn1.enabled, true);
  assert.equal(tOff1.enabled, false);
  assert.equal(tOn2.enabled, true);
  assert.equal(sealLoaderCalls, 1, 'concurrent seal toggles must share ONE profile_seal.wasm loader promise');
  assert.equal(ctrl.sealEnabled, true);
  assert.equal(tOn2.readback, 'Race payload final');
  assert.equal(new TextDecoder().decode(tOn2.sealedEnv.subarray(0, 4)), 'ADME');

  const keyRef1 = ctrl._sealCfg.dekAtRest;
  const keyCopy1 = keyRef1.slice();
  assert.ok(keyCopy1.some((b) => b !== 0));

  const tamperOk = await ctrl.testSealTamper();
  assert.equal(tamperOk.rejected, true);
  assert.equal(tamperOk.code, 'auth-failed');

  const origSyncOpen = ctrl.sealedDb.syncOpen.bind(ctrl.sealedDb);
  ctrl.sealedDb.syncOpen = async () => { throw new AlienDBError('handle-poisoned', 'simulated transport failure'); };
  await assert.rejects(
    () => ctrl.testSealTamper(),
    (err) => err instanceof AlienDBError && err.code === 'handle-poisoned',
  );
  ctrl.sealedDb.syncOpen = origSyncOpen;

  await ctrl.toggleSeal(false);
  assert.equal(ctrl.sealEnabled, false);
  assert.equal(ctrl.sealedDb, null);
  assert.equal(ctrl._sealCfg, null);
  assert.ok(keyRef1.every((b) => b === 0), 'ephemeral key buffer must be zeroed on OFF');

  await ctrl.toggleSeal(true, '\uFEFFRe-enabled demo payload');
  assert.notDeepEqual(ctrl._sealCfg.dekAtRest, keyCopy1, 'each activation must generate fresh random 32-byte keys');
  const bomCheck = await ctrl.writeSealedRecord('\uFEFFLeading BOM preserved');
  assert.equal(bomCheck.readback, '\uFEFFLeading BOM preserved', 'leading U+FEFF must not be stripped by TextDecoder');

  const [rOn, rOff] = await Promise.all([ctrl.toggleSeal(true, 'transient'), ctrl.toggleSeal(false)]);
  assert.equal(rOn.enabled, true);
  assert.equal(rOff.enabled, false);
  assert.equal(ctrl.sealEnabled, false);
  assert.equal(ctrl.sealedDb, null);

  // 3i. Scale catalog to 10,000 docs & verify instant search
  const scaleRes = await ctrl.scaleCorpusTo(10000);
  assert.equal(scaleRes.docCount, 10000);
  const search10k = await ctrl.searchBm25('wasm', 6n);
  assert.equal(search10k.hits.length, 6);

  // 3j. Panel 5: Matched-query full end-to-end Hybrid RRF micro-benchmark + H1 bounds guard
  await assert.rejects(() => ctrl.runMicroBenchmark(0), (e) => e instanceof AlienDBError && e.code === 'bad-argument');
  await assert.rejects(() => ctrl.runMicroBenchmark(5000), (e) => e instanceof AlienDBError && e.code === 'bad-argument');
  const bench = await ctrl.runMicroBenchmark(5, 'offline encrypted sync');
  assert.equal(bench.query, 'offline encrypted sync');
  assert.ok(bench.bm25Ms >= 0 && bench.vecMs >= 0 && bench.rrfMs >= 0);

  // 4. Worker error, messageerror, hang, and quota fallback regressions
  function makeMockWorkerEnv(behavior) {
    class MockWorker {
      constructor() { this._listeners = new Map(); this.terminated = false; }
      addEventListener(type, fn) { if (!this._listeners.has(type)) this._listeners.set(type, []); this._listeners.get(type).push(fn); }
      _emit(type, ev) { for (const fn of this._listeners.get(type) || []) fn(ev); }
      postMessage(msg) {
        if (behavior === 'error') setTimeout(() => this._emit('error', { type: 'error', message: 'worker load failed' }), 5);
        else if (behavior === 'messageerror') setTimeout(() => this._emit('messageerror', { type: 'messageerror', message: 'clone failed' }), 5);
        else if (behavior === 'fail-after-catalog') {
          if (msg.cmd === 'checkCapabilities') setTimeout(() => this._emit('message', { data: { id: msg.id, ok: true, result: { ok: true } } }), 1);
          else if (msg.cmd === 'setPersisted') setTimeout(() => this._emit('message', { data: { id: msg.id, ok: true, result: { persisted: false } } }), 1);
          else setTimeout(() => this._emit('message', { data: { id: msg.id, ok: false, error: { code: 'quota-exceeded', message: 'simulated OPFS quota error' } } }), 1);
        }
      }
      terminate() { this.terminated = true; }
    }
    return {
      isSecureContext: true, WebAssembly: globalThis.WebAssembly, Worker: MockWorker, FileSystemSyncAccessHandle: true,
      navigator: { storage: { getDirectory: async () => ({}), persist: async () => false }, locks: { request: async () => {} } },
    };
  }

  for (const [mode, expectedReason] of [
    ['error', 'handle-poisoned'],
    ['messageerror', 'handle-poisoned'],
    ['hang', 'timeout'],
    ['fail-after-catalog', 'quota-exceeded'],
  ]) {
    const fbCtrl = new PlaygroundController({
      manifest, coreWasmBytes, fullWasmBytes, preferOpfsWorker: true, opfsTimeoutMs: 120,
      workerEnv: makeMockWorkerEnv(mode), workerUrl: 'mock://worker.mjs',
    });
    try {
      const fbBoot = await fbCtrl.boot({ initialDocs: 40, initialVecDocs: 16 });
      assert.equal(fbBoot.isOpfs, false);
      assert.equal(fbBoot.storageMode, 'In-Memory Fallback');
      assert.equal(fbBoot.fallbackReason, expectedReason);
      assert.equal(fbBoot.docCount, 40);
      assert.ok((await fbCtrl.searchBm25('wasm', 4n)).hits.length >= 1);
    } finally {
      await fbCtrl.dispose();
    }
  }

  // 5. Non-destructive OPFS reopen + PK counter recovery + Reset Data
  {
    const sharedStorage = createInMemoryOpfsProvider();
    const c1 = new PlaygroundController({ manifest, coreWasmBytes, fullWasmBytes, preferOpfsWorker: false, inMemoryProvider: sharedStorage });
    await c1.boot({ initialDocs: 40, initialVecDocs: 16 });
    assert.equal((await c1.addReplicaNote('A', 'Persisted Across Reload', 'Survives page refresh')).pk, 100n);
    await c1.dispose();

    const c2 = new PlaygroundController({ manifest, coreWasmBytes, fullWasmBytes, preferOpfsWorker: false, inMemoryProvider: sharedStorage });
    try {
      assert.equal((await c2.boot({ initialDocs: 40, initialVecDocs: 16 })).docCount, 40);
      const notesAfterReopen = await c2.listReplicaNotes('A');
      assert.ok(notesAfterReopen.some((n) => n.pk === 100n && n.title === 'Persisted Across Reload'));
      assert.ok(c2.nextNotePkA > 100n && c2.nextNotePkA % 2n === 0n);
      assert.ok(c2.nextNotePkB > 100n && c2.nextNotePkB % 2n === 1n);
      assert.notEqual((await c2.addReplicaNote('A', 'After Reload Note', 'No PK collision')).pk, 100n);
      assert.equal((await c2.resetPlayground({ initialDocs: 40, initialVecDocs: 16 })).docCount, 40);
      assert.equal((await c2.listReplicaNotes('A')).length, 2);
    } finally {
      await c2.dispose();
    }
  }

  // 6. Concurrent scaleCorpusTo coalescing, scale-vs-reset race, and uncached integrity failure
  {
    const c3 = new PlaygroundController({ manifest, coreWasmBytes, fullWasmBytes, preferOpfsWorker: false });
    try {
      await c3.boot({ initialDocs: 40, initialVecDocs: 16 });
      const [sc1, sc2] = await Promise.all([c3.scaleCorpusTo(600), c3.scaleCorpusTo(600)]);
      assert.equal(sc1.docCount, 600);
      assert.equal(sc2.docCount, 600);

      const [scRace, rstRace] = await Promise.all([c3.scaleCorpusTo(1600), c3.resetPlayground({ initialDocs: 40, initialVecDocs: 16 })]);
      assert.equal(rstRace.docCount, 40);
      assert.equal(c3.docCount, 40);
      assert.equal(scRace.cancelled, true);
      assert.ok((await c3.searchBm25('wasm', 4n)).hits.length >= 1);
    } finally {
      await c3.dispose();
    }

    const badManifest = structuredClone(manifest);
    badManifest.modules.profile_full.sha256 = '0'.repeat(64);
    badManifest.modules.playground_core.sha256 = '0'.repeat(64);
    const prevFetch = globalThis.fetch;
    globalThis.fetch = async (url) => {
      const src = String(url).includes('playground_core') ? coreWasmBytes : fullWasmBytes;
      return { ok: true, status: 200, arrayBuffer: async () => src.buffer.slice(src.byteOffset, src.byteOffset + src.byteLength) };
    };
    try {
      const cBad = new PlaygroundController({
        manifest: badManifest, coreWasmUrl: 'mock://playground_core.wasm', fullWasmUrl: 'mock://profile_full.wasm', preferOpfsWorker: false,
      });
      await assert.rejects(() => cBad._ensureCoreWasm(), (e) => e instanceof AlienDBError && e.code === 'integrity-error');
      await assert.rejects(() => cBad._ensureFullWasmBytes(), (e) => e instanceof AlienDBError && e.code === 'integrity-error');
      assert.equal(cBad._fullWasmBytes, null, 'failed SHA-256 verification must never cache tampered Wasm bytes');
    } finally {
      globalThis.fetch = prevFetch;
    }
  }

  const hasChrome = ['/usr/bin/chromium', '/usr/bin/chromium-browser', '/usr/bin/google-chrome'].some((p) => fs.existsSync(p));
  if (!hasChrome) console.log('[SKIP] Headless Chromium browser E2E: chromium/google-chrome not found');

  const rtName = typeof Bun !== 'undefined' ? `Bun ${Bun.version}` : `Node ${process.version}`;
  console.log(
    `[PASS] AlienDB Mobile Playground E2E (${rtName}): ` +
      `full=${fullWasmBytes.byteLength}B, core=${coreWasmBytes.byteLength}B, seal=${sealWasmBytes.byteLength}B (lazy), ` +
      `1k->10k docs, >140 paginated notes, races/UTF-8/fallback/reopen/strict-auth-failed verified, ` +
      `BM25=${bench.bm25Ms.toFixed(2)}ms, HNSW=${bench.vecMs.toFixed(2)}ms, RRF=${bench.rrfMs.toFixed(2)}ms`,
  );
} finally {
  await ctrl.dispose();
}
