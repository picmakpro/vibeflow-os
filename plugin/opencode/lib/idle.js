// Gardes de fin par `session.hook("experimental.idle")` (P91-D-13, OCED-18) : racine seulement, une seule relance par racine.
// La fin de tour n'est pas bloquable sous OpenCode (R22) : exit 2 d'une garde = violation → un message synthétique, une fois.
// Verrou « en cours » : tient pendant l'exécution des gardes (idle simultanés) ; compteur « relancée » : posé AVANT l'appel
// à `synthetic` (réentrance : un idle déclenché par la relance elle-même). Le compteur n'est jamais remis à zéro.
import { existsSync } from "node:fs";
import { resolveCommand } from "./paths.js";
import { runScript as defaultRunScript, scriptEnv } from "./run-script.js";
import { entriesFor } from "./bridge-table.js";

export const RELAUNCH_HEADER =
  "[vf-garde-fin] Une garde de fin refuse de clore ce tour — la fin de tour n'est pas bloquée sous OpenCode ; une seule relance. Traite le point ci-dessous avant de rendre la main :";
export const IDLE_UNAVAILABLE_NOTE =
  "[vf-bridge] `experimental.idle` indisponible sur cette version d'OpenCode : les gardes de fin `guard-planning-updated` et `guard-fin-de-geste` ne sont pas jouées (dégradation déclarée).";

export function installIdle(
  ctx,
  { entries, scriptsDir, bash = "bash", projectDir, pluginRoot, roots, notes, runScript = defaultRunScript, timeoutMs = 15000 } = {},
) {
  const stops = Array.isArray(entries) ? entriesFor({ entries }, "stop") : [];
  const launched = new Set();
  const running = new Set();

  async function playGuard(entry, root) {
    const { bin, args, scriptPath } = resolveCommand(entry, { scriptsDir, bash });
    const errNote = (why) => ({ error: `[vf-bridge] garde de fin ${entry.script} en échec : ${why}` });
    if (!existsSync(scriptPath)) return errNote(`script introuvable (${scriptPath})`);
    const limit = entry.timeoutMs ?? timeoutMs;
    const res = await runScript({
      bin,
      args,
      input: JSON.stringify({ session_id: root, hook_event_name: "Stop", cwd: projectDir, stop_hook_active: false }),
      env: scriptEnv({ root, projectDir, pluginRoot }),
      cwd: projectDir,
      timeoutMs: limit,
    });
    if (res.status === "timeout") return errNote(`délai de ${limit} ms dépassé`);
    if (res.status === "spawn-error") {
      return errNote(res.errorCode === "ENOENT" ? `interpréteur introuvable (${bin})` : `lancement impossible (${res.errorCode})`);
    }
    if (res.code === 2) {
      const msg = String(res.stderr ?? "").trim() || String(res.stdout ?? "").trim() || "violation sans message";
      return { violation: `[${entry.script}] ${msg}` };
    }
    if (res.code === 0) {
      const out = String(res.stdout ?? "").trim();
      if (out === "") return {};
      let obj = null;
      try { obj = JSON.parse(out); } catch { obj = null; }
      if (obj && typeof obj === "object" && typeof obj.systemMessage === "string") {
        return { note: `[vf-bridge] garde de fin ${entry.script} : ${obj.systemMessage}` };
      }
      return errNote("sortie illisible");
    }
    const err = String(res.stderr ?? "").trim().slice(0, 200);
    return errNote(`code de sortie ${res.code}${err ? ` — ${err}` : ""}`);
  }

  async function runGuards(root) {
    const violations = [];
    for (const entry of stops) {
      let r;
      try {
        r = await playGuard(entry, root);
      } catch (err) {
        r = { error: `[vf-bridge] garde de fin ${entry.script} en échec : ${err?.message ?? err}` };
      }
      if (r.violation) violations.push(r.violation);
      const note = r.error ?? r.note;
      if (note) notes.addForSession(root, note);
    }
    return violations;
  }

  const handler = async (event) => {
    let root;
    try {
      root = await roots.resolve(event?.sessionID);
    } catch (err) {
      console.error(`[vf-bridge] garde de fin : racine introuvable : ${err?.message ?? err}`);
      try { notes.addForSession(event?.sessionID, `[vf-bridge] garde de fin non jouée : ${err?.message ?? err}`); } catch { /* sans effet */ }
      return;
    }
    try {
      if (event.sessionID !== root) return;
      if (Array.isArray(event.background) && event.background.length > 0) return;
      if (launched.has(root)) return;
      if (running.has(root)) return;
      running.add(root);
      let violations;
      try {
        violations = await runGuards(root);
      } finally {
        running.delete(root);
      }
      if (violations.length === 0) return;
      const payload = { sessionID: root, text: `${RELAUNCH_HEADER}\n${violations.join("\n")}`, description: "vf-garde-fin" };
      launched.add(root); // avant l'appel
      try {
        await ctx.session.synthetic(payload);
      } catch (err) {
        console.error(`[vf-bridge] relance de fin de tour impossible : ${err?.message ?? err}`);
        notes.addForSession(root, `[vf-bridge] relance de fin de tour impossible : ${err?.message ?? err}`);
      }
    } catch (err) {
      console.error(`[vf-bridge] garde de fin : ${err?.message ?? err}`);
    }
  };

  try {
    if (typeof ctx?.session?.hook !== "function") throw new Error("session.hook absent");
    ctx.session.hook("experimental.idle", handler);
  } catch (err) {
    console.error(`${IDLE_UNAVAILABLE_NOTE} (${err?.message ?? err})`);
    notes.addGlobal(IDLE_UNAVAILABLE_NOTE);
    return { installed: false };
  }
  return { installed: true };
}
