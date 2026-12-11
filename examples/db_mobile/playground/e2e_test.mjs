#!/usr/bin/env node
/**
 * Automated Node.js E2E test for the AlienDB Mobile Interactive Web Playground (/db-mobile/).
 * Verifies the built static bundle (HTML/CSS/JS hygiene, zero external URLs, strict CSP,
 * zero-import Wasm32 modules, exact SHA-256 manifest) and exercises all 5 live playground
 * panels against real profile_full.wasm + lazy-loaded profile_seal.wasm.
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

const manifestPath = path.join(bundleDir, 'playground_manifest.json');
assert.ok(fs.existsSync(manifestPath), `missing ${manifestPath}; run publish_pages.aln first`);
const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
assert.equal(manifest.schema, 'alien.db_mobile.playground.v1', 'unexpected manifest schema');

function sha256Hex(buf) {
  return crypto.createHash('sha256').update(buf).digest('hex');
}

// 1. Verify built bundle hygiene: SHA-256 digests, Wasm32 magic, 0 host imports, zero external URLs, CSP
const fullWasmPath = path.join(bundleDir, 'profile_full.wasm');
const sealWasmPath = path.join(bundleDir, 'profile_seal.wasm');
const fullWasmBytes = new Uint8Array(fs.readFileSync(fullWasmPath));
const sealWasmBytes = new Uint8Array(fs.readFileSync(sealWasmPath));

for (const [key, bytes] of [
  ['profile_full', fullWasmBytes],
  ['profile_seal', sealWasmBytes],
]) {
  const entry = manifest.modules[key];
  assert.ok(entry, `manifest missing module ${key}`);
  assert.equal(bytes.byteLength, entry.bytes, `${key} byte length mismatch`);
  assert.equal(sha256Hex(bytes), entry.sha256, `${key} sha256 mismatch`);
  assert.deepEqual(
    Array.from(bytes.subarray(0, 8)),
    [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00],
    `${key} invalid wasm32 magic header`,
  );
  const mod = new WebAssembly.Module(bytes);
  assert.equal(WebAssembly.Module.imports(mod).length, 0, `${key} must have 0 host imports`);
}

const forbiddenPatterns = [
  'http://',
  'https://',
  'wss://',
  'ws://',
  'cdn.',
  'googleapis',
  'unpkg.com',
  'jsdelivr',
];

const requiredAssets = [
  'index.html',
  'playground.css',
  'playground_app.mjs',
  'index.mjs',
  'worker.mjs',
  'wasm_bridge.mjs',
  'opfs_adapter.mjs',
  'admp_codec.mjs',
];

for (const fname of requiredAssets) {
  const fp = path.join(bundleDir, fname);
  assert.ok(fs.existsSync(fp), `missing bundled asset ${fname}`);
  const raw = fs.readFileSync(fp);
  const entry = manifest.assets[fname];
  assert.ok(entry, `manifest missing asset ${fname}`);
  assert.equal(raw.byteLength, entry.bytes, `${fname} byte length mismatch`);
  assert.equal(sha256Hex(raw), entry.sha256, `${fname} sha256 mismatch`);

  const text = raw.toString('utf8');
  const lo = text.toLowerCase();
  for (const pat of forbiddenPatterns) {
    assert.equal(lo.includes(pat), false, `forbidden external pattern "${pat}" found in ${fname}`);
  }
  if (fname === 'index.html') {
    assert.ok(lo.includes("default-src 'none'"), 'index.html missing default-src none');
    assert.ok(lo.includes("script-src 'self' 'wasm-unsafe-eval'"), 'index.html missing script-src');
    assert.ok(lo.includes("style-src 'self'"), 'index.html missing style-src');
    assert.ok(lo.includes("connect-src 'self'"), 'index.html missing connect-src');
    assert.ok(lo.includes("worker-src 'self'"), 'index.html missing worker-src');
    assert.ok(lo.includes("base-uri 'none'"), 'index.html missing base-uri');
    assert.ok(lo.includes("frame-ancestors 'none'"), 'index.html missing frame-ancestors');
    assert.equal(lo.includes('<style'), false, 'index.html must not contain inline <style>');
  }
  if (fname === 'index.html' || fname === 'playground.css' || fname === 'playground_app.mjs') {
    assert.equal(text.includes('\u2014'), false, `${fname} must not contain em dashes`);
  }
}

// 2. Dynamically import the bundled playground_app.mjs (proves zero JS syntax errors and clean SDK wiring!)
const appMod = await import(pathToFileURL(path.join(bundleDir, 'playground_app.mjs')).href);
const { PlaygroundController } = appMod;

let sealLoaderCalls = 0;
const ctrl = new PlaygroundController({
  manifest,
  fullWasmBytes,
  loadSealWasm: async () => {
    sealLoaderCalls++;
    return sealWasmBytes;
  },
  preferOpfsWorker: false,
});

try {
  // 3. Boot + 1,000-doc instant corpus seed + 32-dim HNSW index (seal must remain 0 B!)
  const boot = await ctrl.boot({ initialDocs: 1000, initialVecDocs: 256 });
  assert.equal(boot.docCount, 1000, 'initial corpus must have 1,000 docs');
  assert.equal(boot.vecCount, 256, 'initial HNSW sidecar must index 256 vectors');
  assert.equal(sealLoaderCalls, 0, 'profile_seal.wasm must NOT load during boot');
  assert.equal(ctrl.sealLoadedBytes, 0, 'sealLoadedBytes must be 0 before toggling seal');

  // 4. Panel 1: Instant keystroke BM25 prefix search on all 5 sample chips
  for (const chip of ['al', 'wasm', 'sync', 'encrypt', 'vector']) {
    const res = await ctrl.searchBm25(chip, 6n);
    assert.ok(res.hits.length >= 1, `BM25 prefix search for "${chip}" must return hits`);
    assert.ok(res.latencyMs >= 0, `BM25 search latency for "${chip}" must be non-negative`);
  }

  // 5. Panel 2: HNSW Vector ANN & Hybrid BM25+Vector RRF search
  const bm25Only = await ctrl.searchVectorOrHybrid('offline encrypted sync', 'bm25', 5n);
  const vecOnly = await ctrl.searchVectorOrHybrid('offline encrypted sync', 'vector', 5n);
  const hybridRrf = await ctrl.searchVectorOrHybrid('offline encrypted sync', 'hybrid', 5n);
  assert.ok(bm25Only.hits.length >= 1, 'BM25 mode must return hits');
  assert.equal(vecOnly.hits.length, 5, 'Vector ANN (HNSW) mode must return top-5 hits');
  assert.equal(hybridRrf.hits.length, 5, 'Hybrid RRF mode must return top-5 hits');

  // 6. Panel 3: Two-Replica Merkle-Tree Sync (ADMC v1)
  const beforeA = await ctrl.listReplicaNotes('A');
  const beforeB = await ctrl.listReplicaNotes('B');
  assert.equal(beforeA.length, 2, 'Replica A should start with 2 notes');
  assert.equal(beforeB.length, 2, 'Replica B should start with 2 notes');
  assert.notEqual(beforeA[1].pk, beforeB[1].pk, 'Replicas must start diverged');

  await ctrl.addReplicaNote('A', 'Mobile Offline Draft', 'Written on Replica A while offline');
  await ctrl.addReplicaNote('B', 'Desktop Review Note', 'Written on Replica B while offline');
  await ctrl.editReplicaNote('A', 1n, 'Updated checklist body on Replica A');

  const syncRes = await ctrl.syncReplicas();
  assert.equal(syncRes.converged, true, 'Two-replica ADMC v1 Merkle sync must converge');
  assert.ok(syncRes.rounds >= 1, 'Merkle sync must record >= 1 round');
  assert.ok(syncRes.wireBytes > 0, 'Merkle sync must record > 0 wire bytes');
  assert.equal(syncRes.notesA.length, 5, 'Replica A must have all 5 merged notes');
  assert.equal(syncRes.notesB.length, 5, 'Replica B must have all 5 merged notes');
  assert.deepEqual(syncRes.notesA, syncRes.notesB, 'Replicas A and B must match identically after sync');

  // 7. Panel 4: Opt-In ADME v1 Seal toggle + lazy load + authenticated write/read + tamper check
  const sealOn = await ctrl.toggleSeal(true, 'Secret mobile payload v1');
  assert.equal(sealOn.enabled, true);
  assert.equal(sealLoaderCalls, 1, 'profile_seal.wasm must lazy-load exactly once');
  assert.equal(sealOn.sealLoadedBytes, sealWasmBytes.byteLength);
  assert.ok(sealOn.manifestGeneration >= 3n, 'sealed checkpoint must advance manifestGeneration');
  assert.equal(sealOn.readback, 'Secret mobile payload v1');
  assert.equal(new TextDecoder().decode(sealOn.sealedEnv.subarray(0, 4)), 'ADME', 'sealed envelope must carry ADME header');

  const sealUpdated = await ctrl.writeSealedRecord('Secret mobile payload v2');
  assert.equal(sealUpdated.readback, 'Secret mobile payload v2');
  assert.ok(sealUpdated.manifestGeneration > sealOn.manifestGeneration, 'second sealed write must bump manifestGeneration');

  const tamper = await ctrl.testSealTamper();
  assert.equal(tamper.rejected, true, 'tampered ADME envelope must be rejected fail-closed');
  assert.equal(tamper.code, 'auth-failed', 'tampered ADME envelope must fail with auth-failed');

  const sealOff = await ctrl.toggleSeal(false);
  assert.equal(sealOff.enabled, false);
  const sealReOn = await ctrl.toggleSeal(true, 'Re-enabled sealed secret v3');
  assert.equal(sealReOn.enabled, true);
  assert.equal(sealLoaderCalls, 1, 're-enabling seal must reuse cached profile_seal.wasm');
  assert.equal(sealReOn.readback, 'Re-enabled sealed secret v3');
  await ctrl.toggleSeal(false);

  // 8. Scale catalog to 10,000 docs and verify instant search
  const scaleRes = await ctrl.scaleCorpusTo(10000);
  assert.equal(scaleRes.docCount, 10000, 'scaleCorpusTo must reach 10,000 docs');
  const search10k = await ctrl.searchBm25('wasm', 6n);
  assert.equal(search10k.hits.length, 6, '10k corpus BM25 search must return 6 hits');

  // 9. Panel 5: Live micro-benchmark
  const bench = await ctrl.runMicroBenchmark(5);
  assert.ok(bench.bm25Ms >= 0 && bench.vecMs >= 0 && bench.rrfMs >= 0, 'micro-benchmark timings must be non-negative');

  const rtName = typeof Bun !== 'undefined' ? `Bun ${Bun.version}` : `Node ${process.version}`;
  console.log(
    `[PASS] AlienDB Mobile Playground E2E (${rtName}): ` +
      `full=${fullWasmBytes.byteLength}B, seal=${sealWasmBytes.byteLength}B (lazy), ` +
      `1k->10k docs, BM25=${bench.bm25Ms.toFixed(2)}ms, HNSW=${bench.vecMs.toFixed(2)}ms, ` +
      `RRF=${bench.rrfMs.toFixed(2)}ms, sync=${syncRes.rounds}r/${syncRes.wireBytes}B, ADME tamper rejected`,
  );
} finally {
  await ctrl.dispose();
}
