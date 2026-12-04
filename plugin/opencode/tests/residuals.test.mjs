// residuals.test.mjs — comptage résiduel (OCED-05) : tout résidu Claude est couvert, toute exception est vivante.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildDist, loadConfig } from '../generator/build.mjs';
import { checkExceptions, validateExceptions } from '../generator/lib/rewrite.mjs';
import { MODULE, PLUGIN } from './agents-fixture.mjs';

const BUILD = buildDist({ pluginRoot: PLUGIN, moduleRoot: MODULE });
const CFG = loadConfig(MODULE);
const rewritten = () => {
  const m = new Map();
  for (const [p, f] of BUILD.files) if (!p.startsWith('scripts/') && p.endsWith('.md')) m.set(p, f.bytes.toString('utf8'));
  return m;
};

test('aucun résidu non couvert, aucune exception périmée (diagnostic : nombre d\'entrées)', (t) => {
  t.diagnostic(`exceptions déclarées : ${CFG.exceptions.length} (alarme au-delà de 60)`);
  assert.deepEqual(BUILD.report.uncovered, []);
  assert.deepEqual(BUILD.report.stale, []);
});

test('mutation : retirer une entrée → uncovered ; altérer la ligne protégée → stale ; motif vide → erreur', () => {
  assert.ok(CFG.exceptions.length > 0);
  const tokens = CFG.rules.residualTokens;
  const fewer = CFG.exceptions.slice(1);
  assert.ok(checkExceptions(rewritten(), fewer, tokens, CFG.rules.labData).uncovered.length >= 1);
  const e = CFG.exceptions[0];
  const m = rewritten();
  const lines = m.get(e.path).split('\n');
  lines[e.line - 1] = 'ligne propre';
  m.set(e.path, lines.join('\n'));
  assert.ok(checkExceptions(m, CFG.exceptions, tokens, CFG.rules.labData).stale.length >= 1);
  assert.throws(() => validateExceptions({ exceptions: [{ ...e, motif: '' }] }), /motif/);
});

test('chaque exception porte un motif non vide', () => {
  for (const e of CFG.exceptions) assert.ok(e.motif && e.motif.trim() !== '', `${e.path}:${e.line}`);
});
