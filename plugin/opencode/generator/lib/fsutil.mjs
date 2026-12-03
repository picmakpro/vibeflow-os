// fsutil.mjs — SEULE bibliothèque d'entrées-sorties du générateur (P90-D-08) : instantané des sources,
// lecture et écriture d'arbres, garde de chemin. Les autres bibliothèques sont pures et reçoivent des
// Map ; ce module est le seul à toucher le disque (node:fs, node:path, node:crypto, node:os).
//
// Déterminisme : tris par comparaison de code units, aucun horodatage, mode 0o755/0o644 seulement.
// Sûreté : chemins relatifs vérifiés (T-90-01), liens symboliques refusés (T-90-02).

import {
  lstatSync,
  readdirSync,
  readFileSync,
  writeFileSync,
  mkdirSync,
  rmSync,
  chmodSync,
  realpathSync,
  existsSync,
} from 'node:fs';
import { join, resolve, dirname, basename, sep } from 'node:path';
import { createHash } from 'node:crypto';
import { homedir } from 'node:os';

export function cmpCodeUnits(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

// Joint root et rel en refusant tout ce qui sort de root.
export function safeJoin(root, rel) {
  if (typeof rel !== 'string' || rel === '') throw new Error('fsutil: chemin relatif vide');
  if (rel.includes('\0')) throw new Error(`fsutil: octet NUL refusé dans le chemin`);
  if (rel.includes('\\')) throw new Error(`fsutil: barre oblique inverse refusée (${rel})`);
  if (rel.startsWith('/')) throw new Error(`fsutil: chemin absolu refusé (${rel})`);
  if (rel.split('/').includes('..')) throw new Error(`fsutil: segment ".." refusé (${rel})`);
  const base = resolve(root);
  const full = resolve(base, rel);
  if (full !== base && !full.startsWith(base + sep)) throw new Error(`fsutil: chemin hors racine (${rel})`);
  return full;
}

export function sha256Hex(buf) {
  return createHash('sha256').update(buf).digest('hex');
}

const IGNORED_NAMES = new Set(['.DS_Store']);

// Parcourt récursivement `absDir` ; `relPrefix` précède chaque chemin relatif. `skipDirs` : noms de
// dossiers ignorés à toute profondeur ; `skipRootFiles` : noms de fichiers ignorés à la racine seulement.
function walk(absDir, relPrefix, out, skipDirs, skipRootFiles, atRoot) {
  const names = readdirSync(absDir).sort(cmpCodeUnits);
  for (const name of names) {
    if (IGNORED_NAMES.has(name)) continue;
    const abs = join(absDir, name);
    const rel = relPrefix === '' ? name : `${relPrefix}/${name}`;
    const st = lstatSync(abs);
    if (st.isSymbolicLink()) throw new Error(`fsutil: lien symbolique refusé ${rel}`);
    if (st.isDirectory()) {
      if (skipDirs.has(name)) continue;
      walk(abs, rel, out, skipDirs, skipRootFiles, false);
    } else if (st.isFile()) {
      if (atRoot && skipRootFiles.has(name)) continue;
      out.push({ rel, bytes: readFileSync(abs), executable: (st.mode & 0o111) !== 0 });
    }
  }
}

function toSortedMap(entries) {
  const m = new Map();
  for (const e of entries.sort((a, b) => cmpCodeUnits(a.rel, b.rel))) {
    m.set(e.rel, { bytes: e.bytes, executable: e.executable });
  }
  return m;
}

// Instantané trié relPosix → { bytes, executable } des modules et dossiers du périmètre (clés
// relatives à pluginRoot), plus les scripts de l'engine. Exclusions : dossiers `dirNames` à toute
// profondeur, fichiers `fileNames` à la racine d'un module ou d'un dossier seulement (README,
// CHANGELOG, INSTALL, VERSION, module.json y sont : un fichier de même nom plus profond reste).
export function loadSnapshot(pluginRoot, perimeter) {
  const ex = perimeter.snapshotExclude || {};
  const skipDirs = new Set(ex.dirNames || []);
  const skipRootFiles = new Set(ex.fileNames || []);
  const entries = [];
  for (const dir of [...(perimeter.modules || []), ...(perimeter.extraDirs || [])]) {
    const abs = safeJoin(pluginRoot, dir);
    if (!existsSync(abs)) throw new Error(`fsutil: dossier du périmètre absent (${dir})`);
    const st = lstatSync(abs);
    if (st.isSymbolicLink()) throw new Error(`fsutil: lien symbolique refusé ${dir}`);
    walk(abs, dir, entries, skipDirs, skipRootFiles, true);
  }
  for (const rel of perimeter.engineScripts || []) {
    const abs = safeJoin(pluginRoot, rel);
    if (!existsSync(abs)) throw new Error(`fsutil: script de l'engine absent (${rel})`);
    const st = lstatSync(abs);
    if (st.isSymbolicLink()) throw new Error(`fsutil: lien symbolique refusé ${rel}`);
    entries.push({ rel, bytes: readFileSync(abs), executable: (st.mode & 0o111) !== 0 });
  }
  return toSortedMap(entries);
}

// Même forme pour un arbre quelconque (dérive, gate de forme).
export function readTree(dir) {
  const entries = [];
  const st = lstatSync(dir);
  if (st.isSymbolicLink()) throw new Error(`fsutil: lien symbolique refusé ${basename(dir)}`);
  walk(dir, '', entries, new Set(), new Set(), false);
  return toSortedMap(entries);
}

// Chemin canonique même si la fin n'existe pas encore (lien symbolique d'un ancêtre résolu).
function canon(p) {
  const abs = resolve(p);
  try {
    return realpathSync(abs);
  } catch {
    const parent = dirname(abs);
    if (parent === abs) return abs;
    return join(canon(parent), basename(abs));
  }
}

const isWithin = (child, parent) => child === parent || child.startsWith(parent + sep);

// Prépare le dossier de sortie : refuse `/`, le HOME, tout chemin protégé ou lié à un chemin protégé,
// et tout dossier non vide sans manifest.json (jamais un dossier qui n'est pas le nôtre) ; sinon le vide.
export function prepareOutDir(dir, protectedPaths = []) {
  const target = canon(dir);
  if (target === resolve('/') || target === canon(homedir())) {
    throw new Error(`fsutil: dossier de sortie refusé (${target})`);
  }
  for (const p of protectedPaths) {
    const prot = canon(p);
    if (isWithin(target, prot) || isWithin(prot, target)) {
      throw new Error(`fsutil: dossier de sortie confondu avec un chemin protégé (${p})`);
    }
  }
  if (existsSync(target)) {
    const names = readdirSync(target);
    if (names.length > 0 && !names.includes('manifest.json')) {
      throw new Error('fsutil: dossier de sortie non vide et sans manifest.json — refus d\'effacer');
    }
    for (const n of names) rmSync(join(target, n), { recursive: true, force: true });
  } else {
    mkdirSync(target, { recursive: true });
  }
  return target;
}

// Écrit une Map<rel, { bytes, executable }> sous dir ; bytes peut être une chaîne (UTF-8).
export function writeTree(dir, files) {
  for (const rel of [...files.keys()].sort(cmpCodeUnits)) {
    const f = files.get(rel);
    const full = safeJoin(dir, rel);
    mkdirSync(dirname(full), { recursive: true });
    writeFileSync(full, typeof f.bytes === 'string' ? Buffer.from(f.bytes, 'utf8') : f.bytes);
    chmodSync(full, f.executable ? 0o755 : 0o644);
  }
}

// Lecture d'un fichier texte UTF-8 (configuration, gabarits) : l'orchestrateur ne touche le disque que par ici.
export function readText(path) {
  return readFileSync(path, 'utf8');
}

export function pathExists(path) {
  return existsSync(path);
}
