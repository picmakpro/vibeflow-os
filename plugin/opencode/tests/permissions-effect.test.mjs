// permissions-effect.test.mjs — OCED-04 : l'effet final des permissions GÉNÉRÉES égale l'ensemble recalculé
// par un ORACLE indépendant (table, évaluateur et lecture du frontmatter source propres à ce fichier).
// Seules importations des bibliothèques : la conversion qui produit le texte, et la relecture du texte généré.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { convertSubagent, composePrimary } from '../generator/lib/agents.mjs';
import { loadRules, compileRewriter } from '../generator/lib/rewrite.mjs';
import { splitFrontmatter } from '../generator/lib/frontmatter.mjs';
import { parsePermissionsYaml } from '../generator/lib/permissions.mjs';

const MODULE = fileURLToPath(new URL('../', import.meta.url));
const PLUGIN = fileURLToPath(new URL('../../', import.meta.url));
const read = (p) => readFileSync(p, 'utf8');
const topology = JSON.parse(read(`${MODULE}generator/topology.json`));
const perimeter = JSON.parse(read(`${MODULE}generator/perimeter.json`));
const loaded = loadRules(JSON.parse(read(`${MODULE}generator/rules.json`)));
const rewriter = compileRewriter(loaded);
const templates = {
  notice: read(`${MODULE}generator/templates/notice.md`),
  endContract: read(`${MODULE}generator/templates/end-contract.md`),
  endContractBase: read(`${MODULE}generator/templates/end-contract-base.md`),
};

// --- ORACLE : table et évaluateur propres au test -------------------------------------------------
const ORACLE = {
  Read: 'read',
  Glob: 'glob',
  Grep: 'grep',
  Bash: 'shell',
  Write: 'edit',
  Edit: 'edit',
  Skill: 'skill',
  AskUserQuestion: 'question',
  WebSearch: 'websearch',
  WebFetch: 'webfetch',
};
const BASE_ACTIONS = ['read', 'edit', 'glob', 'grep', 'shell', 'skill', 'question', 'websearch', 'webfetch', 'external_directory'];

function wildcardToRegExp(pat) {
  const esc = pat.replace(/[.+^${}()|[\]\\]/g, '\\$&').replace(/\*/g, '.*').replace(/\?/g, '.');
  return new RegExp(`^${esc}$`);
}
// dernière règle qui correspond ; défaut = permis (base `*:* allow` d'OpenCode)
function oracleEvaluate(rules, action, resource) {
  let effect = 'allow';
  for (const r of rules) {
    if (wildcardToRegExp(r.action).test(action) && wildcardToRegExp(r.resource).test(resource)) effect = r.effect;
  }
  return effect;
}

// lecture du frontmatter SOURCE ligne à ligne (aucun parseur de bibliothèque)
function sourceKey(text, key) {
  const lines = text.split('\n');
  if (lines[0] !== '---') return null;
  for (let i = 1; i < lines.length && lines[i] !== '---'; i += 1) {
    const m = new RegExp(`^${key}:\\s*(.*)$`).exec(lines[i]);
    if (m) return m[1];
  }
  return null;
}
function splitTop(str) {
  const parts = [];
  let d = 0;
  let cur = '';
  for (const ch of str) {
    if (ch === '(') d += 1;
    if (ch === ')') d -= 1;
    if (ch === ',' && d === 0) {
      parts.push(cur.trim());
      cur = '';
    } else cur += ch;
  }
  if (cur.trim()) parts.push(cur.trim());
  return parts;
}
const toolActions = (str) =>
  splitTop(str || '')
    .filter((t) => !t.startsWith('Agent(') && t !== 'TaskStop' && t !== 'SendMessage')
    .map((t) => {
      if (ORACLE[t]) return ORACLE[t];
      const m = /^mcp__(.+?)__(.+)$/.exec(t);
      if (m) return `${m[1]}_${m[2]}`;
      throw new Error(`oracle: outil inconnu ${t}`);
    });

const IDS = Object.keys(topology.agents).filter((id) => id !== 'vibeflow');
const SOURCES = {
  'vibeflow-conductor': 'conductor/AGENT.md',
  'vibeflow-validator': 'validator/AGENT.md',
  'skill-creator': 'skill-creator/AGENT.md',
  'vf-coder': 'dev-orchestrator/agents/vf-coder.md',
  'vf-reviewer': 'dev-orchestrator/agents/vf-reviewer.md',
  'vf-auditer': 'dev-orchestrator/agents/vf-auditer.md',
  'vf-crafter': 'design-orchestrator/agents/vf-crafter.md',
  'vf-design-judge': 'design-orchestrator/agents/vf-design-judge.md',
};

function universeFor(id, extraActions) {
  const actions = [...new Set([...BASE_ACTIONS, ...extraActions])];
  const resources = ['src/x.js', `.claude/agent-memory/${id}/MEMORY.md`];
  const subs = [...new Set([...Object.keys(topology.agents), ...topology.externals, 'sonde-inconnue'])];
  return { actions, resources, subs };
}

// Ensemble effectif ATTENDU, calculé depuis la source (jamais depuis les règles générées).
function expectedSet(id, sourceText, isSubagent, allowTargets) {
  const toolsStr = sourceKey(sourceText, 'tools');
  const dis = sourceKey(sourceText, 'disallowedTools');
  const mapped = toolActions(toolsStr);
  const denied = toolActions(dis);
  const { actions, resources, subs } = universeFor(id, mapped);
  const out = {};
  for (const a of actions) {
    for (const r of resources) {
      let permitted;
      if (a === 'question') permitted = !isSubagent;
      else if (toolsStr === null) permitted = true;
      else permitted = a === 'external_directory' || mapped.includes(a);
      if (denied.includes(a)) {
        permitted = a === 'edit' && r === `.claude/agent-memory/${id}/MEMORY.md`;
      }
      out[`${a}|${r}`] = permitted ? 'allow' : 'deny';
    }
  }
  for (const t of subs) out[`subagent|${t}`] = allowTargets.includes(t) ? 'allow' : 'deny';
  return out;
}
function effectiveSet(id, rules, sourceText) {
  const toolsStr = sourceKey(sourceText, 'tools');
  const { actions, resources, subs } = universeFor(id, toolActions(toolsStr));
  const out = {};
  for (const a of actions) for (const r of resources) out[`${a}|${r}`] = oracleEvaluate(rules, a, r);
  for (const t of subs) out[`subagent|${t}`] = oracleEvaluate(rules, 'subagent', t);
  return out;
}

function generated(id) {
  const rel = SOURCES[id];
  return convertSubagent({
    id,
    sourceRel: rel,
    sourceText: read(PLUGIN + rel),
    topology,
    perimeter,
    rewriter,
    noticeTriggers: loaded.noticeTriggers,
    templates,
  }).text;
}
const relire = (text) => parsePermissionsYaml(splitFrontmatter(text).fmLines);

for (const id of IDS) {
  test(`oracle : effet final de ${id} = ensemble attendu depuis la source`, () => {
    const src = read(PLUGIN + SOURCES[id]);
    const rules = relire(generated(id));
    assert.deepEqual(effectiveSet(id, rules, src), expectedSet(id, src, true, topology.agents[id].allow));
  });
}

// --- trois mutants : au moins un agent doit rougir à chaque fois ----------------------------------
const MUTANTS = {
  'retrait de la dernière règle': (rules) => rules.slice(0, -1),
  'ajout de read * deny en fin': (rules) => rules.concat([{ action: 'read', resource: '*', effect: 'deny' }]),
  'ordre inversé': (rules) => rules.slice().reverse(),
};
for (const [name, mutate] of Object.entries(MUTANTS)) {
  test(`oracle : mutant « ${name} » tué`, () => {
    let killed = 0;
    for (const id of IDS) {
      const src = read(PLUGIN + SOURCES[id]);
      const mutated = mutate(relire(generated(id)));
      const same = JSON.stringify(effectiveSet(id, mutated, src)) === JSON.stringify(expectedSet(id, src, true, topology.agents[id].allow));
      if (!same) killed += 1;
    }
    assert.ok(killed >= 1, `mutant « ${name} » non tué`);
  });
}

test('oracle : jamais d\'action task dans les permissions générées', () => {
  for (const id of IDS) {
    for (const r of relire(generated(id))) assert.notEqual(r.action, 'task', id);
  }
});

// --- primaire `vibeflow` : attendu = union des quatre sources composées (truth 3, 9 agents) --------
const COMPOSED_SOURCES = [
  'dev-orchestrator/AGENT.md',
  'dev-orchestrator/agents/vf-dev-manager.md',
  'design-orchestrator/AGENT.md',
  'design-orchestrator/agents/vf-design-manager.md',
];
const PRIMARY = 'vibeflow';

function primaryExpected() {
  // les quatre sources nommées par ce test sont celles de perimeter.composed
  const names = COMPOSED_SOURCES.map((rel) => sourceKey(read(PLUGIN + rel), 'name')).sort();
  assert.deepEqual(names, Object.keys(perimeter.composed).sort());
  const union = new Set();
  for (const rel of COMPOSED_SOURCES) {
    const src = read(PLUGIN + rel);
    const toolsStr = sourceKey(src, 'tools');
    const denied = toolActions(sourceKey(src, 'disallowedTools'));
    const acts = toolsStr === null ? BASE_ACTIONS : [...toolActions(toolsStr), 'external_directory'];
    for (const a of acts) if (!denied.includes(a)) union.add(a);
  }
  const { actions, resources, subs } = universeFor(PRIMARY, [...union]);
  const out = {};
  for (const a of actions) {
    for (const r of resources) out[`${a}|${r}`] = union.has(a) ? 'allow' : 'deny'; // question permise : le primaire n'est pas un sous-agent
  }
  for (const t of subs) out[`subagent|${t}`] = topology.agents[PRIMARY].allow.includes(t) ? 'allow' : 'deny';
  return out;
}
function primaryEffective(rules) {
  const { actions, resources, subs } = universeFor(PRIMARY, []);
  const out = {};
  for (const a of actions) for (const r of resources) out[`${a}|${r}`] = oracleEvaluate(rules, a, r);
  for (const t of subs) out[`subagent|${t}`] = oracleEvaluate(rules, 'subagent', t);
  return out;
}
const primaryRules = () => relire(composePrimary({ topology, template: 'corps\n', perimeter }).text);

test('oracle : effet final de vibeflow = union des quatre sources composées', () => {
  assert.deepEqual(primaryEffective(primaryRules()), primaryExpected());
});

const PRIMARY_MUTANTS = {
  'retrait d\'une règle subagent <t> allow': (r) => {
    const i = r.findIndex((x) => x.action === 'subagent' && x.effect === 'allow');
    return r.filter((_, k) => k !== i);
  },
  'ajout de read * deny en fin': (r) => r.concat([{ action: 'read', resource: '*', effect: 'deny' }]),
  'ordre inversé (subagent * deny en dernier)': (r) => r.slice().reverse(),
};
for (const [name, mutate] of Object.entries(PRIMARY_MUTANTS)) {
  test(`oracle : mutant du primaire « ${name} » tué`, () => {
    assert.notDeepEqual(primaryEffective(mutate(primaryRules())), primaryExpected());
  });
}
