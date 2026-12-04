// vf-model-probe-cli.test.mjs — CLI de la sonde contre le bouchon fake-opencode (92-06, P92-D-14, P92-D-19).
// Aucune clé : une valeur factice courte de variable est posée par le test.
import { test, after } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, readdirSync, rmSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { loadRecipe, RECIPE_ROLES } from '../tools/lib/probe-lab.mjs';

const ROOT = fileURLToPath(new URL('..', import.meta.url));
const CLI = join(ROOT, 'tools/vf-model-probe.mjs');
const FAKE = join(ROOT, 'tests/fixtures/probe/fake-opencode.mjs');
const KEY_VAR = 'VENICE_API_KEY';
const WORKER_MODEL = 'venice/deepseek-v4-1-flash-1017';
const WITNESS = 'opencode/deepseek-v4.1-flash-free';

// Hygiène (fix-juge 7) : tout dossier `vfv-cli-*` créé ici est supprimé même si probe() lève avant de rendre son handle
// (délai dépassé, journal illisible) et, en dernier recours, à la fin de la suite.
const made = new Set();
after(() => { for (const d of made) rmSync(d, { recursive: true, force: true }); });
// La sonde réduit l'environnement de l'opencode sondé : les variables du bouchon passent par VF_PROBE_ENV_PASS.
const FAKE_VARS = ['FAKE_OC_STATE', 'FAKE_OC_LOG', 'FAKE_OC_MODE', 'FAKE_OC_RECIPE', 'FAKE_OC_AUTH', 'FAKE_OC_MODELS', 'FAKE_OC_ENVLOG'];

function probe(args, extra = {}, { tmp = mkdtempSync(join(tmpdir(), 'vfv-cli-')) } = {}) {
  made.add(tmp);
  try {
    const env = { ...process.env, TMPDIR: tmp, FAKE_OC_STATE: join(tmp, 'state.json'), FAKE_OC_LOG: join(tmp, 'argv.log'), FAKE_OC_ENVLOG: join(tmp, 'env.log'), FAKE_OC_MODE: 'clean', VF_PROBE_ENV_PASS: FAKE_VARS.join(','), ...extra };
    for (const [k, v] of Object.entries(extra)) if (v === undefined) delete env[k];
    const r = spawnSync(process.execPath, [CLI, ...args], { env, cwd: tmp, encoding: 'utf8', timeout: 140000, stdio: ['ignore', 'pipe', 'pipe'] });
    const log = existsSync(env.FAKE_OC_LOG) ? readFileSync(env.FAKE_OC_LOG, 'utf8').trim().split('\n').filter(Boolean).map((l) => JSON.parse(l)) : [];
    return { rc: r.status, out: r.stdout, err: r.stderr, log, tmp, envlog: env.FAKE_OC_ENVLOG, cleanup: () => rmSync(tmp, { recursive: true, force: true }) };
  } catch (e) { rmSync(tmp, { recursive: true, force: true }); throw e; }
}
const worker = (more = [], extra = {}) => probe(['--profile', 'venice', '--role', 'worker', '--opencode', FAKE, ...more], { FAKE_OC_RECIPE: join(ROOT, 'tools/probe/recipes/worker.json'), ...extra });
const keyed = { [KEY_VAR]: 'dummy' };

test('R1 chaque recette : au moins 2 tours, 20 opérations, la bonne composition', () => {
  const kinds = (r) => r.turns.flatMap((t) => t.ops).reduce((a, o) => ({ ...a, [o.op]: (a[o.op] ?? 0) + 1 }), {});
  for (const role of RECIPE_ROLES) {
    const r = loadRecipe(role);
    assert.ok(r.turns.length >= 2, `${role} : 2 tours`);
    assert.ok(r.turns.flatMap((t) => t.ops).length >= 20, `${role} : 20 opérations`);
  }
  assert.ok(kinds(loadRecipe('orchestrator')).subagent >= 4);
  assert.ok(kinds(loadRecipe('orchestrator')).write >= 1);
  const coder = loadRecipe('coder');
  assert.ok(kinds(coder).edit >= 6 && kinds(coder).write && kinds(coder).read && kinds(coder).shell);
  assert.equal(coder.setup.big_file.lines, 300);
  assert.deepEqual(Object.keys(kinds(loadRecipe('judge'))).sort(), ['read', 'shell']);
  assert.ok(loadRecipe('judge').readonly);
  assert.deepEqual(Object.keys(kinds(loadRecipe('worker'))).sort(), ['read', 'shell']);
});

test('L1 agents du bac : probe-main primaire, probe-leaf sous-agent caché, description mono-ligne entre guillemets', () => {
  for (const [f, mode] of [['probe-main.md', 'mode: primary'], ['probe-leaf.md', 'mode: subagent']]) {
    const t = readFileSync(join(ROOT, 'tools/probe/lab', f), 'utf8');
    assert.ok(t.split('\n').includes(mode), f);
    assert.match(t, /^description: ".+"$/m, f);
  }
  assert.match(readFileSync(join(ROOT, 'tools/probe/lab/probe-leaf.md'), 'utf8'), /^hidden: true$/m);
});

test('K-none sans clé : NON MESURÉ, variable nommée, témoin étiqueté, rc 3, aucun garder', () => {
  const r = worker([], { [KEY_VAR]: undefined, FAKE_OC_AUTH: '' });
  try {
    assert.equal(r.rc, 3, r.err);
    assert.match(r.out, /NON MESURÉ — variable VENICE_API_KEY absente/);
    const wl = r.out.split('\n').find((l) => l.includes(`témoin ${WITNESS}`));
    assert.ok(wl?.includes(`ne vaut pas pour ${WORKER_MODEL}`), r.out);
    assert.ok(!/garder/.test(r.out), 'aucune ligne n attribue garder');
    assert.ok(r.log.some((a) => a[0] === 'run' && a.includes(WITNESS)), 'recette jouée sur le témoin');
    assert.ok(!r.log.some((a) => a.includes(WORKER_MODEL)), 'le modèle venice n est jamais lancé');
  } finally { r.cleanup(); }
});

test('K-auth variable absente mais auth list cite le fournisseur : mesuré, garder, rc 0', () => {
  const r = worker([], { [KEY_VAR]: undefined, FAKE_OC_AUTH: 'Venice  api' });
  try {
    assert.equal(r.rc, 0, r.out + r.err);
    assert.match(r.out, /garder \(n = 1\)/);
    assert.ok(!/NON MESURÉ/.test(r.out));
  } finally { r.cleanup(); }
});

test('G-clean clé posée, bouchon propre : rc 0, garder, argv de run et reprise --session', () => {
  const r = worker([], keyed);
  try {
    assert.equal(r.rc, 0, r.out + r.err);
    assert.match(r.out, /venice\/worker .*: garder \(n = 1\)/);
    const runs = r.log.filter((a) => a[0] === 'run');
    assert.equal(runs.length, 2, 'deux tours');
    const a = runs[0];
    for (const t of ['run', '--format', 'json', '--agent', 'probe-main', '--model', WORKER_MODEL]) assert.ok(a.includes(t), t);
    assert.ok(!a.includes('--session'));
    assert.equal(runs[1][runs[1].indexOf('--session') + 1], 'ses_fake');
  } finally { r.cleanup(); }
});

test('G-dirty deux passes sales : rc 1, repli du profil et commande vf-config', () => {
  const r = worker([], { ...keyed, FAKE_OC_MODE: 'dirty' });
  try {
    assert.equal(r.rc, 1, r.out + r.err);
    assert.match(r.out, /basculer sur le repli venice\/z-ai-glm-5-3-flash/);
    assert.ok(r.out.includes('node "$VF_OPENCODE_ROOT/tools/vf-config.mjs" models venice --fallback worker'));
    assert.match(r.out, /passe 2 :/);
    assert.match(r.out, /args_vides=[1-9]/);
  } finally { r.cleanup(); }
});

test('G-unstable sale puis propre : rc 1, instable (non reproductible)', () => {
  const r = worker([], { ...keyed, FAKE_OC_MODE: 'dirty-then-clean' });
  try {
    assert.equal(r.rc, 1, r.out + r.err);
    assert.match(r.out, /instable \(non reproductible\)/);
  } finally { r.cleanup(); }
});

test('W-absent un témoin absent du catalogue : témoin indisponible, rc 3', () => {
  const r = worker([], { [KEY_VAR]: undefined, FAKE_OC_MODELS: 'venice/autre-modele' });
  try {
    assert.equal(r.rc, 3, r.err);
    assert.match(r.out, /témoin indisponible — ne vaut pas pour/);
    assert.ok(!r.log.some((a) => a[0] === 'run'));
  } finally { r.cleanup(); }
});

test('F2 429 du fournisseur sur le témoin : NON CONCLUANT : témoin indisponible (code, statut), jamais « harnais sale », rc 3', () => {
  const r = worker([], { [KEY_VAR]: undefined, FAKE_OC_MODE: 'provider-limit' });
  try {
    assert.equal(r.rc, 3, r.out + r.err);
    assert.match(r.out, /témoin .*: NON CONCLUANT : témoin indisponible \(provider\.free-limit, 429\)/);
    assert.ok(!/harnais sale/.test(r.out), r.out);
    assert.equal(r.log.filter((a) => a[0] === 'run').length, 2, 'une seule passe : pas de seconde passe sur une erreur de fournisseur');
  } finally { r.cleanup(); }
});

test('F2 429 du fournisseur sur le modèle cible : NON CONCLUANT : modèle indisponible, rc 3', () => {
  const r = worker([], { ...keyed, FAKE_OC_MODE: 'provider-limit' });
  try {
    assert.equal(r.rc, 3, r.out + r.err);
    assert.match(r.out, /NON CONCLUANT : modèle indisponible \(provider\.free-limit, 429\)/);
    assert.ok(!/basculer sur le repli|garder/.test(r.out), r.out);
  } finally { r.cleanup(); }
});

test('G-plugin refus VF-GARDE : NON CONCLUANT, outil nommé, rc 3, jamais garder ni basculer', () => {
  const r = worker([], { ...keyed, FAKE_OC_MODE: 'plugin-refuse' });
  try {
    assert.equal(r.rc, 3, r.out + r.err);
    assert.match(r.out, /NON CONCLUANT \(refus du plugin : shell/);
    assert.ok(!/garder|basculer sur le repli/.test(r.out), r.out);
    assert.equal(r.log.filter((a) => a[0] === 'run').length, 2, 'une seule passe (deux tours), pas de seconde passe sur un refus du plugin');
    assert.ok(!/passe 2 :/.test(r.out));
  } finally { r.cleanup(); }
});

test('OPS une opération annoncée mais absente du disque rend la passe sale (compteurs à 0)', () => {
  const r = probe(['--profile', 'venice', '--role', 'coder', '--opencode', FAKE], { ...keyed, FAKE_OC_MODE: 'skip-ops', FAKE_OC_RECIPE: join(ROOT, 'tools/probe/recipes/coder.json') });
  try {
    assert.equal(r.rc, 1, r.out + r.err);
    assert.match(r.out, /non vérifiée : tour 1 \d+:edit src\/big\.txt/);
    assert.match(r.out, /json_invalide=0 args_vides=0/);
  } finally { r.cleanup(); }
});

test('G-model mode --model : aucun repli connu hors profil', () => {
  const r = probe(['--model', 'opencode/modele-libre', '--role', 'worker', '--opencode', FAKE], { FAKE_OC_MODE: 'dirty', FAKE_OC_RECIPE: join(ROOT, 'tools/probe/recipes/worker.json') });
  try {
    assert.equal(r.rc, 1, r.out + r.err);
    assert.match(r.out, /aucun repli connu hors profil/);
  } finally { r.cleanup(); }
});

test('U usage : sans cible, rôle inconnu, --model sans --role, profil inconnu, profil et modèle ensemble : 64', () => {
  const cases = [[], ['--profile', 'venice', '--role', 'inconnu'], ['--model', 'venice/x'], ['--profile', 'inconnu'], ['--profile', 'venice', '--model', 'venice/x', '--role', 'worker'], ['--profile', 'venice', '--timeout-s', '0']];
  for (const c of cases) {
    const r = probe(c);
    try { assert.equal(r.rc, 64, JSON.stringify(c)); assert.match(r.err, /Codes :/); } finally { r.cleanup(); }
  }
});

test('B le bac est supprimé sans --keep-lab, jamais créé dans le cwd, conservé avec --keep-lab', () => {
  const r = worker([], keyed);
  try {
    assert.equal(r.rc, 0, r.out + r.err);
    assert.deepEqual(readdirSync(r.tmp).filter((n) => n.startsWith('vf-probe-')), [], 'aucun bac restant');
  } finally { r.cleanup(); }
  const k = worker(['--keep-lab'], keyed);
  try {
    const labs = readdirSync(k.tmp).filter((n) => n.startsWith('vf-probe-'));
    assert.ok(labs.length >= 1 && /bac conservé/.test(k.err));
    assert.ok(existsSync(join(k.tmp, labs[0], '.opencode/agents/probe-main.md')));
  } finally { k.cleanup(); }
});

test('J --json et --witness : rapport JSON, code repris, témoin choisi, variable nommée', () => {
  const r = worker(['--json', '--witness', 'opencode/autre-gratuit'], { [KEY_VAR]: undefined, FAKE_OC_MODELS: 'opencode/autre-gratuit' });
  try {
    assert.equal(r.rc, 3, r.err);
    const j = JSON.parse(r.out);
    assert.equal(j.code, 3);
    assert.equal(j.results[0].status, 'non_mesure');
    assert.equal(j.results[0].variable, KEY_VAR);
    assert.equal(j.results[0].temoin.id, 'opencode/autre-gratuit');
  } finally { r.cleanup(); }
});

test('E environnement de l\'opencode sondé réduit : PATH, HOME et XDG isolés, seule la variable de clé du fournisseur sondé', () => {
  const r = worker([], { ...keyed, OPENAI_API_KEY: 'autre-secret', MA_VARIABLE_SECRETE: 'x', XDG_CONFIG_HOME: '/chemin/reel' });
  try {
    assert.equal(r.rc, 0, r.out + r.err);
    const envs = readFileSync(r.envlog, 'utf8').trim().split('\n').filter(Boolean).map((l) => JSON.parse(l));
    assert.ok(envs.length >= 1, 'le bouchon a reçu au moins un run');
    for (const e of envs) {
      assert.ok(e.keys.includes('PATH'));
      assert.equal(e.cle_fournisseur, 'dummy', 'la variable du fournisseur sondé est transmise');
      for (const k of ['OPENAI_API_KEY', 'MA_VARIABLE_SECRETE']) assert.ok(!e.keys.includes(k), `${k} ne doit pas atteindre l'opencode sondé`);
      assert.notEqual(e.HOME, process.env.HOME);
      assert.notEqual(e.XDG_CONFIG_HOME, '/chemin/reel');
      assert.ok(e.HOME.includes('vf-pbenv-'));
    }
    assert.deepEqual(readdirSync(r.tmp).filter((n) => n.startsWith('vf-pbenv-')), [], 'dossiers d\'environnement supprimés');
  } finally { r.cleanup(); }
});
