// vf-config.test.mjs — écrivain de configuration tools/vf-config.mjs (92-05, cas M1 à M15, K1-K2, S1, C1, A1).
// Aucun OpenCode requis : --known-agents et --opencode <bouchon> remplacent la découverte réelle.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import {
  mkdtempSync, copyFileSync, readFileSync, writeFileSync, existsSync, symlinkSync, lstatSync, statSync, chmodSync, mkdirSync, readdirSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseJsonc } from '../tools/lib/jsonc.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const TOOL = join(HERE, '..', 'tools', 'vf-config.mjs');
const FX = join(HERE, 'fixtures', 'vf-config');
const KNOWN = join(FX, 'known-agents.json');
const PROFILES = join(HERE, '..', 'profiles');

const tmp = () => mkdtempSync(join(tmpdir(), 'vfc-'));
function fixture(name, dir = tmp(), as = name) { const p = join(dir, as); copyFileSync(join(FX, name), p); return p; }
function run(args, { cwd = tmp(), env = {}, input } = {}) {
  const e = { ...process.env, ...env };
  for (const k of Object.keys(e)) if (e[k] === undefined) delete e[k];
  const r = spawnSync(process.execPath, [TOOL, ...args], { cwd, env: e, encoding: 'utf8', input, timeout: 60000 });
  return { rc: r.status, out: r.stdout, err: r.stderr };
}
const read = (p) => readFileSync(p, 'utf8');
const val = (p) => parseJsonc(read(p)).value;
const profile = (n) => JSON.parse(read(join(PROFILES, `${n}.json`)));
const knownIds = () => new Set([...JSON.parse(read(KNOWN))]);

function leafMap(v, path = [], out = new Map()) {
  if (v !== null && typeof v === 'object' && !Array.isArray(v)) { for (const [k, x] of Object.entries(v)) leafMap(x, [...path, k], out); }
  else out.set(path.join('\u0001'), JSON.stringify(v));
  return out;
}
function changedLeaves(before, after) {
  const a = leafMap(before);
  const b = leafMap(after);
  const keys = new Set([...a.keys(), ...b.keys()]);
  return new Set([...keys].filter((k) => a.get(k) !== b.get(k)).map((k) => k.split('\u0001').join('.')));
}
function expectedModelPaths(name, { fallbackRoles = null } = {}) {
  const p = profile(name);
  const known = knownIds();
  const s = new Set();
  for (const role of ['orchestrator', 'coder', 'judge', 'worker']) {
    if (fallbackRoles && !fallbackRoles.includes(role)) continue;
    for (const a of p.roles[role].agents) if (known.has(a)) s.add(`agents.${a}.model`);
  }
  if (!fallbackRoles || fallbackRoles.includes('title')) s.add('agents.title.model');
  return s;
}

test('M1 : models venice écrit les ids connus et agents.title.model, liste les non écrits, aucun fantôme', () => {
  const f = fixture('commented.jsonc');
  const r = run(['models', 'venice', '--file', f, '--known-agents', KNOWN]);
  assert.equal(r.rc, 0, r.err);
  const v = val(f);
  assert.equal(v.agents['vf-coder'].model, 'venice/z-ai-glm-5-3');
  assert.equal(v.agents.title.model, 'venice/mistral-small-3-2-24b-instruct');
  assert.equal(v.agents.vibeflow.model, 'venice/glm-5-3-flash-uncensored');
  for (const id of ['gsd-verifier', 'gsd-phase-researcher', 'gsd-code-reviewer']) {
    assert.match(r.out, new RegExp(`NON ÉCRIT ${id} \\(agent inconnu, source : known-agents\\)`));
    assert.equal(v.agents[id], undefined);
  }
  assert.match(r.out, /agents connus : source=known-agents/);
  const unknown = Object.keys(v.agents).filter((k) => !knownIds().has(k));
  assert.deepEqual(unknown, []);
});

test('M2 : seuls les chemins feuilles attendus diffèrent, l\'entrée V1 voisine est inchangée', () => {
  const f = fixture('commented.jsonc');
  const before = val(f);
  assert.equal(run(['models', 'venice', '--file', f, '--known-agents', KNOWN]).rc, 0);
  const after = val(f);
  const changed = changedLeaves(before, after);
  assert.deepEqual([...changed].sort(), [...expectedModelPaths('venice')].sort());
  assert.deepEqual(after.agent, before.agent);
  assert.deepEqual(after.provider, before.provider);
  assert.equal(after.providers, undefined);
});

test('M3 : une seconde exécution laisse le fichier et le registre identiques et le dit', () => {
  const f = fixture('commented.jsonc');
  assert.equal(run(['models', 'venice', '--file', f, '--known-agents', KNOWN]).rc, 0);
  const t1 = read(f);
  const reg1 = read(`${f}.vf-undo.json`);
  const r = run(['models', 'venice', '--file', f, '--known-agents', KNOWN]);
  assert.equal(r.rc, 0);
  assert.equal(read(f), t1);
  assert.equal(read(`${f}.vf-undo.json`), reg1);
  assert.match(r.out, /aucun changement/);
});

test('M4 : --undo restaure la valeur, retire les clés absentes, garde les commentaires, supprime le registre', () => {
  const f = fixture('commented.jsonc');
  const original = read(f);
  assert.equal(run(['models', 'venice', '--file', f, '--known-agents', KNOWN]).rc, 0);
  const r = run(['models', '--undo', '--file', f]);
  assert.equal(r.rc, 0, r.err);
  assert.deepEqual(val(f), parseJsonc(original).value);
  assert.equal(existsSync(`${f}.vf-undo.json`), false);
  for (const line of original.split('\n').filter((l) => /\/\/|\/\*/.test(l))) assert.ok(read(f).includes(line.trim()), line);
});

test('M4 : quand toutes les clés existaient déjà, --undo rend le fichier identique octet pour octet', () => {
  const f = fixture('commented.jsonc');
  assert.equal(run(['models', 'venice', '--file', f, '--known-agents', KNOWN]).rc, 0);
  const g = join(dirname(f), 'g.jsonc');
  copyFileSync(f, g);
  const original = read(g);
  assert.equal(run(['models', 'openrouter', '--file', g, '--known-agents', KNOWN]).rc, 0);
  assert.notEqual(read(g), original);
  assert.equal(run(['models', '--undo', '--file', g]).rc, 0);
  assert.equal(read(g), original);
});

test('M5 : venice puis openrouter puis --undo : état d\'avant la première écriture', () => {
  const f = fixture('commented.jsonc');
  const before = val(f);
  assert.equal(run(['models', 'venice', '--file', f, '--known-agents', KNOWN]).rc, 0);
  assert.equal(run(['models', 'openrouter', '--file', f, '--known-agents', KNOWN]).rc, 0);
  assert.equal(val(f).agents['vf-coder'].model, 'openrouter/z-ai/glm-5.3');
  const reg = JSON.parse(read(`${f}.vf-undo.json`));
  const coder = reg.entries.filter((e) => e.path.join('.') === 'agents.vf-coder.model');
  assert.equal(coder.length, 1);
  assert.equal(coder[0].previous, 'anthropic/ancien-modele');
  assert.equal(run(['models', '--undo', '--file', f]).rc, 0);
  assert.deepEqual(val(f), before);
});

test('M6 : --dry-run imprime les lignes - et + et n\'écrit rien', () => {
  const f = fixture('commented.jsonc');
  const original = read(f);
  const r = run(['models', 'venice', '--file', f, '--known-agents', KNOWN, '--dry-run']);
  assert.equal(r.rc, 0, r.err);
  assert.match(r.out, /^\d+: - .*anthropic\/ancien-modele/m);
  assert.match(r.out, /^\d+: \+ .*"vf-coder".*venice\/z-ai-glm-5-3/m);
  assert.equal(read(f), original);
  assert.equal(existsSync(`${f}.vf-undo.json`), false);
});

test('M7 : --set écrit un seul chemin ; agent inconnu -> 1 sans écriture ; id invalide -> 64', () => {
  const f = fixture('commented.jsonc');
  const before = val(f);
  assert.equal(run(['models', '--set', 'vf-coder=venice/z-ai-glm-5-3', '--file', f, '--known-agents', KNOWN]).rc, 0);
  assert.deepEqual([...changedLeaves(before, val(f))], ['agents.vf-coder.model']);
  const text = read(f);
  const g = run(['models', '--set', 'ghost-agent=venice/x', '--file', f, '--known-agents', KNOWN]);
  assert.equal(g.rc, 1);
  assert.match(g.err, /ghost-agent/);
  assert.equal(read(f), text);
  assert.equal(run(['models', '--set', 'vf-coder=pas-un-id', '--file', f, '--known-agents', KNOWN]).rc, 64);
  assert.equal(run(['models', '--set', 'vf coder=venice/x', '--file', f, '--known-agents', KNOWN]).rc, 64);
  assert.equal(read(f), text);
});

test('M8 : --fallback orchestrator n\'écrit que le repli de ce rôle', () => {
  const f = fixture('commented.jsonc');
  const before = val(f);
  const r = run(['models', 'venice', '--fallback', 'orchestrator', '--file', f, '--known-agents', KNOWN]);
  assert.equal(r.rc, 0, r.err);
  const after = val(f);
  assert.deepEqual([...changedLeaves(before, after)].sort(), [...expectedModelPaths('venice', { fallbackRoles: ['orchestrator'] })].sort().filter((p) => p !== 'agents.title.model'));
  assert.equal(after.agents.vibeflow.model, 'venice/z-ai-glm-5-3');
  assert.equal(after.agents['vibeflow-conductor'].model, 'venice/z-ai-glm-5-3');
  assert.equal(run(['models', 'venice', '--fallback', 'inconnu', '--file', f, '--known-agents', KNOWN]).rc, 64);
});

test('M9 : --with-providers pose le fragment providers, jamais sans l\'option', () => {
  const f = fixture('commented.jsonc');
  assert.equal(run(['models', 'openrouter', '--file', f, '--known-agents', KNOWN]).rc, 0);
  assert.equal(val(f).providers, undefined);
  const r = run(['models', 'openrouter', '--with-providers', '--file', f, '--known-agents', KNOWN]);
  assert.equal(r.rc, 0, r.err);
  assert.deepEqual(val(f).providers.openrouter.models['z-ai/glm-5.3'].body.provider, { order: ['z-ai'], allow_fallbacks: false, data_collection: 'deny' });
  assert.deepEqual(val(f).providers.openrouter.models['deepseek/deepseek-v4.1-flash-1017'].body.provider.order, ['deepseek']);
  assert.equal(run(['models', '--undo', '--file', f]).rc, 0);
  assert.equal(val(f).providers, undefined);
  const g = fixture('commented.jsonc');
  const d = run(['models', 'direct', '--with-providers', '--file', g, '--known-agents', KNOWN]);
  assert.equal(d.rc, 0, d.err);
  assert.match(d.out, /aucun fragment/);
});

test('M10 : depth pose 2 si absent ou < 2, laisse >= 2, et s\'annule', () => {
  const dir = tmp();
  const a = fixture('empty-agents.jsonc', dir);
  assert.equal(run(['depth', '--file', a]).rc, 0);
  assert.equal(val(a).experimental.subagent_depth, 2);
  const b = join(dir, 'b.json');
  writeFileSync(b, '{ "experimental": { "subagent_depth": 1 } }\n');
  assert.equal(run(['depth', '--file', b]).rc, 0);
  assert.equal(val(b).experimental.subagent_depth, 2);
  const c = join(dir, 'c.json');
  writeFileSync(c, '{ "experimental": { "subagent_depth": 3 } }\n');
  const r = run(['depth', '--file', c]);
  assert.equal(r.rc, 0);
  assert.match(r.out, /déjà ≥ 2/);
  assert.equal(read(c), '{ "experimental": { "subagent_depth": 3 } }\n');
  assert.equal(existsSync(`${c}.vf-undo.json`), false);
  assert.equal(run(['depth', '--undo', '--file', b]).rc, 0);
  assert.equal(val(b).experimental.subagent_depth, 1);
  const d = fixture('commented.jsonc');
  assert.equal(run(['models', 'venice', '--file', d, '--known-agents', KNOWN]).rc, 0);
  assert.equal(run(['depth', '--file', d]).rc, 0);
  assert.equal(val(d).experimental.subagent_depth, 2);
  assert.ok(JSON.parse(read(`${d}.vf-undo.json`)).entries.some((e) => e.path.join('.') === 'experimental.subagent_depth'));
  assert.equal(run(['depth', '--file', d]).out.includes('déjà'), true);
});

test('M11 : fichier invalide ou agents non objet -> 2, sans écriture ni registre', () => {
  for (const name of ['invalid.jsonc', 'agents-not-object.json']) {
    const f = fixture(name);
    const original = read(f);
    const r = run(['models', 'venice', '--file', f, '--known-agents', KNOWN]);
    assert.equal(r.rc, 2, `${name} : ${r.err}`);
    assert.equal(read(f), original);
    assert.equal(existsSync(`${f}.vf-undo.json`), false);
  }
});

test('M12 : agents vide et dernier membre suivi d\'un commentaire // reçoivent l\'insertion sans perte', () => {
  const a = fixture('empty-agents.jsonc');
  assert.equal(run(['models', 'venice', '--file', a, '--known-agents', KNOWN]).rc, 0);
  assert.ok(read(a).includes('// objet agents vide'));
  assert.equal(val(a).agents['vf-coder'].model, 'venice/z-ai-glm-5-3');
  assert.equal(val(a).theme, 'dark');
  const b = fixture('eol-comment.jsonc');
  assert.equal(run(['models', 'venice', '--file', b, '--known-agents', KNOWN]).rc, 0);
  assert.ok(read(b).includes('// dernier membre, sans virgule, avec commentaire'));
  assert.equal(val(b).agents['vf-reviewer'].temperature, 0.2);
  assert.equal(val(b).agents['vf-reviewer'].model, 'venice/deepseek-v4-pro-0813');
  assert.equal(run(['models', '--undo', '--file', b]).rc, 0);
  assert.deepEqual(val(b), parseJsonc(read(join(FX, 'eol-comment.jsonc'))).value);
});

test('M13 : écriture atomique, mode conservé, lien symbolique suivi', () => {
  const dir = tmp();
  const f = fixture('commented.jsonc', dir);
  chmodSync(f, 0o600);
  assert.equal(run(['models', 'venice', '--file', f, '--known-agents', KNOWN]).rc, 0);
  assert.equal(statSync(f).mode & 0o777, 0o600);
  assert.deepEqual(readdirSync(dir).filter((n) => n.includes('vf-tmp')), []);
  assert.equal(statSync(`${f}.vf-undo.json`).mode & 0o777, 0o600);
  const realDir = tmp();
  const real = fixture('commented.jsonc', realDir);
  const link = join(tmp(), 'opencode.jsonc');
  symlinkSync(real, link);
  assert.equal(run(['models', 'venice', '--file', link, '--known-agents', KNOWN]).rc, 0);
  assert.equal(lstatSync(link).isSymbolicLink(), true);
  assert.equal(val(real).agents['vf-coder'].model, 'venice/z-ai-glm-5-3');
});

test('M14 : --project, --global, préférence .jsonc, auth.json et profil inconnu', () => {
  const cwd = tmp();
  assert.equal(run(['models', 'venice', '--project', '--known-agents', KNOWN], { cwd }).rc, 0);
  assert.equal(existsSync(join(cwd, 'opencode.json')), true);
  assert.equal(val(join(cwd, 'opencode.json')).agents['vf-coder'].model, 'venice/z-ai-glm-5-3');
  const cwd2 = tmp();
  fixture('commented.jsonc', cwd2, 'opencode.jsonc');
  assert.equal(run(['models', 'venice', '--project', '--known-agents', KNOWN], { cwd: cwd2 }).rc, 0);
  assert.equal(existsSync(join(cwd2, 'opencode.json')), false);
  assert.equal(val(join(cwd2, 'opencode.jsonc')).agents['vf-coder'].model, 'venice/z-ai-glm-5-3');

  const cfg = join(tmp(), 'cfg');
  assert.equal(run(['depth', '--global'], { env: { OPENCODE_CONFIG_DIR: cfg } }).rc, 0);
  assert.equal(val(join(cfg, 'opencode.json')).experimental.subagent_depth, 2);
  const xdg = tmp();
  mkdirSync(join(xdg, 'opencode'));
  fixture('commented.jsonc', join(xdg, 'opencode'), 'opencode.jsonc');
  assert.equal(run(['depth'], { env: { OPENCODE_CONFIG_DIR: undefined, XDG_CONFIG_HOME: xdg } }).rc, 0);
  assert.equal(val(join(xdg, 'opencode', 'opencode.jsonc')).experimental.subagent_depth, 2);
  const home = tmp();
  assert.equal(run(['depth'], { env: { OPENCODE_CONFIG_DIR: undefined, XDG_CONFIG_HOME: undefined, HOME: home } }).rc, 0);
  assert.equal(existsSync(join(home, '.config', 'opencode', 'opencode.json')), true);

  const f = join(tmp(), 'auth.json');
  assert.equal(run(['models', 'venice', '--file', f, '--known-agents', KNOWN]).rc, 64);
  assert.equal(existsSync(f), false);
  assert.equal(run(['models', 'inconnu', '--file', 'x.json']).rc, 64);
});

test('M15 : le registre ne contient aucun nom de type clé ; une valeur précédente porteuse de clé est refusée', () => {
  const f = fixture('commented.jsonc');
  assert.equal(run(['models', 'openrouter', '--with-providers', '--file', f, '--known-agents', KNOWN]).rc, 0);
  assert.doesNotMatch(read(`${f}.vf-undo.json`), /api[_-]?key|token|secret/i);
  const g = join(tmp(), 'g.json');
  writeFileSync(g, '{ "agents": { "vf-coder": { "model": { "apiKey": "{env:VENICE_API_KEY}" } } } }\n');
  const r = run(['models', 'venice', '--file', g, '--known-agents', KNOWN]);
  assert.equal(r.rc, 1);
  assert.equal(read(g), '{ "agents": { "vf-coder": { "model": { "apiKey": "{env:VENICE_API_KEY}" } } } }\n');
  assert.equal(existsSync(`${g}.vf-undo.json`), false);
});

test('usage : sous-commande absente ou inconnue, option inconnue, --set sans valeur -> 64', () => {
  assert.equal(run([]).rc, 64);
  assert.equal(run(['frobnicate']).rc, 64);
  assert.equal(run(['depth', '--bogus']).rc, 64);
  assert.equal(run(['models', 'venice', '--file']).rc, 64);
  assert.equal(run(['models', '--file', join(tmp(), 'x.json'), '--known-agents', KNOWN]).rc, 64);
});

test('--undo sans registre : rien à annuler, rc 0', () => {
  const f = fixture('commented.jsonc');
  const r = run(['models', '--undo', '--file', f]);
  assert.equal(r.rc, 0);
  assert.match(r.out, /rien à annuler/);
});

test('--undo d\'un fichier créé par l\'outil supprime ce fichier', () => {
  const cwd = tmp();
  assert.equal(run(['depth', '--project'], { cwd }).rc, 0);
  assert.equal(run(['depth', '--project', '--undo'], { cwd }).rc, 0);
  assert.equal(existsSync(join(cwd, 'opencode.json')), false);
  assert.equal(existsSync(join(cwd, 'opencode.json.vf-undo.json')), false);
});

test('F5 --project : le registre d\'annulation vit sous .opencode/, jamais à la racine du lab ; --undo le retrouve et le supprime', () => {
  const cwd = tmp();
  assert.equal(run(['depth', '--project'], { cwd }).rc, 0);
  assert.equal(existsSync(join(cwd, 'opencode.json.vf-undo.json')), false, 'rien à la racine du lab');
  assert.equal(existsSync(join(cwd, '.opencode', 'opencode.json.vf-undo.json')), true, 'registre sous .opencode/');
  assert.equal(statSync(join(cwd, '.opencode', 'opencode.json.vf-undo.json')).mode & 0o777, 0o600);
  assert.equal(run(['depth', '--project', '--undo'], { cwd }).rc, 0);
  assert.equal(existsSync(join(cwd, '.opencode', 'opencode.json.vf-undo.json')), false);
  assert.equal(existsSync(join(cwd, 'opencode.json')), false);
});

test('F5 --file garde le registre à côté de la cible (choix explicite de l\'appelant)', () => {
  const f = fixture('commented.jsonc');
  assert.equal(run(['depth', '--file', f]).rc, 0);
  assert.equal(existsSync(`${f}.vf-undo.json`), true);
});

test('--undo --dry-run imprime le diff et ne touche ni le fichier ni le registre', () => {
  const f = fixture('commented.jsonc');
  assert.equal(run(['models', 'venice', '--file', f, '--known-agents', KNOWN]).rc, 0);
  const t = read(f);
  const reg = read(`${f}.vf-undo.json`);
  const r = run(['models', '--undo', '--dry-run', '--file', f]);
  assert.equal(r.rc, 0);
  assert.match(r.out, /^\d+: - .*"vf-coder"/m);
  assert.equal(read(f), t);
  assert.equal(read(`${f}.vf-undo.json`), reg);
});

// ---------- découverte des agents connus (K1, K2), show (S1), preuve OCED-24 (C1), auth.json (A1) ----------
function stub(dir, body) {
  const p = join(dir, 'opencode-stub');
  writeFileSync(p, `#!${process.execPath}\nrequire('node:fs').appendFileSync(process.env.STUB_LOG, process.argv.slice(2).join(' ') + '\\n');\n${body}\n`);
  chmodSync(p, 0o755);
  return p;
}

test('K1 : sans --known-agents, la sortie de `opencode debug agents --standalone` fait foi', () => {
  const dir = tmp();
  const log = join(dir, 'stub.log');
  const bin = stub(dir, "console.log(JSON.stringify([{ name: 'vf-coder' }, { name: 'vibeflow' }, 'vf-reviewer']));");
  const f = fixture('empty-agents.jsonc', dir);
  const r = run(['models', 'venice', '--file', f, '--opencode', bin], { env: { STUB_LOG: log } });
  assert.equal(r.rc, 0, r.err);
  assert.match(r.out, /agents connus : source=opencode debug agents \(4 ids\)/);
  assert.equal(read(log).trim(), 'debug agents --standalone');
  assert.deepEqual(Object.keys(val(f).agents).sort(), ['title', 'vf-coder', 'vf-reviewer', 'vibeflow']);
  assert.match(r.out, /NON ÉCRIT vf-crafter \(agent inconnu, source : opencode debug agents\)/);
});

test('K1 : la sortie peut être un objet indexé par id', () => {
  const dir = tmp();
  const bin = stub(dir, "console.log(JSON.stringify({ 'vf-coder': { mode: 'subagent' }, build: {} }));");
  const f = fixture('empty-agents.jsonc', dir);
  const r = run(['models', '--set', 'vf-coder=venice/z-ai-glm-5-3', '--file', f, '--opencode', bin], { env: { STUB_LOG: join(dir, 'l') } });
  assert.equal(r.rc, 0, r.err);
  assert.equal(val(f).agents['vf-coder'].model, 'venice/z-ai-glm-5-3');
});

test('K2 : bouchon illisible, en échec ou introuvable -> repli disque, union des trois dossiers, .compact.md exclus', () => {
  const dir = tmp();
  const cfg = join(tmp(), 'cfg');
  mkdirSync(join(cfg, 'agents'), { recursive: true });
  writeFileSync(join(cfg, 'agents', 'cfg-only.md'), '---\n---\n');
  writeFileSync(join(cfg, 'agents', 'gsd-verifier.md'), '---\n---\n');
  writeFileSync(join(cfg, 'agents', 'gsd-plan-checker.compact.md'), '---\n---\n');
  const cwd = tmp();
  mkdirSync(join(cwd, '.opencode', 'agents'), { recursive: true });
  writeFileSync(join(cwd, '.opencode', 'agents', 'proj-only.md'), '---\n---\n');
  const dist = readdirSync(join(HERE, '..', 'dist', 'agents')).filter((n) => n.endsWith('.md') && !n.endsWith('.compact.md')).length;
  const stubs = [stub(dir, "console.log('pas du json');"), stub(tmp(), 'process.exit(3);'), join(dir, 'introuvable')];
  for (const bin of stubs) {
    const f = join(tmp(), 'c.json');
    writeFileSync(f, '{}\n');
    const env = { STUB_LOG: join(dir, 'l'), OPENCODE_CONFIG_DIR: cfg };
    const r = run(['models', '--set', 'cfg-only=venice/x', '--set', 'proj-only=venice/x', '--set', 'gsd-verifier=venice/x', '--set', 'vf-coder=venice/x', '--file', f, '--opencode', bin], { cwd, env });
    assert.equal(r.rc, 0, r.err);
    assert.match(r.out, new RegExp(`agents connus : source=disque \\(${dist + 4} ids\\)`));
    assert.match(r.out, /repli sur le disque/);
    const p = run(['models', '--set', 'gsd-plan-checker=venice/x', '--file', f, '--opencode', bin], { cwd, env });
    assert.equal(p.rc, 1, 'un .compact.md n\'est pas un id');
    assert.equal(run(['models', '--set', 'title=venice/x', '--file', f, '--opencode', bin], { cwd, env }).rc, 0);
  }
});

test('S1 : show liste chaque rôle et agent face au profil, les variables manquantes et les références vides', () => {
  const f = fixture('commented.jsonc');
  const original = read(f);
  const r = run(['show', 'venice', '--file', f], { env: { VENICE_API_KEY: undefined } });
  assert.equal(r.rc, 0, r.err);
  assert.match(r.out, /^orchestrator : profil venice\/glm-5-3-flash-uncensored/m);
  assert.match(r.out, /^coder : profil venice\/z-ai-glm-5-3/m);
  assert.match(r.out, /^title : profil venice\/mistral-small-3-2-24b-instruct/m);
  assert.match(r.out, /vf-coder : anthropic\/ancien-modele ≠ profil/);
  assert.match(r.out, /vf-crafter : \(hérité\)/);
  assert.match(r.out, /variables manquantes : VENICE_API_KEY/);
  assert.match(r.out, /référence \{env:VENICE_API_KEY\} : variable absente \(valeur vide\)/);
  assert.equal(read(f), original);
  assert.equal(existsSync(`${f}.vf-undo.json`), false);
  const ok = run(['show', 'venice', '--file', f], { env: { VENICE_API_KEY: 'x' } });
  assert.match(ok.out, /variables : toutes définies/);
  assert.doesNotMatch(ok.out, /variable absente/);
  assert.equal(run(['show', 'venice', '--file', fixture('invalid.jsonc')]).rc, 2);
  assert.equal(run(['show', 'inconnu']).rc, 64);
  assert.equal(run(['show']).rc, 64);
  const absent = run(['show', 'direct', '--file', join(tmp(), 'nope.json')]);
  assert.equal(absent.rc, 0);
  assert.match(absent.out, /\(absent\)/);
});

test('C1 : sur le .jsonc commenté, les lignes non touchées forment une sous-séquence exacte du résultat', () => {
  const f = fixture('commented.jsonc');
  const original = read(f);
  const before = val(f);
  assert.equal(run(['models', 'venice', '--file', f, '--known-agents', KNOWN]).rc, 0);
  const after = read(f).split('\n');
  const untouched = original.split('\n').filter((l) => !l.includes('"vf-coder"') && !l.includes('"temperature"'));
  let k = 0;
  for (const line of after) if (k < untouched.length && line === untouched[k]) k++;
  assert.equal(k, untouched.length, `ligne d'origine perdue ou déplacée : ${untouched[k]}`);
  const comments = original.split('\n').filter((l) => /\/\/|\/\*/.test(l));
  assert.ok(comments.length >= 5);
  let c = 0;
  for (const line of after) if (c < comments.length && (line === comments[c] || (comments[c].includes('"vf-coder"') && line.includes('// modèle à remplacer, ce commentaire reste')))) c++;
  assert.equal(c, comments.length, 'les commentaires doivent rester présents et dans le même ordre');
  assert.deepEqual([...changedLeaves(before, val(f))].sort(), [...expectedModelPaths('venice')].sort());
});

test('A1 : auth.json n\'est ni lu ni écrit (même illisible)', () => {
  const cfg = tmp();
  const auth = join(cfg, 'auth.json');
  writeFileSync(auth, '{"piege": true}\n');
  chmodSync(auth, 0o000);
  const m0 = statSync(auth).mtimeMs;
  const r = run(['models', 'venice', '--global', '--known-agents', KNOWN], { env: { OPENCODE_CONFIG_DIR: cfg } });
  assert.equal(r.rc, 0, r.err);
  assert.equal(statSync(auth).mtimeMs, m0);
  assert.equal(statSync(auth).mode & 0o777, 0o000);
  assert.equal(existsSync(join(cfg, 'opencode.json')), true);
  chmodSync(auth, 0o600);
  assert.equal(read(auth), '{"piege": true}\n');
});

test('M3 : une valeur déjà égale à celle du profil n\'entre ni dans le registre ni dans le diff', () => {
  const f = fixture('commented.jsonc');
  assert.equal(run(['models', 'venice', '--file', f, '--known-agents', KNOWN]).rc, 0);
  const g = join(dirname(f), 'g.jsonc');
  copyFileSync(f, g);
  const r = run(['models', 'venice', '--file', g, '--known-agents', KNOWN]);
  assert.equal(r.rc, 0);
  assert.match(r.out, /INCHANGÉ agents\.vf-coder\.model/);
  assert.match(r.out, /aucun changement/);
  assert.equal(existsSync(`${g}.vf-undo.json`), false);
});

// T1 (fix-juge 4) : le fichier temporaire d'atomicWrite n'a pas de nom prévisible — un lien symbolique planté à l'ancien nom
// (`.<base>.vf-tmp-<pid>`) ne détourne pas l'écriture : la cible du lien reste intacte, le fichier voulu est écrit.
test('T1 atomicWrite : un lien planté au nom prévisible laisse sa cible intacte', async () => {
  const { atomicWrite } = await import('../tools/lib/config-io.mjs');
  const d = tmp();
  const victim = join(d, 'victime.txt');
  writeFileSync(victim, 'INTACT');
  const target = join(d, 'opencode.json');
  writeFileSync(target, '{}');
  symlinkSync(victim, join(d, `.opencode.json.vf-tmp-${process.pid}`));
  atomicWrite(target, '{"a":1}', 0o600);
  assert.equal(read(victim), 'INTACT');
  assert.equal(read(target), '{"a":1}');
  assert.equal(statSync(target).mode & 0o777, 0o600);
  assert.deepEqual(readdirSync(d).filter((n) => n.includes('vf-tmp') && !n.endsWith(String(process.pid))), []);
});
