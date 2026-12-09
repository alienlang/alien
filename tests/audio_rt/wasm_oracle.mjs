// tests/audio_rt/wasm_oracle.mjs -- V8 (Node) and JavaScriptCore (Bun) differential oracle runner
// for audio_rt direct wasm32 SIMD128 modules (shared and unshared variants).
// Usage: node|bun tests/audio_rt/wasm_oracle.mjs <spec.json>
import fs from "node:fs";

const specPath = process.argv[2];
if (!specPath) {
  console.error("usage: wasm_oracle.mjs <spec.json>");
  process.exit(2);
}

const spec = JSON.parse(fs.readFileSync(specPath, "utf8"));
const engine = typeof Bun !== "undefined" ? `bun-${Bun.version}` : `node-${process.version}`;

const f32Buf = new ArrayBuffer(4);
const f32View = new Float32Array(f32Buf);
const u32View = new Uint32Array(f32Buf);

const f64Buf = new ArrayBuffer(8);
const f64View = new Float64Array(f64Buf);
const u64View = new BigUint64Array(f64Buf);

function hexToU32(h) {
  return parseInt(h, 16) >>> 0;
}

function u32ToHex(u) {
  return (u >>> 0).toString(16).padStart(8, "0");
}

function hexToU64(h) {
  return BigInt("0x" + h);
}

function u64ToHex(u) {
  return BigInt.asUintN(64, u).toString(16).padStart(16, "0");
}

function u64ToF64(u) {
  u64View[0] = BigInt.asUintN(64, u);
  return f64View[0];
}

function canonF32Bits(u) {
  u = u >>> 0;
  const exp = (u >>> 23) & 0xff;
  const mant = u & 0x7fffff;
  return exp === 0xff && mant !== 0 ? 0x7fc00000 : u;
}

function canonF64Bits(u) {
  u = BigInt.asUintN(64, u);
  const exp = (u >> 52n) & 0x7ffn;
  const mant = u & 0xfffffffffffffn;
  return exp === 0x7ffn && mant !== 0n ? 0x7ff8000000000000n : u;
}

function fail(ctx, msg) {
  console.error(`[FAIL] ${engine} ${ctx}: ${msg}`);
  process.exit(1);
}

function assertEq(ctx, label, got, want) {
  if (got !== want) {
    fail(ctx, `${label}: got=${got} want=${want}`);
  }
}

function writeEvent(dv, byteOff, ev) {
  dv.setUint16(byteOff + 0, ev.kind & 0xffff, true);
  dv.setUint16(byteOff + 2, ev.flags & 0xffff, true);
  dv.setUint32(byteOff + 4, ev.target >>> 0, true);
  dv.setUint32(byteOff + 8, ev.when >>> 0, true);
  dv.setUint32(byteOff + 12, ev.group >>> 0, true);
  dv.setFloat64(byteOff + 16, u64ToF64(hexToU64(ev.val_hex)), true);
}

function verifyCase(c, variant) {
  const wasmPath = variant === "shared" ? c.wasm_shared : c.wasm_unshared;
  const ctx = `${c.name}[${variant}]`;
  const bytes = fs.readFileSync(wasmPath);

  if (!WebAssembly.validate(bytes)) {
    fail(ctx, "WebAssembly.validate returned false");
  }
  const mod = new WebAssembly.Module(bytes);
  const inst = new WebAssembly.Instance(mod);
  const ex = inst.exports;

  // Verify SharedArrayBuffer vs ArrayBuffer memory variant and exact page count.
  const isSab = ex.memory.buffer instanceof SharedArrayBuffer;
  assertEq(ctx, "memory.shared", isSab, variant === "shared");
  assertEq(ctx, "memory.bytes", ex.memory.buffer.byteLength, c.pages * 65536);

  // Verify every section 5.6 scalar getter against manifest layout.
  assertEq(ctx, "abi_version", ex.abi_version(), 1);
  assertEq(ctx, "layout_hash", BigInt.asUintN(64, ex.layout_hash()), BigInt(c.layout_hash));
  assertEq(ctx, "slab_offset", ex.slab_offset(), c.slab_offset);
  assertEq(ctx, "slab_bytes", ex.slab_bytes(), c.slab_bytes);
  assertEq(ctx, "max_frames", ex.max_frames(), c.max_frames);
  assertEq(ctx, "channels_in", ex.channels_in(), c.channels_in);
  assertEq(ctx, "channels_out", ex.channels_out(), c.channels_out);
  assertEq(ctx, "latency_frames", ex.latency_frames(), c.latency_frames);
  assertEq(ctx, "ring_capacity", ex.ring_capacity(), c.ring_capacity);
  assertEq(ctx, "mailbox_offset", ex.mailbox_offset(), c.mailbox_offset);

  for (let ch = 0; ch < c.channels_in; ch++) {
    assertEq(ctx, `io_in_offset(${ch})`, ex.io_in_offset(ch), c.io_in_offsets[ch]);
  }
  assertEq(ctx, "io_in_offset(-1)", ex.io_in_offset(-1), -1);
  assertEq(ctx, "io_in_offset(oob)", ex.io_in_offset(c.channels_in), -1);

  for (let ch = 0; ch < c.channels_out; ch++) {
    assertEq(ctx, `io_out_offset(${ch})`, ex.io_out_offset(ch), c.io_out_offsets[ch]);
  }
  assertEq(ctx, "io_out_offset(-1)", ex.io_out_offset(-1), -1);
  assertEq(ctx, "io_out_offset(oob)", ex.io_out_offset(c.channels_out), -1);

  for (let t = 0; t < c.table_stage_offsets.length; t++) {
    assertEq(ctx, `table_stage_offset(${t})`, ex.table_stage_offset(t), c.table_stage_offsets[t]);
  }
  assertEq(ctx, "table_stage_offset(oob)", ex.table_stage_offset(c.table_stage_offsets.length), -1);

  for (let b = 0; b < c.bank_stage_offsets.length; b++) {
    assertEq(ctx, `bank_stage_offset(${b})`, ex.bank_stage_offset(b), c.bank_stage_offsets[b]);
  }
  assertEq(ctx, "bank_stage_offset(oob)", ex.bank_stage_offset(c.bank_stage_offsets.length), -1);

  // Uninitialized slab checks: all runtime entries must fail closed with ADSP_ERR_SLAB (-1), position -> 0.
  assertEq(ctx, "uninit.param_set", ex.param_set(0, 0.0), -1);
  assertEq(ctx, "uninit.table_commit", ex.table_commit(0, 1), -1);
  assertEq(ctx, "uninit.bank_commit", ex.bank_commit(0, 1), -1);
  assertEq(ctx, "uninit.ring_push_n", ex.ring_push_n(1), -1);
  assertEq(ctx, "uninit.process", ex.process(1), -1);
  assertEq(ctx, "uninit.position", ex.position() >>> 0, 0);

  // Unsupported sample rate must return ADSP_ERR_ARG (-2) and leave slab uninitialized.
  assertEq(ctx, "bad_rate.init", ex.init(12345), -2);
  assertEq(ctx, "still_uninit.process", ex.process(1), -1);

  const dv = new DataView(ex.memory.buffer);
  const u32Mem = new Uint32Array(ex.memory.buffer);

  // Run every scripted scenario (unsplit, split, wraparound, negative controls).
  for (const sc of c.scenarios) {
    const sctx = `${ctx}/${sc.name}`;
    for (let si = 0; si < sc.steps.length; si++) {
      const st = sc.steps[si];
      const octx = `${sctx}#${si}(${st.op})`;
      if (st.op === "init") {
        assertEq(octx, "rc", ex.init(st.rate), st.want_rc);
      } else if (st.op === "param_set") {
        assertEq(octx, "rc", ex.param_set(st.id, u64ToF64(hexToU64(st.val_hex))), st.want_rc);
      } else if (st.op === "table_commit") {
        if (st.vals_hex && st.vals_hex.length > 0) {
          const off = ex.table_stage_offset(st.tid);
          if (off < 0) fail(octx, `negative table_stage_offset(${st.tid})`);
          for (let i = 0; i < st.vals_hex.length; i++) {
            dv.setUint32(off + i * 4, hexToU32(st.vals_hex[i]), true);
          }
        }
        assertEq(octx, "rc", ex.table_commit(st.tid, st.n), st.want_rc);
      } else if (st.op === "bank_commit") {
        if (st.vals_hex && st.vals_hex.length > 0) {
          const off = ex.bank_stage_offset(st.bid);
          if (off < 0) fail(octx, `negative bank_stage_offset(${st.bid})`);
          for (let i = 0; i < st.vals_hex.length; i++) {
            dv.setFloat64(off + i * 8, u64ToF64(hexToU64(st.vals_hex[i])), true);
          }
        }
        assertEq(octx, "rc", ex.bank_commit(st.bid, st.n), st.want_rc);
      } else if (st.op === "seed_hdr") {
        const sb = c.slab_offset;
        if (variant === "shared") {
          Atomics.store(u32Mem, (sb + 128) >>> 2, st.prod >>> 0);
          Atomics.store(u32Mem, (sb + 256) >>> 2, st.cons >>> 0);
          Atomics.store(u32Mem, (sb + 260) >>> 2, st.pos >>> 0);
        } else {
          dv.setUint32(sb + 128, st.prod >>> 0, true);
          dv.setUint32(sb + 256, st.cons >>> 0, true);
          dv.setUint32(sb + 260, st.pos >>> 0, true);
        }
      } else if (st.op === "ring_push_n") {
        const mb = ex.mailbox_offset();
        const evs = st.events || [];
        for (let i = 0; i < evs.length; i++) {
          writeEvent(dv, mb + i * 24, evs[i]);
        }
        assertEq(octx, "rc", ex.ring_push_n(st.n), st.want_rc);
      } else if (st.op === "inject_ring_raw") {
        const slot = st.slot >>> 0;
        writeEvent(dv, c.ring_offset + slot * 24, st.event);
        const sb = c.slab_offset;
        if (variant === "shared") {
          Atomics.store(u32Mem, (sb + 128) >>> 2, st.new_prod >>> 0);
        } else {
          dv.setUint32(sb + 128, st.new_prod >>> 0, true);
        }
      } else if (st.op === "process") {
        const frames = st.frames >>> 0;
        const ins = st.inputs_hex || [];
        for (let ch = 0; ch < ins.length; ch++) {
          const ioOff = ex.io_in_offset(ch);
          const chArr = ins[ch];
          for (let f = 0; f < chArr.length; f++) {
            dv.setUint32(ioOff + f * 4, hexToU32(chArr[f]), true);
          }
        }
        const rc = ex.process(frames);
        assertEq(octx, "rc", rc, st.want_rc);
        if (st.want_outs_hex) {
          for (let ch = 0; ch < st.want_outs_hex.length; ch++) {
            const ioOff = ex.io_out_offset(ch);
            const wantCh = st.want_outs_hex[ch];
            for (let f = 0; f < wantCh.length; f++) {
              const gotHex = u32ToHex(dv.getUint32(ioOff + f * 4, true));
              if (gotHex !== wantCh[f]) {
                fail(octx, `out[ch=${ch}][f=${f}] got=0x${gotHex} want=0x${wantCh[f]}`);
              }
            }
          }
        }
      } else if (st.op === "check_pos") {
        assertEq(octx, "position", ex.position() >>> 0, st.want_pos >>> 0);
      } else if (st.op === "check_hdr") {
        const sb = c.slab_offset;
        assertEq(octx, "hdr.magic", dv.getUint32(sb + 0, true), 1347634241);
        assertEq(octx, "hdr.init", dv.getUint32(sb + 4, true), 1);
        assertEq(octx, "hdr.hash", dv.getBigUint64(sb + 8, true), BigInt(c.layout_hash));
        assertEq(octx, "hdr.size", dv.getUint32(sb + 16, true), c.slab_bytes);
        assertEq(octx, "hdr.prod", dv.getUint32(sb + 128, true), st.prod >>> 0);
        assertEq(octx, "hdr.cons", dv.getUint32(sb + 256, true), st.cons >>> 0);
        assertEq(octx, "hdr.pos", dv.getUint32(sb + 260, true), st.pos >>> 0);
        assertEq(octx, "position()", ex.position() >>> 0, st.pos >>> 0);
      } else if (st.op === "check_regions") {
        for (const reg of st.regions) {
          const base = reg.addr;
          for (let i = 0; i < reg.want_hex.length; i++) {
            let gotHex = "";
            if (reg.elem === "f32") {
              gotHex = u32ToHex(canonF32Bits(dv.getUint32(base + i * 4, true)));
            } else if (reg.elem === "f64") {
              gotHex = u64ToHex(canonF64Bits(dv.getBigUint64(base + i * 8, true)));
            } else if (reg.elem === "i32") {
              gotHex = u32ToHex(dv.getUint32(base + i * 4, true));
            } else if (reg.elem === "i64") {
              gotHex = u64ToHex(dv.getBigUint64(base + i * 8, true));
            } else if (reg.elem === "i16") {
              gotHex = dv.getUint16(base + i * 2, true).toString(16).padStart(4, "0");
            } else {
              fail(octx, `unknown elem ${reg.elem}`);
            }
            if (gotHex !== reg.want_hex[i]) {
              fail(octx, `region ${reg.name}[${i}] (${reg.elem}) got=0x${gotHex} want=0x${reg.want_hex[i]}`);
            }
          }
        }
      } else {
        fail(octx, `unknown op ${st.op}`);
      }
    }
  }
  return bytes.length;
}

let totalCases = 0;
let summary = [];
for (const c of spec.cases) {
  const bu = verifyCase(c, "unshared");
  const bs = verifyCase(c, "shared");
  totalCases += 2;
  summary.push(`${c.name}(u=${bu}B,s=${bs}B)`);
}
console.log(`[OK] wasm_oracle (${engine}): ${totalCases} modules bit-exact vs audio_rt.sched: ${summary.join(", ")}`);
