// Lecture bornée de la mémoire d'agent (P91-D-12, OCED-17) : chemin de check-method-budget.sh, jamais déplacé.
// 200 premières lignes par id, perte déclarée ; l'id est validé AVANT tout accès disque (T-91-25).
import { closeSync, constants, fstatSync, lstatSync, openSync, readSync, realpathSync } from "node:fs";
import path from "node:path";

export const DEFAULT_ALIASES = {
  vibeflow: ["vibeflow-head", "vf-dev-manager", "vibeflow-design", "vf-design-manager"],
};

const MAX_LINES = 200;
export const MAX_CHARS = 20000; // plafond par fichier, en plus des 200 lignes (OC-D-24 c) : 200 lignes d'un seul tenant ne passent pas
const ID_RE = /^[A-Za-z0-9._-]+$/;

const validId = (id) => typeof id === "string" && ID_RE.test(id) && !id.includes("..") && id !== ".";

// Fichier régulier RÉELLEMENT sous <projet>/.claude/agent-memory/<id>/ : aucun lien suivi (ni le fichier, ni un dossier du
// chemin), vérifié par lstat puis par realpath comparé au chemin attendu sous le realpath du projet ; ouverture sans suivre
// un lien (O_NOFOLLOW) et sans bloquer sur un tube (O_NONBLOCK) ; lecture bornée à 4 octets par caractère plafonné.
function readConfined(projectDir, id, maxChars) {
  const file = path.join(projectDir, ".claude", "agent-memory", id, "MEMORY.md");
  const st = lstatSync(file);
  if (!st.isFile()) return null; // lien symbolique, dossier, tube, périphérique : jamais lu
  if (st.nlink > 1) return null; // lien dur : le même inode peut être un secret hors de l'arborescence (perte déclarée)
  const expected = path.join(realpathSync(projectDir), ".claude", "agent-memory", id, "MEMORY.md");
  if (realpathSync(file) !== expected) return null; // un dossier du chemin est un lien qui sort de l'arborescence
  const fd = openSync(file, constants.O_RDONLY | (constants.O_NOFOLLOW ?? 0) | (constants.O_NONBLOCK ?? 0));
  try {
    const fst = fstatSync(fd);
    if (!fst.isFile() || fst.nlink > 1 || fst.ino !== st.ino || fst.dev !== st.dev) return null; // remplacé entre le lstat et l'ouverture
    const cap = maxChars * 4 + 4;
    const buf = Buffer.alloc(Math.min(fst.size, cap));
    let n = 0;
    while (n < buf.length) {
      const r = readSync(fd, buf, n, buf.length - n, n);
      if (r === 0) break;
      n += r;
    }
    return { text: buf.subarray(0, n).toString("utf8"), complete: fst.size <= cap };
  } finally {
    closeSync(fd);
  }
}

function readSection(projectDir, id, maxLines, maxChars) {
  if (!validId(id)) return null;
  let got;
  try {
    got = readConfined(projectDir, id, maxChars);
  } catch {
    return null; // absent, illisible ou non confiné : un agent sans mémoire est normal
  }
  if (got === null) return null;
  let text = got.text;
  let charLoss = "";
  if (text.length > maxChars) {
    const lost = text.length - maxChars;
    text = text.slice(0, maxChars);
    charLoss = `\n[… ${got.complete ? lost : `au moins ${lost}`} caractères non injectés — limite de ${maxChars} caractères par fichier]`;
  } else if (!got.complete) {
    charLoss = `\n[… caractères non injectés — limite de ${maxChars} caractères par fichier]`;
  }
  const lines = text.split("\n");
  if (lines.length > 0 && lines[lines.length - 1] === "") lines.pop();
  if (lines.length === 0) return null;
  const kept = lines.slice(0, maxLines);
  let body = kept.join("\n");
  if (lines.length > maxLines) body += `\n[… ${lines.length - maxLines} lignes non injectées — limite de ${maxLines} lignes, D-37-2]`;
  return `# Mémoire d'agent — ${id}\n${body}${charLoss}`;
}

export function readAgentMemory(projectDir, agentId, { aliases = {}, maxLines = MAX_LINES, maxChars = MAX_CHARS } = {}) {
  if (!validId(agentId)) return null;
  const effective = { ...DEFAULT_ALIASES, ...aliases };
  const ids = Object.hasOwn(effective, agentId) && Array.isArray(effective[agentId]) ? effective[agentId] : [agentId];
  const sections = ids.map((id) => readSection(projectDir, id, maxLines, maxChars)).filter((s) => s !== null);
  return sections.length ? sections.join("\n\n") : null;
}
