// profiles.mjs — chargement et validation des profils de modèles (OCED-23, P92-D-09). ESM pur, node: seulement.
// Les profils sont de la donnée (plugin/opencode/profiles/*.json) : ni code ni clé. Consommé par /vf-models (92-05)
// et la sonde (92-06). validateProfile rend un tableau de messages (vide = valide), chaque message cite rôle et id.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

export const PROFILE_NAMES = Object.freeze(['venice', 'openrouter', 'direct']);
export const ADMITTED_ENV = Object.freeze(['VENICE_API_KEY', 'OPENROUTER_API_KEY', 'ZHIPU_API_KEY', 'DEEPSEEK_API_KEY', 'MOONSHOT_API_KEY']);
// Ids exclus (DECISIONS §5) et retirés du catalogue : comparés par ÉGALITÉ EXACTE, jamais par sous-chaîne
// (`deepseek-v4-1-flash` est un préfixe de `deepseek-v4-1-flash-1017`, qui est valide).
export const EXCLUDED_IDS = Object.freeze(['venice-uncensored-1-2', 'llama-3.3-70b', 'abliteration-abliterated-model-large-v2']);
export const RETIRED_IDS = Object.freeze(['deepseek-v4-flash-0731', 'deepseek-v4-1-flash']);

const ROLES = ['orchestrator', 'coder', 'judge', 'worker'];
const TOP_KEYS = ['profile', 'released', 'env', 'roles', 'title', 'providers', 'optional'];
const ROLE_KEYS = ['agents', 'model', 'fallback', 'uncensored', 'gate'];
const CODING_GSD = ['gsd-executor', 'gsd-planner', 'gsd-debugger', 'gsd-code-fixer'];
const UNCENSORED_RE = /uncensored|abliterat|heretic/i;
const SECRET_KEY_RE = /apikey|api_key|authorization|token|secret/i;
const ENV_BY_PROVIDER = { venice: 'VENICE_API_KEY', openrouter: 'OPENROUTER_API_KEY', zai: 'ZHIPU_API_KEY', deepseek: 'DEEPSEEK_API_KEY', moonshotai: 'MOONSHOT_API_KEY' };

export function loadProfile(name) {
  if (!PROFILE_NAMES.includes(name)) throw new Error(`profil inconnu : ${name} (attendus : ${PROFILE_NAMES.join(', ')})`);
  return JSON.parse(readFileSync(fileURLToPath(new URL(`../../profiles/${name}.json`, import.meta.url)), 'utf8'));
}

export const providerOf = (id) => String(id).split('/')[0];
export const envVarFor = (provider) => ENV_BY_PROVIDER[provider] ?? null;

export function modelsOf(profile) {
  const rows = ROLES.filter((r) => profile.roles?.[r]).map((r) => ({
    role: r, model: profile.roles[r].model, fallback: profile.roles[r].fallback, agents: profile.roles[r].agents ?? [],
  }));
  if (profile.title) rows.push({ role: 'title', model: profile.title.model, fallback: profile.title.fallback, agents: [] });
  return rows;
}

// Égalité exacte sur le reste après le premier `/` OU sur le dernier segment.
function listedId(id, list) {
  const s = String(id);
  const i = s.indexOf('/');
  const rest = i < 0 ? s : s.slice(i + 1);
  const last = s.slice(s.lastIndexOf('/') + 1);
  return list.find((x) => x === rest || x === last) ?? null;
}

function secretKeys(v, path = '') {
  if (v === null || typeof v !== 'object') return [];
  return Object.entries(v).flatMap(([k, x]) => [...(SECRET_KEY_RE.test(k) ? [`${path}${k}`] : []), ...secretKeys(x, `${path}${k}.`)]);
}

const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const isStr = (s) => typeof s === 'string' && s.length > 0;

export function validateProfile(profile, { distAgents = [], gsdReference = [], name } = {}) {
  const e = [];
  if (profile === null || typeof profile !== 'object') return ['profil : objet attendu'];
  for (const k of Object.keys(profile)) if (!TOP_KEYS.includes(k)) e.push(`clé de premier niveau hors schéma : ${k}`);
  for (const k of TOP_KEYS) if (!(k in profile)) e.push(`clé de premier niveau absente : ${k}`);
  if (name && profile.profile !== name) e.push(`profile (${profile.profile}) différent du nom du fichier (${name})`);
  if (!PROFILE_NAMES.includes(profile.profile)) e.push(`profile inconnu : ${profile.profile}`);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(profile.released ?? '')) e.push(`released : date AAAA-MM-JJ attendue (${profile.released})`);

  for (const v of Array.isArray(profile.env) ? profile.env : []) if (!ADMITTED_ENV.includes(v)) e.push(`env : ${v} n'est pas l'une des cinq variables admises`);
  if (!Array.isArray(profile.env)) e.push('env : tableau attendu');

  const known = new Set([...distAgents, ...gsdReference]);
  const optionIds = Object.values(profile.optional ?? {}).map((o) => o?.model).filter(isStr);
  const slots = []; // { where, id }
  const seenAgents = new Map();
  for (const r of ROLES) {
    const role = profile.roles?.[r];
    if (!role) { e.push(`rôle absent : ${r}`); continue; }
    for (const k of Object.keys(role)) if (!ROLE_KEYS.includes(k)) e.push(`${r} : clé hors schéma ${k}`);
    if (!isStr(role.model)) e.push(`${r} : model absent ou vide`);
    if (!isStr(role.fallback)) e.push(`${r} : fallback absent ou vide`);
    if (typeof role.uncensored !== 'boolean') e.push(`${r} : uncensored booléen attendu`);
    const orchVenice = profile.profile === 'venice' && r === 'orchestrator';
    if (role.uncensored === true && !orchVenice) e.push(`${r} : uncensored=true n'est admis que pour l'orchestrateur venice`);
    if (role.uncensored === true && role.gate !== 'R12') e.push(`${r} : uncensored=true exige gate "R12"`);
    if (role.uncensored !== true && 'gate' in role) e.push(`${r} : gate sans uncensored=true`);
    if (orchVenice && role.uncensored !== true) e.push(`${r} : l'orchestrateur venice doit être uncensored=true (OC-D-07)`);
    if (!Array.isArray(role.agents) || role.agents.length === 0) e.push(`${r} : agents attendus`);
    for (const a of Array.isArray(role.agents) ? role.agents : []) {
      if (!known.has(a)) e.push(`${r} : agent inconnu ${a} (absent de dist/agents/ et de la table gsd-*)`);
      if (CODING_GSD.includes(a)) e.push(`${r} : ${a} (gsd-* de codage) ne doit pas avoir d'entrée`);
      if (seenAgents.has(a)) e.push(`${r} : agent ${a} déjà listé dans ${seenAgents.get(a)}`);
      seenAgents.set(a, r);
    }
    slots.push({ where: r, id: role.model }, { where: r, id: role.fallback });
  }
  for (const k of Object.keys(profile.roles ?? {})) if (!ROLES.includes(k)) e.push(`rôle hors schéma : ${k}`);
  if (!profile.title || !isStr(profile.title.model) || !isStr(profile.title.fallback)) e.push('title : model et fallback attendus');
  else slots.push({ where: 'title', id: profile.title.model }, { where: 'title', id: profile.title.fallback });

  for (const { where, id } of slots) {
    if (!isStr(id)) continue;
    const bad = listedId(id, EXCLUDED_IDS);
    if (bad) e.push(`${where} : ${id} est un id exclu (${bad})`);
    const gone = listedId(id, RETIRED_IDS);
    if (gone) e.push(`${where} : ${id} est un id retiré du catalogue (${gone})`);
    if (optionIds.includes(id)) e.push(`${where} : ${id} est l'option non censurée, hors rôles (opt-in)`);
  }
  for (const j of ['model', 'fallback']) {
    const id = profile.roles?.judge?.[j];
    if (isStr(id) && UNCENSORED_RE.test(id)) e.push(`judge : ${id} (${j}) contient uncensored, abliterat ou heretic`);
  }
  for (const id of optionIds) if (profile.profile !== 'venice') e.push(`optional : ${id} n'est admis que dans venice`);

  // providers (P92-D-12)
  const prov = profile.providers;
  if (prov === null || typeof prov !== 'object' || Array.isArray(prov)) e.push('providers : objet attendu');
  else {
    for (const k of secretKeys(prov)) e.push(`providers : clé de type secret interdite (${k})`);
    const pin = (p) => ({ body: { provider: { order: [p], allow_fallbacks: false, data_collection: 'deny' } } });
    if (profile.profile === 'venice') {
      if (!same(prov, { venice: { body: { venice_parameters: { include_venice_system_prompt: false } } } })) e.push('providers : le fragment venice doit être {venice:{body:{venice_parameters:{include_venice_system_prompt:false}}}}');
    } else if (profile.profile === 'direct') {
      if (!same(prov, {})) e.push('providers : direct doit valoir {}');
    } else if (profile.profile === 'openrouter') {
      const want = {};
      for (const { id } of slots) {
        if (!isStr(id) || providerOf(id) !== 'openrouter') continue;
        const rest = id.slice('openrouter/'.length);
        if (rest.startsWith('z-ai/')) want[rest] = pin('z-ai');
        else if (rest.startsWith('deepseek/')) want[rest] = pin('deepseek');
      }
      const have = prov.openrouter?.models ?? {};
      if (!same(Object.keys(prov), ['openrouter']) || !same(Object.keys(prov.openrouter ?? {}), ['models'])) e.push('providers : openrouter ne porte que { models }');
      for (const id of Object.keys(want)) if (!same(have[id], want[id])) e.push(`providers : ${id} doit être épinglé (order, allow_fallbacks:false, data_collection:deny)`);
      for (const id of Object.keys(have)) if (!(id in want)) e.push(`providers : ${id} ne doit pas être épinglé`);
    }
  }
  return e;
}
