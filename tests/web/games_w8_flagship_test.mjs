// tests/web/games_w8_flagship_test.mjs -- End-to-end Wasm32 verification for Flagship 2D (Plasma Rift),
// Flagship 3D (Hyperion 3D), live AGMP v1 presets, ?replay= Ghost Racing parity, and unified WebGL2 renderer.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import zlib from 'node:zlib';
import {
  AlienGameHost, encodeReplayShareUrl, decodeReplayFromLocation,
  encodeAgmpShareUrl, decodeAgmpFromLocation
} from '../../ext/game/web/alien_game_host.mjs';
import { AlienWebGL2Renderer, AlienCompositeRenderer } from '../../ext/game/web/game_render_gl.mjs';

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

async function main() {
  assert.equal(typeof AlienWebGL2Renderer, 'function');
  assert.equal(typeof AlienCompositeRenderer, 'function');
  const pr = await verifyFlagshipWasm('build/games-site/plasma_rift/plasma_rift.wasm', 'plasma_rift', 20261210, 12);
  const h3 = await verifyFlagshipWasm('build/games-site/hyperion_3d/hyperion_3d.wasm', 'hyperion_3d', 20263000, 40);

  // Check ?agmp= share link on both pages
  const mUrl = encodeAgmpShareUrl('https://alienlang.github.io/alien/games/hyperion_3d/', '(set-param 0 38.0)');
  assert.equal(decodeAgmpFromLocation(new URL(mUrl).search), '(set-param 0 38.0)');

  console.log(`[PASS] games_w8_flagship: Plasma Rift 2D (${pr.raw}B / ${pr.gz}B gz9, ${pr.tris} tris) + Hyperion 3D (${h3.raw}B / ${h3.gz}B gz9, ${h3.tris} 3D tris), 0 imports, 120-tick Ghost Racing & restore parity verified`);
}

main().catch((e) => {
  console.error('[FAIL] games_w8_flagship:', e);
  process.exit(1);
});
