// Crochet `execute.after` : purge de l'octet NUL (U+0000) des sorties d'outil avant leur retour au modèle (F3, OC-D-25 c).
// Motif : issue OpenCode #58354 (un NUL dans un résultat d'outil casse la requête vers certains fournisseurs) ; mesuré sur
// 2.4.4 (`printf 'a\0b'` par l'outil shell rend `a\u0000b` non filtré). Filtre PRÉVENTIF, posé sans attendre la mesure Venice.
// Forme de l'événement relevée dans le code d'OpenCode 2.4.4 : { tool, status: "completed", result: { output?, content, metadata? } }
// (content : liste de parties `{ type: "text", text }`), ou { status: "error", error }. Le gestionnaire remplace `event.result`
// (c'est la valeur reprise par OpenCode quand le statut reste « completed »). Ne refuse jamais, ne lève jamais : un défaut de
// nettoyage ne doit pas casser un outil (le filtre est une aide, pas une garde).
const NUL = /\u0000/g;
const strip = (s) => s.replace(NUL, "");

function cleanContent(content) {
  if (typeof content === "string") return strip(content);
  if (!Array.isArray(content)) return content;
  if (!content.some((part) => part && typeof part === "object" && typeof part.text === "string" && part.text.includes("\u0000"))) return content;
  return content.map((part) => (part && typeof part === "object" && typeof part.text === "string" ? { ...part, text: strip(part.text) } : part));
}

// Rend le résultat nettoyé (même objet si rien à purger).
export function sanitizeResult(result) {
  if (!result || typeof result !== "object") return result;
  const output = typeof result.output === "string" && result.output.includes("\u0000") ? strip(result.output) : result.output;
  const content = cleanContent(result.content);
  if (output === result.output && content === result.content) return result;
  const next = { ...result, content };
  if (result.output !== undefined) next.output = output;
  return next;
}

export async function installSanitize(ctx) {
  if (typeof ctx?.tool?.hook !== "function") return { installed: false };
  await ctx.tool.hook("execute.after", (event) => {
    try {
      if (event?.status === "completed") {
        const cleaned = sanitizeResult(event.result);
        if (cleaned !== event.result) event.result = cleaned;
      } else if (event?.status === "error" && typeof event.error?.message === "string" && event.error.message.includes("\u0000")) {
        event.error.message = strip(event.error.message);
      }
    } catch {
      // jamais d'exception : le filtre ne casse pas un outil
    }
  });
  return { installed: true };
}
