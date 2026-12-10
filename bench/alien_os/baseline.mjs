// Node comparison baseline: node baseline.mjs MODE N
import { once } from 'node:events';
import { isMainThread, MessageChannel, parentPort, Worker, workerData } from 'node:worker_threads';

const workers = 4;
const window = 64;
const now = process.hrtime.bigint;

// Warm a request/reply on the transferred port itself, not the worker's
// separate control channel, so startup is excluded from both timed modes.
async function startWorker(increment) {
  const { port1, port2 } = new MessageChannel();
  const worker = new Worker(new URL(import.meta.url), {
    workerData: { port: port2, increment },
    transferList: [port2],
  });
  const ready = once(port1, 'message');
  port1.postMessage(0);
  const [reply] = await ready;
  if (reply !== increment) throw new Error('worker readiness mismatch');
  return { worker, port: port1 };
}

async function stopWorker({ worker, port }) {
  port.close();
  await worker.terminate();
}

async function ping(n) {
  const w = await startWorker(1);
  let remaining = n;
  const result = await new Promise((resolve) => {
    let start;
    if (n !== 0) {
      w.port.on('message', (token) => {
        if (--remaining === 0) resolve([now() - start, BigInt(token)]);
        else w.port.postMessage(token);
      });
    }
    start = now();
    if (n === 0) resolve([now() - start, 0n]);
    else w.port.postMessage(0);
  });
  await stopWorker(w);
  return result;
}

async function fanout(n) {
  const pool = await Promise.all(Array.from({ length: workers }, () => startWorker(0)));
  let missing = 0;
  let waveSum = 0;
  let drain;
  for (const { port } of pool) {
    port.on('message', (token) => {
      waveSum += token;
      if (--missing === 0) drain();
    });
  }
  async function wave(first, count) {
    waveSum = 0;
    missing = count;
    await new Promise((resolve) => {
      drain = resolve;
      // Handlers run only after this synchronous send loop finishes.
      for (let i = 0; i < count; i++) pool[i % workers].port.postMessage(first + i);
    });
    return waveSum;
  }
  const waveSize = workers * window;
  if (await wave(1, waveSize) !== waveSize * (waveSize + 1) / 2) {
    throw new Error('fanout warm-up mismatch');
  }
  let sum = 0n;
  const start = now();
  for (let sent = 0; sent < n;) {
    const count = Math.min(n - sent, waveSize);
    // A wave sum is an exact Number even at the largest accepted token.
    sum += BigInt(await wave(sent + 1, count));
    sent += count;
  }
  const elapsed = now() - start;
  await Promise.all(pool.map(stopWorker));
  return [elapsed, sum];
}

const READY = 0;
const CRASH = 1;
const STOP = 2;

async function startRecoveryWorker() {
  const worker = new Worker(new URL(import.meta.url), { workerData: { recovery: true } });
  let problem;
  worker.on('error', (err) => { problem = err; });
  const exited = new Promise((resolve) => worker.once('exit', resolve));
  const [response] = await Promise.race([
    once(worker, 'message'),
    exited.then(() => { throw new Error('worker exited before readiness'); }),
  ]);
  if (response !== READY) throw new Error('recovery worker readiness mismatch');
  return { worker, exited, getError: () => problem };
}

async function finishRecoveryWorker({ worker, exited, getError }, crash) {
  worker.postMessage(crash ? CRASH : STOP);
  const code = await exited;
  const issue = getError();
  if (code !== (crash ? 1 : 0) || (crash ? issue?.message !== 'benchmark worker crash' : issue)) {
    throw new Error('unexpected recovery worker status', { cause: issue });
  }
}

async function recover(n) {
  let worker = await startRecoveryWorker();
  await finishRecoveryWorker(worker, true);
  worker = await startRecoveryWorker();
  let completed = 0;
  const start = now();
  for (let i = 0; i < n; i++) {
    await finishRecoveryWorker(worker, true);
    worker = await startRecoveryWorker();
    // Count only the verified exception/exit and successful replacement handshake.
    completed++;
  }
  const elapsed = now() - start;
  await finishRecoveryWorker(worker, false);
  return [elapsed, BigInt(completed)];
}

async function main() {
  const [, , mode, input] = process.argv;
  const n = Number(input);
  if (process.argv.length !== 4 || !/^[0-9]+$/.test(input) || !Number.isInteger(n) || n > 2147483647) {
    throw new Error('usage: baseline.mjs MODE N (0 <= N <= 2147483647)');
  }
  let result;
  let expected = BigInt(n);
  switch (mode) {
    case 'ping': result = await ping(n); break;
    case 'fanout':
      result = await fanout(n);
      expected = expected * (expected + 1n) / 2n;
      break;
    case 'recover': result = await recover(n); break;
    default: throw new Error('unknown mode: expected ping, fanout or recover');
  }
  const [elapsed, checksum] = result;
  if (checksum !== expected) throw new Error('checksum mismatch');
  process.stdout.write(`${elapsed} ${checksum}\n`);
}

if (isMainThread) {
  await main();
} else if (workerData.recovery) {
  parentPort.on('message', (command) => {
    if (command === CRASH) throw new Error('benchmark worker crash');
    if (command === STOP) process.exit(0);
    throw new Error('unexpected recovery command');
  });
  parentPort.postMessage(READY);
} else {
  const { port, increment } = workerData;
  port.on('message', (token) => port.postMessage(token + increment));
}
