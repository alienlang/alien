// bench/web/mvc/mvc_js_core.mjs -- Shared matched Multi-User Board MVC core for Node.js and Bun (4 SO_REUSEPORT workers).
import crypto from 'node:crypto';
import { Worker } from 'node:worker_threads';

const AUTHORS = ['Alice', 'Bob', 'Carol', 'Dave', 'Eve'];
const ESC_MAP = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#x27;' };

export function escapeHtml(s) {
  return String(s).replace(/[&<>"']/g, (c) => ESC_MAP[c]);
}

export function seedData() {
  const posts = [];
  const comments = new Map();
  let cid = 1;
  for (let i = 1; i <= 50; i++) {
    const title = i % 5 === 0
      ? `Post ${i} <script>alert(1)</script> & "quote"`
      : `Board Post ${i} - AlienMVC benchmark`;
    posts.push({
      id: i,
      title,
      body: `Body of post ${i} with <tag> & "text".`,
      'author-id': 1 + ((i - 1) % 5),
      internalNote: `secret-internal-${i}`,
      'created-at': 1700000000 + i * 60,
    });
    const cs = [];
    for (let c = 1; c <= 2; c++) {
      cs.push({
        id: cid++,
        postId: i,
        author: AUTHORS[(i + c - 2) % 5],
        body: `Comment ${c} on post ${i} <b>ok</b>`,
      });
    }
    comments.set(i, cs);
  }
  return { posts, comments };
}

function b64uEncode(buf) {
  return Buffer.from(buf).toString('base64url');
}

function b64uDecode(str) {
  return Buffer.from(str, 'base64url');
}

export function signJWT(jwtKey, now) {
  const hdr = b64uEncode(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const pay = b64uEncode(JSON.stringify({
    iss: 'mvc-bench', aud: 'mvc-api', sub: 'bench-user', iat: now, exp: now + 3600,
  }));
  const inp = `${hdr}.${pay}`;
  const sig = crypto.createHmac('sha256', jwtKey).update(inp).digest('base64url');
  return `${inp}.${sig}`;
}

export function startMvcWorkers(workerUrl) {
  const aeadKey = crypto.randomBytes(32);
  const csrfKey = crypto.randomBytes(32);
  const jwtKey = crypto.randomBytes(32);
  const seeded = seedData();
  const postById = new Map(seeded.posts.map((p) => [p.id, p]));
  let nextId = 51;
  let ready = 0;
  const workers = [];

  function spawn(port) {
    const w = new Worker(new URL(workerUrl), {
      workerData: { port, aeadKey, csrfKey, jwtKey },
    });
    workers.push(w);
    w.on('message', (msg) => {
      if (msg.type === 'ready') {
        if (++ready === 1) {
          for (let i = 1; i < 4; i++) spawn(msg.port);
        }
        if (ready === 4) {
          const tok = signJWT(jwtKey, Math.floor(Date.now() / 1000));
          console.log(`TOKEN ${tok}`);
          console.log(`READY ${msg.port}`);
        }
      } else if (msg.type === 'create') {
        const post = {
          id: nextId++,
          title: msg.title,
          body: msg.body,
          'author-id': msg.authorId,
          internalNote: 'staff-only',
          'created-at': msg.now,
        };
        postById.set(post.id, post);
        w.postMessage({ type: 'created', reqId: msg.reqId, post });
        for (const other of workers) {
          if (other !== w) other.postMessage({ type: 'sync', post });
        }
      } else if (msg.type === 'get') {
        w.postMessage({ type: 'got', reqId: msg.reqId, post: postById.get(msg.id) || null });
      }
    });
    w.on('exit', (code) => {
      console.error(`HTTP worker exited (${code})`);
      process.exit(1);
    });
  }
  spawn(Number(process.argv[2] || '0'));
}

export function createMvcApp(workerData, parentPort, actualPort) {
  const aeadKey = Buffer.from(workerData.aeadKey);
  const csrfKey = Buffer.from(workerData.csrfKey);
  const jwtKey = Buffer.from(workerData.jwtKey);
  const host = `127.0.0.1:${actualPort}`;
  const origin = `http://${host}`;
  const aad = Buffer.from(`sid|${host}`);

  const { posts, comments } = seedData();
  const postById = new Map(posts.map((p) => [p.id, p]));
  let reqSeq = 1;
  const pending = new Map();

  parentPort.on('message', (msg) => {
    if (msg.type === 'created') {
      postById.set(msg.post.id, msg.post);
      const cb = pending.get(msg.reqId);
      if (cb) { pending.delete(msg.reqId); cb(msg.post); }
    } else if (msg.type === 'got') {
      if (msg.post) postById.set(msg.post.id, msg.post);
      const cb = pending.get(msg.reqId);
      if (cb) { pending.delete(msg.reqId); cb(msg.post); }
    } else if (msg.type === 'sync') {
      postById.set(msg.post.id, msg.post);
    }
  });

  function rpcCreate(title, body, authorId, now) {
    return new Promise((resolve) => {
      const reqId = reqSeq++;
      pending.set(reqId, resolve);
      parentPort.postMessage({ type: 'create', reqId, title, body, authorId, now });
    });
  }

  function rpcGet(id) {
    return new Promise((resolve) => {
      const reqId = reqSeq++;
      pending.set(reqId, resolve);
      parentPort.postMessage({ type: 'get', reqId, id });
    });
  }

  function sealSession(sid, now) {
    const nonce = crypto.randomBytes(12);
    const cipher = crypto.createCipheriv('aes-256-gcm', aeadKey, nonce);
    cipher.setAAD(aad);
    const pt = JSON.stringify({ sid, uid: 0, abs: now + 86400 });
    const ct = Buffer.concat([cipher.update(pt, 'utf8'), cipher.final()]);
    const tag = cipher.getAuthTag();
    return Buffer.concat([nonce, ct, tag]).toString('base64url');
  }

  function parseCookie(cookieHeader) {
    if (!cookieHeader) return null;
    for (const part of cookieHeader.split(';')) {
      const eq = part.indexOf('=');
      if (eq > 0 && part.slice(0, eq).trim() === 'sid') {
        return part.slice(eq + 1).trim();
      }
    }
    return null;
  }

  function openSession(cookieHeader, now) {
    const val = parseCookie(cookieHeader);
    if (!val) return null;
    try {
      const raw = b64uDecode(val);
      if (raw.length < 28) return null;
      const nonce = raw.subarray(0, 12);
      const tag = raw.subarray(raw.length - 16);
      const ct = raw.subarray(12, raw.length - 16);
      const decipher = crypto.createDecipheriv('aes-256-gcm', aeadKey, nonce);
      decipher.setAAD(aad);
      decipher.setAuthTag(tag);
      const pt = Buffer.concat([decipher.update(ct), decipher.final()]).toString('utf8');
      const obj = JSON.parse(pt);
      if (obj && typeof obj.sid === 'string' && obj.sid.length > 0 && typeof obj.abs === 'number' && obj.abs > now) {
        return obj.sid;
      }
      return null;
    } catch {
      return null;
    }
  }

  function makeCSRF(sid) {
    const sum = crypto.createHmac('sha256', csrfKey).update(sid).digest();
    const mask = crypto.randomBytes(32);
    const out = Buffer.allocUnsafe(64);
    mask.copy(out, 0);
    for (let i = 0; i < 32; i++) out[32 + i] = sum[i] ^ mask[i];
    return out.toString('base64url');
  }

  function verifyCSRF(sid, tok) {
    if (!tok) return false;
    try {
      const raw = b64uDecode(tok);
      if (raw.length !== 64) return false;
      const unmasked = Buffer.allocUnsafe(32);
      for (let i = 0; i < 32; i++) unmasked[i] = raw[32 + i] ^ raw[i];
      const expected = crypto.createHmac('sha256', csrfKey).update(sid).digest();
      return crypto.timingSafeEqual(unmasked, expected);
    } catch {
      return false;
    }
  }

  function originOK(origHdr, sfsHdr) {
    const orig = (origHdr || '').trim();
    const sfs = (sfsHdr || '').trim();
    if (!orig && !sfs) return false;
    if (sfs && sfs !== 'same-origin') return false;
    if (orig && orig !== origin) return false;
    return true;
  }

  function verifyBearer(authHdr, now) {
    if (!authHdr || authHdr.length <= 7 || authHdr.slice(0, 7).toLowerCase() !== 'bearer ') return false;
    const parts = authHdr.slice(7).split('.');
    if (parts.length !== 3) return false;
    try {
      const inp = `${parts[0]}.${parts[1]}`;
      const expected = crypto.createHmac('sha256', jwtKey).update(inp).digest();
      const got = b64uDecode(parts[2]);
      if (got.length !== expected.length || !crypto.timingSafeEqual(got, expected)) return false;
      const claims = JSON.parse(b64uDecode(parts[1]).toString('utf8'));
      return claims && claims.iss === 'mvc-bench' && claims.aud === 'mvc-api' &&
        typeof claims.sub === 'string' && claims.sub.length > 0 &&
        typeof claims.exp === 'number' && claims.exp > now;
    } catch {
      return false;
    }
  }

  function renderIndex(csrf) {
    let html = `<!doctype html><html lang="en"><head><meta charset="utf-8"><title>AlienMVC Board</title></head>` +
      `<body><main><h1>AlienMVC Board</h1><section class="composer">` +
      `<form action="/posts" method="POST"><input type="hidden" name="u-_csrf" value="${escapeHtml(csrf)}">` +
      `<label for="u-title">Title</label><input type="text" name="u-title" id="u-title" value="">` +
      `<label for="u-body">Body</label><textarea id="u-body" name="u-body"></textarea>` +
      `<button type="submit">Create Post</button></form></section><section class="posts">`;
    for (let i = 0; i < 50; i++) {
      const p = posts[i];
      const cs = comments.get(p.id) || [];
      html += `<article class="post-card" id="u-post-${p.id}">` +
        `<h2><a href="/posts/${p.id}">${escapeHtml(p.title)}</a></h2>` +
        `<p class="meta">By user #${p['author-id']}</p><p>${escapeHtml(p.body)}</p><ul class="comments">`;
      for (let j = 0; j < cs.length; j++) {
        html += `<li><strong>${escapeHtml(cs[j].author)}</strong>: ${escapeHtml(cs[j].body)}</li>`;
      }
      html += `</ul></article>`;
    }
    return html + `</section></main></body></html>`;
  }

  function renderFormErr(csrf, titleVal, bodyVal, titleErr, bodyErr) {
    return `<!doctype html><html lang="en"><head><meta charset="utf-8"><title>Validation Error</title></head>` +
      `<body><main><h1>Validation Error</h1><form action="/posts" method="POST">` +
      `<input type="hidden" name="u-_csrf" value="${escapeHtml(csrf)}">` +
      `<label for="u-title">Title</label><input type="text" name="u-title" id="u-title" value="${escapeHtml(titleVal)}">` +
      (titleErr ? `<p class="field-error">${escapeHtml(titleErr)}</p>` : '') +
      `<label for="u-body">Body</label><textarea id="u-body" name="u-body">${escapeHtml(bodyVal)}</textarea>` +
      (bodyErr ? `<p class="field-error">${escapeHtml(bodyErr)}</p>` : '') +
      `<button type="submit">Create Post</button></form></main></body></html>`;
  }

  function renderShow(p) {
    const t = escapeHtml(p.title);
    return `<!doctype html><html lang="en"><head><meta charset="utf-8"><title>${t}</title></head>` +
      `<body><main><h1>${t}</h1><article class="post-card" id="u-post-${p.id}">` +
      `<h2>${t}</h2><p>${escapeHtml(p.body)}</p></article></main></body></html>`;
  }

  function parseForm(bodyStr) {
    const params = new URLSearchParams(bodyStr);
    const out = Object.create(null);
    for (const [k0, v] of params.entries()) {
      const k = k0.startsWith('u-') ? k0.slice(2) : k0;
      out[k] = v;
    }
    return out;
  }

  async function handle(method, rawUrl, headers, bodyStr) {
    const q = rawUrl.indexOf('?');
    const path = q < 0 ? rawUrl : rawUrl.slice(0, q);
    const now = Math.floor(Date.now() / 1000);
    const secBase = { 'X-Content-Type-Options': 'nosniff', 'X-Frame-Options': 'DENY' };

    if (method === 'GET' && path === '/api/v1/posts') {
      if (!verifyBearer(headers.authorization, now)) {
        return { status: 401, headers: { ...secBase, 'Content-Type': 'text/plain' }, body: 'Unauthorized' };
      }
      const pub = posts.slice(0, 50).map((p) => ({
        id: p.id, title: p.title, body: p.body, 'author-id': p['author-id'], 'created-at': p['created-at'],
      }));
      return { status: 200, headers: { ...secBase, 'Content-Type': 'application/json' }, body: JSON.stringify(pub) };
    }

    if (method === 'GET' && (path === '/' || path === '/posts')) {
      let sid = openSession(headers.cookie, now);
      const respHdrs = { ...secBase, 'Cache-Control': 'private, no-store', 'Content-Type': 'text/html; charset=utf-8' };
      if (!sid) {
        sid = crypto.randomBytes(16).toString('base64url');
        respHdrs['Set-Cookie'] = `sid=${sealSession(sid, now)}; Path=/; HttpOnly; SameSite=Lax; Max-Age=86400`;
      }
      return { status: 200, headers: respHdrs, body: renderIndex(makeCSRF(sid)) };
    }

    if (method === 'GET' && path.startsWith('/posts/')) {
      const id = Number(path.slice(7));
      if (!Number.isInteger(id) || id <= 0) {
        return { status: 404, headers: { ...secBase, 'Cache-Control': 'private, no-store', 'Content-Type': 'text/plain' }, body: 'Not Found' };
      }
      let p = postById.get(id) || null;
      if (!p && id > 50) p = await rpcGet(id);
      if (!p) {
        return { status: 404, headers: { ...secBase, 'Cache-Control': 'private, no-store', 'Content-Type': 'text/plain' }, body: 'Not Found' };
      }
      return { status: 200, headers: { ...secBase, 'Cache-Control': 'private, no-store', 'Content-Type': 'text/html; charset=utf-8' }, body: renderShow(p) };
    }

    if (method === 'POST' && path === '/posts') {
      const priv = { ...secBase, 'Cache-Control': 'private, no-store' };
      const sid = openSession(headers.cookie, now);
      if (!sid || !originOK(headers.origin, headers['sec-fetch-site'])) {
        return { status: 403, headers: { ...priv, 'Content-Type': 'text/plain' }, body: 'Forbidden' };
      }
      const fm = parseForm(bodyStr || '');
      const tok = headers['x-csrf-token'] || fm._csrf || '';
      if (!verifyCSRF(sid, tok)) {
        return { status: 403, headers: { ...priv, 'Content-Type': 'text/plain' }, body: 'Forbidden' };
      }
      const title = fm.title || '';
      const body = fm.body || '';
      const titleErr = !title ? 'Title is required' : title.length > 140 ? 'Title is too long' : '';
      const bodyErr = !body ? 'Body is required' : body.length > 2000 ? 'Body is too long' : '';
      if (titleErr || bodyErr) {
        return {
          status: 422,
          headers: { ...priv, 'Content-Type': 'text/html; charset=utf-8' },
          body: renderFormErr(makeCSRF(sid), title, body, titleErr, bodyErr),
        };
      }
      const created = await rpcCreate(title, body, 1, now);
      return { status: 303, headers: { ...priv, Location: `/posts/${created.id}` }, body: '' };
    }

    return { status: 404, headers: { ...secBase, 'Content-Type': 'text/plain' }, body: 'Not Found' };
  }

  return { handle };
}
