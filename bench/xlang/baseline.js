// Node 24 standard library comparator for the synthetic benchmark corpus.
'use strict';

const fs = require('node:fs');
const crypto = require('node:crypto');
const zlib = require('node:zlib');

function execute(work, input) {
  switch (work) {
    case 'json':
      // Input keys already occur in sorted order, which JSON.stringify retains.
      return [Buffer.from(JSON.stringify(JSON.parse(input))), 0];
    case 'regex': {
      const text = input.toString('ascii');
      const patterns = [/literalneedle/g, /status=(WARN|ERR)/g, /trace=[A-Z]{2}[0-9]{4}:done/g];
      const spans = patterns.map(re => Array.from(text.matchAll(re), m =>
        `${m.index}:${m.index + m[0].length}\n`).join('') + '|');
      return [Buffer.from(spans.join('')), 0];
    }
    case 'sha256':
      return [Buffer.from(crypto.createHash('sha256').update(input).digest('hex')), 0];
    case 'hmac':
      return [Buffer.from(crypto.createHmac('sha256', 'synthetic benchmark key').update(input).digest('hex')), 0];
    case 'base64': {
      const text = input.toString('base64');
      if (!Buffer.from(text, 'base64').equals(input)) throw Error('base64 roundtrip mismatch');
      return [Buffer.from(text, 'ascii'), 0];
    }
    case 'deflate': {
      const packed = zlib.deflateRawSync(input, {level: 6});
      return [zlib.inflateRawSync(packed), packed.length];
    }
    case 'url': {
      const lines = input.toString('ascii').trimEnd().split('\n');
      return [Buffer.from(lines.map(line => {
        const [base, ref] = line.split('\t');
        return new URL(ref, base).href + '\n';
      }).join('')), 0];
    }
    case 'nfc':
    case 'nfc-from-nfd':
    case 'nfd':
      return [Buffer.from(input.toString('utf8').normalize(work === 'nfd' ? 'NFD' : 'NFC')), 0];
    case 'upper':
      return [Buffer.from(input.toString('utf8').toUpperCase()), 0];
    default:
      throw Error(`unknown benchmark: ${work}`);
  }
}

const [work, source, target] = process.argv.slice(2);
const [output, compressed] = execute(work, fs.readFileSync(source));
if (target !== undefined) {
  fs.writeFileSync(target, output);
} else {
  const sample = Buffer.alloc(64);
  for (let i = 0; i < 64; i++) sample[i] = output[Math.floor(i * (output.length - 1) / 63)];
  console.log(`${output.length}:${sample.toString('hex')} ${compressed}`);
}
