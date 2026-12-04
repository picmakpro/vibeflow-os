#!/usr/bin/env node
// vf-model-probe.mjs — sonde d'adoption d'un modèle : recette R12 rejouable (92-06, OCED-26, P92-D-14, OC-D-10).
//   --profile <nom> [--role <rôle>]...   chaque modèle × rôle du profil (défaut : les quatre rôles)
//   --model <id> --role <rôle>...         un modèle hors profil (aucun repli connu)
//   --opencode <bin> (ou VF_PROBE_OPENCODE) · --witness <id> · --timeout-s <n> · --keep-lab · --json
// Un modèle dont la clé manque est NON MESURÉ (variable nommée, aucun verdict) ; la recette est alors jouée sur un
// modèle gratuit comme TÉMOIN DU HARNAIS, jamais comme verdict. Codes : 0 tous mesurés et gardés · 1 basculer ou
// instable · 3 au moins un modèle non mesuré ou non concluant · 64 usage. Le bac est supprimé en finally.
import { realpathSync } from 'node:fs';
import { resolve } from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { loadProfile, modelsOf, providerOf, envVarFor, PROFILE_NAMES } from './lib/profiles.mjs';
import { parseNdjson, sessionOf, providerErrorsOf } from './lib/probe-ndjson.mjs';
import { countAll, COUNTERS, pluginRefusalsOf } from './lib/probe-counters.mjs';
import { verdictOf, exitCodeOf } from './lib/probe-verdict.mjs';
import { RECIPE_ROLES, loadRecipe, createLab, removeLab, promptFor, sentinelOf, verifyOps, probeEnv, createProbeHome } from './lib/probe-lab.mjs';

const DEFAULT_WITNESS = 'opencode/deepseek-v4.1-flash-free';
const USAGE = `vf-model-probe.mjs (--profile <${PROFILE_NAMES.join('|')}> | --model <fournisseur/modèle>) [--role <${RECIPE_ROLES.join('|')}>]...
                      [--opencode <binaire>] [--witness <id>] [--timeout-s <n>] [--keep-lab] [--json]
--model exige --role. Codes : 0 tous gardés · 1 basculer ou instable · 3 non mesuré ou non concluant · 64 usage.`;

class Usage extends Error {}

function parseArgs(argv, env) {
  const o = { roles: [], witness: DEFAULT_WITNESS, timeoutS: 300, opencode: env.VF_PROBE_OPENCODE || 'opencode' };
  const withValue = { '--profile': 'profile', '--role': 'role', '--model': 'model', '--opencode': 'opencode', '--witness': 'witness', '--timeout-s': 'timeoutS' };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a in withValue) {
      if (i + 1 >= argv.length) throw new Usage(`${a} attend une valeur`);
      const v = argv[++i];
      if (a === '--role') o.roles.push(v); else o[withValue[a]] = v;
    } else if (a === '--keep-lab') o.keepLab = true;
    else if (a === '--json') o.json = true;
    else throw new Usage(`argument inconnu : ${a}`);
  }
  if (o.opencode.includes('/')) o.opencode = resolve(o.opencode); // le bac est le cwd des appels : chemin absolu
  o.timeoutS = Number(o.timeoutS);
  if (!Number.isFinite(o.timeoutS) || o.timeoutS <= 0) throw new Usage('--timeout-s : nombre positif attendu');
  for (const r of o.roles) if (!RECIPE_ROLES.includes(r)) throw new Usage(`rôle inconnu : ${r} (attendus : ${RECIPE_ROLES.join(', ')})`);
  if (!o.profile && !o.model) throw new Usage('--profile ou --model attendu');
  if (o.profile && o.model) throw new Usage('--profile et --model sont exclusifs');
  if (o.model && !o.roles.length) throw new Usage('--model exige --role');
  if (o.profile && !PROFILE_NAMES.includes(o.profile)) throw new Usage(`profil inconnu : ${o.profile} (attendus : ${PROFILE_NAMES.join(', ')})`);
  return o;
}

function targetsOf(o) {
  const roles = o.roles.length ? o.roles : RECIPE_ROLES;
  if (o.model) return roles.map((role) => ({ role, model: o.model, fallback: null, profile: null }));
  const rows = modelsOf(loadProfile(o.profile));
  return roles.map((role) => ({ role, model: rows.find((r) => r.role === role).model, fallback: rows.find((r) => r.role === role).fallback, profile: o.profile }));
}

// Appel borné de l'exécutable, dans son propre groupe de processus, achevé à la sortie (aucun survivant).
function call(bin, args, { cwd, timeoutMs, env }) {
  const r = spawnSync(bin, args, { cwd, env, encoding: 'utf8', timeout: timeoutMs, killSignal: 'SIGKILL', maxBuffer: 64 * 1024 * 1024, stdio: ['ignore', 'pipe', 'pipe'], detached: true });
  if (r.pid) { try { process.kill(-r.pid, 'SIGKILL'); } catch { /* groupe déjà vide */ } }
  return r;
}

function runPass(o, model, role, env) {
  const recipe = loadRecipe(role);
  const lab = createLab(recipe);
  // Environnement réduit de l'opencode sondé (défense en profondeur) : HOME/XDG jetables, seule la clé du fournisseur sondé.
  const variable = envVarFor(providerOf(model));
  const home = createProbeHome();
  const probedEnv = probeEnv(env, { variable, home, keepData: Boolean(variable) && !env[variable] });
  const t0 = Date.now();
  const pass = { counters: Object.fromEntries(COUNTERS.map((k) => [k, 0])), unverifiedOps: [], pluginRefusals: [], providerErrors: [], erreurs: [], ms: 0 };
  try {
    let session = null;
    for (let i = 0; i < recipe.turns.length; i++) {
      const args = ['run', '--standalone', '--format', 'json', '--agent', 'probe-main', '--model', model, ...(session ? ['--session', session] : []), promptFor(recipe, i, lab.tokens)];
      const r = call(o.opencode, args, { cwd: lab.dir, timeoutMs: o.timeoutS * 1000, env: probedEnv });
      if (r.error) pass.erreurs.push(`tour ${i + 1} : ${r.error.code ?? r.error.message}`);
      else if (r.status !== 0) pass.erreurs.push(`tour ${i + 1} : code ${r.status}`);
      const { events } = parseNdjson(r.stdout);
      session ||= sessionOf(events);
      const unv = verifyOps(lab.dir, recipe.turns[i].ops, lab.tokens, events, { snapshot: lab.snapshot, readonly: recipe.readonly === true });
      const c = countAll(events, { sentinel: sentinelOf(i), opsRemaining: unv.length });
      for (const k of COUNTERS) pass.counters[k] += c[k];
      pass.unverifiedOps.push(...unv.map((u) => `tour ${i + 1} ${u}`));
      pass.pluginRefusals.push(...pluginRefusalsOf(events));
      pass.providerErrors.push(...providerErrorsOf(events));
      if (r.error) break; // un tour coupé : les suivants n'ont pas de session fiable
    }
  } finally {
    if (o.keepLab) process.stderr.write(`bac conservé : ${lab.dir}\n`); else removeLab(lab.dir);
    removeLab(home);
    pass.ms = Date.now() - t0;
  }
  return pass;
}

// Une passe, puis une seconde seulement si la première est sale (hors refus du plugin, jamais attribué au modèle).
function measure(o, model, role, ctx, env) {
  const passes = [runPass(o, model, role, env)];
  let v = verdictOf(passes, ctx);
  if (v.status === 'a_rejouer') { passes.push(runPass(o, model, role, env)); v = verdictOf(passes, ctx); }
  return { passes, verdict: v };
}

const listHas = (out, needle) => String(out).split('\n').some((l) => l.trim() === needle);

function witnessFor(o, role, model, env, cache) {
  if (cache.has(role)) return cache.get(role);
  const models = call(o.opencode, ['models'], { cwd: process.cwd(), timeoutMs: 60000, env });
  let res;
  if (models.error || !listHas(models.stdout, o.witness)) res = { witness: o.witness, texte: 'témoin indisponible' };
  else {
    const { passes, verdict } = measure(o, o.witness, role, { profile: null, role, witness: true }, env);
    const word = { garder: 'propre', instable: 'instable', basculer: 'sale' }[verdict.status];
    res = { witness: o.witness, passes, texte: verdict.status === 'non_concluant' ? verdict.text : `harnais ${word ?? 'sale'}` };
  }
  cache.set(role, res);
  return { ...res };
}

function main(argv, env = process.env) {
  let o;
  try { o = parseArgs(argv, env); } catch (e) {
    if (!(e instanceof Usage)) throw e;
    process.stderr.write(`${e.message}\n${USAGE}\n`);
    return 64;
  }
  const results = [];
  const wcache = new Map();
  for (const t of targetsOf(o)) {
    const provider = providerOf(t.model);
    const variable = envVarFor(provider);
    const id = `${o.profile ?? 'modèle'}/${t.role}`;
    let authOk = false;
    if (variable && !env[variable]) {
      const auth = call(o.opencode, ['auth', 'list'], { cwd: process.cwd(), timeoutMs: 30000, env });
      authOk = !auth.error && new RegExp(`\\b${provider}\\b`, 'i').test(String(auth.stdout));
    }
    if (variable && !env[variable] && !authOk) {
      const w = witnessFor(o, t.role, t.model, env, wcache);
      results.push({ ...t, id, status: 'non_mesure', text: `NON MESURÉ — variable ${variable} absente`, variable, temoin: { id: w.witness, texte: `${w.texte} — ne vaut pas pour ${t.model}`, passes: w.passes ?? [] } });
      continue;
    }
    const { passes, verdict } = measure(o, t.model, t.role, { profile: t.profile, role: t.role, fallback: t.fallback }, env);
    results.push({ ...t, id, status: verdict.status, text: verdict.text, passes });
  }
  const code = exitCodeOf(results);
  if (o.json) process.stdout.write(`${JSON.stringify({ code, results }, null, 2)}\n`);
  else process.stdout.write(`${report(results, code)}\n`);
  return code;
}

function report(results, code) {
  const lines = [];
  for (const r of results) {
    lines.push(`${r.id} ${r.model} : ${r.text}`);
    for (const [i, p] of r.passes?.entries() ?? []) {
      const c = COUNTERS.map((k) => `${k}=${p.counters[k]}`).join(' ');
      lines.push(`  passe ${i + 1} : ${c} operations_non_verifiees=${p.unverifiedOps.length} durée=${Math.round(p.ms / 1000)}s${p.erreurs.length ? ` erreurs=[${p.erreurs.join('; ')}]` : ''}`);
      for (const u of p.unverifiedOps) lines.push(`    non vérifiée : ${u}`);
    }
    if (r.temoin) {
      lines.push(`  témoin ${r.temoin.id} : ${r.temoin.texte}`);
      for (const [i, p] of r.temoin.passes.entries()) {
        lines.push(`    passe ${i + 1} du témoin : ${COUNTERS.map((k) => `${k}=${p.counters[k]}`).join(' ')} operations_non_verifiees=${p.unverifiedOps.length} durée=${Math.round(p.ms / 1000)}s`);
      }
    }
  }
  lines.push(`code de sortie : ${code}`);
  return lines.join('\n');
}

if (process.argv[1] && realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url))) {
  process.exitCode = main(process.argv.slice(2));
}
export { main, parseArgs };
