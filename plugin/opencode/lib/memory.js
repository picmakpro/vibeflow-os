// Lecture bornée de la mémoire d'agent (P91-D-12, OCED-17) : chemin de check-method-budget.sh, jamais déplacé.
// 200 premières lignes par id, perte déclarée ; l'id est validé AVANT tout accès disque (T-91-25).
import { readFileSync } from "node:fs";
import path from "node:path";

export const DEFAULT_ALIASES = {
  vibeflow: ["vibeflow-head", "vf-dev-manager", "vibeflow-design", "vf-design-manager"],
};

const MAX_LINES = 200;
const ID_RE = /^[A-Za-z0-9._-]+$/;

const validId = (id) => typeof id === "string" && ID_RE.test(id) && !id.includes("..") && id !== ".";

function readSection(projectDir, id, maxLines) {
  if (!validId(id)) return null;
  let text;
  try {
    text = readFileSync(path.join(projectDir, ".claude", "agent-memory", id, "MEMORY.md"), "utf8");
  } catch {
    return null; // absent, illisible ou dossier : un agent sans mémoire est normal
  }
  const lines = text.split("\n");
  if (lines.length > 0 && lines[lines.length - 1] === "") lines.pop();
  if (lines.length === 0) return null;
  const kept = lines.slice(0, maxLines);
  let body = kept.join("\n");
  if (lines.length > maxLines) body += `\n[… ${lines.length - maxLines} lignes non injectées — limite de ${maxLines} lignes, D-37-2]`;
  return `# Mémoire d'agent — ${id}\n${body}`;
}

export function readAgentMemory(projectDir, agentId, { aliases = {}, maxLines = MAX_LINES } = {}) {
  if (!validId(agentId)) return null;
  const effective = { ...DEFAULT_ALIASES, ...aliases };
  const ids = Object.hasOwn(effective, agentId) && Array.isArray(effective[agentId]) ? effective[agentId] : [agentId];
  const sections = ids.map((id) => readSection(projectDir, id, maxLines)).filter((s) => s !== null);
  return sections.length ? sections.join("\n\n") : null;
}
