// generator-native.test.mjs — étape `native` du générateur (92-07, P92-D-08, OC-D-23 a) : copie octet pour octet dans
// buildDist, erreur de collision, arbre écrit = BUILD.files, entrées du manifeste.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync, readFileSync, mkdirSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { buildDist, writeDist } from '../generator/build.mjs';
import { readTree, sha256Hex } from '../generator/lib/fsutil.mjs';
import { collectNative, readNative } from '../generator/lib/native.mjs';
import { MODULE, PLUGIN } from './agents-fixture.mjs';

const NAMES = ['vf-init', 'vf-models', 'vf-model-probe'];
let BUILD;
const dirs = [];
const tmp = () => { const d = mkdtempSync(join(tmpdir(), 'vf-oc-native-')); dirs.push(d); return d; };
before(() => { BUILD = buildDist({ pluginRoot: PLUGIN, moduleRoot: MODULE }); });
process.on('exit', () => { for (const d of dirs) rmSync(d, { recursive: true, force: true }); });

const f = (s) => ({ bytes: Buffer.from(s, 'utf8'), executable: false });

test('G1 : copies au même chemin relatif et mêmes octets ; collision → erreur qui nomme le chemin ; native/ absent → liste vide', () => {
  const nat = new Map([['commands/a.md', f('A')], ['commands/b.md', f('B')]]);
  const out = collectNative(nat, new Set(['commands/z.md']));
  assert.deepEqual([...out.keys()], ['commands/a.md', 'commands/b.md']);
  assert.ok(Buffer.compare(out.get('commands/a.md').bytes, Buffer.from('A')) === 0);
  assert.throws(() => collectNative(nat, new Set(['commands/b.md'])), /commands\/b\.md/);
  assert.equal(collectNative(new Map(), new Set(['x'])).size, 0);
  const vide = tmp();
  assert.equal(readNative(vide).size, 0);
  mkdirSync(join(vide, 'native/commands'), { recursive: true });
  writeFileSync(join(vide, 'native/commands/c.md'), 'C');
  assert.deepEqual([...readNative(vide).keys()], ['commands/c.md']);
});

test('G2 : generate produit commands/vf-init.md identique à native/ ; déterministe ; arbre écrit = BUILD.files (octets, modes)', () => {
  for (const n of NAMES) {
    assert.ok(Buffer.compare(BUILD.files.get(`commands/${n}.md`).bytes, readFileSync(join(MODULE, `native/commands/${n}.md`))) === 0, n);
  }
  const a = tmp();
  const b = tmp();
  writeDist(a, BUILD.files, []);
  writeDist(b, buildDist({ pluginRoot: PLUGIN, moduleRoot: MODULE }).files, []);
  const ta = readTree(a);
  const tb = readTree(b);
  assert.deepEqual([...ta.keys()], [...tb.keys()]);
  assert.deepEqual([...ta.keys()], [...BUILD.files.keys()].sort());
  for (const [k, x] of ta) {
    assert.ok(Buffer.compare(x.bytes, tb.get(k).bytes) === 0, k);
    assert.ok(Buffer.compare(x.bytes, BUILD.files.get(k).bytes) === 0, k);
    assert.equal(x.executable, BUILD.files.get(k).executable, k);
  }
});

test('G3 : chaque copie native figure dans manifest.files (sha256, 644, from native/), jamais dans manifest.commands', () => {
  for (const n of NAMES) {
    const e = BUILD.manifest.files.find((x) => x.path === `commands/${n}.md`);
    assert.ok(e, n);
    assert.equal(e.mode, '644');
    assert.equal(e.sha256, sha256Hex(readFileSync(join(MODULE, `native/commands/${n}.md`))));
    assert.equal(e.from, `plugin/opencode/native/commands/${n}.md`);
    assert.ok(!BUILD.manifest.commands.some((c) => c.target === `commands/${n}.md`), n);
  }
  assert.equal(BUILD.report.counts.natives, 3);
  assert.equal(BUILD.report.counts.commands, 13);
});
