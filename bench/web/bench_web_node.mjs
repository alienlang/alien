// bench/web/bench_web_node.mjs -- Matched Node.js cluster (W=4) baseline for W1, W3, W4, and W8a
import cluster from 'node:cluster';
import http from 'node:http';
import net from 'node:net';

const mode = process.argv[2] || 'http';
const reqPort = parseInt(process.argv[3] || '0', 10);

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

if (cluster.isPrimary) {
  let announced = false;
  let boundPort = reqPort;
  const startWorkers = (p) => {
    for (let i = 0; i < 4; i++) {
      const w = cluster.fork({ WORKER_PORT: String(p) });
      w.on('message', (msg) => {
        if (msg && msg.ready && !announced) {
          announced = true;
          if (mode === 'alnr') console.log(`READY ${msg.port} 1 1`);
          else console.log(`READY ${msg.port}`);
        }
      });
    }
  };
  if (boundPort === 0) {
    // Reserve an ephemeral port cleanly before forking 4 cluster workers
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
  if (mode === 'alnr') {
    const srv = net.createServer((sock) => {
      let buf = Buffer.alloc(0);
      const resp = Buffer.alloc(38);
      resp.write('ALNR', 0, 'ascii');
      resp[4] = 1;
      resp[5] = 2;
      resp.writeUInt16LE(1, 6);
      resp.writeUInt32LE(22, 12);
      resp.writeUInt32LE(1, 16);
      resp.writeUInt32LE(65536, 20);
      resp.writeUInt16LE(0, 24);
      resp.writeUInt32LE(8, 26);
      sock.on('data', (chunk) => {
        buf = buf.length === 0 ? chunk : Buffer.concat([buf, chunk]);
        while (buf.length >= 16) {
          const plen = buf.readUInt32LE(12);
          if (plen < 42 || plen > 1048576) { sock.destroy(); return; }
          if (buf.length < 16 + plen) break;
          const sid = buf.readUInt32LE(8);
          const x = buf.readBigInt64LE(50);
          resp.writeUInt32LE(sid, 8);
          resp.writeBigInt64LE(x * 3n + 7n, 30);
          sock.write(Buffer.from(resp));
          buf = buf.subarray(16 + plen);
        }
      });
    });
    srv.listen(port, '127.0.0.1', () => process.send({ ready: true, port }));
  } else {
    const kv = new Map();
    for (let i = 0; i < 10000; i++) kv.set(i, `val-${i}-tier${i & 7}`);
    const srv = http.createServer((req, res) => {
      const url = req.url || '/';
      const qIdx = url.indexOf('?');
      const path = qIdx >= 0 ? url.slice(0, qIdx) : url;
      if (path.startsWith('/users/')) {
        const rest = path.slice(7);
        const s1 = rest.indexOf('/posts/');
        if (s1 > 0) {
          const idStr = rest.slice(0, s1);
          const slug = rest.slice(s1 + 7);
          let fmt = 'full';
          if (qIdx >= 0) {
            const q = url.slice(qIdx + 1);
            if (q.startsWith('fmt=')) fmt = q.slice(4);
          }
          const body = `{"id":${idStr},"slug":"${slug}","fmt":"${fmt}","ok":true}`;
          res.writeHead(200, {
            'content-type': 'application/json; charset=utf-8',
            'x-content-type-options': 'nosniff',
            'x-frame-options': 'DENY',
            'content-length': Buffer.byteLength(body),
          });
          res.end(body);
          return;
        }
      } else if (path.startsWith('/table/')) {
        const pg = parseInt(path.slice(7), 10) || 0;
        let out = `<!doctype html><html><head><title>Page ${pg}</title></head><body><table><tbody>`;
        for (let i = 0; i < 100; i++) {
          const uid = pg * 100 + i;
          const name = `User <${uid}> & "quote" 'x'`;
          const rawUrl = (i & 7) === 0 ? 'java\tscript:alert(1)' : `https://example.com/u/${uid}`;
          out += `<tr><td>${uid}</td><td>${escHtml(name)}</td><td><a href="${escHtml(safeUrl(rawUrl))}">profile</a></td></tr>`;
        }
        out += '</tbody></table></body></html>';
        res.writeHead(200, {
          'content-type': 'text/html; charset=utf-8',
          'x-content-type-options': 'nosniff',
          'content-length': Buffer.byteLength(out),
        });
        res.end(out);
        return;
      } else if (path.startsWith('/kv/')) {
        const id = parseInt(path.slice(4), 10) || 0;
        const v = kv.get(id) ?? 'missing';
        const body = `{"k":${id},"v":"${v}"}`;
        res.writeHead(200, {
          'content-type': 'application/json; charset=utf-8',
          'content-length': Buffer.byteLength(body),
        });
        res.end(body);
        return;
      }
      res.writeHead(404);
      res.end('Not Found');
    });
    srv.listen(port, '127.0.0.1', () => process.send({ ready: true, port }));
  }
}
