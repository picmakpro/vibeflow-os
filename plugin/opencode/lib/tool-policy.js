// Politique d'outils du pont PreToolUse (OC-D-24 a, b ; audit-91) : LISTE BLANCHE, refus par défaut.
// Un nom d'outil inconnu est refusé. Les noms sont normalisés avant toute correspondance (casse, alias `bash` -> `shell`,
// `task` -> `subagent`, `apply_patch` -> `patch`, `experimental_image_generate` -> `generate_image`), comme le fait OpenCode
// lui-même pour ses permissions. Trois issues pour un appel :
//   - `pass`  : outil en lecture seule nommé (`read`, `glob`, `grep`, `webfetch`, `websearch`, `question`, `skill`,
//               `subagent`, `todowrite`, `todoread`) ou ouvert par la liste explicite `VF_ALLOW_TOOLS` ;
//   - `guard` : outil d'écriture ou d'exécution connu (`shell`, `write`, `edit`, `patch`) : la liste de gestes à faire
//               passer par les gardes, avec le `cwd` effectif ; `patch` est ÉCLATÉ par fichier ;
//   - refus   : `ToolRefusal` (outil inconnu, MCP, `execute`, `generate_image`, `automation_create` d'action `shell`/`code`,
//               patch illisible, `cwd` hors projet, `program` qui n'est pas un shell connu).
// Limite déclarée : un outil ouvert par `VF_ALLOW_TOOLS` n'a AUCUNE garde ; la liste est explicite (noms exacts, jamais de
// joker) et vient de l'environnement du processus OpenCode, hors de portée du modèle.
import { realpathSync } from "node:fs";
import path from "node:path";

export class ToolRefusal extends Error {
  constructor(message, repair) {
    super(message);
    this.name = "ToolRefusal";
    this.repair = repair;
  }
}

const ALIASES = new Map([
  ["bash", "shell"],
  ["task", "subagent"],
  ["apply_patch", "patch"],
  ["experimental_image_generate", "generate_image"],
  ["experimental_video_generate", "generate_video"],
]);

export const READ_ONLY_TOOLS = Object.freeze(["read", "glob", "grep", "webfetch", "websearch", "question", "skill", "subagent", "todowrite", "todoread"]);
const READ_ONLY = new Set(READ_ONLY_TOOLS);

export const KNOWN_SHELLS = Object.freeze(["sh", "bash", "zsh", "dash", "ksh", "fish"]);

const REPAIR_ALLOW = "ouvrir l'outil par une liste explicite dans `VF_ALLOW_TOOLS` (noms séparés par des virgules, sans joker) — il n'aura alors aucune garde.";

export function normalizeTool(name) {
  if (typeof name !== "string") return "";
  const l = name.trim().toLowerCase();
  return ALIASES.get(l) ?? l;
}

// `VF_ALLOW_TOOLS` : « a,b c » -> Set normalisé. Un joker (`*`, `?`) ou un nom vide n'ouvre rien.
export function parseAllowList(value) {
  const out = new Set();
  const raw = Array.isArray(value) ? value : String(value ?? "").split(/[\s,]+/);
  for (const item of raw) {
    const n = normalizeTool(item);
    if (n !== "" && /^[a-z0-9_.:-]+$/.test(n)) out.add(n);
  }
  return out;
}

const isObj = (v) => v !== null && typeof v === "object" && !Array.isArray(v);
const str = (v) => typeof v === "string";

function lexicalInside(root, p) {
  const rel = path.relative(root, p);
  return rel === "" || (!rel.startsWith("..") && !path.isAbsolute(rel));
}

const real = (p) => {
  try { return realpathSync(p); } catch { return null; }
};

// Le dossier est dans le projet : lexicalement ET après résolution des liens symboliques (un lien qui sort du projet est refusé).
export function insideProject(projectDir, dir) {
  const rd = real(dir);
  const rp = real(projectDir);
  if (rd !== null && rp !== null) return lexicalInside(rp, rd);
  return lexicalInside(projectDir, dir) || (rp !== null && lexicalInside(rp, dir));
}

function need(input, tool, ...keys) {
  if (!isObj(input)) throw new TypeError(`entrée de l'outil « ${tool} » inexploitable (objet attendu)`);
  for (const k of keys) if (!str(input[k])) throw new TypeError(`entrée de l'outil « ${tool} » : champ requis « ${k} » absent`);
}

// Chemin d'un outil de fichier : `path`, sinon `filePath` (les deux sont lus par OpenCode). Relatif -> dossier de la session.
function filePathOf(input, tool, base) {
  if (!isObj(input)) throw new TypeError(`entrée de l'outil « ${tool} » inexploitable (objet attendu)`);
  const p = str(input.path) ? input.path : input.filePath;
  if (!str(p) || p === "") throw new TypeError(`entrée de l'outil « ${tool} » : champ requis « path » absent`);
  if (p.includes("\0")) throw new TypeError(`entrée de l'outil « ${tool} » : chemin invalide (octet NUL)`);
  return path.resolve(base, p);
}

// ---- patch ------------------------------------------------------------------------------------------------------------
// Format `*** Begin Patch … *** End Patch` (`*** Add|Update|Delete File: <chemin>`, `*** Move to: <chemin>`).
export function parsePatch(text) {
  const fail = (why) => new ToolRefusal(`patch illisible, geste refusé : ${why}.`, "reformuler le patch au format `*** Begin Patch` … `*** End Patch`, ou utiliser les outils `write` et `edit`.");
  if (!str(text) || text.trim() === "") throw fail("texte du patch absent");
  if (text.includes("\0")) throw fail("octet NUL");
  const lines = text.replace(/\r\n/g, "\n").split("\n");
  let a = 0;
  while (a < lines.length && lines[a].trim() === "") a++;
  let z = lines.length - 1;
  while (z > a && lines[z].trim() === "") z--;
  if (lines[a]?.trim() !== "*** Begin Patch") throw fail("« *** Begin Patch » absent");
  if (z <= a || lines[z].trim() !== "*** End Patch") throw fail("« *** End Patch » absent");
  const ops = [];
  let cur = null;
  const filePath = (m) => {
    const p = m[1].trim();
    if (p === "") throw fail("chemin de fichier vide");
    return p;
  };
  for (let k = a + 1; k < z; k++) {
    const l = lines[k];
    let m;
    if ((m = /^\*\*\* Add File:\s*(.*)$/.exec(l))) { cur = { type: "add", path: filePath(m), body: [] }; ops.push(cur); continue; }
    if ((m = /^\*\*\* Update File:\s*(.*)$/.exec(l))) { cur = { type: "update", path: filePath(m), move: undefined, old: [], neu: [] }; ops.push(cur); continue; }
    if ((m = /^\*\*\* Delete File:\s*(.*)$/.exec(l))) { cur = { type: "delete", path: filePath(m) }; ops.push(cur); continue; }
    if ((m = /^\*\*\* Move to:\s*(.*)$/.exec(l))) {
      if (!cur || cur.type !== "update" || cur.move !== undefined) throw fail("« *** Move to » hors d'un « *** Update File »");
      cur.move = filePath(m);
      continue;
    }
    if (l.trim() === "*** End of File") continue;
    if (l.startsWith("*** ")) throw fail(`marqueur inconnu « ${l.slice(0, 40)} »`);
    if (!cur) throw fail("ligne avant tout fichier");
    if (cur.type === "delete") { if (l.trim() !== "") throw fail("contenu sous « *** Delete File »"); continue; }
    if (cur.type === "add") {
      if (!l.startsWith("+")) { if (l === "") continue; throw fail("ligne d'ajout sans « + »"); }
      cur.body.push(l.slice(1));
      continue;
    }
    if (l.startsWith("@@") || l === "") { if (l === "") { cur.old.push(""); cur.neu.push(""); } continue; }
    const c = l[0];
    if (c === " ") { cur.old.push(l.slice(1)); cur.neu.push(l.slice(1)); }
    else if (c === "-") cur.old.push(l.slice(1));
    else if (c === "+") cur.neu.push(l.slice(1));
    else throw fail("ligne de hunk hors « + », « - », « espace »");
  }
  if (ops.length === 0) throw fail("aucun fichier visé");
  return ops;
}

// Gestes Claude équivalents, par fichier : ajout -> Write ; mise à jour -> Edit ; déplacement -> Edit de la source ET Write de
// la destination ; suppression -> Write (contenu vide) : toute garde d'écriture voit le chemin visé.
export function patchToCalls(text, base) {
  const calls = [];
  for (const op of parsePatch(text)) {
    const file = path.resolve(base, op.path);
    if (op.type === "add") calls.push({ toolName: "Write", toolInput: { file_path: file, content: op.body.join("\n") } });
    else if (op.type === "delete") calls.push({ toolName: "Write", toolInput: { file_path: file, content: "" } });
    else {
      calls.push({ toolName: "Edit", toolInput: { file_path: file, old_string: op.old.join("\n"), new_string: op.neu.join("\n") } });
      if (op.move !== undefined) calls.push({ toolName: "Write", toolInput: { file_path: path.resolve(base, op.move), content: op.neu.join("\n") } });
    }
  }
  return calls;
}

// ---- décision ---------------------------------------------------------------------------------------------------------
export function planCall({ tool, input, projectDir, sessionDir, allow = new Set() } = {}) {
  const t = normalizeTool(tool);
  if (t === "") throw new ToolRefusal("nom d'outil absent ou illisible, geste refusé.", "relancer ; si l'erreur persiste, signaler le pont.");
  const base = sessionDir || projectDir;
  switch (t) {
    case "shell": {
      need(input, t, "command");
      const wd = input.workdir ?? input.cwd;
      if (wd !== undefined && !str(wd)) throw new ToolRefusal("`workdir` du shell illisible (chaîne attendue), geste refusé.", "passer un dossier de travail sous le projet.");
      const cwd = wd === undefined || wd === "" ? base : path.resolve(base, wd);
      if (!insideProject(projectDir, cwd)) {
        throw new ToolRefusal(`dossier de travail du shell hors du projet (${cwd}), geste refusé.`, "lancer la commande depuis un dossier du projet.");
      }
      for (const key of ["program", "shell"]) {
        if (input[key] === undefined) continue;
        const prog = str(input[key]) ? path.basename(input[key].trim()).toLowerCase() : "";
        if (!KNOWN_SHELLS.includes(prog)) {
          throw new ToolRefusal(`programme « ${str(input[key]) ? input[key].slice(0, 60) : typeof input[key]} » : pas un shell connu (${KNOWN_SHELLS.join(", ")}), geste refusé.`, "passer la commande à un shell connu : les gardes lisent une commande de shell.");
        }
      }
      return { kind: "guard", cwd, calls: [{ toolName: "Bash", toolInput: { command: input.command } }] };
    }
    case "write": {
      need(input, t, "content");
      return { kind: "guard", cwd: base, calls: [{ toolName: "Write", toolInput: { file_path: filePathOf(input, t, base), content: input.content } }] };
    }
    case "edit": {
      need(input, t, "oldString", "newString");
      const ti = { file_path: filePathOf(input, t, base), old_string: input.oldString, new_string: input.newString };
      if (input.replaceAll !== undefined) ti.replace_all = input.replaceAll;
      return { kind: "guard", cwd: base, calls: [{ toolName: "Edit", toolInput: ti }] };
    }
    case "read": {
      const ti = { file_path: filePathOf(input, t, base) };
      if (input.offset !== undefined) ti.offset = input.offset;
      if (input.limit !== undefined) ti.limit = input.limit;
      return { kind: "guard", cwd: base, calls: [{ toolName: "Read", toolInput: ti }] };
    }
    case "patch": {
      if (!isObj(input)) throw new TypeError("entrée de l'outil « patch » inexploitable (objet attendu)");
      return { kind: "guard", cwd: base, calls: patchToCalls(input.patchText, base) };
    }
    case "automation_create": {
      if (allow.has(t)) return { kind: "pass" };
      const type = isObj(input) && isObj(input.action) ? input.action.type : undefined;
      if (type === "prompt") return { kind: "pass" };
      throw new ToolRefusal(
        `création d'automatisation d'action « ${str(type) ? type : "illisible"} » refusée : seule l'action \`prompt\` passe par défaut (une action \`shell\` ou \`code\` s'exécute plus tard, hors de toute garde).`,
        REPAIR_ALLOW,
      );
    }
    default:
  }
  if (READ_ONLY.has(t) || allow.has(t)) return { kind: "pass" };
  throw new ToolRefusal(`outil « ${String(tool).slice(0, 80)} » non autorisé (liste blanche : outil inconnu, MCP, \`execute\` et \`generate_image\` refusés par défaut), geste refusé.`, REPAIR_ALLOW);
}
