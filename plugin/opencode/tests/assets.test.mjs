// assets.test.mjs — références, règles et scripts à plat (P90-D-07, P90-D-09, A-10).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { loadSnapshot } from '../generator/lib/fsutil.mjs';
import { loadRules, compileRewriter } from '../generator/lib/rewrite.mjs';
import { collectReferences, collectScripts } from '../generator/lib/assets.mjs';

const MODULE = fileURLToPath(new URL('../', import.meta.url));
const PLUGIN = fileURLToPath(new URL('../../', import.meta.url));
const perimeter = JSON.parse(readFileSync(`${MODULE}generator/perimeter.json`, 'utf8'));
const loaded = loadRules(JSON.parse(readFileSync(`${MODULE}generator/rules.json`, 'utf8')));
const OPTS = { rewriter: compileRewriter(loaded), noticeTriggers: loaded.noticeTriggers, noticeText: '<!-- vf-opencode-notice -->\nx\n<!-- /vf-opencode-notice -->' };
const SNAP = loadSnapshot(PLUGIN, perimeter);

test('scripts : ensemble égal à l\'ensemble recalculé depuis l\'instantané, copies fidèles', (t) => {
  const roots = new Set([...perimeter.modules, ...perimeter.extraDirs]);
  const expected = new Set();
  for (const k of SNAP.keys()) {
    const p = k.split('/');
    if (p.length === 3 && p[1] === 'scripts' && roots.has(p[0])) expected.add(`scripts/${p[2]}`);
  }
  for (const e of perimeter.engineScripts) expected.add(`scripts/${e.split('/').pop()}`);
  const out = collectScripts(SNAP, perimeter);
  t.diagnostic(`${out.size} scripts produits`);
  assert.deepEqual([...out.keys()].sort(), [...expected].sort());
  for (const [dist, f] of out) {
    const src = [...SNAP.keys()].find((k) => k.endsWith(`/${dist.slice('scripts/'.length)}`) && (k.includes('/scripts/') || perimeter.engineScripts.includes(k)));
    assert.ok(f.bytes.equals(SNAP.get(src).bytes), dist);
    assert.equal(f.executable, SNAP.get(src).executable, dist);
  }
});

test('scripts : collision de nom de base entre deux modules → erreur', () => {
  const snap = new Map(SNAP);
  snap.set('validator/scripts/driver-lock.sh', { bytes: Buffer.from('x'), executable: false });
  assert.throws(() => collectScripts(snap, perimeter), /assets: collision de nom de script/);
});

test('références : modules à agents, sous-dossiers, règles ; index exclus ; modules à SKILL.md racine absents', () => {
  const refs = collectReferences(SNAP, perimeter, OPTS);
  for (const p of [
    'references/conductor-references/team-kernel.md',
    'references/dev-orchestrator-references/mission-flow.md',
    'references/design-orchestrator-references/templates/DESIGN.md',
    'references/software-architecture-rules/production-code-architecture.md',
  ]) assert.ok(refs.has(p), p);
  assert.ok(!refs.has('references/dev-orchestrator-references/gsd-skills-index.md'));
  assert.ok(!refs.has('references/dev-orchestrator-references/gsd-capabilities-index.md'));
  for (const mod of ['planning-core', 'consolidator', 'infrastructure-audit', 'audit-architecture', 'software-architecture']) {
    assert.ok(![...refs.keys()].some((k) => k.startsWith(`references/${mod}-references/`)), mod);
  }
  for (const p of refs.keys()) assert.ok(!p.split('/').includes('tests'), p);
});
