// dispatch-graph.test.mjs — profondeur de dispatch ≤ 2 calculée depuis les permissions générées (P90-D-03, OCED-06).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildDispatchGraph, depthReport, checkDispatchDepth } from '../generator/lib/dispatch-graph.mjs';
import { splitFrontmatter } from '../generator/lib/frontmatter.mjs';
import { topology, perimeter, buildAllAgentTexts } from './agents-fixture.mjs';

const TEXTS = buildAllAgentTexts();
const OPTS = { primary: 'vibeflow', externals: topology.externals, composedIds: Object.keys(perimeter.composed), maxDepth: 2 };
const graph = () => buildDispatchGraph(new Map(TEXTS), topology.externals);

// ajoute une règle `subagent <cible> allow` à la fin des permissions d'un texte généré
function withEdge(id, target) {
  const m = new Map(TEXTS);
  m.set(id, `${m.get(id).replace(/\n---\n/, `\n  - action: subagent\n    resource: "${target}"\n    effect: allow\n---\n`)}`);
  return m;
}

test('graphe des 9 agents : niveaux et profondeur maximale', () => {
  const g = graph();
  const rep = depthReport(g, { primary: 'vibeflow', externals: topology.externals });
  assert.equal(rep.depthOf.get('vibeflow'), 0);
  assert.equal(rep.depthOf.get('vf-crafter'), 1);
  assert.equal(rep.depthOf.get('vf-design-judge'), 1);
  assert.equal(rep.maxDepth, 2);
  assert.deepEqual(rep.problems, []);
  for (const [id, d] of rep.depthOf) {
    if (d === 2) assert.deepEqual(g.get(id) || [], [], `${id} à la profondeur 2 doit être une feuille`);
  }
});

test('feuilles : crafter, juge, validateur, skill-creator n\'ont aucune cible ; aucun agent composé n\'existe', () => {
  const g = graph();
  for (const id of ['vf-crafter', 'vf-design-judge', 'vibeflow-validator', 'skill-creator']) assert.deepEqual(g.get(id), [], id);
  for (const c of Object.keys(perimeter.composed)) assert.ok(!g.has(c), c);
  assert.deepEqual(g.get('vf-reviewer'), ['gsd-code-reviewer']);
});

test('checkDispatchDepth sur l\'état généré : aucun refus', () => {
  assert.deepEqual(checkDispatchDepth(graph(), OPTS), []);
});

test('mutation : vf-crafter -> vf-coder rend un refus profondeur nommant agents/vf-crafter.md', () => {
  const g = buildDispatchGraph(withEdge('vf-crafter', 'vf-coder'), topology.externals);
  const out = checkDispatchDepth(g, OPTS);
  assert.ok(out.some((r) => r.code === 'profondeur' && r.path === 'agents/vf-crafter.md'), JSON.stringify(out));
});

test('mutation : subagent * allow sur vf-reviewer (joker) → refus', () => {
  const g = buildDispatchGraph(withEdge('vf-reviewer', '*'), topology.externals);
  const out = checkDispatchDepth(g, OPTS);
  assert.ok(out.some((r) => r.path === 'agents/vf-reviewer.md' && /joker/.test(r.detail)), JSON.stringify(out));
});

test('mutation : un agent composé présent dans le graphe → refus', () => {
  const m = new Map(TEXTS);
  m.set('vibeflow-head', TEXTS.get('vf-reviewer'));
  const out = checkDispatchDepth(buildDispatchGraph(m, topology.externals), OPTS);
  assert.ok(out.some((r) => r.path === 'agents/vibeflow-head.md' && /composé/.test(r.detail)), JSON.stringify(out));
});

test('mutation : la chaîne vf-crafter -> vf-coder -> gsd-* est refusée (le texte muté porte bien l\'arête)', () => {
  const m = withEdge('vf-crafter', 'vf-coder');
  const g = buildDispatchGraph(m, topology.externals);
  const out = checkDispatchDepth(g, OPTS);
  assert.ok(out.length > 0);
  assert.ok(splitFrontmatter(m.get('vf-crafter')).fmLines.some((l) => l.includes('vf-coder')));
});
