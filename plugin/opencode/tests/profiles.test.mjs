// profiles.test.mjs — OCED-23 (92-02, P92-D-09) : les trois profils de modèles sont de la donnée pure, conformes à la
// table de P92-D-09, et validateProfile rougit sur chaque règle (juges, exclus/retirés, option, agents, env, providers).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  PROFILE_NAMES, ADMITTED_ENV, EXCLUDED_IDS, RETIRED_IDS,
  loadProfile, validateProfile, modelsOf, providerOf, envVarFor,
} from '../tools/lib/profiles.mjs';

const MODULE = fileURLToPath(new URL('..', import.meta.url));
const distAgents = readdirSync(`${MODULE}dist/agents`).filter((f) => f.endsWith('.md')).map((f) => f.slice(0, -3));
const GSD_REFERENCE = [
  'gsd-plan-checker', 'gsd-verifier', 'gsd-code-reviewer', 'gsd-security-auditor', 'gsd-nyquist-auditor',
  'gsd-phase-researcher', 'gsd-pattern-mapper', 'gsd-codebase-mapper', 'gsd-assumptions-analyzer',
  'gsd-advisor-researcher', 'gsd-project-researcher', 'gsd-doc-classifier', 'gsd-doc-verifier',
];
const CODING_GSD = ['gsd-executor', 'gsd-planner', 'gsd-debugger', 'gsd-code-fixer'];
const opts = { distAgents, gsdReference: GSD_REFERENCE };
const clone = (o) => JSON.parse(JSON.stringify(o));
const errs = (p) => validateProfile(p, opts);

const AGENTS = {
  orchestrator: ['vibeflow', 'vibeflow-conductor'],
  coder: ['vf-coder', 'vf-crafter', 'skill-creator'],
  judge: ['vf-reviewer', 'vf-auditer', 'vf-design-judge', 'vibeflow-validator', 'gsd-plan-checker', 'gsd-verifier',
    'gsd-code-reviewer', 'gsd-security-auditor', 'gsd-nyquist-auditor'],
  worker: ['gsd-phase-researcher', 'gsd-pattern-mapper', 'gsd-codebase-mapper', 'gsd-assumptions-analyzer',
    'gsd-advisor-researcher', 'gsd-project-researcher', 'gsd-doc-classifier', 'gsd-doc-verifier'],
};
// Table de P92-D-09, recopiée littéralement : [modèle, repli].
const TABLE = {
  venice: {
    orchestrator: ['venice/glm-5-3-flash-uncensored', 'venice/z-ai-glm-5-3'],
    coder: ['venice/z-ai-glm-5-3', 'venice/deepseek-v4-1-flash-1017'],
    judge: ['venice/deepseek-v4-pro-0813', 'venice/z-ai-glm-5-3'],
    worker: ['venice/deepseek-v4-1-flash-1017', 'venice/z-ai-glm-5-3-flash'],
    title: ['venice/mistral-small-3-2-24b-instruct', 'venice/openai-gpt-oss-120b'],
  },
  openrouter: {
    orchestrator: ['openrouter/z-ai/glm-5.3', 'openrouter/moonshotai/kimi-k3'],
    coder: ['openrouter/z-ai/glm-5.3', 'openrouter/deepseek/deepseek-v4.1-flash-1017'],
    judge: ['openrouter/deepseek/deepseek-v4-pro-0813', 'openrouter/z-ai/glm-5.3'],
    worker: ['openrouter/deepseek/deepseek-v4.1-flash-1017', 'openrouter/z-ai/glm-5.3-flash'],
    title: ['openrouter/openai/gpt-oss-120b', 'openrouter/z-ai/glm-5.3-flash'],
  },
  direct: {
    orchestrator: ['zai/glm-5.3', 'moonshotai/kimi-k3'],
    coder: ['zai/glm-5.3', 'deepseek/deepseek-flash'],
    judge: ['deepseek/deepseek-v4-pro', 'zai/glm-5.3'],
    worker: ['deepseek/deepseek-flash', 'zai/glm-5.3-flash'],
    title: ['deepseek/deepseek-flash', 'zai/glm-5.3-flash'],
  },
};
const ENV = { venice: ['VENICE_API_KEY'], openrouter: ['OPENROUTER_API_KEY'], direct: ['ZHIPU_API_KEY', 'DEEPSEEK_API_KEY', 'MOONSHOT_API_KEY'] };
const pin = (p) => ({ order: [p], allow_fallbacks: false, data_collection: 'deny' });

test('FORME : trois profils, nom = fichier, released, LF, clés de premier niveau du schéma', () => {
  assert.deepEqual([...PROFILE_NAMES], ['venice', 'openrouter', 'direct']);
  for (const n of PROFILE_NAMES) {
    const raw = readFileSync(`${MODULE}profiles/${n}.json`, 'utf8');
    assert.ok(!raw.includes('\r'), `${n} : CRLF`);
    assert.ok(raw.endsWith('}\n'), `${n} : \\n final`);
    const p = JSON.parse(raw);
    assert.equal(p.profile, n);
    assert.equal(p.released, '2026-12-03');
    assert.deepEqual(Object.keys(p).sort(), ['env', 'optional', 'profile', 'providers', 'released', 'roles', 'title'].sort());
    assert.deepEqual(loadProfile(n), p);
  }
  assert.throws(() => loadProfile('inconnu'), /inconnu/);
  assert.throws(() => loadProfile('../venice'), /../);
});

test('TABLE : modèle et repli de chaque rôle et du titre égalent la table de P92-D-09', () => {
  for (const n of PROFILE_NAMES) {
    const p = loadProfile(n);
    for (const r of ['orchestrator', 'coder', 'judge', 'worker']) {
      assert.deepEqual([p.roles[r].model, p.roles[r].fallback], TABLE[n][r], `${n}.${r}`);
    }
    assert.deepEqual([p.title.model, p.title.fallback], TABLE[n].title, `${n}.title`);
  }
  assert.deepEqual(loadProfile('venice').optional, { uncensored_worker: { model: 'venice/deepseek-v4-1-flash-1017-uncensored' } });
  assert.deepEqual(loadProfile('openrouter').optional, {});
  assert.deepEqual(loadProfile('direct').optional, {});
});

test('DEFAUT : orchestrateur venice = glm-5-3-flash-uncensored, repli exact, gate R12 ; ailleurs uncensored=false sans gate', () => {
  const v = loadProfile('venice').roles.orchestrator;
  assert.equal(v.model, 'venice/glm-5-3-flash-uncensored');
  assert.equal(v.fallback, 'venice/z-ai-glm-5-3');
  assert.equal(v.uncensored, true);
  assert.equal(v.gate, 'R12');
  for (const n of PROFILE_NAMES) {
    for (const r of ['orchestrator', 'coder', 'judge', 'worker']) {
      if (n === 'venice' && r === 'orchestrator') continue;
      assert.equal(loadProfile(n).roles[r].uncensored, false, `${n}.${r}`);
      assert.ok(!('gate' in loadProfile(n).roles[r]), `${n}.${r} gate`);
    }
  }
});

test('JUGES : aucun id de juge (modèle ou repli) ne contient uncensored, abliterat ni heretic', () => {
  for (const n of PROFILE_NAMES) {
    const j = loadProfile(n).roles.judge;
    for (const id of [j.model, j.fallback]) assert.doesNotMatch(id, /uncensored|abliterat|heretic/i, `${n} : ${id}`);
  }
});

test('JUGES (mutants) : un modèle ou un repli non censuré en juge rend une erreur nommée', () => {
  for (const bad of ['venice/deepseek-v4-1-flash-1017-uncensored', 'venice/x-Abliterated-y', 'venice/some-heretic-model']) {
    for (const field of ['model', 'fallback']) {
      const p = clone(loadProfile('venice'));
      p.roles.judge[field] = bad;
      const e = errs(p);
      assert.ok(e.some((m) => m.includes('judge') && m.includes(bad)), `${field}=${bad} : ${JSON.stringify(e)}`);
    }
  }
  assert.deepEqual(errs(loadProfile('venice')), []);
});

test('EXCLUS ET RETIRES : un id exclu ou retiré, muté, rend une erreur ; les ids à préfixe commun restent valides', () => {
  assert.deepEqual([...EXCLUDED_IDS].sort(), ['abliteration-abliterated-model-large-v2', 'llama-3.3-70b', 'venice-uncensored-1-2']);
  assert.deepEqual([...RETIRED_IDS].sort(), ['deepseek-v4-1-flash', 'deepseek-v4-flash-0731']);
  for (const bad of ['venice/venice-uncensored-1-2', 'openrouter/meta-llama/llama-3.3-70b', 'venice/abliteration-abliterated-model-large-v2',
    'venice/deepseek-v4-flash-0731', 'venice/deepseek-v4-1-flash']) {
    const p = clone(loadProfile('venice'));
    p.roles.worker.fallback = bad;
    const e = errs(p);
    assert.ok(e.some((m) => m.includes(bad)), `${bad} : ${JSON.stringify(e)}`);
  }
  // piège du préfixe : valides, jamais signalés
  const p = clone(loadProfile('venice'));
  p.roles.worker.model = 'venice/deepseek-v4-1-flash-1017';
  p.roles.worker.fallback = 'venice/deepseek-v4-flash-0731-b';
  assert.deepEqual(errs(p), []);
  for (const n of PROFILE_NAMES) assert.deepEqual(errs(loadProfile(n)), [], n);
  const t = clone(loadProfile('venice'));
  t.title.model = 'venice/venice-uncensored-1-2';
  assert.ok(errs(t).some((m) => m.includes('title')));
});

test('OPTION : l\'option non censurée dans un rôle rend une erreur', () => {
  const opt = 'venice/deepseek-v4-1-flash-1017-uncensored';
  for (const r of ['coder', 'worker', 'orchestrator']) {
    const p = clone(loadProfile('venice'));
    p.roles[r].fallback = opt;
    assert.ok(errs(p).some((m) => m.includes(opt) && m.includes(r)), r);
  }
  const t = clone(loadProfile('venice'));
  t.title.fallback = opt;
  assert.ok(errs(t).some((m) => m.includes(opt)));
});

test('AGENTS : liste rôle → agents de P92-D-09, existants (dist/agents ou table gsd-*), aucun gsd-* de codage', () => {
  for (const n of PROFILE_NAMES) {
    const p = loadProfile(n);
    for (const r of Object.keys(AGENTS)) assert.deepEqual(p.roles[r].agents, AGENTS[r], `${n}.${r}`);
    const all = Object.values(p.roles).flatMap((r) => r.agents);
    for (const a of all) assert.ok(distAgents.includes(a) || GSD_REFERENCE.includes(a), `${n} : ${a} inconnu`);
    for (const c of CODING_GSD) assert.ok(!all.includes(c), `${n} : ${c} ne doit pas avoir d'entrée`);
    assert.equal(new Set(all).size, all.length, `${n} : agent en double`);
  }
});

test('AGENTS (mutants) : un id inconnu ou un gsd-* de codage rend une erreur', () => {
  const a = clone(loadProfile('venice'));
  a.roles.coder.agents.push('vf-inexistant');
  assert.ok(errs(a).some((m) => m.includes('vf-inexistant') && m.includes('coder')));
  const b = clone(loadProfile('venice'));
  b.roles.coder.agents.push('gsd-executor');
  assert.ok(errs(b).some((m) => m.includes('gsd-executor')));
  const c = clone(loadProfile('venice'));
  c.roles.worker.agents = c.roles.worker.agents.filter((x) => x !== 'gsd-doc-verifier').concat(['gsd-doc-verifier-v2']);
  assert.ok(errs(c).some((m) => m.includes('gsd-doc-verifier-v2')));
});

test('ENV : variables par profil, et un nom hors des cinq admis rend une erreur', () => {
  assert.deepEqual([...ADMITTED_ENV].sort(), ['DEEPSEEK_API_KEY', 'MOONSHOT_API_KEY', 'OPENROUTER_API_KEY', 'VENICE_API_KEY', 'ZHIPU_API_KEY']);
  for (const n of PROFILE_NAMES) assert.deepEqual(loadProfile(n).env, ENV[n], n);
  for (const bad of ['OPENAI_API_KEY', 'venice_api_key', 'VENICE_API_KEY_2']) {
    const p = clone(loadProfile('venice'));
    p.env.push(bad);
    assert.ok(errs(p).some((m) => m.includes(bad)), bad);
  }
});

test('PROVIDERS : fragments de P92-D-12 (venice, direct, openrouter épinglé z-ai et deepseek seulement)', () => {
  assert.deepEqual(loadProfile('venice').providers, { venice: { body: { venice_parameters: { include_venice_system_prompt: false } } } });
  assert.deepEqual(loadProfile('direct').providers, {});
  const or = loadProfile('openrouter').providers;
  assert.deepEqual(Object.keys(or), ['openrouter']);
  const models = or.openrouter.models;
  const used = new Set(modelsOf(loadProfile('openrouter')).flatMap((m) => [m.model, m.fallback]).map((id) => id.slice('openrouter/'.length)));
  const expected = {};
  for (const id of used) {
    if (id.startsWith('z-ai/')) expected[id] = { body: { provider: pin('z-ai') } };
    if (id.startsWith('deepseek/')) expected[id] = { body: { provider: pin('deepseek') } };
  }
  assert.deepEqual(models, expected);
  assert.ok(!('moonshotai/kimi-k3' in models) && !('openai/gpt-oss-120b' in models));
  for (const n of PROFILE_NAMES) assert.doesNotMatch(readFileSync(`${MODULE}profiles/${n}.json`, 'utf8'), /apiKey/);
});

test('PROVIDERS (mutants) : clé de type secret à toute profondeur, épinglage manquant ou en trop', () => {
  for (const key of ['apiKey', 'api_key', 'Authorization', 'token', 'SECRET']) {
    const p = clone(loadProfile('venice'));
    p.providers.venice.body.venice_parameters[key] = 'x';
    assert.ok(errs(p).some((m) => m.includes(key)), key);
  }
  const miss = clone(loadProfile('openrouter'));
  delete miss.providers.openrouter.models['z-ai/glm-5.3'];
  assert.ok(errs(miss).some((m) => m.includes('z-ai/glm-5.3')));
  const extra = clone(loadProfile('openrouter'));
  extra.providers.openrouter.models['moonshotai/kimi-k3'] = { body: { provider: pin('moonshotai') } };
  assert.ok(errs(extra).some((m) => m.includes('moonshotai/kimi-k3')));
  const wrong = clone(loadProfile('openrouter'));
  wrong.providers.openrouter.models['z-ai/glm-5.3'].body.provider.allow_fallbacks = true;
  assert.ok(errs(wrong).some((m) => m.includes('z-ai/glm-5.3')));
  const dir = clone(loadProfile('direct'));
  dir.providers = { zai: {} };
  assert.ok(errs(dir).some((m) => m.includes('providers')));
});

test('SCHEMA : clé de premier niveau hors schéma, rôle manquant, uncensored/gate incohérents', () => {
  const a = clone(loadProfile('venice')); a.extra = 1;
  assert.ok(errs(a).some((m) => m.includes('extra')));
  const b = clone(loadProfile('venice')); delete b.roles.judge;
  assert.ok(errs(b).some((m) => m.includes('judge')));
  const c = clone(loadProfile('venice')); c.roles.coder.uncensored = true;
  assert.ok(errs(c).some((m) => m.includes('coder')));
  const d = clone(loadProfile('venice')); delete d.roles.orchestrator.gate;
  assert.ok(errs(d).some((m) => m.includes('orchestrator')));
  const e = clone(loadProfile('venice')); e.roles.coder.fallback = '';
  assert.ok(errs(e).some((m) => m.includes('coder')));
});

test('API : providerOf, envVarFor, modelsOf', () => {
  assert.equal(providerOf('openrouter/z-ai/glm-5.3'), 'openrouter');
  assert.equal(providerOf('venice/z-ai-glm-5-3'), 'venice');
  assert.equal(providerOf('zai/glm-5.3'), 'zai');
  assert.deepEqual(
    ['venice', 'openrouter', 'zai', 'deepseek', 'moonshotai', 'opencode'].map(envVarFor),
    ['VENICE_API_KEY', 'OPENROUTER_API_KEY', 'ZHIPU_API_KEY', 'DEEPSEEK_API_KEY', 'MOONSHOT_API_KEY', null],
  );
  const m = modelsOf(loadProfile('venice'));
  assert.deepEqual(m.map((x) => x.role), ['orchestrator', 'coder', 'judge', 'worker', 'title']);
  assert.deepEqual(m[0].agents, AGENTS.orchestrator);
});
