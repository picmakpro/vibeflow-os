// verify.test.mjs — gate de forme : arbre committé conforme, clé d'API refusée sans jamais imprimer sa valeur.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readTree, loadSnapshot } from '../generator/lib/fsutil.mjs';
import { loadConfig } from '../generator/build.mjs';
import { verifyDist, KEY_PATTERNS } from '../generator/lib/verify.mjs';
import { MODULE, PLUGIN } from './agents-fixture.mjs';

const cfg = loadConfig(MODULE);
const args = (files) => ({
  distFiles: files,
  manifest: JSON.parse(files.get('manifest.json').bytes.toString('utf8')),
  topology: cfg.topology,
  perimeter: cfg.perimeter,
  rules: cfg.rules,
  exceptions: cfg.exceptions,
  snapshot: loadSnapshot(PLUGIN, cfg.perimeter),
  endContract: cfg.templates.endContract,
  endContractBase: cfg.templates.endContractBase,
});

test('verifyDist sur l\'arbre committé : aucun refus', () => {
  assert.deepEqual(verifyDist(args(readTree(`${MODULE}dist`))), []);
});

test('fausse clé OpenRouter fabriquée par concaténation : refus cle-api sans la valeur', () => {
  const files = readTree(`${MODULE}dist`);
  const fake = `${['sk', 'or', 'v1'].join('-')}-${'a'.repeat(64)}`;
  const f = files.get('agents/vf-coder.md');
  files.set('agents/vf-coder.md', { bytes: Buffer.concat([f.bytes, Buffer.from(`${fake}\n`)]), executable: false });
  const out = verifyDist(args(files)).filter((r) => r.code === 'cle-api');
  assert.equal(out.length, 1);
  assert.ok(!JSON.stringify(out).includes(fake));
  assert.match(out[0].detail, /openrouter/);
});

test('cinq motifs de fournisseur compilés', () => {
  assert.deepEqual(Object.keys(KEY_PATTERNS).sort(), ['deepseek', 'moonshot', 'openrouter', 'venice', 'zhipu']);
});
