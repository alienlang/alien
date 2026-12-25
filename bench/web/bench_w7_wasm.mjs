// bench_w7_wasm.aln starts both roles: serve (JSON rival) and drive <dir> (one job per line for either arm).
import fs, { writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { createConnection } from 'node:net';
import { gzipSync } from 'node:zlib';
const LANES = 16, MAX_BYTES = 1024 * 1024, MAX_HEAD = 65536, DEADLINE_MS = 30000;
const SAFE_MAX = 384307168202282325n;
const RPC_PATH = '/aln-rpc/alien.demo.v1.Math/triple';
const EMPTY = Buffer.alloc(0);
const decimal = (text) => typeof text === 'string' && /^-?[0-9]+$/.test(text);
const fail = (message) => { throw new Error(`[FAIL] ${message}`); };

// Values travel as decimal strings, because JSON numbers over 53 bits are not exact.
async function serve() {
  const send = (res, status, obj) => {
    const body = Buffer.from(JSON.stringify(obj), 'utf8');
    res.writeHead(status, { 'content-type': 'application/json', 'content-length': body.byteLength });
    res.end(body);
  };
  const refuse = (res, status, code, message) => send(res, status, { code, message });
  const server = createServer(async (req, res) => {
    if (req.method !== 'POST' || req.url !== RPC_PATH) return refuse(res, 404, 5, 'Not Found');
    const chunks = [];
    let total = 0;
    try {
      for await (const chunk of req) {
        total += chunk.length;
        if (total <= MAX_BYTES) chunks.push(chunk);
      }
    } catch { return; } // A canceled request has no response stream left to write.
    if (total > MAX_BYTES) return refuse(res, 413, 8, 'body too large');
    let raw;
    try { raw = JSON.parse(Buffer.concat(chunks).toString('utf8'))?.value; } catch {
      return refuse(res, 400, 3, 'invalid JSON');
    }
    if (!decimal(raw)) return refuse(res, 400, 3, 'value must be a decimal string');
    const result = BigInt(raw) * 3n;
    if (BigInt.asIntN(61, result) !== result) return refuse(res, 400, 3, 'triple outside signed 61-bit range');
    send(res, 200, { result: result.toString() });
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const shutdown = () => { server.close(() => process.exit(0)); setTimeout(() => process.exit(0), 1000).unref(); };
  process.on('SIGTERM', shutdown);
  process.on('SIGINT', shutdown);
  console.log(`READY ${server.address().port}`);
}

function trimOWS(s) { // Linear. A regex for trailing blanks rescans every inner run of them.
  let a = 0, b = s.length;
  while (a < b && (s.charCodeAt(a) === 32 || s.charCodeAt(a) === 9)) a++;
  while (b > a && (s.charCodeAt(b - 1) === 32 || s.charCodeAt(b - 1) === 9)) b--;
  return s.slice(a, b);
}
// Require one fixed-length JSON response. Return its length or a protocol error for the pending call.
function parseHead(head) {
  const [status, ...fields] = head.split('\r\n');
  if (!/^HTTP\/1\.[01] 200 [\t \x21-\x7e]*$/.test(status)) return `HTTP ${status.split(' ')[1]}: bad status line`;
  let length, type;
  for (const field of fields) {
    const match = /^([!#$%&'*+.^_`|~0-9A-Za-z-]+):([\t \x21-\x7e]*)$/.exec(field);
    if (!match) return 'invalid header';
    const name = match[1].toLowerCase(), value = trimOWS(match[2]);
    if (name === 'transfer-encoding') return 'unexpected transfer-encoding';
    if (name === 'content-length') length = length === undefined && /^\d+$/.test(value) ? Number(value) : NaN;
    if (name === 'content-type') type = type === undefined ? trimOWS(value.split(';')[0]).toLowerCase() : 'duplicate';
  }
  if (type !== 'application/json') return `HTTP 200 with content-type ${type}`;
  return length <= MAX_BYTES ? length : `invalid content-length ${length}`;
}

// Match wasm_bridge.mjs: one write, one deadline timer and one parsed head per request.
const openJsonSlot = (port) => new Promise((opened, refused) => {
  const head = `POST ${RPC_PATH} HTTP/1.1\r\nHost: 127.0.0.1:${port}\r\nContent-Type: application/json\r\n`
    + 'Connection: keep-alive\r\nContent-Length: ';
  const sock = createConnection({ host: '127.0.0.1', port });
  let received = EMPTY, pending = null;
  const take = () => { const call = pending; pending = null; clearTimeout(call?.timer); return call; };
  const kill = (why) => { sock.destroy(); (take()?.reject ?? refused)(new Error(`[FAIL] JSON baseline ${why}`)); };
  const call = (value) => new Promise((resolve, reject) => {
    if (pending || sock.destroyed) return reject(new Error('[FAIL] JSON baseline connection is busy or closed'));
    const body = JSON.stringify({ value: value.toString() });
    pending = { resolve, reject, timer: setTimeout(() => kill('deadline exceeded'), DEADLINE_MS) };
    sock.write(`${head}${Buffer.byteLength(body)}\r\n\r\n${body}`);
  });
  sock.setNoDelay(true);
  sock.on('data', (chunk) => {
    if (!pending) return kill('unsolicited data on idle socket');
    received = received.length === 0 ? chunk : Buffer.concat([received, chunk]);
    const end = received.indexOf('\r\n\r\n');
    const last = end < 0 ? received.subarray(-3).toString('latin1') : ''; // May hold the start of the terminator.
    const tail = last === '\r\n\r' ? 3 : last.endsWith('\r\n') ? 2 : last.endsWith('\r') ? 1 : 0;
    if ((end < 0 ? received.length - tail : end) > MAX_HEAD) return kill('response header exceeds 64 KiB');
    if (end < 0) return;
    const length = parseHead(received.subarray(0, end).toString('latin1'));
    if (typeof length !== 'number') return kill(length);
    const total = end + 4 + length;
    if (received.length < total) return;
    if (received.length > total) return kill('unsolicited trailing bytes');
    let result;
    try { result = JSON.parse(received.toString('utf8', end + 4, total))?.result; } catch { /* Not decimal either. */ }
    if (!decimal(result)) return kill('result is not a decimal string');
    received = EMPTY;
    take().resolve(result);
  });
  sock.on('error', (error) => kill(error.message));
  sock.on('close', () => kill('connection closed'));
  sock.on('connect', () => opened({ call, close: () => sock.destroy() }));
});

// Send the first count inputs, one call at a time per lane, and compare every answer with input * 3.
async function sendAll(inputs, pool, count, latencies, answers) {
  await Promise.all(Array.from({ length: LANES }, async (_, lane) => {
    for (let i = lane; i < count; i += LANES) {
      const start = performance.now() * 1000;
      const got = await pool.callSlot(lane, inputs[i]);
      const elapsed = performance.now() * 1000 - start;
      const want = (inputs[i] * 3n).toString();
      if (got !== want) fail(`wrong answer: input=${inputs[i]} expected=${want} got=${got}`);
      latencies[i] = elapsed;
      answers[i] = got;
    }
  }));
}

function readFile(path) {
  const fd = fs.openSync(path, fs.constants.O_RDONLY | fs.constants.O_NOFOLLOW | fs.constants.O_NONBLOCK);
  try {
    if (!fs.fstatSync(fd).isFile()) fail(`not a regular file: ${path}`);
    return fs.readFileSync(fd);
  } finally { fs.closeSync(fd); }
}

async function drive(dir) {
  const { createInterface } = await import('node:readline');
  const { createAlienRpcWasmClient } = await import('../../lib/web/wasm_bridge.mjs');
  const wasm = readFile(`${dir}/client.wasm`);
  const client = await createAlienRpcWasmClient(wasm);
  const arms = {
    wasm: (port, schema) => client.createHttpKeepAlivePool(`http://127.0.0.1:${port}${RPC_PATH}`, schema, LANES),
    json: async (port) => {
      const slots = await Promise.all(Array.from({ length: LANES }, () => openJsonSlot(port)));
      return { callSlot: (i, value) => slots[i].call(value), close: () => slots.forEach((slot) => slot.close()) };
    },
  };
  const within = (n, max) => Number.isSafeInteger(n) && n > 0 && n <= max;
  console.log(`READY ${process.version} ${gzipSync(wasm).length}`);
  for await (const line of createInterface({ input: process.stdin })) {
    const { arm, port, schema, warmup } = JSON.parse(line);
    const inputs = new BigInt64Array(Uint8Array.from(readFile(`${dir}/inputs.bin`)).buffer);
    if (inputs.some((x) => x < -SAFE_MAX || x > SAFE_MAX)) fail('triple outside signed 61-bit range');
    if (typeof arm !== 'string' || !Object.hasOwn(arms, arm) || !decimal(schema) || !within(port, 65535)
      || !within(warmup, inputs.length)) fail(`bad job ${line}`);
    const pool = await arms[arm](port, schema);
    const latencies = new Float64Array(inputs.length), answers = new Array(inputs.length);
    await sendAll(inputs, pool, warmup, latencies, answers);
    const start = performance.now();
    await sendAll(inputs, pool, inputs.length, latencies, answers);
    const parts = [Float64Array.of(performance.now() - start), latencies, BigInt64Array.from(answers, BigInt)];
    writeFileSync(`${dir}/samples.bin`, Buffer.concat(parts.map((part) => new Uint8Array(part.buffer))));
    console.log('DONE');
    pool.close();
  }
}

if (process.argv[2] === 'serve' && process.argv.length === 3) await serve();
else if (process.argv[2] === 'drive' && process.argv.length === 4) await drive(process.argv[3]);
else fail('want the arguments "serve" or "drive <dir>"');
