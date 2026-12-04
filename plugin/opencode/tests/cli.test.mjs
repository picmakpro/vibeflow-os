// cli.test.mjs — sous-commandes check-drift (moteur du gate de dérive) et convert (moteur du gate de fidélité).
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, cpSync, appendFileSync, chmodSync, writeFileSync, unlinkSync, mkdirSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { readTree } from '../generator/lib/fsutil.mjs';

const MODULE = fileURLToPath(new URL('../', import.meta.url));
const PLUGIN = fileURLToPath(new URL('../../', import.meta.url));
const CLI = `${MODULE}generator/cli.mjs`;
const run = (...args) => spawnSync(process.execPath, [CLI, ...args], { encoding: 'utf8' });
let ROOT;
let REF;
before(() => {
  ROOT = mkdtempSync(join(tmpdir(), 'vf-oc-cli-'));
  REF = join(ROOT, 'ref');
  const r = run('generate', '--out', REF);
  assert.equal(r.status, 0, r.stderr);
});
after(() => rmSync(ROOT, { recursive: true, force: true }));

function copyRef(name) {
  const d = join(ROOT, name);
  cpSync(REF, d, { recursive: true });
  return d;
}

test('check-drift : vert sur le dossier généré, sans ligne DERIVE', () => {
  const r = run('check-drift', '--dist', REF);
  assert.equal(r.status, 0, r.stderr);
  assert.ok(!r.stdout.includes('DERIVE'));
});

test('check-drift : ligne ajoutée, fichier supprimé, fichier ajouté, mode changé → DERIVE nommé et trié', () => {
  const d = copyRef('mut');
  appendFileSync(join(d, 'agents/vf-coder.md'), 'ligne en plus\n');
  unlinkSync(join(d, 'agents/vf-reviewer.md'));
  writeFileSync(join(d, 'agents/intrus.md'), 'x');
  chmodSync(join(d, 'commands/vf-audit.md'), 0o755);
  const r = run('check-drift', '--dist', d);
  assert.equal(r.status, 1);
  assert.deepEqual(r.stdout.trim().split('\n'), [
    'DERIVE agents/intrus.md',
    'DERIVE agents/vf-coder.md',
    'DERIVE agents/vf-reviewer.md',
    'DERIVE commands/vf-audit.md',
  ]);
});

test('check-drift : indéterminé (source ou dist absents) → 3 ; drapeau inconnu → 2', () => {
  const r = run('check-drift', '--dist', REF, '--source-root', join(ROOT, 'inexistant'));
  assert.equal(r.status, 3);
  assert.match(r.stderr, /INDÉTERMINÉ/);
  assert.equal(run('check-drift', '--dist', join(ROOT, 'absent')).status, 3);
  assert.equal(run('check-drift', '--nimporte', 'x').status, 2);
});

test('convert : vf-coder → corps = fichier généré, digest et homologue sur stderr', () => {
  const r = run('convert', `${PLUGIN}dev-orchestrator/agents/vf-coder.md`, '--dist', REF);
  assert.equal(r.status, 0, r.stderr);
  assert.equal(r.stdout, readTree(REF).get('agents/vf-coder.md').bytes.toString('utf8'));
  for (const needle of ['description: PRESERVED', 'tools: MAPPED', 'memory: DEGRADED', 'model: LOST', 'homologue: agents/vf-coder.md']) {
    assert.ok(r.stderr.includes(needle), needle);
  }
});

test('convert : skill renommé et commande avec argument-hint perdu', () => {
  const s = run('convert', `${PLUGIN}planning-core/SKILL.md`, '--dist', REF);
  assert.equal(s.status, 0, s.stderr);
  assert.ok(s.stderr.includes('homologue: skills/vf-planning/SKILL.md'));
  const c = run('convert', `${PLUGIN}commands/vf-audit.md`, '--dist', REF);
  assert.equal(c.status, 0, c.stderr);
  assert.ok(c.stderr.includes('homologue: commands/vf-audit.md') && c.stderr.includes('argument-hint: LOST'));
});

test('convert : composée, hors racine, hors manifeste, manifeste absent → 3, stdout vide', () => {
  const composed = run('convert', `${PLUGIN}dev-orchestrator/AGENT.md`, '--dist', REF);
  assert.equal(composed.status, 3);
  assert.equal(composed.stdout, '');
  assert.ok(composed.stderr.includes('composée') && composed.stderr.includes('non mesuré'));
  const out = join(ROOT, 'hors');
  mkdirSync(out);
  cpSync(`${PLUGIN}dev-orchestrator/agents/vf-coder.md`, join(out, 'vf-coder.md'));
  const hors = run('convert', join(out, 'vf-coder.md'), '--dist', REF);
  assert.equal(hors.status, 3);
  assert.equal(hors.stdout, '');
  assert.ok(hors.stderr.includes('non mesuré'));
  const nomanifest = run('convert', `${PLUGIN}dev-orchestrator/agents/vf-coder.md`, '--dist', out);
  assert.equal(nomanifest.status, 3);
  const unknown = run('convert', `${PLUGIN}cockpit/module.json`, '--dist', REF);
  assert.equal(unknown.status, 3);
  assert.equal(unknown.stdout, '');
  assert.equal(run('convert').status, 2);
});

test('aucun utilitaire externe de comparaison dans le CLI', () => {
  const src = readTree(`${MODULE}generator`).get('cli.mjs').bytes.toString('utf8');
  assert.ok(!/spawn|execSync|execFile/.test(src));
});
