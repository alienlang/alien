// Wave 7 unified-engine Node.js probe for lib/exp/db/acr_pg_srv.aln (driven by tests/db/pg_w7_unified_test.aln).
// Usage: node pg_w7_unified_node.mjs PORT PASSWORD. No npm dependencies: raw PostgreSQL v3 Simple and Extended Query.
import assert from 'node:assert/strict';
import { createHash, createHmac, pbkdf2Sync, randomBytes, timingSafeEqual } from 'node:crypto';
import { once } from 'node:events';
import net from 'node:net';

const join = (...parts) => Buffer.concat(parts);
const z = (s) => Buffer.from(`${s}\0`);
const i16 = (n) => { const b = Buffer.alloc(2); b.writeInt16BE(n); return b; };
const i32 = (n) => { const b = Buffer.alloc(4); b.writeInt32BE(n); return b; };
const frame = (tag, body = Buffer.alloc(0)) => join(Buffer.from(tag), i32(body.length + 4), body);
const sync = frame('S');
const field = (value) => value === null ? i32(-1) : join(i32(value.length), value);
const parse = (name, sql, oids) => frame('P', join(z(name), z(sql), i16(oids.length), ...oids.map(i32)));
const describe = (kind, name) => frame('D', join(Buffer.from(kind), z(name)));
const bindText = (statement, params) => frame('B', join(
  z(''), z(statement), i16(0), i16(params.length), ...params.map((p) => field(p === null ? null : Buffer.from(String(p)))), i16(0),
));
const execute = frame('E', join(z(''), i32(0)));
const tags = (messages) => messages.map(([tag]) => tag).join('');
const bodies = (messages, tag) => messages.filter(([type]) => type === tag).map(([, body]) => body);

class PgError extends Error {
  constructor(body) {
    const fields = Object.fromEntries(body.toString().split('\0').filter(Boolean).map((s) => [s[0], s.slice(1)]));
    super(`${fields.C}: ${fields.M}`);
    this.code = fields.C;
  }
}

class Wire {
  constructor(socket) {
    this.socket = socket;
    this.input = socket[Symbol.asyncIterator]();
    this.buffer = Buffer.alloc(0);
  }

  async fill(length) {
    while (this.buffer.length < length) {
      const chunk = await this.input.next();
      assert(!chunk.done, 'PostgreSQL connection closed mid-response');
      this.buffer = join(this.buffer, chunk.value);
    }
  }

  async message() {
    await this.fill(5);
    const size = this.buffer.readUInt32BE(1);
    assert(size >= 4 && size <= 16 * 1024 * 1024, `invalid backend frame size ${size}`);
    await this.fill(size + 1);
    const result = [String.fromCharCode(this.buffer[0]), this.buffer.subarray(5, size + 1)];
    this.buffer = this.buffer.subarray(size + 1);
    return result;
  }

  async auth(expected) {
    const [tag, body] = await this.message();
    if (tag === 'E') throw new PgError(body);
    assert.equal(tag, 'R');
    assert.equal(body.readInt32BE(), expected);
    return body.subarray(4);
  }

  async ready() {
    const messages = [];
    for (;;) {
      const message = await this.message();
      messages.push(message);
      if (message[0] === 'Z') return messages;
    }
  }

  async send(group) {
    this.socket.write(group);
    const messages = await this.ready();
    const [error] = bodies(messages, 'E');
    if (error) throw new PgError(error);
    return messages;
  }

  query(sql) { return this.send(frame('Q', z(sql))); }

  close() { this.socket.end(frame('X')); }
}

async function authenticate(wire, user, password) {
  const startup = join(i32(196608), z('user'), z(user), z('database'), z('w7node'), Buffer.from([0]));
  wire.socket.write(join(i32(startup.length + 4), startup));
  const mechanisms = await wire.auth(10);
  assert(mechanisms.toString().split('\0').includes('SCRAM-SHA-256'));
  const nonce = randomBytes(18).toString('base64');
  const bare = `n=${user},r=${nonce}`;
  const first = Buffer.from(`n,,${bare}`);
  wire.socket.write(frame('p', join(z('SCRAM-SHA-256'), i32(first.length), first)));
  const serverFirst = (await wire.auth(11)).toString();
  const attrs = Object.fromEntries(serverFirst.split(',').map((s) => [s[0], s.slice(2)]));
  assert(attrs.r.startsWith(nonce));
  const salted = pbkdf2Sync(password, Buffer.from(attrs.s, 'base64'), Number(attrs.i), 32, 'sha256');
  const mac = (key, msg) => createHmac('sha256', key).update(msg).digest();
  const clientKey = mac(salted, 'Client Key');
  const final = `c=biws,r=${attrs.r}`;
  const authMessage = `${bare},${serverFirst},${final}`;
  const signature = mac(createHash('sha256').update(clientKey).digest(), authMessage);
  const proof = clientKey.map((value, i) => value ^ signature[i]);
  wire.socket.write(frame('p', Buffer.from(`${final},p=${proof.toString('base64')}`)));
  const expected = `v=${mac(mac(salted, 'Server Key'), authMessage).toString('base64')}`;
  const actual = await wire.auth(12);
  assert(actual.length === expected.length && timingSafeEqual(actual, Buffer.from(expected)), 'SCRAM server signature mismatch');
  assert.equal((await wire.auth(0)).length, 0);
  await wire.ready();
}

async function connect(port, password) {
  const socket = net.createConnection({ host: '127.0.0.1', port });
  socket.setNoDelay(true);
  socket.setTimeout(30000, () => socket.destroy(new Error('TCP timeout')));
  await once(socket, 'connect');
  const wire = new Wire(socket);
  await authenticate(wire, 'aliendb', password);
  return wire;
}

function decodeRow(body) {
  const row = [];
  let off = 2;
  for (let i = 0; i < body.readUInt16BE(); i++) {
    const n = body.readInt32BE(off);
    off += 4;
    row.push(n === -1 ? null : body.toString('utf8', off, off + n));
    if (n >= 0) off += n;
  }
  return row;
}

const rows = (messages) => bodies(messages, 'D').map(decodeRow);

function columns(body) {
  const cols = [];
  let off = 2;
  for (let i = 0; i < body.readUInt16BE(); i++) {
    const end = body.indexOf(0, off);
    cols.push([body.toString('utf8', off, end), body.readInt32BE(end + 7)]);
    off = end + 19;
  }
  return cols;
}

function pass(name) { console.log(`[PASS] ${name}`); }

async function extended(w, sql, params, oids = params.map(() => 0)) {
  return w.send(join(parse('', sql, oids), bindText('', params), describe('P', ''), execute, sync));
}

async function engines(w) {
  await w.query('CREATE TABLE nitems (id INTEGER PRIMARY KEY, grp TEXT, score INTEGER, body TEXT, meta JSONB, emb VECTOR(3))');
  await w.query("INSERT INTO nitems VALUES (1, 'a', 10, 'red apple pie', '{\"c\": \"red\", \"n\": 1}', '[1,0,0]'), "
    + "(2, 'a', 30, 'green apple tart', '{\"c\": \"green\", \"n\": 2}', '[0,1,0]'), "
    + "(3, 'b', 20, 'red cherry jam', '{\"c\": \"red\", \"n\": 3}', '[0,0,1]'), "
    + "(4, 'b', 40, 'blue berry muffin', '{\"c\": \"blue\", \"n\": 4}', '[0.7,0.7,0]')");
  const win = await w.query('SELECT id, RANK() OVER (PARTITION BY grp ORDER BY score DESC) AS r, LEAD(id) OVER (ORDER BY id) AS nx FROM nitems ORDER BY id');
  assert.deepEqual(rows(win), [['1', '2', '2'], ['2', '1', '3'], ['3', '2', '4'], ['4', '1', null]]);
  pass('Node Simple Query window RANK/LEAD');
  const exists = await extended(w, 'SELECT id FROM nitems i WHERE EXISTS (SELECT 1 FROM nitems j WHERE j.grp = i.grp AND j.score > $1) ORDER BY id', ['35']);
  assert.deepEqual(rows(exists), [['3'], ['4']]);
  pass('Node Extended Query correlated EXISTS with $1');
  await w.query('CREATE INDEX nitems_hnsw ON nitems USING hnsw (emb vector_l2_ops)');
  const knn = await extended(w, 'SELECT id, emb <-> $1 AS dist FROM nitems ORDER BY emb <-> $1 LIMIT $2', ['[1,0,0]', '2'], [25, 20]);
  assert.equal(tags(knn), '12TDDCZ');
  assert.deepEqual(columns(bodies(knn, 'T')[0]).map(([name]) => name), ['id', 'dist']);
  assert.deepEqual(rows(knn).map(([id]) => id), ['1', '4']);
  pass('Node Extended Query pgvector <-> k-NN with $1 vector and $2 LIMIT');
  const cos = await w.query("SELECT id FROM nitems WHERE grp = 'b' ORDER BY emb <=> '[1,1,0]' LIMIT 1");
  assert.deepEqual(rows(cos), [['4']]);
  pass('Node pgvector <=> with WHERE filter');
  const jb = await extended(w, 'SELECT id, meta ->> $2 AS c FROM nitems WHERE meta @> $1 ORDER BY id', ['{"c": "red"}', 'c']);
  assert.deepEqual(rows(jb), [['1', 'red'], ['3', 'red']]);
  pass('Node Extended Query JSONB @> and ->> parameters');
  const fts = await extended(w, 'SELECT id, fts_bm25(body, $1) AS s FROM nitems WHERE fts_match(body, $1) ORDER BY s DESC, id', ['apple']);
  assert.deepEqual(rows(fts).map(([id]) => id).sort(), ['1', '2']);
  pass('Node Extended Query BM25 fts_match / fts_bm25');
  const plan = await w.query('EXPLAIN ANALYZE SELECT id FROM nitems WHERE score > 15');
  assert.match(rows(plan).map(([line]) => line).join('\n'), /actual rows=3/);
  pass('Node EXPLAIN ANALYZE');
}

async function writeSkew(port, password) {
  const setup = await connect(port, password);
  await setup.query('CREATE TABLE oncall (id INTEGER PRIMARY KEY, on_call BOOLEAN)');
  await setup.query('INSERT INTO oncall VALUES (1, TRUE), (2, TRUE)');
  const clients = await Promise.all([connect(port, password), connect(port, password)]);
  try {
    await Promise.all(clients.map((c) => c.query('BEGIN ISOLATION LEVEL SERIALIZABLE')));
    const counts = await Promise.all(clients.map((c) => c.query('SELECT count(*) FROM oncall WHERE on_call = TRUE')));
    assert.deepEqual(counts.map((m) => rows(m)[0][0]), ['2', '2']);
    await Promise.all(clients.map((c, i) => c.query(`UPDATE oncall SET on_call = FALSE WHERE id = ${i + 1}`)));
    const results = await Promise.all(clients.map((c) => c.query('COMMIT').then(() => 'ok', (e) => e.code)));
    assert.deepEqual([...results].sort(), ['40001', 'ok'], `exactly one SERIALIZABLE writer must abort: ${results}`);
    const left = await setup.query('SELECT count(*) FROM oncall WHERE on_call = TRUE');
    assert.equal(rows(left)[0][0], '1');
    pass('Node two concurrent SERIALIZABLE clients: write skew aborted with 40001');
  } finally {
    for (const c of clients) c.close();
    setup.close();
  }
}

async function main() {
  const [portString, password] = process.argv.slice(2);
  const port = Number(portString);
  assert(Number.isInteger(port) && port > 0 && password, 'usage: node pg_w7_unified_node.mjs PORT PASSWORD');
  const w = await connect(port, password);
  try {
    await engines(w);
  } finally {
    w.close();
  }
  await writeSkew(port, password);
  console.log('[PASS] Node.js Wave 7 unified probe complete');
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
