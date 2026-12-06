// bench/acr/proto_bench/bench_node.js -- Node.js standard-library arms of the ACR protocol suite.
//
// Servers (print "READY <port> <pid>", serve until SIGTERM or stdin EOF; one single-threaded event loop):
//   https <cert.pem> <key.pem>     node:https (TLS 1.3) HTTP/1.1 POST /echo
//   grpc-tls <cert.pem> <key.pem>  node:http2 createSecureServer (ALPN h2), gRPC-style unary echo
//   grpc-h2c                       node:http2 createServer (prior-knowledge h2c), same handler
//
// In-process workload (prints one RESULT line):
//   scale [n]   n live async tasks, each with its own Promise-backed mailbox, held at a barrier
//
// Zero npm packages. Run with the real interpreter (process.execPath), not a telemetry wrapper.
'use strict';

const fs = require('node:fs');
const https = require('node:https');
const http2 = require('node:http2');

function fail(msg) {
  process.stderr.write(`bench_node FAIL: ${msg}\n`);
  process.exit(1);
}

// Scheduler run time (ns, user plus system) summed over every live thread of this process.
function cpuNs() {
  let total = 0n;
  for (const tid of fs.readdirSync('/proc/self/task')) {
    try {
      const f = fs.readFileSync(`/proc/self/task/${tid}/schedstat`, 'utf8').split(' ');
      total += BigInt(f[0]);
    } catch (_) {
      // A thread that exited between the listing and the read contributes nothing.
    }
  }
  return total;
}

function vmHWMKb() {
  const m = /VmHWM:\s+(\d+)/.exec(fs.readFileSync('/proc/self/status', 'utf8'));
  return m ? Number(m[1]) : 0;
}

// ---------------------------------------------------------------------------
// Servers
// ---------------------------------------------------------------------------

function announce(server) {
  server.listen(0, '127.0.0.1', () => {
    process.stdout.write(`READY ${server.address().port} ${process.pid}\n`);
  });
  process.stdin.on('end', () => process.exit(0));
  process.stdin.resume();
}

function tlsOptions(args, alpn) {
  if (args.length < 2) fail('usage: <mode> <cert.pem> <key.pem>');
  return {
    cert: fs.readFileSync(args[0]),
    key: fs.readFileSync(args[1]),
    minVersion: 'TLSv1.3',
    maxVersion: 'TLSv1.3',
    ALPNProtocols: alpn,
  };
}

function cmdHTTPS(args) {
  const server = https.createServer(tlsOptions(args, ['http/1.1']), (req, res) => {
    if (req.method !== 'POST' || req.url !== '/echo') {
      res.writeHead(404, { 'Content-Type': 'text/plain' });
      res.end('not found');
      return;
    }
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => {
      const body = chunks.length === 1 ? chunks[0] : Buffer.concat(chunks);
      res.writeHead(200, { 'Content-Type': 'text/plain', 'Content-Length': body.length });
      res.end(body);
    });
  });
  server.keepAliveTimeout = 60000;
  announce(server);
}

// Parse one uncompressed gRPC frame whose Protobuf message has varint field 1; returns -1 if malformed.
function decodeGrpcID(buf) {
  if (buf.length < 7 || buf[0] !== 0 || buf.readUInt32BE(1) !== buf.length - 5 || buf[5] !== 0x08) return -1;
  let v = 0;
  let mul = 1;
  for (let i = 6; i < buf.length; i++) {
    const b = buf[i];
    v += (b & 0x7f) * mul;
    mul *= 128;
    if ((b & 0x80) === 0) return i === buf.length - 1 ? v : -1;
  }
  return -1;
}

function encodeGrpcID(id) {
  const msg = [0x08];
  let v = id;
  while (v >= 0x80) {
    msg.push((v % 128) | 0x80);
    v = Math.floor(v / 128);
  }
  msg.push(v);
  const out = Buffer.allocUnsafe(5 + msg.length);
  out[0] = 0;
  out.writeUInt32BE(msg.length, 1);
  for (let i = 0; i < msg.length; i++) out[5 + i] = msg[i];
  return out;
}

function onGrpcStream(stream, headers) {
  const ok = headers[':method'] === 'POST' && headers[':path'] === '/bench.Echo/Unary' &&
    String(headers['content-type'] || '').startsWith('application/grpc');
  const chunks = [];
  stream.on('data', (c) => chunks.push(c));
  stream.on('end', () => {
    const id = ok ? decodeGrpcID(chunks.length === 1 ? chunks[0] : Buffer.concat(chunks)) : -1;
    if (id < 0) {
      stream.respond({ ':status': 200, 'content-type': 'application/grpc', 'grpc-status': ok ? '3' : '12' },
        { endStream: true });
      return;
    }
    stream.respond({ ':status': 200, 'content-type': 'application/grpc' }, { waitForTrailers: true });
    stream.on('wantTrailers', () => stream.sendTrailers({ 'grpc-status': '0' }));
    stream.end(encodeGrpcID(id));
  });
  stream.on('error', () => {});
}

function cmdGrpc(args, secure) {
  const server = secure
    ? http2.createSecureServer({ ...tlsOptions(args, ['h2']), allowHTTP1: false })
    : http2.createServer();
  server.on('stream', onGrpcStream);
  server.on('sessionError', () => {});
  announce(server);
}

// ---------------------------------------------------------------------------
// Scale: n async tasks, each awaiting its own mailbox (the conc_bench Mailbox shape)
// ---------------------------------------------------------------------------

class Mailbox {
  constructor() {
    this.queue = [];
    this.waiter = null;
  }

  send(msg) {
    if (this.waiter !== null) {
      const resolve = this.waiter;
      this.waiter = null;
      resolve(msg);
    } else {
      this.queue.push(msg);
    }
  }

  recv() {
    if (this.queue.length > 0) return Promise.resolve(this.queue.shift());
    return new Promise((resolve) => {
      this.waiter = resolve;
    });
  }
}

// A shared mailbox that many senders target; receivers take messages in order.
class SharedBox {
  constructor() {
    this.queue = [];
    this.head = 0;
    this.waiters = [];
  }

  send(msg) {
    if (this.waiters.length > 0) {
      this.waiters.shift()(msg);
    } else {
      this.queue.push(msg);
    }
  }

  recv() {
    if (this.head < this.queue.length) {
      const msg = this.queue[this.head];
      this.queue[this.head++] = undefined;
      if (this.head === this.queue.length) {
        this.queue.length = 0;
        this.head = 0;
      }
      return Promise.resolve(msg);
    }
    return new Promise((resolve) => this.waiters.push(resolve));
  }
}

async function cmdScale(args) {
  const n = args.length > 0 ? Number(args[0]) : 100000;
  const cpu0 = cpuNs();
  const t0 = process.hrtime.bigint();
  const ready = new SharedBox();
  const results = new SharedBox();
  const boxes = new Array(n);
  for (let i = 0; i < n; i++) {
    const id = i + 1;
    const box = new Mailbox();
    boxes[i] = box;
    Promise.resolve().then(async () => {
      ready.send(1);
      const cmd = await box.recv();
      results.send(cmd === 1 ? id : -1);
    });
  }
  for (let i = 0; i < n; i++) await ready.recv();
  const t1 = process.hrtime.bigint();
  for (let i = 0; i < n; i++) boxes[i].send(1);
  let sum = 0;
  for (let i = 0; i < n; i++) {
    const id = await results.recv();
    if (id <= 0 || id > n) fail('scale: invalid worker ID');
    sum += id;
  }
  const t2 = process.hrtime.bigint();
  const cpu2 = cpuNs();
  if (sum !== (n * (n + 1)) / 2) fail('scale: checksum mismatch');
  process.stdout.write(`RESULT workload=scale n=${n} elapsed_ns=${t2 - t0} spawn_ns=${t1 - t0} ` +
    `barrier_sum_ns=${t2 - t1} vmhwm_kb=${vmHWMKb()} checksum=${sum} cpu_ns=${cpu2 - cpu0}\n`);
}

const [mode, ...rest] = process.argv.slice(2);
switch (mode) {
  case 'https': cmdHTTPS(rest); break;
  case 'grpc-tls': cmdGrpc(rest, true); break;
  case 'grpc-h2c': cmdGrpc(rest, false); break;
  case 'scale': cmdScale(rest).catch((e) => fail(String(e))); break;
  default: fail('usage: bench_node <https|grpc-tls|grpc-h2c|scale> [args...]');
}
