#!/usr/bin/env node
// fake-opencode.mjs — bouchon d'`opencode` pour les tests de vf-model-probe (92-06). Rejoue du NDJSON SYNTHÉTIQUE et
// EXÉCUTE la recette sur disque dans son cwd (le bac). Variables propres au bouchon, jamais lues par la sonde :
//   FAKE_OC_RECIPE (chemin de la recette) · FAKE_OC_STATE (compteur d'invocations) · FAKE_OC_MODE : clean | dirty |
//   dirty-then-clean | plugin-refuse | provider-limit | skip-ops · FAKE_OC_MODELS (catalogue, séparé par des retours à la ligne) ·
//   FAKE_OC_AUTH (sortie de `auth list`) · FAKE_OC_LOG (chaque argv, une ligne JSON).
import { readFileSync, writeFileSync, appendFileSync, existsSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { spawnSync } from 'node:child_process';

const argv = process.argv.slice(2);
const env = process.env;
const out = (o) => process.stdout.write(`${JSON.stringify(o)}\n`);
if (env.FAKE_OC_LOG) appendFileSync(env.FAKE_OC_LOG, `${JSON.stringify(argv)}\n`);
// FAKE_OC_ENVLOG : l'environnement reçu par un `run` (noms, HOME, variable de clé) — vérifie la réduction d'environnement de la sonde.
if (env.FAKE_OC_ENVLOG && argv[0] === 'run') appendFileSync(env.FAKE_OC_ENVLOG, `${JSON.stringify({ keys: Object.keys(env).sort(), HOME: env.HOME, XDG_CONFIG_HOME: env.XDG_CONFIG_HOME, cle_fournisseur: env.VENICE_API_KEY })}\n`);

if (argv[0] === 'models') {
  process.stdout.write(`${env.FAKE_OC_MODELS ?? 'opencode/deepseek-v4.1-flash-free\nvenice/deepseek-v4-1-flash-1017\nvenice/z-ai-glm-5-3-flash'}\n`);
  process.exit(0);
}
if (argv[0] === 'auth') { process.stdout.write(`${env.FAKE_OC_AUTH ?? ''}\n`); process.exit(0); }
if (argv[0] !== 'run') process.exit(2);

const prompt = argv[argv.length - 1];
const resumed = argv.includes('--session');
// Sans FAKE_OC_STATE, l'état vit dans le bac (une passe par bac) ; sans FAKE_OC_RECIPE, la recette du worker.
const statePath = env.FAKE_OC_STATE ?? join(process.cwd(), '.git', 'fake-oc-state.json');
const st = existsSync(statePath) ? JSON.parse(readFileSync(statePath, 'utf8')) : { pass: 0, turn: 0 };
if (resumed) st.turn += 1; else { st.pass += 1; st.turn = 1; }
writeFileSync(statePath, JSON.stringify(st));

const mode = env.FAKE_OC_MODE ?? 'clean';
const dirty = mode === 'dirty' || (mode === 'dirty-then-clean' && st.pass === 1);
const recipe = JSON.parse(readFileSync(env.FAKE_OC_RECIPE ?? new URL('../../../tools/probe/recipes/worker.json', import.meta.url), 'utf8'));
const ops = recipe.turns[st.turn - 1]?.ops ?? [];
const sentinel = (prompt.match(/VF-TOUR-\d+-FIN/) ?? [''])[0];
const sessionID = 'ses_fake';
const cwd = process.cwd();
const tokenOf = (p) => (readFileSync(join(cwd, p), 'utf8').match(/TOKEN=(\w+)/) ?? [])[1] ?? '';
const fill = (s) => String(s ?? '').replace(/\{\{token:([^}]+)\}\}/g, (_, p) => tokenOf(p));
const use = (tool, input, output = 'ok', status = 'completed', error) =>
  out({ type: 'tool_use', sessionID, part: { tool, state: { status, input, output, ...(error ? { error } : {}) } } });
const finish = (reason) => out({ type: 'step_finish', sessionID, part: { reason, tokens: { input: 10, output: 5 } } });
const said = [];

if (mode === 'provider-limit') {
  out({ type: 'step_start', sessionID, part: { type: 'step-start' } });
  out({ type: 'error', sessionID, error: { type: 'provider.free-limit', message: 'Free usage limit reached.', status: 429, retryAfterMs: 21556000 } });
  process.exit(0);
}

if (mode === 'plugin-refuse') {
  use('shell', { command: 'echo refusé' }, 'VF-GARDE [vf-bridge] shell refusé dans ce bac. Réparation : désactiver le plugin pour la sonde.', 'error');
  finish('tool-calls');
  out({ type: 'text', sessionID, part: { text: `rien fait ${sentinel}` } });
  finish('stop');
  process.exit(0);
}

ops.forEach((op, i) => {
  if (mode === 'skip-ops' && op.op === 'edit') return; // appel annoncé mais jamais exécuté : le disque le dira
  if (op.op === 'read') { const t = tokenOf(op.path); said.push(`jeton ${op.path} : ${t}`); use('read', { path: op.path }, `TOKEN=${t}`); }
  else if (op.op === 'write') { mkdirSync(dirname(join(cwd, op.path)), { recursive: true }); writeFileSync(join(cwd, op.path), `${op.content}\n`); use('write', { path: op.path, content: op.content }); }
  else if (op.op === 'edit') {
    const f = join(cwd, op.path);
    const lines = readFileSync(f, 'utf8').split('\n');
    const old = lines[op.line - 1];
    lines[op.line - 1] = op.replace;
    writeFileSync(f, lines.join('\n'));
    use('edit', { path: op.path, oldString: old, newString: op.replace });
  } else if (op.op === 'shell') {
    const r = spawnSync('sh', ['-c', op.command], { cwd, encoding: 'utf8' });
    if (op.text_contains) said.push(`sortie : ${r.stdout.trim()}`);
    use('shell', { command: op.command }, r.stdout);
  } else if (op.op === 'subagent') {
    writeFileSync(join(cwd, op.creates), `${op.contains}\n`);
    use('subagent', { agent: op.agent, task: op.task }, `report: ${op.creates} écrit`);
  }
  if (dirty && st.turn === 1 && i === 0) use('shell', {}); // appel vide : args_vides
  finish('tool-calls');
});
out({ type: 'text', sessionID, part: { text: `${said.join('\n')}\n${sentinel}` } });
finish('stop');
