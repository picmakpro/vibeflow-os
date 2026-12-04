// paths.test.mjs — S4 de la revue 90, décision OC-D-21 : les textes générés désignent les ACTIFS du plugin par
// `${VF_OPENCODE_ROOT}/dist/…` et laissent les DONNÉES du lab au chemin que lisent les scripts copiés octet pour octet
// (`.claude/memory`, `.claude/agent-memory`, `archive.allowlist`…). Aucune matérialisation sous `.opencode/`.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { loadRules, compileRewriter } from '../generator/lib/rewrite.mjs';
import { readTree, loadSnapshot } from '../generator/lib/fsutil.mjs';
import { loadConfig } from '../generator/build.mjs';
import { verifyDist } from '../generator/lib/verify.mjs';
import { MODULE, PLUGIN } from './agents-fixture.mjs';

const rw = compileRewriter(loadRules(JSON.parse(readFileSync(fileURLToPath(new URL('../generator/rules.json', import.meta.url)), 'utf8'))));
const one = (s) => rw.rewriteLine(s);
const DIST = readTree(`${MODULE}dist`);
const texts = () => [...DIST].filter(([p]) => !p.startsWith('scripts/') && p !== 'manifest.json').map(([p, f]) => [p, f.bytes.toString('utf8')]);
const lineHits = (re) => {
  const hits = [];
  for (const [p, t] of texts()) t.split('\n').forEach((l, i) => re.test(l) && hits.push(`${p}:${i + 1}`));
  return hits;
};

test('OC-D-21 : aucun texte de dist/ ne cite .opencode/scripts, .opencode/references ni .opencode/memory', () => {
  assert.deepEqual(lineHits(/\.opencode\/scripts/), []);
  assert.deepEqual(lineHits(/\.opencode\/references/), []);
  assert.deepEqual(lineHits(/\.opencode\/memory/), []);
});

test('OC-D-21 : le générateur ne réécrit .claude/ en .opencode/ pour aucun chemin (actifs par la racine, données inchangées)', () => {
  assert.deepEqual(lineHits(/\.opencode\//), []);
});

test('OC-D-21 : actifs du plugin par ${VF_OPENCODE_ROOT}/dist/…', () => {
  assert.equal(one('bash .claude/scripts/reindex.sh --all'), 'bash ${VF_OPENCODE_ROOT}/dist/scripts/reindex.sh --all');
  assert.equal(one('.claude/agents/conductor-references/team-kernel.md'), '${VF_OPENCODE_ROOT}/dist/references/conductor-references/team-kernel.md');
  assert.equal(
    one('.claude/skills/consolidator/references/templates-memoire/'),
    '${VF_OPENCODE_ROOT}/dist/skills/consolidator/references/templates-memoire/',
  );
});

test('OC-D-21 : données du lab au chemin que lisent les scripts', () => {
  for (const s of [
    '.claude/memory/DECISIONS.md',
    '.claude/memory.backup-pre-consolidator',
    '.claude/agent-memory/vf-coder/MEMORY.md',
    '.claude/scripts/archive.allowlist',
    '.claude/scripts/.vibeflow-installed',
    '.claude/scripts/registers.conf.sh',
    '.claude/settings.json',
    '.claude/rules/_draft/x.md',
    '.claude/skills/mon-skill/SKILL.md',
    '.claude/agents/mon-agent.md',
    '.claude/gsd-core/bin/gsd-tools.cjs',
    '.claude/logs/archive.log',
  ]) {
    assert.equal(one(s), s, s);
  }
});

test('OC-D-21 : la donnée du dossier des scripts prime sur la règle des actifs (ordre prouvé)', () => {
  const loaded = loadRules(JSON.parse(readFileSync(fileURLToPath(new URL('../generator/rules.json', import.meta.url)), 'utf8')));
  const swapped = loaded.rules.slice();
  const a = swapped.findIndex((r) => r.id === 'R4a');
  const b = swapped.findIndex((r) => r.id === 'R4b');
  assert.ok(a >= 0 && b >= 0 && a < b);
  [swapped[a], swapped[b]] = [swapped[b], swapped[a]];
  assert.notEqual(compileRewriter(swapped).rewriteLine('.claude/scripts/archive.allowlist'), one('.claude/scripts/archive.allowlist'));
});

test('OC-D-21 : archive.allowlist est le même chemin dans dist/scripts/archive.sh et dans les textes', () => {
  const sh = DIST.get('scripts/archive.sh').bytes.toString('utf8');
  const m = /ALLOWLIST="\$\{ALLOWLIST:-([^}]+)\}"/.exec(sh);
  assert.ok(m, 'chemin par défaut introuvable dans archive.sh');
  const cited = [];
  for (const [p, t] of texts()) for (const x of t.match(/[A-Za-z0-9_.${}/-]*\/archive\.allowlist/g) || []) cited.push([p, x]);
  assert.ok(cited.length >= 2, 'le texte du consolidator cite le chemin');
  for (const [p, x] of cited) assert.equal(x, m[1], p);
});

function runGate(files) {
  const cfg = loadConfig(MODULE);
  return verifyDist({
    distFiles: files,
    manifest: JSON.parse(files.get('manifest.json').bytes.toString('utf8')),
    topology: cfg.topology,
    perimeter: cfg.perimeter,
    rules: cfg.rules,
    exceptions: cfg.exceptions,
    snapshot: loadSnapshot(PLUGIN, cfg.perimeter),
    endContract: cfg.templates.endContract,
    endContractBase: cfg.templates.endContractBase,
  });
}
const appended = (p, extra) => {
  const files = new Map(DIST);
  files.set(p, { bytes: Buffer.from(`${files.get(p).bytes.toString('utf8')}\n${extra}\n`, 'utf8'), executable: false });
  return files;
};
const P = 'references/conductor-references/team-kernel.md';

test('gate : témoin vert, et refus chemin-actif pour chacun des trois chemins interdits', () => {
  assert.deepEqual(runGate(new Map(DIST)).filter((r) => r.code === 'chemin-actif' || r.code === 'chemin-donnee'), []);
  for (const bad of ['.opencode/scripts/x.sh', '.opencode/references/x.md', '.opencode/memory/DECISIONS.md']) {
    const out = runGate(appended(P, `voir ${bad}`)).filter((r) => r.code === 'chemin-actif');
    assert.ok(out.some((r) => r.path === P), `${bad} : ${JSON.stringify(out)}`);
  }
});

test('gate : refus chemin-donnee quand un texte cite un autre chemin pour archive.allowlist que le script', () => {
  const out = runGate(appended('skills/consolidator/references/archivage.md', 'Liste : `.claude/archive.allowlist`')).filter((r) => r.code === 'chemin-donnee');
  assert.ok(out.some((r) => r.path === 'skills/consolidator/references/archivage.md'), JSON.stringify(out));
});

test('gate : le chemin par défaut du script illisible ne rend jamais un vert (refus chemin-donnee)', () => {
  const files = new Map(DIST);
  const f = files.get('scripts/archive.sh');
  files.set('scripts/archive.sh', { bytes: Buffer.from(f.bytes.toString('utf8').replace('ALLOWLIST="${ALLOWLIST:-', 'ALLOWLISTE="${ALLOWLISTE:-'), 'utf8'), executable: f.executable });
  const out = runGate(files).filter((r) => r.code === 'chemin-donnee');
  assert.ok(out.some((r) => r.path === 'scripts/archive.sh'), JSON.stringify(out));
});
