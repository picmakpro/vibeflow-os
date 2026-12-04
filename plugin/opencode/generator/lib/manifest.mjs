// manifest.mjs — registre `dist/manifest.json` (P90-D-07, A-13). Pure : aucune date, aucun chemin absolu,
// tous les tableaux triés par comparaison de code units. Les empreintes `sha256` des registres agents,
// skills et commandes sont celles de la SOURCE : une source modifiée sans régénération fait diverger le manifeste.

import { cmpCodeUnits, sha256Hex } from './fsutil.mjs';

const byKey = (k) => (a, b) => cmpCodeUnits(a[k], b[k]);

// parts : { perimeter, agentsPlan, agentResults (Map id → {losses, pruned}), skillsRegistry [{source,target,renamedFrom}],
//           commandsRegistry [{source|synthesizedFor,target,losses}], files (Map distRel → {bytes, executable}),
//           snapshot, fromOf (distRel → origine) }
export function buildManifest(parts) {
  const { perimeter, agentsPlan, agentResults, skillsRegistry, commandsRegistry, files, snapshot, fromOf } = parts;
  const sha = (rel) => sha256Hex(snapshot.get(rel).bytes);
  const agents = [];
  for (const g of agentsPlan.generated) {
    const r = agentResults.get(g.id);
    agents.push({
      source: `plugin/${g.source}`,
      sha256: sha(g.source),
      target: `agents/${g.id}.md`,
      losses: [...r.losses].sort(cmpCodeUnits),
      pruned: r.pruned.map((x) => ({ target: x.target, reason: x.reason })).sort(byKey('target')),
    });
  }
  for (const c of agentsPlan.composed) {
    agents.push({ source: `plugin/${c.source}`, sha256: sha(c.source), composedInto: c.composedInto, role: c.role });
  }
  agents.sort(byKey('source'));
  const skills = skillsRegistry
    .map((s) => {
      const o = { source: `plugin/${s.source}`, sha256: sha(s.source), target: s.target };
      if (s.renamedFrom) o.renamedFrom = s.renamedFrom;
      return o;
    })
    .sort(byKey('source'));
  const commands = commandsRegistry
    .map((c) =>
      c.source
        ? { source: `plugin/${c.source}`, sha256: sha(c.source), target: c.target, losses: [...c.losses] }
        : { synthesizedFor: c.synthesizedFor, target: c.target, losses: [...c.losses] },
    )
    .sort(byKey('target'));
  const fileList = [...files.keys()]
    .sort(cmpCodeUnits)
    .map((path) => {
      const f = files.get(path);
      return { path, sha256: sha256Hex(f.bytes), mode: f.executable ? '755' : '644', from: fromOf(path) };
    });
  return {
    format: 1,
    preset: perimeter.preset,
    agents,
    primary: { target: `agents/${perimeter.primary}.md`, template: 'plugin/opencode/generator/templates/vibeflow.md' },
    skills,
    commands,
    files: fileList,
  };
}

export function serializeManifest(m) {
  return `${JSON.stringify(m, null, 2)}\n`;
}

// Homologue généré d'une source (chemin relatif au dépôt, préfixé `plugin/`) :
// { kind, target } | { kind:'composed', composedInto, role } | null.
export function findHomologue(manifest, repoRelSource) {
  for (const a of manifest.agents) {
    if (a.source !== repoRelSource) continue;
    if (a.composedInto) return { kind: 'composed', composedInto: a.composedInto, role: a.role };
    return { kind: 'agent', target: a.target };
  }
  for (const s of manifest.skills) if (s.source === repoRelSource) return { kind: 'skill', target: s.target };
  for (const c of manifest.commands) if (c.source === repoRelSource) return { kind: 'command', target: c.target };
  return null;
}
