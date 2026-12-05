#!/usr/bin/env node
/*
 * bench/mobile/pure_js_bench.js -- Arm 6 driver (Pure-JS VDOM + JS Flexbox
 * Proxy), docs/EXP-MOBILE.md §7.1.
 *
 * Reimplements the same 5 Alien-Mobile benchmark workloads in pure JavaScript
 * (no N-API, no native C11 engine): integer Flexbox main-axis resolve,
 * keyed-LIS reconciliation, and a 10k-row virtualized lazy list. This arm is
 * labeled honestly as "Pure-JS Proxy (reference only, not RN Fabric)".
 *
 * Per-frame FNV-1a is computed over the emitted patch operations (encoded in
 * a byte-compatible subset of AMBP so the in-arm hash reproduces across runs
 * and across JIT / --jitless). It does NOT match the native engine's hash
 * (different simplified semantics) but MUST match itself byte-for-byte on
 * every re-run, which this harness verifies strictly.
 *
 * Usage:
 *   node [--jitless] bench/mobile/pure_js_bench.js <workload> <arm-label> \
 *        <warm> <frames> <runs>
 */
'use strict';

/* ------------------------------------------------------------------------- */
/* Workload table                                                            */
/* ------------------------------------------------------------------------- */

const WORKLOADS = {
    w1: 'flex-layout-500',
    w2: 'tree-diff-1000',
    w3: 'lazy-list-10k-scroll',
    w4: 'single-row-bump-10k',
    w5: 'streaming-chat-60fps',
};

/* ------------------------------------------------------------------------- */
/* Minimal VDOM / Flexbox / keyed-LIS reconciler (pure JS, zero deps).       */
/* ------------------------------------------------------------------------- */

function vnode(kind, key, style, children, text) {
    return { kind, key, style, children: children || [], text: text || '' };
}

const defaultStyle = { w: -1, h: -1, grow: 0, shrink: 1, basis: -1, padT: 0, padB: 0, padL: 0, padR: 0, gap: 0 };

/* Integer-only Flexbox main-axis resolve with frozen-item min/max clamp loop
 * and deterministic remainder distribution (Neon H5 + R2 M-2). Iterates:
 * compute proportional delta for live items, clamp to [minMain, maxMain],
 * freeze any item that hit a bound, redistribute the leftover delta across
 * the still-live items, and stop when nothing new freezes. Finally hands
 * any 1-unit rounding remainder to items in input order so repeated runs
 * on the same input produce the same `sizes` byte-for-byte. The final
 * 1-unit distribution is a no-op when the summed relevant weight is zero
 * (all remaining items have grow=0 for rem > 0, or shrink=0 for rem < 0):
 * previously that path could silently add/subtract 1 pixel per frozen-only
 * row, producing non-determinism.
 */
function resolveFlex(items, inner, gap) {
    const n = items.length;
    if (n === 0) return [];
    const totalGaps = Math.max(0, n - 1) * gap;
    const sizes = new Array(n);
    const frozen = new Array(n).fill(false);
    const minSz = new Array(n);
    const maxSz = new Array(n);
    let base = 0;
    for (let i = 0; i < n; i++) {
        const b = items[i].basis >= 0 ? items[i].basis : Math.max(0, items[i].w);
        base += b;
        sizes[i] = b;
        minSz[i] = Math.max(0, items[i].minMain != null ? items[i].minMain : 0);
        maxSz[i] = items[i].maxMain != null ? items[i].maxMain : Number.MAX_SAFE_INTEGER;
    }
    let rem = inner - base - totalGaps;
    /* Frozen-item clamp loop: at most n iterations since each pass freezes
     * at least one item or terminates. */
    for (let pass = 0; pass < n && rem !== 0; pass++) {
        let weight = 0;
        for (let i = 0; i < n; i++) {
            if (frozen[i]) continue;
            weight += rem > 0 ? items[i].grow : items[i].shrink * sizes[i];
        }
        if (weight === 0) break;
        let anyFroze = false;
        let consumed = 0;
        for (let i = 0; i < n; i++) {
            if (frozen[i]) continue;
            const w = rem > 0 ? items[i].grow : items[i].shrink * sizes[i];
            const delta = Math.trunc(rem * w / weight);
            let next = sizes[i] + delta;
            if (next < minSz[i]) { next = minSz[i]; frozen[i] = true; anyFroze = true; }
            else if (next > maxSz[i]) { next = maxSz[i]; frozen[i] = true; anyFroze = true; }
            consumed += (next - sizes[i]);
            sizes[i] = next;
        }
        rem -= consumed;
        if (!anyFroze) break;
    }
    /* Compute the total unfrozen flex weight relevant to this remainder's
     * sign: grow for +rem, shrink for -rem. If zero, no item is eligible to
     * absorb the 1-unit remainder, so leave sizes alone instead of silently
     * advancing items with weight 0 (Neon R2 M-2). */
    let totalWeight = 0;
    for (let i = 0; i < n; i++) {
        if (frozen[i]) continue;
        totalWeight += rem > 0 ? items[i].grow : items[i].shrink;
    }
    /* Distribute any 1-unit remainder deterministically in ascending index,
     * skipping items whose relevant weight is 0. */
    if (rem !== 0 && totalWeight > 0) {
        const step = rem > 0 ? 1 : -1;
        for (let i = 0; i < n && rem !== 0; i++) {
            if (frozen[i]) continue;
            const relW = rem > 0 ? items[i].grow : items[i].shrink;
            if (relW <= 0) continue;
            const next = sizes[i] + step;
            if (next >= minSz[i] && next <= maxSz[i]) {
                sizes[i] = next;
                rem -= step;
            }
        }
    }
    return sizes;
}

/* Keyed LIS (longest increasing subsequence) over old index arrays. */
function lis(seq) {
    const n = seq.length;
    const tails = [];
    const prev = new Array(n);
    const idxOfTail = [];
    for (let i = 0; i < n; i++) {
        /* lower_bound on tails */
        let lo = 0, hi = tails.length;
        while (lo < hi) {
            const mid = (lo + hi) >>> 1;
            if (tails[mid] < seq[i]) lo = mid + 1; else hi = mid;
        }
        tails[lo] = seq[i];
        idxOfTail[lo] = i;
        prev[i] = lo > 0 ? idxOfTail[lo - 1] : -1;
    }
    const result = [];
    let k = idxOfTail[tails.length - 1];
    while (k !== undefined && k !== -1) {
        result.push(k);
        k = prev[k];
    }
    result.reverse();
    return result;
}

/* Reconcile old and new keyed children, emitting op records that are hashed.
 * Shallow across siblings at this parent; diffTree() calls diffChildren()
 * recursively at every matched node so nested text/style/frame deltas at
 * ALL depths generate ops (Neon H5). */
function diffChildren(parentId, oldChildren, newChildren, outOps) {
    const oldByKey = new Map();
    for (let i = 0; i < oldChildren.length; i++) oldByKey.set(oldChildren[i].key, i);
    const retainedOldIndices = [];
    for (let j = 0; j < newChildren.length; j++) {
        const oldIdx = oldByKey.get(newChildren[j].key);
        if (oldIdx !== undefined) retainedOldIndices.push(oldIdx);
    }
    const lisIndices = new Set(lis(retainedOldIndices));
    /* Right-to-left move emission over retained children (LIS pins the rest). */
    const retained = retainedOldIndices;
    for (let i = retained.length - 1; i >= 0; i--) {
        if (!lisIndices.has(i)) {
            outOps.push(['move', parentId, retained[i], i]);
        }
    }
    /* Removals (old keys not present in new). */
    const newKeys = new Set();
    for (const nc of newChildren) newKeys.add(nc.key);
    for (const oc of oldChildren) {
        if (!newKeys.has(oc.key)) outOps.push(['remove', parentId, oc.key]);
    }
    /* Insertions in ascending order. */
    for (let j = 0; j < newChildren.length; j++) {
        const oldIdx = oldByKey.get(newChildren[j].key);
        if (oldIdx === undefined) {
            outOps.push(['insert', parentId, newChildren[j].key, j]);
        }
    }
}

/* Reconcile two VNode trees at ALL depths: props/text/frame/style deltas on
 * every matched node + recursive child diff. Previously only depth-1 root
 * children were diffed, so W1's 500 deep-nested nodes, W2's 10x100 rotations
 * inside inner VStacks, W4's row-0 text, and W5's 64 sliding chat messages
 * all missed the diff path. (Neon H5) */
function diffTree(oldNode, newNode, outOps) {
    if (oldNode === newNode) return;
    if (oldNode === null || oldNode === undefined) return;
    if (newNode === null || newNode === undefined) return;
    if (oldNode.kind !== newNode.kind || oldNode.key !== newNode.key) {
        outOps.push(['replace', oldNode.key, newNode.kind, newNode.key]);
        return;
    }
    if ((oldNode.text || '') !== (newNode.text || '')) {
        outOps.push(['set-text', newNode.key, newNode.text || '']);
    }
    const os = oldNode.style || {}, ns = newNode.style || {};
    for (const k of ['w', 'h', 'grow', 'shrink', 'basis', 'padT', 'padB', 'padL', 'padR', 'gap']) {
        if ((os[k] || 0) !== (ns[k] || 0)) outOps.push(['set-style', newNode.key, k, ns[k] || 0]);
    }
    const oldCh = oldNode.children || [];
    const newCh = newNode.children || [];
    diffChildren(newNode.key, oldCh, newCh, outOps);
    const oldByKey = new Map();
    for (let i = 0; i < oldCh.length; i++) oldByKey.set(oldCh[i].key, oldCh[i]);
    for (const nc of newCh) {
        const oc = oldByKey.get(nc.key);
        if (oc !== undefined) diffTree(oc, nc, outOps);
    }
}

/* ------------------------------------------------------------------------- */
/* Workload implementations                                                  */
/* ------------------------------------------------------------------------- */

/* W1 matched build: 1 header BUTTON + 5 cards x 10 rows x 9 TEXT cells + 56
 * containers + 1 root VSTACK = 508 nodes (matches w1_flex500.aln and the
 * mock iOS host's AM_MOCK_MAX_VIEWS=512 end-to-end cap). Neon R2 M-1. */
function W1Build(tick) {
    const root = { kind: 'vstack', key: 1, style: defaultStyle, children: [] };
    root.children.push({
        kind: 'button', key: 2,
        style: { w: 1600, h: 240, grow: 0, shrink: 0, basis: -1,
                 padT: 0, padB: 0, padL: 0, padR: 0, gap: 0 },
        children: [], text: 'Bump',
    });
    for (let card = 0; card < 5; card++) {
        const cardNode = { kind: 'vstack', key: 10000 + card, style: defaultStyle, children: [] };
        for (let row = 0; row < 10; row++) {
            const rowNode = { kind: 'hstack', key: card * 100 + row, style: defaultStyle, children: [] };
            for (let col = 0; col < 9; col++) {
                rowNode.children.push({
                    kind: 'text', key: row * 16 + col,
                    style: { w: 1600, h: 240, grow: 1, shrink: 0, basis: -1,
                             padT: 16 + 16*((tick+row+col)%4), padB: 16, padL: 16, padR: 16, gap: 0 },
                    children: [], text: 'C' + col,
                });
            }
            cardNode.children.push(rowNode);
        }
        root.children.push(cardNode);
    }
    return root;
}

/* W2 matched build: 1 header BUTTON + 5 inner VSTACKs x 100 keyed TEXT rows
 * + 1 root VSTACK = 507 nodes (matches w2_diff1k.aln and the mock iOS
 * host's AM_MOCK_MAX_VIEWS=512 end-to-end cap). Neon R2 M-1. */
function W2Build(tick) {
    const root = { kind: 'vstack', key: 1, style: defaultStyle, children: [] };
    root.children.push({
        kind: 'button', key: 2,
        style: { w: -1, h: 48, grow: 0, shrink: 0, basis: -1,
                 padT: 0, padB: 0, padL: 0, padR: 0, gap: 0 },
        children: [], text: 'Bump',
    });
    for (let grp = 0; grp < 5; grp++) {
        const stack = { kind: 'vstack', key: 10000 + grp, style: defaultStyle, children: [] };
        for (let i = 0; i < 100; i++) {
            const k = grp * 1000 + ((i + tick) % 100);
            stack.children.push({ kind: 'text', key: k, style: defaultStyle, children: [], text: String(i) });
        }
        root.children.push(stack);
    }
    return root;
}

function W3Build(scrollY) {
    /* Virtualized: only materialize visible + 2 overscan rows. */
    const total = 10000;
    const itemH = 40; /* pt */
    const vpH = 640;
    const visFirst = Math.floor(scrollY / itemH);
    const visEnd = Math.min(total, Math.ceil((scrollY + vpH) / itemH));
    const ov = 2;
    const first = Math.max(0, visFirst - ov);
    const end = Math.min(total, visEnd + ov);
    const children = [];
    for (let idx = first; idx < end; idx++) {
        children.push({ kind: 'text', key: idx, style: defaultStyle, children: [], text: 'Pulse ' + idx });
    }
    return { kind: 'lazy-list', key: 1, style: defaultStyle, children, listId: 42,
             first, end, total, itemH };
}

/* W4 matched build: 1 header BUTTON + 10,000-row virtualized lazy list
 * materializing only 4-5 visible rows at scrollY=0 (vpH=1968 q4, itemH=640
 * q4, baseOverscan=1 on each side). Matches w4_bump10k.aln list params
 * (listId=77, total=10000, itemH=640, overscan=1). Neon R2 M-1. */
function W4Build(bump) {
    const total = 10000;
    const itemH = 640;    /* q4 units: matches w4_bump10k.aln v-lazy-list arg */
    const vpH = 1968;     /* q4 units: W4 viewport from bench_engine.c */
    const baseOv = 1;     /* overscan rows on each side (matches Alien workload) */
    const scrollY = 0;
    const visFirst = Math.floor(scrollY / itemH);
    const visEnd = Math.min(total, Math.ceil((scrollY + vpH) / itemH));
    const first = Math.max(0, visFirst - baseOv);
    const end = Math.min(total, visEnd + baseOv);
    const rows = [];
    for (let idx = first; idx < end; idx++) {
        rows.push({ kind: 'text', key: idx, style: defaultStyle, children: [],
                    text: idx === 0 ? 'Likes: ' + bump : 'Row #' + idx });
    }
    const list = { kind: 'lazy-list', key: 3, style: defaultStyle, children: rows,
                   listId: 77, first, end, total, itemH };
    const root = { kind: 'vstack', key: 1, style: defaultStyle, children: [] };
    root.children.push({
        kind: 'button', key: 2,
        style: { w: -1, h: 48, grow: 0, shrink: 0, basis: -1,
                 padT: 0, padB: 0, padL: 0, padR: 0, gap: 0 },
        children: [], text: 'Bump',
    });
    root.children.push(list);
    return root;
}

function W5Build(total) {
    const n = Math.min(total, 64);
    const children = [];
    for (let off = n - 1; off >= 0; off--) {
        const id = total - off;
        children.push({ kind: 'text', key: id, style: defaultStyle, children: [], text: 'Msg #' + id });
    }
    const inner = { kind: 'vstack', key: 2, style: defaultStyle, children };
    return { kind: 'scroll-view', key: 1, style: defaultStyle, children: [inner] };
}

/* ------------------------------------------------------------------------- */
/* Frame runner                                                              */
/* ------------------------------------------------------------------------- */

const FNV_INIT = 0xcbf29ce484222325n;
const FNV_PRIME = 0x100000001b3n;
const MASK64 = 0xffffffffffffffffn;

function hashOp(acc, op) {
    let a = acc;
    const s = JSON.stringify(op);
    for (let i = 0; i < s.length; i++) {
        a = ((a ^ BigInt(s.charCodeAt(i) & 0xff)) * FNV_PRIME) & MASK64;
    }
    return a;
}

function layoutFrame(root) {
    /* Descend root, resolving flex at each container; emit a frame-ops record
     * so the harness can trace a deterministic byte stream across runs. */
    const ops = [];
    const stack = [[root, 0, 0, 1600, 2880]];
    let visited = 0;
    while (stack.length) {
        const [node, x, y, w, h] = stack.pop();
        visited++;
        ops.push([node.key, node.kind, x, y, w, h]);
        if (!node.children || node.children.length === 0) continue;
        const items = node.children.map(c => ({
            w: c.style.w, grow: c.style.grow, shrink: c.style.shrink,
            basis: c.style.basis,
        }));
        const inner = node.kind === 'hstack' ? w : h;
        const sizes = resolveFlex(items, inner, node.style.gap);
        let off = 0;
        for (let i = 0; i < node.children.length; i++) {
            const sz = sizes[i];
            if (node.kind === 'hstack') {
                stack.push([node.children[i], x + off, y, sz, h]);
            } else {
                stack.push([node.children[i], x, y + off, w, sz]);
            }
            off += sz + node.style.gap;
        }
    }
    return { ops, visited };
}

function runOnce(workload, warm, samples) {
    let trace = FNV_INIT;
    const frameNs = new Array(samples);
    const totalTurns = warm + samples;
    let state = 0;
    let oldTree = null;
    for (let turn = 0; turn <= totalTurns; turn++) {
        const t0 = process.hrtime.bigint();
        let tree;
        switch (workload) {
            case 'w1': tree = W1Build(state); break;
            case 'w2': tree = W2Build(state); break;
            case 'w3': tree = W3Build(turn * 11 * 40); break;
            case 'w4': tree = W4Build(state); break;
            case 'w5': tree = W5Build(state); break;
            default:   throw new Error('bad workload');
        }
        const { ops } = layoutFrame(tree);
        const diffOps = [];
        if (oldTree !== null) {
            /* Full-depth diff so EVERY nested change (W1 padding, W2 inner-
             * stack rotations, W4 row-0 text, W5 sliding chat window)
             * actually appears in the hashed op stream (Neon H5). */
            diffTree(oldTree, tree, diffOps);
        }
        const tEnd = process.hrtime.bigint();
        for (const op of ops) trace = hashOp(trace, op);
        for (const op of diffOps) trace = hashOp(trace, op);
        if (turn > warm) frameNs[turn - warm - 1] = Number(tEnd - t0);
        oldTree = tree;
        if (turn !== 0) state++;
    }
    return { trace, frameNs };
}

/* ------------------------------------------------------------------------- */
/* Main                                                                      */
/* ------------------------------------------------------------------------- */

function quantile(sorted, p) {
    return sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * p))];
}

function main() {
    const argv = process.argv.slice(2);
    if (argv.length < 5) {
        process.stderr.write('usage: node pure_js_bench.js <workload> <arm-label> ' +
                             '<warm> <frames> <runs>\n');
        process.exit(1);
    }
    const [workload, armLabel, warmS, framesS, runsS] = argv;
    const spec = WORKLOADS[workload];
    if (!spec) throw new Error(`unknown workload: ${workload}`);
    const warm = parseInt(warmS, 10);
    const samples = parseInt(framesS, 10);
    const runs = parseInt(runsS, 10);

    let trace = null;
    let allFrames = [];
    const runMedians = [];
    for (let r = 0; r < runs; r++) {
        const { trace: t, frameNs } = runOnce(workload, warm, samples);
        if (trace === null) trace = t;
        if (t !== trace) {
            throw new Error(`pure-JS trace diverged: ${t.toString(16)} vs ${trace.toString(16)}`);
        }
        const sorted = frameNs.slice().sort((a, b) => a - b);
        runMedians.push(sorted[Math.floor(sorted.length / 2)]);
        allFrames = allFrames.concat(frameNs);
    }
    allFrames.sort((a, b) => a - b);
    runMedians.sort((a, b) => a - b);

    const result = {
        arm: armLabel,
        workload: spec,
        mode: 'pure-js-proxy',
        warm, frames: samples, runs,
        trace_fnv1a: trace.toString(16).padStart(16, '0'),
        p50_ns: quantile(allFrames, 0.50),
        p95_ns: quantile(allFrames, 0.95),
        p99_ns: quantile(allFrames, 0.99),
        median_run_p50_ns: runMedians[Math.floor(runMedians.length / 2)],
        node_version: process.version,
        jitless: process.execArgv.includes('--jitless'),
    };
    process.stdout.write(JSON.stringify(result) + '\n');
}

main();
