// tests/web/games_w8_flagship_test.mjs -- End-to-end Wasm32 verification for Flagship 2D (Plasma Rift),
// Flagship 3D (Hyperion 3D), live AGMP v1 presets, ?replay= Ghost Racing parity, and unified WebGL2 renderer.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import zlib from 'node:zlib';
import {
  AlienGameHost, encodeReplayShareUrl, decodeReplayFromLocation,
  encodeAgmpShareUrl, decodeAgmpFromLocation
} from '../../ext/game/web/alien_game_host.mjs';
import { AlienWebGL2Renderer, AlienCompositeRenderer, renderAgdlToCanvas2D } from '../../ext/game/web/game_render_gl.mjs';

function countAgdlOps(frame) {
  const counts = {};
  const dv = frame.dv;
  let off = 40;
  const end = frame.totalBytes;
  while (off + 4 <= end) {
    const hdr = dv.getUint32(off, true);
    const op = hdr & 255;
    counts[op] = (counts[op] || 0) + 1;
    if (op === 1) off += 8;
    else if (op === 2) off += 28;
    else if (op === 3) off += 24;
    else if (op === 4) off += 28;
    else if (op === 5) off += 32;
    else if (op === 6) { const t = (hdr >>> 16) & 65535; off += 24 + ((t + 3) & ~3); }
    else if (op === 7) off += 20;
    else if (op === 8) off += 28;
    else if (op === 9) off += 36;
    else if (op === 10) off += 20;
    else if (op === 11) off += 12;
    else if (op === 12) off += 20;
    else break;
  }
  return counts;
}

async function verifyFlagshipWasm(wasmPath, expectedId, seed, minTris) {
  const bytes = new Uint8Array(fs.readFileSync(wasmPath));
  const gz = zlib.gzipSync(bytes, { level: 9 }).byteLength;
  const mod = await WebAssembly.compile(bytes);
  assert.equal(WebAssembly.Module.imports(mod).length, 0, `${expectedId} must have 0 Wasm imports`);

  const h1 = new AlienGameHost({ seed, vw: 360, vh: 640 });
  const h2 = new AlienGameHost({ seed, vw: 360, vh: 640 });
  await h1.boot(bytes, `${expectedId}-a`);
  await h2.boot(bytes, `${expectedId}-b`);
  assert.equal(h1.gameId, expectedId);

  let f1 = null, f2 = null;
  const recorded = [];
  for (let i = 0; i < 120; i++) {
    const inp = { keysDown: i % 30 < 15 ? 8 : 4, keysPressed: i === 20 ? 16 : 0, ptrX: 180, ptrY: 420, ptrFlags: 0, vw: 360, vh: 640, touches: [] };
    recorded.push([inp.keysDown, inp.keysPressed, inp.ptrX, inp.ptrY, 16667]);
    f1 = await h1.stepAndRender(inp, 16667);
    f2 = await h2.stepAndRender(inp, 16667);
  }
  assert.ok(f1 && f2, `${expectedId} rendered null frame`);
  assert.deepEqual(f1.bytes, f2.bytes, `${expectedId} 120-tick determinism failed`);

  const ops = countAgdlOps(f1);
  assert.ok((ops[12] || 0) >= 1, `${expectedId} must emit op=12 world theme`);
  assert.ok((ops[5] || 0) >= minTris, `${expectedId} must emit >= ${minTris} op=5 triangles (got ${ops[5] || 0})`);

  // Snapshot/restore bit-exact parity
  const snap = h1.snapshot();
  assert.ok(snap && snap.byteLength > 100);
  const h3 = new AlienGameHost({ seed: seed + 1, vw: 360, vh: 640 });
  await h3.boot(bytes, `${expectedId}-r`);
  assert.equal(h3.restore(snap), 0);
  const fa = await h1.stepAndRender({ keysDown: 0, keysPressed: 0, ptrX: 180, ptrY: 420, ptrFlags: 0, vw: 360, vh: 640, touches: [] }, 16667);
  const fb = await h3.stepAndRender({ keysDown: 0, keysPressed: 0, ptrX: 180, ptrY: 420, ptrFlags: 0, vw: 360, vh: 640, touches: [] }, 16667);
  assert.deepEqual(fa.bytes, fb.bytes, `${expectedId} restore parity mismatch`);

  // Zero-server ?replay= Ghost Racing round-trip produces identical final frame
  const url = encodeReplayShareUrl(`https://alienlang.github.io/alien/games/${expectedId}/`, seed, recorded);
  const dec = decodeReplayFromLocation(new URL(url).search);
  assert.ok(dec && dec.seed === seed && dec.inputs.length === 120);
  const ghost = new AlienGameHost({ seed: dec.seed, vw: 360, vh: 640 });
  await ghost.boot(bytes, `${expectedId}-ghost`);
  let gf = null;
  for (const gi of dec.inputs) {
    gf = await ghost.stepAndRender({ keysDown: gi.keysDown, keysPressed: gi.keysPressed, ptrX: gi.ptrX, ptrY: gi.ptrY, ptrFlags: 0, vw: 360, vh: 640, touches: [] }, gi.dtUs);
  }
  assert.deepEqual(gf.bytes, f1.bytes, `${expectedId} ?replay= ghost frame mismatch`);

  // Live param override test
  assert.equal(h1.setParam(0, h1.contract.slots[0].max), true);
  const fmod = await h1.stepAndRender({ keysDown: 0, keysPressed: 0, ptrX: 180, ptrY: 420, ptrFlags: 0, vw: 360, vh: 640, touches: [] }, 16667);
  assert.ok(fmod && fmod.mutatorGen >= 1);

  h1.destroy(); h2.destroy(); h3.destroy(); ghost.destroy();
  return { raw: bytes.byteLength, gz, tris: ops[5] || 0 };
}

async function verifyVoidSentinelHotReloadAndCanvas2DZ() {
  const bytes = new Uint8Array(fs.readFileSync('build/games-site/void_sentinel_3d/void_sentinel_3d.wasm'));
  const host = new AlienGameHost({ seed: 90210, vw: 360, vh: 640 });
  await host.boot(bytes, 'vs-v1');
  for (let i = 0; i < 15; i++) {
    await host.stepAndRender({ keysDown: 8, keysPressed: 0, ptrX: 180, ptrY: 460, ptrFlags: 0, vw: 360, vh: 640, touches: [] }, 16667);
  }
  const telRight = host.readTelemetry();
  assert.ok(telRight && telRight[4] > 0.1, `Void Sentinel Right steer (keysDown=8) must move +X, got px=${telRight?.[4]}`);

  // Fresh-instance hotReload (calls ag_restore on uninitialized Wasm instance!) MUST succeed
  const hr = await host.hotReload(bytes, 'vs-v2');
  assert.equal(hr.ok, true, `Void Sentinel hotReload failed: ${hr.reason || hr.code}`);
  const fAfter = await host.stepAndRender({ keysDown: 0, keysPressed: 0, ptrX: 180, ptrY: 460, ptrFlags: 0, vw: 360, vh: 640, touches: [] }, 16667);
  assert.ok(fAfter && fAfter.tick === 16, `expected tick 16 after hotReload, got ${fAfter?.tick}`);

  // Fresh-instance fault recovery MUST succeed
  const recFrame = await host.recoverFromFault('synthetic-fault-test');
  assert.ok(recFrame, 'Void Sentinel fresh-instance recoverFromFault failed');
  host.destroy();

  // Verify Canvas2D fallback sorts depth-tagged opaque triangles (z16 > 0) far-to-near
  const drawnColors = [];
  const mockCtx = {
    fillStyle: '', strokeStyle: '', lineWidth: 1, font: '', textAlign: '', textBaseline: '',
    globalCompositeOperation: 'source-over',
    beginPath() {}, moveTo() {}, lineTo() {}, closePath() {},
    fill() { drawnColors.push(this.fillStyle); },
    stroke() {}, save() {}, restore() {},
  };
  const buf = new Uint8Array(40 + 64);
  const dv = new DataView(buf.buffer);
  // Tri 0: NEAR (z16 = 10000), red 0xFF0000FF submitted FIRST
  dv.setUint32(40, 5 | (10000 << 16), true);
  dv.setFloat32(44, 10, true); dv.setFloat32(48, 10, true);
  dv.setFloat32(52, 50, true); dv.setFloat32(56, 10, true);
  dv.setFloat32(60, 30, true); dv.setFloat32(64, 50, true);
  dv.setUint32(68, 0xFF0000FF, true);
  // Tri 1: FAR (z16 = 50000), blue 0x0000FFFF submitted SECOND
  dv.setUint32(72, 5 | (50000 << 16), true);
  dv.setFloat32(76, 10, true); dv.setFloat32(80, 10, true);
  dv.setFloat32(84, 50, true); dv.setFloat32(88, 10, true);
  dv.setFloat32(92, 30, true); dv.setFloat32(96, 50, true);
  dv.setUint32(100, 0x0000FFFF, true);
  renderAgdlToCanvas2D(mockCtx, { dv, bytes: buf, cmdCount: 2, totalBytes: 104, vw: 360, vh: 640, commitSeq: 99 });
  assert.deepEqual(drawnColors, ['rgba(0,0,255,1.000)', 'rgba(255,0,0,1.000)'], 'Canvas2D must painter-sort z16 triangles far-to-near');
}

async function main() {
  assert.equal(typeof AlienWebGL2Renderer, 'function');
  assert.equal(typeof AlienCompositeRenderer, 'function');
  const pr = await verifyFlagshipWasm('build/games-site/plasma_rift/plasma_rift.wasm', 'plasma_rift', 20261210, 12);
  const h3 = await verifyFlagshipWasm('build/games-site/hyperion_3d/hyperion_3d.wasm', 'hyperion_3d', 20263000, 40);
  await verifyVoidSentinelHotReloadAndCanvas2DZ();

  // Check ?agmp= share link on both pages
  const mUrl = encodeAgmpShareUrl('https://alienlang.github.io/alien/games/hyperion_3d/', '(set-param 0 38.0)');
  assert.equal(decodeAgmpFromLocation(new URL(mUrl).search), '(set-param 0 38.0)');

  console.log(`[PASS] games_w8_flagship: Plasma Rift 2D (${pr.raw}B / ${pr.gz}B gz9, ${pr.tris} tris) + Hyperion 3D (${h3.raw}B / ${h3.gz}B gz9, ${h3.tris} 3D tris) + Void Sentinel 3D hotReload/recovery/Z-order, 0 imports, 120-tick Ghost Racing & restore parity verified`);
}

main().catch((e) => {
  console.error('[FAIL] games_w8_flagship:', e);
  process.exit(1);
});
