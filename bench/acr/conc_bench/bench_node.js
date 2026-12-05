'use strict';
// bench/acr/conc_bench/bench_node.js -- Multi-language concurrency & HTTP benchmark (Node.js stdlib)
// Zero external packages: uses only Node.js built-ins (node:cluster, node:http).

const cluster = require('node:cluster');
const http = require('node:http');

const BENCH_PAYLOAD = Buffer.from('{"ok":true,"service":"conc_bench"}');
const RESP_200_HEADERS = {
  'Content-Type': 'application/json',
  'Content-Length': BENCH_PAYLOAD.length,
};
const RESP_404_BODY = Buffer.from('Not Found');
const RESP_404_HEADERS = {
  'Content-Type': 'text/plain',
  'Content-Length': RESP_404_BODY.length,
};
const RESP_405_HEADERS = {
  'Content-Length': 0,
};

function parsePosOr(args, idx, fallback) {
  if (args.length <= idx) return fallback;
  const s = args[idx];
  if (!/^\d+$/.test(s)) return fallback;
  const v = Number(s);
  return Number.isSafeInteger(v) && v > 0 ? v : fallback;
}

function parseNonNegOr(args, idx, fallback) {
  if (args.length <= idx) return fallback;
  const s = args[idx];
  if (!/^\d+$/.test(s)) return fallback;
  const v = Number(s);
  return Number.isSafeInteger(v) && v >= 0 ? v : fallback;
}

function parseEnvWorkers(fallback) {
  const raw = process.env.WORKERS;
  if (!raw || !/^\d+$/.test(raw)) return fallback;
  const v = Number(raw);
  return Number.isSafeInteger(v) && v > 0 ? v : fallback;
}

// Asynchronous FIFO actor mailbox backed by Promises.
// Every recv() yields asynchronously via the microtask queue; when empty, it
// suspends the awaiting async actor until a peer delivers a message via send().
class Mailbox {
  constructor() {
    this.queue = [];
    this.head = 0;
    this.waiters = [];
    this.wHead = 0;
  }

  send(msg) {
    if (this.wHead < this.waiters.length) {
      const resolve = this.waiters[this.wHead];
      this.waiters[this.wHead] = undefined;
      this.wHead++;
      if (this.wHead === this.waiters.length) {
        this.waiters.length = 0;
        this.wHead = 0;
      } else if (this.wHead > 1024 && this.wHead * 2 >= this.waiters.length) {
        this.waiters = this.waiters.slice(this.wHead);
        this.wHead = 0;
      }
      resolve(msg);
      return;
    }
    this.queue.push(msg);
  }

  recv() {
    if (this.head < this.queue.length) {
      const msg = this.queue[this.head];
      this.queue[this.head] = undefined;
      this.head++;
      if (this.head === this.queue.length) {
        this.queue.length = 0;
        this.head = 0;
      } else if (this.head > 1024 && this.head * 2 >= this.queue.length) {
        this.queue = this.queue.slice(this.head);
        this.head = 0;
      }
      return Promise.resolve(msg);
    }
    return new Promise((resolve) => {
      this.waiters.push(resolve);
    });
  }
}

// Schedule an async actor on the V8 microtask queue so its body never executes
// synchronously inside the spawner's loop.
function spawnActor(fn) {
  return Promise.resolve().then(fn);
}

// ---------------------------------------------------------------------------
// Workload 1: pingpong [rounds]
// ---------------------------------------------------------------------------
async function cmdPingPong(args) {
  const rounds = parsePosOr(args, 1, 100000);
  const hops = rounds * 2;

  const toPong = new Mailbox();
  const toPing = new Mailbox();
  const ready = new Mailbox();

  const pongDone = spawnActor(async () => {
    ready.send(1);
    for (let i = 0; i < rounds; i++) {
      const tok = await toPong.recv();
      toPing.send(tok + 1);
    }
  });

  await ready.recv();
  const t0 = process.hrtime.bigint();
  let tok = 0;
  for (let i = 0; i < rounds; i++) {
    toPong.send(tok);
    const rep = await toPing.recv();
    if (rep !== tok + 1) {
      console.error(`bench_node pingpong FAIL: expected ${tok + 1} got ${rep}`);
      process.exit(1);
    }
    tok = rep;
  }
  const t1 = process.hrtime.bigint();
  await pongDone;

  const dtNs = Math.max(1, Number(t1 - t0));
  if (tok !== rounds) {
    console.error(`bench_node pingpong FAIL: checksum ${tok} != ${rounds}`);
    process.exit(1);
  }
  console.log(
    `RESULT workload=pingpong rounds=${rounds} hops=${hops} elapsed_ns=${dtNs} ` +
      `elapsed_ms=${(dtNs / 1e6).toFixed(2)} ns_per_hop=${(dtNs / hops).toFixed(2)} checksum=${tok}`
  );
}

// ---------------------------------------------------------------------------
// Workload 2: ring [N] [M]
// ---------------------------------------------------------------------------
async function cmdRing(args) {
  const n = parsePosOr(args, 1, 1000);
  const m = parsePosOr(args, 2, 100);
  const hops = n * m;

  const tStart = process.hrtime.bigint();
  const boxes = new Array(n);
  for (let i = 0; i < n; i++) {
    boxes[i] = new Mailbox();
  }

  const nodes = new Array(n - 1);
  for (let i = 1; i < n; i++) {
    const inBox = boxes[i];
    const outBox = boxes[(i + 1) % n];
    nodes[i - 1] = spawnActor(async () => {
      // Readiness sync pass
      const initTok = await inBox.recv();
      outBox.send(initTok);
      for (let r = 0; r < m; r++) {
        const v = await inBox.recv();
        outBox.send(v + 1);
      }
    });
  }

  // Readiness sync pass around the ring
  boxes[1].send(0);
  const syncGot = await boxes[0].recv();
  if (syncGot !== 0) {
    console.error(`bench_node ring FAIL: sync expected 0 got ${syncGot}`);
    process.exit(1);
  }

  const t0 = process.hrtime.bigint();
  let tok = 0;
  for (let r = 0; r < m; r++) {
    boxes[1].send(tok + 1);
    tok = await boxes[0].recv();
  }
  const t1 = process.hrtime.bigint();
  await Promise.all(nodes);

  const dtNs = Math.max(1, Number(t1 - t0));
  const totNs = Math.max(1, Number(t1 - tStart));
  if (tok !== hops) {
    console.error(`bench_node ring FAIL: checksum ${tok} != ${hops}`);
    process.exit(1);
  }
  console.log(
    `RESULT workload=ring n=${n} m=${m} hops=${hops} elapsed_ns=${dtNs} ` +
      `elapsed_ms=${(dtNs / 1e6).toFixed(2)} total_ms=${(totNs / 1e6).toFixed(2)} ` +
      `ns_per_hop=${(dtNs / hops).toFixed(2)} checksum=${tok}`
  );
}

// ---------------------------------------------------------------------------
// Workload 3: fanout [N]
// ---------------------------------------------------------------------------
async function cmdFanout(args) {
  const n = parsePosOr(args, 1, 50000);
  const expected = (BigInt(n) * BigInt(n + 1)) / 2n;

  const t0 = process.hrtime.bigint();
  const readyBox = new Mailbox();
  const resBox = new Mailbox();
  const goBoxes = new Array(n);
  const workers = new Array(n);

  for (let i = 0; i < n; i++) {
    const id = i + 1;
    const goBox = new Mailbox();
    goBoxes[i] = goBox;
    workers[i] = spawnActor(async () => {
      readyBox.send(1);
      const cmd = await goBox.recv();
      resBox.send(cmd === 1 ? id : -1);
    });
  }

  for (let i = 0; i < n; i++) {
    await readyBox.recv();
  }
  // All N async actors are simultaneously live and suspended at their goBox barrier.
  for (let i = 0; i < n; i++) {
    goBoxes[i].send(1);
  }

  let sum = 0n;
  for (let i = 0; i < n; i++) {
    const id = await resBox.recv();
    if (id <= 0) {
      console.error(`bench_node fanout FAIL: bad id reply ${id}`);
      process.exit(1);
    }
    sum += BigInt(id);
  }
  await Promise.all(workers);
  const t1 = process.hrtime.bigint();

  const dtNs = Math.max(1, Number(t1 - t0));
  if (sum !== expected) {
    console.error(`bench_node fanout FAIL: checksum ${sum} != ${expected}`);
    process.exit(1);
  }
  console.log(
    `RESULT workload=fanout n=${n} elapsed_ns=${dtNs} elapsed_ms=${(dtNs / 1e6).toFixed(2)} checksum=${sum}`
  );
}

// ---------------------------------------------------------------------------
// Workload 4: churn [N] [batch]
// ---------------------------------------------------------------------------
async function cmdChurn(args) {
  const n = parsePosOr(args, 1, 10000);
  const batch = parsePosOr(args, 2, 64);
  const expected = (3n * BigInt(n) * BigInt(n - 1)) / 2n + 7n * BigInt(n);

  const t0 = process.hrtime.bigint();
  const resBox = new Mailbox();
  let acc = 0n;

  for (let done = 0; done < n; ) {
    const k = Math.min(batch, n - done);
    const wave = new Array(k);
    for (let j = 0; j < k; j++) {
      const id = done + j;
      wave[j] = spawnActor(async () => {
        resBox.send(3 * id + 7);
      });
    }
    for (let j = 0; j < k; j++) {
      const val = await resBox.recv();
      acc += BigInt(val);
    }
    await Promise.all(wave);
    done += k;
  }
  const t1 = process.hrtime.bigint();

  const dtNs = Math.max(1, Number(t1 - t0));
  if (acc !== expected) {
    console.error(`bench_node churn FAIL: checksum ${acc} != ${expected}`);
    process.exit(1);
  }
  console.log(
    `RESULT workload=churn n=${n} batch=${batch} elapsed_ns=${dtNs} ` +
      `elapsed_ms=${(dtNs / 1e6).toFixed(2)} us_per_actor=${(dtNs / (n * 1000)).toFixed(2)} checksum=${acc}`
  );
}

// ---------------------------------------------------------------------------
// Workload 5: http_server [port] [workers]
// ---------------------------------------------------------------------------
function createBenchHttpServer() {
  const srv = http.createServer({ noDelay: true }, (req, res) => {
    if (req.url === '/bench') {
      if (req.method !== 'GET') {
        res.writeHead(405, RESP_405_HEADERS);
        res.end();
        return;
      }
      res.writeHead(200, RESP_200_HEADERS);
      res.end(BENCH_PAYLOAD);
      return;
    }
    res.writeHead(404, RESP_404_HEADERS);
    res.end(RESP_404_BODY);
  });
  srv.keepAliveTimeout = 15000;
  srv.headersTimeout = 15000;
  srv.requestTimeout = 15000;
  srv.maxRequestsPerSocket = 0;
  return srv;
}

function cmdHTTPServer(args) {
  const port = parseNonNegOr(args, 1, 0);
  const workers = parsePosOr(args, 2, parseEnvWorkers(4));

  if (workers <= 1) {
    const srv = createBenchHttpServer();
    const shutdown = () => {
      srv.close(() => process.exit(0));
      setTimeout(() => process.exit(0), 500).unref();
    };
    process.on('SIGTERM', shutdown);
    process.on('SIGINT', shutdown);
    srv.on('error', (err) => {
      console.error(`bench_node http_server error: ${err.message}`);
      process.exit(1);
    });
    srv.listen(port, '127.0.0.1', () => {
      const addr = srv.address();
      process.stdout.write(`READY ${addr.port}\n`);
    });
    return;
  }

  if (cluster.isPrimary) {
    cluster.schedulingPolicy = cluster.SCHED_RR;
    let shuttingDown = false;
    let readyPrinted = false;
    const boundPorts = new Set();
    let listeningCount = 0;

    const shutdown = () => {
      if (shuttingDown) return;
      shuttingDown = true;
      const list = Object.values(cluster.workers || {});
      if (list.length === 0) {
        process.exit(0);
      }
      let remaining = list.length;
      const fallback = setTimeout(() => process.exit(0), 2000);
      fallback.unref();
      for (const w of list) {
        w.once('exit', () => {
          remaining--;
          if (remaining <= 0) process.exit(0);
        });
        try {
          w.process.kill('SIGTERM');
        } catch {
          remaining--;
          if (remaining <= 0) process.exit(0);
        }
      }
    };

    process.on('SIGTERM', shutdown);
    process.on('SIGINT', shutdown);

    cluster.on('listening', (_worker, address) => {
      boundPorts.add(address.port);
      listeningCount++;
      if (!readyPrinted && listeningCount === workers) {
        if (boundPorts.size !== 1) {
          console.error(`bench_node http_server FAIL: workers bound distinct ports: ${[...boundPorts].join(',')}`);
          shutdown();
          process.exit(1);
        }
        readyPrinted = true;
        process.stdout.write(`READY ${address.port}\n`);
      }
    });

    cluster.on('exit', (_worker, code, signal) => {
      if (!shuttingDown) {
        console.error(`bench_node http_server FAIL: worker exited unexpectedly (code=${code}, signal=${signal})`);
        shutdown();
        process.exit(1);
      }
    });

    for (let i = 0; i < workers; i++) {
      cluster.fork();
    }
  } else {
    const srv = createBenchHttpServer();
    process.on('SIGTERM', () => process.exit(0));
    process.on('SIGINT', () => process.exit(0));
    srv.on('error', (err) => {
      console.error(`bench_node http_server worker error: ${err.message}`);
      process.exit(1);
    });
    srv.listen(port, '127.0.0.1');
  }
}

async function main() {
  const args = process.argv.slice(2);
  if (args.length < 1) {
    console.error('Usage: bench_node.js <pingpong|ring|fanout|churn|http_server> [args...]');
    process.exit(2);
  }
  switch (args[0]) {
    case 'pingpong':
      await cmdPingPong(args);
      break;
    case 'ring':
      await cmdRing(args);
      break;
    case 'fanout':
      await cmdFanout(args);
      break;
    case 'churn':
      await cmdChurn(args);
      break;
    case 'http_server':
      cmdHTTPServer(args);
      break;
    default:
      console.error('Usage: bench_node.js <pingpong|ring|fanout|churn|http_server> [args...]');
      process.exit(2);
  }
}

main().catch((err) => {
  console.error(`bench_node FAIL: ${err && err.stack ? err.stack : err}`);
  process.exit(1);
});
