import assert from 'node:assert/strict';
import test from 'node:test';
import { createRequire } from 'node:module';
import { mkdtemp, mkdir, writeFile, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createServer } from 'node:http';
import { createHash } from 'node:crypto';

const require = createRequire(import.meta.url);
const builderRequire = createRequire(require.resolve('app-builder-lib/package.json'));
const tar = builderRequire('tar');

test('builder archive creation and extraction retain files with the patched tar API', async () => {
  const root = await mkdtemp(join(tmpdir(), 'jwg-builder-tar-'));
  try {
    const input = join(root, 'input');
    await mkdir(join(input, 'nested'), { recursive: true });
    await writeFile(join(input, 'nested', 'video-metadata.json'), '{"fixture":true}\n');
    const file = join(root, 'fixture.tar.gz');
    // These are the options used by app-builder-lib's archive target.
    await tar.create({ file, portable: true, cwd: input, prefix: 'fixture', gzip: true }, ['.']);
    const { extractArchive } = builderRequire('./out/util/electronGet.js');
    const output = join(root, 'extracted');
    await extractArchive(file, output);
    assert.equal(await readFile(join(output, 'nested', 'video-metadata.json'), 'utf8'), '{"fixture":true}\n');
  } finally {
    await rm(root, { recursive: true, force: true });
  }
});

test('electron-rebuild node-gyp downloads and verifies synthetic headers using tar 8', async () => {
  const root = await mkdtemp(join(tmpdir(), 'jwg-node-gyp-tar-'));
  const version = '22.22.2';
  const requests = [];
  let server;
  try {
    const input = join(root, 'headers');
    await mkdir(join(input, 'include', 'node'), { recursive: true });
    await writeFile(join(input, 'include', 'node', 'node.h'), '// synthetic header\n');
    await writeFile(join(input, 'include', 'node', 'config.gypi'), '{}\n');
    const file = join(root, 'headers.tar.gz');
    await tar.create({ file, portable: true, cwd: input, prefix: `node-v${version}`, gzip: true }, ['.']);
    const archive = await readFile(file);
    const library = Buffer.from('synthetic node library');
    const hash = value => createHash('sha256').update(value).digest('hex');
    const routes = new Map([
      [`/v${version}/node-v${version}-headers.tar.gz`, archive],
      [`/v${version}/win-x64/node.lib`, library],
      [`/v${version}/SHASUMS256.txt`, Buffer.from(`${hash(archive)}  node-v${version}-headers.tar.gz\n${hash(library)}  win-x64/node.lib\n`)],
    ]);
    server = createServer((request, response) => {
      requests.push(request.url);
      const body = routes.get(request.url);
      response.writeHead(body ? 200 : 404);
      response.end(body ?? 'Unexpected fixture request');
    });
    await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
    const rebuildRequire = createRequire(require.resolve('@electron/rebuild'));
    const nodeGyp = rebuildRequire('node-gyp')();
    assert.equal(nodeGyp.version, '13.2.0');
    const base = `http://127.0.0.1:${server.address().port}`;
    nodeGyp.parseArgv(['node', 'node-gyp', 'install', version, `--dist-url=${base}`, '--arch=x64']);
    nodeGyp.devDir = join(root, 'installed');
    await nodeGyp.commands.install([version]);
    assert.equal(await readFile(join(nodeGyp.devDir, version, 'include', 'node', 'node.h'), 'utf8'), '// synthetic header\n');
    assert.equal(await readFile(join(nodeGyp.devDir, version, 'installVersion'), 'utf8'), `${nodeGyp.package.installVersion}\n`);
    assert.ok(requests.includes(`/v${version}/node-v${version}-headers.tar.gz`));
    assert.ok(requests.includes(`/v${version}/SHASUMS256.txt`));
    assert.ok(requests.every(path => routes.has(path)));
  } finally {
    if (server) await new Promise(resolve => server.close(resolve));
    await rm(root, { recursive: true, force: true });
  }
});
