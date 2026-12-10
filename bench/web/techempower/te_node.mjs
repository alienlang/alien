// Node.js node:http on four SO_REUSEPORT workers with one shared World table.
import http from 'node:http';
import { isMainThread, parentPort, workerData } from 'node:worker_threads';
import { endpoint, sharedStore, startWorkers } from './te_common.mjs';

if (isMainThread) {
  startWorkers(import.meta.url);
} else {
  const db = sharedStore(workerData.sab);
  const server = http.createServer({ keepAliveTimeout: 30000 }, (req, res) => {
    const [status, mime, body] = endpoint(db, req.method, req.url);
    res.writeHead(status, { 'Content-Type': mime, 'Content-Length': Buffer.byteLength(body) });
    res.end(body);
  });
  server.listen({ port: workerData.port, host: '127.0.0.1', reusePort: true }, () => {
    parentPort.postMessage(server.address().port);
  });
}
