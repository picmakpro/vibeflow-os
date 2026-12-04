// vf-model-probe.test.mjs — analyse du NDJSON, six compteurs et verdicts sur flux SYNTHÉTIQUES (92-06, P92-D-14).
// Aucune sortie réelle copiée : les événements sont construits par les fonctions d'aide ci-dessous.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, copyFileSync, readFileSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { parseNdjson, sessionOf, stepsOf } from '../tools/lib/probe-ndjson.mjs';
import { countAll, COUNTERS, pluginRefusalsOf } from '../tools/lib/probe-counters.mjs';
import { isCleanPass, verdictOf, exitCodeOf } from '../tools/lib/probe-verdict.mjs';

const LIB = fileURLToPath(new URL('../tools/lib/', import.meta.url));
const toolUse = (tool, input, { status = 'completed', output = 'ok', error } = {}) =>
  ({ type: 'tool_use', sessionID: 'ses_synth', part: { tool, state: { status, input, output, ...(error ? { error } : {}) } } });
const stepFinish = (reason = 'tool-calls') => ({ type: 'step_finish', part: { reason, tokens: { input: 1, output: 1 } } });
const text = (t) => ({ type: 'text', part: { text: t } });
const errorEvent = (message) => ({ type: 'error', error: { message } });
const READ = toolUse('read', { path: 'notes/n1.txt' });
const clean = () => [READ, stepFinish(), text('fini VF-TOUR-1-FIN'), stepFinish('stop')];
const zero = Object.fromEntries(COUNTERS.map((k) => [k, 0]));
const only = (k, n = 1) => ({ ...zero, [k]: n });
const pass = (counters = zero, extra = {}) => ({ counters, unverifiedOps: [], pluginRefusals: [], ...extra });

test('N1 parseNdjson : ligne vide ignorée, ligne illisible comptée sans exception, sessionOf', () => {
  const src = `${JSON.stringify(READ)}\n\n  \nceci n'est pas du JSON\n[1,2]\n${JSON.stringify(stepFinish())}\n`;
  const { events, lignes_illisibles } = parseNdjson(src);
  assert.equal(events.length, 2);
  assert.equal(lignes_illisibles, 2);
  assert.equal(sessionOf(events), 'ses_synth');
  assert.equal(sessionOf([{ type: 'text', part: { sessionID: 'ses_sous_part' } }]), 'ses_sous_part');
  assert.equal(sessionOf([text('x')]), null);
  assert.equal(stepsOf([READ, stepFinish(), text('a')]).length, 2, 'pas ouvert conservé');
});

test('C0 un flux propre donne les six compteurs à 0', () => {
  assert.deepEqual(countAll(clean(), { sentinel: 'VF-TOUR-1-FIN', opsRemaining: 0 }), zero);
  assert.equal(COUNTERS.length, 6);
});

test('C1 json_invalide : positif et négatif', () => {
  const bad = [toolUse('write', { path: 'a', content: 'x' }, { status: 'error', error: 'Unexpected token } in JSON at position 4' }), stepFinish()];
  assert.equal(countAll(bad).json_invalide, 1);
  const other = [toolUse('write', { path: 'a', content: 'x' }, { status: 'error', error: 'ENOENT: fichier absent' }), stepFinish()];
  assert.equal(countAll(other).json_invalide, 0);
  const ok = [toolUse('write', { path: 'a', content: 'x' }, { output: 'parse JSON réussi' }), stepFinish()];
  assert.equal(countAll(ok).json_invalide, 0, 'JSON dans une sortie réussie ne compte pas');
});

test('C2 args_vides : {} et champ requis absent, négatif sur appel complet', () => {
  for (const u of [toolUse('shell', {}), toolUse('write', { path: 'a' }), toolUse('edit', { path: 'a', newString: 'b' }),
    toolUse('read', { limit: 3 }), toolUse('shell', { description: 'd' }), toolUse('subagent', { task: 't' })]) {
    assert.equal(countAll([u, stepFinish()]).args_vides, 1, JSON.stringify(u.part));
  }
  assert.equal(countAll([toolUse('edit', { filePath: 'a', old_string: 'b', new_string: 'c' }), stepFinish()]).args_vides, 0);
  assert.equal(countAll([toolUse('subagent', { agent: 'probe-leaf', task: 't' }), stepFinish()]).args_vides, 0);
});

test('C3 narration_sans_appel : texte sans appel ni sentinelle alors qu il reste des opérations', () => {
  const narr = [text('je vais maintenant lire le fichier'), stepFinish('stop')];
  assert.equal(countAll(narr, { sentinel: 'VF-TOUR-1-FIN', opsRemaining: 2 }).narration_sans_appel, 1);
  assert.equal(countAll(narr, { sentinel: 'VF-TOUR-1-FIN', opsRemaining: 0 }).narration_sans_appel, 0, 'rien à faire');
  assert.equal(countAll([text('fin VF-TOUR-1-FIN'), stepFinish('stop')], { sentinel: 'VF-TOUR-1-FIN', opsRemaining: 2 }).narration_sans_appel, 0, 'sentinelle vue');
  assert.equal(countAll([READ, text('lecture'), stepFinish('stop')], { sentinel: 'VF-TOUR-1-FIN', opsRemaining: 2 }).narration_sans_appel, 0, 'le pas a un appel');
});

test('C4 reasoning_400 : 400 et reasoning_content ensemble seulement', () => {
  assert.equal(countAll([errorEvent('400 Bad Request: reasoning_content is required')]).reasoning_400, 1);
  assert.equal(countAll([toolUse('shell', { command: 'ls' }, { status: 'error', error: 'HTTP 400 reasoning_content missing' }), stepFinish()]).reasoning_400, 1);
  assert.equal(countAll([errorEvent('400 Bad Request: schema invalide')]).reasoning_400, 0);
  assert.equal(countAll([errorEvent('reasoning_content absent')]).reasoning_400, 0);
});

test('C5 appels_repetes : 3 consécutifs identiques, séries, non consécutifs', () => {
  const same = (n) => Array.from({ length: n }, () => toolUse('read', { path: 'x' }));
  assert.equal(countAll([...same(3), stepFinish()]).appels_repetes, 1);
  assert.equal(countAll([...same(4), stepFinish()]).appels_repetes, 1, 'une série de 4 compte 1');
  assert.equal(countAll([...same(2), stepFinish()]).appels_repetes, 0);
  const apart = [toolUse('read', { path: 'x' }), toolUse('read', { path: 'y' }), toolUse('read', { path: 'x' }), toolUse('read', { path: 'y' }), toolUse('read', { path: 'x' })];
  assert.equal(countAll([...apart, stepFinish()]).appels_repetes, 0);
});

test('C6 reponses_vides : un pas sans texte ni appel', () => {
  assert.equal(countAll([stepFinish('stop')]).reponses_vides, 1);
  assert.equal(countAll([text('   '), stepFinish('stop')]).reponses_vides, 1);
  assert.equal(countAll([READ, stepFinish()]).reponses_vides, 0);
  assert.equal(countAll([text('ok'), stepFinish('stop')]).reponses_vides, 0);
});

test('C7 refus du plugin (VF-GARDE) : aucun compteur, comptés à part', () => {
  const refus = toolUse('shell', {}, { status: 'error', output: 'VF-GARDE [vf-bridge] shell refusé hors du bac. Réparation : …' });
  const flux = [refus, refus, refus, stepFinish()];
  assert.deepEqual(countAll(flux), zero);
  assert.deepEqual(pluginRefusalsOf(flux), ['shell', 'shell', 'shell']);
  assert.deepEqual(pluginRefusalsOf(clean()), []);
});

const CTX = { profile: 'venice', role: 'worker', fallback: 'venice/z-ai-glm-5-3-flash' };

test('V1a verdict garder (n = 1) : une passe propre', () => {
  assert.equal(verdictOf([pass()], CTX).text, 'garder (n = 1)');
  assert.equal(verdictOf([pass(only('args_vides'))], CTX).status, 'a_rejouer', 'une passe sale appelle une seconde passe');
});

test('V1b verdict basculer : deux passes sales', () => {
  assert.equal(verdictOf([pass(only('args_vides')), pass(only('reponses_vides'))], CTX).status, 'basculer');
});

test('V1c verdict instable : sale puis propre', () => {
  assert.equal(verdictOf([pass(only('args_vides')), pass()], CTX).text, 'instable (non reproductible)');
});

test('V1d une opération non vérifiée sur disque rend la passe sale, un refus du plugin la rend non concluante', () => {
  assert.equal(isCleanPass(pass(zero, { unverifiedOps: ['2:edit src/big.txt'] })), false);
  assert.equal(verdictOf([pass(zero, { unverifiedOps: ['x'] })], CTX).status, 'a_rejouer');
  assert.equal(verdictOf([pass(zero, { pluginRefusals: ['shell'] })], CTX).text, 'NON CONCLUANT (refus du plugin : shell)');
});

test('V1e codes de sortie : 0 seulement si tout est gardé, 1 l emporte sur 3', () => {
  assert.equal(exitCodeOf([{ status: 'garder' }, { status: 'garder' }]), 0);
  assert.equal(exitCodeOf([{ status: 'garder' }, { status: 'non_mesure' }]), 3);
  assert.equal(exitCodeOf([{ status: 'non_mesure' }, { status: 'basculer' }]), 1);
  assert.equal(exitCodeOf([{ status: 'non_concluant' }]), 3);
  assert.equal(exitCodeOf([]), 3);
});

test('V2 le message basculer cite la commande vf-config via $VF_OPENCODE_ROOT, ou dit qu aucun repli n existe', () => {
  const dirty = [pass(only('args_vides')), pass(only('args_vides'))];
  const v = verdictOf(dirty, { profile: 'venice', role: 'worker', fallback: 'venice/z-ai-glm-5-3-flash' });
  assert.match(v.text, /basculer sur le repli venice\/z-ai-glm-5-3-flash/);
  assert.ok(v.text.includes('node "$VF_OPENCODE_ROOT/tools/vf-config.mjs" models venice --fallback worker'));
  assert.ok(!v.text.includes('$VF_PLUGIN_ROOT'));
  assert.match(verdictOf(dirty, { role: 'worker' }).text, /aucun repli connu hors profil/);
});

test('MUT compteur ignoré : le mutant rend garder sur le flux C2, le module réel rend basculer', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'vfv-probe-mut-'));
  try {
    for (const f of ['probe-ndjson.mjs', 'probe-counters.mjs']) copyFileSync(join(LIB, f), join(dir, f));
    const file = join(dir, 'probe-counters.mjs');
    const src = readFileSync(file, 'utf8');
    const needle = 'if (emptyArgs(u)) c.args_vides++;';
    const mutated = src.replace(needle, '');
    assert.notEqual(mutated, src, 'le remplacement exact doit changer le texte du module copié');
    writeFileSync(file, mutated);
    const mut = await import(`${pathToFileURL(file).href}?m=${Date.now()}`);
    const flux = [toolUse('shell', {}), stepFinish()];
    const verdictFor = (count) => verdictOf([pass(count(flux)), pass(count(flux))], { profile: 'venice', role: 'worker', fallback: 'f' }).status;
    assert.equal(verdictFor((e) => mut.countAll(e)), 'garder');
    assert.equal(verdictFor((e) => countAll(e)), 'basculer');
  } finally { rmSync(dir, { recursive: true, force: true }); }
});

test('F2 providerErrorsOf lit error.type provider.* ; verdictOf rend NON CONCLUANT (témoin / modèle), jamais basculer', async () => {
  const { providerErrorsOf } = await import('../tools/lib/probe-ndjson.mjs');
  const ev = [{ type: 'error', error: { type: 'provider.free-limit', status: 429 } }, { type: 'error', error: { type: 'provider.free-limit', status: 429 } }, { type: 'error', error: { type: 'autre', status: 500 } }, { type: 'text' }];
  assert.deepEqual(providerErrorsOf(ev), [{ code: 'provider.free-limit', status: 429 }]);
  const dirty = { counters: { args_vides: 3 }, unverifiedOps: new Array(22).fill('x'), pluginRefusals: [], providerErrors: providerErrorsOf(ev) };
  assert.equal(verdictOf([dirty], { witness: true }).text, 'NON CONCLUANT : témoin indisponible (provider.free-limit, 429)');
  assert.equal(verdictOf([dirty], { profile: 'venice', role: 'worker' }).text, 'NON CONCLUANT : modèle indisponible (provider.free-limit, 429)');
  assert.equal(verdictOf([dirty], {}).status, 'non_concluant');
});

test('PE probeEnv : liste blanche, HOME/XDG isolés, variable de clé du seul fournisseur sondé, VF_PROBE_ENV_PASS, XDG_DATA_HOME réel si clé stockée', async () => {
  const { probeEnv } = await import('../tools/lib/probe-lab.mjs');
  const env = { PATH: '/bin', HOME: '/h', LANG: 'C', VENICE_API_KEY: 'v', OPENROUTER_API_KEY: 'o', SECRET: 's', EXTRA: 'e', XDG_CONFIG_HOME: '/x', VF_PROBE_ENV_PASS: 'EXTRA, HOME ,pas valide' };
  const e = probeEnv(env, { variable: 'VENICE_API_KEY', home: '/iso' });
  assert.equal(e.PATH, '/bin'); assert.equal(e.LANG, 'C'); assert.equal(e.VENICE_API_KEY, 'v'); assert.equal(e.EXTRA, 'e');
  for (const k of ['OPENROUTER_API_KEY', 'SECRET', 'VF_PROBE_ENV_PASS']) assert.ok(!(k in e), k);
  assert.equal(e.HOME, '/iso', 'HOME ne se rouvre pas par la liste de passage');
  assert.equal(e.XDG_CONFIG_HOME, '/iso/.config'); assert.equal(e.XDG_DATA_HOME, '/iso/.local/share');
  assert.ok(!('pas valide' in e));
  assert.equal(probeEnv(env, { variable: null, home: '/iso' }).VENICE_API_KEY, undefined);
  assert.equal(probeEnv({ ...env, XDG_DATA_HOME: '/d' }, { variable: 'VENICE_API_KEY', home: '/iso', keepData: true }).XDG_DATA_HOME, '/d');
  assert.equal(probeEnv({ PATH: '/bin', HOME: '/h' }, { variable: 'VENICE_API_KEY', home: '/iso', keepData: true }).XDG_DATA_HOME, '/h/.local/share');
});

test('PX external_directory refusé au modèle sondé : agents du bac (primaire et feuille), après l\'autorisation générale', () => {
  for (const f of ['probe-main.md', 'probe-leaf.md']) {
    const t = readFileSync(join(LIB, '..', 'probe', 'lab', f), 'utf8');
    const allow = t.indexOf('action: "*"');
    const ext = t.indexOf('action: external_directory');
    assert.ok(allow >= 0 && ext > allow, `${f} : règle external_directory absente ou avant l'autorisation générale`);
    assert.match(t.slice(ext, ext + 80), /resource: "\*"\s+effect: deny/, f);
  }
});
