// permissions.mjs — dérivation `tools` / `disallowedTools` / `Agent(...)` (sources Claude) vers les
// `permissions` ordonnées d'OpenCode V2 (P90-D-04, P90-D-10, OC-D-06, OC-D-17), plus l'évaluation
// « dernière règle gagnante » qui sert aux gates et aux tests d'effet final.
//
// Pure : aucune lecture disque, zéro dépendance. Table figée, un outil inconnu est une erreur
// (aucun repli silencieux — patron agent-to-codex.mjs). L'action `task` n'est JAMAIS émise : sous
// OpenCode V2 elle est ignorée en silence (mesuré, OC-D-17) ; le dispatch passe par `subagent`.

export const TOOL_TO_ACTION = Object.freeze({
  Read: 'read',
  Glob: 'glob',
  Grep: 'grep',
  Bash: 'shell',
  Write: 'edit',
  Edit: 'edit',
  Skill: 'skill',
  AskUserQuestion: 'question',
  WebSearch: 'websearch',
  WebFetch: 'webfetch',
});

export const DROPPED_TOOLS = Object.freeze({
  TaskStop: 'perte déclarée : aucun équivalent (steps borne la boucle)',
  SendMessage: 'perte déclarée : fin de tour, pas de réveil',
});

// Ordre canonique des `allow` ; les actions MCP `<serveur>_*` viennent ensuite, triées.
export const ACTION_ORDER = Object.freeze([
  'read',
  'edit',
  'glob',
  'grep',
  'shell',
  'skill',
  'question',
  'websearch',
  'webfetch',
]);

// Outils de dispatch : leur effet passe par `allow` (cibles `subagent`), pas par une action d'outil.
const DISPATCH_TOOLS = new Set(['Agent', 'Task']);

function cmp(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

// Découpe une liste `tools:` aux virgules de profondeur 0 ; extrait les cibles de `Agent(...)`.
export function parseToolsList(str) {
  const tools = [];
  const agents = [];
  if (str === null || str === undefined) return { tools, agents };
  let depth = 0;
  let cur = '';
  const parts = [];
  for (const ch of String(str)) {
    if (ch === '(') {
      depth += 1;
      cur += ch;
    } else if (ch === ')') {
      depth -= 1;
      if (depth < 0) throw new Error('permissions: parenthèse fermante sans ouvrante dans la liste d\'outils');
      cur += ch;
    } else if (ch === ',' && depth === 0) {
      parts.push(cur);
      cur = '';
    } else {
      cur += ch;
    }
  }
  if (depth !== 0) throw new Error('permissions: parenthèse non fermée dans la liste d\'outils');
  parts.push(cur);
  for (const p of parts) {
    const t = p.trim();
    if (t === '') continue;
    const m = /^(Agent|Task)\((.*)\)$/.exec(t);
    if (m) {
      for (const a of m[2].split(',')) {
        const n = a.trim();
        if (n !== '') agents.push(n);
      }
    } else {
      tools.push(t);
    }
  }
  return { tools, agents };
}

function toolNames(v) {
  if (v === null || v === undefined) return null;
  if (Array.isArray(v)) return v;
  return parseToolsList(v).tools;
}

function actionOf(tool, id) {
  if (Object.prototype.hasOwnProperty.call(TOOL_TO_ACTION, tool)) return TOOL_TO_ACTION[tool];
  const m = /^mcp__(.+?)__(.+)$/.exec(tool);
  if (m) return `${m[1]}_${m[2]}`;
  throw new Error(`permissions: outil source "${tool}" absent de TOOL_TO_ACTION — aucun repli silencieux (${id})`);
}

// Rend { rules, losses } dans l'ordre exact de P90-D-04.
export function derivePermissions({ id, tools, disallowedTools, allow, isSubagent }) {
  const rules = [];
  const losses = [];
  const toolList = toolNames(tools);
  const denyList = toolNames(disallowedTools);

  if (toolList !== null) {
    rules.push({ action: '*', resource: '*', effect: 'deny' });
    rules.push({ action: 'external_directory', resource: '*', effect: 'allow' });
    const actions = new Set();
    for (const t of toolList) {
      if (Object.prototype.hasOwnProperty.call(DROPPED_TOOLS, t)) {
        if (!losses.includes(t)) losses.push(t);
        continue;
      }
      if (DISPATCH_TOOLS.has(t)) continue;
      actions.add(actionOf(t, id));
    }
    const std = ACTION_ORDER.filter((a) => actions.has(a));
    const mcp = [...actions].filter((a) => !ACTION_ORDER.includes(a)).sort(cmp);
    for (const a of [...std, ...mcp]) rules.push({ action: a, resource: '*', effect: 'allow' });
  }

  rules.push({ action: 'subagent', resource: '*', effect: 'deny' });
  for (const target of [...(allow || [])].sort(cmp)) {
    rules.push({ action: 'subagent', resource: target, effect: 'allow' });
  }

  if (isSubagent) rules.push({ action: 'question', resource: '*', effect: 'deny' });

  if (denyList !== null) {
    const seen = new Set();
    let editDenied = false;
    for (const t of denyList) {
      if (Object.prototype.hasOwnProperty.call(DROPPED_TOOLS, t)) {
        if (!losses.includes(t)) losses.push(t);
        continue;
      }
      if (DISPATCH_TOOLS.has(t)) continue;
      const a = actionOf(t, id);
      if (seen.has(a)) continue;
      seen.add(a);
      rules.push({ action: a, resource: '*', effect: 'deny' });
      if (a === 'edit') editDenied = true;
    }
    if (editDenied) {
      rules.push({ action: 'edit', resource: `.claude/agent-memory/${id}/**`, effect: 'allow' });
    }
  }

  // Garde final (OC-D-17) : aucune règle d'action `task`, jamais.
  for (const r of rules) {
    if (r.action === 'task') {
      throw new Error(`permissions: action "task" interdite (OC-D-17) (${id})`);
    }
  }
  return { rules, losses };
}

// Émission YAML : tableau de lignes. `"*"` est double-quoté (un `*` nu est un alias YAML, A-03).
export function formatPermissionsYaml(rules) {
  const lines = ['permissions:'];
  for (const r of rules) {
    lines.push(`  - action: ${r.action === '*' ? '"*"' : r.action}`);
    lines.push(`    resource: "${r.resource}"`);
    lines.push(`    effect: ${r.effect}`);
  }
  return lines;
}

// Relecture du format émis par formatPermissionsYaml (et seulement lui).
export function parsePermissionsYaml(linesOrText) {
  const lines = Array.isArray(linesOrText) ? linesOrText : String(linesOrText).split('\n');
  const rules = [];
  let cur = null;
  let started = false;
  for (const line of lines) {
    if (!started) {
      if (line === 'permissions:') started = true;
      continue;
    }
    let m = /^ {2}- action: (.+)$/.exec(line);
    if (m) {
      if (cur) rules.push(cur);
      const a = m[1].trim();
      cur = { action: a === '"*"' ? '*' : a, resource: null, effect: null };
      continue;
    }
    if (!cur) {
      if (line.trim() === '') continue;
      break;
    }
    m = /^ {4}resource: "(.*)"$/.exec(line);
    if (m) {
      cur.resource = m[1];
      continue;
    }
    m = /^ {4}effect: (allow|deny)$/.exec(line);
    if (m) {
      cur.effect = m[1];
      continue;
    }
    break;
  }
  if (cur) rules.push(cur);
  for (const r of rules) {
    if (r.resource === null || r.effect === null) {
      throw new Error('permissions: bloc de règle incomplet à la relecture');
    }
  }
  return rules;
}

// `*` = toute suite (y compris vide et `/`), `?` = un caractère. Itératif, sans RegExp construite :
// pas de retour arrière exponentiel.
export function wildcardMatch(pattern, value) {
  let p = 0;
  let v = 0;
  let star = -1;
  let mark = 0;
  while (v < value.length) {
    if (p < pattern.length && (pattern[p] === '?' || pattern[p] === value[v])) {
      p += 1;
      v += 1;
      continue;
    }
    if (p < pattern.length && pattern[p] === '*') {
      star = p;
      mark = v;
      p += 1;
      continue;
    }
    if (star !== -1) {
      p = star + 1;
      mark += 1;
      v = mark;
      continue;
    }
    return false;
  }
  while (p < pattern.length && pattern[p] === '*') p += 1;
  return p === pattern.length;
}

// Effet d'une action sur une ressource : la DERNIÈRE règle dont action et ressource correspondent.
// Aucune correspondance → 'allow' (base `*:* allow` d'OpenCode, mesurée en P90-D-04).
export function evaluate(rules, action, resource) {
  let effect = 'allow';
  for (const r of rules) {
    if (wildcardMatch(r.action, action) && wildcardMatch(r.resource, resource)) effect = r.effect;
  }
  return effect;
}
