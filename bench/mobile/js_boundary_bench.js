#!/usr/bin/env node
/*
 * bench/mobile/js_boundary_bench.js -- Arm 4 & 5 driver (JS + Native C11
 * Boundary Proxy), docs/EXP-MOBILE.md section 7.1.
 *
 * TRUE RN-Fabric-style boundary proxy (ZERO am_vm bytecode execution!):
 *   1. JS runs update() and view() (and renderRow() for LazyList workloads),
 *      constructing real JS VNode objects with styles, props, event bindings,
 *      and children on every turn.
 *   2. JS serializes its VNode tree into a compact binary buffer and crosses
 *      the Node-API boundary via addon.stepJsTree(app, event, treeBuf, rowFn).
 *   3. C11 deserializes the JS VNode buffer into AmVNodeObj structs via an
 *      AmAotVTable bridge (NO am_vm bytecode is loaded or executed), runs the
 *      EXACT SAME C11 am_layout.c + am_reconcile.c + am_codec.c pipeline, and
 *      returns the exact AMBP patch bytes (byte-identical FNV-1a hashes vs
 *      Alien Release AOT, Alien Dev VM, and Alien Native!).
 *
 * Reported arm labels (honest):
 *   "JS+C11 Boundary Proxy (V8 JIT, modeled on RN Fabric;
 *    NOT upstream React Native or Yoga)"
 *   "JS+C11 Boundary Proxy (V8 --jitless sensitivity; NOT Hermes)"
 *
 * Usage:
 *   node [--jitless] bench/mobile/js_boundary_bench.js \
 *        <workload> <unused-ambc-path> <arm-label> <warm> <frames> <runs> \
 *        [--end-to-end]
 */
'use strict';

const path = require('path');

const rawAddonPath = process.env.AM_NAPI_ADDON || path.join(__dirname, '..', '..', 'am_napi_addon.node');
const addonPath = path.resolve(process.cwd(), rawAddonPath);
const addon = require(addonPath);

/* ------------------------------------------------------------------------- */
/* Workload table (must match bench_engine.c and native_bench.aln).          */
/* ------------------------------------------------------------------------- */

const WORKLOADS = {
    w1: { name: 'flex-layout-500',      drive: 'tap',    lazyListId: 0,  vpW: 5120, vpH: 20480 },
    w2: { name: 'tree-diff-1000',       drive: 'tap',    lazyListId: 0,  vpW: 5120, vpH: 20480 },
    w3: { name: 'lazy-list-10k-scroll', drive: 'scroll', lazyListId: 42, vpW: 5120, vpH: 10240 },
    w4: { name: 'single-row-bump-10k',  drive: 'tap',    lazyListId: 77, vpW: 5120, vpH:  1968 },
    w5: { name: 'streaming-chat-60fps', drive: 'tap',    lazyListId: 0,  vpW: 5120, vpH: 20480 },
};
for (const [k, v] of Object.entries(WORKLOADS)) {
    WORKLOADS[v.name] = v;
    v.id = k;
}

/* ------------------------------------------------------------------------- */
/* Protocol constants (must match ext/mobile/core/am_protocol.h).            */
/* ------------------------------------------------------------------------- */

const AM_AMEV_HDR_SIZE = 20;
const AM_AMEV_REC_HDR_SIZE = 44;
const AM_AMBP_HDR_SIZE = 20;
const AM_AMMQ_HDR_SIZE = 24;
const AM_AMMR_HDR_SIZE = 24;

const AM_EV_VIEWPORT = 1;
const AM_EV_TAP = 2;
const AM_EV_SCROLL = 6;

const AM_BP_BIND_EVENT = 0x0B;
const AM_BP_LIST_WINDOW = 0x0D;
const AM_STATUS_MEASURE_PENDING = 1;
const AM_STATUS_PATCH_PENDING = 2;

const AM_VIEW_VSTACK = 1;
const AM_VIEW_HSTACK = 2;
const AM_VIEW_TEXT = 4;
const AM_VIEW_BUTTON = 5;
const AM_VIEW_SCROLL_VIEW = 8;
const AM_VIEW_LAZY_LIST = 9;

const AM_PROP_TEXT = 100;
const AM_Q4_MAX = 536870911;

function writeU16LE(buf, off, v) { buf[off] = v & 0xff; buf[off + 1] = (v >>> 8) & 0xff; }
function writeU32LE(buf, off, v) {
    buf[off] = v & 0xff;
    buf[off + 1] = (v >>> 8) & 0xff;
    buf[off + 2] = (v >>> 16) & 0xff;
    buf[off + 3] = (v >>> 24) & 0xff;
}
function writeI32LE(buf, off, v) { writeU32LE(buf, off, v >>> 0); }
function writeI64LE(buf, off, big) {
    const n = BigInt(big);
    const lo = Number(n & 0xffffffffn);
    const hi = Number((n >> 32n) & 0xffffffffn);
    writeU32LE(buf, off, lo);
    writeU32LE(buf, off + 4, hi);
}
function readU16LE(buf, off) { return buf[off] | (buf[off + 1] << 8); }
function readU32LE(buf, off) {
    return (buf[off] | (buf[off + 1] << 8) | (buf[off + 2] << 16) | (buf[off + 3] << 24)) >>> 0;
}

/* ------------------------------------------------------------------------- */
/* Event synthesis (identical LE byte layout to bench_engine.c).             */
/* ------------------------------------------------------------------------- */

function buildEvent(viewEpoch, lastAppliedSeq, rec) {
    const buf = Buffer.alloc(AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE);
    buf.write('AMEV', 0, 'ascii');
    writeU16LE(buf, 4, 1);
    writeU16LE(buf, 6, 0);
    writeU32LE(buf, 8, viewEpoch);
    writeU32LE(buf, 12, lastAppliedSeq);
    writeU32LE(buf, 16, 1);
    const off = AM_AMEV_HDR_SIZE;
    buf[off] = rec.kind;
    buf[off + 1] = 0;
    writeU16LE(buf, off + 2, 0);
    writeU32LE(buf, off + 4, rec.target || 0);
    writeU32LE(buf, off + 8, rec.handler || 0);
    writeU32LE(buf, off + 12, rec.ts || 0);
    writeI64LE(buf, off + 16, rec.arg0 || 0);
    writeI32LE(buf, off + 24, rec.arg1 || 0);
    writeI32LE(buf, off + 28, rec.arg2 || 0);
    writeI32LE(buf, off + 32, rec.arg3 || 0);
    writeI32LE(buf, off + 36, rec.arg4 || 0);
    writeU32LE(buf, off + 40, rec.aux || 0);
    return buf;
}

function viewportEvent(viewEpoch, lastSeq, wQ4, hQ4, envGen) {
    return buildEvent(viewEpoch, lastSeq, {
        kind: AM_EV_VIEWPORT,
        arg0: 16, arg1: wQ4, arg2: hQ4, arg3: 0, arg4: 0,
        aux: envGen,
    });
}

function tapEvent(viewEpoch, lastSeq, node, handler, ts) {
    return buildEvent(viewEpoch, lastSeq, {
        kind: AM_EV_TAP, target: node, handler, ts,
        arg3: viewEpoch,
    });
}

function scrollEvent(viewEpoch, lastSeq, node, yQ4, vpH, gen, sampleSeq) {
    return buildEvent(viewEpoch, lastSeq, {
        kind: AM_EV_SCROLL, target: node, arg0: yQ4, arg1: vpH,
        arg3: viewEpoch, arg4: gen, aux: sampleSeq,
    });
}

/* ------------------------------------------------------------------------- */
/* Measurement reply (matches bench_engine.c formula exactly).               */
/* ------------------------------------------------------------------------- */

function buildMeasureReply(ammq, round, token, envGen) {
    const count = readU32LE(ammq, 20);
    const out = Buffer.alloc(AM_AMMR_HDR_SIZE + 12 * count);
    out.write('AMMR', 0, 'ascii');
    writeU16LE(out, 4, 1);
    writeU16LE(out, 6, round);
    writeI64LE(out, 8, token);
    writeU32LE(out, 16, envGen);
    writeU32LE(out, 20, count);
    let pos = AM_AMMQ_HDR_SIZE;
    for (let i = 0; i < count; i++) {
        const reqId = readU32LE(ammq, pos);
        const font = ammq.readInt32LE(pos + 8);
        const n = readU16LE(ammq, pos + 18);
        const reply = AM_AMMR_HDR_SIZE + 12 * i;
        writeU32LE(out, reply, reqId);
        writeI32LE(out, reply + 4, Math.floor(n * font / 2));
        writeI32LE(out, reply + 8, Math.floor(font * 5 / 4));
        pos += 20 + n;
    }
    return out;
}

/* ------------------------------------------------------------------------- */
/* FNV-1a over Uint8Array / Buffer using BigInt (deterministic).             */
/* ------------------------------------------------------------------------- */

const FNV_INIT = 0xcbf29ce484222325n;
const FNV_PRIME = 0x100000001b3n;
const MASK64 = 0xffffffffffffffffn;

function fnv1a(acc, buf) {
    let a = acc;
    for (let i = 0; i < buf.length; i++) {
        a = ((a ^ BigInt(buf[i])) * FNV_PRIME) & MASK64;
    }
    return a;
}

/* ------------------------------------------------------------------------- */
/* Compact binary serializer for JS VNode trees -> C11 AmAotVTable bridge.   */
/* ------------------------------------------------------------------------- */

function nodeByteSize(v) {
    let sz = 16; /* hdr(8) + key(8) */
    if (v.style !== null) sz += 68; /* 17 x i32 */
    const props = v.props;
    for (let i = 0; i < props.length; i++) {
        const p = props[i];
        sz += 4;
        if (p.isStr) sz += 2 + Buffer.byteLength(p.val, 'utf8');
        else sz += 4;
    }
    sz += v.binds.length * 5;
    if (v.extra !== null) sz += 1 + v.extra.length * 8;
    const ch = v.children;
    for (let i = 0; i < ch.length; i++) sz += nodeByteSize(ch[i]);
    return sz;
}

function writeNode(buf, off, v) {
    buf[off++] = v.kind;
    buf[off++] = v.style !== null ? 1 : 0;
    buf[off++] = v.props.length;
    buf[off++] = v.binds.length;
    buf[off++] = v.extra !== null ? 1 : 0;
    buf[off++] = 0;
    writeU16LE(buf, off, v.children.length); off += 2;
    writeI64LE(buf, off, v.key); off += 8;
    if (v.style !== null) {
        const s = v.style;
        for (let i = 0; i < 17; i++) { writeI32LE(buf, off, s[i]); off += 4; }
    }
    for (let i = 0; i < v.props.length; i++) {
        const p = v.props[i];
        writeU16LE(buf, off, p.id); off += 2;
        buf[off++] = p.isStr ? 1 : 0;
        buf[off++] = 0;
        if (p.isStr) {
            const blen = Buffer.byteLength(p.val, 'utf8');
            writeU16LE(buf, off, blen); off += 2;
            buf.write(p.val, off, blen, 'utf8'); off += blen;
        } else {
            writeI32LE(buf, off, p.val); off += 4;
        }
    }
    for (let i = 0; i < v.binds.length; i++) {
        const b = v.binds[i];
        buf[off++] = b.ev;
        writeU32LE(buf, off, b.handler); off += 4;
    }
    if (v.extra !== null) {
        buf[off++] = v.extra.length;
        for (let i = 0; i < v.extra.length; i++) { writeI64LE(buf, off, v.extra[i]); off += 8; }
    }
    for (let i = 0; i < v.children.length; i++) {
        off = writeNode(buf, off, v.children[i]);
    }
    return off;
}

function encodeVNode(v) {
    const buf = Buffer.allocUnsafe(nodeByteSize(v));
    const end = writeNode(buf, 0, v);
    if (end !== buf.length) throw new Error('encodeVNode length mismatch');
    return buf;
}

/* ------------------------------------------------------------------------- */
/* Exact JS VNode constructors matching workloads/w1..w5.aln byte-for-byte.  */
/* ------------------------------------------------------------------------- */

function mkStyle(w, h, padT, padR, padB, padL, gap, grow, shr, basis, align, just, self) {
    return [w, h, 0, AM_Q4_MAX, 0, AM_Q4_MAX, padT, padR, padB, padL, gap,
            grow, shr, basis, align, just, self];
}

function vText(key, style, text) {
    return {
        kind: AM_VIEW_TEXT, key, style,
        props: [{ id: AM_PROP_TEXT, isStr: true, val: text }],
        binds: [], extra: null, children: [],
    };
}

function vButton(key, style, label, handler) {
    return {
        kind: AM_VIEW_BUTTON, key, style,
        props: [{ id: AM_PROP_TEXT, isStr: true, val: label }],
        binds: [{ ev: AM_EV_TAP, handler }], extra: null, children: [],
    };
}

function vVStack(key, style, children) {
    return { kind: AM_VIEW_VSTACK, key, style, props: [], binds: [], extra: null, children };
}

function vHStack(key, style, children) {
    return { kind: AM_VIEW_HSTACK, key, style, props: [], binds: [], extra: null, children };
}

function vScrollView(key, style, children) {
    return { kind: AM_VIEW_SCROLL_VIEW, key, style, props: [], binds: [], extra: null, children };
}

function vLazyList(key, style, listId, total, itemH, baseOv, maxOv, scrollToY, scrollToSeq, scrollHandler) {
    const binds = scrollHandler !== 0 ? [{ ev: AM_EV_SCROLL, handler: scrollHandler }] : [];
    return {
        kind: AM_VIEW_LAZY_LIST, key, style, props: [], binds,
        extra: [listId, total, itemH, baseOv, maxOv, scrollToY, scrollToSeq],
        children: [],
    };
}

/* Styles matching workloads/w1..w5.aln exactly */
const W1_HSTACK_STYLE = mkStyle(-1, 240, 0, 0, 0, 0, 8, 1, 0, -1, 3, 0, 255);
const W1_ROOT_STYLE = mkStyle(-1, -1, 0, 0, 0, 0, 8, 1, 0, -1, 3, 0, 255);
const W1_BTN_STYLE = mkStyle(1600, 240, 0, 0, 0, 0, 0, 0, 0, -1, 3, 0, 255);

const W2_ROW_STYLE = mkStyle(-1, 48, 0, 0, 0, 0, 0, 0, 0, -1, 3, 0, 255);
const W2_STACK_STYLE = mkStyle(-1, -1, 0, 0, 0, 0, 0, 1, 0, -1, 3, 0, 255);
const W2_BTN_STYLE = mkStyle(-1, 48, 0, 0, 0, 0, 0, 0, 0, -1, 3, 0, 255);

const W4_BTN_STYLE = mkStyle(-1, 48, 0, 0, 0, 0, 0, 0, 0, -1, 3, 0, 255);
const W4_LIST_STYLE = mkStyle(-1, -1, 0, 0, 0, 0, 0, 1, 1, -1, 3, 0, 255);

const W5_MSG_STYLE = mkStyle(-1, 48, 8, 8, 8, 8, 0, 0, 0, -1, 3, 0, 255);
const W5_VSTACK_STYLE = mkStyle(-1, -1, 8, 8, 8, 8, 4, 1, 0, -1, 3, 0, 255);
const W5_SCROLL_STYLE = mkStyle(-1, -1, 0, 0, 0, 0, 0, 1, 0, -1, 3, 0, 255);
const W5_BTN_STYLE = mkStyle(-1, 48, 8, 8, 8, 8, 0, 0, 0, -1, 3, 0, 255);

function viewW1(state) {
    const tick = state.tick;
    const rootChildren = [vButton(2, W1_BTN_STYLE, 'Bump', 1)];
    for (let c = 0; c < 5; ++c) {
        const cpad = 16 + 16 * ((tick + c) % 3);
        const cstyle = mkStyle(-1, -1, cpad, cpad, cpad, cpad, 8, 1, 0, -1, 3, 0, 255);
        const rows = new Array(10);
        for (let r = 0; r < 10; ++r) {
            const rowIdx = c * 10 + r;
            const cells = new Array(9);
            for (let col = 0; col < 9; ++col) {
                const pad = 16 + 16 * ((tick + rowIdx + col) % 4);
                const cellStyle = mkStyle(1600, 240, pad, pad, pad, pad, 16, 1, 0, -1, 3, 0, 255);
                cells[col] = vText(rowIdx * 16 + col, cellStyle, 'C' + col);
            }
            rows[r] = vHStack(rowIdx, W1_HSTACK_STYLE, cells);
        }
        rootChildren.push(vVStack(10000 + c, cstyle, rows));
    }
    return vVStack(1, W1_ROOT_STYLE, rootChildren);
}

function viewW2(state) {
    const tick = state.tick;
    const rootChildren = [vButton(2, W2_BTN_STYLE, 'Bump', 1)];
    for (let g = 0; g < 5; ++g) {
        const children = new Array(100);
        for (let i = 0; i < 100; ++i) {
            const key = g * 1000 + ((i + tick) % 100);
            children[i] = vText(key, W2_ROW_STYLE, String(i));
        }
        rootChildren.push(vVStack(10000 + g, W2_STACK_STYLE, children));
    }
    return vVStack(1, W2_STACK_STYLE, rootChildren);
}

function viewW3(_state) {
    return vLazyList(1, null, 42, 10000, 640, 2, 4, 0, 0, 10);
}

function viewW4(_state) {
    return vVStack(1, null, [
        vButton(2, W4_BTN_STYLE, 'Bump', 1),
        vLazyList(3, W4_LIST_STYLE, 77, 10000, 640, 1, 2, 0, 0, 0),
    ]);
}

function viewW5(state) {
    const total = state.total;
    const n = Math.min(total, 64);
    const msgs = new Array(n);
    for (let i = 0; i < n; ++i) {
        const off = n - 1 - i;
        const id = total - off;
        msgs[i] = vText(id, W5_MSG_STYLE, 'Msg #' + id);
    }
    return vVStack(10, W5_SCROLL_STYLE, [
        vButton(3, W5_BTN_STYLE, 'Bump', 1),
        vScrollView(1, W5_SCROLL_STYLE, [
            vVStack(2, W5_VSTACK_STYLE, msgs),
        ]),
    ]);
}

function buildView(wid, state) {
    switch (wid) {
        case 'w1': return viewW1(state);
        case 'w2': return viewW2(state);
        case 'w3': return viewW3(state);
        case 'w4': return viewW4(state);
        case 'w5': return viewW5(state);
        default: throw new Error('bad workload: ' + wid);
    }
}

function updateState(wid, state, evKind, evHandler) {
    const bump = evKind === AM_EV_TAP && evHandler === 1;
    if (wid === 'w3') return state;
    return bump ? { tick: state.tick + 1, total: state.total + 1 } : state;
}

/* ------------------------------------------------------------------------- */
/* AMBP op skipper                                                           */
/* ------------------------------------------------------------------------- */

function skipOp(buf, pos, op) {
    switch (op) {
        case 0x01: return pos + 5;
        case 0x02: return pos + 4;
        case 0x03: {
            const d = buf[pos++];
            for (let i = 0; i < d; i++) {
                const tlen = readU16LE(buf, pos + 9);
                pos += 11 + tlen;
            }
            return pos;
        }
        case 0x04: return pos + 8;
        case 0x05: return pos + 4;
        case 0x06: return pos + 12;
        case 0x07: return pos + 12;
        case 0x08: return pos + 10;
        case 0x09: { const n = readU16LE(buf, pos + 6); return pos + 8 + n; }
        case 0x0A: return pos + 6;
        case 0x0B: return pos + 9;
        case 0x0C: return pos + 20;
        case 0x0D: return pos + 56;
        case 0x0E: return pos + 16;
        case 0x0F: return pos + 16;
        default: throw new Error('unknown AMBP op 0x' + op.toString(16));
    }
}

/* ------------------------------------------------------------------------- */
/* Run one workload once; ZERO am_vm bytecode executed.                      */
/* ------------------------------------------------------------------------- */

function runOnce(spec, warm, samples, endToEnd) {
    const wid = spec.id;
    const hasLazy = spec.lazyListId !== 0;
    const app = addon.createJsTreeApp({ hostPolicy: 0, hasLazyList: hasLazy });
    let trace = FNV_INIT;
    let lazyNodeId = 0;
    let scrollGen = 0;
    let tapNodeId = 0;
    let jsState = { tick: 0, total: 0 };
    const frameNs = new Array(samples);
    const totalTurns = warm + samples;

    const rowRenderer = hasLazy ? ((_lid, idx) => {
        const label = (wid === 'w3')
            ? ('Pulse ' + idx)
            : (idx === 0 ? ('Likes: ' + jsState.tick) : ('Row #' + idx));
        return encodeVNode(vText(idx, null, label));
    }) : null;

    for (let turn = 0; turn <= totalTurns; turn++) {
        const viewEpoch = addon.committedViewEpoch(app);
        const frameSeq = addon.committedFrameSeq(app);
        let event;
        let evKind = 0, evHandler = 0;
        if (turn === 0) {
            event = viewportEvent(viewEpoch, frameSeq, spec.vpW, spec.vpH, 1);
            evKind = AM_EV_VIEWPORT;
        } else if (spec.drive === 'scroll') {
            event = scrollEvent(viewEpoch, frameSeq, lazyNodeId,
                                turn * 11 * 640, spec.vpH, scrollGen, turn);
            evKind = AM_EV_SCROLL;
        } else {
            if (tapNodeId === 0) {
                throw new Error(`workload=${spec.name}: no OP_BIND_EVENT for (AM_EV_TAP, 1)`);
            }
            event = tapEvent(viewEpoch, frameSeq, tapNodeId, 1, turn);
            evKind = AM_EV_TAP;
            evHandler = 1;
        }

        const t0 = process.hrtime.bigint();
        jsState = updateState(wid, jsState, evKind, evHandler);
        const jsTree = buildView(wid, jsState);
        const treeBuf = encodeVNode(jsTree);
        let resp = addon.stepJsTree(app, event, treeBuf, rowRenderer);
        for (let round = 0; resp.status === AM_STATUS_MEASURE_PENDING && round < 16; round++) {
            const reply = buildMeasureReply(resp.ammq, resp.round, resp.pendingToken,
                                            resp.measureEnvGen);
            resp = addon.provideMeasuresJs(app, resp.pendingToken, reply, rowRenderer);
        }
        const tStep = process.hrtime.bigint() - t0;

        if (resp.status !== AM_STATUS_PATCH_PENDING) {
            throw new Error(`workload=${spec.name} turn=${turn} unexpected status=${resp.status}`);
        }
        const patch = resp.patch;
        const opCount = readU32LE(patch, 16);
        let pos = AM_AMBP_HDR_SIZE;
        for (let j = 0; j < opCount; j++) {
            const op = patch[pos++];
            if (op === AM_BP_LIST_WINDOW) {
                const nodeId = readU32LE(patch, pos);
                const listId = readU32LE(patch, pos + 4);
                const scrollGenF = readU32LE(patch, pos + 48);
                if (spec.lazyListId !== 0 && listId === spec.lazyListId) {
                    lazyNodeId = nodeId;
                    scrollGen = scrollGenF;
                }
                pos += 56;
            } else if (op === AM_BP_BIND_EVENT) {
                const nodeId = readU32LE(patch, pos);
                const evK = patch[pos + 4];
                const handlerId = readU32LE(patch, pos + 5);
                if (turn === 0 && evK === AM_EV_TAP && handlerId === 1) {
                    tapNodeId = nodeId;
                }
                pos += 9;
            } else {
                pos = skipOp(patch, pos, op);
            }
        }
        if (turn > warm && opCount === 0) {
            throw new Error(`workload=${spec.name} turn=${turn} emitted 0 ops; benchmark is a no-op`);
        }
        trace = fnv1a(trace, patch);

        let tE2E = 0n;
        if (endToEnd) {
            const a0 = process.hrtime.bigint();
            addon.applyPatch(app, patch, resp.measureEnvGen);
            tE2E = process.hrtime.bigint() - a0;
        }
        const t1 = process.hrtime.bigint();
        const cs = addon.commit(app, resp.pendingToken);
        const tCommit = process.hrtime.bigint() - t1;
        if (cs !== 0) throw new Error(`commit failed rc=${cs}`);
        if (turn > warm) frameNs[turn - warm - 1] = Number(tStep + tE2E + tCommit);
    }
    const stats = addon.stats(app);
    return { trace, frameNs, stats };
}

function main() {
    const args = process.argv.slice(2);
    if (args.length < 6) {
        console.error('usage: node [--jitless] js_boundary_bench.js <wl> <ambc> <arm> <warm> <frames> <runs> [--end-to-end]');
        process.exit(1);
    }
    const spec = WORKLOADS[args[0]];
    if (!spec) { console.error('unknown workload:', args[0]); process.exit(1); }
    const armLabel = args[2];
    const warm = parseInt(args[3], 10);
    const frames = parseInt(args[4], 10);
    const runs = parseInt(args[5], 10);
    const endToEnd = args.includes('--end-to-end');

    const all = [];
    const runMeds = [];
    let refTrace = null;
    let peakArena = 0, stateCopied = 0, treeCopied = 0, lastBytes = 0, lastOps = 0;

    for (let r = 0; r < runs; r++) {
        const res = runOnce(spec, warm, frames, endToEnd);
        if (refTrace === null) refTrace = res.trace;
        else if (res.trace !== refTrace) {
            throw new Error(`non-deterministic trace on run ${r}`);
        }
        for (let i = 0; i < res.frameNs.length; i++) all.push(res.frameNs[i]);
        const sortedRun = res.frameNs.slice().sort((a, b) => a - b);
        runMeds.push(sortedRun[Math.floor((sortedRun.length - 1) / 2)]);
        if (res.stats.frameArenaPeak > peakArena) peakArena = res.stats.frameArenaPeak;
        stateCopied = res.stats.stateBytesCopied;
        treeCopied = res.stats.treeBytesCopied;
        lastBytes = res.stats.lastPatchBytes;
        lastOps = res.stats.lastPatchOps;
    }

    all.sort((a, b) => a - b);
    runMeds.sort((a, b) => a - b);
    const n = all.length;
    const p50 = all[Math.floor((n - 1) * 50 / 100)];
    const p95 = all[Math.floor((n - 1) * 95 / 100)];
    const p99 = all[Math.floor((n - 1) * 99 / 100)];
    const medRun = runMeds[Math.floor((runMeds.length - 1) / 2)];
    const hex = refTrace.toString(16).padStart(16, '0');

    console.log(JSON.stringify({
        arm: armLabel,
        workload: spec.name,
        mode: 'js-boundary-proxy',
        end_to_end: endToEnd,
        warm, frames, runs,
        trace_fnv1a: hex,
        frame_arena_peak_bytes: peakArena,
        state_bytes_copied: stateCopied,
        tree_bytes_copied: treeCopied,
        last_patch_bytes: lastBytes,
        last_patch_ops: lastOps,
        p50_ns: Math.round(p50),
        p95_ns: Math.round(p95),
        p99_ns: Math.round(p99),
        median_run_p50_ns: Math.round(medRun),
    }));
}

main();
