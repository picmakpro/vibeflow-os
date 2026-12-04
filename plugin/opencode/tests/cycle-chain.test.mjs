// cycle-chain.test.mjs — F1 (OC-D-25 a) : vf-coder peut dispatcher tout agent gsd-* que lancent les skills de la
// chaîne de cycle, à profondeur ≤ 2. Hors ligne : le relevé de gsd-core 1.24.0 est figé dans fixtures/cycle-chain-agents.json ;
// si gsd-core est installé sur le poste, le relevé est refait en direct et doit rester inclus dans (chaîne ∪ exclus).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { buildDispatchGraph, checkDispatchDepth } from '../generator/lib/dispatch-graph.mjs';
import { parsePermissionsYaml, evaluate } from '../generator/lib/permissions.mjs';
import { splitFrontmatter } from '../generator/lib/frontmatter.mjs';
import { topology, perimeter, buildAllAgentTexts } from './agents-fixture.mjs';

const HERE = path.dirname(new URL(import.meta.url).pathname);
const RELEVE = JSON.parse(fs.readFileSync(path.join(HERE, 'fixtures/cycle-chain-agents.json'), 'utf8'));
const DIST = fs.readFileSync(path.join(HERE, '../dist/agents/vf-coder.md'), 'utf8');
const chain = topology.cycleChain || { agents: [], excluded: {}, skills: [] };
const rulesOf = (text) => parsePermissionsYaml(splitFrontmatter(text).fmLines);

test('F1 : tout agent gsd-* lancé par les skills de la chaîne est autorisé à vf-coder (dist)', () => {
  const rules = rulesOf(DIST);
  for (const a of RELEVE.agents) {
    const want = Object.prototype.hasOwnProperty.call(chain.excluded, a) ? 'deny' : 'allow';
    assert.equal(evaluate(rules, 'subagent', a), want, `dist : ${a} doit être ${want}`);
  }
});

test('F1 : le relevé fixé = la chaîne déclarée ∪ les exclus (aucun agent lancé ne manque à la déclaration)', () => {
  const declared = new Set([...chain.agents, ...Object.keys(chain.excluded)]);
  const missing = RELEVE.agents.filter((a) => !declared.has(a));
  assert.deepEqual(missing, [], `agents lancés par les skills mais absents de topology.cycleChain : ${missing.join(', ')}`);
  for (const a of ['gsd-planner', 'gsd-executor', 'gsd-verifier', 'gsd-plan-checker', 'gsd-phase-researcher', 'gsd-pattern-mapper', 'gsd-code-reviewer', 'gsd-code-fixer', 'gsd-debugger']) {
    assert.ok(chain.agents.includes(a), `${a} requis`);
  }
});

test('F1 : profondeur ≤ 2 tenue avec la chaîne (les agents ajoutés sont des feuilles)', () => {
  const texts = buildAllAgentTexts();
  const g = buildDispatchGraph(new Map(texts), topology.externals);
  const out = checkDispatchDepth(g, { primary: 'vibeflow', externals: topology.externals, composedIds: Object.keys(perimeter.composed), maxDepth: 2 });
  assert.deepEqual(out, []);
  for (const a of chain.agents) assert.ok(!g.has(a), `${a} ne doit pas être un agent généré qui dispatche`);
  assert.ok(chain.agents.every((a) => evaluate(rulesOf(texts.get('vf-coder')), 'subagent', a) === 'allow'));
});

test('F1 : relevé en direct de gsd-core (si installé) inclus dans chaîne ∪ exclus', (t) => {
  const core = path.join(os.homedir(), '.claude/gsd-core');
  if (!fs.existsSync(path.join(core, 'agents')) || !fs.existsSync(path.join(core, 'workflows'))) return t.skip('gsd-core absent');
  const agentFiles = new Set(fs.readdirSync(path.join(core, 'agents')).filter((f) => f.endsWith('.md') && !f.endsWith('.compact.md')).map((f) => f.slice(0, -3)));
  const found = new Set();
  const scan = (p) => {
    for (const m of fs.readFileSync(p, 'utf8').matchAll(/gsd-[a-z0-9-]*[a-z0-9]/g)) if (agentFiles.has(m[0])) found.add(m[0]);
  };
  for (const s of chain.skills) {
    const name = s.replace(/^gsd-/, '');
    const f = path.join(core, 'workflows', `${name}.md`);
    if (fs.existsSync(f)) scan(f);
    const dir = path.join(core, 'workflows', name);
    if (fs.existsSync(dir)) for (const x of fs.readdirSync(dir)) if (x.endsWith('.md')) scan(path.join(dir, x));
  }
  const declared = new Set([...chain.agents, ...Object.keys(chain.excluded)]);
  const missing = [...found].filter((a) => !declared.has(a)).sort();
  assert.deepEqual(missing, [], `agents gsd-* lancés par les skills de la chaîne mais non déclarés : ${missing.join(', ')}`);
});
