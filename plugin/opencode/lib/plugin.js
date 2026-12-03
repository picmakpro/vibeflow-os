// Entrée logique du plugin V2. Garde de version (P91-D-03, OCED-12).
// Lecture retenue de P91-D-03 : sous V1 / < 2.4 / version absente, aucun crochet DE PONT ni transform n'est
// posé ; le seul geste est le message de refus (console.error + note de contexte si `session.hook` existe).
// La composition complète (transforms, gardes, contexte) vient de 91-07.
import { checkVersion } from "./version.js";

export const PLUGIN_ID = "vibeflow-opencode";

export async function setup(ctx, deps = {}) {
  const v = checkVersion(ctx?.app);
  if (!v.ok) {
    console.error(v.message);
    if (typeof ctx?.session?.hook === "function") {
      try {
        ctx.session.hook("context", (event) => {
          event?.system?.push({ type: "text", text: v.message });
        });
      } catch {
        // refus déjà dit sur la console ; jamais d'exception hors de setup
      }
    }
    return;
  }
  // composition : 91-07
  void deps;
}
