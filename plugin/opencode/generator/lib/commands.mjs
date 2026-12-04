// commands.mjs — conversion des commandes (8 sources + 5 synthétisées) (P90-D-01, P90-D-18, A-11).
// Pure : reçoit l'instantané, ne lit pas le disque. `argument-hint` est retiré (effet non mesuré en 2.4.4).

import { splitFrontmatter, rawDescriptionLine, fieldValue } from './frontmatter.mjs';
import { convertMarkdown } from './skills.mjs';

function cmp(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

// Corps exact d'une commande synthétisée.
export function SYNTH_BODY(id) {
  return `Charge le skill \`${id}\` avec l'outil \`skill\`, puis suis-le.\nDemande : $ARGUMENTS\n`;
}

// Rend { files: Map<'commands/<nom>.md', …>, registry, digests }.
// opts : { rewriter, noticeTriggers, noticeText, exceptionLinesByPath }
export function convertCommands(snapshot, perimeter, skillIds, opts) {
  const files = new Map();
  const registry = [];
  const digests = new Map();
  const byPath = opts.exceptionLinesByPath || {};
  const sources = [...snapshot.keys()].filter((r) => /^commands\/[^/]+\.md$/.test(r)).sort(cmp);
  for (const rel of sources) {
    const name = rel.slice('commands/'.length, -3);
    const dist = `commands/${name}.md`;
    const text = snapshot.get(rel).bytes.toString('utf8');
    const p = splitFrontmatter(text);
    const desc = rawDescriptionLine(p, rel);
    const out = convertMarkdown({
      text,
      distPath: dist,
      rewriter: opts.rewriter,
      noticeTriggers: opts.noticeTriggers,
      noticeText: opts.noticeText,
      exceptionLines: byPath[dist] || [],
      frontmatterLines: ['---', desc, '---'],
    });
    files.set(dist, { bytes: Buffer.from(out, 'utf8'), executable: false });
    const losses = fieldValue(p, 'argument-hint') !== null ? ['argument-hint'] : [];
    registry.push({ source: rel, target: dist, losses });
    digests.set(dist, [
      { field: 'description', status: 'PRESERVED', note: '' },
      { field: 'argument-hint', status: losses.length ? 'LOST' : 'ABSENT', note: losses.length ? 'effet non mesuré sous OpenCode 2.4' : '' },
    ]);
  }
  for (const s of perimeter.synthesizedCommands) {
    if (!skillIds.includes(s.id)) throw new Error(`commands: la commande synthétisée ${s.id} ne correspond à aucun skill`);
    const dist = `commands/${s.id}.md`;
    if (files.has(dist)) throw new Error(`commands: collision de cible ${dist} (commande source et synthétisée)`);
    const fm = ['---', `description: "Charge et suit le skill ${s.id} de VibeFlow."`];
    if (s.agent) fm.push(`agent: ${s.agent}`);
    fm.push('---');
    if ((byPath[dist] || []).length > 0) throw new Error(`commands: exception hors corps (${dist}:${byPath[dist][0]})`);
    files.set(dist, { bytes: Buffer.from(`${fm.join('\n')}\n${SYNTH_BODY(s.id)}`, 'utf8'), executable: false });
    registry.push({ synthesizedFor: s.id, target: dist, losses: [] });
  }
  if (files.size !== perimeter.expected.commands) {
    throw new Error(`commands: ${files.size} commandes produites, ${perimeter.expected.commands} attendues`);
  }
  registry.sort((a, b) => cmp(a.target, b.target));
  return { files, registry, digests };
}
