// fsutil.test.mjs — entrées-sorties du générateur : garde de chemin, instantané, arbres (T-90-01, T-90-02).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  mkdtempSync,
  mkdirSync,
  writeFileSync,
  symlinkSync,
  rmSync,
  chmodSync,
  readFileSync,
  statSync,
  existsSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import {
  cmpCodeUnits,
  safeJoin,
  sha256Hex,
  loadSnapshot,
  readTree,
  prepareOutDir,
  writeTree,
} from '../generator/lib/fsutil.mjs';

function tmp(t) {
  const d = mkdtempSync(join(tmpdir(), 'vf-oc-'));
  t.after(() => rmSync(d, { recursive: true, force: true }));
  return d;
}

test('cmpCodeUnits : ordre des unités de code, pas de la locale', () => {
  assert.deepEqual(['b', 'B', 'a', 'é'].sort(cmpCodeUnits), ['B', 'a', 'b', 'é']);
  assert.equal(cmpCodeUnits('a', 'a'), 0);
});

test('safeJoin : refus et témoin vert', () => {
  const root = '/tmp/vf-root';
  for (const bad of ['../x', '/etc/x', 'a/../../b', 'a\0b', 'a\\b', '', 'a/..']) {
    assert.throws(() => safeJoin(root, bad), /fsutil:/, JSON.stringify(bad));
  }
  assert.equal(safeJoin(root, 'a/b.md'), '/tmp/vf-root/a/b.md');
});

test('sha256Hex : valeur connue', () => {
  assert.equal(sha256Hex(Buffer.from('abc')), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
});

function makePlugin(t) {
  const root = tmp(t);
  const w = (rel, txt, mode) => {
    const p = join(root, rel);
    mkdirSync(join(p, '..'), { recursive: true });
    writeFileSync(p, txt);
    if (mode) chmodSync(p, mode);
  };
  w('m1/AGENT.md', 'a');
  w('m1/scripts/x.sh', 'echo', 0o755);
  w('m1/scripts/tests/t.sh', 'no');
  w('m1/hooks/h.sh', 'no');
  w('m1/README.md', 'no');
  w('m1/VERSION', 'no');
  w('m1/skills/s/README.md', 'garde : seule la racine du module est exclue');
  w('commands/c.md', 'c');
  w('_internal/lib/vf-portable.sh', 'p');
  return root;
}
const PERIM = {
  modules: ['m1'],
  extraDirs: ['commands'],
  engineScripts: ['_internal/lib/vf-portable.sh'],
  snapshotExclude: { dirNames: ['tests', 'hooks'], fileNames: ['README.md', 'VERSION'] },
};

test('loadSnapshot : tri, exclusions, mode exécutable repris', (t) => {
  const root = makePlugin(t);
  const snap = loadSnapshot(root, PERIM);
  assert.deepEqual([...snap.keys()], [
    '_internal/lib/vf-portable.sh',
    'commands/c.md',
    'm1/AGENT.md',
    'm1/scripts/x.sh',
    'm1/skills/s/README.md',
  ]);
  assert.equal(snap.get('m1/scripts/x.sh').executable, true);
  assert.equal(snap.get('m1/AGENT.md').executable, false);
  assert.equal(snap.get('m1/AGENT.md').bytes.toString(), 'a');
});

test('loadSnapshot : lien symbolique refusé, dossier absent refusé', (t) => {
  const root = makePlugin(t);
  symlinkSync('/etc/hosts', join(root, 'm1/lien'));
  assert.throws(() => loadSnapshot(root, PERIM), /lien symbolique refusé m1\/lien/);
  const root2 = makePlugin(t);
  assert.throws(() => loadSnapshot(root2, { ...PERIM, modules: ['absent'] }), /absent/);
  const root3 = makePlugin(t);
  rmSync(join(root3, 'commands'), { recursive: true });
  symlinkSync(root3, join(root3, 'commands'));
  assert.throws(() => loadSnapshot(root3, PERIM), /lien symbolique refusé/);
});

test('readTree : même forme ; writeTree puis readTree = aller-retour, modes compris', (t) => {
  const d = tmp(t);
  const files = new Map([
    ['b/y.sh', { bytes: Buffer.from('#!/bin/sh\n'), executable: true }],
    ['a.md', { bytes: 'texte\n', executable: false }],
  ]);
  writeTree(d, files);
  const back = readTree(d);
  assert.deepEqual([...back.keys()], ['a.md', 'b/y.sh']);
  assert.equal(back.get('b/y.sh').executable, true);
  assert.equal(back.get('a.md').bytes.toString(), 'texte\n');
  assert.equal(statSync(join(d, 'b/y.sh')).mode & 0o777, 0o755);
  assert.equal(statSync(join(d, 'a.md')).mode & 0o777, 0o644);
  assert.throws(() => writeTree(d, new Map([['../evil', { bytes: 'x', executable: false }]])), /fsutil:/);
  assert.equal(existsSync(join(d, '..', 'evil')), false);
});

test('prepareOutDir : refus et témoin vert', (t) => {
  const d = tmp(t);
  // dossier inexistant : créé
  const out = join(d, 'dist');
  prepareOutDir(out, []);
  assert.ok(existsSync(out));
  // non vide sans manifest.json : refusé
  writeFileSync(join(out, 'autre.txt'), 'x');
  assert.throws(() => prepareOutDir(out, []), /sans manifest\.json/);
  // avec manifest.json : vidé
  writeFileSync(join(out, 'manifest.json'), '{}');
  prepareOutDir(out, []);
  assert.equal(existsSync(join(out, 'autre.txt')), false);
  assert.equal(existsSync(join(out, 'manifest.json')), false);
  // chemins protégés : égal, parent, enfant
  const src = join(d, 'src');
  mkdirSync(src);
  assert.throws(() => prepareOutDir(src, [src]), /protégé/);
  assert.throws(() => prepareOutDir(d, [src]), /protégé/);
  assert.throws(() => prepareOutDir(join(src, 'sous'), [src]), /protégé/);
  // racine et HOME
  assert.throws(() => prepareOutDir('/', []), /refusé/);
  assert.throws(() => prepareOutDir(process.env.HOME || '/root', []), /refusé/);
});

test('les fichiers lus restent intacts (lecture seule)', (t) => {
  const root = makePlugin(t);
  const before = readFileSync(join(root, 'm1/AGENT.md'), 'utf8');
  loadSnapshot(root, PERIM);
  assert.equal(readFileSync(join(root, 'm1/AGENT.md'), 'utf8'), before);
});
