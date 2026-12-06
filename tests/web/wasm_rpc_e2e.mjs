// tests/web/wasm_rpc_e2e.mjs -- Live E2E test: pure-Alien wasm32-web .wasm client calling live ACR HTTP ALNR v1 server
import { readFileSync } from 'node:fs';
import { createAlienRpcWasmClient } from '../../lib/exp/web/wasm_bridge.mjs';

const [wasmPath, baseUrl, schemaHash] = process.argv.slice(2);
if (!wasmPath || !baseUrl || !schemaHash) {
  console.error('Usage: node wasm_rpc_e2e.mjs <client.wasm> <base-url> <schema-hash>');
  process.exit(2);
}

const bytes = readFileSync(wasmPath);
const cli = await createAlienRpcWasmClient(bytes);

// 1. Concurrent live HTTP-encapsulated ALNR v1 calls across 61-bit boundary values
const inputs = [0n, 1n, -1n, 42n, -123456n, 384307168202282320n, -384307168202282320n];
const results = await Promise.all(
  inputs.map((v) => cli.callHttpUnaryI61(`${baseUrl}/aln-rpc/alien.demo.v1.Math/triple`, v, schemaHash))
);

for (let i = 0; i < inputs.length; i++) {
  const expected = (inputs[i] * 3n).toString();
  if (results[i] !== expected) {
    console.error(`[FAIL] input=${inputs[i]} expected=${expected} got=${results[i]}`);
    process.exit(1);
  }
}

// 2. Schema mismatch must fail closed with HTTP 412 and x-alien-rpc-status=17
let gotMismatch = false;
try {
  await cli.callHttpUnaryI61(`${baseUrl}/aln-rpc/alien.demo.v1.Math/triple`, 1n, '999999');
} catch (err) {
  if (String(err.message).includes('HTTP 412') && String(err.message).includes('rpc-status=17')) {
    gotMismatch = true;
  }
}
if (!gotMismatch) {
  console.error('[FAIL] schema mismatch did not return HTTP 412 + rpc-status=17');
  process.exit(1);
}

// 3. Out-of-range 61-bit integer rejection in wasm_bridge before calling Wasm
let oobRejected = false;
try {
  cli.encodeI61(1n << 60n);
} catch (err) {
  if (err instanceof RangeError) oobRejected = true;
}
if (!oobRejected) {
  console.error('[FAIL] encodeI61 did not reject 2^60 out-of-range BigInt');
  process.exit(1);
}

// 4. Missing x-alien-schema-hash header must fail closed with HTTP 412
let missingHashRejected = false;
try {
  await cli.callHttpUnaryI61(`${baseUrl}/aln-rpc/alien.demo.v1.Math/triple`, 1n, null);
} catch (err) {
  if (String(err.message).includes('HTTP 412')) missingHashRejected = true;
}
if (!missingHashRejected) {
  console.error('[FAIL] missing schema hash was not rejected with HTTP 412');
  process.exit(1);
}

console.log(`[PASS] wasm32-web live E2E (${inputs.length} concurrent 61-bit RPCs + schema-mismatch 412/17 + missing-hash 412 + i61 OOB reject)`);
