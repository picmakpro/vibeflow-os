// permission-effect.mjs — effet final des permissions d'un agent GÉNÉRÉ contre l'effet attendu depuis sa SOURCE
// (S3 de la revue 90). Le gate de forme ne cherche pas des lignes : il relit les règles écrites dans dist/, évalue
// « dernière règle gagnante » sur un univers d'(action, ressource) et compare à l'ensemble recalculé depuis le
// frontmatter source (tools, disallowedTools). Un juge (`disallowedTools` Write/Edit) doit donc : refuser `edit`
// partout, l'autoriser sur SON dossier mémoire seulement, le refuser sur celui d'un autre agent.
// Pure : aucune lecture disque. Limite déclarée : la normalisation des chemins par OpenCode n'est pas mesurée
// (Phase 93) — l'évaluation porte sur les chaînes telles qu'écrites.

import { splitFrontmatter, fieldValue } from './frontmatter.mjs';
import { parseToolsList, parsePermissionsYaml, evaluate, TOOL_TO_ACTION, DROPPED_TOOLS } from './permissions.mjs';

const BASE_ACTIONS = ['read', 'edit', 'glob', 'grep', 'shell', 'skill', 'question', 'websearch', 'webfetch', 'external_directory'];
const DISPATCH = new Set(['Agent', 'Task']);
const UNKNOWN_ACTION = 'action-inconnue-sonde';

function listOf(v) {
  if (v === null || v === undefined) return null;
  return Array.isArray(v) ? v : parseToolsList(v).tools;
}

function actionsOf(tools, id) {
  const out = [];
  for (const t of tools) {
    if (Object.prototype.hasOwnProperty.call(DROPPED_TOOLS, t) || DISPATCH.has(t)) continue;
    if (Object.prototype.hasOwnProperty.call(TOOL_TO_ACTION, t)) out.push(TOOL_TO_ACTION[t]);
    else {
      const m = /^mcp__(.+?)__(.+)$/.exec(t);
      if (!m) throw new Error(`permission-effect: outil source "${t}" inconnu (${id})`);
      out.push(`${m[1]}_${m[2]}`);
    }
  }
  return out;
}

// Univers d'évaluation : actions, ressources de fichier, cibles de dispatch.
function universe(id, topology, extraActions) {
  const others = Object.keys(topology.agents).filter((x) => x !== id);
  const mem = (x) => `.claude/agent-memory/${x}`;
  return {
    actions: [...new Set([...BASE_ACTIONS, ...extraActions, UNKNOWN_ACTION])],
    resources: [
      'src/x.js',
      `${mem(id)}/MEMORY.md`,
      `${mem(id)}/notes/profond.md`,
      ...others.map((o) => `${mem(o)}/MEMORY.md`),
      `${mem(id)}-voisin/MEMORY.md`,
      '.claude/memory/DECISIONS.md',
      '../hors-projet.txt',
    ],
    own: new Set([`${mem(id)}/MEMORY.md`, `${mem(id)}/notes/profond.md`]),
    subs: [...new Set([...Object.keys(topology.agents), ...topology.externals, 'cible-inconnue-sonde'])],
  };
}

// Rend Map<"action|ressource", 'allow'|'deny'> attendue depuis la source.
export function expectedEffect(id, sourceText, topology) {
  const p = splitFrontmatter(sourceText);
  const toolsStr = fieldValue(p, 'tools');
  const mapped = toolsStr === null ? [] : actionsOf(listOf(toolsStr), id);
  const denied = actionsOf(listOf(fieldValue(p, 'disallowedTools')) || [], id);
  const u = universe(id, topology, mapped);
  const out = new Map();
  for (const a of u.actions) {
    for (const r of u.resources) {
      let permitted;
      if (a === 'question') permitted = false; // sous-agent : jamais de question
      else if (a === 'external_directory') permitted = true;
      else if (toolsStr === null) permitted = true;
      else permitted = mapped.includes(a);
      if (denied.includes(a)) permitted = a === 'edit' && u.own.has(r);
      out.set(`${a}|${r}`, permitted ? 'allow' : 'deny');
    }
  }
  const allow = new Set(topology.agents[id].allow);
  for (const t of u.subs) out.set(`subagent|${t}`, allow.has(t) ? 'allow' : 'deny');
  return out;
}

// Contrôle un agent généré. Rend [{ code: 'permission-effet', detail }] (vide = conforme).
export function checkPermissionEffect(id, distText, sourceText, topology) {
  let rules;
  try {
    rules = parsePermissionsYaml(splitFrontmatter(distText).fmLines);
  } catch (e) {
    return [{ code: 'permission-effet', detail: `${id} : permissions illisibles (${e.message})` }];
  }
  if (rules.length === 0) return [{ code: 'permission-effet', detail: `${id} : aucune permission relue — effet non vérifiable` }];
  const want = expectedEffect(id, sourceText, topology);
  const out = [];
  for (const [key, effect] of want) {
    const [action, ...rest] = key.split('|');
    const resource = rest.join('|');
    const got = evaluate(rules, action, resource);
    if (got !== effect) out.push({ code: 'permission-effet', detail: `${id} : ${action} sur « ${resource} » attendu ${effect}, obtenu ${got}` });
  }
  return out.length > 12 ? out.slice(0, 12).concat([{ code: 'permission-effet', detail: `${id} : ${out.length - 12} écart(s) de plus` }]) : out;
}
