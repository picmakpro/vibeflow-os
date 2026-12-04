// mutate-dist.mjs — aide de la suite test-opencode-dist.sh (pas une suite : nom sans .test.mjs).
// usage : node mutate-dist.mjs <dist copié> <mutation> [fichier d'exceptions à écrire]
// Les fausses clés sont fabriquées par concaténation : aucune clé littérale dans ce fichier.
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const [dist, mut, extra] = process.argv.slice(2);
const rd = (p) => readFileSync(join(dist, p), 'utf8');
const wr = (p, s) => writeFileSync(join(dist, p), s);
const edit = (p, fn) => wr(p, fn(rd(p)));
const lines = (n) => 'ligne de bourrage\n'.repeat(n);
const CONTRACT = '## Contrat de fin (édition OpenCode)';
const KEY = {
  openrouter: () => ['sk', 'or', 'v1'].join('-') + '-' + 'a'.repeat(64),
  deepseek: () => 'sk-' + 'b'.repeat(32),
  moonshot: () => 'sk-' + 'C'.repeat(44),
  zhipu: () => 'd'.repeat(32) + '.' + 'E'.repeat(16),
  venice: () => ['VENICE', 'INFERENCE', 'KEY'].join('_') + '_' + 'Z'.repeat(20),
};
const TARGET = 'references/conductor-references/team-kernel.md';
const M = {
  task: () => edit('agents/vf-coder.md', (s) => s.replace(/\n---\n/, '\n  - action: task\n    resource: "*"\n    effect: allow\n---\n')),
  model: () => edit('agents/vf-reviewer.md', (s) => s.replace('mode: subagent', 'mode: subagent\nmodel: venice/x')),
  'primaire-deux': () => edit('agents/vf-auditer.md', (s) => s.replace('mode: subagent', 'mode: primary')),
  'primaire-aucun': () => edit('agents/vibeflow.md', (s) => s.replace('mode: primary', 'mode: subagent')),
  'primaire-lignes': () => edit('agents/vibeflow.md', (s) => s + lines(301)),
  'agent-lignes': () => edit('agents/vf-crafter.md', (s) => s.replace(CONTRACT, lines(301) + CONTRACT)),
  'perm-edit-allow': () => edit('agents/vf-reviewer.md', (s) => s.replace('  - action: edit\n    resource: "*"\n    effect: deny\n', '  - action: edit\n    resource: "*"\n    effect: allow\n')),
  'perm-memoire-large': () => edit('agents/vf-reviewer.md', (s) => s.replace('resource: ".claude/agent-memory/vf-reviewer/**"', 'resource: "**"')),
  'perm-memoire-autre': () => edit('agents/vf-auditer.md', (s) => s.replace('resource: ".claude/agent-memory/vf-auditer/**"', 'resource: ".claude/agent-memory/vf-coder/**"')),
  'dispatch-role': () => edit(TARGET, (s) => s + 'Lancer `subagent(vibeflow)` pour la mission.\n'),
  'chemin-actif': () => edit(TARGET, (s) => s + 'Lancer .opencode/scripts/dag.sh pour le plan.\n'),
  'chemin-donnee': () => edit('skills/consolidator/references/archivage.md', (s) => s + 'Liste : `.claude/archive.allowlist`\n'),
  'chemin-donnee-famille': () => edit('skills/consolidator/references/archivage.md', (s) => s + 'Sauvegarde : `.claude/memory-old/DECISIONS.md`\n'),
  'citation-fichier': () => edit(TARGET, (s) => s + 'Voir `vibeflow/dev-manager.md` pour le contrôle de flux.\n'),
  'cascade-ordre': () => edit(TARGET, (s) => s + 'S="$( for d in "./.claude/scripts" "${VF_OPENCODE_ROOT}/dist/scripts"; do\n'),
  'dispatch-task': () => edit(TARGET, (s) => s + 'Le manager lance `vf-coder` (Task) puis attend.\n'),
  // mutants des agents : la ligne s'insère AVANT le contrat de fin, qui reste final (sinon `contrat-fin` rougirait aussi)
  'sonde-toolsearch': () => edit('agents/vf-coder.md', (s) => s.replace(CONTRACT, 'sonde `ToolSearch` `select:Agent,Task` : rien.\n\n' + CONTRACT)),
  'sonde-agent-figure': () => edit('agents/vf-coder.md', (s) => s.replace(CONTRACT, "vérifie que l'outil `Agent` figure parmi tes outils.\n\n" + CONTRACT)),
  'notation-role': () => edit(TARGET, (s) => s + 'Le `vibeflow` ou `vibeflow` porte la mission.\n'),
  steps: () => edit('agents/vf-design-judge.md', (s) => s.replace(/steps: \d+/, 'steps: 0')),
  hidden: () => edit('agents/vf-coder.md', (s) => s.replace('hidden: true\n', '')),
  'contrat-fin': () => edit('agents/vf-reviewer.md', (s) => s + 'une ligne après le contrat\n'),
  profondeur: () => edit('agents/vf-crafter.md', (s) => s.replace(/\n---\n/, '\n  - action: subagent\n    resource: "vf-coder"\n    effect: allow\n---\n')),
  'skill-lignes': () => edit('skills/vf-dev/SKILL.md', (s) => s + lines(501)),
  residu: () => edit('commands/vf-audit.md', (s) => s + 'AskUserQuestion\n'),
  'exception-perimee': () => writeFileSync(extra, JSON.stringify({ exceptions: [{ path: 'commands/vf-audit.md', line: 1, tokens: ['.claude/'], motif: 'entrée périmée volontaire' }] })),
  'source-sans-cible': () => {
    const m = JSON.parse(rd('manifest.json'));
    const e = m.agents.find((a) => a.source === 'plugin/dev-orchestrator/agents/vf-coder.md');
    delete e.target;
    wr('manifest.json', JSON.stringify(m, null, 2) + '\n');
  },
};
for (const k of Object.keys(KEY)) M[`cle-${k}`] = () => edit(TARGET, (s) => s + `${KEY[k]()}\n`);
if (!M[mut]) {
  console.error(`mutation inconnue ${mut}`);
  process.exit(2);
}
M[mut]();
