// Crochet `session.hook("context")` (P91-D-11, P91-D-12, P91-D-04, OC-D-21) : déclenché à CHAQUE requête, enfants compris.
// Parties poussées dans `event.system`, stables d'abord (cache de prompt) :
//   1. la racine du plugin (`VF_OPENCODE_ROOT=<chemin absolu>`) — toute requête, racine ou enfant (OC-D-21) ;
//   2. le bloc de démarrage agrégé — session racine seulement, même texte à chaque requête ;
//   3. la mémoire de l'agent de la requête ;
//   4. les notes du pont (`notes.take`), une partie jointe par saut de ligne.
// Le gestionnaire ne lève jamais : toute erreur devient une note `[vf-bridge] …` poussée et un `console.error`.
import { readAgentMemory } from "./memory.js";

export function rootLinePart(pluginRoot) {
  return [
    `VF_OPENCODE_ROOT=${pluginRoot}`,
    "Les textes VibeFlow désignent leurs actifs par `${VF_OPENCODE_ROOT}/dist/…` : substitue la valeur ci-dessus à `${VF_OPENCODE_ROOT}` dans tout chemin passé à l'outil de lecture.",
  ].join("\n");
}

export async function installContext(ctx, { roots, index, notes, sessionStart, projectDir, pluginRoot, paths, memoryAliases } = {}) {
  const pRoot = pluginRoot ?? paths?.root;
  if (typeof pRoot !== "string" || pRoot === "") throw new TypeError("installContext : `pluginRoot` (ou `paths.root`) absent");
  const rootLine = rootLinePart(pRoot);

  await ctx.session.hook("context", async (event) => {
    const system = event?.system;
    if (!Array.isArray(system)) return;
    const push = (text) => { if (typeof text === "string" && text !== "") system.push({ type: "text", text }); };
    const problem = (stage, err) => {
      const msg = err?.message ?? String(err);
      console.error(`[vf-bridge] contexte : ${stage} : ${msg}`);
      push(`[vf-bridge] contexte : ${stage} impossible : ${msg}`);
    };
    try {
      push(rootLine);
      let root = null;
      try {
        root = await roots.resolve(event.sessionID);
      } catch (err) {
        problem("racine de session", err);
      }
      if (root !== null) {
        try {
          index.write(event.sessionID, root);
        } catch (err) {
          problem("index de sessions", err);
        }
        if (event.sessionID === root) {
          try {
            push(await sessionStart.blockFor(root));
          } catch (err) {
            problem("contexte de démarrage", err);
          }
        }
      }
      try {
        const aliases = { ...(memoryAliases ?? {}), ...(ctx.options?.memoryAliases ?? {}) };
        push(readAgentMemory(projectDir, event.agent, { aliases }));
      } catch (err) {
        problem("mémoire d'agent", err);
      }
      try {
        push(notes.take(event.sessionID).join("\n"));
      } catch (err) {
        problem("notes du pont", err);
      }
    } catch (err) {
      try { problem("gestionnaire", err); } catch { /* rien de plus à faire */ }
    }
  });
  return { installed: true };
}
