// AMDV v2 end to end for the web dev client, run by tests/touch/test_touch_cli.aln:
//   node tests/touch/test_touch_dev_push_web.mjs TOOL DIR
// TOOL is the touch_dev_posix reference peer. The client talks to its real push hub through a relay
// stand-in that delivers one AMDV frame per WebSocket message, then to rogue listeners on other ports
// that have no key: nothing a rogue sends may reach the host or change the client's resume state.
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { randomFillSync } from "node:crypto";
import { readFileSync } from "node:fs";
import net from "node:net";
import { connectDevClient } from "../../ext/touch/web/am_web_dev_client.mjs";
import { cl, nf } from "../../ext/touch/web/am_web_codec.mjs";
import { invScroll, fwdScroll } from "../../ext/touch/web/am_web_reconciler.mjs";
import { AlienWebVarList } from "../../ext/touch/web/am_web_anim.mjs";

const [tool, dir] = process.argv.slice(2);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function until(pred, what, ms = 3000) {
  for (const end = Date.now() + ms; Date.now() < end; await sleep(5)) if (pred()) return;
  throw new Error(`timed out: ${what}`);
}

// Hub process with line-oriented stdout.
function startHub() {
  const p = spawn(tool, ["push-hub", "0", "--key-out", `${dir}/web.key`], { stdio: ["pipe", "pipe", "inherit"] });
  const lines = [];
  let part = "";
  p.stdout.on("data", (d) => { part += d; const xs = part.split("\n"); part = xs.pop(); lines.push(...xs); });
  const line = async () => { await until(() => lines.length, "hub line"); return lines.shift(); };
  const cmd = async (hdr, ...parts) => { p.stdin.write(Buffer.concat([Buffer.from(hdr), ...parts.map((x) => Buffer.from(x))])); return line(); };
  return { p, line, cmd };
}

// One AMDV frame per message: HELLO is untagged, every later hub frame carries a 32-byte tag. `port`
// may be a function, read at each connect, so one client can be moved between listeners.
function relayWs(port) {
  return class {
    constructor() {
      this.sock = net.connect(typeof port === "function" ? port() : port, "127.0.0.1");
      let buf = Buffer.alloc(0);
      this.sock.on("data", (d) => {
        buf = Buffer.concat([buf, d]);
        while (buf.length >= 17) {
          const need = 17 + buf.readUInt32LE(13) + (buf[4] === 6 ? 0 : 32);
          if (buf.length < need) break;
          const msg = new Uint8Array(buf.subarray(0, need));
          buf = buf.subarray(need);
          this.onmessage?.({ data: msg.buffer });
        }
      });
      this.sock.on("error", () => {});
      this.sock.on("close", () => this.onclose?.());
    }
    send(b) { this.sock.write(Buffer.from(b)); }
    close() { this.sock.destroy(); }
  };
}

// Dev host stand-in: a delta "applies" by appending its bytes to the base, so the chain is checkable.
function devHost() {
  const calls = [];
  const fn = () => {};
  const host = { x: { am_wasm_hot_reload: fn, am_wasm_hot_reload_live: fn, am_wasm_apply_delta: fn, am_wasm_tape_count: fn },
    state: "READY", busy: false, guard: (f) => f(), drain() {}, pump: (rc) => rc, transact() {}, out: () => ({}), staged: null,
    write: (k, b) => { if (k === 1) host.staged = Uint8Array.from(b); return true; },
    span: () => host.staged,
    call: (n, a) => { if (n !== "am_wasm_tape_count") calls.push(`${n.replace("am_wasm_", "")}:${a}`); return 0; } };
  return { host, calls };
}
const win = { location: { hostname: "127.0.0.1", search: "?dev=1", protocol: "http:", host: "127.0.0.1:8080" },
  document: { getElementById: () => ({ textContent: '{"path":"/__alien_dev/ws"}' }) }, setTimeout, crypto: globalThis.crypto };

const hub = startHub();
const ready = await hub.line();
assert.match(ready, /^LISTEN \d+$/);
const port = Number(ready.slice(7));
const key = readFileSync(`${dir}/web.key`);
assert.equal(await hub.cmd("S 0 3\n", [1, 2, 3]), "OK 0 0");

const { host, calls } = devHost();
const socks = [];
const Tracked = class extends relayWs(port) { constructor() { super(); socks.push(this); } };
const c = connectDevClient({ host, win, WS: Tracked, amdvKey: key.toString("hex") });
assert.ok(c, "keyed client connects");
await until(() => calls.includes("hot_reload:3"), "epoch-0 image");
assert.match(await hub.cmd("P 2 1 2 5\n", [9, 9], [1, 2, 3, 9, 9]), /^OK 1 /);
await until(() => calls.includes("hot_reload_live:5"), "tagged delta 1");
assert.deepEqual(Array.from(c.state.lastBc), [1, 2, 3, 9, 9]);

// Network drop: delta 2 is published while the client is away; on reconnect it resumes from seq 1.
socks[0].sock.destroy();
await until(() => socks[0].sock.destroyed, "drop");
assert.match(await hub.cmd("P 2 2 1 6\n", [8], [1, 2, 3, 9, 9, 8]), /^OK [01] /);
await until(() => socks.length === 2 && calls.includes("hot_reload_live:6"), "missed delta replayed after reconnect");
assert.deepEqual(Array.from(c.state.lastBc), [1, 2, 3, 9, 9, 8]);
assert.equal(c.state.lastAppliedAmdvSeq, 2n);

// A client that joins now starts from the post-delta image the daemon attached.
const { host: host2, calls: calls2 } = devHost();
const c2 = connectDevClient({ host: host2, win, WS: relayWs(port), amdvKey: key.toString("hex") });
await until(() => calls2.includes("hot_reload:6"), "fresh client gets the newest image");
c2.close();

// A rogue listener without the key: an unauthenticated v1 frame, then a HELLO followed by a frame
// tagged under another key. Neither may reach the host, and the client drops the socket.
const rogue = net.createServer((s) => {
  const v1 = Buffer.alloc(17 + 2); v1.writeUInt32LE(0x56444D41); v1[4] = 1; v1.writeUInt32LE(2, 13); v1[17] = 6; v1[18] = 6;
  const hello = Buffer.alloc(17 + 44); hello.writeUInt32LE(0x56444D41); hello[4] = 6; hello.writeUInt32LE(44, 13); hello.writeUInt32LE(2, 17);
  const forged = Buffer.concat([v1, Buffer.alloc(32, 0x5a)]);
  s.write(hello); s.write(forged); s.on("error", () => {});
});
await new Promise((r) => rogue.listen(0, "127.0.0.1", r));
const { host: host3, calls: calls3 } = devHost();
let rogueSock = null;
const RogueWS = class extends relayWs(rogue.address().port) { constructor() { super(); rogueSock = this; } };
const c3 = connectDevClient({ host: host3, win, WS: RogueWS, amdvKey: key.toString("hex") });
await until(() => rogueSock?.sock.destroyed, "client drops the rogue socket");
assert.deepEqual(calls3, [], "rogue frames never reach the host");
c3.close();
rogue.close();

// A listener without the key takes the port while a delta waits behind a busy host. Its one 61-byte HELLO
// (another session id) is answered but changes nothing: the queued delta still applies and the client
// resumes from the real hub where it left off. A DIAG_ERR is a resume point too: no reconnect replays it.
let target = port, authBytes = 0;
const helloSocks = [];
const helloOnly = net.createServer((s) => {
  const hello = Buffer.alloc(17 + 44); hello.writeUInt32LE(0x56444D41); hello[4] = 6; hello.writeUInt32LE(44, 13); hello.writeUInt32LE(2, 17);
  randomFillSync(hello, 21);
  helloSocks.push(s); s.write(hello); s.on("data", (d) => { authBytes += d.length; }); s.on("error", () => {});
});
await new Promise((r) => helloOnly.listen(0, "127.0.0.1", r));
const { host: host4, calls: calls4 } = devHost();
const errs4 = [];
host4.onDevError = (e) => errs4.push(e.seq);
const socks4 = [];
const Movable = class extends relayWs(() => target) { constructor() { super(); socks4.push(this); } };
const c4 = connectDevClient({ host: host4, win, WS: Movable, amdvKey: key.toString("hex") });
await until(() => calls4.includes("hot_reload:6"), "fourth client gets the newest image");
host4.busy = true;
assert.match(await hub.cmd("P 2 3 1 7\n", [7], [1, 2, 3, 9, 9, 8, 7]), /^OK 2 /);
await until(() => c4.state.highestSeenAmdvSeq === 3n, "delta 3 queued behind the busy host");
assert.equal(c4.state.queue.length, 1);
const sid4 = Buffer.from(c4.state.amdvSid).toString("hex"), session4 = c4.state.sessionId;
target = helloOnly.address().port;
socks4[0].sock.destroy();
await until(() => authBytes >= 89, "the client answers the rogue HELLO");
assert.equal(c4.state.queue.length, 1, "queued delta kept");
assert.equal(c4.state.highestSeenAmdvSeq, 3n, "resume point kept");
assert.equal(Buffer.from(c4.state.amdvSid).toString("hex"), sid4, "hub session id kept");
assert.equal(c4.state.sessionId, session4);
host4.busy = false;
await until(() => calls4.includes("hot_reload_live:7"), "the queued delta applies once the host is free");
assert.deepEqual(Array.from(c4.state.lastBc), [1, 2, 3, 9, 9, 8, 7]);
target = port;
for (const s of helloSocks) s.destroy();
await until(() => socks4.length === 3 && c4.state.conn?.verified, "back on the real hub");
assert.match(await hub.cmd("P 3 4 4\n", "boom"), /^OK 2 /);
await until(() => errs4.length === 1, "DIAG_ERR 4 shown");
assert.equal(c4.state.highestSeenAmdvSeq, 4n);
socks4[2].sock.destroy();
await until(() => socks4.length === 4 && c4.state.conn?.verified, "reconnected after the diagnostic");
await sleep(50);
assert.deepEqual(errs4, [4], "the reconnect does not replay the DIAG_ERR");
assert.equal(calls4.filter((x) => x.startsWith("hot_reload")).length, 2, "nothing re-applied");
c4.close();
helloOnly.close();

c.close();
const code = await new Promise((r) => { hub.p.on("exit", r); hub.p.stdin.write("Q\n"); });
assert.equal(code, 0);
// Regression: NaN/Inf clamping, coordinate finiteness, scroll inversion, and VarList reducers fail closed.
assert.equal(cl(NaN, 16, 4096), 16);
assert.equal(cl(Infinity, 16, 4096), 4096);
assert.equal(cl(-Infinity, 16, 4096), 16);
assert.equal(nf(NaN), 0);
assert.equal(nf(Infinity), 0);
assert.equal(nf(-Infinity), 0);
assert.equal(nf(undefined), 0);
assert.equal(nf(12.5), 12.5);
assert.equal(invScroll(NaN, 1000, 100, 1), 0);
assert.equal(fwdScroll(NaN, 1000, 100), 0);
const vlMock = new AlienWebVarList({
  exports: {
    am_wasm_buf_cap: () => 256,
    am_wasm_buf_ptr: () => 0,
    memory: { buffer: new ArrayBuffer(256) },
    am_wasm_prim_pull_step: () => 9n,
    am_wasm_prim_sheet_step: () => 9n,
    am_wasm_prim_swipe_step: () => 9n,
  },
});
assert.equal(vlMock.pullStep(5n, 1, NaN), 5n);
assert.equal(vlMock.sheetStep(5n, 1, NaN, 0, 100, 0, 50, 10), 5n);
assert.equal(vlMock.swipeStep(5n, 1, Infinity, 100, 50), 5n);
assert.equal(vlMock.stickyHeader([null], 0).ok, false);
console.log("PASS_WEB_AMDV2");
process.exit(0);
