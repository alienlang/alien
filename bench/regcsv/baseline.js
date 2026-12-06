// Node 24 comparator: V8 RegExp, RFC 4180 CSV, template renderer, and Date/RFC 3339 datetime.
'use strict';

const fs = require('node:fs');

function workRegexScan(input, verify) {
  const text = input.toString('latin1');
  const pats = [
    /X-Trace-Id: [0-9a-f]{16}/g,
    /(GET|POST|PUT|DELETE) \/[a-z0-9/_-]+/g,
    /[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z/g,
    /[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}/g,
    /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/g,
    /[a-z0-9._+-]+@[a-z0-9.-]+\.[a-z]{2,}/g,
  ];
  const chunks = [];
  for (const re of pats) {
    let cnt = 0, sSum = 0, eSum = 0;
    let m;
    while ((m = re.exec(text)) !== null) {
      const st = m.index;
      const en = st + m[0].length;
      cnt++;
      sSum += st;
      eSum += en;
      if (verify) chunks.push(`${st}:${en};`);
    }
    chunks.push(`${verify ? '|' : ''}${cnt}:${sSum}:${eSum}\n`);
  }
  return Buffer.from(chunks.join(''), 'latin1');
}

function workRegexCap(input, verify) {
  const text = input.toString('latin1');
  const reCap = /(GET|POST|PUT|DELETE) (\/[a-z0-9/_-]+) ([0-9]{3})/gd;
  const reRep = /status=([45][0-9]{2})/g;
  const parts = [];
  let cnt = 0, chk = 0;
  let m;
  while ((m = reCap.exec(text)) !== null) {
    const [g1s, g1e] = m.indices[1];
    const [g2s, g2e] = m.indices[2];
    const [g3s, g3e] = m.indices[3];
    cnt++;
    chk += (g1e - g1s) + 3 * (g2e - g2s) + 7 * (g3e - g3s);
    if (verify) parts.push(`${g1s}:${g1e},${g2s}:${g2e},${g3s}:${g3e}\n`);
  }
  parts.push(`CAP:${cnt}:${chk}\n`);
  parts.push(text.replace(reRep, 'ALERT[$1]'));
  return Buffer.from(parts.join(''), 'latin1');
}

function workRegexRedos(input) {
  const text = input.toString('latin1');
  const re = /(a+)+b/;
  const m0 = re.test(text) ? '1' : '0';
  const m1 = re.test(text + 'b') ? '1' : '0';
  return Buffer.from(`${m0}\n${m1}\n`, 'latin1');
}

function csvEncodeField(s) {
  if (s.indexOf(',') < 0 && s.indexOf('"') < 0 && s.indexOf('\n') < 0 && s.indexOf('\r') < 0) return s;
  return '"' + s.replace(/"/g, '""') + '"';
}

function workCSV(input) {
  const s = input.toString('utf8');
  const n = s.length;
  const rows = [];
  let i = 0;
  while (i < n) {
    const row = [];
    while (true) {
      if (i < n && s.charCodeAt(i) === 34) {
        i++;
        let cell = '';
        let seg = i;
        while (i < n) {
          const c = s.charCodeAt(i);
          if (c === 34) {
            if (i + 1 < n && s.charCodeAt(i + 1) === 34) {
              cell += s.slice(seg, i + 1);
              i += 2;
              seg = i;
            } else {
              cell += s.slice(seg, i);
              i++;
              break;
            }
          } else {
            i++;
          }
        }
        row.push(cell);
      } else {
        const seg = i;
        while (i < n) {
          const c = s.charCodeAt(i);
          if (c === 44 || c === 10 || c === 13) break;
          i++;
        }
        row.push(s.slice(seg, i));
      }
      if (i >= n) break;
      const sep = s.charCodeAt(i++);
      if (sep === 44) continue;
      if (sep === 13 && i < n && s.charCodeAt(i) === 10) i++;
      break;
    }
    rows.push(row);
  }
  const hdr = rows[0];
  const colRegion = hdr.indexOf('region');
  const colAmount = hdr.indexOf('amount');
  let count = 0, sum = 0, mn = Infinity, mx = -Infinity;
  const hist = new Map();
  for (let r = 1; r < rows.length; r++) {
    const row = rows[r];
    const amtS = row[colAmount];
    if (amtS.length > 0) {
      const v = Number(amtS);
      sum += v;
      if (v < mn) mn = v;
      if (v > mx) mx = v;
      count++;
    }
    const reg = row[colRegion];
    hist.set(reg, (hist.get(reg) || 0) + 1);
  }
  const keys = Array.from(hist.keys()).sort();
  const out = [`COUNT=${count} SUM=${sum} MIN=${mn} MAX=${mx}\n`];
  for (const k of keys) out.push(`${k}=${hist.get(k)}\n`);
  for (let r = 0; r < rows.length; r++) {
    const row = rows[r];
    out.push(row.map(csvEncodeField).join(',') + '\n');
  }
  return Buffer.from(out.join(''), 'utf8');
}

function htmlEsc(s) {
  return s.replace(/[&<>"']/g, ch => {
    switch (ch) {
      case '&': return '&amp;';
      case '<': return '&lt;';
      case '>': return '&gt;';
      case '"': return '&quot;';
      default: return '&#39;';
    }
  });
}

function workTemplate(input) {
  const lines = input.toString('utf8').trimEnd().split('\n');
  const items = new Array(lines.length);
  for (let i = 0; i < lines.length; i++) {
    const p = lines[i].split('\t');
    items[i] = { id: p[0], name: p[1], dept: p[2], active: p[3] === '1', amount: p[4], note: p[5], tag: p[6] };
  }
  const title = 'Quarterly Report <Q4> & Summary';
  const parts = [
    `<!DOCTYPE html>\n<html><head><title>${htmlEsc(title)}</title></head>\n<body><h1>${htmlEsc(title)}</h1><table>\n`,
  ];
  for (let i = 0; i < items.length; i++) {
    const it = items[i];
    const dept = htmlEsc(it.dept.trim().toUpperCase());
    const tag = htmlEsc((it.tag || 'GENERAL').toLowerCase());
    const note = htmlEsc(it.note.length > 48 ? it.note.slice(0, 48) : it.note);
    parts.push(`<tr class="${it.active ? 'ok' : 'off'}"><td>${htmlEsc(it.id)}</td><td>${htmlEsc(it.name)}</td><td>${dept}</td><td>${tag}</td><td>${htmlEsc(it.amount)}</td><td>${note}</td></tr>\n`);
  }
  parts.push(`</table><p>Total: ${items.length}</p></body></html>\n`);
  return Buffer.from(parts.join(''), 'utf8');
}

function leapY(y) { return (y & 3) === 0 && (y % 100 !== 0 || y % 400 === 0); }
function mDays(y, m) {
  if (m === 2) return leapY(y) ? 29 : 28;
  return (m === 4 || m === 6 || m === 9 || m === 11) ? 30 : 31;
}
function pad2(n) { return n < 10 ? '0' + n : '' + n; }
function pad4(n) { return n < 10 ? '000' + n : n < 100 ? '00' + n : n < 1000 ? '0' + n : '' + n; }

function workDatetime(input) {
  const lines = input.toString('ascii').split('\n');
  const out = [];
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    if (line.length === 0) continue;
    const ms = Date.parse(line);
    const epoch = Math.floor(ms / 1000);
    const y = Number(line.slice(0, 4));
    const m = Number(line.slice(5, 7));
    const d = Number(line.slice(8, 10));
    const d1 = new Date(Date.UTC(y, m - 1, d + 17));
    const idx = d1.getUTCFullYear() * 12 + d1.getUTCMonth() + 5;
    const y2 = Math.floor(idx / 12);
    const m2 = (idx % 12) + 1;
    const d2 = Math.min(d1.getUTCDate(), mDays(y2, m2));
    const dt2 = new Date(Date.UTC(y2, m2 - 1, d2));
    const dow = dt2.getUTCDay();
    const jan1 = Date.UTC(y2, 0, 1);
    const doy = Math.floor((dt2.getTime() - jan1) / 86400000) + 1;
    const conv = new Date((epoch + 3661 - 18000) * 1000);
    out.push(
      `${pad4(conv.getUTCFullYear())}-${pad2(conv.getUTCMonth() + 1)}-${pad2(conv.getUTCDate())}T` +
      `${pad2(conv.getUTCHours())}:${pad2(conv.getUTCMinutes())}:${pad2(conv.getUTCSeconds())}-05:00 ` +
      `${pad4(y2)}-${pad2(m2)}-${pad2(d2)} ${dow} ${doy}\n`
    );
  }
  return Buffer.from(out.join(''), 'ascii');
}

const [work, source, verifyPath] = process.argv.slice(2);
const input = fs.readFileSync(source);
const verify = verifyPath !== undefined;
let output;
switch (work) {
  case 'regex-scan': output = workRegexScan(input, verify); break;
  case 'regex-cap': output = workRegexCap(input, verify); break;
  case 'regex-redos': output = workRegexRedos(input); break;
  case 'csv': output = workCSV(input); break;
  case 'template': output = workTemplate(input); break;
  case 'datetime': output = workDatetime(input); break;
  default: throw new Error(`unknown work: ${work}`);
}
if (verify) {
  fs.writeFileSync(verifyPath, output);
} else {
  const samp = Buffer.alloc(64);
  const n = output.length;
  for (let i = 0; i < 64; i++) samp[i] = output[n === 1 ? 0 : Math.floor(i * (n - 1) / 63)];
  console.log(`${n}:${samp.toString('hex')}`);
}
