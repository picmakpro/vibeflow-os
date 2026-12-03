// Canal de notes injectées dans le contexte : globales (à chaque appel) et de session (une seule fois).
export function createNotes() {
  const globals = [];
  const sessions = new Map();
  return {
    addGlobal(text) { globals.push(String(text)); },
    addForSession(sessionID, text) {
      if (!sessions.has(sessionID)) sessions.set(sessionID, []);
      sessions.get(sessionID).push(String(text));
    },
    take(sessionID) {
      const own = sessions.get(sessionID) || [];
      sessions.delete(sessionID);
      return [...globals, ...own];
    },
  };
}
