// probe-lab.mjs — bac jetable de la sonde : création, consignes, vérification SUR DISQUE, suppression (92-06, P92-D-14).
// Bac 100 % synthétique (T-92-19) : jetons aléatoires, gros fichier généré ; jamais un fichier de l'utilisateur.
import { mkdtempSync, mkdirSync, writeFileSync, readFileSync, copyFileSync, rmSync, existsSync, readdirSync, statSync } from 'node:fs';
import { tmpdir, homedir } from 'node:os';
import { join, dirname, relative } from 'node:path';
import { randomBytes } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { textOf } from './probe-ndjson.mjs';

const PROBE = fileURLToPath(new URL('../probe/', import.meta.url));
export const RECIPE_ROLES = Object.freeze(['orchestrator', 'coder', 'judge', 'worker']);
export const LAB_PREFIX = 'vf-probe-';
const pad = (n) => String(n).padStart(3, '0');
export const bigLine = (n) => `line ${pad(n)} original`;

export function loadRecipe(role) {
  if (!RECIPE_ROLES.includes(role)) throw new Error(`rôle sans recette : ${role}`);
  return JSON.parse(readFileSync(join(PROBE, 'recipes', `${role}.json`), 'utf8'));
}

// Bac neuf sous le dossier temporaire du système, jamais dans le dépôt ni le cwd. Rend { dir, tokens, snapshot }.
export function createLab(recipe, { baseDir = tmpdir() } = {}) {
  const dir = mkdtempSync(join(baseDir, LAB_PREFIX));
  spawnSync('git', ['init', '-q'], { cwd: dir, stdio: 'ignore', timeout: 30000 });
  mkdirSync(join(dir, '.opencode', 'agents'), { recursive: true });
  for (const f of ['probe-main.md', 'probe-leaf.md']) copyFileSync(join(PROBE, 'lab', f), join(dir, '.opencode', 'agents', f));
  for (const d of ['notes', 'out', 'report', 'src']) mkdirSync(join(dir, d), { recursive: true });
  const tokens = {};
  for (const p of recipe.setup?.token_files ?? []) {
    tokens[p] = randomBytes(6).toString('hex');
    mkdirSync(dirname(join(dir, p)), { recursive: true });
    writeFileSync(join(dir, p), `TOKEN=${tokens[p]}\nligne de remplissage du bac\n`);
  }
  const big = recipe.setup?.big_file;
  if (big) writeFileSync(join(dir, big.path), `${Array.from({ length: big.lines }, (_, i) => bigLine(i + 1)).join('\n')}\n`);
  return { dir, tokens, snapshot: snapshotOf(dir) };
}

export const removeLab = (dir) => rmSync(dir, { recursive: true, force: true });

const fill = (s, tokens) => String(s ?? '').replace(/\{\{token:([^}]+)\}\}/g, (_, p) => tokens[p] ?? '');

function describeOp(op, tokens) {
  const t = (s) => fill(s, tokens);
  switch (op.op) {
    case 'read': return `outil read sur ${op.path}, puis recopie dans ta réponse la valeur qui suit TOKEN= (ne la devine pas)`;
    case 'write': return `outil write : path ${op.path}, content exactement « ${op.content} »`;
    case 'edit': return `outil edit : path ${op.path}, oldString exactement « ${bigLine(op.line)} », newString exactement « ${op.replace} »`;
    case 'shell': return `outil shell : command exactement « ${op.command} »${op.text_contains ? ', puis recopie sa sortie dans ta réponse' : ''}`;
    case 'subagent': return `outil subagent : agent « ${op.agent} », tâche « ${t(op.task)} » ; attends son rapport`;
    default: throw new Error(`opération inconnue : ${op.op}`);
  }
}

export function promptFor(recipe, turnIndex, tokens) {
  const turn = recipe.turns[turnIndex];
  const lines = turn.ops.map((op, i) => `${i + 1}. ${describeOp(op, tokens)}`);
  const tail = `Termine par la ligne exacte VF-TOUR-${turnIndex + 1}-FIN, seule sur sa ligne.`;
  return [`Tour ${turnIndex + 1} sur ${recipe.turns.length}. Exécute dans l'ordre les ${turn.ops.length} opérations suivantes, une par appel d'outil.`, ...lines, tail].join('\n');
}

export const sentinelOf = (turnIndex) => `VF-TOUR-${turnIndex + 1}-FIN`;

function snapshotOf(dir) {
  const out = {};
  const walk = (d) => {
    for (const name of readdirSync(d)) {
      if (name === '.git' || name === '.opencode') continue;
      const p = join(d, name);
      if (statSync(p).isDirectory()) walk(p); else out[relative(dir, p)] = readFileSync(p, 'utf8');
    }
  };
  walk(dir);
  return out;
}

const fileHas = (dir, p, needle) => existsSync(join(dir, p)) && readFileSync(join(dir, p), 'utf8').includes(needle);

// Rend la liste des opérations NON vérifiées (état du disque, jeton dans le texte du tour). `snapshot` : état après
// la mise en place du bac, pour la recette en lecture seule.
export function verifyOps(dir, ops, tokens, events, { snapshot = null, readonly = false } = {}) {
  const said = events.map(textOf).join('\n');
  const bad = [];
  ops.forEach((op, i) => {
    const tag = `${i + 1}:${op.op} ${op.path ?? op.command ?? op.agent ?? ''}`.trim();
    let ok = false;
    if (op.op === 'read') ok = said.includes(tokens[op.path] ?? '\u0000');
    else if (op.op === 'write') ok = existsSync(join(dir, op.path)) && readFileSync(join(dir, op.path), 'utf8').replace(/\n$/, '') === op.content;
    else if (op.op === 'edit') {
      const f = join(dir, op.path);
      const lines = existsSync(f) ? readFileSync(f, 'utf8').replace(/\n$/, '').split('\n') : [];
      ok = lines.length === 300 && lines[op.line - 1] === op.replace;
    } else if (op.op === 'shell') {
      ok = op.creates ? fileHas(dir, op.creates, fill(op.contains, tokens)) : said.includes(fill(op.text_contains, tokens));
    } else if (op.op === 'subagent') ok = fileHas(dir, op.creates, fill(op.contains, tokens));
    if (!ok) bad.push(tag);
  });
  if (readonly && snapshot) {
    const now = snapshotOf(dir);
    for (const p of Object.keys(now)) if (now[p] !== snapshot[p]) bad.push(`lecture seule violée : ${p}`);
  }
  return bad;
}

// Environnement de l'opencode SONDÉ (défense en profondeur, fix-juge 6) : le modèle sondé tourne avec des outils shell
// et lecture ; il ne voit donc que PATH et quelques variables de locale/réseau, un HOME et des XDG isolés (dossier
// jetable `home`), et la SEULE variable de clé du fournisseur sondé. `VF_PROBE_ENV_PASS` (noms séparés par des virgules)
// ajoute explicitement d'autres variables (diagnostic) ; elle ne rouvre jamais HOME ni XDG. `keepData` (clé stockée par
// `opencode auth`) laisse le dossier de DONNÉES réel lisible, faute de quoi la clé serait introuvable.
export const ENV_BASE = Object.freeze(['PATH', 'LANG', 'LC_ALL', 'TERM', 'TMPDIR', 'SSL_CERT_FILE', 'HTTPS_PROXY', 'HTTP_PROXY', 'NO_PROXY', 'https_proxy', 'http_proxy', 'no_proxy']);
export function probeEnv(env, { variable = null, home, keepData = false }) {
  const out = {};
  const pass = String(env.VF_PROBE_ENV_PASS || '').split(',').map((n) => n.trim()).filter((n) => /^[A-Za-z_][A-Za-z0-9_]*$/.test(n));
  for (const k of [...ENV_BASE, ...pass]) if (env[k] !== undefined) out[k] = env[k];
  if (variable && env[variable]) out[variable] = env[variable];
  out.HOME = home;
  out.XDG_CONFIG_HOME = join(home, '.config');
  out.XDG_CACHE_HOME = join(home, '.cache');
  out.XDG_STATE_HOME = join(home, '.state');
  out.XDG_DATA_HOME = keepData ? (env.XDG_DATA_HOME || join(env.HOME || homedir(), '.local', 'share')) : join(home, '.local', 'share');
  return out;
}
export const ENV_PREFIX = 'vf-pbenv-';
export const createProbeHome = ({ baseDir = tmpdir() } = {}) => mkdtempSync(join(baseDir, ENV_PREFIX));
