// Séquence des gardes PreToolUse, verdict à refus par défaut, erreur VF-GARDE (P91-D-09, OCED-14).
// Jamais une autorisation par défaut : délai, interpréteur absent, script absent, sortie illisible, code inattendu -> refus.
import { statSync } from "node:fs";
import { resolveCommand } from "./paths.js";
import { runScript as defaultRunScript } from "./run-script.js";

const CAP = 2000;
const cut = (s) => (String(s ?? "").length > CAP ? `${String(s).slice(0, CAP)}…` : String(s ?? ""));

export class GuardRefusal extends Error {
  constructor(kind, script, detail, repair) {
    super(`VF-GARDE [${script}] ${detail} Réparation : ${repair}`);
    this.name = "GuardRefusal";
    this.kind = kind;
    this.script = script;
  }
}

const REPAIR = {
  timeout: "relancer ; si la garde est lente sur ce poste, augmenter `guardTimeoutMs` dans les options du plugin.",
  interpreter: "installer bash ou renseigner l'option `bash` du plugin.",
  missing: "réinstaller le plugin : `dist/scripts` incomplet.",
  unreadable: "signaler la garde : sortie hors contrat `docs/HOOKS-CONTRAT-SORTIE.md`.",
  internal: "relancer la session ; si l'erreur persiste, signaler le pont.",
  exit: "relancer ; si le code persiste, signaler la garde et son code de sortie.",
  deny: "corriger le geste selon le motif ci-dessus, puis le rejouer.",
  ask: "corriger le geste pour qu'il n'exige pas de confirmation, ou le faire valider par un humain depuis une session Claude.",
  exit2: "corriger le geste selon le motif ci-dessus, puis le rejouer.",
};

export function interpretPretool(result, script, ctx = {}) {
  if (result.status === "timeout") {
    throw new GuardRefusal("timeout", script, `délai de ${ctx.timeoutMs ?? "?"} ms dépassé, garde interrompue (SIGKILL), geste refusé.`, REPAIR.timeout);
  }
  if (result.status === "spawn-error") {
    if (result.errorCode === "ENOENT") {
      throw new GuardRefusal("interpreter", script, `interpréteur introuvable (ENOENT) : ${ctx.bin ?? "bash"}, geste refusé.`, REPAIR.interpreter);
    }
    throw new GuardRefusal("internal", script, `lancement de la garde impossible (${result.errorCode ?? "erreur"}), geste refusé.`, REPAIR.internal);
  }
  const code = result.code;
  if (code === 2) {
    const m = cut((result.stderr || "").trim() || (result.stdout || "").trim() || "refus sans motif");
    throw new GuardRefusal("exit2", script, `${m}`, REPAIR.exit2);
  }
  if (code !== 0) {
    throw new GuardRefusal("exit", script, `code de sortie ${code} (${cut((result.stderr || "").trim()).slice(0, 300) || "sans diagnostic"}), geste refusé.`, REPAIR.exit);
  }
  const out = (result.stdout || "").trim();
  if (out === "") return { allow: true };
  let obj;
  try { obj = JSON.parse(out); } catch { obj = undefined; }
  if (obj === undefined || obj === null || typeof obj !== "object" || Array.isArray(obj)) {
    throw new GuardRefusal("unreadable", script, `sortie illisible (JSON objet attendu) : ${cut(out).slice(0, 300)}, geste refusé.`, REPAIR.unreadable);
  }
  const h = obj.hookSpecificOutput;
  if (h && typeof h === "object") {
    const d = h.permissionDecision;
    if (d === "deny") throw new GuardRefusal("deny", script, `${cut(h.permissionDecisionReason || "refus sans motif")}`, REPAIR.deny);
    if (d === "ask") throw new GuardRefusal("ask", script, "la garde demande une confirmation humaine ; aucun humain dans la boucle d'un worker sous OpenCode, geste refusé.", REPAIR.ask);
    if (d === "allow") return { allow: true, systemMessage: typeof obj.systemMessage === "string" ? obj.systemMessage : undefined };
    throw new GuardRefusal("unreadable", script, "sortie illisible (permissionDecision absent ou inconnu), geste refusé.", REPAIR.unreadable);
  }
  const keys = Object.keys(obj).filter((k) => k !== "continue" && k !== "suppressOutput");
  if (typeof obj.systemMessage === "string" && keys.length === 1 && keys[0] === "systemMessage") return { allow: true, systemMessage: obj.systemMessage };
  throw new GuardRefusal("unreadable", script, `sortie illisible (objet sans hookSpecificOutput exploitable) : ${cut(out).slice(0, 300)}, geste refusé.`, REPAIR.unreadable);
}

export async function runGuards(entries, payload, { scriptsDir, bash = "bash", timeoutMs, env, cwd, runScript = defaultRunScript } = {}) {
  const messages = [];
  for (const entry of entries) {
    const cmd = resolveCommand(entry, { scriptsDir, bash });
    try {
      if (!statSync(cmd.scriptPath).isFile()) throw new Error("pas un fichier");
    } catch {
      throw new GuardRefusal("missing", entry.script, `script de garde absent : ${cmd.scriptPath}, geste refusé.`, REPAIR.missing);
    }
    const delay = entry.timeoutMs ?? timeoutMs ?? 15000;
    const result = await runScript({ bin: cmd.bin, args: cmd.args, input: JSON.stringify(payload), env, cwd, timeoutMs: delay });
    const v = interpretPretool(result, entry.script, { timeoutMs: delay, bin: cmd.bin });
    if (v.systemMessage) messages.push({ script: entry.script, message: v.systemMessage });
  }
  return messages;
}
