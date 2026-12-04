#!/usr/bin/env node
// vf-config.mjs — écrivain de configuration de l'édition OpenCode (92-05, OCED-24, OCED-22, P92-D-10 à P92-D-12).
//   models <venice|openrouter|direct>  agents.<id>.model (ids connus) + agents.title.model ; --set, --fallback, --with-providers
//   depth                               experimental.subagent_depth: 2 (absent ou < 2)
//   show <profil>                       lecture seule : modèle de chaque rôle, variables d'environnement manquantes
// Cible : --file > --project > --global (défaut). Édition préservante (lib/jsonc.mjs), écriture atomique, registre
// <fichier>.vf-undo.json (sous .opencode/ pour --project) et --undo, --dry-run (lib/config-io.mjs). Ne touche que les clés citées ; jamais de clé API,
// jamais auth.json. Codes : 0 écrit ou rien à faire · 1 refus · 2 fichier invalide ou agents non objet · 64 usage.
import { existsSync, readFileSync, realpathSync, readdirSync } from 'node:fs';
import { join, dirname, resolve, basename } from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { JsoncError, JsoncPathError, getAt, parseJsonc } from './lib/jsonc.mjs';
import { loadProfile, validateProfile, modelsOf, PROFILE_NAMES } from './lib/profiles.mjs';
import {
  Usage, Refuse, Invalid, configDir, resolveTarget, loadTarget, readRegistry, stage, flush, undo,
} from './lib/config-io.mjs';

const ROLE_NAMES = ['orchestrator', 'coder', 'judge', 'worker', 'title'];
const AGENT_RE = /^[A-Za-z0-9._-]+$/;
const MODEL_RE = /^[A-Za-z0-9._-]+\/[A-Za-z0-9._/:-]+$/;
const HERE = dirname(fileURLToPath(import.meta.url));
const isObj = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);

const USAGE = `vf-config.mjs models <venice|openrouter|direct> [--set <agent>=<fournisseur/modèle>]... [--fallback <rôle>]... [--with-providers]
                          [--known-agents <fichier>] [--opencode <binaire>] [--dry-run] [--undo]
vf-config.mjs depth [--dry-run] [--undo]
vf-config.mjs show <profil>
Cible : --file <chemin> | --project | --global (défaut). Codes : 0 · 1 refus · 2 fichier invalide · 64 usage.`;

const camel = (a) => a.slice(2).replace(/-(\w)/g, (_, c) => c.toUpperCase());
function parseArgs(argv) {
  const o = { set: [], fallback: [], pos: [] };
  const withValue = new Set(['--file', '--known-agents', '--opencode', '--set', '--fallback']);
  const flags = new Set(['--project', '--global', '--dry-run', '--undo', '--with-providers']);
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (withValue.has(a)) {
      if (i + 1 >= argv.length) throw new Usage(`${a} attend une valeur`);
      const v = argv[++i];
      if (a === '--set' || a === '--fallback') o[camel(a)].push(v);
      else o[camel(a)] = v;
    } else if (flags.has(a)) o[camel(a)] = true;
    else if (a.startsWith('-')) throw new Usage(`option inconnue : ${a}`);
    else o.pos.push(a);
  }
  return o;
}

function profileOrUsage(name) {
  if (!PROFILE_NAMES.includes(name)) throw new Usage(`profil inconnu : ${name} (attendus : ${PROFILE_NAMES.join(', ')})`);
  const p = loadProfile(name);
  const all = Object.values(p.roles).flatMap((r) => r.agents);
  const errs = validateProfile(p, { distAgents: all, name });
  if (errs.length) throw new Usage(`profil ${name} invalide : ${errs[0]}`);
  return p;
}

function leaves(v, path = []) {
  if (isObj(v)) return Object.entries(v).flatMap(([k, x]) => leaves(x, [...path, k]));
  return [{ path, value: v }];
}

// ---------- agents connus ----------
function parseIds(raw, lines = false) {
  const t = raw.trim();
  if (!t) return [];
  let j;
  try { j = JSON.parse(t); } catch { return lines ? t.split(/\r?\n/).map((l) => l.trim()).filter(Boolean) : []; }
  const arr = Array.isArray(j) ? j : (isObj(j) ? Object.keys(j) : []);
  return arr.map((x) => (typeof x === 'string' ? x : x?.name ?? x?.id)).filter((x) => typeof x === 'string' && x);
}

function mdIds(dir) {
  try { return readdirSync(dir).filter((f) => f.endsWith('.md') && !f.endsWith('.compact.md')).map((f) => f.slice(0, -3)); } catch { return []; }
}

// Ordre (P92-D-10) : --known-agents, puis `opencode debug agents --standalone`, puis le disque ; la source est dite.
function knownAgents(o, env, cwd, say) {
  if (o.knownAgents) return { ids: new Set([...parseIds(readFileSync(resolve(cwd, o.knownAgents), 'utf8'), true), 'title']), source: 'known-agents' };
  const bin = o.opencode ?? 'opencode';
  const r = spawnSync(bin, ['debug', 'agents', '--standalone'], { cwd, env, encoding: 'utf8', timeout: 30000, stdio: ['ignore', 'pipe', 'pipe'] });
  const ids = r.status === 0 ? parseIds(r.stdout ?? '') : [];
  if (ids.length > 0) return { ids: new Set([...ids, 'title']), source: 'opencode debug agents' };
  say(`opencode debug agents indisponible (${r.error ? r.error.code ?? r.error.message : `rc ${r.status}, sortie inexploitable`}) : repli sur le disque`);
  const disk = [...mdIds(join(HERE, '..', 'dist', 'agents')), ...mdIds(join(configDir(env), 'agents')), ...mdIds(join(cwd, '.opencode', 'agents')), 'title'];
  return { ids: new Set(disk), source: 'disque' };
}

// ---------- sous-commandes ----------
// Registre d'annulation : à côté de la cible pour --file et --global ; pour --project il est rangé sous `.opencode/` du lab
// (F5, OC-D-25 e) — jamais à la racine du lab, où il traînerait non ignoré par git.
function begin(o, env, cwd) {
  const target = resolveTarget(o, env, cwd);
  const regDir = o.project && !o.file ? join(dirname(target), '.opencode') : dirname(target);
  return { target, regPath: join(regDir, `${basename(target)}.vf-undo.json`) };
}

function cmdModels(o, env, cwd, say) {
  const { target, regPath } = begin(o, env, cwd);
  if (o.undo) return undo(target, regPath, o.dryRun, say);
  if (o.set.length === 0 && o.pos.length < 2) throw new Usage('models : un profil ou --set est attendu');
  const profile = o.pos[1] ? profileOrUsage(o.pos[1]) : null;
  for (const r of o.fallback) if (!ROLE_NAMES.includes(r)) throw new Usage(`--fallback : rôle inconnu ${r} (attendus : ${ROLE_NAMES.join(', ')})`);
  if ((o.fallback.length || o.withProviders) && !profile) throw new Usage('--fallback et --with-providers exigent un profil');
  const sets = o.set.map((s) => {
    const k = s.indexOf('=');
    const agent = k < 0 ? '' : s.slice(0, k);
    const model = k < 0 ? '' : s.slice(k + 1);
    if (!AGENT_RE.test(agent) || !MODEL_RE.test(model)) throw new Usage(`--set : <agent>=<fournisseur/modèle> attendu (reçu ${JSON.stringify(s)})`);
    return { agent, model };
  });

  const { text, value, created } = loadTarget(target);
  if (value.agents !== undefined && !isObj(value.agents)) throw new Invalid('"agents" n\'est pas un objet');

  const known = knownAgents(o, env, cwd, say);
  say(`agents connus : source=${known.source} (${known.ids.size} ids)`);
  const ops = [];
  if (sets.length) {
    for (const { agent, model } of sets) {
      if (!known.ids.has(agent)) throw new Refuse(`agent inconnu : ${agent} (source : ${known.source}) — un agents.<id> inconnu créerait un agent fantôme de mode primary`);
      ops.push({ path: ['agents', agent, 'model'], value: model });
    }
  } else {
    const fb = o.fallback.length > 0;
    for (const row of modelsOf(profile)) {
      if (fb && !o.fallback.includes(row.role)) continue;
      const model = fb ? row.fallback : row.model;
      if (row.role === 'title') { ops.push({ path: ['agents', 'title', 'model'], value: model }); continue; }
      for (const a of row.agents) {
        if (known.ids.has(a)) ops.push({ path: ['agents', a, 'model'], value: model });
        else say(`NON ÉCRIT ${a} (agent inconnu, source : ${known.source})`);
      }
    }
  }
  if (o.withProviders) {
    const lv = leaves(profile.providers);
    if (lv.length === 0) say(`providers : le profil ${profile.profile} n'a aucun fragment à poser`);
    for (const l of lv) if (l.path.length > 0) ops.push({ path: ['providers', ...l.path], value: l.value });
  }

  const reg = readRegistry(regPath) ?? { entries: [] };
  const { text: next, out } = stage(text, ops, reg, o.dryRun);
  for (const l of out) say(l);
  flush({ target, original: text, next, reg, regPath, dryRun: o.dryRun, created }, say);
  return 0;
}

function cmdDepth(o, env, cwd, say) {
  const { target, regPath } = begin(o, env, cwd);
  if (o.undo) return undo(target, regPath, o.dryRun, say);
  const { text, value, created } = loadTarget(target);
  if (value.experimental !== undefined && !isObj(value.experimental)) throw new Invalid('"experimental" n\'est pas un objet');
  const cur = value.experimental?.subagent_depth;
  if (typeof cur === 'number' && cur >= 2) { say(`experimental.subagent_depth vaut déjà ${cur} (déjà ≥ 2) : inchangé`); return 0; }
  const reg = readRegistry(regPath) ?? { entries: [] };
  const { text: next, out } = stage(text, [{ path: ['experimental', 'subagent_depth'], value: 2 }], reg, o.dryRun);
  for (const l of out) say(l);
  flush({ target, original: text, next, reg, regPath, dryRun: o.dryRun, created }, say);
  return 0;
}

// Lecture seule : le modèle configuré de chaque agent face au profil, et les variables d'environnement absentes.
function cmdShow(o, env, cwd, say) {
  if (!o.pos[1]) throw new Usage('show : un profil est attendu');
  const profile = profileOrUsage(o.pos[1]);
  const target = resolveTarget(o, env, cwd);
  const exists = existsSync(target);
  const text = exists ? readFileSync(target, 'utf8') : '{}';
  parseJsonc(text);
  say(`fichier : ${target}${exists ? '' : ' (absent)'}`);
  say(`profil : ${profile.profile}`);
  for (const row of modelsOf(profile)) {
    say(`${row.role} : profil ${row.model} (repli ${row.fallback})`);
    for (const a of row.role === 'title' ? ['title'] : row.agents) {
      const cfg = getAt(text, ['agents', a, 'model']);
      say(`  ${a} : ${cfg === undefined ? '(hérité)' : `${cfg} ${cfg === row.model ? '= profil' : '≠ profil'}`}`);
    }
  }
  const missing = profile.env.filter((v) => !env[v]);
  say(missing.length ? `variables manquantes : ${missing.join(', ')}` : 'variables : toutes définies');
  for (const name of new Set([...text.matchAll(/\{env:([A-Za-z0-9_]+)\}/g)].map((m) => m[1]))) {
    if (!env[name]) say(`référence {env:${name}} : variable absente (valeur vide)`);
  }
  return 0;
}

export function main(argv, env = process.env, cwd = process.cwd(), write = (l) => process.stdout.write(`${l}\n`)) {
  try {
    const o = parseArgs(argv);
    const sub = o.pos[0];
    if (sub === 'models') return cmdModels(o, env, cwd, write);
    if (sub === 'depth') return cmdDepth(o, env, cwd, write);
    if (sub === 'show') return cmdShow(o, env, cwd, write);
    throw new Usage(sub ? `sous-commande inconnue : ${sub}` : 'sous-commande attendue');
  } catch (e) {
    if (e instanceof Usage) { process.stderr.write(`usage : ${e.message}\n${USAGE}\n`); return 64; }
    if (e instanceof Refuse) { process.stderr.write(`refusé : ${e.message}\n`); return 1; }
    if (e instanceof Invalid || e instanceof JsoncError || e instanceof JsoncPathError) { process.stderr.write(`fichier invalide : ${e.message}\n`); return 2; }
    process.stderr.write(`erreur : ${e?.message ?? e}\n`);
    return 1;
  }
}

if (process.argv[1] && realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url))) {
  process.exitCode = main(process.argv.slice(2));
}
