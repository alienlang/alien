// tests/web/wasm_rpc_e2e.mjs -- Live E2E test: pure-Alien wasm32-web .wasm client calling live ACR HTTP ALNR v1 server
import { readFileSync } from 'node:fs';
import { createServer } from 'node:net';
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

// 5. Persistent HTTP/1.1 keep-alive pool parity across all 61-bit boundary values
const pool = await cli.createHttpKeepAlivePool(`${baseUrl}/aln-rpc/alien.demo.v1.Math/triple`, schemaHash, inputs.length);
try {
  const kaResults = await Promise.all(inputs.map((v, i) => pool.callSlot(i, v)));
  for (let i = 0; i < inputs.length; i++) {
    const expected = (inputs[i] * 3n).toString();
    if (kaResults[i] !== expected) {
      console.error(`[FAIL] keep-alive input=${inputs[i]} expected=${expected} got=${kaResults[i]}`);
      process.exit(1);
    }
  }
} finally {
  pool.close();
}

// 6. Triple overflow beyond signed 61-bit range must be rejected fail-closed by server
let ovfRejected = false;
try {
  await cli.callHttpUnaryI61(`${baseUrl}/aln-rpc/alien.demo.v1.Math/triple`, 384307168202282326n, schemaHash);
} catch (err) {
  if (String(err.message).includes('HTTP 400')) ovfRejected = true;
}
if (!ovfRejected) {
  console.error('[FAIL] 61-bit triple overflow was not rejected with HTTP 400');
  process.exit(1);
}

// 7. Malformed ABV1 payload (wrong length or bad top-4 sign-extension bits) must fail closed in Wasm decode
let badLenRejected = false;
try {
  cli.decodeI61Text(new Uint8Array([1, 2, 3, 4]));
} catch {
  badLenRejected = true;
}
let badSignRejected = false;
try {
  cli.decodeI61Text(new Uint8Array([0, 0, 0, 0, 0, 0, 0, 0x50]));
} catch {
  badSignRejected = true;
}
if (!badLenRejected || !badSignRejected) {
  console.error('[FAIL] decodeI61Text did not fail closed on malformed ABV1 payloads');
  process.exit(1);
}

// 8. createHttpKeepAlivePool must reject non-http: protocols (never send plaintext over https:)
let httpsRejected = false;
try {
  await cli.createHttpKeepAlivePool('https://127.0.0.1:443/aln-rpc/alien.demo.v1.Math/triple', schemaHash, 1);
} catch (err) {
  if (String(err.message).includes('http: only')) httpsRejected = true;
}
if (!httpsRejected) {
  console.error('[FAIL] createHttpKeepAlivePool did not reject https: URL');
  process.exit(1);
}

// 9. Bad Content-Length (non-decimal and duplicate), dead-slot fail-fast, and slotIdx bounds check
async function testBadResponse(rawResp, label) {
  const srv = createServer((sock) => {
    sock.once('data', () => {
      sock.write(rawResp);
    });
  });
  await new Promise((resolve) => srv.listen(0, '127.0.0.1', resolve));
  const port = srv.address().port;
  const badPool = await cli.createHttpKeepAlivePool(
    `http://127.0.0.1:${port}/aln-rpc/alien.demo.v1.Math/triple`,
    schemaHash,
    1,
    5000
  );
  try {
    // Out-of-range slotIdx must reject with RangeError
    let rangeErr = false;
    try {
      await badPool.callSlot(1, 1n);
    } catch (err) {
      if (err instanceof RangeError) rangeErr = true;
    }
    if (!rangeErr) {
      console.error(`[FAIL] ${label}: out-of-range slotIdx did not reject with RangeError`);
      process.exit(1);
    }

    // First call triggers bad Content-Length and kills the slot
    let firstFailed = false;
    try {
      await badPool.callSlot(0, 1n);
    } catch (err) {
      if (String(err.message).includes('invalid content-length')) firstFailed = true;
    }
    if (!firstFailed) {
      console.error(`[FAIL] ${label}: bad Content-Length was not rejected`);
      process.exit(1);
    }

    // Second call on the dead slot must fail fast (< 500 ms), never hang until timeout
    const t0 = performance.now();
    let deadFailed = false;
    try {
      await badPool.callSlot(0, 1n);
    } catch (err) {
      if (String(err.message).includes('slot is closed')) deadFailed = true;
    }
    const dt = performance.now() - t0;
    if (!deadFailed || dt > 500) {
      console.error(`[FAIL] ${label}: dead slot did not fail fast (failed=${deadFailed}, dt=${dt.toFixed(1)}ms)`);
      process.exit(1);
    }
  } finally {
    badPool.close();
    await new Promise((resolve) => srv.close(resolve));
  }
}

await testBadResponse(
  'HTTP/1.1 200 OK\r\nContent-Type: application/x-alien-rpc\r\nContent-Length: 0x08\r\n\r\n12345678',
  'hex-content-length'
);
await testBadResponse(
  'HTTP/1.1 200 OK\r\nContent-Type: application/x-alien-rpc\r\nContent-Length: 8\r\nContent-Length: 8\r\n\r\n12345678',
  'dup-content-length'
);

cli.close();

console.log(`[PASS] wasm32-web live E2E (${inputs.length} fetch + ${inputs.length} keep-alive 61-bit RPCs + schema-mismatch 412/17 + missing-hash 412 + i61 OOB/overflow/malformed + https/bad-CL/dead-slot reject)`);
