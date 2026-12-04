// Crochet shell `create.before` : pose l'environnement de chaque shell (P91-D-04, P91-D-06, P91-D-17).
// `VF_SESSION_ID` n'est JAMAIS posé : l'événement n'a pas de `sessionID` (R17) ; le shell lit OPENCODE_SESSION_ID
// (posé par OpenCode) et VF_SESSIONS_DIR, d'où driver-lock.sh résout la racine. Aucune matérialisation de dist/ sous
// .opencode/ : les chemins pointent le module installé.
export async function installShellEnv(ctx, { indexDir, pluginRoot } = {}) {
  if (!pluginRoot) throw new TypeError("installShellEnv : `pluginRoot` (dossier du module) absent");
  if (typeof ctx?.shell?.hook !== "function") return { installed: false };
  await ctx.shell.hook("create.before", (event) => {
    if (!event.env || typeof event.env !== "object") event.env = {};
    event.env.VF_SESSIONS_DIR = indexDir;
    event.env.VF_OPENCODE_ROOT = pluginRoot;
    event.env.VF_PLUGIN_ROOT = pluginRoot;
    event.env.VF_RUNTIME = "opencode";
  });
  return { installed: true };
}
