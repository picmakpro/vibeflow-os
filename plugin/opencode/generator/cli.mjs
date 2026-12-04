#!/usr/bin/env node
// cli.mjs — générateur d'artefacts OpenCode (P90-D-08).
//   generate   [--out <dir>] [--source-root <plugin>]          écrit dist/ (exit 0 · 1 erreur ou sortie refusée · 2 usage)
//   check-drift [--dist <dir>] [--source-root <plugin>]        compare la sortie du générateur à dist/ (0 · 1 dérive · 2 usage · 3 indéterminé)
//   verify     [--dist <dir>] [--source-root <plugin>] [--exceptions <fichier>]  gate de forme (0 · 1 refus `REFUS <code> <chemin> — <détail>` · 2 · 3)
//   convert <source.md> [--dist <dir>] [--source-root <plugin>] corps converti sur stdout, digest sur stderr (0 · 1 · 2 · 3 non mesuré)
// Zéro dépendance. Le gate de fidélité et le gate de dérive sont des enveloppes de ces sous-commandes.

import { realpathSync, mkdtempSync, rmSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join, resolve, relative, sep } from 'node:path';
import { tmpdir } from 'node:os';
import { buildDist, writeDist, loadConfig } from './build.mjs';
import { verifyDist } from './lib/verify.mjs';
import { loadSnapshot } from './lib/fsutil.mjs';
import { validateExceptions } from './lib/rewrite.mjs';
import { readTree, readText, pathExists, cmpCodeUnits } from './lib/fsutil.mjs';
import { findHomologue } from './lib/manifest.mjs';
import { formatDigest } from './lib/agents.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const MODULE_ROOT = resolve(HERE, '..');
const DEFAULT_PLUGIN = resolve(MODULE_ROOT, '..');
const DEFAULT_DIST = join(MODULE_ROOT, 'dist');

function isMainModule() {
  if (process.argv.length < 2) return false;
  try {
    return realpathSync(fileURLToPath(import.meta.url)) === realpathSync(process.argv[1]);
  } catch {
    return false;
  }
}

const USAGE = 'usage: cli.mjs generate [--out <dir>] [--source-root <plugin>] | check-drift [--dist <dir>] [--source-root <plugin>] | verify [--dist <dir>] [--source-root <plugin>] [--exceptions <fichier>] | convert <source.md> [--dist <dir>] [--source-root <plugin>]';

function parseArgs(argv, allowed, positional) {
  const opts = {};
  const pos = [];
  for (let i = 0; i < argv.length; i += 1) {
    const a = argv[i];
    if (a.startsWith('--')) {
      if (!allowed.includes(a)) return { error: `drapeau inconnu ${a}` };
      if (i + 1 >= argv.length || argv[i + 1].startsWith('--')) return { error: `valeur manquante pour ${a}` };
      opts[a.slice(2)] = argv[i + 1];
      i += 1;
    } else pos.push(a);
  }
  if (pos.length !== positional) return { error: `${positional} argument(s) positionnel(s) attendu(s)` };
  return { opts, pos };
}

// chemins protégés (A-05) : sources du périmètre, commands, installer, _internal, et le code du module
function protectedPaths(pluginRoot, perimeter) {
  const p = [...perimeter.modules, ...perimeter.extraDirs, '_internal'].map((d) => join(pluginRoot, d));
  for (const d of ['generator', 'tests', 'scripts']) p.push(join(MODULE_ROOT, d));
  return p;
}

function modeDiffers(a, b) { return a.executable !== b.executable; }

function usageExit(msg) {
  console.error(`${msg ? `${msg}\n` : ''}${USAGE}`);
  return 2;
}

function cmdGenerate(argv) {
  const a = parseArgs(argv, ['--out', '--source-root'], 0);
  if (a.error) return usageExit(a.error);
  const pluginRoot = resolve(a.opts['source-root'] || DEFAULT_PLUGIN);
  const out = resolve(a.opts.out || DEFAULT_DIST);
  try {
    const { files, report } = buildDist({ pluginRoot, moduleRoot: MODULE_ROOT });
    const perimeter = JSON.parse(readText(join(MODULE_ROOT, 'generator/perimeter.json')));
    writeDist(out, files, protectedPaths(pluginRoot, perimeter));
    const c = report.counts;
    console.error(`generate: agents=${c.agents} skills=${c.skills} commands=${c.commands} references=${c.references} scripts=${c.scripts} fichiers=${c.fichiers}`);
    for (const u of report.uncovered) console.error(`RESIDU ${u.path}:${u.line} ${u.tokens.join(',')}`);
    for (const s of report.stale) console.error(`EXCEPTION-PERIMEE ${s.path}:${s.line} ${s.raison}`);
    if (c.exceptions > 60) console.error(`ALERTE exceptions=${c.exceptions} > 60`);
    return 0;
  } catch (e) {
    console.error(`generate: ${e.message}`);
    return 1;
  }
}

function cmdCheckDrift(argv) {
  const a = parseArgs(argv, ['--dist', '--source-root'], 0);
  if (a.error) return usageExit(a.error);
  const pluginRoot = resolve(a.opts['source-root'] || DEFAULT_PLUGIN);
  const dist = resolve(a.opts.dist || DEFAULT_DIST);
  const tmp = mkdtempSync(join(tmpdir(), 'vf-oc-drift-'));
  try {
    if (!pathExists(dist)) throw new Error(`dossier dist absent (${dist})`);
    const { files } = buildDist({ pluginRoot, moduleRoot: MODULE_ROOT });
    const fresh = new Map(files);
    const committed = readTree(dist);
    const all = [...new Set([...fresh.keys(), ...committed.keys()])].sort(cmpCodeUnits);
    const diff = [];
    for (const p of all) {
      const x = fresh.get(p);
      const y = committed.get(p);
      if (!x || !y || !Buffer.from(x.bytes).equals(y.bytes) || modeDiffers(x, y)) diff.push(p);
    }
    for (const p of diff) console.log(`DERIVE ${p}`);
    return diff.length > 0 ? 1 : 0;
  } catch (e) {
    console.error(`check-drift: INDÉTERMINÉ — ${e.message}`);
    return 3;
  } finally {
    rmSync(tmp, { recursive: true, force: true });
  }
}

function cmdVerify(argv) {
  const a = parseArgs(argv, ['--dist', '--source-root', '--exceptions'], 0);
  if (a.error) return usageExit(a.error);
  const pluginRoot = resolve(a.opts['source-root'] || DEFAULT_PLUGIN);
  const dist = resolve(a.opts.dist || DEFAULT_DIST);
  try {
    if (!pathExists(dist) || !pathExists(join(dist, 'manifest.json'))) throw new Error(`dist ou manifeste absent (${dist})`);
    const cfg = loadConfig(MODULE_ROOT);
    const exceptions = a.opts.exceptions ? validateExceptions(JSON.parse(readText(resolve(a.opts.exceptions)))) : cfg.exceptions;
    const refus = verifyDist({
      distFiles: readTree(dist),
      manifest: JSON.parse(readText(join(dist, 'manifest.json'))),
      topology: cfg.topology,
      perimeter: cfg.perimeter,
      rules: cfg.rules,
      exceptions,
      snapshot: loadSnapshot(pluginRoot, cfg.perimeter),
      endContract: cfg.templates.endContract,
      endContractBase: cfg.templates.endContractBase,
    });
    for (const r of refus) console.log(`REFUS ${r.code} ${r.path} — ${r.detail}`);
    return refus.length > 0 ? 1 : 0;
  } catch (e) {
    console.error(`verify: INDÉTERMINÉ — ${e.message}`);
    return 3;
  }
}

function cmdConvert(argv) {
  const a = parseArgs(argv, ['--dist', '--source-root'], 1);
  if (a.error) return usageExit(a.error);
  const pluginRoot = resolve(a.opts['source-root'] || DEFAULT_PLUGIN);
  const dist = resolve(a.opts.dist || DEFAULT_DIST);
  const arg = a.pos[0];
  let realRoot;
  let realSrc;
  try {
    realRoot = realpathSync(pluginRoot);
    realSrc = realpathSync(arg);
  } catch (e) {
    console.error(`convert: ${arg} illisible — non mesuré`);
    return 3;
  }
  if (realSrc !== realRoot && !realSrc.startsWith(realRoot + sep)) {
    console.error(`convert: ${arg} hors de la racine source — non mesuré`);
    return 3;
  }
  const rel = relative(realRoot, realSrc).split(sep).join('/');
  const manifestPath = join(dist, 'manifest.json');
  if (!pathExists(manifestPath)) {
    console.error(`convert: manifeste absent (${manifestPath}) — non mesuré`);
    return 3;
  }
  let manifest;
  try {
    manifest = JSON.parse(readText(manifestPath));
  } catch {
    console.error('convert: manifeste illisible — non mesuré');
    return 3;
  }
  const home = findHomologue(manifest, `plugin/${rel}`);
  if (home === null) {
    console.error(`convert: ${rel} absent du manifeste — non mesuré`);
    return 3;
  }
  if (home.kind === 'composed') {
    console.error(`convert: ${rel} est une source composée dans ${home.composedInto}, sans homologue — non mesuré`);
    return 3;
  }
  try {
    const { files, report } = buildDist({ pluginRoot, moduleRoot: MODULE_ROOT });
    const out = files.get(home.target);
    if (!out) throw new Error(`sortie ${home.target} introuvable`);
    process.stdout.write(out.bytes);
    const digest = report.digests.get(home.target) || [];
    console.error(`${formatDigest(digest)}\nhomologue: ${home.target}`);
    return 0;
  } catch (e) {
    console.error(`convert: ${e.message}`);
    return 1;
  }
}

export function main(argv) {
  const [cmd, ...rest] = argv;
  if (cmd === 'generate') return cmdGenerate(rest);
  if (cmd === 'check-drift') return cmdCheckDrift(rest);
  if (cmd === 'verify') return cmdVerify(rest);
  if (cmd === 'convert') return cmdConvert(rest);
  return usageExit(cmd ? `sous-commande inconnue ${cmd}` : '');
}

if (isMainModule()) process.exitCode = main(process.argv.slice(2));
