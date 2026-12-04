// build.mjs — orchestrateur du générateur (P90-D-08) : seul à enchaîner les bibliothèques ; il lit le disque
// par fsutil seulement. `buildDist` rend tout le périmètre en mémoire ; `writeDist` l'écrit dans un dossier géré.

import { join } from 'node:path';
import {
  loadSnapshot,
  readText,
  pathExists,
  prepareOutDir,
  writeTree,
  cmpCodeUnits,
} from './lib/fsutil.mjs';
import { loadRules, compileRewriter, validateExceptions, checkExceptions } from './lib/rewrite.mjs';
import { planAgents, convertSubagent, composePrimary, buildRoleReferences } from './lib/agents.mjs';
import { planSkills, convertSkill } from './lib/skills.mjs';
import { convertCommands } from './lib/commands.mjs';
import { collectReferences, collectScripts } from './lib/assets.mjs';
import { buildManifest, serializeManifest } from './lib/manifest.mjs';
import { readNative, collectNative } from './lib/native.mjs';

const T = 'generator/templates/';

export function loadConfig(moduleRoot) {
  const json = (rel) => JSON.parse(readText(join(moduleRoot, rel)));
  const excPath = join(moduleRoot, 'generator/exceptions.json');
  const exceptions = pathExists(excPath) ? validateExceptions(JSON.parse(readText(excPath))) : [];
  return {
    perimeter: json('generator/perimeter.json'),
    topology: json('generator/topology.json'),
    rules: loadRules(json('generator/rules.json')),
    exceptions,
    templates: {
      primary: readText(join(moduleRoot, `${T}vibeflow.md`)),
      endContract: readText(join(moduleRoot, `${T}end-contract.md`)),
      endContractBase: readText(join(moduleRoot, `${T}end-contract-base.md`)),
      notice: readText(join(moduleRoot, `${T}notice.md`)),
      noticeEngine: readText(join(moduleRoot, `${T}notice-engine.md`)),
    },
  };
}

function put(files, path, f) {
  if (files.has(path)) throw new Error(`build: chemin produit deux fois ${path}`);
  files.set(path, f);
}
const textFile = (s) => ({ bytes: Buffer.from(s, 'utf8'), executable: false });

// Rend { files: Map<distRel, {bytes, executable}>, manifest, report }.
export function buildDist({ pluginRoot, moduleRoot }) {
  const cfg = loadConfig(moduleRoot);
  const { perimeter, topology, rules, exceptions, templates } = cfg;
  const snapshot = loadSnapshot(pluginRoot, perimeter);
  const rewriter = compileRewriter(rules);
  const exceptionLinesByPath = {};
  for (const e of exceptions) (exceptionLinesByPath[e.path] ||= []).push(e.line);
  const files = new Map();
  const digests = new Map();
  const fromMap = new Map();
  const common = { rewriter, noticeTriggers: rules.noticeTriggers, noticeText: templates.notice, exceptionLinesByPath };

  // agents
  const agentsPlan = planAgents(snapshot, perimeter, topology);
  const agentResults = new Map();
  for (const g of agentsPlan.generated) {
    const dist = `agents/${g.id}.md`;
    const r = convertSubagent({
      id: g.id,
      sourceRel: g.source,
      sourceText: snapshot.get(g.source).bytes.toString('utf8'),
      topology,
      perimeter,
      rewriter,
      noticeTriggers: rules.noticeTriggers,
      templates: { notice: templates.notice, endContract: templates.endContract, endContractBase: templates.endContractBase },
      exceptionLines: exceptionLinesByPath[dist] || [],
    });
    agentResults.set(g.id, r);
    put(files, dist, textFile(r.text));
    digests.set(dist, r.digest);
    fromMap.set(dist, `plugin/${g.source}`);
  }
  const primary = composePrimary({ topology, template: templates.primary, perimeter });
  put(files, `agents/${perimeter.primary}.md`, textFile(primary.text));
  digests.set(`agents/${perimeter.primary}.md`, primary.digest);
  fromMap.set(`agents/${perimeter.primary}.md`, 'plugin/opencode/generator/templates/vibeflow.md');
  const roles = buildRoleReferences({
    snapshot,
    composed: agentsPlan.composed,
    rewriter,
    noticeTriggers: rules.noticeTriggers,
    noticeText: templates.notice,
    exceptionLinesByPath,
  });
  for (const c of agentsPlan.composed) {
    const dist = `references/opencode-roles/${c.role}.md`;
    put(files, dist, textFile(roles.get(dist)));
    fromMap.set(dist, `plugin/${c.source}`);
  }

  // skills
  const skillsPlan = planSkills(snapshot, perimeter);
  const skillsRegistry = [];
  for (const entry of skillsPlan) {
    const r = convertSkill(entry, snapshot, { ...common, engineNoticeText: templates.noticeEngine, engineNoticeSkills: perimeter.engineNoticeSkills });
    skillsRegistry.push(r.registry);
    const prefix = `${entry.sourceDir}/`;
    for (const [dist, f] of r.files) {
      put(files, dist, f);
      const rel = dist === `skills/${entry.id}/SKILL.md` ? entry.skillFile : `${prefix}${dist.slice(`skills/${entry.id}/`.length)}`;
      fromMap.set(dist, `plugin/${rel}`);
    }
    digests.set(`skills/${entry.id}/SKILL.md`, r.digest);
  }

  // commandes
  const cmds = convertCommands(snapshot, perimeter, skillsPlan.map((e) => e.id), common);
  for (const [dist, f] of cmds.files) put(files, dist, f);
  for (const [dist, d] of cmds.digests) digests.set(dist, d);
  for (const r of cmds.registry) fromMap.set(r.target, r.source ? `plugin/${r.source}` : 'synthesized');

  // commandes natives (92-07, P92-D-08) : copiées octet pour octet, comptées et vérifiées comme tout texte généré
  const natives = collectNative(readNative(moduleRoot), new Set(files.keys()));
  for (const [dist, f] of natives) {
    put(files, dist, f);
    fromMap.set(dist, `plugin/opencode/native/${dist}`);
  }

  // références et scripts
  const refs = collectReferences(snapshot, perimeter, common);
  for (const [dist, f] of refs) {
    put(files, dist, f);
    const m = /^references\/([a-z0-9-]+)-references\/(.*)$/.exec(dist);
    if (m) fromMap.set(dist, `plugin/${m[1]}/references/${m[2]}`);
    else if (dist.startsWith('references/software-architecture-rules/')) {
      fromMap.set(dist, `plugin/software-architecture/rules/${dist.slice('references/software-architecture-rules/'.length)}`);
    }
  }
  const scripts = collectScripts(snapshot, perimeter);
  for (const [dist, f] of scripts) {
    put(files, dist, f);
    const base = dist.slice('scripts/'.length);
    const src = [...snapshot.keys()].find(
      (k) => k.split('/').pop() === base && (/^[^/]+\/scripts\/[^/]+$/.test(k) || perimeter.engineScripts.includes(k)),
    );
    fromMap.set(dist, `plugin/${src}`);
  }

  // comptage résiduel sur les sorties réécrites (A-14) et exceptions
  const rewritten = new Map();
  for (const [path, f] of files) {
    if (path.startsWith('scripts/') || !path.endsWith('.md')) continue;
    rewritten.set(path, f.bytes.toString('utf8'));
  }
  const { uncovered, stale } = checkExceptions(rewritten, exceptions, rules.residualTokens, rules.labData);

  const manifest = buildManifest({
    perimeter,
    agentsPlan,
    agentResults,
    skillsRegistry,
    commandsRegistry: cmds.registry,
    files,
    snapshot,
    fromOf: (p) => fromMap.get(p) || 'generated',
  });
  put(files, 'manifest.json', textFile(serializeManifest(manifest)));
  const counts = {
    agents: [...files.keys()].filter((p) => p.startsWith('agents/')).length,
    skills: skillsPlan.length,
    commands: cmds.files.size,
    natives: natives.size,
    references: [...files.keys()].filter((p) => p.startsWith('references/')).length,
    scripts: scripts.size,
    fichiers: files.size,
    exceptions: exceptions.length,
  };
  return { files, manifest, report: { counts, uncovered, stale, digests } };
}

// Écrit `files` dans outDir (dossier géré : voir prepareOutDir).
export function writeDist(outDir, files, protectedPaths) {
  const dir = prepareOutDir(outDir, protectedPaths);
  writeTree(dir, files);
  return [...files.keys()].sort(cmpCodeUnits).length;
}
