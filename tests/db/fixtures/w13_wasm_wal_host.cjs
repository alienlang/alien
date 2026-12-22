// Thin Wasm host for tests/db/w13_wasm_wal_host_test.aln, which builds every binary and drives the checks.
// `--verify <tests.wasm> <wire>` loads the exact compiled module with no imports and checks every group.
// Without arguments it runs the Alien driver from the repository root (Node 24 or Bun 1.3.11, no dependencies).
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const { spawnSync } = require('node:child_process');
const groups = ['tests', 'roundtrip', 'cuts', 'checkpoints', 'malformed', 'values', 'packed', 'mixed-snapshot'];

if (process.argv[2] === '--verify') {
  const mod = new WebAssembly.Module(fs.readFileSync(process.argv[3]));
  assert.deepEqual(WebAssembly.Module.imports(mod), []);
  const e = new WebAssembly.Instance(mod, {}).exports;
  assert.equal(e.w13_wire(), BigInt(process.argv[4]), 'native/Wasm wire fingerprint');
  console.log('[PASS] W13 Wasm wire fingerprint');
  for (const group of groups) {
    assert.equal(e['w13_' + group.replaceAll('-', '_')](), 0n, group);
    console.log('[PASS] W13 Wasm ' + group);
  }
} else if (process.argv[2] === '--run') {
  const out = spawnSync(process.argv[3], process.argv.slice(4),
    { timeout: 120000, killSignal: 'SIGKILL', stdio: ['ignore', 'inherit', 'inherit'] });
  if (out.error) console.error(out.error.message);
  process.exit(out.error?.code === 'ETIMEDOUT' ? 124 : out.status ?? 1);
} else {
  const out = spawnSync('build/alien-run',
    ['--lib-dir', 'lib', 'tests/db/w13_wasm_wal_host_test.aln'], { stdio: 'inherit' });
  assert.ifError(out.error);
  process.exit(out.status === null ? 1 : out.status);
}
