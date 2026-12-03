// skills.test.mjs — skills, tranche tracée de toute la conversion non-agent, 17 skills, annexes, bloc moteur.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { loadSnapshot } from '../generator/lib/fsutil.mjs';
import { loadRules, compileRewriter, NOTICE_OPEN, NOTICE_CLOSE, ENGINE_OPEN } from '../generator/lib/rewrite.mjs';
import { splitFrontmatter } from '../generator/lib/frontmatter.mjs';
import { planSkills, convertSkill, checkSkillForm } from '../generator/lib/skills.mjs';
import { convertCommands, SYNTH_BODY } from '../generator/lib/commands.mjs';
import { collectReferences, collectScripts } from '../generator/lib/assets.mjs';

const MODULE = fileURLToPath(new URL('../', import.meta.url));
const PLUGIN = fileURLToPath(new URL('../../', import.meta.url));
const perimeter = JSON.parse(readFileSync(`${MODULE}generator/perimeter.json`, 'utf8'));
const loaded = loadRules(JSON.parse(readFileSync(`${MODULE}generator/rules.json`, 'utf8')));
const rewriter = compileRewriter(loaded);
const engineNoticeText = readFileSync(`${MODULE}generator/templates/notice-engine.md`, 'utf8');
const NOTICE = `${NOTICE_OPEN}\nnotice de test\n${NOTICE_CLOSE}`;
const SNAP = loadSnapshot(PLUGIN, perimeter);
const OPTS = {
  rewriter,
  noticeTriggers: loaded.noticeTriggers,
  noticeText: NOTICE,
  engineNoticeText,
  engineNoticeSkills: perimeter.engineNoticeSkills,
};
const PLAN = planSkills(SNAP, perimeter);
const bytes = (s) => ({ bytes: Buffer.from(s), executable: false });
const srcText = (rel) => readFileSync(PLUGIN + rel, 'utf8');

test('tranche tracée : un skill, une commande source, une synthétisée, une référence, un script', () => {
  // skill vf-dev : frontmatter identique octet pour octet, corps réécrit sans changer le nombre de lignes
  const entry = PLAN.find((e) => e.id === 'vf-dev');
  const out = convertSkill(entry, SNAP, OPTS).files.get('skills/vf-dev/SKILL.md').bytes.toString('utf8');
  const src = srcText('dev-orchestrator/skills/vf-dev/SKILL.md');
  const sp = splitFrontmatter(src);
  const op = splitFrontmatter(out);
  assert.deepEqual(op.fmLines, sp.fmLines);
  const noticeLines = needsNoticeLines(out);
  assert.equal(op.body.replace(/\n+$/, '').split('\n').length - noticeLines, sp.body.replace(/\n+$/, '').split('\n').length);
  // commande source
  const cmds = convertCommands(SNAP, perimeter, PLAN.map((e) => e.id), OPTS);
  const planning = cmds.files.get('commands/vf-planning.md').bytes.toString('utf8');
  const descLine = srcText('commands/vf-planning.md').split('\n').find((l) => l.startsWith('description:'));
  assert.ok(planning.startsWith(`---\n${descLine}\n---\n`));
  assert.ok(!planning.includes('argument-hint'));
  assert.ok(cmds.registry.find((r) => r.target === 'commands/vf-planning.md').losses.includes('argument-hint'));
  // commande synthétisée
  const dev = cmds.files.get('commands/vf-dev.md').bytes.toString('utf8');
  assert.equal(dev, `---\ndescription: "Charge et suit le skill vf-dev de VibeFlow."\nagent: vibeflow\n---\n${SYNTH_BODY('vf-dev')}`);
  assert.ok(dev.endsWith("Charge le skill `vf-dev` avec l'outil `skill`, puis suis-le.\nDemande : $ARGUMENTS\n"));
  // référence et script
  const refs = collectReferences(SNAP, perimeter, OPTS);
  assert.ok(refs.has('references/conductor-references/team-kernel.md'));
  const scripts = collectScripts(SNAP, perimeter);
  const drv = scripts.get('scripts/driver-lock.sh');
  assert.ok(drv.bytes.equals(SNAP.get('conductor/scripts/driver-lock.sh').bytes));
  assert.equal(drv.executable, SNAP.get('conductor/scripts/driver-lock.sh').executable);
});

function needsNoticeLines(text) {
  const lines = text.split('\n');
  const i = lines.indexOf(NOTICE_OPEN);
  if (i < 0) return 0;
  return lines.indexOf(NOTICE_CLOSE) - i + 2;
}

test('planSkills : 17 entrées triées, deux renommages', (t) => {
  assert.equal(PLAN.length, 17);
  t.diagnostic(`17 skills : ${PLAN.map((e) => e.id).join(', ')}`);
  assert.deepEqual(PLAN.map((e) => e.id), PLAN.map((e) => e.id).slice().sort());
  const renamed = PLAN.filter((e) => e.renamedFrom).map((e) => `${e.id}<-${e.renamedFrom}`).sort();
  assert.deepEqual(renamed, ['vf-planning<-planning-core', 'vibeflow-install<-installer']);
});

test('annexes : références du skill racine, scripts et fichiers non Markdown fidèles', () => {
  const by = (id) => convertSkill(PLAN.find((e) => e.id === id), SNAP, OPTS).files;
  const planning = by('vf-planning');
  assert.ok(planning.has('skills/vf-planning/references/GUIDE.md'));
  assert.ok(planning.has('skills/vf-planning/references/templates/config.template.json'));
  const sc = by('skill-creator');
  for (const f of ['scripts/run_eval.py', 'eval-viewer/viewer.html', 'assets/eval_review.html', 'LICENSE.txt', 'agents/grader.md']) {
    assert.ok(sc.has(`skills/skill-creator/${f}`), f);
  }
  const lab = by('vf-new-lab');
  assert.equal(lab.get('skills/vf-new-lab/scripts/proportion-capabilities.sh').executable, true);
  for (const [path, f] of sc) {
    if (path.endsWith('.md')) continue;
    const src = SNAP.get(`skill-creator/skills/skill-creator/${path.slice('skills/skill-creator/'.length)}`);
    assert.ok(f.bytes.equals(src.bytes), path);
    assert.equal(f.executable, src.executable, path);
  }
});

test('skill-creator : 494 lignes inchangées, aucun bloc inséré', () => {
  const out = convertSkill(PLAN.find((e) => e.id === 'skill-creator'), SNAP, OPTS).files.get('skills/skill-creator/SKILL.md').bytes.toString('utf8');
  const src = srcText('skill-creator/skills/skill-creator/SKILL.md');
  assert.equal(out.split('\n').length, src.split('\n').length);
  assert.ok(!out.includes(NOTICE_OPEN) && !out.includes(ENGINE_OPEN));
});

test('bloc moteur : exactement sur les 4 skills désignés, juste après le frontmatter (ou la notice)', () => {
  for (const e of PLAN) {
    const text = convertSkill(e, SNAP, OPTS).files.get(`skills/${e.id}/SKILL.md`).bytes.toString('utf8');
    const engine = perimeter.engineNoticeSkills.includes(e.id);
    assert.equal(text.includes(ENGINE_OPEN), engine, e.id);
    if (engine) {
      const lines = text.split('\n');
      const fmEnd = lines.indexOf('---', 1);
      let k = fmEnd + 1;
      if (lines[k] === NOTICE_OPEN) k = lines.indexOf(NOTICE_CLOSE) + 2;
      assert.equal(lines[k], ENGINE_OPEN, e.id);
    }
  }
});

test('checkSkillForm : 501 lignes, nom divergent, et les 17 skills conformes', () => {
  const fm = '---\nname: vf-dev\ndescription: "x"\n---\n';
  assert.ok(checkSkillForm('skills/vf-dev/SKILL.md', `${fm}${'l\n'.repeat(501)}`).some((r) => r.code === 'skill-lignes'));
  assert.ok(checkSkillForm('skills/vf-dev/SKILL.md', fm.replace('vf-dev', 'autre')).some((r) => r.code === 'skill-nom'));
  assert.deepEqual(checkSkillForm('skills/vf-dev/SKILL.md', `${fm}corps\n`), []);
  for (const e of PLAN) {
    const text = convertSkill(e, SNAP, OPTS).files.get(`skills/${e.id}/SKILL.md`).bytes.toString('utf8');
    assert.deepEqual(checkSkillForm(`skills/${e.id}/SKILL.md`, text), [], e.id);
  }
});

test('collision d\'identifiants et name hostile : erreurs nommées', () => {
  const snap = new Map(SNAP);
  snap.set('conductor/skills/doublon/SKILL.md', bytes('---\nname: vf-dev\ndescription: "x"\n---\n'));
  assert.throws(() => planSkills(snap, perimeter), /identifiant "vf-dev" en collision/);
  const evil = new Map(SNAP);
  evil.set('conductor/skills/evil/SKILL.md', bytes('---\nname: ../evil\ndescription: "x"\n---\n'));
  assert.throws(() => planSkills(evil, perimeter), /name invalide/);
  assert.throws(() => planSkills(SNAP, { ...perimeter, expected: { ...perimeter.expected, skills: 18 } }), /attendus/);
});
