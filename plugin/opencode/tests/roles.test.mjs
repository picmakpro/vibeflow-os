// roles.test.mjs — S1 et S5 de la revue 90 : les rôles composés dans le primaire `vibeflow` ne sont jamais des
// agents à dispatcher (un dispatch devient une bascule de rôle) et leurs noms réécrits restent distincts
// (`vibeflow/head`, `vibeflow/dev-manager`, …), jamais « vibeflow ou vibeflow ».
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
const mdTexts = () => [...DIST].filter(([p]) => !p.startsWith('scripts/') && p !== 'manifest.json').map(([p, f]) => [p, f.bytes.toString('utf8')]);

test('S1 : un dispatch vers un rôle composé devient une bascule de rôle, jamais subagent(...)', () => {
  for (const [src, label] of [
    ['vibeflow-head', 'vibeflow/head'],
    ['vf-dev-manager', 'vibeflow/dev-manager'],
    ['vibeflow-design', 'vibeflow/design-head'],
    ['vf-design-manager', 'vibeflow/design-manager'],
  ]) {
    for (const verbe of ['Task', 'Agent']) {
      const out = one(`${verbe}(${src})`);
      assert.match(out, /^bascule de rôle/, out);
      assert.ok(out.includes(label), out);
      assert.ok(!out.includes('subagent('), out);
    }
  }
  // un dispatch vers un vrai agent reste un dispatch
  assert.equal(one('Task(vf-coder)'), 'subagent(vf-coder)');
  assert.equal(one('Task(vibeflow-validator)'), 'subagent(vibeflow-validator)');
});

test('S1 : zéro subagent(vibeflow) ni subagent(<rôle composé>) dans les textes de dist/', () => {
  const re = /subagent\((?:vibeflow-head|vf-dev-manager|vibeflow-design|vf-design-manager|vibeflow)(?![A-Za-z0-9_-])/;
  const hits = mdTexts().filter(([, t]) => re.test(t)).map(([p]) => p);
  assert.deepEqual(hits, []);
});

test('S1 : le gate de forme refuse un dispatch vers le primaire ou un rôle composé (dispatch-role)', () => {
  const cfg = loadConfig(MODULE);
  const snapshot = loadSnapshot(PLUGIN, cfg.perimeter);
  const run = (files) =>
    verifyDist({
      distFiles: files,
      manifest: JSON.parse(files.get('manifest.json').bytes.toString('utf8')),
      topology: cfg.topology,
      perimeter: cfg.perimeter,
      rules: cfg.rules,
      exceptions: cfg.exceptions,
      snapshot,
      endContract: cfg.templates.endContract,
      endContractBase: cfg.templates.endContractBase,
    }).filter((r) => r.code === 'dispatch-role');
  assert.deepEqual(run(new Map(DIST)), []);
  for (const cible of ['vibeflow', 'vibeflow-head', 'vf-dev-manager', 'vibeflow-design', 'vf-design-manager']) {
    const files = new Map(DIST);
    const p = 'references/dev-orchestrator-references/head-governance.md';
    const t = files.get(p).bytes.toString('utf8');
    files.set(p, { bytes: Buffer.from(`${t}\nl'équipe : \`subagent(${cible})\`\n`, 'utf8'), executable: false });
    const out = run(files);
    assert.ok(out.some((r) => r.path === p), `${cible} : ${JSON.stringify(out)}`);
  }
  // témoin : un dispatch vers un vrai agent dont le nom commence par vibeflow- n'est pas refusé
  const ok = new Map(DIST);
  const p = 'references/dev-orchestrator-references/head-governance.md';
  ok.set(p, { bytes: Buffer.from(`${ok.get(p).bytes.toString('utf8')}\n\`subagent(vibeflow-validator)\`\n`, 'utf8'), executable: false });
  assert.deepEqual(run(ok), []);
});

test('S5 : les rôles réécrits sont distincts (R14)', () => {
  assert.equal(one('vibeflow-head et vf-design-manager'), 'vibeflow/head et vibeflow/design-manager');
  assert.equal(one('`vf-dev-manager` exclut `vf-design-manager`'), '`vibeflow/dev-manager` exclut `vibeflow/design-manager`');
  assert.equal(one('vf-dev-managers'), 'vf-dev-managers');
  assert.equal(one('xvibeflow-head'), 'xvibeflow-head');
  assert.equal(one('vibeflow-design-judge'), 'vibeflow-design-judge');
});

test('S5 : aucune formulation « vibeflow ou vibeflow » (deux fois le même nom accolé) dans dist/', () => {
  const re = /`vibeflow`(?:[ ,/]+(?:ou|et|exclut|ni|vs)?[ ]*)`vibeflow`|`vibeflow`, ou `vibeflow`/;
  const hits = [];
  for (const [p, t] of mdTexts()) {
    t.split('\n').forEach((l, i) => {
      if (re.test(l)) hits.push(`${p}:${i + 1}`);
    });
  }
  assert.deepEqual(hits, []);
});

test('S5 : la note de modèle des agents renvoie au profil (OC-D-08), plus de « tournent en opus »', () => {
  const t = DIST.get('references/dev-orchestrator-references/GSD-PIPELINE.md').bytes.toString('utf8');
  assert.ok(!/tournent en `opus`/.test(t));
  assert.ok(/OC-D-08/.test(t));
});
