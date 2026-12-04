// Identité de la session RACINE par remontée de `parentID` (P91-D-04, M1).
// Choix écrits : (1) un `session.get` qui échoue ou rend une valeur absente LÈVE (racine introuvable = refus côté pont,
// jamais une identité inventée) et l'échec n'est PAS mis en cache (il sera retenté) ; (2) un objet sans `parentID` (ou
// vide) est une racine — sens sûr : un enfant mal remonté devient sa propre racine et le garde le refuse, jamais l'inverse ;
// (3) borne de profondeur 8 et détection de cycle ; (4) le dossier de la session (`session.get` -> `location.directory`,
// OC-D-24 b) est lu au passage : absent ou non absolu, il vaut `undefined` (l'appelant retombe sur le dossier du projet).
import { isAbsolute } from "node:path";

export class RootResolutionError extends Error {
  constructor(message, { sessionID, cause } = {}) {
    super(`racine de session introuvable (${sessionID}) : ${message}`);
    this.name = "RootResolutionError";
    this.sessionID = sessionID;
    this.cause = cause;
  }
}

export function createRootResolver(ctx, { maxDepth = 8 } = {}) {
  const cache = new Map();
  const dirs = new Map();

  async function resolve(sessionID) {
    if (typeof sessionID !== "string" || sessionID === "") throw new RootResolutionError("identifiant de session absent", { sessionID });
    if (cache.has(sessionID)) return cache.get(sessionID);
    const chain = [];
    const seen = new Set();
    let cur = sessionID;
    let root = null;
    for (;;) {
      if (cache.has(cur)) { root = cache.get(cur); break; }
      if (seen.has(cur)) throw new RootResolutionError(`cycle de parenté sur ${cur}`, { sessionID });
      seen.add(cur);
      chain.push(cur);
      let s;
      try {
        s = await ctx.session.get({ sessionID: cur });
      } catch (cause) {
        throw new RootResolutionError(`session.get(${cur}) a échoué : ${cause?.message ?? cause}`, { sessionID, cause });
      }
      if (!s) throw new RootResolutionError(`session.get(${cur}) n'a rien rendu`, { sessionID });
      const d = s.location?.directory;
      if (typeof d === "string" && isAbsolute(d) && !d.includes("\0")) dirs.set(cur, d);
      if (!s.parentID) { root = cur; break; }
      if (chain.length > maxDepth) throw new RootResolutionError(`chaîne de parenté plus profonde que ${maxDepth}`, { sessionID });
      cur = s.parentID;
    }
    for (const c of chain) cache.set(c, root);
    return root;
  }

  // Dossier de la session (relatif -> contre lui) ; `undefined` si `session.get` n'en rend pas. Résout d'abord la chaîne.
  async function directory(sessionID) {
    await resolve(sessionID);
    return dirs.get(sessionID);
  }

  return { resolve, directory, isRoot: async (sessionID) => (await resolve(sessionID)) === sessionID };
}
