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
  endContractBase: read(`${MODULE}generator/templates/end-contract-base.md`),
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
  const opts = { endContract: templates.endContract, endContractBase: templates.endContractBase };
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
  assert.equal(allow.filter((t) => t.startsWith('gsd-')).length, 21); // 18 d'origine + gsd-planner, gsd-executor, gsd-advisor-researcher (cycleChain, F1)
  assert.deepEqual(pruned, [{ target: 'vf-reviewer', reason: 'elague-profondeur' }]);
  // écart : une topologie qui garderait vf-reviewer fait lever
  const bad = JSON.parse(JSON.stringify(topology));
  bad.agents['vf-coder'].allow.push('vf-reviewer');
  assert.throws(() => computeAllow('vf-coder', targets, bad, perimeter), /allowlist calculée ≠ topology\.json pour vf-coder/);
});

test('aucun jeton résiduel dans les gabarits de contrat et de notice (hors bloc déclaré)', () => {
  assert.deepEqual(findResiduals(templates.endContract, loaded.residualTokens, loaded.labData), []);
  assert.deepEqual(findResiduals(templates.notice, loaded.residualTokens, loaded.labData), []);
});

// ---------------------------------------------------------------------------------------------
// Tâche 2 : les 12 sources (8 + 4), formes, mutations de forme, rôles-références
// ---------------------------------------------------------------------------------------------
import { planAgents, buildRoleReferences } from '../generator/lib/agents.mjs';

const SNAP = loadSnapshot(PLUGIN, perimeter);
const PLAN = planAgents(SNAP, perimeter, topology);
const ENTRY = (id) => topology.agents[id];
const OPTS = { endContract: templates.endContract, endContractBase: templates.endContractBase };
const convertPlanned = (g) =>
  convertSubagent({
    id: g.id,
    sourceRel: g.source,
    sourceText: SNAP.get(g.source).bytes.toString('utf8'),
    topology,
    perimeter,
    rewriter,
    noticeTriggers: loaded.noticeTriggers,
    templates,
  });

test('planAgents : 12 sources = 8 générés + 4 composés, aucune oubliée ni en double', () => {
  assert.equal(PLAN.generated.length + PLAN.composed.length, 12);
  assert.deepEqual(
    PLAN.generated.map((g) => g.id).sort(),
    ['skill-creator', 'vf-auditer', 'vf-coder', 'vf-crafter', 'vf-design-judge', 'vf-reviewer', 'vibeflow-conductor', 'vibeflow-validator'],
  );
  assert.deepEqual(
    PLAN.composed.map((c) => `${c.name}:${c.role}:${c.composedInto}`).sort(),
    ['vf-design-manager:design-manager:vibeflow', 'vf-dev-manager:dev-manager:vibeflow', 'vibeflow-design:design-head:vibeflow', 'vibeflow-head:head:vibeflow'],
  );
});

test('planAgents : nom inconnu, doublon, total ≠ attendu → erreur', () => {
  const snap = new Map(SNAP);
  const bytes = (s) => ({ bytes: Buffer.from(s), executable: false });
  snap.set('conductor/agents/extra.md', bytes('---\nname: agent-inconnu\ndescription: "x"\n---\n'));
  assert.throws(() => planAgents(snap, perimeter, topology), /inconnue de topology\.json/);
  const dup = new Map(SNAP);
  dup.set('conductor/agents/dup.md', bytes('---\nname: vf-coder\ndescription: "x"\n---\n'));
  assert.throws(() => planAgents(dup, perimeter, topology), /en double/);
  const fewer = { ...perimeter, expected: { ...perimeter.expected, agentSources: 13 } };
  assert.throws(() => planAgents(SNAP, fewer, topology), /attendues/);
});

test('computeAllow : l\'union des sources composées est incluse dans la topologie du primaire, vf-test-orchestrator élagué', () => {
  const targetsOf = (rel) => {
    const t = fieldValue(splitFrontmatter(SNAP.get(rel).bytes.toString('utf8')), 'tools');
    return t.match(/Agent\(([^)]*)\)/)[1].split(',').map((s) => s.trim());
  };
  const union = [...new Set([...targetsOf('dev-orchestrator/agents/vf-dev-manager.md'), ...targetsOf('design-orchestrator/agents/vf-design-manager.md')])];
  const { allow, pruned } = computeAllow('vibeflow', union, topology, perimeter);
  assert.ok(pruned.some((x) => x.target === 'vf-test-orchestrator' && x.reason === 'hors-perimetre'));
  for (const t of union.map((x) => (x === 'general-purpose' ? 'general' : x))) {
    if (t !== 'vf-test-orchestrator') assert.ok(allow.includes(t), t);
  }
  assert.ok(['vibeflow-conductor', 'vibeflow-validator', 'skill-creator'].every((t) => allow.includes(t)));
});

test('les 8 sous-agents : forme conforme, clés interdites absentes, préambule de skills, hidden sur les internes', () => {
  const FORBIDDEN = ['model', 'name', 'tools', 'memory', 'effort', 'skills', 'omitClaudeMd', 'disallowedTools', 'vf-internal', 'vf-requires', 'vf-mcp-tools'];
  for (const g of PLAN.generated) {
    const r = convertPlanned(g);
    assert.deepEqual(checkAgentForm(g.id, r.text, ENTRY(g.id), OPTS), [], g.id);
    const p = splitFrontmatter(r.text);
    for (const k of FORBIDDEN) assert.equal(p.fields[k], undefined, `${g.id} porte ${k}`);
    assert.ok(!p.order.some((k) => k.startsWith('vf-')), g.id);
    assert.equal(fieldValue(p, 'hidden') === 'true', ['vf-coder', 'vf-reviewer', 'vf-auditer', 'vf-crafter', 'vf-design-judge'].includes(g.id), g.id);
    assert.equal(fieldValue(p, 'mode'), 'subagent');
  }
  for (const id of ['vibeflow-conductor', 'vibeflow-validator', 'skill-creator']) {
    const g = PLAN.generated.find((x) => x.id === id);
    assert.match(convertPlanned(g).text, /Skills à charger avec l'outil `skill` avant de répondre : /, id);
  }
  const sc = convertPlanned(PLAN.generated.find((x) => x.id === 'skill-creator')).text;
  assert.match(sc, /répondre : skill-creator, skill-creator-workflow\n/);
  assert.doesNotMatch(sc, /A PERSONNALISER[^\n]*\n[^\n]*web-research[\s\S]{0,0}Skills/);
});

test('mutations de forme : chaque refus a sa mutation rouge', () => {
  const g = PLAN.generated.find((x) => x.id === 'vf-coder');
  const text = convertPlanned(g).text;
  const e = ENTRY('vf-coder');
  const codes = (t, en = e) => checkAgentForm('vf-coder', t, en, OPTS).map((x) => x.code);
  assert.deepEqual(codes(text), []);
  assert.ok(codes(text.replace('mode: subagent', 'mode: subagent\nmodel: x')).includes('model'));
  assert.ok(codes(text.replace('  - action: shell', '  - action: task\n    resource: "*"\n    effect: allow\n  - action: shell')).includes('task'));
  assert.ok(codes(text.replace('hidden: true\n', '')).includes('hidden'));
  assert.ok(codes(text.replace(/steps: \d+/, 'steps: 0')).includes('steps'));
  assert.ok(codes(text.replace(/steps: \d+/, 'steps: abc')).includes('steps'));
  assert.ok(codes(text.replace('mode: subagent', 'mode: primary')).includes('mode'));
  const idx = text.indexOf('## Contrat de fin');
  const long = text.slice(0, idx) + 'x\n'.repeat(310) + text.slice(idx);
  assert.ok(codes(long).includes('lignes'));
  const last = text.lastIndexOf('noeuds_debloques');
  assert.ok(codes(text.slice(0, last) + 'autre_chose' + text.slice(last + 'noeuds_debloques'.length)).includes('contrat-fin'));
  assert.throws(() => checkAgentForm('vf-coder', text, e), /endContract/);
});

test('buildRoleReferences : 4 fichiers sans frontmatter, notice en tête, R14 appliquée', () => {
  const refs = buildRoleReferences({
    snapshot: SNAP,
    composed: PLAN.composed,
    rewriter,
    noticeTriggers: loaded.noticeTriggers,
    noticeText: templates.notice,
  });
  assert.deepEqual([...refs.keys()].sort(), [
    'references/opencode-roles/design-head.md',
    'references/opencode-roles/design-manager.md',
    'references/opencode-roles/dev-manager.md',
    'references/opencode-roles/head.md',
  ]);
  for (const [path, text] of refs) {
    assert.ok(text.startsWith(`${NOTICE_OPEN}\n`), path);
    assert.ok(!text.startsWith('---'), path);
    const afterNotice = text.slice(text.indexOf(NOTICE_CLOSE) + NOTICE_CLOSE.length);
    assert.ok(!/vf-dev-manager|vibeflow-head|vf-design-manager|vibeflow-design(?![A-Za-z0-9_-])/.test(afterNotice.replace(/vibeflow-design-judge/g, '')), `${path} : rôle non réécrit`);
    assert.ok(text.endsWith('\n') && !text.endsWith('\n\n'), path);
  }
  // dérivé du corps source : un titre de la source se retrouve
  const head = refs.get('references/opencode-roles/head.md');
  assert.match(head, /Iron Law|Iron law|iron law|IRON/i);
});
