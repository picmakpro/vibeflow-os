// verify.mjs — gate de forme de dist/ (P90-D-13) : composition des contrôleurs des bibliothèques en refus nommés
// `{ code, path, detail }`. Pure : reçoit l'arbre généré (Map), le manifeste et la configuration.
// Codes : task model mode primaire primaire-lignes agent-lignes steps hidden contrat-fin profondeur skill-lignes
// skill-nom permission-effet dispatch-role chemin-actif chemin-donnee residu exception-perimee source-sans-cible cle-api
// citation-fichier cascade-ordre dispatch-task sonde-claude notation-role.

import { splitFrontmatter, fieldValue } from './frontmatter.mjs';
import { checkAgentForm, planAgents } from './agents.mjs';
import { buildDispatchGraph, checkDispatchDepth } from './dispatch-graph.mjs';
import { checkSkillForm } from './skills.mjs';
import { checkExceptions, lineHasUnboundedFamily } from './rewrite.mjs';
import { checkCitations, checkCascadeOrder, checkDispatchTask, checkClaudeProbes } from './text-gates.mjs';
import { checkPermissionEffect } from './permission-effect.mjs';

function cmp(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

// Motifs de clé d'API par fournisseur, assemblés à l'exécution depuis des fragments : aucune clé littérale
// dans ce fichier (le gate anti-clé complet est en Phase 92). La valeur trouvée n'est jamais imprimée.
const B = '(?<![0-9A-Za-z-])';
const E = '(?![0-9A-Za-z])';
export const KEY_PATTERNS = Object.freeze({
  openrouter: new RegExp(`${['sk', 'or', 'v1'].join('-')}-[0-9a-f]{64}${E}`),
  deepseek: new RegExp(`${B}sk-[0-9a-f]{32}${E}`),
  moonshot: new RegExp(`${B}sk-[0-9A-Za-z]{40,}`),
  zhipu: new RegExp(`${B}[0-9a-f]{32}\\.[0-9A-Za-z]{16}${E}`),
  venice: new RegExp(`${['VENICE', '(?:INFERENCE|ADMIN)', 'KEY'].join('_')}_[0-9A-Za-z_-]{16,}`),
});

const text = (f) => Buffer.from(f.bytes).toString('utf8');

export function verifyDist({ distFiles, manifest, topology, perimeter, rules, exceptions, snapshot, endContract, endContractBase }) {
  const out = [];
  const add = (code, path, detail) => out.push({ code, path, detail });
  const agentTexts = new Map();
  const primaries = [];
  for (const [p, f] of distFiles) {
    const m = /^agents\/([^/]+)\.md$/.exec(p);
    if (!m) continue;
    const id = m[1];
    const t = text(f);
    agentTexts.set(id, t);
    const entry = topology.agents[id];
    try {
      const fm = splitFrontmatter(t);
      if (fieldValue(fm, 'mode') === 'primary') primaries.push(p);
      if (!entry) {
        add('source-sans-cible', p, `agent ${id} absent de topology.json`);
        continue;
      }
      for (const r of checkAgentForm(id, t, entry, { endContract, endContractBase })) {
        const code = r.code === 'lignes' ? (id === perimeter.primary ? 'primaire-lignes' : 'agent-lignes') : r.code;
        add(code, p, r.detail);
      }
    } catch (e) {
      add('mode', p, e.message);
    }
  }
  // effet final des permissions (S3) : évalué sur le texte de dist/, comparé à l'effet attendu depuis la source
  const plannedAgents = planAgents(snapshot, perimeter, topology);
  for (const g of plannedAgents.generated) {
    const dist = distFiles.get(`agents/${g.id}.md`);
    const src = snapshot.get(g.source);
    if (!dist || !src) continue; // l'absence est déjà un refus source-sans-cible
    for (const r of checkPermissionEffect(g.id, text(dist), Buffer.from(src.bytes).toString('utf8'), topology)) {
      add(r.code, `agents/${g.id}.md`, r.detail);
    }
  }
  const primaryPath = `agents/${perimeter.primary}.md`;
  if (primaries.length === 0) add('primaire', primaryPath, 'aucun agent en mode primary');
  else if (primaries.length > 1 || primaries[0] !== primaryPath) {
    for (const p of primaries.filter((x) => x !== primaryPath || primaries.length > 1)) {
      if (p !== primaryPath) add('primaire', p, 'second agent en mode primary');
    }
    if (primaries.length === 1 && primaries[0] !== primaryPath) add('primaire', primaries[0], 'le primaire n\'est pas ' + perimeter.primary);
  }
  const graph = buildDispatchGraph(agentTexts, topology.externals);
  for (const r of checkDispatchDepth(graph, { primary: perimeter.primary, externals: topology.externals, composedIds: Object.keys(perimeter.composed), maxDepth: 2 })) {
    add('profondeur', r.path, r.detail);
  }
  for (const [p, f] of distFiles) {
    if (/^skills\/[^/]+\/SKILL\.md$/.test(p)) {
      for (const r of checkSkillForm(p, text(f))) add(r.code, p, r.detail);
    }
  }
  const rewritten = new Map();
  for (const [p, f] of distFiles) if (!p.startsWith('scripts/') && p.endsWith('.md')) rewritten.set(p, text(f));
  const { uncovered, stale } = checkExceptions(rewritten, exceptions, rules.residualTokens, rules.labData);
  for (const u of uncovered) {
    const line = rewritten.get(u.path).split('\n')[u.line - 1];
    const loose = u.tokens.includes('.claude/') && lineHasUnboundedFamily(line, rules.labData);
    if (loose) add('chemin-donnee', u.path, `ligne ${u.line} : chemin .claude/ qui ressemble à une famille de données du lab sans la borne (/ ou fin de mot) — OC-D-22 a`);
    if (!loose || u.tokens.some((x) => x !== '.claude/')) add('residu', u.path, `ligne ${u.line} : ${u.tokens.join(', ')}`);
  }
  for (const s of stale) add('exception-perimee', s.path, `ligne ${s.line} : ${s.raison}`);
  const ids = [...Object.keys(topology.agents), ...Object.keys(perimeter.composed), ...Object.values(perimeter.composed)];
  for (const r of [...checkCitations(rewritten, distFiles, ids), ...checkCascadeOrder(rewritten), ...checkDispatchTask(rewritten), ...checkClaudeProbes(rewritten)]) add(r.code, r.path, r.detail);
  // S1 : le primaire et ses rôles composés ne se dispatchent jamais — un `subagent(vibeflow…)` est un dispatch vers soi
  const roleNames = [perimeter.primary, ...Object.keys(perimeter.composed)].sort((a, b) => b.length - a.length);
  const dispatchRole = new RegExp(`subagent\\((?:${roleNames.map((n) => n.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('|')})(?![A-Za-z0-9_-])`);
  for (const [p, t] of rewritten) {
    const lines = t.split('\n');
    for (let i = 0; i < lines.length; i += 1) {
      if (dispatchRole.test(lines[i])) add('dispatch-role', p, `ligne ${i + 1} : dispatch vers le primaire ou un rôle composé (bascule de rôle attendue)`);
    }
  }
  // OC-D-21 : aucun actif ni donnée sous .opencode/ (actifs par ${VF_OPENCODE_ROOT}/dist, données au chemin que lisent les
  // scripts), et un seul chemin pour la liste de protection de l'archivage entre le script et les textes
  const underOpencode = /\.opencode\/(?:scripts|references|memory)/;
  const archive = distFiles.get('scripts/archive.sh');
  const allowlistDefault = archive ? /ALLOWLIST="\$\{ALLOWLIST:-([^}]+)\}"/.exec(text(archive)) : null;
  if (!allowlistDefault) add('chemin-donnee', 'scripts/archive.sh', 'chemin par défaut de archive.allowlist introuvable : cohérence non vérifiable');
  for (const [p, t] of rewritten) {
    const lines = t.split('\n');
    for (let i = 0; i < lines.length; i += 1) {
      if (underOpencode.test(lines[i])) add('chemin-actif', p, `ligne ${i + 1} : chemin sous .opencode/ (OC-D-21 : actifs par \${VF_OPENCODE_ROOT}/dist, données au chemin lu par les scripts)`);
      if (allowlistDefault) {
        for (const m of lines[i].match(/[A-Za-z0-9_.${}/-]*\/archive\.allowlist/g) || []) {
          if (m !== allowlistDefault[1]) add('chemin-donnee', p, `ligne ${i + 1} : archive.allowlist cité « ${m} », le script lit « ${allowlistDefault[1]} »`);
        }
      }
    }
  }
  const plan = planAgents(snapshot, perimeter, topology);
  const entries = new Map(manifest.agents.map((a) => [a.source, a]));
  for (const src of [...plan.generated.map((g) => g.source), ...plan.composed.map((c) => c.source)]) {
    const e = entries.get(`plugin/${src}`);
    const ok = e && ((e.target && distFiles.has(e.target)) || e.composedInto);
    if (!ok) add('source-sans-cible', `plugin/${src}`, 'agent source sans cible ni composedInto dans le manifeste');
  }
  for (const [p, f] of distFiles) {
    if (p === 'manifest.json') continue;
    const buf = Buffer.from(f.bytes);
    if (buf.includes(0)) continue;
    const lines = buf.toString('utf8').split('\n');
    for (let i = 0; i < lines.length; i += 1) {
      for (const [prov, re] of Object.entries(KEY_PATTERNS)) {
        if (re.test(lines[i])) add('cle-api', p, `motif de clé ${prov} à la ligne ${i + 1}`);
      }
    }
  }
  return out.sort((a, b) => cmp(a.code, b.code) || cmp(a.path, b.path) || cmp(a.detail, b.detail));
}
