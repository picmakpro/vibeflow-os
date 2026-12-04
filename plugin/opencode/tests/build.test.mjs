// build.test.mjs — génération de bout en bout dans un dossier temporaire (P90-D-07, P90-D-08, OCED-02/05/10).
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync, readdirSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { buildDist } from '../generator/build.mjs';
import { readTree, loadSnapshot, sha256Hex } from '../generator/lib/fsutil.mjs';
import { convertSubagent } from '../generator/lib/agents.mjs';
import { perimeter, topology, loaded, rewriter, templates, snapshot, plan, MODULE, PLUGIN } from './agents-fixture.mjs';

const CLI = `${MODULE}generator/cli.mjs`;
const run = (...args) => spawnSync(process.execPath, [CLI, ...args], { encoding: 'utf8' });
let BUILD;
const dirs = [];
function tmp() {
  const d = mkdtempSync(join(tmpdir(), 'vf-oc-build-'));
  dirs.push(d);
  return d;
}
before(() => {
  BUILD = buildDist({ pluginRoot: PLUGIN, moduleRoot: MODULE });
});
test.after(() => dirs.forEach((d) => rmSync(d, { recursive: true, force: true })));

test('tranche : agents/vf-reviewer.md égale la conversion directe', () => {
  const g = plan.generated.find((x) => x.id === 'vf-reviewer');
  const direct = convertSubagent({
    id: g.id,
    sourceRel: g.source,
    sourceText: snapshot.get(g.source).bytes.toString('utf8'),
    topology,
    perimeter,
    rewriter,
    noticeTriggers: loaded.noticeTriggers,
    templates: { notice: templates.notice, endContract: templates.endContract, endContractBase: templates.endContractBase },
  }).text;
  assert.equal(BUILD.files.get('agents/vf-reviewer.md').bytes.toString('utf8'), direct);
});

test('generate deux fois : arbres identiques (chemins, octets, mode)', () => {
  const a = tmp();
  const b = tmp();
  const r1 = run('generate', '--out', join(a, 'o'));
  const r2 = run('generate', '--out', join(b, 'o'));
  assert.equal(r1.status, 0, r1.stderr);
  assert.equal(r2.status, 0, r2.stderr);
  const t1 = readTree(join(a, 'o'));
  const t2 = readTree(join(b, 'o'));
  assert.deepEqual([...t1.keys()], [...t2.keys()]);
  for (const [k, f] of t1) {
    assert.ok(f.bytes.equals(t2.get(k).bytes), k);
    assert.equal(f.executable, t2.get(k).executable, k);
  }
  // l'arbre écrit égale la sortie en mémoire
  assert.deepEqual([...t1.keys()], [...BUILD.files.keys()].sort());
});

const list = (prefix) => [...BUILD.files.keys()].filter((p) => p.startsWith(prefix));

test('comptes : 9 agents, 17 skills, 16 commandes dont 3 natives, 4 rôles', () => {
  assert.deepEqual(
    list('agents/').map((p) => p.slice(7, -3)).sort(),
    ['skill-creator', 'vf-auditer', 'vf-coder', 'vf-crafter', 'vf-design-judge', 'vf-reviewer', 'vibeflow', 'vibeflow-conductor', 'vibeflow-validator'],
  );
  assert.equal(new Set(list('skills/').map((p) => p.split('/')[1])).size, 17);
  assert.equal(list('commands/').length, 16);
  for (const n of ['vf-init', 'vf-models', 'vf-model-probe']) assert.ok(BUILD.files.has(`commands/${n}.md`), n);
  assert.deepEqual(list('references/opencode-roles/').map((p) => p.split('/').pop()).sort(), ['design-head.md', 'design-manager.md', 'dev-manager.md', 'head.md']);
  for (const c of Object.keys(perimeter.composed)) assert.ok(!BUILD.files.has(`agents/${c}.md`), c);
});

test('rien hors périmètre ni de dossier tests/', () => {
  const banned = /cockpit|vf-business|vf-content|vf-growth|vf-product|kpi|mobile-test|statusline/;
  for (const p of BUILD.files.keys()) {
    assert.ok(!banned.test(p), p);
    assert.ok(!p.split('/').includes('tests'), p);
  }
});

test('manifeste : 12 agents (8 cibles + 4 composés), chemins relatifs, files exact', () => {
  const m = BUILD.manifest;
  assert.equal(m.agents.length, 12);
  assert.equal(m.agents.filter((a) => a.target).length, 8);
  assert.equal(m.agents.filter((a) => a.composedInto === 'vibeflow').length, 4);
  for (const a of m.agents) assert.ok(a.source.startsWith('plugin/'));
  const text = JSON.stringify(m);
  assert.ok(!/"\/|\\\\|\/Users\//.test(text.replace(/"\/"/g, '')));
  const written = [...BUILD.files.keys()].filter((p) => p !== 'manifest.json').sort();
  assert.deepEqual(m.files.map((f) => f.path), written);
  for (const f of m.files) {
    const x = BUILD.files.get(f.path);
    assert.equal(f.sha256, sha256Hex(x.bytes), f.path);
    assert.equal(f.mode, x.executable ? '755' : '644', f.path);
  }
});

test('textes générés : LF, un seul \\n final, aucun chemin de machine', () => {
  for (const [p, f] of BUILD.files) {
    if (!p.endsWith('.md')) continue;
    const s = f.bytes.toString('utf8');
    assert.ok(!s.includes('\r'), p);
    assert.ok(s.endsWith('\n') && !s.endsWith('\n\n'), p);
    assert.ok(!/\/(Users|home)\/[A-Za-z0-9._-]+\//.test(s), p);
  }
});

test('les sources ne sont jamais écrites : empreintes avant = après', () => {
  const before = loadSnapshot(PLUGIN, perimeter);
  const d = tmp();
  assert.equal(run('generate', '--out', join(d, 'o')).status, 0);
  const after = loadSnapshot(PLUGIN, perimeter);
  assert.deepEqual([...after.keys()], [...before.keys()]);
  for (const [k, f] of before) assert.equal(sha256Hex(f.bytes), sha256Hex(after.get(k).bytes), k);
});

test('generate refuse un dossier non géré ou protégé, sans rien effacer', () => {
  const d = tmp();
  const target = join(d, 'precieux');
  writeFileSync(target + '.txt', 'x');
  const sub = join(d, 'dossier');
  rmSync(sub, { recursive: true, force: true });
  // dossier non vide sans manifest.json
  const mk = spawnSync('mkdir', ['-p', sub]);
  assert.equal(mk.status, 0);
  writeFileSync(join(sub, 'a.txt'), 'garde-moi');
  const r = run('generate', '--out', sub);
  assert.equal(r.status, 1);
  assert.match(r.stderr, /manifest\.json|non vide/);
  assert.deepEqual(readdirSync(sub), ['a.txt']);
  const r2 = run('generate', '--out', PLUGIN);
  assert.equal(r2.status, 1);
  assert.ok(existsSync(join(PLUGIN, 'conductor')));
  assert.equal(run('generate', '--bogus').status, 2);
  assert.equal(run('generate', '--out').status, 2);
  assert.equal(run('nimporte').status, 2);
});
