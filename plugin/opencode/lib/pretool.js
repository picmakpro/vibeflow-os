// Crochet `execute.before` : gardes PreToolUse pontées, refus par défaut (OCED-13, OCED-14, P91-D-08, P91-D-09, P91-D-10).
// Le gestionnaire est ENTIÈREMENT enveloppé : toute exception interne devient un refus `internal`, jamais une autorisation.
// Le drapeau `codemode` n'exempte rien (P91-D-10).
// Limites déclarées, jamais simulées en vert : U4 (pouvoir réel de Code Mode sur shell/write : non mesuré, R25 en Phase 93) ;
// U5 (chemin relatif résolu contre ctx.location.directory ; le cwd d'un agent après un déplacement de worktree n'est pas mesuré).
import { GuardRefusal, runGuards } from "./guards.js";
import { buildPayload, mapTool } from "./tool-map.js";
import { entriesFor } from "./bridge-table.js";
import { scriptEnv, runScript as defaultRunScript } from "./run-script.js";

export function installPretool(ctx, { table, tableError, paths, roots, index, notes, runScript = defaultRunScript, options = {}, projectDir } = {}) {
  ctx.tool.hook("execute.before", async (event) => {
    try {
      if (tableError) throw new Error(`table de pont illisible : ${tableError?.message ?? tableError}`);
      const root = await roots.resolve(event.sessionID);
      index.write(event.sessionID, root);
      const mapped = mapTool(event.tool, event.input, projectDir);
      if (!mapped) return;
      const entries = entriesFor(table, "pretool", mapped.toolName);
      if (entries.length === 0) return;
      const payload = buildPayload({ root, cwd: projectDir, toolName: mapped.toolName, toolInput: mapped.toolInput, agent: event.agent });
      const messages = await runGuards(entries, payload, {
        scriptsDir: paths.scriptsDir,
        bash: options.bash ?? "bash",
        timeoutMs: options.guardTimeoutMs,
        env: scriptEnv({ root, projectDir, pluginRoot: paths.root }),
        cwd: projectDir,
        runScript,
      });
      for (const m of messages) notes?.addForSession(root, `[vf-hook ${m.script}] ${m.message}`);
    } catch (err) {
      if (err instanceof GuardRefusal) throw err;
      throw new GuardRefusal("internal", "vf-bridge", `erreur interne du pont, geste refusé : ${err?.message ?? err}.`, "relancer la session ; si l'erreur persiste, signaler le pont.");
    }
  });
}
