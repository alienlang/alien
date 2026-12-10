// Real compiled Wasm verification. Outputs stay in a private temporary directory.
// Run with Node 24 or Bun 1.3.11 from the repository root. No package dependencies.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const cp = require('node:child_process');
const groups = ['tests', 'roundtrip', 'cuts', 'checkpoints', 'malformed', 'values', 'packed', 'mixed-snapshot'];

// A child host loads the exact compiled binary, checking that it needs no imports.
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
  process.exit(0);
}

// Resolve optional hosts through PATH and user-local directories, never fixed homes.
function executable(name) {
  const roots = (process.env.PATH || '').split(path.delimiter);
  roots.push(path.join(os.homedir(), 'bin'), path.join(os.homedir(), '.local', 'bin'));
  for (const dir of roots) {
    const candidate = path.resolve(dir, name);
    try { fs.accessSync(candidate, fs.constants.X_OK); return candidate; } catch (_) {}
  }
  return null;
}

// Fail any compile, native assertion or runtime failure with captured diagnostics.
function run(bin, args) {
  fs.accessSync(bin, fs.constants.X_OK);
  const out = cp.spawnSync(bin, args, { encoding: 'utf8', timeout: 120000 });
  assert.ifError(out.error);
  assert.equal(out.status, 0, out.stdout + out.stderr);
  return out.stdout;
}

const compiler = path.resolve('build/alien');
fs.accessSync(compiler, fs.constants.X_OK);
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'alndb-w13-wal-'));
try {
  const flags = ['--strict-types', '--caps', 'none', '-O2', '--lib-dir', 'lib'];
  const source = 'tests/db/w13_wasm_wal_test.aln';
  const moduleSource = 'lib/db/embed_wasm_wal.aln';
  const native = path.join(dir, 'native');
  run(compiler, [...flags, '--file', source, '--out-elf', native]);
  assert.equal(run(native, ['--call', 'w13-tests']).trim(), '0');
  const wire = run(native, ['--call', 'w13-wire']).trim();
  assert(BigInt(wire) > 0n);
  assert.equal(run(native, ['--call', 'w13-budget']).trim(), '0');
  console.log('[PASS] W13 native O2 and checkpoint budget');
  run(compiler, [...flags, '--file', moduleSource, '--lib', '--out-obj', path.join(dir, 'wal.o')]);
  console.log('[PASS] W13 native --lib');
  run(compiler, [...flags, '--target', 'wasm32', '--file', moduleSource, '--lib', '--out-obj', path.join(dir, 'wal.wasm')]);
  run(compiler, [...flags, '--target', 'wasm32-wasi', '--file', moduleSource, '--lib', '--out-obj', path.join(dir, 'wal.wasi.wasm')]);
  console.log('[PASS] W13 wasm32 and WASI --lib');
  const fixture = path.join(dir, 'tests.aln');
  const exports = [...groups, 'wire'].map(group => '(export-c "w13_' + group.replaceAll('-', '_') + '" w13-' + group + ' () -> i64)').join('\n');
  fs.writeFileSync(fixture, fs.readFileSync(source, 'utf8') + '\n' + exports + '\n');
  const wasm = path.join(dir, 'tests.wasm');
  run(compiler, [...flags, '--target', 'wasm32', '--file', fixture, '--lib', '--out-obj', wasm]);
  for (const name of ['node', 'bun']) {
    const host = executable(name);
    if (!host) { console.log('[SKIP] W13 Wasm: ' + name + ' not found'); continue; }
    const version = run(host, ['--version']).trim();
    if (name === 'node') assert.match(version, /^v24\./, 'W13 requires Node 24');
    else assert.equal(version, '1.3.11', 'W13 requires Bun 1.3.11');
    process.stdout.write(run(host, [__filename, '--verify', wasm, wire]));
    console.log('[PASS] W13 ' + name + ' ' + version);
  }
} finally {
  fs.rmSync(dir, { recursive: true, force: true });
}
