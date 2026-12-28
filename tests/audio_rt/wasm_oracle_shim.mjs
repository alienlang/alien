// tests/audio_rt/wasm_oracle_shim.mjs -- Thin Node(V8)/Bun(JSC) Wasm32 execution shim for tests/audio_rt/wasm_oracle_check.aln.
import fs from "node:fs";

const spec = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const engine = typeof Bun !== "undefined" ? `bun-${Bun.version}` : `node-${process.version}`;
const fb = new ArrayBuffer(8), f64v = new Float64Array(fb), u64v = new BigUint64Array(fb);
const h32 = (u) => (u >>> 0).toString(16).padStart(8, "0");
const hf64 = (h) => { u64v[0] = BigInt("0x" + h); return f64v[0]; };
const wrEv = (dv, o, h) => { for (let i = 0; i < 24; i++) dv.setUint8(o + i, parseInt(h.slice(i * 2, i * 2 + 2), 16)); };
const rng = (n, fn) => Array.from({ length: n }, (_, i) => fn(i));

function runVariant(c, variant) {
  const bytes = fs.readFileSync(variant === "shared" ? c.wasm_shared : c.wasm_unshared);
  if (!WebAssembly.validate(bytes)) return { valid: false, len: bytes.length };
  const ex = new WebAssembly.Instance(new WebAssembly.Module(bytes)).exports;
  const dv = new DataView(ex.memory.buffer), u32 = new Uint32Array(ex.memory.buffer), sb = c.slab_offset;
  const wrH = (o, v) => (variant === "shared" ? Atomics.store(u32, (sb + o) >>> 2, v >>> 0) : dv.setUint32(sb + o, v >>> 0, true));
  const rdHdr = (o) => dv.getUint32(sb + o, true);
  const wrF32 = (o, words) => words.forEach((h, i) => dv.setUint32(o + i * 4, parseInt(h, 16), true));
  const wrF64 = (o, words) => words.forEach((h, i) => dv.setFloat64(o + i * 8, hf64(h), true));
  const stage = (words, offset, id, write) => {
    if (!words?.length) return 0;
    const addr = offset(id);
    if (addr >= 0) write(addr, words);
    return addr;
  };
  const runStep = (st) => {
    switch (st.op) {
      case "init": return ex.init(st.rate);
      case "param_set": return ex.param_set(st.id, hf64(st.val_hex));
      case "table_commit": return [stage(st.vals_hex, ex.table_stage_offset, st.tid, wrF32), ex.table_commit(st.tid, st.n)];
      case "bank_commit": return [stage(st.vals_hex, ex.bank_stage_offset, st.bid, wrF64), ex.bank_commit(st.bid, st.n)];
      case "seed_hdr": wrH(128, st.prod); wrH(256, st.cons); wrH(260, st.pos); return 0;
      case "ring_push_n": { const mb = ex.mailbox_offset(); (st.events || []).forEach((e, i) => wrEv(dv, mb + i * 24, e)); return ex.ring_push_n(st.n); }
      case "inject_ring_raw": wrEv(dv, c.ring_offset + (st.slot >>> 0) * 24, st.event); wrH(128, st.new_prod); return 0;
      case "process": {
        st.inputs_hex?.forEach((words, ch) => wrF32(ex.io_in_offset(ch), words));
        return [ex.process(st.frames >>> 0), st.want_outs_hex ? st.want_outs_hex.map((w, ch) => { const o = ex.io_out_offset(ch); return rng(w.length, (f) => h32(dv.getUint32(o + f * 4, true))); }) : null];
      }
      case "check_pos": return ex.position() >>> 0;
      case "check_hdr": return [rdHdr(0), rdHdr(4), String(dv.getBigUint64(sb + 8, true)), rdHdr(16), rdHdr(128), rdHdr(256), rdHdr(260), ex.position() >>> 0];
      case "check_regions": return st.regions.map(({ addr, bytes }) => Buffer.from(ex.memory.buffer, addr, bytes).toString("hex"));
      default: return "UNKNOWN_OP";
    }
  };
  return {
    valid: true, len: bytes.length, isSab: ex.memory.buffer instanceof SharedArrayBuffer, memBytes: ex.memory.buffer.byteLength,
    scalars: [ex.abi_version(), String(BigInt.asUintN(64, ex.layout_hash())), ex.slab_offset(), ex.slab_bytes(), ex.max_frames(), ex.channels_in(), ex.channels_out(), ex.latency_frames(), ex.ring_capacity(), ex.mailbox_offset()],
    ioIn: rng(c.channels_in, ex.io_in_offset), ioOut: rng(c.channels_out, ex.io_out_offset),
    tblOff: rng(c.table_stage_offsets.length, ex.table_stage_offset), bnkOff: rng(c.bank_stage_offsets.length, ex.bank_stage_offset),
    oob: [ex.io_in_offset(-1), ex.io_in_offset(c.channels_in), ex.io_out_offset(-1), ex.io_out_offset(c.channels_out), ex.table_stage_offset(c.table_stage_offsets.length), ex.bank_stage_offset(c.bank_stage_offsets.length)],
    uninit: [ex.param_set(0, 0), ex.table_commit(0, 1), ex.bank_commit(0, 1), ex.ring_push_n(1), ex.process(1), ex.position() >>> 0, ex.init(12345), ex.process(1)],
    scenarios: c.scenarios.map((sc) => sc.steps.map(runStep)),
  };
}

process.stdout.write(JSON.stringify({ engine, cases: spec.cases.map((c) => [runVariant(c, "unshared"), runVariant(c, "shared")]) }) + "\n");
