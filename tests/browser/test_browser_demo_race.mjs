// Proxy-race regressions for the AlienBrowser web shell, run by tests/browser/run_browser_tests.aln (gate 6).
// raceProxyAttempts must keep the page the user is already reading: once one gateway's stream has rendered a
// partial, a sibling that finishes first (Jina reader mode against raw HTML, or the reverse) cannot replace it,
// and is used only if the claimed stream then fails.
import assert from "node:assert/strict";
import { hasLiveFrame, isUnknownControlReply, raceProxyAttempts, readBoundedBytes, rekeyFormValsForGen, resetFieldForNewHtml, resolveFollowHref } from "../../examples/alien_browser/web/browser_demo.mjs";

const tick = () => new Promise((r) => setTimeout(r, 0));

// Scripted attempts: each exposes partial(), ok(page) and fail(err) to drive the race step by step.
function scripted(names) {
  const ctl = {};
  const attempts = names.map((name) => ({ name }));
  const start = (a, signal, emit) => new Promise((resolve, reject) => {
    ctl[a.name] = { partial: (html) => emit && emit({ html, via: a.name }), ok: resolve, fail: reject, signal };
  });
  return { attempts, start, ctl };
}

async function claimedStreamWins() {
  const { attempts, start, ctl } = scripted(["raw", "jina"]);
  const shown = [];
  const p = raceProxyAttempts(attempts, start, (info) => shown.push(info.via), null);
  ctl.raw.partial("<p>raw page, first chunk");
  ctl.jina.partial("reader mode");
  ctl.jina.ok({ html: "reader mode page", via: "jina" });
  await tick();
  ctl.raw.ok({ html: "<p>raw page</p>", via: "raw" });
  const res = await p;
  assert.equal(res.via, "raw", "the stream on screen finishes the load");
  assert.deepEqual(shown, ["raw"], "the sibling's partials never reach the screen");
  assert.ok(ctl.jina.signal.aborted && ctl.raw.signal.aborted, "every attempt is aborted once settled");
}

async function heldResultAfterClaimedFailure() {
  const { attempts, start, ctl } = scripted(["raw", "jina"]);
  const p = raceProxyAttempts(attempts, start, () => {}, null);
  ctl.raw.partial("<p>partial");
  ctl.jina.ok({ html: "reader page", via: "jina" });
  await tick();
  ctl.raw.fail(new Error("stream reset"));
  assert.equal((await p).via, "jina", "the held sibling result completes the load");
}

async function reclaimAfterFailure() {
  const { attempts, start, ctl } = scripted(["raw", "jina"]);
  const shown = [];
  const p = raceProxyAttempts(attempts, start, (info) => shown.push(info.via), null);
  ctl.raw.partial("<p>partial");
  ctl.raw.fail(new Error("stream reset"));
  await tick();
  ctl.jina.partial("reader partial");
  ctl.jina.ok({ html: "reader page", via: "jina" });
  assert.equal((await p).via, "jina");
  assert.deepEqual(shown, ["raw", "jina"], "a fresh stream claims the screen after the first one died");
}

async function firstFinisherWithoutPartials() {
  const { attempts, start, ctl } = scripted(["raw", "jina"]);
  const p = raceProxyAttempts(attempts, start, () => {}, null);
  ctl.jina.ok({ via: "jina" });
  ctl.raw.ok({ via: "raw" });
  assert.equal((await p).via, "jina");
}

async function allFailAndAbort() {
  const { attempts, start, ctl } = scripted(["raw", "jina"]);
  const p = raceProxyAttempts(attempts, start, () => {}, null, new Error("direct blocked"));
  ctl.raw.fail(new Error("raw 429"));
  ctl.jina.fail(new Error("reader timeout"));
  await assert.rejects(p, /reader timeout/);
  const s2 = scripted(["raw", "jina"]);
  const parent = new AbortController();
  const p2 = raceProxyAttempts(s2.attempts, s2.start, () => {}, parent.signal);
  parent.abort();
  await assert.rejects(p2, (e) => e.name === "AbortError");
  assert.ok(s2.ctl.raw.signal.aborted && s2.ctl.jina.signal.aborted);
}

// Real runtime tests for H2 (remote -> aml: guard), H4 (live frame overlay guard), and H5 (streaming byte cap).
async function boundedSubresourceStream() {
  const u8 = (n, v = 1) => new Uint8Array(n).fill(v);
  function streamResp(chunks, { infinite = false, chunkBytes = 65536 } = {}) {
    const st = { pulls: 0, canceled: false };
    let i = 0;
    const body = new ReadableStream({
      pull(ctl) {
        st.pulls++;
        if (infinite) { ctl.enqueue(new Uint8Array(chunkBytes).fill(65)); return; }
        if (i < chunks.length) ctl.enqueue(chunks[i++]); else ctl.close();
      },
      cancel() { st.canceled = true; },
    }, { highWaterMark: 0 });
    return { resp: { body, arrayBuffer: async () => { throw new Error("arrayBuffer must not be used"); } }, st };
  }
  // Exact cap multi-chunk concatenation.
  {
    const { resp, st } = streamResp([u8(10, 1), u8(20, 2), u8(30, 3)]);
    const out = await readBoundedBytes(resp, 60);
    assert.equal(out.length, 60);
    assert.equal(out[0], 1);
    assert.equal(out[10], 2);
    assert.equal(out[59], 3);
    assert.equal(st.canceled, false);
  }
  // Over-cap chunked stream throws and cancels immediately.
  {
    const { resp, st } = streamResp([u8(40), u8(40), u8(40)]);
    await assert.rejects(() => readBoundedBytes(resp, 60), /too large/);
    assert.equal(st.canceled, true);
    assert.ok(st.pulls <= 3);
  }
  // Infinite 64 KiB stream against 1 MiB cap halts in <= 18 pulls and cancels.
  {
    const { resp, st } = streamResp([], { infinite: true });
    await assert.rejects(() => readBoundedBytes(resp, 1024 * 1024), /too large/);
    assert.equal(st.canceled, true);
    assert.ok(st.pulls <= 18);
  }
  // Empty stream and oversized buffered fallback reject cleanly.
  {
    const { resp } = streamResp([]);
    await assert.rejects(() => readBoundedBytes(resp, 10), /bad size/);
    await assert.rejects(() => readBoundedBytes({ body: null, arrayBuffer: async () => new ArrayBuffer(11) }, 10), /bad size/);
  }
}

async function overlayAndAmlFollowGuards() {
  // H4: overlay redraw requires W.frame.ptr > 0 (never legacy undefined W.framePtr).
  assert.equal(hasLiveFrame(true, { kind: "html" }, { frame: { ptr: 4096 } }), true);
  assert.equal(hasLiveFrame(true, { kind: "html" }, { frame: { ptr: 0 } }), false);
  assert.equal(hasLiveFrame(true, { kind: "html" }, { framePtr: 4096 }), false);
  assert.equal(hasLiveFrame(false, { kind: "html" }, { frame: { ptr: 4096 } }), false);
  assert.equal(hasLiveFrame(true, null, { frame: { ptr: 4096 } }), false);

  // H2: remote pages cannot follow aml: links; aml: pages can.
  assert.equal(resolveFollowHref("aml://home", "https://evil.example/p"), null);
  assert.equal(resolveFollowHref("AML://HOME", "https://evil.example/p"), null);
  assert.equal(resolveFollowHref("aml://html-js-demo", "http://evil.example/p"), null);
  assert.equal(resolveFollowHref("aml://html-js-demo", "aml://home"), "aml://html-js-demo");
  assert.equal(resolveFollowHref("/next", "https://ok.example/a"), "https://ok.example/next");
}

// HIGH-1 shell guard: re-rendering new HTML closes any active password overlay without committing and clears formVals.
async function streamingFieldResetAndUnknownControl() {
  const el = { value: "hunter2-SECRET" };
  const st = {
    renderedSrc: "<form><input name='user'><input type='password' name='pw'></form>",
    field: { ctl: "n:1:798", kind: "password", el },
    formVals: { "n:1:778": "alice" },
  };
  const closes = [];
  const closeFn = (commit) => {
    closes.push(commit);
    if (!commit || st.field.kind === "password") st.field.el.value = "";
    st.field = null;
  };
  // Same HTML is a no-op.
  assert.equal(resetFieldForNewHtml(st, st.renderedSrc, closeFn), false);
  assert.equal(closes.length, 0);
  assert.equal(st.field.ctl, "n:1:798");
  assert.equal(st.formVals["n:1:778"], "alice");

  // New HTML (e.g. final streamed document with <script src> restored) closes without committing & clears password + formVals.
  const finalHtml = "<head><script src='/app.js'></script></head>" + st.renderedSrc;
  assert.equal(resetFieldForNewHtml(st, finalHtml, closeFn), true);
  assert.deepEqual(closes, [false]);
  assert.equal(st.field, null);
  assert.equal(el.value, "");
  assert.deepEqual(st.formVals, {});
  assert.equal(st.renderedSrc, finalHtml);

  // Stale handle reply detection.
  assert.equal(isUnknownControlReply({ ok: false, error: "unknown control" }), true);
  assert.equal(isUnknownControlReply({ ok: true, action: "update" }), false);
  assert.equal(isUnknownControlReply({ ok: false, error: "form action blocked by URL policy" }), false);
  assert.equal(isUnknownControlReply(null), false);

  // Re-keying saved non-password form values across identical-document restores (back/forward, tab switch, recycle).
  assert.deepEqual(
    rekeyFormValsForGen({ "n:13:798": "alice", "n:13:804": "1", "p:13:810": "secret", "pw": "spoof" }, 15),
    { "n:15:798": "alice", "n:15:804": "1" },
  );
  assert.deepEqual(rekeyFormValsForGen({ "n:2:10": "x" }, 1), { "n:1:10": "x" });
  assert.deepEqual(rekeyFormValsForGen({ "n:2:10": "x" }, -1), {});
  assert.deepEqual(rekeyFormValsForGen({ "n:2:10": "x" }, null), {});
}

for (const t of [claimedStreamWins, heldResultAfterClaimedFailure, reclaimAfterFailure, firstFinisherWithoutPartials, allFailAndAbort, boundedSubresourceStream, overlayAndAmlFollowGuards, streamingFieldResetAndUnknownControl]) {
  await t();
  console.log(`[PASS] browser_demo proxy race: ${t.name}`);
}
console.log("PASS_BROWSER_DEMO_RACE");
