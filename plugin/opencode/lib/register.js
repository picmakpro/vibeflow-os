// Enregistrement des agents, skills et commandes générés par la Phase 90, par les transforms de la V2 (P91-D-01, OCED-11).
// Règle d'or : les permissions générées S'AJOUTENT aux permissions par défaut de l'agent (les remplacer donne `ask` partout
// et rejette tout appel d'outil en non interactif, M3b) ; le plugin ne pose JAMAIS `model` (OCED-03, M8).
// Limites déclarées, jamais prouvées en vert ici : U1 (ordre config JSON <-> transform sur `permissions`), U2 (commande
// lancée depuis le TUI), U6 (`path` fichier ou dossier sur un skill qui lit une annexe) — mesure en Phase 93.
import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import path from "node:path";
import { parseFrontmatter } from "./frontmatter.js";

const byCode = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

function listFiles(dir, ext) {
  if (!existsSync(dir)) return [];
  return readdirSync(dir)
    .filter((f) => f.endsWith(ext))
    .filter((f) => { try { return statSync(path.join(dir, f)).isFile(); } catch { return false; } })
    .sort(byCode);
}

function readOne(file, errors, rel) {
  try {
    const { data, body } = parseFrontmatter(readFileSync(file, "utf8"), { file: rel });
    return { data, body };
  } catch (err) {
    errors.push({ file: rel, message: err.message });
    return null;
  }
}

export function readArtifacts(paths) {
  const errors = [];
  const rel = (f) => path.relative(paths.root, f);
  const agents = [];
  for (const f of listFiles(paths.agentsDir, ".md")) {
    const file = path.join(paths.agentsDir, f);
    const r = readOne(file, errors, rel(file));
    if (r) agents.push({ id: f.slice(0, -3), file, data: r.data, body: r.body });
  }
  const skills = [];
  if (existsSync(paths.skillsDir)) {
    for (const d of readdirSync(paths.skillsDir).sort(byCode)) {
      const file = path.join(paths.skillsDir, d, "SKILL.md");
      if (!existsSync(file)) continue;
      const r = readOne(file, errors, rel(file));
      if (r) skills.push({ id: d, file, data: r.data, body: r.body });
    }
  }
  const commands = [];
  for (const f of listFiles(paths.commandsDir, ".md")) {
    const file = path.join(paths.commandsDir, f);
    const r = readOne(file, errors, rel(file));
    if (r) commands.push({ name: f.slice(0, -3), file, data: r.data, body: r.body });
  }
  return { agents, skills, commands, errors };
}

const sameRule = (a, b) => a && b && a.action === b.action && a.resource === b.resource && a.effect === b.effect;

function appendPermissions(agent, rules) {
  if (!Array.isArray(agent.permissions)) throw new Error("permissions par défaut de l'agent illisibles (non tableau) : jamais remplacées");
  const cur = agent.permissions;
  const n = rules.length;
  if (n === 0) return;
  const tail = cur.slice(cur.length - n);
  if (tail.length === n && tail.every((r, i) => sameRule(r, rules[i]))) return; // rejeu du transform : déjà ajoutées
  for (const r of rules) cur.push({ action: r.action, resource: r.resource, effect: r.effect });
}

export async function installRegistrations(ctx, { paths, notes }) {
  const art = readArtifacts(paths);
  const out = { agents: [], skills: [], commands: [], errors: art.errors };
  const fail = (relFile, message) => {
    out.errors.push({ file: relFile, message });
    notes?.addGlobal(`[vf-bridge] artefact ${relFile} non enregistré : ${message}`);
  };
  for (const e of art.errors) notes?.addGlobal(`[vf-bridge] artefact ${e.file} non enregistré : ${e.message}`);
  const rel = (f) => path.relative(paths.root, f);

  const pending = [];
  pending.push(
    ctx.agent.transform((editor) => {
      for (const ag of art.agents) {
        try {
          editor.update(ag.id, (a) => {
            const d = ag.data;
            if (d.description !== undefined) a.description = d.description;
            if (d.mode !== undefined) a.mode = d.mode;
            if (d.hidden !== undefined) a.hidden = d.hidden;
            if (d.steps !== undefined) a.steps = d.steps;
            a.system = ag.body;
            appendPermissions(a, Array.isArray(d.permissions) ? d.permissions : []);
          });
          if (!out.agents.includes(ag.id)) out.agents.push(ag.id);
        } catch (err) {
          fail(rel(ag.file), err.message);
        }
      }
    }),
  );
  pending.push(
    ctx.skill.transform((editor) => {
      for (const sk of art.skills) {
        try {
          editor.add({
            id: sk.id,
            name: sk.data.name ?? sk.id,
            description: sk.data.description ?? "",
            path: sk.file,
            content: sk.body,
          });
          if (!out.skills.includes(sk.id)) out.skills.push(sk.id);
        } catch (err) {
          fail(rel(sk.file), err.message);
        }
      }
    }),
  );
  pending.push(
    ctx.command.transform((editor) => {
      for (const cmd of art.commands) {
        try {
          const template = cmd.body;
          const agent = cmd.data.agent;
          editor.add({
            name: cmd.name,
            description: cmd.data.description ?? "",
            execute: async (input) => {
              const text = template.split("$ARGUMENTS").join(input?.prompt?.text ?? "");
              if (agent) await ctx.session.switchAgent({ sessionID: input.sessionID, agent });
              await ctx.session.prompt({ sessionID: input.sessionID, text });
            },
          });
          if (!out.commands.includes(cmd.name)) out.commands.push(cmd.name);
        } catch (err) {
          fail(rel(cmd.file), err.message);
        }
      }
    }),
  );
  try { await Promise.all(pending); } catch (err) { fail("(transforms)", err.message); }
  return out;
}
