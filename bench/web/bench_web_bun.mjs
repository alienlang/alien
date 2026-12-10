// bench/web/bench_web_bun.mjs -- Matched Bun (Bun.serve / Bun.listen, W=4 reusePort) baseline for W1, W3, W4, and W8a.
import net from 'node:net';

const mode = process.argv[2] || 'http';
const reqPort = parseInt(process.argv[3] || '0', 10);
const workers = parseInt(process.env.BENCH_WORKERS || '4', 10);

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

function reservePort(port) {
  return new Promise((resolve, reject) => {
    if (port !== 0) { resolve(port); return; }
    const probe = net.createServer();
    probe.on('error', reject);
    probe.listen(0, '127.0.0.1', () => {
      const p = probe.address().port;
      probe.close(() => resolve(p));
    });
  });
}

if (process.env.BUN_BENCH_WORKER !== '1') {
  const port = await reservePort(reqPort);
  const children = [];
  let readyCount = 0;
  let announced = false;

  const shutdown = () => {
    for (const c of children) {
      try { c.kill('SIGTERM'); } catch {}
    }
    process.exit(0);
  };
  process.on('SIGTERM', shutdown);
  process.on('SIGINT', shutdown);

  for (let i = 0; i < workers; i++) {
    const child = Bun.spawn([process.execPath, import.meta.path, mode, String(port)], {
      env: { ...process.env, BUN_BENCH_WORKER: '1', WORKER_PORT: String(port) },
      stdout: 'ignore',
      stderr: 'inherit',
      ipc(msg) {
        if (msg && msg.ready) {
          readyCount++;
          if (readyCount === workers && !announced) {
            announced = true;
            if (mode === 'alnr') console.log(`READY ${port} 1 1`);
            else console.log(`READY ${port}`);
          }
        }
      },
    });
    children.push(child);
  }
  await Promise.all(children.map((c) => c.exited));
} else {
  const port = parseInt(process.env.WORKER_PORT, 10);
  if (mode === 'alnr') {
    Bun.listen({
      hostname: '127.0.0.1',
      port,
      reusePort: true,
      socket: {
        open(socket) {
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
          socket.data = { buf: Buffer.alloc(0), resp };
        },
        data(socket, chunk) {
          const st = socket.data;
          const b = Buffer.from(chunk);
          st.buf = st.buf.length === 0 ? b : Buffer.concat([st.buf, b]);
          while (st.buf.length >= 16) {
            const plen = st.buf.readUInt32LE(12);
            if (plen < 42 || plen > 1048576) { socket.end(); return; }
            if (st.buf.length < 16 + plen) break;
            const sid = st.buf.readUInt32LE(8);
            const x = st.buf.readBigInt64LE(50);
            st.resp.writeUInt32LE(sid, 8);
            st.resp.writeBigInt64LE(x * 3n + 7n, 30);
            socket.write(Buffer.from(st.resp));
            st.buf = st.buf.subarray(16 + plen);
          }
        },
      },
    });
    process.send({ ready: true, port });
  } else {
    const kv = new Map();
    for (let i = 0; i < 10000; i++) kv.set(i, `val-${i}-tier${i & 7}`);

    const w1Headers = {
      'content-type': 'application/json; charset=utf-8',
      'x-content-type-options': 'nosniff',
      'x-frame-options': 'DENY',
    };
    const w4Headers = {
      'content-type': 'text/html; charset=utf-8',
      'x-content-type-options': 'nosniff',
    };
    const w8Headers = {
      'content-type': 'application/json; charset=utf-8',
    };

    Bun.serve({
      hostname: '127.0.0.1',
      port,
      reusePort: true,
      fetch(req) {
        const rawUrl = req.url;
        const pStart = rawUrl.indexOf('/', 8);
        const qIdx = rawUrl.indexOf('?', pStart);
        const path = qIdx >= 0 ? rawUrl.slice(pStart, qIdx) : rawUrl.slice(pStart);
        if (path.startsWith('/users/')) {
          const rest = path.slice(7);
          const s1 = rest.indexOf('/posts/');
          if (s1 > 0) {
            const idStr = rest.slice(0, s1);
            const slug = rest.slice(s1 + 7);
            let fmt = 'full';
            if (qIdx >= 0) {
              const q = rawUrl.slice(qIdx + 1);
              if (q.startsWith('fmt=')) fmt = q.slice(4);
            }
            return new Response(`{"id":${idStr},"slug":"${slug}","fmt":"${fmt}","ok":true}`, { headers: w1Headers });
          }
        } else if (path.startsWith('/table/')) {
          const pg = parseInt(path.slice(7), 10) || 0;
          let out = `<!doctype html><html><head><title>Page ${pg}</title></head><body><table><tbody>`;
          for (let i = 0; i < 100; i++) {
            const uid = pg * 100 + i;
            const name = `User <${uid}> & "quote" 'x'`;
            const u = (i & 7) === 0 ? 'java\tscript:alert(1)' : `https://example.com/u/${uid}`;
            out += `<tr><td>${uid}</td><td>${escHtml(name)}</td><td><a href="${escHtml(safeUrl(u))}">profile</a></td></tr>`;
          }
          out += '</tbody></table></body></html>';
          return new Response(out, { headers: w4Headers });
        } else if (path.startsWith('/kv/')) {
          const id = parseInt(path.slice(4), 10) || 0;
          const v = kv.get(id) ?? 'missing';
          return new Response(`{"k":${id},"v":"${v}"}`, { headers: w8Headers });
        }
        return new Response('Not Found', { status: 404 });
      },
    });
    process.send({ ready: true, port });
  }
}
