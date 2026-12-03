// permissions.test.mjs — dérivation tools → permissions V2 et évaluation « dernière règle gagnante »
// (P90-D-04, OC-D-17, OCED-04), tranche tracée sur un agent source réel : vf-reviewer.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { splitFrontmatter, fieldValue } from '../generator/lib/frontmatter.mjs';
import {
  TOOL_TO_ACTION,
  parseToolsList,
  derivePermissions,
  formatPermissionsYaml,
  parsePermissionsYaml,
  evaluate,
  wildcardMatch,
} from '../generator/lib/permissions.mjs';

const PLUGIN = fileURLToPath(new URL('../../', import.meta.url));

function reviewer() {
  const p = splitFrontmatter(readFileSync(`${PLUGIN}dev-orchestrator/agents/vf-reviewer.md`, 'utf8'));
  const tools = fieldValue(p, 'tools');
  const { agents } = parseToolsList(tools);
  return derivePermissions({
    id: 'vf-reviewer',
    tools,
    disallowedTools: fieldValue(p, 'disallowedTools'),
    allow: agents,
    isSubagent: true,
  });
}

const line = (r) => `${r.action} ${r.resource} ${r.effect}`;

// Univers d'actions évalué pour comparer l'effet final.
const UNIVERSE = [
  ['read', 'src/x.js'],
  ['glob', 'src/x.js'],
  ['grep', 'src/x.js'],
  ['shell', 'ls'],
  ['edit', 'src/x.js'],
  ['edit', '.claude/agent-memory/vf-reviewer/MEMORY.md'],
  ['skill', 'x'],
  ['question', 'x'],
  ['websearch', 'x'],
  ['webfetch', 'x'],
  ['subagent', 'gsd-code-reviewer'],
  ['subagent', 'vf-coder'],
];
const effects = (rules) => UNIVERSE.map(([a, r]) => `${a}:${r}=${evaluate(rules, a, r)}`).join('|');

test('parseToolsList : virgules internes de Agent(...) respectées', () => {
  const r = parseToolsList('Read, Bash, TaskStop, Agent(a, b), Glob');
  assert.deepEqual(r.tools, ['Read', 'Bash', 'TaskStop', 'Glob']);
  assert.deepEqual(r.agents, ['a', 'b']);
});

test('parseToolsList : parenthèse non fermée → erreur', () => {
  assert.throws(() => parseToolsList('Read, Agent(a, b'), /parenthèse/);
});

test('tranche tracée : séquence exacte de permissions de vf-reviewer', () => {
  const { rules, losses } = reviewer();
  assert.deepEqual(rules.map(line), [
    '* * deny',
    'external_directory * allow',
    'read * allow',
    'glob * allow',
    'grep * allow',
    'shell * allow',
    'subagent * deny',
    'subagent gsd-code-reviewer allow',
    'question * deny',
    'edit * deny',
    'edit .claude/agent-memory/vf-reviewer/** allow',
  ]);
  assert.ok(losses.includes('TaskStop'));
});

test('tranche tracée : effet final de vf-reviewer', () => {
  const { rules } = reviewer();
  const ev = (a, r) => evaluate(rules, a, r);
  for (const a of ['read', 'glob', 'grep', 'shell']) assert.equal(ev(a, 'src/x.js'), 'allow', a);
  assert.equal(ev('edit', 'src/x.js'), 'deny');
  assert.equal(ev('edit', '.claude/agent-memory/vf-reviewer/MEMORY.md'), 'allow');
  for (const a of ['skill', 'question', 'websearch', 'webfetch']) assert.equal(ev(a, 'x'), 'deny', a);
  assert.equal(ev('subagent', 'gsd-code-reviewer'), 'allow');
  assert.equal(ev('subagent', 'vf-coder'), 'deny');
});

test('mutations : retrait, inversion, ajout changent l\'effet final', () => {
  const { rules } = reviewer();
  const base = effects(rules);
  assert.notEqual(effects(rules.slice(0, -1)), base, 'retrait de la dernière règle');
  const inv = rules.slice();
  [inv[9], inv[10]] = [inv[10], inv[9]];
  assert.notEqual(effects(inv), base, 'inversion des deux dernières règles');
  const plus = rules.concat([{ action: 'edit', resource: '*', effect: 'allow' }]);
  assert.notEqual(effects(plus), base, 'ajout de edit * allow');
  const sub = rules.filter((r) => !(r.action === 'subagent' && r.resource === 'gsd-code-reviewer'));
  assert.notEqual(effects(sub), base, 'retrait de l\'arête subagent');
});

test('outil inconnu : erreur nommée, aucun repli silencieux', () => {
  assert.throws(
    () => derivePermissions({ id: 'x', tools: 'Read, Frobnicate', allow: [], isSubagent: true }),
    /TOOL_TO_ACTION.*aucun repli silencieux/,
  );
  assert.throws(
    () => derivePermissions({ id: 'x', tools: 'Read', disallowedTools: 'Frobnicate', allow: [] }),
    /TOOL_TO_ACTION/,
  );
});

test('l\'action task n\'est jamais émise', () => {
  const cases = [
    { id: 'a', tools: 'Read, Write, Edit, Bash, Skill, Agent(x, y)', allow: ['x', 'y'], isSubagent: true },
    { id: 'b', tools: null, allow: ['z'], isSubagent: false },
    { id: 'c', tools: 'Read, mcp__ctx__*', disallowedTools: 'Write, Edit', allow: [], isSubagent: true },
  ];
  for (const c of cases) {
    for (const r of derivePermissions(c).rules) assert.notEqual(r.action, 'task');
  }
});

test('sans tools : pas de base deny, subagent deny puis allow ciblés triés ; MCP → action <serveur>_*', () => {
  const { rules } = derivePermissions({ id: 'h', tools: null, allow: ['zz', 'aa'], isSubagent: false });
  assert.deepEqual(rules.map(line), ['subagent * deny', 'subagent aa allow', 'subagent zz allow']);
  const m = derivePermissions({ id: 'm', tools: 'Read, mcp__xpoz-mcp__*, mcp__context7__*', allow: [], isSubagent: true });
  assert.deepEqual(
    m.rules.filter((r) => r.effect === 'allow').map((r) => r.action),
    ['external_directory', 'read', 'context7_*', 'xpoz-mcp_*'],
  );
});

test('table figée', () => {
  assert.throws(() => {
    'use strict';
    TOOL_TO_ACTION.Bash = 'x';
  }, TypeError);
});

test('aller-retour YAML ; aucune ligne `- action: *` nue', () => {
  const { rules } = reviewer();
  const lines = formatPermissionsYaml(rules);
  assert.equal(lines[0], 'permissions:');
  assert.deepEqual(parsePermissionsYaml(lines), rules);
  assert.deepEqual(parsePermissionsYaml(lines.join('\n')), rules);
  for (const l of lines) assert.doesNotMatch(l, /^\s*- action: \*\s*$/);
  assert.ok(lines.includes('  - action: "*"'));
});

test('wildcardMatch : * traverse /, ? = un caractère, sans retour arrière exponentiel', () => {
  assert.ok(wildcardMatch('.claude/agent-memory/x/**', '.claude/agent-memory/x/a/b.md'));
  assert.ok(wildcardMatch('a?c', 'abc'));
  assert.ok(!wildcardMatch('a?c', 'ac'));
  assert.ok(!wildcardMatch('*', '') === false);
  const hostile = `${'a'.repeat(5000)}b`;
  assert.ok(!wildcardMatch(`${'a*'.repeat(30)}c`, hostile));
});
