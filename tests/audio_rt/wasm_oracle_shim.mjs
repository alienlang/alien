// tests/audio_rt/wasm_oracle_shim.mjs -- Thin Node(V8)/Bun(JSC) Wasm32 execution shim for tests/audio_rt/wasm_oracle_check.aln.
import fs from "node:fs";

const spec = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const engine = typeof Bun !== "undefined" ? `bun-${Bun.version}` : `node-${process.version}`;
const f64Buf = new ArrayBuffer(8), f64View = new Float64Array(f64Buf), u64View = new BigUint64Array(f64Buf);
const u32Hex = (u) => (u >>> 0).toString(16).padStart(8, "0");
const u64Hex = (u) => BigInt.asUintN(64, u).toString(16).padStart(16, "0");
const u64ToF64 = (h) => { u64View[0] = BigInt("0x" + h); return f64View[0]; };
const writeEv = (dv, o, ev) => {
  dv.setUint16(o, ev.kind & 0xffff, true); dv.setUint16(o + 2, ev.flags & 0xffff, true);
  dv.setUint32(o + 4, ev.target >>> 0, true); dv.setUint32(o + 8, ev.when >>> 0, true);
  dv.setUint32(o + 12, ev.group >>> 0, true); dv.setFloat64(o + 16, u64ToF64(ev.val_hex), true);
};

function runVariant(c, variant) {
  const bytes = fs.readFileSync(variant === "shared" ? c.wasm_shared : c.wasm_unshared);
  if (!WebAssembly.validate(bytes)) return { valid: false, len: bytes.length };
  const ex = new WebAssembly.Instance(new WebAssembly.Module(bytes)).exports;
  const ioIn = [], ioOut = [], tblOff = [], bnkOff = [];
  for (let i = 0; i < c.channels_in; i++) ioIn.push(ex.io_in_offset(i));
  for (let i = 0; i < c.channels_out; i++) ioOut.push(ex.io_out_offset(i));
  for (let i = 0; i < c.table_stage_offsets.length; i++) tblOff.push(ex.table_stage_offset(i));
  for (let i = 0; i < c.bank_stage_offsets.length; i++) bnkOff.push(ex.bank_stage_offset(i));
  const scalars = [
    ex.abi_version(), String(BigInt.asUintN(64, ex.layout_hash())), ex.slab_offset(), ex.slab_bytes(),
    ex.max_frames(), ex.channels_in(), ex.channels_out(), ex.latency_frames(), ex.ring_capacity(), ex.mailbox_offset(),
  ];
  const oob = [
    ex.io_in_offset(-1), ex.io_in_offset(c.channels_in), ex.io_out_offset(-1), ex.io_out_offset(c.channels_out),
    ex.table_stage_offset(c.table_stage_offsets.length), ex.bank_stage_offset(c.bank_stage_offsets.length),
  ];
  const uninit = [
    ex.param_set(0, 0.0), ex.table_commit(0, 1), ex.bank_commit(0, 1), ex.ring_push_n(1),
    ex.process(1), ex.position() >>> 0, ex.init(12345), ex.process(1),
  ];
  const dv = new DataView(ex.memory.buffer), u32Mem = new Uint32Array(ex.memory.buffer), sb = c.slab_offset;
  const scenarios = [];
  for (const sc of c.scenarios) {
    const steps = [];
    for (const st of sc.steps) {
      if (st.op === "init") steps.push(ex.init(st.rate));
      else if (st.op === "param_set") steps.push(ex.param_set(st.id, u64ToF64(st.val_hex)));
      else if (st.op === "table_commit") {
        let off = 0;
        if (st.vals_hex && st.vals_hex.length > 0) {
          off = ex.table_stage_offset(st.tid);
          if (off >= 0) for (let i = 0; i < st.vals_hex.length; i++) dv.setUint32(off + i * 4, parseInt(st.vals_hex[i], 16) >>> 0, true);
        }
        steps.push([off, ex.table_commit(st.tid, st.n)]);
      } else if (st.op === "bank_commit") {
        let off = 0;
        if (st.vals_hex && st.vals_hex.length > 0) {
          off = ex.bank_stage_offset(st.bid);
          if (off >= 0) for (let i = 0; i < st.vals_hex.length; i++) dv.setFloat64(off + i * 8, u64ToF64(st.vals_hex[i]), true);
        }
        steps.push([off, ex.bank_commit(st.bid, st.n)]);
      } else if (st.op === "seed_hdr") {
        if (variant === "shared") {
          Atomics.store(u32Mem, (sb + 128) >>> 2, st.prod >>> 0);
          Atomics.store(u32Mem, (sb + 256) >>> 2, st.cons >>> 0);
          Atomics.store(u32Mem, (sb + 260) >>> 2, st.pos >>> 0);
        } else {
          dv.setUint32(sb + 128, st.prod >>> 0, true); dv.setUint32(sb + 256, st.cons >>> 0, true); dv.setUint32(sb + 260, st.pos >>> 0, true);
        }
        steps.push(0);
      } else if (st.op === "ring_push_n") {
        const mb = ex.mailbox_offset(), evs = st.events || [];
        for (let i = 0; i < evs.length; i++) writeEv(dv, mb + i * 24, evs[i]);
        steps.push(ex.ring_push_n(st.n));
      } else if (st.op === "inject_ring_raw") {
        writeEv(dv, c.ring_offset + (st.slot >>> 0) * 24, st.event);
        if (variant === "shared") Atomics.store(u32Mem, (sb + 128) >>> 2, st.new_prod >>> 0);
        else dv.setUint32(sb + 128, st.new_prod >>> 0, true);
        steps.push(0);
      } else if (st.op === "process") {
        const ins = st.inputs_hex || [];
        for (let ch = 0; ch < ins.length; ch++) {
          const ioOff = ex.io_in_offset(ch), arr = ins[ch];
          for (let f = 0; f < arr.length; f++) dv.setUint32(ioOff + f * 4, parseInt(arr[f], 16) >>> 0, true);
        }
        const rc = ex.process(st.frames >>> 0);
        let outs = null;
        if (st.want_outs_hex) {
          outs = [];
          for (let ch = 0; ch < st.want_outs_hex.length; ch++) {
            const ioOff = ex.io_out_offset(ch), row = [];
            for (let f = 0; f < st.want_outs_hex[ch].length; f++) row.push(u32Hex(dv.getUint32(ioOff + f * 4, true)));
            outs.push(row);
          }
        }
        steps.push([rc, outs]);
      } else if (st.op === "check_pos") {
        steps.push(ex.position() >>> 0);
      } else if (st.op === "check_hdr") {
        steps.push([
          dv.getUint32(sb, true), dv.getUint32(sb + 4, true), String(dv.getBigUint64(sb + 8, true)),
          dv.getUint32(sb + 16, true), dv.getUint32(sb + 128, true), dv.getUint32(sb + 256, true),
          dv.getUint32(sb + 260, true), ex.position() >>> 0,
        ]);
      } else if (st.op === "check_regions") {
        const regs = [];
        for (const reg of st.regions) {
          const vals = [], base = reg.addr;
          for (let i = 0; i < reg.want_hex.length; i++) {
            if (reg.elem === "f32" || reg.elem === "i32") vals.push(u32Hex(dv.getUint32(base + i * 4, true)));
            else if (reg.elem === "f64" || reg.elem === "i64") vals.push(u64Hex(dv.getBigUint64(base + i * 8, true)));
            else if (reg.elem === "i16") vals.push(dv.getUint16(base + i * 2, true).toString(16).padStart(4, "0"));
            else vals.push("ERR");
          }
          regs.push(vals);
        }
        steps.push(regs);
      } else {
        steps.push("UNKNOWN_OP");
      }
    }
    scenarios.push(steps);
  }
  return { valid: true, len: bytes.length, isSab: ex.memory.buffer instanceof SharedArrayBuffer, memBytes: ex.memory.buffer.byteLength, scalars, ioIn, ioOut, tblOff, bnkOff, oob, uninit, scenarios };
}

const out = { engine, cases: spec.cases.map((c) => [runVariant(c, "unshared"), runVariant(c, "shared")]) };
process.stdout.write(JSON.stringify(out) + "\n");
