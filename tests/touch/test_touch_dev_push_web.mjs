// AMDV v2 end to end for the web dev client, run by tests/touch/test_touch_cli.aln:
//   node tests/touch/test_touch_dev_push_web.mjs TOOL DIR
// TOOL is the touch_dev_posix reference peer. The client talks to its real push hub through a relay
// stand-in that delivers one AMDV frame per WebSocket message, then to a rogue listener on another
// port that has no key: nothing the rogue sends may reach the host.
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { readFileSync } from "node:fs";
import net from "node:net";
import { connectDevClient } from "../../ext/touch/web/am_web_dev_client.mjs";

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

// One AMDV frame per message: HELLO is untagged, every later hub frame carries a 32-byte tag.
function relayWs(port) {
  return class {
    constructor() {
      this.sock = net.connect(port, "127.0.0.1");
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

c.close();
const code = await new Promise((r) => { hub.p.on("exit", r); hub.p.stdin.write("Q\n"); });
assert.equal(code, 0);
console.log("PASS_WEB_AMDV2");
process.exit(0);
