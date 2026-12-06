// Wave 8 Node.js raw PostgreSQL v3.0 wire probe (driven by tests/db/pg_w8_live_test.aln).
// Verifies async idle 'A' NotificationResponse frames, transactional COMMIT vs ROLLBACK silence,
// UNLISTEN, RETURNING on UPDATE/DELETE, ALTER TABLE, CREATE/DROP VIEW, ILIKE, and DISTINCT ON.
import assert from 'node:assert/strict';
import { createHash, createHmac, pbkdf2Sync, randomBytes, timingSafeEqual } from 'node:crypto';
import { once } from 'node:events';
import net from 'node:net';

const join = (...parts) => Buffer.concat(parts);
const z = (s) => Buffer.from(`${s}\0`);
const i32 = (n) => { const b = Buffer.alloc(4); b.writeInt32BE(n); return b; };
const frame = (tag, body = Buffer.alloc(0)) => join(Buffer.from(tag), i32(body.length + 4), body);
const bodies = (messages, tag) => messages.filter(([type]) => type === tag).map(([, body]) => body);

class PgError extends Error {
  constructor(body) {
    const fields = Object.fromEntries(body.toString().split('\0').filter(Boolean).map((s) => [s[0], s.slice(1)]));
    super(`${fields.C}: ${fields.M}`);
    this.code = fields.C;
  }
}

function parseNotification(body) {
  const pid = body.readInt32BE(0);
  const z1 = body.indexOf(0, 4);
  assert(z1 > 4, 'missing NUL after channel in NotificationResponse');
  const z2 = body.indexOf(0, z1 + 1);
  assert(z2 >= z1 + 1, 'missing NUL after payload in NotificationResponse');
  return {
    pid,
    channel: body.subarray(4, z1).toString('utf8'),
    payload: body.subarray(z1 + 1, z2).toString('utf8'),
  };
}

class Wire {
  constructor(socket) {
    this.socket = socket;
    this.input = socket[Symbol.asyncIterator]();
    this.buffer = Buffer.alloc(0);
    this.notifications = [];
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
    const out = [];
    let err = null;
    while (true) {
      const [tag, body] = await this.message();
      if (tag === 'A') {
        this.notifications.push(parseNotification(body));
        continue;
      }
      out.push([tag, body]);
      if (tag === 'E' && !err) err = new PgError(body);
      if (tag === 'Z') {
        if (err) throw err;
        return out;
      }
    }
  }

  async send(bytes) {
    this.socket.write(bytes);
    return this.ready();
  }

  async simple(sql) {
    return this.send(frame('Q', z(sql)));
  }

  rows(messages) {
    return bodies(messages, 'D').map((body) => {
      const n = body.readInt16BE(0);
      const out = [];
      let p = 2;
      for (let i = 0; i < n; i += 1) {
        const len = body.readInt32BE(p);
        p += 4;
        if (len === -1) out.push(null);
        else { out.push(body.subarray(p, p + len).toString('utf8')); p += len; }
      }
      return out;
    });
  }

  async close() {
    this.socket.end(frame('X'));
    await once(this.socket, 'close').catch(() => {});
  }
}

async function connectScram(port, password) {
  const socket = net.createConnection({ host: '127.0.0.1', port });
  await once(socket, 'connect');
  const wire = new Wire(socket);
  const startup = join(i32(196608), z('user'), z('postgres'), z('database'), z('aliendb'), Buffer.from([0]));
  socket.write(join(i32(startup.length + 4), startup));

  const mechs = (await wire.auth(10)).toString();
  assert(mechs.includes('SCRAM-SHA-256'));
  const clientNonce = randomBytes(18).toString('base64');
  const bare = `n=postgres,r=${clientNonce}`;
  const initial = `n,,${bare}`;
  socket.write(frame('p', join(z('SCRAM-SHA-256'), i32(initial.length), Buffer.from(initial))));

  const first = (await wire.auth(11)).toString();
  const attrs = Object.fromEntries(first.split(',').map((kv) => [kv[0], kv.slice(2)]));
  const salt = Buffer.from(attrs.s, 'base64');
  const iters = Number(attrs.i);
  const salted = pbkdf2Sync(password, salt, iters, 32, 'sha256');
  const clientKey = createHmac('sha256', salted).update('Client Key').digest();
  const storedKey = createHash('sha256').update(clientKey).digest();
  const serverKey = createHmac('sha256', salted).update('Server Key').digest();
  const withoutProof = `c=biws,r=${attrs.r}`;
  const authMsg = `${bare},${first},${withoutProof}`;
  const clientSig = createHmac('sha256', storedKey).update(authMsg).digest();
  const proof = Buffer.alloc(32);
  for (let i = 0; i < 32; i += 1) proof[i] = clientKey[i] ^ clientSig[i];
  socket.write(frame('p', Buffer.from(`${withoutProof},p=${proof.toString('base64')}`)));

  const final = (await wire.auth(12)).toString();
  const expectedSig = createHmac('sha256', serverKey).update(authMsg).digest();
  assert(timingSafeEqual(Buffer.from(final.slice(2), 'base64'), expectedSig));
  await wire.auth(0);
  await wire.ready();
  return wire;
}

async function main() {
  const port = Number(process.argv[2]);
  const password = process.argv[3];

  const listener = await connectScram(port, password);
  const sender = await connectScram(port, password);
  try {
    // 1. Async idle 'A' NotificationResponse delivery WITHOUT listener sending any query!
    await listener.simple('LISTEN live_ch');
    const waitAsyncFrame = listener.message();
    await sender.simple("NOTIFY live_ch, 'async_push_payload'");
    const [tag, body] = await Promise.race([
      waitAsyncFrame,
      new Promise((_, rej) => setTimeout(() => rej(new Error('timeout waiting for async A frame')), 3000)),
    ]);
    assert.equal(tag, 'A', `expected async NotificationResponse 'A' frame, got '${tag}'`);
    const notif = parseNotification(body);
    assert(notif.pid > 0, `expected positive sender pid, got ${notif.pid}`);
    assert.equal(notif.channel, 'live_ch');
    assert.equal(notif.payload, 'async_push_payload');
    console.log('[PASS] Node raw PG wire received async idle A NotificationResponse frame');

    // 2. Transactional ROLLBACK silence + COMMIT delivery
    await sender.simple('BEGIN');
    await sender.simple("NOTIFY live_ch, 'rolled_back_node'");
    await sender.simple('ROLLBACK');
    await sender.simple('BEGIN');
    await sender.simple("NOTIFY live_ch, 'committed_node'");
    await sender.simple('COMMIT');
    const [tag2, body2] = await Promise.race([
      listener.message(),
      new Promise((_, rej) => setTimeout(() => rej(new Error('timeout waiting for committed A frame')), 3000)),
    ]);
    assert.equal(tag2, 'A');
    assert.equal(parseNotification(body2).payload, 'committed_node');
    console.log('[PASS] Node raw PG wire verified ROLLBACK silence and COMMIT delivery');

    // 3. UNLISTEN * stops notifications cleanly
    await listener.simple('UNLISTEN *');
    await sender.simple("NOTIFY live_ch, 'after_unlisten'");
    await listener.simple('SELECT 1');
    assert.equal(listener.notifications.length, 0, 'received notification after UNLISTEN *');
    console.log('[PASS] Node raw PG wire verified UNLISTEN *');

    // 4. RETURNING on UPDATE/DELETE, ALTER TABLE, CREATE VIEW, ILIKE, DISTINCT ON
    await sender.simple('CREATE TABLE nd_w8 (id INTEGER PRIMARY KEY, grp TEXT, val INTEGER)');
    await sender.simple("INSERT INTO nd_w8 VALUES (1, 'Alpha', 10), (2, 'Alpha', 30), (3, 'Beta', 20)");
    const updRows = sender.rows(await sender.simple("UPDATE nd_w8 SET val = val + 5 WHERE grp ILIKE 'alpha' RETURNING id, val"));
    assert.deepEqual(updRows.sort((a, b) => Number(a[0]) - Number(b[0])), [['1', '15'], ['2', '35']]);
    await sender.simple('ALTER TABLE nd_w8 ADD COLUMN tag TEXT DEFAULT \'v1\'');
    await sender.simple('CREATE VIEW nd_w8_v AS SELECT id, grp, val, tag FROM nd_w8 WHERE val >= 15');
    const donRows = sender.rows(await sender.simple('SELECT DISTINCT ON (grp) grp, val, tag FROM nd_w8_v ORDER BY grp ASC, val DESC'));
    assert.deepEqual(donRows, [['Alpha', '35', 'v1'], ['Beta', '20', 'v1']]);
    const delRows = sender.rows(await sender.simple('DELETE FROM nd_w8 WHERE id = 3 RETURNING id, grp'));
    assert.deepEqual(delRows, [['3', 'Beta']]);
    await sender.simple('DROP VIEW nd_w8_v');
    console.log('[PASS] Node raw PG wire verified RETURNING, ALTER TABLE, VIEW, ILIKE, DISTINCT ON');

    // 5. R56 regressions: transactional LISTEN/UNLISTEN, per-transaction NOTIFY dedup, DISTINCT ON positions,
    //    view/table namespace and dependencies, COPY FROM and UPSERT into ALTER TABLE shadow tables.
    const drained = async () => { await listener.simple('SELECT 1'); return listener.notifications.splice(0).map((n) => `${n.channel}:${n.payload}`); };
    const expectErr = async (w, sql, re) => {
      let err = null;
      try { await w.simple(sql); } catch (e) { err = e; }
      assert(err && re.test(err.message), `expected ${re} from ${sql}, got ${err && err.message}`);
    };
    await listener.simple('BEGIN'); await listener.simple('LISTEN r56_a'); await listener.simple('ROLLBACK');
    await listener.simple('BEGIN'); await listener.simple('SAVEPOINT s'); await listener.simple('LISTEN r56_b');
    await listener.simple('ROLLBACK TO SAVEPOINT s'); await listener.simple('COMMIT');
    await listener.simple('LISTEN r56_c');
    await listener.simple('BEGIN'); await listener.simple('UNLISTEN r56_c'); await listener.simple('ROLLBACK');
    await sender.simple("NOTIFY r56_a, 'a'"); await sender.simple("NOTIFY r56_b, 'b'"); await sender.simple("NOTIFY r56_c, 'c'");
    assert.deepEqual(await drained(), ['r56_c:c'], 'rolled-back LISTEN/UNLISTEN must not change the channel set');
    await listener.simple('BEGIN'); await listener.simple('LISTEN r56_d'); await listener.simple("NOTIFY r56_d, 'self'");
    assert.deepEqual(await drained(), [], 'LISTEN inside a transaction must wait for COMMIT');
    await listener.simple('COMMIT');
    assert.deepEqual(await drained(), ['r56_d:self'], 'committed LISTEN hears its own transaction NOTIFY');
    await sender.simple('BEGIN'); await sender.simple("NOTIFY r56_d, 'dup'"); await sender.simple("NOTIFY r56_d, 'dup'");
    await sender.simple("NOTIFY r56_d, 'other'"); await sender.simple("SELECT pg_notify('r56_d', 'dup')"); await sender.simple('COMMIT');
    assert.deepEqual(await drained(), ['r56_d:dup', 'r56_d:other'], 'identical NOTIFYs in one transaction are delivered once');
    await listener.simple('BEGIN');
    await sender.simple("NOTIFY r56_d, 'held'");
    await new Promise((resolve) => setTimeout(resolve, 150));
    await listener.simple('SELECT 1');
    assert.equal(listener.notifications.length, 0, 'notifications are held while the listener is inside a transaction block');
    await listener.simple('COMMIT');
    assert.deepEqual(listener.notifications.splice(0).map((n) => n.payload), ['held'], 'held notification delivered at block end');
    await listener.simple('UNLISTEN *');
    await sender.simple('CREATE TABLE r56_don (id INTEGER PRIMARY KEY, a INTEGER, b INTEGER)');
    await sender.simple('INSERT INTO r56_don VALUES (1, 1, 10), (2, 1, 30), (3, 1, 20), (4, 2, 5), (5, 2, 50)');
    assert.deepEqual(sender.rows(await sender.simple('SELECT DISTINCT ON (a) a, b FROM r56_don ORDER BY 1, 2 DESC')), [['1', '30'], ['2', '50']]);
    assert.deepEqual(sender.rows(await sender.simple('SELECT DISTINCT ON (1) a, b FROM r56_don ORDER BY a, b DESC LIMIT 1 OFFSET 1')), [['2', '50']]);
    assert.deepEqual(sender.rows(await sender.simple('SELECT DISTINCT ON (a) b FROM r56_don ORDER BY a, 1 DESC')), [['30'], ['50']]);
    await expectErr(sender, 'SELECT DISTINCT ON (a) a, b FROM r56_don ORDER BY a LIMIT 1+1', /LIMIT\/OFFSET/);
    await expectErr(sender, 'SELECT DISTINCT ON (3) a, b FROM r56_don', /position 3 is not in select list/);
    assert.deepEqual(sender.rows(await sender.simple("UPDATE r56_don SET b = b WHERE id = 1 AND 'X' iLike 'x' RETURNING id")), [['1']]);
    await sender.simple('CREATE TABLE r56_base (id INTEGER PRIMARY KEY, a INTEGER, b INTEGER)');
    await sender.simple('INSERT INTO r56_base VALUES (1, 2, 3)');
    await sender.simple('CREATE VIEW r56_v AS SELECT id, b FROM r56_base');
    await sender.simple('CREATE VIEW r56_vv AS SELECT b FROM r56_v');
    await expectErr(sender, 'CREATE TABLE r56_v (id INTEGER PRIMARY KEY, b INTEGER)', /already exists/);
    await expectErr(sender, 'ALTER TABLE r56_base DROP COLUMN b', /view depends on it/);
    await expectErr(sender, 'DROP VIEW r56_v', /other views depend on it/);
    assert.deepEqual(sender.rows(await sender.simple('SELECT b FROM r56_vv')), [['3']]);
    await sender.simple('DROP VIEW r56_vv'); await sender.simple('DROP VIEW r56_v');
    await sender.simple('ALTER TABLE r56_base DROP COLUMN b');
    await sender.simple("ALTER TABLE r56_base ADD COLUMN c TEXT DEFAULT 'dflt'");
    sender.socket.write(frame('Q', z('COPY r56_base (id, a) FROM STDIN')));
    for (;;) {
      const [tag] = await sender.message();
      if (tag === 'G') { sender.socket.write(frame('d', Buffer.from('2\t20\n'))); sender.socket.write(frame('c')); }
      assert.notEqual(tag, 'E', 'COPY into an altered table failed');
      if (tag === 'Z') break;
    }
    await sender.simple("INSERT INTO r56_base VALUES (3, 30, 'x') ON CONFLICT (id) DO UPDATE SET a = 99");
    await sender.simple("INSERT INTO r56_base VALUES (1, 10, 'y') ON CONFLICT (id) DO UPDATE SET a = 99");
    assert.deepEqual(sender.rows(await sender.simple('SELECT id, a, c FROM r56_base ORDER BY id')),
      [['1', '99', 'dflt'], ['2', '20', 'dflt'], ['3', '30', 'x']], 'COPY/UPSERT rows must land in the altered table');
    await sender.simple('CREATE TABLE "r56.x" (id INTEGER PRIMARY KEY, body TEXT)');
    await sender.simple('CREATE TABLE r56 (id INTEGER PRIMARY KEY, "x.body" TEXT)');
    await sender.simple(`INSERT INTO "r56.x" VALUES (1, 'apple'), (2, 'pear')`);
    await sender.simple(`INSERT INTO r56 VALUES (1, 'pear'), (2, 'apple')`);
    await sender.simple('CREATE FTS INDEX r56_i1 ON "r56.x" (body)');
    await sender.simple('CREATE FTS INDEX r56_i2 ON r56 ("x.body")');
    assert.deepEqual(sender.rows(await sender.simple(`SELECT id FROM "r56.x" WHERE fts_match(body, 'apple')`)), [['1']]);
    assert.deepEqual(sender.rows(await sender.simple(`SELECT id FROM r56 WHERE fts_match("x.body", 'apple')`)), [['2']],
      'FTS cache entries of "r56.x".body and r56."x.body" must not collide');
    console.log('[PASS] Node raw PG wire verified R56 LISTEN/NOTIFY, DISTINCT ON, view and ALTER TABLE regressions');
  } finally {
    await listener.close();
    await sender.close();
  }
  console.log('[PASS] Node.js Wave 8 live probe complete');
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
