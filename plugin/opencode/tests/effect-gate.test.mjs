// effect-gate.test.mjs — S3 de la revue 90 : le gate de forme évalue l'EFFET FINAL des permissions écrites dans
// dist/ (dernière règle gagnante) contre l'effet attendu depuis la source, au lieu de chercher des lignes.
// Chaque mutant est confiné à un agent et doit produire un refus `permission-effet` nommant cet agent ; deux
// réécritures licites (même effet, texte différent) doivent rester vertes.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readTree, loadSnapshot } from '../generator/lib/fsutil.mjs';
import { loadConfig } from '../generator/build.mjs';
import { verifyDist } from '../generator/lib/verify.mjs';
import { MODULE, PLUGIN } from './agents-fixture.mjs';

const cfg = loadConfig(MODULE);
const snapshot = loadSnapshot(PLUGIN, cfg.perimeter);
const JUDGES = ['vf-reviewer', 'vf-auditer', 'vf-design-judge'];

function run(files) {
  return verifyDist({
    distFiles: files,
    manifest: JSON.parse(files.get('manifest.json').bytes.toString('utf8')),
    topology: cfg.topology,
    perimeter: cfg.perimeter,
    rules: cfg.rules,
    exceptions: cfg.exceptions,
    snapshot,
    endContract: cfg.templates.endContract,
    endContractBase: cfg.templates.endContractBase,
  });
}
const effets = (files) => run(files).filter((r) => r.code === 'permission-effet');

// copie profonde de l'arbre ; remplace `from` par `to` (une occurrence exigée) dans agents/<id>.md
function mutate(id, from, to) {
  const files = new Map(readTree(`${MODULE}dist`));
  const p = `agents/${id}.md`;
  const t = files.get(p).bytes.toString('utf8');
  assert.equal(t.split(from).length - 1, 1, `${id} : le motif à muter doit exister une seule fois`);
  files.set(p, { bytes: Buffer.from(t.replace(from, to), 'utf8'), executable: false });
  return files;
}
const EDIT_DENY = '  - action: edit\n    resource: "*"\n    effect: deny\n';
const memGlob = (id) => `.claude/agent-memory/${id}/**`;

test('témoin : l\'arbre committé ne produit aucun refus permission-effet', () => {
  assert.deepEqual(effets(readTree(`${MODULE}dist`)), []);
});

for (const id of JUDGES) {
  test(`${id} : edit * deny devenu allow est refusé`, () => {
    const out = effets(mutate(id, EDIT_DENY, EDIT_DENY.replace('deny', 'allow')));
    assert.ok(out.some((r) => r.path === `agents/${id}.md`), JSON.stringify(out));
  });
  test(`${id} : glob mémoire élargi à ** est refusé`, () => {
    const out = effets(mutate(id, `resource: "${memGlob(id)}"`, 'resource: "**"'));
    assert.ok(out.some((r) => r.path === `agents/${id}.md`), JSON.stringify(out));
  });
  test(`${id} : glob mémoire élargi à tous les agents est refusé`, () => {
    const out = effets(mutate(id, `resource: "${memGlob(id)}"`, 'resource: ".claude/agent-memory/*/**"'));
    assert.ok(out.some((r) => r.path === `agents/${id}.md`), JSON.stringify(out));
  });
  test(`${id} : glob mémoire pointé sur le dossier d'un autre agent est refusé (propre mémoire fermée, autre ouverte)`, () => {
    const out = effets(mutate(id, `resource: "${memGlob(id)}"`, `resource: "${memGlob('vf-coder')}"`));
    assert.ok(out.some((r) => r.path === `agents/${id}.md`), JSON.stringify(out));
  });
  test(`${id} : règle mémoire retirée (le juge ne peut plus écrire sa mémoire) est refusée`, () => {
    const rule = `  - action: edit\n    resource: "${memGlob(id)}"\n    effect: allow\n`;
    const out = effets(mutate(id, rule, ''));
    assert.ok(out.some((r) => r.path === `agents/${id}.md`), JSON.stringify(out));
  });
}

test('agent non juge : suppression du refus par défaut, action permise refusée, question rouverte : refusés', () => {
  const base = '  - action: "*"\n    resource: "*"\n    effect: deny\n';
  assert.ok(effets(mutate('vf-coder', base, '')).some((r) => r.path === 'agents/vf-coder.md'));
  const shell = '  - action: shell\n    resource: "*"\n    effect: allow\n';
  assert.ok(effets(mutate('vf-coder', shell, shell.replace('allow', 'deny'))).some((r) => r.path === 'agents/vf-coder.md'));
  const q = '  - action: question\n    resource: "*"\n    effect: deny\n';
  assert.ok(effets(mutate('vf-coder', q, q.replace('deny', 'allow'))).some((r) => r.path === 'agents/vf-coder.md'));
});

test('cible subagent : une cible ajoutée ou retirée est refusée', () => {
  const closed = '  - action: subagent\n    resource: "*"\n    effect: deny\n';
  const extra = closed + '  - action: subagent\n    resource: "vf-coder"\n    effect: allow\n';
  assert.ok(effets(mutate('vf-reviewer', closed, extra)).some((r) => r.path === 'agents/vf-reviewer.md'));
  const own = '  - action: subagent\n    resource: "gsd-code-reviewer"\n    effect: allow\n';
  assert.ok(effets(mutate('vf-reviewer', own, '')).some((r) => r.path === 'agents/vf-reviewer.md'));
});

test('réécritures licites (même effet) : ordre de deux actions permises, règle redondante en tête', () => {
  const glob = '  - action: glob\n    resource: "*"\n    effect: allow\n';
  const grep = '  - action: grep\n    resource: "*"\n    effect: allow\n';
  assert.deepEqual(effets(mutate('vf-reviewer', glob + grep, grep + glob)), []);
  // règles redondantes retirées (le refus par défaut `* deny` couvre déjà question et subagent *) : même effet
  const q = '  - action: question\n    resource: "*"\n    effect: deny\n';
  assert.deepEqual(effets(mutate('vf-coder', q, '')), []);
  const closedRule = '  - action: subagent\n    resource: "*"\n    effect: deny\n';
  assert.deepEqual(effets(mutate('vf-reviewer', closedRule, '')), []);
  const files = mutate('vf-reviewer', '  - action: external_directory\n', '  - action: read\n    resource: "*"\n    effect: allow\n  - action: external_directory\n');
  assert.deepEqual(effets(files), []);
});

test('mutation de l\'oracle lui-même : un juge sans disallowedTools source ne passerait pas pour un juge', () => {
  // l'attendu vient de la SOURCE (snapshot) : si la source d'un juge perdait son refus d'édition, le dist refusé deviendrait fautif
  const snap = new Map(snapshot);
  const rel = 'dev-orchestrator/agents/vf-reviewer.md';
  const f = snap.get(rel);
  const txt = f.bytes.toString('utf8').replace(/^disallowedTools: Write, Edit\n/m, '');
  snap.set(rel, { ...f, bytes: Buffer.from(txt, 'utf8') });
  const files = readTree(`${MODULE}dist`);
  const out = verifyDist({
    distFiles: files,
    manifest: JSON.parse(files.get('manifest.json').bytes.toString('utf8')),
    topology: cfg.topology,
    perimeter: cfg.perimeter,
    rules: cfg.rules,
    exceptions: cfg.exceptions,
    snapshot: snap,
    endContract: cfg.templates.endContract,
    endContractBase: cfg.templates.endContractBase,
  }).filter((r) => r.code === 'permission-effet');
  assert.ok(out.some((r) => r.path === 'agents/vf-reviewer.md'), JSON.stringify(out));
});
