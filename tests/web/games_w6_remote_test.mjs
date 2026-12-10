// tests/web/games_w6_remote_test.mjs -- Wave 6 E2E & CSP/Security audit:
//   1) Signed AGMP1 Ed25519 remote stream verification (accepts valid seq=1/2, rejects replay, wrong session_id, wrong game_id, tampered sig)
//   2) Verified signed .aln compiles via livec + runs inside Saucer Breaker mid-gameplay
//   3) Static CSP & zero-network worker audit:
//      - game_mutator_worker.mjs has zero outbound network calls (no fetch/XMLHttpRequest/WebSocket/importScripts)
//      - Main game pages stay strictly `connect-src 'self'`
//      - Isolated live_remote.html carries `connect-src 'self' https: wss:`

import assert from 'node:assert/strict';
import fs from 'node:fs';
import { AlienGameHost } from '../../ext/game/web/alien_game_host.mjs';
import { AgmpLiveEngine } from '../../ext/game/web/game_mutator_worker.mjs';
import { Agmp1StreamGate, buildAgmp1CanonicalMsg } from '../../ext/game/web/game_remote_stream.mjs';

async function main() {
  // 1. Ed25519 signed AGMP1 stream gate tests (Node WebCrypto Ed25519)
  const kp = await globalThis.crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify']);
  const gate = new Agmp1StreamGate('saucer_breaker', kp.publicKey);
  const src1 = '(progn (set-param 0 430.0) (set-param 1 140.0))';
  const msg1 = buildAgmp1CanonicalMsg('saucer_breaker', gate.clientSessionId, 1n, src1);
  const sig1 = new Uint8Array(await globalThis.crypto.subtle.sign({ name: 'Ed25519' }, kp.privateKey, msg1));

  // Valid seq=1 accepts
  const ok1 = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 1n, src: src1, sig: sig1 });
  assert.equal(ok1.ok, true, 'Valid signed AGMP1 seq=1 must accept');
  assert.equal(gate.lastAcceptedSeq, 1n);

  // Replay seq=1 rejected
  const rep1 = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 1n, src: src1, sig: sig1 });
  assert.equal(rep1.ok, false);
  assert.equal(rep1.reason, 'replay-or-stale-seq');

  // Wrong session_id rejected
  const ws = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId + 1n, seq: 2n, src: src1, sig: sig1 });
  assert.equal(ws.ok, false);
  assert.equal(ws.reason, 'session-id-mismatch');

  // Wrong game_id rejected
  const wg = await gate.verifyEnvelope({ game_id: 'kepler_dash', session_id: gate.clientSessionId, seq: 2n, src: src1, sig: sig1 });
  assert.equal(wg.ok, false);
  assert.equal(wg.reason, 'game-id-mismatch');

  // Tampered signature rejected
  const badSig = new Uint8Array(sig1); badSig[0] ^= 0xff;
  const msg2 = buildAgmp1CanonicalMsg('saucer_breaker', gate.clientSessionId, 2n, src1);
  const ts = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 2n, src: src1, sig: badSig });
  assert.equal(ts.ok, false);
  assert.equal(ts.reason, 'invalid-ed25519-signature');

  // Valid seq=2 accepts and executes live inside Saucer Breaker!
  const sig2 = new Uint8Array(await globalThis.crypto.subtle.sign({ name: 'Ed25519' }, kp.privateKey, msg2));
  const ok2 = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 2n, src: src1, sig: sig2 });
  assert.equal(ok2.ok, true);

  const livec = new AgmpLiveEngine();
  await livec.init(new Uint8Array(fs.readFileSync('build/games/alien_games_livec.wasm')));
  const cr = await livec.compileSource(ok2.src);
  assert.equal(cr.ok, true, 'Verified remote AGMP1 source compiled & audited');

  const host = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  await host.boot(new Uint8Array(fs.readFileSync('build/games/saucer_breaker.wasm')), 'sb-w6');
  await host.stepAndRender({ keysDown: 0, keysPressed: 16, vw: 360, vh: 640 }, 16667);
  const run = livec.runActive(host.readTelemetry(), host.params, 42);
  assert.equal(run.ok, true);
  const f = await host.stepAndRender({ keysDown: 0, keysPressed: 0, vw: 360, vh: 640 }, 16667, run.agov);
  assert.equal(f.mutatorGen, 42, 'Verified remote AGMP1 edit applied cleanly at gen 42');

  // 2. Static zero-network worker audit + CSP isolation audit
  const workerSrc = fs.readFileSync('ext/game/web/game_mutator_worker.mjs', 'utf8');
  for (const forbidden of [/\bfetch\s*\(/, /\bnew\s+XMLHttpRequest\b/, /\bnew\s+WebSocket\b/, /\bimportScripts\s*\(/]) {
    assert.equal(forbidden.test(workerSrc), false, `game_mutator_worker.mjs must not invoke ${forbidden}`);
  }
  for (const page of ['ext/game/web/nebula_drop.html', 'ext/game/web/swarm_gliese.html', 'ext/game/web/kepler_dash.html']) {
    const html = fs.readFileSync(page, 'utf8');
    assert.ok(html.includes("connect-src 'self';"), `${page} must keep strict static CSP connect-src 'self'`);
  }
  const remoteHtml = fs.readFileSync('ext/game/web/live_remote.html', 'utf8');
  assert.ok(remoteHtml.includes("connect-src 'self' https: wss:;"), 'live_remote.html must isolate remote CSP');
  assert.ok(remoteHtml.includes('mutWatchdog') && remoteHtml.includes('mutRunTimer') && remoteHtml.includes('killWorker'),
    'live_remote.html must enforce 100 ms compile/run watchdog timers and worker error cleanup');
  assert.ok(remoteHtml.includes('curWorker.onerror'), 'live_remote.html must handle mutator worker errors');

  console.log('[PASS] games_w6_remote: Ed25519 AGMP1 signed stream + replay/tamper/session/game-id rejection + live Saucer Breaker apply + static CSP & zero-network worker audit');
}

main().catch((err) => {
  console.error('[FAIL] games_w6_remote:', err);
  process.exit(1);
});
