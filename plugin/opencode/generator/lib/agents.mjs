// agents.mjs — conversion des agents du périmètre vers le format OpenCode V2 (P90-D-01..05, P90-D-10,
// P90-D-11). Pure : reçoit textes et instantané, ne lit pas le disque. Les sous-agents sont dérivés de
// leur source ; le primaire `vibeflow` est écrit à la main (gabarit) ; quatre sources sont composées.
//
// Convention des lignes d'exception (A-07) : `exceptionLines` = numéros de ligne (base 1) du fichier
// GÉNÉRÉ ; la ligne protégée n'est pas réécrite. Une exception qui tombe sur une ligne PRODUITE par le
// générateur (hors corps) lève `agents: exception hors corps (<chemin>:<ligne>)`.

import { splitFrontmatter, rawDescriptionLine, fieldValue } from './frontmatter.mjs';
import { parseToolsList, derivePermissions, formatPermissionsYaml, parsePermissionsYaml } from './permissions.mjs';
import { rewriteText, needsNotice, assembleDocument } from './rewrite.mjs';

function cmp(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

const DIGEST_FIELDS = [
  'name',
  'description',
  'tools',
  'disallowedTools',
  'vf-internal',
  'memory',
  'skills',
  'model',
  'effort',
  'omitClaudeMd',
  'vf-requires',
  'vf-mcp-consumer',
  'vf-mcp-tools',
  'vf-optional-agents',
];

// Allowlist `subagent` d'un agent généré (règle d'élagage A-08, calculée, jamais à la main).
// sourceTargets : cibles de `Agent(...)` source, ou null (AGENT.md sans `tools:`). Rend { allow, pruned }.
// Contrôle : égale topology.agents[id].allow (pour le primaire : l'union des sources doit y être incluse).
export function computeAllow(id, sourceTargets, topology, perimeter) {
  const generated = topology.agents;
  const externals = new Set(topology.externals);
  const renames = topology.renames || {};
  const composed = new Set(Object.keys(perimeter.composed || {}));
  const isPrimary = id === perimeter.primary;
  const entry = generated[id];
  if (!entry) throw new Error(`agents: agent ${id} absent de topology.json`);
  const isLeaf = (t) => generated[t].allow.length === 0;
  const classify = (raw) => {
    const t = renames[raw] || raw;
    if (composed.has(t)) return { t, keep: false, reason: 'compose' };
    if (externals.has(t)) return { t, keep: true };
    if (generated[t]) {
      if (isPrimary || isLeaf(t)) return { t, keep: true };
      return { t, keep: false, reason: 'elague-profondeur' };
    }
    return { t, keep: false, reason: 'hors-perimetre' };
  };
  let source = sourceTargets === null ? entry.allow.slice() : sourceTargets;
  // F1 (OC-D-25 a) : la chaîne de cycle déclarée s'ajoute à l'allowlist source de l'agent qui exécute les skills.
  const chain = topology.cycleChain;
  if (chain && chain.agent === id) {
    for (const t of chain.agents) {
      if (!externals.has(t)) throw new Error(`agents: cycleChain.agents contient ${t}, absent de topology.externals`);
    }
    source = [...source, ...chain.agents];
  }
  const kept = [];
  const pruned = [];
  for (const raw of source) {
    const c = classify(raw);
    if (c.keep) kept.push(c.t);
    else pruned.push({ target: raw, reason: c.reason });
  }
  const computed = [...new Set(kept)].sort(cmp);
  const declared = entry.allow;
  if (isPrimary) {
    const missing = computed.filter((t) => !declared.includes(t));
    if (missing.length > 0) {
      throw new Error(`agents: allowlist calculée ≠ topology.json pour ${id} (+[${missing.join(', ')}] −[])`);
    }
    for (const t of declared) {
      if (!generated[t] && !externals.has(t)) throw new Error(`agents: cible inconnue ${t} dans topology.json pour ${id}`);
    }
    return { allow: declared.slice(), pruned };
  }
  const plus = computed.filter((t) => !declared.includes(t));
  const minus = declared.filter((t) => !computed.includes(t));
  if (plus.length > 0 || minus.length > 0) {
    throw new Error(`agents: allowlist calculée ≠ topology.json pour ${id} (+[${plus.join(', ')}] −[${minus.join(', ')}])`);
  }
  return { allow: computed, pruned };
}

export function formatDigest(digest) {
  return digest.map((d) => `${d.field}: ${d.status}${d.note ? ` — ${d.note}` : ''}`).join('\n');
}

// Traduit des numéros de ligne (base 1, fichier généré) en indices de corps ; refuse les lignes produites.
function bodyProtected(exceptionLines, headerLines, bodyLines, distPath, descriptionLine) {
  const prot = new Set();
  for (const L of exceptionLines || []) {
    if (L === descriptionLine) continue;
    const idx = L - headerLines - 1;
    if (idx < 0 || idx >= bodyLines) throw new Error(`agents: exception hors corps (${distPath}:${L})`);
    prot.add(idx);
  }
  return prot;
}

// Contrat de fin d'un agent : le gabarit commun, plus (agent sans contrat de retour propre : `contratBase`) le schéma de base.
export function fullContract(entry, endContract, endContractBase) {
  if (!entry.contratBase) return endContract;
  if (typeof endContractBase !== 'string') throw new Error('agents: un agent contratBase exige le gabarit end-contract-base');
  return `${endContract.trim()}\n${endContractBase.trim()}\n`;
}

const nonEmptyLines = (s) => s.split('\n').filter((l) => l.trim() !== '');

// Convertit un sous-agent source (agents/*.md ou AGENT.md) en agent OpenCode V2.
// Rend { text, digest, losses, pruned }.
export function convertSubagent({
  id,
  sourceRel,
  sourceText,
  topology,
  perimeter,
  rewriter,
  noticeTriggers,
  templates,
  exceptionLines = [],
}) {
  const entry = topology.agents[id];
  if (!entry) throw new Error(`agents: agent ${id} absent de topology.json`);
  const p = splitFrontmatter(sourceText);
  const descLine = rawDescriptionLine(p, sourceRel);
  const toolsStr = fieldValue(p, 'tools');
  const disallowed = fieldValue(p, 'disallowedTools');
  const parsed = parseToolsList(toolsStr);
  const { allow, pruned } = computeAllow(id, toolsStr === null ? null : parsed.agents, topology, perimeter);
  const { rules, losses } = derivePermissions({ id, tools: toolsStr, disallowedTools: disallowed, allow, isSubagent: true });

  const fm = ['---', descLine, `mode: ${entry.mode}`];
  if (entry.hidden) fm.push('hidden: true');
  fm.push(`steps: ${entry.steps}`, ...formatPermissionsYaml(rules), '---');

  const blocks = [];
  if (needsNotice(sourceText, noticeTriggers)) blocks.push(templates.notice.trim());
  const skills = fieldValue(p, 'skills');
  if (Array.isArray(skills) && skills.length > 0) {
    blocks.push(`Skills à charger avec l'outil \`skill\` avant de répondre : ${skills.join(', ')}`);
  }
  const headerLines = fm.length + blocks.reduce((n, b) => n + b.split('\n').length + 1, 0);
  const bodyLines = p.body.split('\n').length;
  const prot = bodyProtected(exceptionLines, headerLines, bodyLines, `agents/${id}.md`, 2);
  const body = rewriteText(p.body, rewriter, prot).replace(/\n+$/, '');
  const text = assembleDocument({
    frontmatter: fm.join('\n'),
    blocks,
    body: `${body}\n\n${fullContract(entry, templates.endContract, templates.endContractBase).trim()}\n`,
  });

  const has = (k) => p.fields[k] !== undefined;
  const digest = DIGEST_FIELDS.map((field) => {
    if (!has(field)) return { field, status: 'ABSENT', note: '' };
    switch (field) {
      case 'name':
        return { field, status: 'PRESERVED', note: "l'identifiant est le nom du fichier généré" };
      case 'description':
        return { field, status: 'PRESERVED', note: 'ligne source recopiée octet pour octet' };
      case 'tools': {
        const extra = [];
        if (losses.length > 0) extra.push(`pertes : ${losses.join(', ')}`);
        if (pruned.length > 0) extra.push(`élagué : ${pruned.map((x) => `${x.target} (${x.reason})`).join(', ')}`);
        return {
          field,
          status: 'MAPPED',
          note: `source "${toolsStr}"${extra.length ? ` (${extra.join(' ; ')})` : ''} cible permissions "${rules.length} règles"`,
        };
      }
      case 'disallowedTools':
        return { field, status: 'MAPPED', note: `source "${disallowed}" cible permissions "refus d'édition et mémoire d'agent"` };
      case 'vf-internal':
        return { field, status: 'MAPPED', note: `source "${fieldValue(p, 'vf-internal')}" cible hidden "${entry.hidden ? 'true' : 'false'}"` };
      case 'memory':
        return { field, status: 'DEGRADED', note: "injection par le plugin (91) ; chemin .claude/agent-memory/<id>/ conservé" };
      case 'skills':
        return { field, status: 'DEGRADED', note: 'préambule de corps (skills à charger avec l\'outil skill)' };
      case 'model':
      case 'effort':
        return { field, status: 'LOST', note: 'profil de modèle (aucun model dans les agents générés)' };
      default:
        return { field, status: 'LOST', note: 'sans équivalent sous OpenCode' };
    }
  });
  return { text, digest, losses, pruned };
}

// Contrôle de forme d'un agent généré. Rend [{ code, detail }] (vide = conforme).
// codes : task, model, mode, steps, hidden, lignes, contrat-fin. opts.endContract : gabarit du contrat de fin.
export function checkAgentForm(id, text, entry, opts = {}) {
  const out = [];
  const p = splitFrontmatter(text);
  let rules = [];
  try {
    rules = parsePermissionsYaml(p.fmLines);
  } catch {
    rules = [];
  }
  if (rules.some((r) => r.action === 'task') || p.fmLines.some((l) => /^\s*- action: task\s*$/.test(l))) {
    out.push({ code: 'task', detail: `${id} : règle d'action task (ignorée en silence par OpenCode)` });
  }
  if (p.fields.model !== undefined) out.push({ code: 'model', detail: `${id} : clé model au frontmatter` });
  if (fieldValue(p, 'mode') !== entry.mode) {
    out.push({ code: 'mode', detail: `${id} : mode ${fieldValue(p, 'mode')} ≠ ${entry.mode}` });
  }
  const steps = fieldValue(p, 'steps');
  if (typeof steps !== 'string' || !/^[1-9][0-9]*$/.test(steps)) {
    out.push({ code: 'steps', detail: `${id} : steps absent ou non entier > 0` });
  }
  if (entry.hidden === true && fieldValue(p, 'hidden') !== 'true') {
    out.push({ code: 'hidden', detail: `${id} : hidden: true attendu` });
  }
  const lineCount = text.split('\n').length - (text.endsWith('\n') ? 1 : 0);
  if (lineCount > 300) out.push({ code: 'lignes', detail: `${id} : ${lineCount} lignes > 300` });
  if (entry.mode === 'subagent') {
    if (typeof opts.endContract !== 'string') throw new Error('agents: checkAgentForm exige opts.endContract pour un sous-agent');
    const want = nonEmptyLines(fullContract(entry, opts.endContract, opts.endContractBase));
    const got = nonEmptyLines(text).slice(-want.length);
    const same = got.length === want.length && got.every((l, i) => l === want[i]);
    if (!same) out.push({ code: 'contrat-fin', detail: `${id} : contrat de fin absent ou non final` });
  }
  return out;
}

// Découvre les agents sources du périmètre dans l'instantané (<module>/AGENT.md et <module>/agents/*.md)
// et les classe : `generated` (id présent dans topology.agents, hors primaire) ou `composed` (clé de
// perimeter.composed). Lève sur un nom inconnu, un id en double ou un total ≠ perimeter.expected.agentSources.
export function planAgents(snapshot, perimeter, topology) {
  const mods = new Set(perimeter.modules);
  const found = [];
  for (const [rel, f] of snapshot) {
    const parts = rel.split('/');
    if (!mods.has(parts[0])) continue;
    const isAgentMd = parts.length === 2 && parts[1] === 'AGENT.md';
    const isAgentsDir = parts.length === 3 && parts[1] === 'agents' && parts[2].endsWith('.md');
    if (!isAgentMd && !isAgentsDir) continue;
    const p = splitFrontmatter(f.bytes.toString('utf8'));
    const name = fieldValue(p, 'name');
    if (typeof name !== 'string' || name === '') throw new Error(`agents: source sans name (${rel})`);
    found.push({ name, source: rel });
  }
  found.sort((a, b) => cmp(a.source, b.source));
  const seen = new Set();
  const generated = [];
  const composed = [];
  for (const { name, source } of found) {
    if (seen.has(name)) throw new Error(`agents: nom d'agent en double (${name}, ${source})`);
    seen.add(name);
    if (perimeter.composed[name] !== undefined) {
      composed.push({ name, source, composedInto: perimeter.primary, role: perimeter.composed[name] });
    } else if (topology.agents[name] !== undefined && name !== perimeter.primary) {
      generated.push({ id: name, source });
    } else {
      throw new Error(`agents: source ${name} (${source}) inconnue de topology.json et de perimeter.composed`);
    }
  }
  const expected = perimeter.expected.agentSources;
  if (found.length !== expected) throw new Error(`agents: ${found.length} sources trouvées, ${expected} attendues`);
  if (generated.length + composed.length !== expected) throw new Error('agents: partition 8 + 4 incomplète');
  const missing = Object.keys(topology.agents).filter((id) => id !== perimeter.primary && !generated.some((g) => g.id === id));
  if (missing.length > 0) throw new Error(`agents: aucune source pour ${missing.join(', ')}`);
  if (composed.length !== Object.keys(perimeter.composed).length) throw new Error('agents: source composée manquante');
  return { generated, composed };
}

// Rôles-références (sources composées) : corps sans frontmatter, notice en tête si déclenchée, réécrit.
// Rend Map<'references/opencode-roles/<rôle>.md', texte>.
export function buildRoleReferences({ snapshot, composed, rewriter, noticeTriggers, noticeText, exceptionLinesByPath = {} }) {
  const out = new Map();
  for (const c of composed) {
    const sourceText = snapshot.get(c.source).bytes.toString('utf8');
    const p = splitFrontmatter(sourceText);
    const dist = `references/opencode-roles/${c.role}.md`;
    const blocks = needsNotice(sourceText, noticeTriggers) ? [noticeText.trim()] : [];
    const headerLines = blocks.reduce((n, b) => n + b.split('\n').length + 1, 0);
    const prot = bodyProtected(exceptionLinesByPath[dist], headerLines, p.body.split('\n').length, dist, -1);
    const body = rewriteText(p.body, rewriter, prot);
    out.set(dist, assembleDocument({ frontmatter: '', blocks, body }));
  }
  return out;
}

// Agent primaire `vibeflow` : frontmatter dérivé de la topologie, corps = gabarit écrit à la main (P90-D-02).
// Pas de notice ni de contrat de fin ; la description est celle de la topologie (écrite à la main, une ligne,
// sans guillemet ni barre oblique inverse). Rend { text, digest }.
export function composePrimary({ topology, template, perimeter }) {
  const id = (perimeter && perimeter.primary) || 'vibeflow';
  const entry = topology.agents[id];
  if (!entry || entry.mode !== 'primary') throw new Error(`agents: ${id} n'est pas le primaire de topology.json`);
  const description = entry.description;
  if (typeof description !== 'string' || description === '' || /["\\\n]/.test(description)) {
    throw new Error('agents: description du primaire absente ou contenant un guillemet, une barre oblique inverse ou un saut de ligne');
  }
  const { rules } = derivePermissions({ id, tools: null, disallowedTools: null, allow: entry.allow, isSubagent: false });
  const fm = ['---', `description: "${description}"`, `mode: ${entry.mode}`, `steps: ${entry.steps}`, ...formatPermissionsYaml(rules), '---'];
  const text = assembleDocument({ frontmatter: fm.join('\n'), blocks: [], body: template });
  const digest = [
    { field: 'description', status: 'MAPPED', note: `source "écrite à la main, agent composé" cible description "${id}"` },
    { field: 'mode', status: 'MAPPED', note: `source "composition de quatre rôles" cible mode "${entry.mode}"` },
  ];
  return { text, digest };
}
