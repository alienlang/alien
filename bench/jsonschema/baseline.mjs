// Node comparator for bench/jsonschema: JSON Schema subset validator compiled to closures, RFC 6902 diff/apply and
// the ten benchmark queries as native code (standard library only).
// Usage: node baseline.mjs <verify|validate|patch|query> <fixture-dir>
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";

const isNum = (x) => typeof x === "number";
const isObj = (x) => x !== null && typeof x === "object" && !Array.isArray(x);

// JSON equality (numbers by value; booleans never equal numbers).
function same(a, b) {
  if (typeof a !== typeof b) return false;
  if (Array.isArray(a)) {
    if (!Array.isArray(b) || a.length !== b.length) return false;
    for (let i = 0; i < a.length; i++) if (!same(a[i], b[i])) return false;
    return true;
  }
  if (isObj(a)) {
    if (!isObj(b)) return false;
    const ka = Object.keys(a);
    if (ka.length !== Object.keys(b).length) return false;
    for (const k of ka) if (!(k in b) || !same(a[k], b[k])) return false;
    return true;
  }
  return a === b;
}

// Code points of a string (UTF-16 low surrogates are not counted).
function codepoints(s) {
  let n = 0;
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    if (c < 0xdc00 || c > 0xdfff) n++;
  }
  return n;
}

const TYPES = {
  null: (x) => x === null,
  boolean: (x) => typeof x === "boolean",
  integer: (x) => Number.isInteger(x),
  number: isNum,
  string: (x) => typeof x === "string",
  array: (x) => Array.isArray(x),
  object: isObj,
};

class Compiler {
  constructor(root) { this.root = root; this.refs = new Map(); }
  ref(r) {
    let f = this.refs.get(r);
    if (f === undefined) {
      let node = this.root;
      for (const tok of r.slice(2).split("/")) node = node[tok.replaceAll("~1", "/").replaceAll("~0", "~")];
      this.refs.set(r, null);
      f = this.compile(node);
      this.refs.set(r, f);
    }
    return f;
  }
  compile(s) {
    if (s === true) return () => true;
    if (s === false) return () => false;
    const checks = [];
    const add = (f) => checks.push(f);
    if ("$ref" in s) { const r = s.$ref; add((x) => this.ref(r)(x)); }
    if ("type" in s) {
      const ts = (Array.isArray(s.type) ? s.type : [s.type]).map((t) => TYPES[t]);
      add((x) => ts.some((t) => t(x)));
    }
    if ("enum" in s) { const vals = s.enum; add((x) => vals.some((v) => same(x, v))); }
    if ("const" in s) { const c = s.const; add((x) => same(x, c)); }
    if ("minimum" in s) { const m = s.minimum; add((x) => !isNum(x) || x >= m); }
    if ("maximum" in s) { const m = s.maximum; add((x) => !isNum(x) || x <= m); }
    if ("exclusiveMinimum" in s) { const m = s.exclusiveMinimum; add((x) => !isNum(x) || x > m); }
    if ("exclusiveMaximum" in s) { const m = s.exclusiveMaximum; add((x) => !isNum(x) || x < m); }
    if ("multipleOf" in s) { const m = s.multipleOf; add((x) => !isNum(x) || Number.isInteger(x / m)); }
    if ("minLength" in s) { const n = s.minLength; add((x) => typeof x !== "string" || codepoints(x) >= n); }
    if ("maxLength" in s) { const n = s.maxLength; add((x) => typeof x !== "string" || codepoints(x) <= n); }
    if ("pattern" in s) { const rx = new RegExp(s.pattern, "u"); add((x) => typeof x !== "string" || rx.test(x)); }
    if ("minItems" in s) { const n = s.minItems; add((x) => !Array.isArray(x) || x.length >= n); }
    if ("maxItems" in s) { const n = s.maxItems; add((x) => !Array.isArray(x) || x.length <= n); }
    if (s.uniqueItems === true) {
      add((x) => {
        if (!Array.isArray(x)) return true;
        for (let i = 0; i < x.length; i++) for (let j = i + 1; j < x.length; j++) if (same(x[i], x[j])) return false;
        return true;
      });
    }
    if ("items" in s) { const f = this.compile(s.items); add((x) => !Array.isArray(x) || x.every(f)); }
    if ("required" in s) { const req = s.required; add((x) => !isObj(x) || req.every((k) => k in x)); }
    if ("properties" in s || "additionalProperties" in s) {
      const props = new Map(Object.entries(s.properties || {}).map(([k, v]) => [k, this.compile(v)]));
      const addl = "additionalProperties" in s ? this.compile(s.additionalProperties) : null;
      add((x) => {
        if (!isObj(x)) return true;
        for (const k in x) {
          const f = props.get(k);
          if (f !== undefined) { if (!f(x[k])) return false; } else if (addl !== null && !addl(x[k])) return false;
        }
        return true;
      });
    }
    if ("allOf" in s) { const fs = s.allOf.map((t) => this.compile(t)); add((x) => fs.every((f) => f(x))); }
    if ("anyOf" in s) { const fs = s.anyOf.map((t) => this.compile(t)); add((x) => fs.some((f) => f(x))); }
    if ("oneOf" in s) {
      const fs = s.oneOf.map((t) => this.compile(t));
      add((x) => { let n = 0; for (const f of fs) if (f(x)) n++; return n === 1; });
    }
    if ("not" in s) { const f = this.compile(s.not); add((x) => !f(x)); }
    return (x) => { for (const c of checks) if (!c(x)) return false; return true; };
  }
}

const esc = (t) => t.replaceAll("~", "~0").replaceAll("/", "~1");
const unesc = (t) => t.replaceAll("~1", "/").replaceAll("~0", "~");

function diff(a, b, path, ops) {
  if (isObj(a) && isObj(b)) {
    for (const k of Object.keys(a)) if (!(k in b)) ops.push({ op: "remove", path: path + "/" + esc(k) });
    for (const [k, v] of Object.entries(b)) {
      if (!(k in a)) ops.push({ op: "add", path: path + "/" + esc(k), value: v });
      else diff(a[k], v, path + "/" + esc(k), ops);
    }
  } else if (Array.isArray(a) && Array.isArray(b)) {
    const n = Math.min(a.length, b.length);
    for (let i = 0; i < n; i++) diff(a[i], b[i], path + "/" + i, ops);
    for (let i = n; i < b.length; i++) ops.push({ op: "add", path: path + "/" + i, value: b[i] });
    for (let i = a.length - 1; i >= n; i--) ops.push({ op: "remove", path: path + "/" + i });
  } else if (!same(a, b)) {
    ops.push({ op: "replace", path, value: b });
  }
}

function deepCopy(x) {
  if (Array.isArray(x)) return x.map(deepCopy);
  if (isObj(x)) { const o = {}; for (const k in x) o[k] = deepCopy(x[k]); return o; }
  return x;
}

function walk(doc, toks) {
  for (const t of toks) doc = Array.isArray(doc) ? doc[Number(t)] : doc[t];
  return doc;
}

function applyPatch(doc0, ops) {
  let doc = deepCopy(doc0);
  for (let op of ops) {
    const toks = op.path.split("/").slice(1).map(unesc);
    let kind = op.op;
    if (kind === "move" || kind === "copy") {
      const ftoks = op.from.split("/").slice(1).map(unesc);
      const val = deepCopy(walk(doc, ftoks));
      if (kind === "move") {
        const p = walk(doc, ftoks.slice(0, -1));
        const last = ftoks[ftoks.length - 1];
        if (Array.isArray(p)) p.splice(Number(last), 1); else delete p[last];
      }
      kind = "add";
      op = { value: val };
    }
    if (kind === "test") { if (!same(walk(doc, toks), op.value)) throw new Error("test failed"); continue; }
    if (toks.length === 0) { if (kind === "remove") throw new Error("cannot remove root"); doc = deepCopy(op.value); continue; }
    const parent = walk(doc, toks.slice(0, -1));
    const last = toks[toks.length - 1];
    if (Array.isArray(parent)) {
      if (kind === "add") parent.splice(last === "-" ? parent.length : Number(last), 0, deepCopy(op.value));
      else if (kind === "remove") parent.splice(Number(last), 1);
      else parent[Number(last)] = deepCopy(op.value);
    } else if (kind === "remove") delete parent[last];
    else parent[last] = deepCopy(op.value);
  }
  return doc;
}

const field = (x, k) => (isObj(x) && k in x ? x[k] : null);

function query(d, i) {
  const items = field(d, "items");
  switch (i) {
    case 0: {
      if (!Array.isArray(items)) return null;
      const out = [];
      for (const it of items) { const q = field(it, "qty"); const s = field(it, "sku"); if (isNum(q) && q > 2 && s !== null) out.push(s); }
      return out;
    }
    case 1: { let s = 0; for (const it of items) { const q = field(it, "qty"); if (q !== null) s += q; } return s; }
    case 2: return field(field(d, "customer"), "email");
    case 3: { let m = null; for (const it of items) { const p = field(it, "price"); if (p !== null && (m === null || p > m)) m = p; } return m; }
    case 4: return items.length;
    case 5: { const s = [...items].sort((a, b) => field(a, "price") - field(b, "price")); return s.length ? field(s[0], "sku") : null; }
    case 6: return { id: field(d, "id"), n: items.length, vip: field(field(d, "customer"), "vip") };
    case 7: {
      let n = 0;
      for (const it of items) { const p = field(it, "price"); const q = field(it, "qty"); if (isNum(p) && p >= 10 && isNum(q) && q < 5) n++; }
      return n;
    }
    case 8: { const t = field(d, "tags"); const tags = Array.isArray(t) && t.length ? t : []; return tags.some((x) => same(x, "gift")); }
    default: { if (field(d, "status") !== "paid") return false; const t = field(d, "total"); return isNum(t) ? t > 100 : null; }
  }
}

function canon(x, out) {
  if (x === null) out.push("null");
  else if (x === true) out.push("true");
  else if (x === false) out.push("false");
  else if (typeof x === "number") out.push(Number.isInteger(x) && Math.abs(x) < 9e15 ? x.toFixed(0) : String(x));
  else if (typeof x === "string") out.push(JSON.stringify(x));
  else if (Array.isArray(x)) {
    out.push("[");
    x.forEach((v, i) => { if (i) out.push(","); canon(v, out); });
    out.push("]");
  } else {
    out.push("{");
    Object.keys(x).sort().forEach((k, i) => { if (i) out.push(","); out.push(JSON.stringify(k), ":"); canon(x[k], out); });
    out.push("}");
  }
}

function digest(values) {
  const out = [];
  for (const v of values) { canon(v, out); out.push("\n"); }
  return createHash("sha256").update(out.join("")).digest("hex");
}

const load = (p) => readFileSync(p, "utf8").split("\n").filter((l) => l.trim()).map((l) => JSON.parse(l));

function runValidate(schema, orders) {
  const check = new Compiler(schema).compile(schema);
  let s = "";
  for (const o of orders) s += check(o) ? "1" : "0";
  return s;
}

function runPatch(pairs) {
  const out = [];
  for (const [a, b] of pairs) {
    const ops = [];
    diff(a, b, "", ops);
    const r = applyPatch(a, ops);
    if (!same(r, b)) throw new Error("round trip mismatch");
    out.push(r);
  }
  return out;
}

function runQuery(orders) {
  const out = [];
  for (const d of orders.slice(0, 2000)) for (let i = 0; i < 10; i++) out.push(query(d, i));
  return out;
}

const [action, dir] = process.argv.slice(2);
const schema = JSON.parse(readFileSync(dir + "/schema.json", "utf8"));
const orders = load(dir + "/orders.jsonl");
const pairs = action === "patch" || action === "verify" ? load(dir + "/pairs.jsonl") : [];
const t0 = process.hrtime.bigint();
if (action === "validate") runValidate(schema, orders);
else if (action === "patch") runPatch(pairs);
else if (action === "query") runQuery(orders);
else {
  const v = runValidate(schema, orders);
  const p = runPatch(pairs);
  const q = runQuery(orders);
  console.log(`validate ${v.split("1").length - 1} ${createHash("sha256").update(v).digest("hex")}`);
  console.log(`patch ${p.length} ${digest(p)}`);
  console.log(`query ${q.length} ${digest(q)}`);
  process.exit(0);
}
console.log((Number(process.hrtime.bigint() - t0) / 1e6).toFixed(3));
