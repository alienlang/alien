// bench/web/mvc/mvc_bun.mjs -- Bun.serve arm (4 reusePort workers, matched MVC security & features).
import { isMainThread, parentPort, workerData } from 'node:worker_threads';
import { createMvcApp, startMvcWorkers } from './mvc_js_core.mjs';

if (isMainThread) {
  startMvcWorkers(import.meta.url);
} else {
  let app = null;
  const server = Bun.serve({
    port: workerData.port,
    hostname: '127.0.0.1',
    reusePort: true,
    idleTimeout: 30,
    async fetch(req) {
      const path = req.url.slice(req.url.indexOf('/', 8));
      const headers = {
        cookie: req.headers.get('cookie') || '',
        origin: req.headers.get('origin') || '',
        'sec-fetch-site': req.headers.get('sec-fetch-site') || '',
        'x-csrf-token': req.headers.get('x-csrf-token') || '',
        authorization: req.headers.get('authorization') || '',
      };
      const bodyStr = req.method === 'POST' ? await req.text() : '';
      const out = await app.handle(req.method, path, headers, bodyStr);
      return new Response(out.body, { status: out.status, headers: out.headers });
    },
  });
  app = createMvcApp(workerData, parentPort, server.port);
  parentPort.postMessage({ type: 'ready', port: server.port });
}
