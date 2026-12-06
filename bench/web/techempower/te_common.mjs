// bench/web/techempower/te_common.mjs -- Shared data model for the Bun and Node.js TechEmpower-style arms.
//
// Slot 0 is a writer sequence lock. Slots 1..10000 hold the World's randomNumber column.
// Readers retry if a write intersects their snapshot; writers publish the complete batch together.

import { Worker } from 'node:worker_threads';

const WORLD_ROWS = 10000;

// Worker 1 selects the port; the other three bind the same address before reporting READY.
export function startWorkers(url) {
  const sab = seedWorld(new SharedArrayBuffer(4 * (WORLD_ROWS + 1)));
  let ready = 0;
  function spawn(port) {
    const worker = new Worker(new URL(url), { workerData: { sab, port } });
    worker.once('message', (actual) => {
      if (++ready === 1) for (let i = 1; i < 4; i++) spawn(actual);
      if (ready === 4) console.log(`READY ${actual}`);
    });
    worker.on('exit', (code) => {
      console.error(`HTTP worker exited (${code})`);
      process.exit(1);
    });
  }
  spawn(Number(process.argv[2] || '0'));
}

const FORTUNES = Object.freeze([
  { id: 1, message: 'fortune: No such file or directory' },
  { id: 2, message: "A computer scientist is someone who fixes things that aren't broken." },
  { id: 3, message: 'After enough decimal points, nobody gives a damn.' },
  { id: 4, message: 'A bad random number generator: 1, 1, 1, 1, 1, 4.33e+67, 1, 1, 1' },
  { id: 5, message: 'A computer program does what you tell it to do, not what you want it to do.' },
  { id: 6, message: 'Emacs is a nice operating system, but I prefer UNIX. \u2014 Tom Christaensen' },
  { id: 7, message: 'Any program that runs right is obsolete.' },
  { id: 8, message: 'A list is only as strong as its weakest link. \u2014 Donald Knuth' },
  { id: 9, message: 'Feature: A bug with seniority.' },
  { id: 10, message: 'Computers make very fast, very accurate mistakes.' },
  { id: 11, message: '<script>alert("This should not be displayed in a browser alert box.");</script>' },
  { id: 12, message: '\u30d5\u30ec\u30fc\u30e0\u30ef\u30fc\u30af\u306e\u30d9\u30f3\u30c1\u30de\u30fc\u30af' },
].map((f) => Object.freeze(f)));

function randomId() {
  return ((Math.random() * WORLD_ROWS) | 0) + 1;
}

// Seed rows 1..10000 with the same values used by the other arms.
function seedWorld(sab) {
  const a = new Int32Array(sab);
  for (let i = 1; i <= WORLD_ROWS; i++) a[i] = (i * 73) % WORLD_ROWS + 1;
  return sab;
}

export function sharedStore(sab) {
  const a = new Int32Array(sab);
  function sequence() {
    for (;;) {
      const version = Atomics.load(a, 0);
      if (!(version & 1)) return version;
      Atomics.wait(a, 0, version);
    }
  }
  function read(ids) {
    const rows = new Array(ids.length);
    for (;;) {
      const version = sequence();
      for (let i = 0; i < ids.length; i++) {
        const id = ids[i];
        rows[i] = { id, randomNumber: Atomics.load(a, id) };
      }
      if (Atomics.load(a, 0) === version) return rows;
    }
  }
  function update(ids) {
    let version;
    do {
      version = sequence();
    } while (Atomics.compareExchange(a, 0, version, version + 1) !== version);
    try {
      return ids.map((id) => {
        const row = { id, randomNumber: Atomics.load(a, id) };
        row.randomNumber = randomId();
        Atomics.store(a, id, row.randomNumber);
        return row;
      });
    } finally {
      Atomics.store(a, 0, version + 2);
      Atomics.notify(a, 0);
    }
  }
  return { read, update };
}

// Clamp the queries parameter to 1..500; a missing or non-numeric value counts as 1.
function clampQueries(v) {
  return v && /^\d+$/.test(v) ? Math.min(500, Math.max(1, Number(v))) : 1;
}

const ESC = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#x27;' };

function escapeHtml(s) {
  return s.replace(/[&<>"']/g, (c) => ESC[c]);
}

// Append the request-time fortune, sort by message and render the TechEmpower HTML document.
// JavaScript compares UTF-16 code units; every message is in the BMP, so this equals UTF-8 byte order.
function fortunesHtml(rows, esc) {
  rows.push({ id: 0, message: 'Additional fortune added at request time.' });
  rows.sort((x, y) => (x.message < y.message ? -1 : x.message > y.message ? 1 : 0));
  let out = '<!DOCTYPE html><html><head><title>Fortunes</title></head><body><table><tr><th>id</th><th>message</th></tr>';
  for (let i = 0; i < rows.length; i++) {
    out += '<tr><td>' + rows[i].id + '</td><td>' + esc(rows[i].message) + '</td></tr>';
  }
  return out + '</table></body></html>';
}

// Share application work between the two different HTTP adapters.
export function endpoint(db, method, target) {
  if (method !== 'GET') return [405, 'text/plain', 'Method Not Allowed'];
  const q = target.indexOf('?');
  const path = q < 0 ? target : target.slice(0, q);
  const json = (value) => [200, 'application/json', JSON.stringify(value)];
  switch (path) {
    case '/json': return json({ message: 'Hello, World!' });
    case '/db': return json(db.read([randomId()])[0]);
    case '/queries':
    case '/updates': {
      const n = clampQueries(q < 0 ? null : new URLSearchParams(target.slice(q + 1)).get('queries'));
      const ids = Array.from({ length: n }, randomId);
      return json(path === '/queries' ? db.read(ids) : db.update(ids));
    }
    case '/fortunes': return [200, 'text/html; charset=utf-8', fortunesHtml(FORTUNES.slice(), escapeHtml)];
    default: return [404, 'text/plain', 'Not Found'];
  }
}
