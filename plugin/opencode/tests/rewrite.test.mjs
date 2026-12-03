// rewrite.test.mjs — réécrivain ordonné R1-R14, notices, résidus, exceptions (P90-D-06, OCED-05) et
// linéarité (P90-D-15). Chaque garde a son cas rouge et son témoin vert.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  loadRules,
  compileRewriter,
  rewriteText,
  needsNotice,
  assembleDocument,
  findResiduals,
  validateExceptions,
  checkExceptions,
  NOTICE_OPEN,
  NOTICE_CLOSE,
  ENGINE_OPEN,
  ENGINE_CLOSE,
} from '../generator/lib/rewrite.mjs';

const RULES_JSON = JSON.parse(readFileSync(fileURLToPath(new URL('../generator/rules.json', import.meta.url)), 'utf8'));
const loaded = loadRules(RULES_JSON);
const rw = compileRewriter(loaded);
const one = (s) => rw.rewriteLine(s);

test('OC-D-21 : la mémoire d\'agent (donnée) est conservée, les scripts (actifs) passent par la racine du plugin', () => {
  assert.equal(
    one('voir .claude/agent-memory/vf-coder/MEMORY.md et .claude/scripts/x.sh'),
    'voir .claude/agent-memory/vf-coder/MEMORY.md et ${VF_OPENCODE_ROOT}/dist/scripts/x.sh',
  );
});

test('preuve que l\'ordre compte : R4b avant R4a change la sortie (donnée du dossier des scripts)', () => {
  const swapped = loaded.rules.slice();
  const ia = swapped.findIndex((r) => r.id === 'R4a');
  const ib = swapped.findIndex((r) => r.id === 'R4b');
  [swapped[ia], swapped[ib]] = [swapped[ib], swapped[ia]];
  const s = 'liste : .claude/scripts/archive.allowlist';
  assert.equal(one(s), s);
  assert.notEqual(compileRewriter(swapped).rewriteLine(s), one(s));
});

test('R1 : références de module', () => {
  assert.equal(
    one('.claude/agents/conductor-references/team-kernel.md'),
    '${VF_OPENCODE_ROOT}/dist/references/conductor-references/team-kernel.md',
  );
});

test('R3 : dossier de configuration, sans application de R4 à l\'intérieur', () => {
  assert.equal(one('${CLAUDE_CONFIG_DIR:-$HOME/.claude}/gsd-core'), '${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/gsd-core');
  assert.equal(one('~/.claude/x'), '~/.config/opencode/x');
  assert.equal(one('$HOME/.claude/x'), '$HOME/.config/opencode/x');
});

test('R5 : racine du plugin', () => {
  assert.equal(one('${CLAUDE_PLUGIN_ROOT}/conductor/scripts/scaffold-docs.sh'), '${VF_OPENCODE_ROOT}/dist/scripts/scaffold-docs.sh');
  assert.equal(one('${CLAUDE_PLUGIN_ROOT:-}/dev-orchestrator/scripts'), '${VF_OPENCODE_ROOT}/dist/scripts');
  assert.equal(one('${CLAUDE_PLUGIN_ROOT}/conductor/references'), '${VF_OPENCODE_ROOT}/dist/references/conductor-references');
  assert.equal(one('${CLAUDE_PLUGIN_ROOT}'), '${VF_OPENCODE_ROOT}');
  assert.equal(one('${CLAUDE_PLUGIN_ROOT:-x}/y'), '${VF_OPENCODE_ROOT:-x}/y');
  assert.equal(one('$CLAUDE_PLUGIN_ROOT/y'), '$VF_OPENCODE_ROOT/y');
  assert.equal(one('$CLAUDE_PLUGIN_ROOTS'), '$CLAUDE_PLUGIN_ROOTS');
});

test('R6-R13 : chaque jeton de la table est remplacé (R13 = OPENCODE_SESSION_ID, OC-D-19)', () => {
  assert.equal(one('AskUserQuestion'), 'question');
  assert.equal(one('Task(x)'), 'subagent(x)');
  assert.equal(one('outil Task'), 'outil subagent');
  assert.equal(one('via Task'), 'via subagent');
  assert.equal(one('Agent(a, b)'), 'subagent(a, b)');
  assert.equal(one('SendMessage'), 'fin-de-tour');
  assert.equal(one('TaskStop'), 'arrêt-de-tâche (sans objet sous OpenCode)');
  assert.equal(one('PushNotification'), 'notification');
  assert.equal(one('claude -p'), 'opencode run');
  assert.equal(one('$CLAUDE_CODE_SESSION_ID'), '$OPENCODE_SESSION_ID');
  assert.doesNotMatch(one('CLAUDE_CODE_SESSION_ID'), /VF_SESSION_ID/);
});

test('R7a/R8 : borne gauche (subagent( et MyTask( ne sont pas touchés)', () => {
  assert.equal(one('subagent(x) MyTask(y)'), 'subagent(x) MyTask(y)');
});

test('R14 : bornes d\'identifiant', () => {
  assert.equal(one('vf-dev-manager'), 'vibeflow/dev-manager');
  assert.equal(one('vibeflow-head et vf-design-manager'), 'vibeflow/head et vibeflow/design-manager');
  assert.equal(one('vibeflow-design'), 'vibeflow/design-head');
  assert.equal(one('vf-dev-managers'), 'vf-dev-managers');
  assert.equal(one('xvibeflow-head'), 'xvibeflow-head');
  assert.equal(one('vibeflow-design-judge'), 'vibeflow-design-judge');
});

test('fichier d\'instructions racine et prose Claude Code inchangés', () => {
  const s = 'Voir CLAUDE.md et la doc de Claude Code ; CLAUDE.local.md aussi.';
  assert.equal(one(s), s);
});

test('une sortie n\'est pas ré-écrite : balayage unique', () => {
  // .claude/ → .opencode/ ne redonne pas matière à une autre règle ; Task( → subagent( non plus
  assert.equal(one('Task(Agent(x))'), 'subagent(subagent(x))');
});

test('rewriteText : nombre de lignes conservé, ligne protégée identique', () => {
  const text = 'a .claude/scripts/x\nb .claude/scripts/y\n\nc AskUserQuestion\n';
  const out = rewriteText(text, rw, new Set([1]));
  assert.equal(out, 'a ${VF_OPENCODE_ROOT}/dist/scripts/x\nb .claude/scripts/y\n\nc question\n');
  assert.equal(out.split('\n').length, text.split('\n').length);
  assert.equal(rewriteText(text, rw), 'a ${VF_OPENCODE_ROOT}/dist/scripts/x\nb ${VF_OPENCODE_ROOT}/dist/scripts/y\n\nc question\n');
});

test('loadRules : refus nommés', () => {
  const mk = (rules) => ({ rules });
  assert.throws(() => loadRules(mk([{ id: 'X', pattern: '(a)\\1', replace: 'b' }])), /règle X invalide/);
  assert.throws(() => loadRules(mk([{ id: 'X', pattern: '(', replace: 'b' }])), /règle X invalide/);
  assert.throws(
    () => loadRules(mk([{ id: 'X', pattern: 'a', replace: 'b' }, { id: 'X', pattern: 'c', replace: 'd' }])),
    /règle X invalide : id en double/,
  );
  assert.throws(() => loadRules(mk([{ id: 'X', pattern: 'a*', replace: 'b' }])), /chaîne vide/);
  assert.throws(() => loadRules(mk([{ id: 'X', pattern: 'a', replace: 3 }])), /règle X invalide/);
  assert.doesNotThrow(() => loadRules(mk([{ id: 'X', pattern: '\\\\a', replace: 'b' }])));
});

test('needsNotice : déclencheurs littéraux', () => {
  assert.ok(needsNotice('un Task( ici', loaded.noticeTriggers));
  assert.ok(needsNotice('le rôle vf-dev-manager', loaded.noticeTriggers));
  assert.ok(!needsNotice('rien de tel .claude/x', loaded.noticeTriggers));
});

test('assembleDocument : LF, un seul \\n final, blocs suivis d\'une ligne vide', () => {
  const doc = assembleDocument({
    frontmatter: '---\nname: x\n---',
    blocks: [`${NOTICE_OPEN}\nnote\n${NOTICE_CLOSE}`],
    body: '# T\r\ncorps\n\n\n',
  });
  assert.equal(doc, `---\nname: x\n---\n${NOTICE_OPEN}\nnote\n${NOTICE_CLOSE}\n\n# T\ncorps\n`);
  assert.equal(assembleDocument({ body: 'a' }), 'a\n');
});

test('findResiduals : .claude/ hors agent-memory, notices exclues, jetons triés', () => {
  const text = [
    'rien',
    'voir .claude/agent-memory/x/MEMORY.md',
    'et .claude/settings.json avec AskUserQuestion',
    NOTICE_OPEN,
    'Task( .claude/ ici est déclaré par construction',
    NOTICE_CLOSE,
    ENGINE_OPEN,
    '~/.claude CLAUDE_PLUGIN_ROOT',
    ENGINE_CLOSE,
    'mixte .claude/agent-memory/a et .claude/b',
  ].join('\n');
  const res = findResiduals(text, loaded.residualTokens);
  assert.deepEqual(res, [
    { line: 3, tokens: ['.claude/', 'AskUserQuestion'] },
    { line: 10, tokens: ['.claude/'] },
  ]);
});

test('findResiduals avec les données du lab (OC-D-21) : une donnée n\'est pas un résidu, un actif non réécrit en est un', () => {
  assert.ok(loaded.labData.length > 0);
  const text = [
    'donnée .claude/memory/DECISIONS.md et .claude/settings.json',
    'actif oublié .claude/scripts/reindex.sh',
    'actif oublié .claude/agents/conductor-references/x.md',
    'actif oublié .claude/skills/consolidator/SKILL.md',
    'donnée .claude/skills/mon-skill/SKILL.md et .claude/agents/mon-agent.md',
    'dossier nu `.claude/` et candidat ./.claude/scripts/',
    'inconnu .claude/nouveau-dossier/x',
  ].join('\n');
  assert.deepEqual(findResiduals(text, loaded.residualTokens, loaded.labData), [
    { line: 2, tokens: ['.claude/'] },
    { line: 3, tokens: ['.claude/'] },
    { line: 4, tokens: ['.claude/'] },
    { line: 7, tokens: ['.claude/'] },
  ]);
  assert.throws(() => loadRules({ rules: [], labData: ['('] }), /labData/);
});

test('validateExceptions : refus nommés et témoin vert', () => {
  const good = { exceptions: [{ path: 'agents/a.md', line: 3, tokens: ['.claude/'], motif: 'décrit settings.json' }] };
  assert.equal(validateExceptions(good).length, 1);
  const bad = (e) => ({ exceptions: [{ ...good.exceptions[0], ...e }] });
  assert.throws(() => validateExceptions(bad({ motif: '' })), /motif/);
  assert.throws(() => validateExceptions(bad({ motif: '   ' })), /motif/);
  assert.throws(() => validateExceptions(bad({ line: '3' })), /line/);
  assert.throws(() => validateExceptions(bad({ line: 0 })), /line/);
  assert.throws(() => validateExceptions(bad({ path: '../x.md' })), /path/);
  assert.throws(() => validateExceptions(bad({ path: '/x.md' })), /path/);
  assert.throws(() => validateExceptions(bad({ tokens: [] })), /tokens/);
  assert.throws(() => validateExceptions({ exceptions: [good.exceptions[0], good.exceptions[0]] }), /en double/);
});

test('checkExceptions : uncovered pour un résidu sans entrée, stale pour une entrée périmée', () => {
  const outputs = new Map([
    ['agents/a.md', 'l1\nl2 .claude/settings.json\nl3\n'],
    ['agents/b.md', 'x\n'],
  ]);
  const tokens = loaded.residualTokens;
  const exc = [{ path: 'agents/a.md', line: 2, tokens: ['.claude/'], motif: 'm' }];
  assert.deepEqual(checkExceptions(outputs, exc, tokens), { uncovered: [], stale: [] });
  // retirer l'entrée → uncovered
  assert.deepEqual(checkExceptions(outputs, [], tokens).uncovered, [
    { path: 'agents/a.md', line: 2, tokens: ['.claude/'] },
  ]);
  // ligne qui ne contient plus ses jetons → stale
  const moved = new Map(outputs).set('agents/a.md', 'l1\nl2 propre\nl3\n');
  assert.equal(checkExceptions(moved, exc, tokens).stale.length, 1);
  // ligne inexistante / fichier absent → stale
  const far = [{ path: 'agents/a.md', line: 99, tokens: ['.claude/'], motif: 'm' }];
  assert.match(checkExceptions(outputs, far, tokens).stale[0].raison, /ligne absente/);
  const gone = [{ path: 'agents/zz.md', line: 1, tokens: ['.claude/'], motif: 'm' }];
  assert.match(checkExceptions(outputs, gone, tokens).stale[0].raison, /fichier absent/);
  // un jeton non couvert par l'entrée → uncovered
  const two = new Map([['agents/a.md', 'a .claude/x AskUserQuestion\n']]);
  assert.equal(
    checkExceptions(two, [{ path: 'agents/a.md', line: 1, tokens: ['.claude/'], motif: 'm' }], tokens).uncovered.length,
    1,
  );
});

// --- linéarité : rapports de temps seulement, jamais de plafond absolu (P90-D-15) ---

const DENSE_LINE =
  'voir .claude/scripts/x.sh ${CLAUDE_PLUGIN_ROOT}/conductor/scripts AskUserQuestion Task( vf-dev-manager SendMessage TaskStop ~/.claude/y';
const SPARSE_LINE = 'texte courant sans aucun jeton à réécrire, simplement de la prose ordinaire sur une ligne de taille moyenne.';

function fixture(line, bytes) {
  const n = Math.ceil(bytes / (line.length + 1));
  return new Array(n).fill(line).join('\n');
}
function minTime(text, runs = 5) {
  let best = Infinity;
  for (let i = 0; i < runs; i += 1) {
    const t0 = process.hrtime.bigint();
    rewriteText(text, rw);
    const dt = Number(process.hrtime.bigint() - t0) / 1e6;
    if (dt < best) best = dt;
  }
  return best;
}

test('linéarité : croissance 8x et densité dense/creux, par rapports (tolérance 50 ms)', (t) => {
  const N = 256 * 1024;
  const denseN = fixture(DENSE_LINE, N);
  const dense8 = fixture(DENSE_LINE, 8 * N);
  const sparse8 = fixture(SPARSE_LINE, 8 * N);
  rewriteText(denseN, rw); // échauffement
  const tN = minTime(denseN);
  const t8 = minTime(dense8);
  const tS = minTime(sparse8);
  t.diagnostic(`dense N=256Kio: ${tN.toFixed(1)} ms ; dense 8N=2Mio: ${t8.toFixed(1)} ms ; creux 8N=2Mio: ${tS.toFixed(1)} ms`);
  t.diagnostic(`rapport croissance t(8N)/t(N) = ${(t8 / tN).toFixed(2)} (borne 24) ; rapport densité dense/creux = ${(t8 / tS).toFixed(2)} (borne 30)`);
  assert.ok(t8 <= 24 * tN + 50, `croissance non linéaire : ${t8} > 24 x ${tN} + 50`);
  assert.ok(t8 <= 30 * tS + 50, `dépendance à la densité : ${t8} > 30 x ${tS} + 50`);
});
