// config-io.mjs — cible, écriture atomique, registre d'annulation et diff de vf-config.mjs (92-05, P92-D-10).
// Extrait de vf-config.mjs pour tenir sous le seuil de 300 lignes (ADR-035, P92-D-22). Node ESM, `node:` seulement.
import { existsSync, readFileSync, writeFileSync, renameSync, chmodSync, mkdirSync, realpathSync, statSync, unlinkSync } from 'node:fs';
import { join, basename, dirname, resolve } from 'node:path';
import { homedir } from 'node:os';
import { randomBytes } from 'node:crypto';
import { parseJsonc, getAt, setAt, unsetAt } from './jsonc.mjs';

export class Usage extends Error {}
export class Refuse extends Error {}
export class Invalid extends Error {}

export const SECRET_RE = /api[_-]?key|token|secret|authorization|password/i;
export const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b);
export const dotted = (path) => path.join('.');
export const hasSecretKey = (v) => v !== null && typeof v === 'object' && Object.entries(v).some(([k, x]) => SECRET_RE.test(k) || hasSecretKey(x));
const isPlainObject = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);

// ---------- cible : --file > --project > --global ----------
export function configDir(env) {
  if (env.OPENCODE_CONFIG_DIR) return env.OPENCODE_CONFIG_DIR;
  if (env.XDG_CONFIG_HOME) return join(env.XDG_CONFIG_HOME, 'opencode');
  return join(env.HOME || homedir(), '.config', 'opencode');
}
function pickIn(dir) {
  for (const n of ['opencode.jsonc', 'opencode.json']) if (existsSync(join(dir, n))) return join(dir, n);
  return join(dir, 'opencode.json');
}
export function resolveTarget(o, env, cwd) {
  const t = o.file ? resolve(cwd, o.file) : o.project ? pickIn(cwd) : pickIn(configDir(env));
  let real = t;
  try { real = realpathSync(t); } catch { /* cible à créer */ }
  if (basename(t) === 'auth.json' || basename(real) === 'auth.json') throw new Usage('auth.json : jamais lu ni écrit par cet outil');
  return t;
}

// ---------- écriture atomique (fichier temporaire dans le dossier réel, mode conservé, lien suivi) ----------
export function atomicWrite(target, data, mode) {
  let real = target;
  try { real = realpathSync(target); } catch { mkdirSync(dirname(target), { recursive: true }); }
  // Nom non prévisible + création exclusive ('wx') : un lien planté à un nom deviné ne détourne jamais l'écriture.
  const tmp = join(dirname(real), `.${basename(real)}.vf-tmp-${process.pid}-${randomBytes(8).toString('hex')}`);
  try {
    writeFileSync(tmp, data, { mode, flag: 'wx' });
    chmodSync(tmp, mode);
    renameSync(tmp, real);
  } catch (e) {
    try { unlinkSync(tmp); } catch { /* jamais créé, ou déjà renommé */ }
    throw e;
  }
}
const modeOf = (t) => { try { return statSync(t).mode & 0o777; } catch { return 0o644; } };

export function lineDiff(a, b) {
  const x = a.split(/\r?\n/);
  const y = b.split(/\r?\n/);
  let p = 0;
  while (p < x.length && p < y.length && x[p] === y[p]) p++;
  let s = 0;
  while (s < x.length - p && s < y.length - p && x[x.length - 1 - s] === y[y.length - 1 - s]) s++;
  const xm = x.slice(p, x.length - s);
  const ym = y.slice(p, y.length - s);
  const out = [];
  if (xm.length * ym.length > 4e6) {
    xm.forEach((l, k) => out.push(`${p + k + 1}: - ${l}`));
    ym.forEach((l, k) => out.push(`${p + k + 1}: + ${l}`));
    return out;
  }
  const dp = Array.from({ length: xm.length + 1 }, () => new Array(ym.length + 1).fill(0));
  for (let i = xm.length - 1; i >= 0; i--) for (let j = ym.length - 1; j >= 0; j--) dp[i][j] = xm[i] === ym[j] ? dp[i + 1][j + 1] + 1 : Math.max(dp[i + 1][j], dp[i][j + 1]);
  let i = 0;
  let j = 0;
  while (i < xm.length || j < ym.length) {
    if (i < xm.length && j < ym.length && xm[i] === ym[j]) { i++; j++; }
    else if (j >= ym.length || (i < xm.length && dp[i + 1][j] >= dp[i][j + 1])) { out.push(`${p + i + 1}: - ${xm[i]}`); i++; }
    else { out.push(`${p + j + 1}: + ${ym[j]}`); j++; }
  }
  return out;
}

export function loadTarget(target) {
  const text = existsSync(target) ? readFileSync(target, 'utf8') : '{}\n';
  const { value } = parseJsonc(text);
  if (!isPlainObject(value)) throw new Invalid('la racine du fichier n\'est pas un objet');
  return { text, value, created: !existsSync(target) };
}

export function readRegistry(regPath) {
  if (!existsSync(regPath)) return null;
  let reg;
  try { reg = JSON.parse(readFileSync(regPath, 'utf8')); } catch { throw new Invalid(`registre d'annulation illisible : ${regPath}`); }
  if (reg?.vf_undo !== 1 || !Array.isArray(reg.entries)) throw new Invalid(`registre d'annulation invalide : ${regPath}`);
  return reg;
}

// Applique en mémoire les opérations {path, value} ; complète reg.entries ; rend le texte et les lignes de sortie.
export function stage(text, ops, reg, dry) {
  const out = [];
  let cur = text;
  for (const op of ops) {
    if (op.path.some((k) => SECRET_RE.test(k))) throw new Refuse(`chemin refusé (nom de type clé) : ${dotted(op.path)}`);
    const prev = getAt(cur, op.path);
    if (prev !== undefined && eq(prev, op.value)) { out.push(`INCHANGÉ ${dotted(op.path)} = ${JSON.stringify(op.value)}`); continue; }
    if (prev !== undefined && hasSecretKey(prev)) throw new Refuse(`valeur précédente porteuse d'une clé (${dotted(op.path)}) : refusé, rien n'est écrit`);
    if (!reg.entries.some((e) => eq(e.path, op.path))) {
      if (prev !== undefined) reg.entries.push({ path: op.path, had: true, previous: prev });
      else {
        let k = 0;
        while (k < op.path.length - 1 && getAt(cur, op.path.slice(0, k + 1)) !== undefined) k++;
        reg.entries.push({ path: op.path, had: false, created: op.path.slice(0, k + 1) });
      }
      reg.dirty = true;
    }
    cur = setAt(cur, op.path, op.value);
    out.push(`${dry ? 'À ÉCRIRE' : 'ÉCRIT'} ${dotted(op.path)} = ${JSON.stringify(op.value)}`);
  }
  return { text: cur, out };
}

export function flush({ target, original, next, reg, regPath, dryRun, created }, say) {
  if (next === original) { say('aucun changement'); return; }
  if (dryRun) { for (const l of lineDiff(original, next)) say(l); say('(dry-run : rien n\'est écrit)'); return; }
  atomicWrite(target, next, modeOf(target));
  if (reg.dirty) {
    const body = { vf_undo: 1, target: basename(target), ...(created || reg.created_file ? { created_file: true } : {}), entries: reg.entries };
    atomicWrite(regPath, `${JSON.stringify(body, null, 2)}\n`, 0o600);
  }
  say(`écrit : ${target}`);
}

export function undo(target, regPath, dryRun, say) {
  const reg = readRegistry(regPath);
  if (!reg) { say('rien à annuler'); return 0; }
  if (!existsSync(target)) throw new Invalid(`cible absente : ${target}`);
  const original = readFileSync(target, 'utf8');
  parseJsonc(original);
  let t = original;
  for (const e of [...reg.entries].reverse()) {
    if (e.had) { t = setAt(t, e.path, e.previous); continue; }
    t = unsetAt(t, e.path);
    const keep = Array.isArray(e.created) ? e.created.length : e.path.length;
    for (let k = e.path.length - 1; k >= keep && k >= 1; k--) {
      const v = getAt(t, e.path.slice(0, k));
      if (isPlainObject(v) && Object.keys(v).length === 0) t = unsetAt(t, e.path.slice(0, k));
    }
  }
  if (dryRun) {
    for (const l of lineDiff(original, t)) say(l);
    say('(dry-run : rien n\'est écrit)');
    return 0;
  }
  const empty = reg.created_file && Object.keys(parseJsonc(t).value).length === 0;
  if (empty) unlinkSync(realpathSync(target));
  else if (t !== original) atomicWrite(target, t, modeOf(target));
  unlinkSync(regPath);
  say(`annulé : ${target} (${reg.entries.length} chemin(s) restauré(s)${empty ? ', fichier créé par l\'outil supprimé' : ''})`);
  return 0;
}
