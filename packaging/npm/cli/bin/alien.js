#!/usr/bin/env node
'use strict';

const { spawnSync } = require('node:child_process');
const { readFileSync } = require('node:fs');
const { dirname, join } = require('node:path');
const { version, optionalDependencies } = require('../package.json');
const tool = '@TOOL@';
const name = `@alienlang/${process.platform}-${process.arch}`;

try {
  if (optionalDependencies[name] !== version) {
    throw new Error(`unsupported platform: ${process.platform}-${process.arch}`);
  }
  const manifest = require.resolve(`${name}/package.json`);
  const pkg = JSON.parse(readFileSync(manifest, 'utf8'));
  const root = dirname(manifest);
  if (pkg.name !== name || pkg.version !== version ||
      readFileSync(join(root, 'VERSION'), 'utf8') !== `v${version}\n`) {
    throw new Error(`expected ${name}@${version}`);
  }
  const file = process.platform === 'win32' ? `${tool}.exe` : tool;
  const result = spawnSync(join(root, 'bin', file), process.argv.slice(2), { stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.signal) process.kill(process.pid, result.signal);
  else process.exitCode = result.status;
} catch (error) {
  console.error(`${tool}: ${error.message}`);
  if (error.code === 'MODULE_NOT_FOUND') {
    console.error(`Reinstall @alienlang/cli with optional dependencies enabled (${name}@${version}).`);
  }
  process.exitCode = 1;
}
