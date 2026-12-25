// bench/games/bench_g4.mjs -- V8 side of bench/games/bench_g4.aln, which has the statistics, checks and reports.
// g4b: raw times of live edits from source to a finished AGDL frame. sizes: raw and gzip-9 bytes. Prints a JSON line.
import fs from 'node:fs';
import zlib from 'node:zlib';
import { AlienGameHost, encodeAgin } from '../../ext/game/web/alien_game_host.mjs';
import { AgmpLiveEngine } from '../../ext/game/web/game_mutator_worker.mjs';

const OBS_WINDOW_MS = 250.0, FRAME_US = 16667, VIEW = { vw: 360, vh: 640 };

// Refuses links and other files, and does not wait for the writer of a FIFO.
function readRegular(path) {
  const fd = fs.openSync(path, fs.constants.O_RDONLY | fs.constants.O_NOFOLLOW | fs.constants.O_NONBLOCK);
  try {
    if (!fs.fstatSync(fd).isFile()) throw new Error(`not a regular file: ${path}`);
    return new Uint8Array(fs.readFileSync(fd));
  } finally { fs.closeSync(fd); }
}
const sizes = (bytes) => [bytes.byteLength, zlib.gzipSync(bytes, { level: 9 }).byteLength];

const editSource = (i) => `(mutate
      (let ((combo (tel 4)) (t (tel 0)))
        (set-param 0 (clamp (+ ${240 + (i % 40) * 5}.0 (* combo 20.0)) 180.0 480.0))
        (set-param 4 (+ ${-40 + (i % 20) * 8}.0 (* (sin (* t 0.1)) 25.0)))
        (fx 1 1592448255 180.0 520.0 14.0)))`;

async function liveEdits(gameBytes, livecBytes, submitted) {
  const livec = new AgmpLiveEngine();
  await livec.init(livecBytes);
  const host = new AlienGameHost({ seed: 20261209, ...VIEW });
  await host.boot(gameBytes, 'g4b-game');
  await host.stepAndRender(encodeAgin({ keysDown: 4, keysPressed: 4, ...VIEW }), FRAME_US);
  for (let w = 0; w < 5; w++) {
    await livec.compileSource(`(mutate (set-param 0 ${260 + w}.0) (fx 1 1592448255 180.0 540.0 12.0))`);
    const { agov } = livec.runActive(host.readTelemetry(), host.params, w + 1);
    await host.stepAndRender(encodeAgin(VIEW), FRAME_US, agov);
  }
  const applied = [], compileOnly = [];
  for (let i = 0; i < submitted; i++) {
    const source = editSource(i);
    const start = performance.now();
    const compiled = await livec.compileSource(source);
    if (!compiled.ok) continue;
    compileOnly.push(compiled.compileMs);
    const reply = livec.runActive(host.readTelemetry(), host.params, 100 + i);
    if (!reply.ok || !reply.agov) continue;
    const frame = await host.stepAndRender(encodeAgin(VIEW), FRAME_US, reply.agov);
    const elapsed = performance.now() - start;
    if (frame?.mutatorGen === 100 + i && elapsed <= OBS_WINDOW_MS) applied.push(elapsed);
  }
  host.destroy();
  return { applied_durations: applied, compile_only: compileOnly, never_applied: submitted - applied.length };
}

const [mode, file, livecFile, count] = process.argv.slice(2), argc = process.argv.length;
if (mode === 'sizes' && argc === 4) {
  console.log(JSON.stringify([sizes(readRegular(file))]));
} else if (mode === 'g4b' && argc === 6 && /^[1-9]\d{0,4}$/.test(count) && Number(count) <= 10000) {
  const submitted = Number(count), game = readRegular(file), livec = readRegular(livecFile);
  const edits = await liveEdits(game, livec, submitted);
  const [livec_wasm_bytes, livec_wasm_gzip9_bytes] = sizes(livec);
  const runtime = process.versions.bun ? `Bun ${process.versions.bun}` : `Node ${process.version}`;
  console.log(JSON.stringify({ runtime, submitted, ...edits, livec_wasm_bytes, livec_wasm_gzip9_bytes }));
} else {
  throw new Error('usage: bench_g4.mjs g4b <game.wasm> <livec.wasm> <1..10000> | sizes <file>');
}
