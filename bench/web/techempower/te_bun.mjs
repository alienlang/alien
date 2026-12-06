// Bun.serve on four SO_REUSEPORT workers with one shared World table.
import { isMainThread, parentPort, workerData } from 'node:worker_threads';
import { endpoint, sharedStore, startWorkers } from './te_common.mjs';

if (isMainThread) {
  startWorkers(import.meta.url);
} else {
  const db = sharedStore(workerData.sab);
  const server = Bun.serve({
    port: workerData.port,
    hostname: '127.0.0.1',
    reusePort: true,
    idleTimeout: 30,
    fetch(req) {
      const [status, mime, body] = endpoint(db, req.method, req.url.slice(req.url.indexOf('/', 8)));
      return new Response(body, { status, headers: { 'Content-Type': mime } });
    },
  });
  parentPort.postMessage(server.port);
}
