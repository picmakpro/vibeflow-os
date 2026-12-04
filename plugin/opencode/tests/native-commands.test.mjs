// native-commands.test.mjs — les trois commandes natives /vf-init, /vf-models, /vf-model-probe (92-07, OCED-22/24/26,
// P92-D-07, OC-D-20/21/22/23/24). Texte lu dans native/ (la source) ; dist/ est comparé par generator-native.test.mjs.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { join } from 'node:path';

const MODULE = fileURLToPath(new URL('../', import.meta.url));
const NAMES = ['vf-init', 'vf-models', 'vf-model-probe'];
const read = (n) => readFileSync(join(MODULE, `native/commands/${n}.md`), 'utf8');
const TEXT = Object.fromEntries(NAMES.map((n) => [n, read(n)]));
const split = (t) => {
  const m = /^---\n([\s\S]*?)\n---\n([\s\S]*)$/.exec(t);
  assert.ok(m, 'frontmatter attendu');
  return { fm: m[1], body: m[2] };
};
const RESIDUALS = ['.claude/', '~/.claude', '$HOME/.claude', 'CLAUDE_PLUGIN_ROOT', 'CLAUDE_CONFIG_DIR', 'CLAUDE_PROJECT_DIR', 'CLAUDE_CODE_SESSION_ID', 'AskUserQuestion', 'Task(', 'Agent(', 'SendMessage', 'TaskStop', 'PushNotification', 'claude -p'];

// Contrôle d'ordre de /vf-init : simulation, puis confirmation par `question`, puis application, puis profondeur.
// Rend la liste des violations (vide = ordre correct).
export function initOrderViolations(text) {
  const { body } = split(text);
  const out = [];
  const dry = body.indexOf('VF_ENSURE_DRY_RUN=1');
  const q = body.search(/`question`/);
  const apply = body.search(/VF_RUNTIME=opencode VF_SCOPE=/);
  const depth = body.indexOf('vf-config.mjs" depth');
  if (dry < 0) out.push('simulation absente');
  if (q < 0) out.push('outil question absent');
  if (apply < 0) out.push('application absente');
  if (depth < 0) out.push('profondeur absente');
  if (out.length) return out;
  if (!(dry < q)) out.push('la simulation doit précéder la question');
  if (!(q < apply)) out.push('la question doit précéder l\'application');
  if (!(apply < depth)) out.push('l\'application doit précéder la profondeur');
  const firstApplyLine = body.split('\n').findIndex((l) => /VF_RUNTIME=opencode VF_SCOPE=/.test(l) && !/DRY_RUN/.test(l));
  const dryLine = body.split('\n').findIndex((l) => l.includes('VF_ENSURE_DRY_RUN=1'));
  if (firstApplyLine < dryLine) out.push('une ligne d\'application précède la simulation');
  return out;
}

test('F1 : frontmatter limité à description (une ligne, guillemets doubles) et agent: vibeflow, aucun jeton résiduel Claude', () => {
  for (const n of NAMES) {
    const { fm } = split(TEXT[n]);
    const lines = fm.split('\n');
    assert.equal(lines.length, 2, n);
    assert.match(lines[0], /^description: ".+"$/, n);
    assert.equal(lines[1], 'agent: vibeflow', n);
    for (const tok of RESIDUALS) assert.ok(!TEXT[n].includes(tok), `${n} : ${tok}`);
    assert.ok(!/\.opencode\/(scripts|references|memory)/.test(TEXT[n]), n);
    assert.ok(!TEXT[n].includes('VF_PLUGIN_ROOT'), n);
  }
});

test('O1 : /vf-init — simulation, puis question, puis application, puis profondeur', () => {
  assert.deepEqual(initOrderViolations(TEXT['vf-init']), []);
  assert.match(TEXT['vf-init'], /npx -y @opengsd\/gsd-core@\^1 --opencode --global/);
  assert.match(TEXT['vf-init'], /VF_RUNTIME=opencode VF_ENSURE_DRY_RUN=1 VF_ENSURE_FORCE=1 bash "\$\{VF_OPENCODE_ROOT\}\/dist\/scripts\/ensure-deps\.sh"/);
});

test('O1 : mutants d\'ordre de /vf-init tués (application avant la question ; question retirée ; profondeur avant application)', () => {
  const t = TEXT['vf-init'];
  const applyLine = t.split('\n').find((l) => /VF_RUNTIME=opencode VF_SCOPE=user/.test(l));
  assert.ok(applyLine);
  // 1. une application glissée avant la simulation
  const m1 = t.replace('1. **Version.**', `${applyLine.trim()}\n1. **Version.**`);
  assert.notDeepEqual(initOrderViolations(m1), []);
  // 2. plus aucune mention de l'outil question
  const m2 = t.split('`question`').join('`shell`');
  assert.notDeepEqual(initOrderViolations(m2), []);
  // 3. la mention de question déplacée après l'application
  const m3 = t.replace('Demande avec l\'outil `question` :', 'Demande :') + '\nPuis demande avec l\'outil `question`.\n';
  assert.notDeepEqual(initOrderViolations(m3), []);
  // 4. profondeur avant application
  const m4 = t.replace('1. **Version.**', 'node "${VF_OPENCODE_ROOT}/tools/vf-config.mjs" depth --global\n1. **Version.**');
  assert.notDeepEqual(initOrderViolations(m4), []);
});

test('O2 : gsd-new-project seulement sur confirmation explicite ; aucun index gsd-* (OC-D-20) ; aucun agent ni skill de lab (OC-D-22 c)', () => {
  const t = TEXT['vf-init'];
  const withGnp = t.split('\n').filter((l) => l.includes('gsd-new-project'));
  assert.ok(withGnp.length >= 1);
  for (const l of withGnp) assert.ok(l.includes('confirmation explicite'), l);
  for (const n of NAMES) assert.ok(!TEXT[n].includes('build-gsd-capabilities-index.sh'), n);
  assert.ok(!/\.opencode\/(agents|skills)/.test(t));
});

test('O3 : /vf-models — --dry-run, puis question, puis application ; /vf-model-probe — jamais de vert pour NON MESURÉ', () => {
  const { body } = split(TEXT['vf-models']);
  const dry = body.indexOf('--dry-run');
  const q = body.search(/`question`/);
  const apply = body.indexOf('sans `--dry-run`');
  assert.ok(dry >= 0 && q >= 0 && apply >= 0);
  // la 1re mention de question est la cible (étape 1) : la confirmation d'écriture est celle qui suit le diff
  const confirmQ = body.indexOf('`question`', dry);
  assert.ok(dry < confirmQ && confirmQ < apply);
  const probe = TEXT['vf-model-probe'];
  assert.match(probe, /`NON MESURÉ`[^\n]*jamais présenté comme fonctionnel/);
  assert.match(probe, /`NON CONCLUANT[^\n]*rapporté tel quel/);
  assert.match(probe, /--fallback/);
  assert.ok(q >= 0);
});

test('P1 : chaque chemin ${VF_OPENCODE_ROOT}/<chemin> cité existe sous plugin/opencode/', () => {
  const seen = new Set();
  for (const n of NAMES) {
    for (const m of TEXT[n].matchAll(/"\$\{?VF_OPENCODE_ROOT\}?\/([^"\s]+)"/g)) seen.add(m[1]);
  }
  for (const want of ['dist/scripts/ensure-deps.sh', 'tools/vf-config.mjs', 'tools/vf-model-probe.mjs']) assert.ok(seen.has(want), want);
  for (const p of seen) assert.ok(existsSync(join(MODULE, p)), p);
});

test('P2 : seuls les outils question et shell sont nommés (liste blanche OC-D-24 a), aucun outil MCP ni Code Mode', () => {
  for (const n of NAMES) {
    for (const m of TEXT[n].matchAll(/outil `([^`]+)`/g)) assert.ok(['question', 'shell'].includes(m[1]), `${n} : ${m[1]}`);
    assert.ok(!/\bmcp\b|Code Mode|codemode|\bexecute\b/i.test(TEXT[n]), n);
  }
});

test('V3 : dist/, tools/, profiles/, index.js, lib/ ne sont exclus de la livraison ni par package.json files ni par .npmignore', () => {
  const pkg = JSON.parse(readFileSync(join(MODULE, 'package.json'), 'utf8'));
  const needed = ['dist', 'tools', 'profiles', 'index.js', 'lib'];
  if (pkg.files !== undefined) {
    for (const d of needed) assert.ok(pkg.files.some((f) => f === d || f === `${d}/` || f.startsWith(`${d}/`)), `files ne couvre pas ${d}`);
  }
  const ign = join(MODULE, '.npmignore');
  if (existsSync(ign)) {
    const lines = readFileSync(ign, 'utf8').split('\n').map((l) => l.trim().replace(/^\//, '').replace(/\/$/, '')).filter((l) => l && !l.startsWith('#'));
    for (const d of needed) assert.ok(!lines.includes(d), `.npmignore exclut ${d}`);
  }
  for (const d of needed) assert.ok(existsSync(join(MODULE, d)), d);
});

// F-ARGS (fix-juge 5) : aucune commande native n'injecte `$ARGUMENTS` brut dans une ligne de shell — la consigne dit
// « chaque argument entre guillemets » ; la ligne d'exécution porte un marqueur <arguments>, jamais la substitution nue.
test('F-ARGS : $ARGUMENTS n\'est jamais expansé nu dans une ligne `node …` des commandes natives', () => {
  for (const n of NAMES) {
    const bad = split(TEXT[n]).body.split('\n').filter((l) => /node\s+"[^"]*\.mjs"[^`]*\$ARGUMENTS/.test(l));
    assert.deepEqual(bad, [], `${n} : $ARGUMENTS nu dans une ligne de shell`);
  }
  assert.match(split(TEXT['vf-model-probe']).body, /vf-model-probe\.mjs" <arguments>/);
});
