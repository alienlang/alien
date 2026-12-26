// Browser stand-ins around the web dev client, driven over stdio by test_touch_dev_push_web.aln.
// After "ready", each stdin line is "OP ARG..."; its log lines and then "." answer it. Timer-driven work logs
// on its own.
import { Console } from "node:console";
import { createInterface } from "node:readline";
import { inspect } from "node:util";
import { connectDevClient } from "../../ext/touch/web/am_web_dev_client.mjs";
import * as codec from "../../ext/touch/web/am_web_codec.mjs";
import * as reconciler from "../../ext/touch/web/am_web_reconciler.mjs";
import { AlienWebVarList } from "../../ext/touch/web/am_web_anim.mjs";

const { log } = new Console({ stdout: process.stdout, colorMode: false }); // FORCE_COLOR must not change the log
const hex = (b) => Buffer.from(b ?? []).toString("hex"), noop = () => {}, nine = () => 9n;
const socks = [], clients = [];
class WS {
  constructor(...args) { log("open", socks.push(this) - 1, ...args); }
  send(b) { log("send", socks.indexOf(this), hex(b)); }
  close() { log("close", socks.indexOf(this)); setImmediate(() => this.onclose()); }
}
// Wasm host that logs every write and call. A delta "applies" by appending its bytes to the base.
function devHost(id) {
  let staged;
  return {
    x: { am_wasm_hot_reload: noop, am_wasm_hot_reload_live: noop, am_wasm_apply_delta: noop, am_wasm_tape_count: noop },
    state: "READY", busy: false, guard: (f) => f(), drain: noop, pump: (rc) => rc, transact: noop, out: noop,
    write(slot, b) { staged = Uint8Array.from(b); log("write", id, slot, hex(b)); return true; },
    span: () => staged,
    call(...args) { log("call", id, ...args); return 0; },
  };
}
const win = { location: { hostname: "127.0.0.1", search: "?dev=1", protocol: "http:", host: "127.0.0.1:8080" },
  document: { getElementById: () => ({ textContent: '{"path":"/__alien_dev/ws"}' }) }, setTimeout, crypto: globalThis.crypto };
const varlist = new AlienWebVarList({ exports: {
  am_wasm_buf_cap: () => 256, am_wasm_buf_ptr: () => 0, memory: { buffer: new ArrayBuffer(256) },
  am_wasm_prim_pull_step: nine, am_wasm_prim_sheet_step: nine, am_wasm_prim_swipe_step: nine } });
const modules = { codec, reconciler, varlist }, literals = { undefined: undefined, "[null]": [null] };
const value = (s) => s in literals ? literals[s] : /^\d+n$/.test(s) ? BigInt(s.slice(0, -1)) : Number(s);
const ops = {
  connect(amdvKey, errors) {
    const id = clients.length, host = devHost(id);
    if (errors) host.onDevError = (e) => log("error", id, e.seq, e.msg);
    clients.push({ host, client: connectDevClient({ host, win, WS, amdvKey }) });
  },
  message(s, ...frames) {
    for (const f of frames) socks[s].onmessage({ data: Uint8Array.from(Buffer.from(f, "hex")).buffer });
  },
  drop(s) { socks[s].onclose(); },
  busy(c, on) { clients[c].host.busy = on === "1"; },
  state(c) {
    const s = clients[c].client.state;
    log(hex(s.lastBc), s.highestSeenAmdvSeq, s.lastAppliedAmdvSeq, s.queue.length,
      hex(s.amdvSid), s.sessionId, s.conn?.verified, s.applied.length, s.diagError);
  },
  close(c) { clients[c].client.close(); },
  pure(m, f, ...args) { log(inspect(modules[m][f](...args.map(value)))); },
};
createInterface({ input: process.stdin }).on("close", () => { log("closed"); process.exit(0); }).on("line", (line) => {
  const [op, ...args] = line.split(" ");
  ops[op](...args); log(".");
});
log("ready");
