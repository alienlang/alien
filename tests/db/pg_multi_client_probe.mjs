// Loopback PostgreSQL v3.0 integration client. No npm dependencies.
import assert from 'node:assert/strict';
import { createHash, createHmac, pbkdf2Sync, randomBytes, timingSafeEqual } from 'node:crypto';
import { once } from 'node:events';
import { readFileSync } from 'node:fs';
import net from 'node:net';
import tls from 'node:tls';
import { setTimeout as delay } from 'node:timers/promises';

const join = (...parts) => Buffer.concat(parts);
const z = (s) => Buffer.from(`${s}\0`);
const i16 = (n) => { const b = Buffer.alloc(2); b.writeInt16BE(n); return b; };
const i32 = (n) => { const b = Buffer.alloc(4); b.writeInt32BE(n); return b; };
const i64 = (n) => { const b = Buffer.alloc(8); b.writeBigInt64BE(BigInt(n)); return b; };
const frame = (tag, body = Buffer.alloc(0)) => join(Buffer.from(tag), i32(body.length + 4), body);
const sync = frame('S');
const field = (value) => value === null ? i32(-1) : join(i32(value.length), value);
const parse = (name, sql, oids) => frame('P', join(z(name), z(sql), i16(oids.length), ...oids.map(i32)));
const describe = (kind, name) => frame('D', join(Buffer.from(kind), z(name)));
const bind = (statement, params, format) => frame('B', join(
  z(''), z(statement), i16(1), i16(format), i16(params.length), ...params.map(field), i16(1), i16(format),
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
      if (message[0] === 'Z') {
        assert.match(message[1].toString(), /^[ITE]$/);
        return messages;
      }
    }
  }

  async groups(...groups) {
    // Send multiple Sync-delimited groups before reading the first response.
    this.socket.write(join(...groups));
    const responses = [];
    for (const _ of groups) responses.push(await this.ready());
    return responses;
  }

  async pipeline(...groups) {
    const responses = await this.groups(...groups);
    for (const messages of responses) {
      const [error] = bodies(messages, 'E');
      if (error) {
        const failure = new PgError(error);
        failure.readyStatus = messages.at(-1)[1].toString();
        throw failure;
      }
    }
    return responses;
  }

  async query(sql, status = 'I') {
    const [messages] = await this.pipeline(frame('Q', z(sql)));
    assert.equal(messages.at(-1)[1].toString(), status);
    return messages;
  }

  close() {
    this.socket.end(frame('X'));
  }
}

async function authenticate(wire, user, password) {
  const startup = join(i32(196608), z('user'), z(user), z('database'), z('interop'), Buffer.from([0]));
  wire.socket.write(join(i32(startup.length + 4), startup));
  const mechanisms = await wire.auth(10);
  assert(mechanisms.toString().split('\0').includes('SCRAM-SHA-256'));
  const nonce = randomBytes(18).toString('base64');
  const bare = `n=${user},r=${nonce}`;
  const first = Buffer.from(`n,,${bare}`);
  wire.socket.write(frame('p', join(z('SCRAM-SHA-256'), i32(first.length), first)));
  const serverFirst = (await wire.auth(11)).toString();
  const attrs = Object.fromEntries(serverFirst.split(',').map((s) => [s[0], s.slice(2)]));
  assert(!('m' in attrs), 'unsupported mandatory SCRAM extension');
  assert(attrs.r.startsWith(nonce) && attrs.r.length > nonce.length);
  assert.match(attrs.s, /^[A-Za-z0-9+/]+={0,2}$/);
  assert.match(attrs.i, /^[1-9]\d*$/);
  const iterations = Number(attrs.i);
  assert(iterations >= 4096 && iterations <= 1000000);
  const salted = pbkdf2Sync(password, Buffer.from(attrs.s, 'base64'), iterations, 32, 'sha256');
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
  const startupReply = await wire.ready();
  assert(startupReply.every(([tag]) => ['S', 'K', 'Z'].includes(tag)));
  assert.equal(startupReply.at(-1)[1].toString(), 'I');
}

// Negotiation must reject even if the peer disconnects cleanly without replying.
async function handshakeEvent(socket, name) {
  const abort = new AbortController();
  const closed = () => abort.abort(new Error(`connection closed waiting for ${name}`));
  socket.once('close', closed);
  try {
    return await once(socket, name, { signal: abort.signal });
  } finally {
    socket.off('close', closed);
  }
}

async function connect(port, cert, password) {
  const tcp = net.createConnection({ host: '127.0.0.1', port });
  let socket = tcp;
  tcp.setNoDelay(true);
  tcp.setTimeout(15000, () => tcp.destroy(new Error('TCP timeout')));
  try {
    await handshakeEvent(tcp, 'connect');
    const reply = handshakeEvent(tcp, 'data');
    tcp.write(join(i32(8), i32(80877103)));
    assert.deepEqual((await reply)[0], Buffer.from('S'));
    // Authenticate the ephemeral loopback cert by exact DER pin before sending credentials.
    socket = tls.connect({ socket: tcp, minVersion: 'TLSv1.3', maxVersion: 'TLSv1.3', rejectUnauthorized: false });
    socket.setTimeout(15000, () => socket.destroy(new Error('TLS timeout')));
    await handshakeEvent(socket, 'secureConnect');
    assert.equal(socket.getProtocol(), 'TLSv1.3');
    assert.deepEqual(socket.getPeerCertificate().raw, cert);
    const wire = new Wire(socket);
    await authenticate(wire, 'interop', password);
    return wire;
  } catch (error) {
    socket.destroy();
    tcp.destroy();
    throw error;
  }
}

function decodeRow(body) {
  const row = [];
  let off = 2;
  for (let i = 0; i < body.readUInt16BE(); i++) {
    const n = body.readInt32BE(off);
    off += 4;
    assert(n >= -1 && off + n <= body.length);
    row.push(n === -1 ? null : body.subarray(off, off + n));
    if (n >= 0) off += n;
  }
  assert.equal(off, body.length);
  return row;
}

function columns(body) {
  const cols = [];
  let off = 2;
  for (let i = 0; i < body.readUInt16BE(); i++) {
    const end = body.indexOf(0, off);
    assert(end >= off && end + 19 <= body.length);
    cols.push([body.toString('utf8', off, end), body.readInt32BE(end + 7), body.readInt16BE(end + 17)]);
    off = end + 19;
  }
  assert.equal(off, body.length);
  return cols;
}

async function formats(wire) {
  await wire.query('CREATE TABLE wire_items (id INTEGER PRIMARY KEY, amt REAL NOT NULL, flag BOOLEAN NOT NULL, lbl TEXT NOT NULL)');
  const ins = parse('ins', 'INSERT INTO wire_items (id, amt, flag, lbl) VALUES ($1, $2, $3, $4)', [23, 701, 16, 25]);
  const sel = parse('sel', 'SELECT id, amt, flag, lbl FROM wire_items WHERE id = $1', []);
  const amount = Buffer.alloc(8);
  amount.writeDoubleBE(-12.75);
  const [insert, statement] = await wire.pipeline(
    join(ins, bind('ins', [i32(-42), amount, Buffer.from([1]), Buffer.from('café')], 1), execute, sync),
    join(sel, describe('S', 'sel'), sync),
  );
  assert.equal(tags(insert), '12CZ');
  assert.equal(bodies(insert, 'C')[0].toString(), 'INSERT 0 1\0');
  assert.equal(tags(statement), '1tTZ');
  assert.deepEqual(bodies(statement, 't')[0], join(i16(1), i32(20)));
  const selection = (param, format) => join(bind('sel', [param], format), describe('P', ''), execute, sync);
  const [binary, text] = await wire.pipeline(selection(i64(-42), 1), selection(Buffer.from('-42'), 0));
  for (const [format, reply] of [[1, binary], [0, text]]) {
    assert.equal(tags(reply), '2TDCZ');
    assert.deepEqual(columns(bodies(reply, 'T')[0]), [['id', 20, format], ['amt', 701, format], ['flag', 16, format], ['lbl', 25, format]]);
  }
  assert.deepEqual(decodeRow(bodies(binary, 'D')[0]), [i64(-42), amount, Buffer.from([1]), Buffer.from('café')]);
  assert.deepEqual(decodeRow(bodies(text, 'D')[0]).map(String), ['-42', '-12.75', 't', 'café']);
  const missing = frame('E', join(z('missing_portal'), i32(0)));
  const [failed, recovered] = await wire.groups(
    join(missing, bind('sel', [i64(-42)], 1), execute, sync), selection(i64(-42), 1),
  );
  assert.equal(tags(failed), 'EZ', 'failed Extended Query must skip through Sync');
  assert.equal(new PgError(bodies(failed, 'E')[0]).code, '34000');
  assert.equal(failed.at(-1)[1].toString(), 'I');
  assert.deepEqual(recovered, binary, 'the next Sync group must run normally');
}

const counters = 'wire_counters';
const update = 'UPDATE wire_counters SET n = n + 1 WHERE id = $1';
const read = 'SELECT n FROM wire_counters WHERE id = $1';
const counterOp = (name) => join(bind(name, [i64(1)], 1), execute, sync);

async function increment(wire) {
  const [before, write, after] = await wire.pipeline(counterOp('read'), counterOp('inc'), counterOp('read'));
  assert.equal(tags(write), '2CZ');
  assert.equal(bodies(write, 'C')[0].toString(), 'UPDATE 1\0');
  assert.equal(tags(before), '2DCZ');
  assert.equal(tags(after), '2DCZ');
  for (const reply of [before, write, after]) assert.equal(reply.at(-1)[1].toString(), 'T');
  const number = (reply) => decodeRow(bodies(reply, 'D')[0])[0].readBigInt64BE();
  assert.equal(number(after), number(before) + 1n, 'session must see its staged write');
  return number(after);
}

async function commit(wire) {
  try {
    const messages = await wire.query('COMMIT');
    assert.equal(bodies(messages, 'C')[0].toString(), 'COMMIT\0');
    return true;
  } catch (error) {
    if (!(error instanceof PgError) || error.code !== '40001') throw error;
    assert.equal(error.readyStatus, 'I', 'SI failure must close the transaction');
    await wire.query('ROLLBACK');
    return false;
  }
}

async function exercise(clients) {
  const first = clients[0];
  await formats(first);
  await first.query(`CREATE TABLE ${counters} (id INTEGER PRIMARY KEY, n INTEGER NOT NULL)`);
  await first.query(`INSERT INTO ${counters} (id, n) VALUES (1, 0)`);
  await Promise.all(clients.map(async (w) => {
    const [reply] = await w.pipeline(join(parse('inc', update, [20]), parse('read', read, [20]), sync));
    assert.equal(tags(reply), '11Z');
    await w.query('BEGIN', 'T');
  }));
  // Every session writes against the same starting snapshot before anyone commits.
  const snapshotReads = await Promise.all(clients.map(increment));
  assert.deepEqual(snapshotReads, clients.map(() => 1n), 'each writer reads its own update on the shared snapshot');
  const committed = await Promise.all(clients.map(commit));
  assert.equal(committed.filter(Boolean).length, 1, 'SI must reject seven overlapping writers');
  await Promise.all(clients.map(async (wire, i) => {
    for (let n = Number(committed[i]); n < 4; n++) {
      for (let retry = 0; ; retry++) {
        assert(retry < 100, 'SI retry budget exhausted');
        await wire.query('BEGIN', 'T');
        await increment(wire);
        if (await commit(wire)) break;
        await delay(1 + i + Math.min(retry, 10));
      }
    }
  }));
  const final = await first.query(`SELECT n FROM ${counters} WHERE id = 1`);
  assert.deepEqual(bodies(final, 'D').map((row) => decodeRow(row).map(String)), [['32']]);
}

async function main() {
  const [portString, certPath] = process.argv.slice(2);
  const port = Number(portString);
  assert(Number.isInteger(port) && port >= 1 && port <= 65535 && certPath, 'usage: node probe.mjs PORT CERT.der');
  const cert = readFileSync(certPath);
  await assert.rejects(connect(port, cert, 'wrong_password'), (err) => err instanceof PgError && err.code === '28P01');
  const connections = await Promise.allSettled(Array.from({ length: 8 }, () => connect(port, cert, 'interop_password')));
  const clients = connections.flatMap((result) => result.status === 'fulfilled' ? [result.value] : []);
  try {
    const failure = connections.find((result) => result.status === 'rejected');
    if (failure) throw failure.reason;
    await exercise(clients);
    console.log('[PASS] Node TCP/TLS 1.3, SCRAM, text/binary Extended Query and eight pipelined SI clients');
  } finally {
    for (const client of clients) client.close();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
