// bench/web/mvc/mvc_node.mjs -- Node.js node:http arm (4 SO_REUSEPORT workers, matched MVC security & features).
import http from 'node:http';
import { isMainThread, parentPort, workerData } from 'node:worker_threads';
import { createMvcApp, startMvcWorkers } from './mvc_js_core.mjs';

if (isMainThread) {
  startMvcWorkers(import.meta.url);
} else {
  let app = null;
  const server = http.createServer({ keepAliveTimeout: 30000 }, (req, res) => {
    const finish = async (bodyStr) => {
      const out = await app.handle(req.method, req.url, req.headers, bodyStr);
      const buf = Buffer.from(out.body, 'utf8');
      res.writeHead(out.status, { ...out.headers, 'Content-Length': buf.length });
      res.end(buf);
    };
    if (req.method === 'POST' || req.method === 'PUT' || req.method === 'PATCH') {
      const chunks = [];
      req.on('data', (c) => chunks.push(c));
      req.on('end', () => { finish(Buffer.concat(chunks).toString('utf8')); });
    } else {
      finish('');
    }
  });
  server.listen({ port: workerData.port, host: '127.0.0.1', reusePort: true }, () => {
    const port = server.address().port;
    app = createMvcApp(workerData, parentPort, port);
    parentPort.postMessage({ type: 'ready', port });
  });
}
