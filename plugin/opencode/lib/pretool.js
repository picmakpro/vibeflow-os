// Crochet `execute.before` : liste blanche d'outils puis gardes PreToolUse pontées, refus par défaut (OCED-13, OCED-14,
// P91-D-08, P91-D-09, P91-D-10, OC-D-24 a-b).
// Le gestionnaire est ENTIÈREMENT enveloppé : toute exception interne devient un refus `internal`, jamais une autorisation.
// Le drapeau `codemode` n'exempte rien (P91-D-10). Un outil hors liste blanche est refusé (tool-policy.js) ; `patch` est éclaté
// en gestes Write/Edit par fichier ; le `cwd` effectif d'un `shell` est transmis aux gardes (payload ET dossier de lancement
// restent ceux du projet pour le processus de la garde).
// Limites déclarées, jamais simulées en vert : U4 (pouvoir réel de Code Mode sur shell/write : catalogue mesuré, voir le README
// du module ; `execute` est refusé par défaut) ; U5 (chemin relatif résolu contre le dossier de la session, `session.get` ->
// `location.directory`, sinon contre le projet).
import { GuardRefusal, runGuards } from "./guards.js";
import { buildPayload } from "./tool-map.js";
import { ToolRefusal, planCall } from "./tool-policy.js";
import { entriesFor } from "./bridge-table.js";
import { scriptEnv, runScript as defaultRunScript } from "./run-script.js";

export async function installPretool(ctx, { table, tableError, paths, roots, index, notes, runScript = defaultRunScript, options = {}, projectDir, allowTools } = {}) {
  const allow = allowTools instanceof Set ? allowTools : new Set(allowTools ?? []);
  await ctx.tool.hook("execute.before", async (event) => {
    try {
      if (tableError) throw new Error(`table de pont illisible : ${tableError?.message ?? tableError}`);
      const root = await roots.resolve(event.sessionID);
      index.write(event.sessionID, root);
      const sessionDir = typeof roots.directory === "function" ? await roots.directory(event.sessionID) : undefined;
      let plan;
      try {
        plan = planCall({ tool: event.tool, input: event.input, projectDir, sessionDir, allow });
      } catch (err) {
        if (err instanceof ToolRefusal) throw new GuardRefusal("tool", "vf-bridge", err.message, err.repair ?? "ouvrir l'outil par `VF_ALLOW_TOOLS` ou utiliser un outil autorisé.");
        throw err;
      }
      if (plan.kind !== "guard") return;
      for (const call of plan.calls) {
        const entries = entriesFor(table, "pretool", call.toolName);
        if (entries.length === 0) continue;
        const payload = buildPayload({ root, cwd: plan.cwd, toolName: call.toolName, toolInput: call.toolInput, agent: event.agent });
        const messages = await runGuards(entries, payload, {
          scriptsDir: paths.scriptsDir,
          bash: options.bash ?? "bash",
          timeoutMs: options.guardTimeoutMs,
          env: scriptEnv({ root, projectDir, pluginRoot: paths.root }),
          cwd: projectDir,
          runScript,
        });
        for (const m of messages) notes?.addForSession(root, `[vf-hook ${m.script}] ${m.message}`);
      }
    } catch (err) {
      if (err instanceof GuardRefusal) throw err;
      throw new GuardRefusal("internal", "vf-bridge", `erreur interne du pont, geste refusé : ${err?.message ?? err}.`, "relancer la session ; si l'erreur persiste, signaler le pont.");
    }
  });
}
