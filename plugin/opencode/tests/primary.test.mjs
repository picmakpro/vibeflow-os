// primary.test.mjs — agent primaire vibeflow (P90-D-02, OCED-06) : forme, ordre, références, plafond de lignes.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { splitFrontmatter, fieldValue } from '../generator/lib/frontmatter.mjs';
import { findResiduals } from '../generator/lib/rewrite.mjs';
import { parsePermissionsYaml } from '../generator/lib/permissions.mjs';
import { composePrimary } from '../generator/lib/agents.mjs';
import { topology, perimeter, loaded, templates, snapshot, plan, PLUGIN } from './agents-fixture.mjs';

const composed = composePrimary({ topology, template: templates.primary, perimeter });

test('composePrimary : frontmatter exact, jamais question deny / hidden / model / name', () => {
  const p = splitFrontmatter(composed.text);
  assert.deepEqual(p.order, ['description', 'mode', 'steps', 'permissions']);
  assert.equal(p.fields.description.raw, `description: "${topology.agents.vibeflow.description}"`);
  assert.equal(fieldValue(p, 'mode'), 'primary');
  assert.equal(fieldValue(p, 'steps'), '300');
  const rules = parsePermissionsYaml(p.fmLines);
  assert.deepEqual(rules[0], { action: 'subagent', resource: '*', effect: 'deny' });
  assert.deepEqual(
    rules.slice(1).map((r) => r.resource),
    topology.agents.vibeflow.allow,
  );
  assert.ok(rules.slice(1).every((r) => r.action === 'subagent' && r.effect === 'allow'));
  assert.ok(!rules.some((r) => r.action === 'question' || r.action === 'task'));
});

test('le fichier généré compte au plus 300 lignes (diagnostic)', (t) => {
  const n = composed.text.split('\n').length - 1;
  t.diagnostic(`vibeflow.md généré : ${n} lignes (plafond 300)`);
  assert.ok(n <= 300, `${n} lignes`);
  const tpl = templates.primary.split('\n').length - 1;
  assert.ok(tpl >= 150 && tpl <= 234, `gabarit : ${tpl} lignes`);
});

test('six sections dans l\'ordre, et les marqueurs imposés', () => {
  const titles = [...composed.text.matchAll(/^## (.*)$/gm)].map((m) => m[1]);
  assert.deepEqual(titles, [
    'Mission et lois',
    "Carte d'intention",
    'Contrat de dispatch OpenCode',
    'Un rôle, pas un dispatch',
    'Références à lire à la demande',
    'Garde-fous',
  ]);
  for (const needle of ['state="completed"', 'metadata.state', 'sessionID', 'question', 'ADR-031', 'BOOT-04']) {
    assert.ok(composed.text.includes(needle), needle);
  }
});

test('références citées : elles existent dans l\'instantané, et les rôles = les 4 valeurs de perimeter.composed', () => {
  for (const m of composed.text.matchAll(/(dev-orchestrator|conductor)-references\/([A-Za-z0-9_-]+)\.md/g)) {
    assert.ok(snapshot.has(`${m[1]}/references/${m[2]}.md`), `${m[0]} absent des sources`);
  }
  for (const m of composed.text.matchAll(/design-orchestrator-references\/([A-Za-z0-9_-]+)\.md/g)) {
    assert.ok(snapshot.has(`design-orchestrator/references/${m[1]}.md`), `${m[0]} absent des sources`);
  }
  const roles = [...new Set([...composed.text.matchAll(/opencode-roles\/([a-z-]+)\.md/g)].map((m) => m[1]))].sort();
  assert.deepEqual(roles, Object.values(perimeter.composed).sort());
  assert.ok(PLUGIN.length > 0);
});

test('aucun jeton résiduel dans le gabarit ; description sûre ; un seul primaire', () => {
  assert.deepEqual(findResiduals(templates.primary, loaded.residualTokens, loaded.labData), []);
  assert.ok(!/["\\]/.test(topology.agents.vibeflow.description));
  assert.equal(Object.values(topology.agents).filter((a) => a.mode === 'primary').length, 1);
  assert.equal(plan.composed.length, 4);
});

test('rouge : description avec guillemet ou gabarit sur primaire inconnu → erreur', () => {
  const bad = JSON.parse(JSON.stringify(topology));
  bad.agents.vibeflow.description = 'dit "x"';
  assert.throws(() => composePrimary({ topology: bad, template: 'x', perimeter }), /description du primaire/);
  const bad2 = JSON.parse(JSON.stringify(topology));
  bad2.agents.vibeflow.mode = 'subagent';
  assert.throws(() => composePrimary({ topology: bad2, template: 'x', perimeter }), /n'est pas le primaire/);
});
