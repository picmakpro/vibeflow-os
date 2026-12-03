// assets.mjs — références des modules à agents, règles de software-architecture et scripts à plat
// (P90-D-07 amendé A-10, P90-D-09). Pure : reçoit l'instantané, ne lit pas le disque.

import { convertMarkdown } from './skills.mjs';

function cmp(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

function emitFile(snapshot, srcRel, distRel, opts) {
  const f = snapshot.get(srcRel);
  if (!srcRel.endsWith('.md')) return { bytes: Buffer.from(f.bytes), executable: f.executable };
  const text = convertMarkdown({
    text: f.bytes.toString('utf8'),
    distPath: distRel,
    rewriter: opts.rewriter,
    noticeTriggers: opts.noticeTriggers,
    noticeText: opts.noticeText,
    exceptionLines: (opts.exceptionLinesByPath || {})[distRel] || [],
  });
  return { bytes: Buffer.from(text, 'utf8'), executable: f.executable };
}

// Références : modules à agents sans SKILL.md racine → references/<module>-references/… ; règles de
// perimeter.rulesDirs. Rend Map<'references/…', {bytes, executable}>.
export function collectReferences(snapshot, perimeter, opts) {
  const out = new Map();
  const excluded = new Set(perimeter.excludedReferences || []);
  for (const mod of perimeter.modules) {
    const rootSkill = snapshot.has(`${mod}/SKILL.md`);
    const hasAgents = snapshot.has(`${mod}/AGENT.md`) || [...snapshot.keys()].some((k) => k.startsWith(`${mod}/agents/`));
    if (rootSkill || !hasAgents) continue;
    for (const rel of [...snapshot.keys()].sort(cmp)) {
      if (!rel.startsWith(`${mod}/references/`) || excluded.has(rel)) continue;
      const dist = `references/${mod}-references/${rel.slice(`${mod}/references/`.length)}`;
      out.set(dist, emitFile(snapshot, rel, dist, opts));
    }
  }
  for (const [mod, target] of Object.entries(perimeter.rulesDirs || {})) {
    for (const rel of [...snapshot.keys()].sort(cmp)) {
      if (!rel.startsWith(`${mod}/rules/`)) continue;
      const dist = `${target}/${rel.slice(`${mod}/rules/`.length)}`;
      out.set(dist, emitFile(snapshot, rel, dist, opts));
    }
  }
  return out;
}

// Scripts à plat : fichiers directs de <module>/scripts/ (modules du périmètre et extraDirs) et scripts de
// l'engine, copiés sans réécriture. Rend Map<'scripts/<base>', {bytes, executable}>.
export function collectScripts(snapshot, perimeter) {
  const out = new Map();
  const origin = new Map();
  const roots = new Set([...perimeter.modules, ...perimeter.extraDirs]);
  const add = (rel) => {
    const base = rel.split('/').pop();
    const dist = `scripts/${base}`;
    if (origin.has(dist)) throw new Error(`assets: collision de nom de script ${base} (${origin.get(dist)}, ${rel})`);
    origin.set(dist, rel);
    const f = snapshot.get(rel);
    out.set(dist, { bytes: Buffer.from(f.bytes), executable: f.executable });
  };
  for (const rel of [...snapshot.keys()].sort(cmp)) {
    const parts = rel.split('/');
    if (parts.length === 3 && parts[1] === 'scripts' && roots.has(parts[0])) add(rel);
  }
  for (const rel of perimeter.engineScripts || []) add(rel);
  return out;
}
