// agents.test.mjs — conversion des agents (P90-D-01..05, P90-D-10, P90-D-11, OCED-03/04/07).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { loadSnapshot } from '../generator/lib/fsutil.mjs';
import { loadRules, compileRewriter, findResiduals, NOTICE_OPEN, NOTICE_CLOSE } from '../generator/lib/rewrite.mjs';
import { splitFrontmatter, fieldValue } from '../generator/lib/frontmatter.mjs';
import { buildDispatchGraph } from '../generator/lib/dispatch-graph.mjs';
import { convertSubagent, computeAllow, checkAgentForm, formatDigest } from '../generator/lib/agents.mjs';

const MODULE = fileURLToPath(new URL('../', import.meta.url));
const PLUGIN = fileURLToPath(new URL('../../', import.meta.url));
const read = (p) => readFileSync(p, 'utf8');
const jsonf = (rel) => JSON.parse(read(MODULE + rel));

export const perimeter = jsonf('generator/perimeter.json');
export const topology = jsonf('generator/topology.json');
const loaded = loadRules(jsonf('generator/rules.json'));
const rewriter = compileRewriter(loaded);
const templates = {
  notice: read(`${MODULE}generator/templates/notice.md`),
  endContract: read(`${MODULE}generator/templates/end-contract.md`),
};

function convert(id, sourceRel, extra = {}) {
  return convertSubagent({
    id,
    sourceRel,
    sourceText: read(PLUGIN + sourceRel),
    topology,
    perimeter,
    rewriter,
    noticeTriggers: loaded.noticeTriggers,
    templates,
    ...extra,
  });
}

test('tranche tracée : vf-reviewer converti de bout en bout', () => {
  const src = read(`${PLUGIN}dev-orchestrator/agents/vf-reviewer.md`);
  const r = convert('vf-reviewer', 'dev-orchestrator/agents/vf-reviewer.md');
  const p = splitFrontmatter(r.text);
  assert.deepEqual(p.order, ['description', 'mode', 'hidden', 'steps', 'permissions']);
  assert.equal(p.fields.description.raw, src.split('\n')[2]);
  assert.equal(fieldValue(p, 'mode'), 'subagent');
  assert.equal(fieldValue(p, 'hidden'), 'true');
  assert.equal(fieldValue(p, 'steps'), '80');
  // notice juste après le frontmatter ; aucun TaskStop hors du bloc
  const afterFm = r.text.split('\n').slice(p.bodyStartLine - 1);
  assert.equal(afterFm[0], NOTICE_OPEN);
  const lines = r.text.split('\n');
  const closeIdx = lines.indexOf(NOTICE_CLOSE);
  assert.ok(closeIdx > 0);
  assert.ok(!lines.slice(closeIdx + 1).join('\n').includes('TaskStop'));
  // se termine par le contrat de fin, un seul \n final
  assert.ok(r.text.endsWith(`${templates.endContract.trim()}\n`));
  assert.ok(!r.text.endsWith('\n\n'));
});

test('tranche tracée : arêtes de dispatch relues depuis le texte généré', () => {
  const r = convert('vf-reviewer', 'dev-orchestrator/agents/vf-reviewer.md');
  const g = buildDispatchGraph(new Map([['vf-reviewer', r.text]]), topology.externals);
  assert.deepEqual(g.get('vf-reviewer'), ['gsd-code-reviewer']);
});

test('tranche tracée : digest par champ', () => {
  const r = convert('vf-reviewer', 'dev-orchestrator/agents/vf-reviewer.md');
  const d = formatDigest(r.digest).split('\n');
  const line = (f) => d.find((l) => l.startsWith(`${f}: `));
  assert.match(line('tools'), /^tools: MAPPED — source "Read, Bash, TaskStop, Glob, Grep, Agent\(gsd-code-reviewer\)".* cible permissions "11 règles"$/);
  assert.match(line('disallowedTools'), /^disallowedTools: MAPPED/);
  assert.match(line('vf-internal'), /^vf-internal: MAPPED/);
  assert.match(line('memory'), /^memory: DEGRADED/);
  assert.match(line('model'), /^model: LOST/);
  assert.match(line('effort'), /^effort: LOST/);
  assert.equal(line('omitClaudeMd'), 'omitClaudeMd: ABSENT');
  assert.ok(r.losses.includes('TaskStop'));
});

test('tranche tracée : checkAgentForm conforme, puis contrat-fin sur une ligne ajoutée après', () => {
  const r = convert('vf-reviewer', 'dev-orchestrator/agents/vf-reviewer.md');
  const opts = { endContract: templates.endContract };
  assert.deepEqual(checkAgentForm('vf-reviewer', r.text, topology.agents['vf-reviewer'], opts), []);
  const mutated = `${r.text}une ligne après le contrat\n`;
  assert.ok(checkAgentForm('vf-reviewer', mutated, topology.agents['vf-reviewer'], opts).some((x) => x.code === 'contrat-fin'));
});

test('computeAllow : élagage de vf-coder, égalité avec la topologie vérifiée', () => {
  const tools = fieldValue(splitFrontmatter(read(`${PLUGIN}dev-orchestrator/agents/vf-coder.md`)), 'tools');
  const targets = tools.match(/Agent\(([^)]*)\)/)[1].split(',').map((s) => s.trim());
  const { allow, pruned } = computeAllow('vf-coder', targets, topology, perimeter);
  assert.ok(!allow.includes('vf-reviewer'));
  assert.ok(allow.includes('general'));
  assert.equal(allow.filter((t) => t.startsWith('gsd-')).length, 18);
  assert.deepEqual(pruned, [{ target: 'vf-reviewer', reason: 'elague-profondeur' }]);
  // écart : une topologie qui garderait vf-reviewer fait lever
  const bad = JSON.parse(JSON.stringify(topology));
  bad.agents['vf-coder'].allow.push('vf-reviewer');
  assert.throws(() => computeAllow('vf-coder', targets, bad, perimeter), /allowlist calculée ≠ topology\.json pour vf-coder/);
});

test('aucun jeton résiduel dans les gabarits de contrat et de notice (hors bloc déclaré)', () => {
  assert.deepEqual(findResiduals(templates.endContract, loaded.residualTokens), []);
  assert.deepEqual(findResiduals(templates.notice, loaded.residualTokens), []);
});
