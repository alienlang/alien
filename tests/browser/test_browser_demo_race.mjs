// Proxy-race regressions for the AlienBrowser web shell, run by tests/browser/run_browser_tests.aln (gate 6).
// raceProxyAttempts must keep the page the user is already reading: once one gateway's stream has rendered a
// partial, a sibling that finishes first (Jina reader mode against raw HTML, or the reverse) cannot replace it,
// and is used only if the claimed stream then fails.
import assert from "node:assert/strict";
import { raceProxyAttempts } from "../../examples/alien_browser/web/browser_demo.mjs";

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

for (const t of [claimedStreamWins, heldResultAfterClaimedFailure, reclaimAfterFailure, firstFinisherWithoutPartials, allFailAndAbort]) {
  await t();
  console.log(`[PASS] browser_demo proxy race: ${t.name}`);
}
console.log("PASS_BROWSER_DEMO_RACE");
