// Canal de notes injectées dans le contexte : globales (à chaque appel) et de session (une seule fois).
// Plafonnées (OC-D-24 f) : un texte de garde ou d'erreur est coupé à MAX_NOTE_CHARS caractères et chaque liste garde les
// MAX_NOTES plus récentes — une garde bavarde ne gonfle pas le contexte du modèle sans limite.
export const MAX_NOTE_CHARS = 2000;
export const MAX_NOTES = 50;

export const capText = (text, max = MAX_NOTE_CHARS) => {
  const s = String(text);
  return s.length > max ? `${s.slice(0, max)}… [coupé à ${max} caractères]` : s;
};

const push = (list, text) => {
  list.push(capText(text));
  if (list.length > MAX_NOTES) list.splice(0, list.length - MAX_NOTES);
};

export function createNotes() {
  const globals = [];
  const sessions = new Map();
  return {
    addGlobal(text) { push(globals, text); },
    addForSession(sessionID, text) {
      if (!sessions.has(sessionID)) sessions.set(sessionID, []);
      push(sessions.get(sessionID), text);
    },
    take(sessionID) {
      const own = sessions.get(sessionID) || [];
      sessions.delete(sessionID);
      return [...globals, ...own];
    },
  };
}
