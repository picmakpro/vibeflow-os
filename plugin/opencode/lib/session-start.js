// Exécuteur agrégé des hooks SessionStart pour la session racine (P91-D-11, OCED-16).
// Lancement des entrées `sessionstart` de la table par réservoir de `concurrency` tâches, résultats rangés dans l'ordre de la
// table, cache `racine → Promise<bloc>`. Un hook en échec n'arrête rien : une ligne `[vf-hook <script>] échec : <motif>`.
// Sens de `tolerant` (91-03) : code non nul absorbé, stdout conservé ; délai, interpréteur ou script absent restent des échecs.
import { existsSync } from "node:fs";
import { entriesFor } from "./bridge-table.js";
import { resolveCommand } from "./paths.js";
import { runScript as defaultRunScript, scriptEnv } from "./run-script.js";

export const SESSION_START_HEADER = "# VibeFlow — contexte de démarrage";

const spaced = (n) => String(n).replace(/\B(?=(\d{3})+(?!\d))/g, " ");
const truncationLine = (cap, lost) => `[… bloc tronqué à ${spaced(cap)} caractères — ${lost} caractères non injectés]`;

function capBlock(block, capChars) {
  if (block.length <= capChars) return block;
  let keep = capChars;
  for (;;) {
    const tail = truncationLine(capChars, block.length - keep);
    if (keep + 1 + tail.length <= capChars || keep === 0) return `${block.slice(0, keep)}\n${tail}`;
    keep--;
  }
}

function readOutput(stdout, script) {
  const text = String(stdout ?? "").trim();
  if (text === "") return { text: null };
  if (text.startsWith("{")) {
    let obj = null;
    try { obj = JSON.parse(text); } catch { obj = null; }
    if (obj && typeof obj === "object" && !Array.isArray(obj)) {
      const ac = obj.hookSpecificOutput?.additionalContext;
      if (typeof ac === "string") return { text: ac.trim() || null };
      if (typeof obj.systemMessage === "string") return { text: obj.systemMessage.trim() || null };
      return { failure: "sortie illisible" };
    }
  }
  void script;
  return { text };
}

export function createSessionStart({
  entries,
  scriptsDir,
  bash = "bash",
  projectDir,
  pluginRoot,
  runScript = defaultRunScript,
  concurrency = 6,
  capChars = 20000,
  defaultTimeoutMs = 10000,
} = {}) {
  const list = Array.isArray(entries) ? entriesFor({ entries }, "sessionstart") : [];
  const cache = new Map();

  async function runEntry(entry, root) {
    const { bin, args, scriptPath } = resolveCommand(entry, { scriptsDir, bash });
    const fail = (why) => `[vf-hook ${entry.script}] échec : ${why}`;
    try {
      if (!existsSync(scriptPath)) return fail(`script introuvable (${scriptPath})`);
      const timeoutMs = entry.timeoutMs ?? defaultTimeoutMs;
      const res = await runScript({
        bin,
        args,
        input: JSON.stringify({ session_id: root, hook_event_name: "SessionStart", source: "startup", cwd: projectDir }),
        env: scriptEnv({ root, projectDir, pluginRoot }),
        cwd: projectDir,
        timeoutMs,
      });
      if (res.status === "timeout") return fail(`délai de ${timeoutMs} ms dépassé`);
      if (res.status === "spawn-error") {
        return fail(res.errorCode === "ENOENT" ? `interpréteur introuvable (${bin})` : `lancement impossible (${res.errorCode})`);
      }
      if (res.code !== 0 && !entry.tolerant) {
        const err = String(res.stderr ?? "").trim().slice(0, 200);
        return fail(`code de sortie ${res.code}${err ? ` — ${err}` : ""}`);
      }
      const out = readOutput(res.stdout, entry.script);
      if (out.failure) return fail(out.failure);
      return out.text;
    } catch (err) {
      return fail(err?.message ?? String(err));
    }
  }

  async function compute(root) {
    const results = new Array(list.length).fill(null);
    let next = 0;
    const worker = async () => {
      for (;;) {
        const i = next++;
        if (i >= list.length) return;
        results[i] = await runEntry(list[i], root);
      }
    };
    const n = Math.max(1, Math.min(concurrency, list.length));
    await Promise.all(Array.from({ length: n }, worker));
    const parts = results.filter((r) => typeof r === "string" && r !== "");
    if (parts.length === 0) return null;
    return capBlock(`${SESSION_START_HEADER}\n\n${parts.join("\n\n")}`, capChars);
  }

  return {
    blockFor(root) {
      if (!cache.has(root)) {
        cache.set(root, compute(root).catch((err) => `${SESSION_START_HEADER}\n\n[vf-hook (exécuteur)] échec : ${err?.message ?? err}`));
      }
      return cache.get(root);
    },
  };
}
