// end-contract.test.mjs — S6 de la revue 90 : le contrat de fin générique posé en pied de chaque sous-agent ne doit
// pas écraser le contrat de retour propre à l'agent (`axes`, `preuves` du reviewer) : il renvoie au bloc typé de
// SON contrat, champs additionnels inclus, au lieu de réécrire un schéma fermé à trois champs.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { readTree } from '../generator/lib/fsutil.mjs';
import { MODULE } from './agents-fixture.mjs';

const TEMPLATE = readFileSync(fileURLToPath(new URL('../generator/templates/end-contract.md', import.meta.url)), 'utf8');
const DIST = readTree(`${MODULE}dist`);
const agent = (id) => DIST.get(`agents/${id}.md`).bytes.toString('utf8');

test('le gabarit renvoie au bloc typé du contrat propre, champs additionnels inclus', () => {
  assert.match(TEMPLATE, /bloc typé de ton contrat de retour/);
  assert.match(TEMPLATE, /champs additionnels inclus/);
});

test('le gabarit n\'écrit plus un schéma fermé { "statut", "findings", "noeuds_debloques" }', () => {
  assert.ok(!/\{ "statut"/.test(TEMPLATE), 'schéma fermé encore présent');
});

test('vf-reviewer : son contrat propre (axes, preuves) précède le pied générique, qui ne le contredit pas', () => {
  const t = agent('vf-reviewer');
  const iFoot = t.indexOf('## Contrat de fin (édition OpenCode)');
  assert.ok(iFoot > 0);
  const body = t.slice(0, iFoot);
  assert.match(body, /axes\.standards/);
  assert.match(body, /\*\*`preuves`\*\*/);
  const foot = t.slice(iFoot);
  assert.match(foot, /champs additionnels inclus/);
  assert.ok(!/\{ "statut"/.test(foot));
});

test('chaque sous-agent porte le pied corrigé', () => {
  for (const id of ['vf-coder', 'vf-reviewer', 'vf-auditer', 'vf-crafter', 'vf-design-judge', 'vibeflow-conductor', 'vibeflow-validator', 'skill-creator']) {
    assert.match(agent(id), /champs additionnels inclus/, id);
  }
});
