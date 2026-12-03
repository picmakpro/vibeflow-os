// dispatch-graph.mjs — graphe de dispatch calculé depuis les permissions GÉNÉRÉES (P90-D-03, OCED-06).
// Pure : reçoit les textes générés, ne lit pas le disque. On relit le frontmatter émis puis on évalue
// la règle « dernière correspondance gagne » sur chaque cible : ce qui est mesuré est ce qu'OpenCode
// appliquera, pas ce que le générateur croit avoir écrit. La profondeur est la PLUS LONGUE chaîne.

import { splitFrontmatter } from './frontmatter.mjs';
import { parsePermissionsYaml, evaluate } from './permissions.mjs';

export const PROBE = '__sonde-inconnue__';

function cmp(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

// agentTexts : Map<id, texte généré> ; externals : agents feuilles posés ailleurs.
// Rend Map<id, cibles autorisées> ; la sonde inconnue présente signale un joker.
export function buildDispatchGraph(agentTexts, externals) {
  const ids = [...agentTexts.keys()].sort(cmp);
  const universe = [...new Set([...ids, ...externals, PROBE])].sort(cmp);
  const graph = new Map();
  for (const id of ids) {
    const p = splitFrontmatter(agentTexts.get(id));
    const rules = parsePermissionsYaml(p.fmLines);
    const targets = universe.filter((t) => evaluate(rules, 'subagent', t) === 'allow');
    graph.set(id, targets);
  }
  return graph;
}

// Profondeur la plus longue depuis le primaire (primaire = 0). Rend { depthOf, maxDepth, problems }.
// problems : { code: 'joker' | 'cycle', id }.
export function depthReport(graph, { primary, externals }) {
  const ext = new Set(externals);
  const depthOf = new Map();
  const problems = [];
  const state = new Map(); // id -> 'visiting' | 'done'
  const jokerSeen = new Set();
  function visit(id, depth) {
    if ((depthOf.get(id) ?? -1) < depth) depthOf.set(id, depth);
    if (!graph.has(id)) return;
    if (state.get(id) === 'visiting') {
      problems.push({ code: 'cycle', id });
      return;
    }
    state.set(id, 'visiting');
    for (const t of graph.get(id)) {
      if (t === PROBE) {
        if (!jokerSeen.has(id)) {
          jokerSeen.add(id);
          problems.push({ code: 'joker', id });
        }
        continue;
      }
      if (ext.has(t) && !graph.has(t)) {
        if ((depthOf.get(t) ?? -1) < depth + 1) depthOf.set(t, depth + 1);
        continue;
      }
      visit(t, depth + 1);
    }
    state.set(id, 'done');
  }
  visit(primary, 0);
  // jokers d'agents non atteints depuis le primaire : signalés aussi
  for (const [id, targets] of graph) {
    if (targets.includes(PROBE) && !jokerSeen.has(id)) problems.push({ code: 'joker', id });
  }
  let maxDepth = 0;
  for (const d of depthOf.values()) if (d > maxDepth) maxDepth = d;
  return { depthOf, maxDepth, problems };
}

// Refus { code:'profondeur', path:'agents/<id>.md', detail }. Aucun refus = [].
export function checkDispatchDepth(graph, { primary, externals, composedIds = [], maxDepth = 2 }) {
  const out = [];
  const ext = new Set(externals);
  const rep = depthReport(graph, { primary, externals });
  const file = (id) => `agents/${id}.md`;
  for (const id of composedIds) {
    if (graph.has(id)) out.push({ code: 'profondeur', path: file(id), detail: `agent composé présent (${id} vit dans le primaire)` });
  }
  for (const pb of rep.problems) {
    const detail = pb.code === 'joker'
      ? `joker de dispatch : une cible inconnue est autorisée (${pb.id})`
      : `cycle de dispatch passant par ${pb.id}`;
    out.push({ code: 'profondeur', path: file(pb.id), detail });
  }
  const hasTargets = (id) => graph.has(id) && graph.get(id).some((t) => t !== PROBE);
  for (const [id, d] of rep.depthOf) {
    if (!graph.has(id)) continue;
    for (const t of graph.get(id)) {
      if (t === PROBE || (ext.has(t) && !graph.has(t))) continue;
      if (hasTargets(t) && d + 1 >= maxDepth) {
        out.push({
          code: 'profondeur',
          path: file(id),
          detail: `chaîne trop profonde : ${id} (profondeur ${d}) dispatche ${t}, qui dispatche lui-même (maximum ${maxDepth})`,
        });
      }
    }
  }
  if (rep.maxDepth > maxDepth) {
    const deepest = [...rep.depthOf].filter(([, d]) => d > maxDepth).map(([id]) => id).sort(cmp)[0];
    out.push({ code: 'profondeur', path: file(deepest), detail: `profondeur ${rep.maxDepth} > ${maxDepth}` });
  }
  return out.sort((a, b) => cmp(a.path, b.path) || cmp(a.detail, b.detail));
}
