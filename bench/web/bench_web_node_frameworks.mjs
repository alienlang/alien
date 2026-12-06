// bench/web/bench_web_node_frameworks.mjs -- Matched Node.js cluster (W=4) baselines for Fastify and Express (W1, W4, W8a).
import cluster from 'node:cluster';
import { createRequire } from 'node:module';
import net from 'node:net';

const require = createRequire(import.meta.url);

let framework = 'fastify';
let reqPort = 0;
let workers = 4;

for (const arg of process.argv.slice(2)) {
  if (arg.startsWith('--framework=')) framework = arg.slice('--framework='.length);
  else if (arg.startsWith('--port=')) reqPort = parseInt(arg.slice('--port='.length), 10) || 0;
  else if (arg.startsWith('--workers=')) workers = parseInt(arg.slice('--workers='.length), 10) || 4;
}

function escHtml(s) {
  return s.replace(/[&<>"']/g, (c) =>
    c === '&' ? '&amp;' : c === '<' ? '&lt;' : c === '>' ? '&gt;' : c === '"' ? '&quot;' : '&#x27;');
}

function safeUrl(u) {
  if (!u) return '#blocked-url';
  for (let i = 0; i < u.length; i++) {
    const b = u.charCodeAt(i);
    if (b <= 31 || b === 127 || b === 92) return '#blocked-url';
  }
  if (u.startsWith('//')) return '#blocked-url';
  const lu = u.toLowerCase();
  if (lu.startsWith('http://') || lu.startsWith('https://') || lu.startsWith('mailto:') ||
      u.startsWith('/') || u.startsWith('./') || u.startsWith('../') || u.startsWith('#') || u.startsWith('?')) {
    return u;
  }
  return '#blocked-url';
}

function renderW4Html(pg) {
  let out = `<!doctype html><html><head><title>Page ${pg}</title></head><body><table><tbody>`;
  for (let i = 0; i < 100; i++) {
    const uid = pg * 100 + i;
    const name = `User <${uid}> & "quote" 'x'`;
    const rawUrl = (i & 7) === 0 ? 'java\tscript:alert(1)' : `https://example.com/u/${uid}`;
    out += `<tr><td>${uid}</td><td>${escHtml(name)}</td><td><a href="${escHtml(safeUrl(rawUrl))}">profile</a></td></tr>`;
  }
  out += '</tbody></table></body></html>';
  return out;
}

if (cluster.isPrimary) {
  let readyCount = 0;
  let announced = false;
  let boundPort = reqPort;

  const startWorkers = (p) => {
    for (let i = 0; i < workers; i++) {
      const w = cluster.fork({ WORKER_PORT: String(p), BENCH_FRAMEWORK: framework });
      w.on('message', (msg) => {
        if (msg && msg.ready) {
          readyCount++;
          if (readyCount === workers && !announced) {
            announced = true;
            console.log(`READY ${msg.port}`);
          }
        }
      });
    }
  };

  if (boundPort === 0) {
    const probe = net.createServer();
    probe.listen(0, '127.0.0.1', () => {
      boundPort = probe.address().port;
      probe.close(() => startWorkers(boundPort));
    });
  } else {
    startWorkers(boundPort);
  }
} else {
  const port = parseInt(process.env.WORKER_PORT, 10);
  const fw = process.env.BENCH_FRAMEWORK || framework;
  const kv = new Map();
  for (let i = 0; i < 10000; i++) kv.set(i, `val-${i}-tier${i & 7}`);

  if (fw === 'fastify') {
    const Fastify = require('fastify');
    const app = Fastify({ logger: false });

    app.get('/users/:id/posts/:slug', (req, reply) => {
      const idStr = req.params.id;
      if (!/^\d+$/.test(idStr)) {
        reply.code(404).send('Not Found');
        return;
      }
      const slug = req.params.slug;
      const fmt = (req.query && req.query.fmt) ? String(req.query.fmt) : 'full';
      reply
        .header('content-type', 'application/json; charset=utf-8')
        .header('x-content-type-options', 'nosniff')
        .header('x-frame-options', 'DENY')
        .send(`{"id":${idStr},"slug":"${slug}","fmt":"${fmt}","ok":true}`);
    });

    app.get('/table/:page', (req, reply) => {
      const pgStr = req.params.page;
      if (!/^\d+$/.test(pgStr)) {
        reply.code(404).send('Not Found');
        return;
      }
      reply
        .header('content-type', 'text/html; charset=utf-8')
        .header('x-content-type-options', 'nosniff')
        .send(renderW4Html(parseInt(pgStr, 10)));
    });

    app.get('/kv/:id', (req, reply) => {
      const idStr = req.params.id;
      if (!/^\d+$/.test(idStr)) {
        reply.code(404).send('Not Found');
        return;
      }
      const id = parseInt(idStr, 10);
      const v = kv.get(id) ?? 'missing';
      reply
        .header('content-type', 'application/json; charset=utf-8')
        .send(`{"k":${id},"v":"${v}"}`);
    });

    app.listen({ port, host: '127.0.0.1' }, (err) => {
      if (err) { console.error(err); process.exit(1); }
      process.send({ ready: true, port });
    });
  } else if (fw === 'express') {
    const express = require('express');
    const app = express();
    app.disable('x-powered-by');
    app.disable('etag');

    app.get('/users/:id/posts/:slug', (req, res) => {
      const idStr = req.params.id;
      if (!/^\d+$/.test(idStr)) {
        res.status(404).send('Not Found');
        return;
      }
      const slug = req.params.slug;
      const fmt = (req.query && req.query.fmt) ? String(req.query.fmt) : 'full';
      res.set('Content-Type', 'application/json; charset=utf-8');
      res.set('X-Content-Type-Options', 'nosniff');
      res.set('X-Frame-Options', 'DENY');
      res.send(`{"id":${idStr},"slug":"${slug}","fmt":"${fmt}","ok":true}`);
    });

    app.get('/table/:page', (req, res) => {
      const pgStr = req.params.page;
      if (!/^\d+$/.test(pgStr)) {
        res.status(404).send('Not Found');
        return;
      }
      res.set('Content-Type', 'text/html; charset=utf-8');
      res.set('X-Content-Type-Options', 'nosniff');
      res.send(renderW4Html(parseInt(pgStr, 10)));
    });

    app.get('/kv/:id', (req, res) => {
      const idStr = req.params.id;
      if (!/^\d+$/.test(idStr)) {
        res.status(404).send('Not Found');
        return;
      }
      const id = parseInt(idStr, 10);
      const v = kv.get(id) ?? 'missing';
      res.set('Content-Type', 'application/json; charset=utf-8');
      res.send(`{"k":${id},"v":"${v}"}`);
    });

    app.listen(port, '127.0.0.1', () => {
      process.send({ ready: true, port });
    });
  } else {
    console.error(`Unknown framework: ${fw}`);
    process.exit(2);
  }
}
