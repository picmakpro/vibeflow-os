// dist-redaction.test.mjs — correction ciblée fix-90b (re-revue de la Phase 90, OC-D-22) : neuf propriétés du texte généré
// et de son gate de forme. Chaque test lit l'arbre COMMITTÉ de dist/ (ou fabrique un défaut dans une copie en mémoire) :
// une propriété qui n'est plus tenue rougit ici, avant le gate de dérive.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { readTree, loadSnapshot } from '../generator/lib/fsutil.mjs';
import { loadConfig } from '../generator/build.mjs';
import { verifyDist } from '../generator/lib/verify.mjs';
import { findResiduals } from '../generator/lib/rewrite.mjs';
import { MODULE, PLUGIN } from './agents-fixture.mjs';

const cfg = loadConfig(MODULE);
const SNAP = loadSnapshot(PLUGIN, cfg.perimeter);
const DIST = readTree(`${MODULE}dist`);
const txt = (p) => DIST.get(p).bytes.toString('utf8');
const REF = 'references/dev-orchestrator-references/';
const args = (files) => ({
  distFiles: files,
  manifest: JSON.parse(files.get('manifest.json').bytes.toString('utf8')),
  topology: cfg.topology,
  perimeter: cfg.perimeter,
  rules: cfg.rules,
  exceptions: cfg.exceptions,
  snapshot: SNAP,
  endContract: cfg.templates.endContract,
  endContractBase: cfg.templates.endContractBase,
});
// copie de dist/ où `edit` transforme le texte d'un fichier ; rend les refus du gate de forme
const refusAvec = (path, edit) => {
  const files = new Map(DIST);
  files.set(path, { bytes: Buffer.from(edit(txt(path)), 'utf8'), executable: false });
  return verifyDist(args(files));
};
const codes = (refus) => [...new Set(refus.map((r) => r.code))].sort();
const mdTexts = () => [...DIST].filter(([p]) => !p.startsWith('scripts/') && p.endsWith('.md')).map(([p, f]) => [p, f.bytes.toString('utf8')]);
const hits = (re, skip = () => false) => {
  const out = [];
  for (const [p, t] of mdTexts()) t.split('\n').forEach((l, i) => { if (!skip(l) && re.test(l)) out.push(`${p}:${i + 1}`); });
  return out;
};

// ── 1. une négation sur un dispatch de rôle ne cite jamais la bascule comme chose interdite ────────────────────────
test('P1 : head-governance ne présente jamais « bascule de rôle » comme l\'objet d\'une interdiction', () => {
  const neg = /(?:jamais|interdit|évit\w+|ne (?:doit|peut) pas|pas de)[^`\n]*\(`?bascule de rôle vers/;
  assert.deepEqual(hits(neg), []);
  const l = txt(`${REF}head-governance.md`).split('\n').find((x) => x.includes('jamais dispatché lui-même comme sous-agent'));
  assert.ok(l, 'ligne B1 introuvable');
  assert.ok(!l.includes('bascule de rôle'), l);
  assert.match(l, /sous-agent/);
});

// ── 2. citations de fichiers d'agent ou de rôle : toutes résolues ──────────────────────────────────────────────────
test('P2 : plus aucune citation vibeflow/<rôle>.md ni agents/vibeflow/…, les rôles se lisent sous references/opencode-roles/', () => {
  assert.deepEqual(hits(/(?<![A-Za-z0-9_.-])(?:agents\/)?vibeflow\/[a-z-]+\.md/, (l) => l.includes('opencode-roles/')), []);
  for (const [p, n] of [[`${REF}mission-contracts.md`, 116], [`${REF}mission-contracts.md`, 366], [`${REF}mission-contracts.md`, 554], [`${REF}docs-flow.md`, 99], [`${REF}mission-flow.md`, 590]]) {
    assert.match(txt(p).split('\n')[n - 1], /references\/opencode-roles\/(?:dev|design)-manager\.md/, `${p}:${n}`);
  }
  const mc = txt(`${REF}mission-contracts.md`).split('\n');
  assert.match(mc[12] + mc[13], /references\/opencode-roles\/dev-manager\.md/);
  assert.match(mc[12] + mc[13], /references\/opencode-roles\/design-manager\.md/);
});

test('P2 : AGENT.md n\'existe pas dans dist/, plus aucune citation', () => {
  assert.deepEqual(hits(/(?<![A-Za-z0-9_-])AGENT\.md/), []);
});

test('P2 : le gate refuse une citation de fichier d\'agent ou de rôle absente (citation-fichier)', () => {
  const r = refusAvec(`${REF}mission-flow.md`, (s) => `${s}\nVoir \`vibeflow/dev-manager.md\` pour la suite.\n`);
  assert.ok(r.some((x) => x.code === 'citation-fichier' && x.path === `${REF}mission-flow.md`), JSON.stringify(r));
  const r2 = refusAvec(`${REF}mission-flow.md`, (s) => `${s}\nVoir \`AGENT.md\` pour la suite.\n`);
  assert.ok(r2.some((x) => x.code === 'citation-fichier'), JSON.stringify(r2));
  const ok = refusAvec(`${REF}mission-flow.md`, (s) => `${s}\nVoir \`references/opencode-roles/dev-manager.md\` et \`vf-coder.md\`.\n`);
  assert.deepEqual(codes(ok), []);
});

// ── 3. OC-D-22 (a) : garde chemin-donnee sur chaque famille labData, bornée ────────────────────────────────────────
test('P3a : une famille labData est bornée par / ou fin de mot (memory-old, memoryX, memory.bak refusés)', () => {
  const L = cfg.rules.labData;
  const res = (s) => findResiduals(s, cfg.rules.residualTokens, L).map((x) => x.line);
  assert.deepEqual(res('a .claude/memory-old/x'), [1]);
  assert.deepEqual(res('a .claude/memoryX'), [1]);
  assert.deepEqual(res('a .claude/memory.bak/x'), [1]);
  assert.deepEqual(res('a .claude/rules-draft/x'), [1]);
  assert.deepEqual(res('a .claude/settings.jsonc'), [1]);
  assert.deepEqual(res('a .claude/memory/DECISIONS.md, .claude/memory.\n.claude/memory\n`.claude/rules`'), []);
  assert.deepEqual(res('a .claude/agent-memory/vf-coder/MEMORY.md et .claude/logs/archive.log'), []);
  assert.deepEqual(res('a .claude/INFRASTRUCTURE_SNAPSHOT.md puis .claude/INFRASTRUCTURE_SNAPSHOTS_ARCHIVE/x.md et .claude/memory.backup-pre-consolidator/x'), []);
});

test('P3a : une donnée hors famille déclarée est un résidu (commands n\'a aucun lecteur)', () => {
  assert.ok(!cfg.rules.labData.some((p) => /^commands/.test(p)), 'la famille commands ne doit plus être déclarée');
  assert.deepEqual(findResiduals('a .claude/commands/x.md', cfg.rules.residualTokens, cfg.rules.labData).map((x) => x.line), [1]);
  assert.deepEqual(findResiduals('a .claude/inconnu/x', cfg.rules.residualTokens, cfg.rules.labData).map((x) => x.line), [1]);
});

test('P3a : le gate refuse sous le code chemin-donnee une citation de famille non bornée', () => {
  const r = refusAvec('skills/consolidator/references/archivage.md', (s) => `${s}\nSauvegarde : \`.claude/memory-old/DECISIONS.md\`\n`);
  assert.ok(r.some((x) => x.code === 'chemin-donnee' && x.path === 'skills/consolidator/references/archivage.md'), JSON.stringify(r));
  const r2 = refusAvec('skills/consolidator/references/archivage.md', (s) => `${s}\nSauvegarde : \`.claude/memoryX\`\n`);
  assert.ok(r2.some((x) => x.code === 'chemin-donnee'), JSON.stringify(r2));
  const r3 = refusAvec('skills/consolidator/references/archivage.md', (s) => `${s}\nDossier : \`.claude/inconnu/x\`\n`);
  assert.ok(r3.some((x) => x.code === 'residu'), JSON.stringify(r3));
});

test('P3a : la commande consolidator ne cite plus .claude/commands (aucun lecteur) ni .opencode/', () => {
  const l = txt('skills/consolidator/SKILL.md').split('\n').find((x) => x.includes('Trigger `/consolidator`'));
  assert.ok(l && l.includes('commande OpenCode') && !l.includes('.claude/commands') && !l.includes('.opencode/'), l);
});

test('P3a : le candidat 3 de gsd-run est écrit comme le lit gsd-run.sh (CLAUDE_CONFIG_DIR, repli $HOME/.claude)', () => {
  const sh = Buffer.from(DIST.get('scripts/gsd-run.sh').bytes).toString('utf8');
  assert.match(sh, /_user_dir="\$\{CLAUDE_CONFIG_DIR:-\}"/);
  assert.match(sh, /_user_dir="\$HOME\/\.claude"/);
  const l = txt(`${REF}mission-contracts.md`).split('\n').find((x) => x.includes('(scope user)') && x.includes('gsd-core/bin/gsd-tools.cjs'));
  assert.ok(l, 'candidat 3 introuvable');
  assert.match(l, /\$\{CLAUDE_CONFIG_DIR:-\$HOME\/\.claude\}\/gsd-core\/bin\/gsd-tools\.cjs/);
  assert.ok(!l.includes('OPENCODE_CONFIG_DIR'), l);
});

test('P3a : vf-update cite un seul chemin de .vibeflow-target (ni mélange .claude / .config/opencode)', () => {
  const l = txt('skills/vf-update/SKILL.md').split('\n').find((x) => x.includes('.vibeflow-target'));
  assert.ok(l);
  const found = l.match(/[~.$A-Za-z{}/_-]*\.vibeflow-target/g) || [];
  assert.deepEqual(found.map((x) => x.replace(/^.*?(?=\.claude\/)/, '')), ['.claude/scripts/.vibeflow-target', '.claude/scripts/.vibeflow-target']);
  assert.ok(!l.includes('.config/opencode'), l);
});

// ── 4. OC-D-22 (b) : toute cascade $S essaie ${VF_OPENCODE_ROOT}/dist/scripts en premier ───────────────────────────
test('P4 : mission-flow, rôles dev-manager et design-manager, vf-update : dist/scripts d\'abord', () => {
  const D = '${VF_OPENCODE_ROOT}/dist/scripts';
  assert.match(txt(`${REF}mission-flow.md`), new RegExp(`for d in "\\$\\{VF_OPENCODE_ROOT\\}/dist/scripts"`));
  assert.ok(!/Le lab courant PRIME/.test(txt(`${REF}mission-flow.md`)));
  const cascade = (t) => {
    const i = t.search(/premier existant\s+parmi/);
    assert.ok(i > 0);
    return t.slice(i, i + 400).match(/(?:\.\/\.claude\/scripts|\$HOME\/\.config\/opencode\/scripts|\$\{VF_OPENCODE_ROOT\}\/dist\/scripts)/);
  };
  assert.equal(cascade(txt('references/opencode-roles/dev-manager.md'))[0], D);
  assert.equal(cascade(txt('references/opencode-roles/design-manager.md'))[0], D);
  const vu = txt('skills/vf-update/SKILL.md');
  const i = vu.indexOf('premier existant) :');
  assert.equal(vu.slice(i).match(/(?:\.\/\.claude\/scripts|\$HOME\/\.config\/opencode\/scripts|\$\{VF_OPENCODE_ROOT\}\/dist\/scripts)/)[0], D);
});

test('P4 : le gate refuse une cascade dont le premier candidat n\'est pas dist/scripts (cascade-ordre)', () => {
  const bad = refusAvec(`${REF}mission-flow.md`, (s) => `${s}\nS="$( for d in "./.claude/scripts" "\${VF_OPENCODE_ROOT}/dist/scripts"; do\n`);
  assert.ok(bad.some((x) => x.code === 'cascade-ordre'), JSON.stringify(bad));
  const bad2 = refusAvec('skills/vf-update/SKILL.md', (s) => `${s}\npremier existant : \`$HOME/.config/opencode/scripts/\` → \`\${VF_OPENCODE_ROOT}/dist/scripts/\`.\n`);
  assert.ok(bad2.some((x) => x.code === 'cascade-ordre'), JSON.stringify(bad2));
  const ok = refusAvec(`${REF}mission-flow.md`, (s) => `${s}\nS="$( for d in "\${VF_OPENCODE_ROOT}/dist/scripts" "./.claude/scripts"; do\n`);
  assert.deepEqual(codes(ok), []);
});

// ── 5. OC-D-22 (c) : les skills de création/reconfiguration de lab gardent .claude/{agents,skills,commands} ─────────
test('P5 : vf-new-lab, vf-calibrate, vf-update, skill-creator gardent leurs chemins .claude/agents|skills|commands', () => {
  assert.match(txt('skills/vf-new-lab/SKILL.md'), /\.claude\/skills\/<nom>\//);
  assert.match(txt('skills/vf-new-lab/SKILL.md'), /\.claude\/agents\/<orchestrateur-metier>\.md/);
  assert.match(txt('skills/vf-new-lab/references/agent-command-incarnation.md'), /\.claude\/commands\/<agent>\.md/);
  assert.match(txt('skills/vf-calibrate/SKILL.md'), /--target \.claude\/agents/);
  assert.match(txt('skills/vf-update/SKILL.md'), /\.claude\/skills\|agents\|rules\|scripts/);
  assert.match(txt('agents/skill-creator.md'), /\.claude\/skills\/<skill-name>\//);
  assert.match(txt('skills/skill-creator-workflow/SKILL.md'), /\.claude\/skills\/<name>\//);
  assert.deepEqual(codes(verifyDist(args(new Map(DIST)))), []);
});

test('P5 : la garde des chemins .claude/{agents,skills,commands} tient par exception déclarée (sans elle : résidu)', () => {
  const sans = (chemin) => verifyDist({ ...args(new Map(DIST)), exceptions: cfg.exceptions.filter((e) => e.path !== chemin) });
  for (const chemin of ['skills/vf-new-lab/references/agent-command-incarnation.md', 'skills/vf-update/SKILL.md', 'skills/vf-calibrate/SKILL.md']) {
    const r = sans(chemin);
    assert.ok(r.some((x) => x.path === chemin && ['residu', 'chemin-donnee'].includes(x.code)), `${chemin} : ${JSON.stringify(r.slice(0, 3))}`);
  }
});

test('P5 : la limite est déclarée au README (hors v1, OC-D-22 c, mesure en Phase 93 R26)', () => {
  const r = readFileSync(`${MODULE}README.md`, 'utf8');
  assert.match(r, /OC-D-22 \(c\)/);
  assert.match(r, /\.claude\/\{agents,skills,commands\}/);
  assert.match(r, /R26/);
});

// ── 6. agents sans contrat de retour propre : schéma de base explicite ──────────────────────────────────────────────
test('P6 : skill-creator, vibeflow-conductor, vibeflow-validator écrivent le schéma de base, les autres non', () => {
  const base = /\{ "statut": "passed\|gaps_found\|human_needed\|blocked", "findings": \[\{ "action": "auto-fix\|no-op\|ask-user" \}\], "noeuds_debloques": \[/;
  for (const id of ['skill-creator', 'vibeflow-conductor', 'vibeflow-validator']) {
    const t = txt(`agents/${id}.md`);
    const foot = t.slice(t.indexOf('## Contrat de fin (édition OpenCode)'));
    assert.match(foot, base, id);
  }
  for (const id of ['vf-coder', 'vf-reviewer', 'vf-auditer', 'vf-crafter', 'vf-design-judge']) {
    const t = txt(`agents/${id}.md`);
    assert.ok(!base.test(t.slice(t.indexOf('## Contrat de fin (édition OpenCode)'))), id);
  }
});

test('P6 : le gate exige le pied de base pour ces trois agents (contrat-fin)', () => {
  const r = refusAvec('agents/skill-creator.md', (s) => s.replace(/\n- Ton dernier message[^\n]*/, '\n- Ton dernier message est ton rapport : il se termine par le bloc typé de ton contrat de retour (champs additionnels inclus).'));
  assert.ok(r.some((x) => x.code === 'contrat-fin' && x.path === 'agents/skill-creator.md'), JSON.stringify(r));
});

// ── 7. le gate refuse les restes de sonde Claude (S2) et de notation doublée (S5) ──────────────────────────────────
test('P7 : refus sonde-claude (S2) pour ToolSearch select:Agent,Task et « outil `Agent` figure »', () => {
  const a = refusAvec('agents/vf-coder.md', (s) => `${s}\nsonde \`ToolSearch\` \`select:Agent,Task\` : rien.\n`);
  assert.ok(a.some((x) => x.code === 'sonde-claude' && x.path === 'agents/vf-coder.md'), JSON.stringify(a));
  const b = refusAvec('agents/vf-coder.md', (s) => `${s}\nvérifie que l'outil \`Agent\` figure parmi tes outils.\n`);
  assert.ok(b.some((x) => x.code === 'sonde-claude'), JSON.stringify(b));
  const c = refusAvec('agents/vf-coder.md', (s) => `${s}\nvérifie que l'outil Agent figure parmi tes outils.\n`);
  assert.ok(c.some((x) => x.code === 'sonde-claude'), JSON.stringify(c));
});

test('P7 : refus notation-role (S5) pour « vibeflow ou vibeflow »', () => {
  const a = refusAvec('references/conductor-references/team-kernel.md', (s) => `${s}\nLe \`vibeflow\` ou \`vibeflow\` porte la mission.\n`);
  assert.ok(a.some((x) => x.code === 'notation-role'), JSON.stringify(a));
  const b = refusAvec('references/conductor-references/team-kernel.md', (s) => `${s}\nLe vibeflow ou vibeflow porte la mission.\n`);
  assert.ok(b.some((x) => x.code === 'notation-role'), JSON.stringify(b));
  const ok = refusAvec('references/conductor-references/team-kernel.md', (s) => `${s}\nLe \`vibeflow/head\` ou \`vibeflow/dev-manager\` porte la mission.\n`);
  assert.deepEqual(codes(ok), []);
});

test('P7 : le README des refus liste les codes ajoutés', () => {
  const r = readFileSync(`${MODULE}README.md`, 'utf8');
  for (const c of ['sonde-claude', 'notation-role', 'citation-fichier', 'cascade-ordre', 'dispatch-task']) assert.ok(r.includes(`\`${c}\``), c);
  assert.ok(/2[0-9] refus nommés/.test(r), 'nombre de refus nommés non mis à jour');
});

// ── 8. résidus : plus de réveil par un mécanisme absent, plus de Task comme outil de dispatch ──────────────────────
test('P8 : mission-flow n\'ordonne plus de réveil (étape 2, étape 3, orphelins)', () => {
  const t = txt(`${REF}mission-flow.md`);
  assert.ok(!/Réveiller l'agent coupé/.test(t));
  assert.ok(!/réveillé par/.test(t));
  assert.ok(!/le réveil échoue/.test(t));
  assert.ok(!/fin-de-tour` vers son/.test(t));
  assert.ok(!/si `fin-de-tour` n'est pas fourni/.test(t));
  assert.match(t, /Pas de réveil sous OpenCode/);
});

test('P8 : plus de Task comme outil de dispatch dans dist/ (hors descriptions recopiées)', () => {
  const re = /(?:(?<=\(|\ben |plusieurs |\bsans |\bpas |sous-agent |\baucun |\bmodèle )Task(?![A-Za-z(])|(?<!, )`Task`(?!,))/;
  assert.deepEqual(hits(re, (l) => /^description:/.test(l)), []);
  for (const [p, n] of [[`${REF}mission-flow.md`, 657], [`${REF}mission-flow.md`, 725], [`${REF}mission-flow.md`, 826], ['references/opencode-roles/dev-manager.md', 51], ['skills/vf-new-lab/SKILL.md', 124], ['skills/vf-new-lab/SKILL.md', 240]]) {
    assert.ok(!/\bTask\b/.test(txt(p).split('\n')[n - 1]), `${p}:${n}`);
  }
});

test('P8 : le gate refuse Task comme outil de dispatch (dispatch-task), mais pas une description recopiée ni TaskStop', () => {
  const r = refusAvec(`${REF}mission-flow.md`, (s) => `${s}\nLe manager lance \`vf-coder\` (Task) puis attend.\n`);
  assert.ok(r.some((x) => x.code === 'dispatch-task'), JSON.stringify(r));
  const r2 = refusAvec(`${REF}mission-flow.md`, (s) => `${s}\nplusieurs Task en parallèle, via \`Task\`.\n`);
  assert.ok(r2.some((x) => x.code === 'dispatch-task'), JSON.stringify(r2));
  const ok = refusAvec('skills/skill-creator/agents/comparator.md', (s) => `${s}\n### Step 2: Understand the Task\n`);
  assert.deepEqual(codes(ok), []);
});

// ── 9. « constaté » sur l'absence de subagent à la profondeur 3 : attribué à Claude Code, mesure OpenCode citée ─────
test('P9 : la mesure OpenCode est citée exactement, et le constat est attribué à Claude Code', () => {
  const measure = 'mesuré sous OpenCode 2.4.4 : `experimental.subagent_depth: 2` autorise primaire → sous-agent → sous-sous-agent ; à `1`, le petit-enfant est refusé (« Subagent depth limit reached (1). »)';
  for (const p of ['agents/vf-coder.md', `${REF}head-governance.md`, 'references/conductor-references/team-kernel.md']) {
    assert.ok(txt(p).replace(/\s*\n\s*/g, ' ').includes(measure), p);
  }
  const lines = (p) => txt(p).split('\n');
  const near = (p, i) => lines(p).slice(Math.max(0, i - 1), i + 2).join(' ');
  for (const [p, re] of [['agents/vf-coder.md', /constaté[^.]*absence de l'outil `subagent`/], ['references/conductor-references/team-kernel.md', /constate l'outil `subagent` absent/], [`${REF}head-governance.md`, /constaté l'outil `subagent` absent/]]) {
    const ls = lines(p);
    const i = ls.findIndex((l) => re.test(l));
    assert.ok(i >= 0, `${p} : phrase introuvable`);
    assert.match(near(p, i), /sous Claude Code|ou refusé/, p);
  }
  assert.match(txt('agents/vf-coder.md'), /outil `subagent` absent ou refusé au contrôle d'entrée/);
});

test('P8 : le rôle dev-manager ne réveille plus un worker coupé, et team-kernel n\'écrit plus `subagent(...)`/`subagent`', () => {
  const dm = txt('references/opencode-roles/dev-manager.md');
  assert.ok(!/\*\*réveille\*\* l'agent/.test(dm));
  assert.match(dm, /\*\*Worker coupé\*\*[^\n]*redispatche un mandat neuf[^\n]*mission-flow\.md/);
  const tk = txt('references/conductor-references/team-kernel.md');
  assert.ok(!tk.includes('`subagent(...)`/`subagent`'));
  assert.match(tk, /\*\*Dispatch nommé\*\*[^\n]*`subagent\(\.\.\.\)` natif, allowlists des managers/);
});

test('P8 : plus de « sous-agent subagent », et vf-update ne dit pas que les positions de lab pointent dist/scripts', () => {
  assert.ok(!/sous-agent subagent/.test(txt('skills/vf-new-lab/references/agent-command-incarnation.md')));
  const vu = txt('skills/vf-update/SKILL.md').replace(/\s*\n\s*/g, ' ');
  assert.match(vu, /dernières positions matérialisent tous les scripts à plat dans un même dossier de scripts d'un lab/);
  assert.ok(!/dernières positions matérialisent[^.]*dist\/scripts/.test(vu));
});
