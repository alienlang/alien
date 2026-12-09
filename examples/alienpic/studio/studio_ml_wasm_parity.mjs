// examples/alienpic/studio/studio_ml_wasm_parity.mjs
// Verifies Wave 3 ml_mobile Wasm32 SIMD128 + browser loader (ext/ml_mobile/ampk_wasm_loader.js)
// produces BIT-EXACT tokenization, 2-step KV-cached greedy decode tokens, and IEEE-754 f32
// top-logit hex bits matching native C11 ampk_ffi.c across ALL 3 AlienPic Studio text families
// (Llama 3.2, Qwen3, and Family-3 SmolLM2 sparse single-byte BPE), with zero memory leaks.
//
// Usage: node studio_ml_wasm_parity.mjs LOADER_JS SIMD_WASM GOLDEN_JSON LLAMA_AMPK QWEN3_AMPK SMOL_AMPK
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const [loaderPath, simdPath, goldenPath, llamaPath, qwen3Path, smolPath] = process.argv.slice(2);
if (!loaderPath || !simdPath || !goldenPath || !llamaPath || !qwen3Path || !smolPath) {
  console.error('usage: studio_ml_wasm_parity.mjs LOADER SIMD_WASM GOLDEN_JSON LLAMA QWEN3 SMOL');
  process.exit(2);
}

const AmpkWasm = require(path.resolve(loaderPath));
const simdBytes = new Uint8Array(fs.readFileSync(simdPath));
const golden = JSON.parse(fs.readFileSync(goldenPath, 'utf8'));
const llamaBytes = new Uint8Array(fs.readFileSync(llamaPath));
const qwen3Bytes = new Uint8Array(fs.readFileSync(qwen3Path));
const smolBytes = new Uint8Array(fs.readFileSync(smolPath));

function assert(cond, msg) {
  if (!cond) {
    console.error('[FAIL] studio_ml_wasm_parity: ' + msg);
    process.exit(1);
  }
}

function logitHex(logits, idx) {
  const dv = new DataView(new ArrayBuffer(4));
  dv.setFloat32(0, logits[idx], true);
  return dv.getUint32(0, true).toString(16).padStart(8, '0');
}

const greedy = { temperature: 0, topK: 1, topP: 1.0, minP: 0.0, repetitionPenalty: 1.0, seed: 42 };

async function verifyFamily(rt, name, bytes, promptBytes, prefillN, wantG, seed, checkReplay) {
  assert(Array.isArray(wantG.toks) && wantG.toks.length >= prefillN, `${name}: missing native C11 toks golden`);
  assert(typeof wantG.t1 === 'number' && typeof wantG.l1 === 'string' &&
         typeof wantG.t2 === 'number' && typeof wantG.l2 === 'string',
         `${name}: missing native C11 2-step decode golden`);
  const memBefore = rt.e.memory.buffer.byteLength;
  await rt.open(bytes, { ctxLen: 64, nThreads: 1 });
  const toks = Array.from(rt.tokenize(promptBytes, true));
  assert(toks.length === wantG.toks.length && toks.every((v, i) => v === wantG.toks[i]),
         `${name}: tokenize C11 vs Wasm32 mismatch got=[${toks}] want=[${wantG.toks}]`);
  rt.prefill(toks.slice(0, prefillN));
  const samp = { ...greedy, seed };
  const t1 = rt.decode(samp);
  const l1 = logitHex(rt.logits(), t1);
  assert(t1 === wantG.t1 && l1 === wantG.l1,
         `${name}: step-1 C11 vs Wasm32 mismatch got=(${t1},0x${l1}) want=(${wantG.t1},0x${wantG.l1})`);
  const t2 = rt.decode(samp);
  const l2 = logitHex(rt.logits(), t2);
  assert(t2 === wantG.t2 && l2 === wantG.l2,
         `${name}: step-2 C11 vs Wasm32 mismatch got=(${t2},0x${l2}) want=(${wantG.t2},0x${wantG.l2})`);
  if (checkReplay) {
    // SmolLM2-specific: verify U+40000 (0xF1 0x80 0x80 0x80) absent-byte drop against C11 golden
    // and verify KV-cache reset(2)+append(259) bit-exact 2-step replay in Wasm32.
    assert(Array.isArray(wantG.f1_toks) && wantG.f1_toks.length === 5, `${name}: missing native C11 f1_toks golden`);
    const f1Bytes = new Uint8Array([
      ...Buffer.from('<|im_start|>'), 0xF1, 0x80, 0x80, 0x80, ...Buffer.from('<|im_end|>'),
    ]);
    const f1Toks = Array.from(rt.tokenize(f1Bytes, true));
    assert(JSON.stringify(f1Toks) === JSON.stringify(wantG.f1_toks),
           `${name}: U+40000 sparse-byte C11 vs Wasm32 mismatch: got=[${f1Toks}] want=[${wantG.f1_toks}]`);
    rt.reset(2);
    rt.append(259);
    const r1 = rt.decode(samp), rl1 = logitHex(rt.logits(), r1);
    const r2 = rt.decode(samp), rl2 = logitHex(rt.logits(), r2);
    assert(r1 === t1 && rl1 === l1 && r2 === t2 && rl2 === l2,
           `${name}: reset(2)+append(259) Wasm32 replay diverged`);
  }
  rt.close();
  assert(rt.retainedBytes() === memBefore,
         `${name}: retainedBytes=${rt.retainedBytes()} != baseline=${memBefore} after close()`);
  const memAfter = rt.e.memory.buffer.byteLength;
  assert(memAfter === memBefore, `${name}: unexpected memory growth ${memBefore} -> ${memAfter}`);
}

async function main() {
  const rt = await AmpkWasm.instantiate({ simd128: simdBytes }, { memoryCeiling: 128 * 1024 * 1024 });
  assert(rt.tier === 'wasm_simd128', 'expected wasm_simd128 tier, got ' + rt.tier);

  await verifyFamily(rt, 'Llama-3.2', llamaBytes,
    Buffer.from('<|begin_of_text|>Mars Mars<|eot_id|>'), 3, golden.llama, 42, false);
  await verifyFamily(rt, 'Qwen3', qwen3Bytes,
    Buffer.from('<|im_start|>Europa<|im_end|>'), 2, golden.qwen3, 7, false);
  const smolPrompt = new Uint8Array([
    ...Buffer.from('<|im_start|>!'), 0x04, ...Buffer.from('!Mars<|im_end|>'),
  ]);
  await verifyFamily(rt, 'SmolLM2', smolBytes,
    smolPrompt, 3, golden.smollm2, 19, true);

  console.log('[PASS] studio ml_mobile Wave 3 Wasm32 SIMD128 vs C11 bit-exact parity (Llama 3.2 + Qwen3 + SmolLM2: native toks + 2-step decode/logits 0 ULP, SmolLM2 KV reset replay, 0 B growth)');
}

main().catch((e) => {
  console.error('[FAIL] studio_ml_wasm_parity:', e);
  process.exit(1);
});
