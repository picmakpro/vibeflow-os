// probe-ndjson.mjs — lecture du NDJSON de `opencode run --format json` (92-06, P92-D-14). ESM pur, node: seulement.
// Schéma relevé sur 2.4.4 : tool_use (part.tool, part.state.status completed|error, input, output, error),
// step_finish (part.reason, part.tokens), text (part.text), background_wait, error.

// Rend { events, lignes_illisibles } : une ligne vide est ignorée, une ligne non JSON est comptée, sans exception.
export function parseNdjson(text) {
  const events = [];
  let lignes_illisibles = 0;
  for (const line of String(text ?? '').split('\n')) {
    const s = line.trim();
    if (!s) continue;
    try {
      const v = JSON.parse(s);
      if (v !== null && typeof v === 'object' && !Array.isArray(v)) events.push(v);
      else lignes_illisibles++;
    } catch { lignes_illisibles++; }
  }
  return { events, lignes_illisibles };
}

// Premier sessionID trouvé, au premier niveau ou sous `part`. Sert à la reprise par --session.
export function sessionOf(events) {
  for (const e of events) {
    const id = e?.sessionID ?? e?.part?.sessionID;
    if (typeof id === 'string' && id) return id;
  }
  return null;
}

export const textOf = (e) => (e?.type === 'text' && typeof e.part?.text === 'string' ? e.part.text : '');

// Découpe en pas : chaque pas se termine par un step_finish. Les événements après le dernier step_finish
// forment un pas ouvert (finish: null), conservé : un flux coupé ne doit pas masquer ce qui a été émis.
export function stepsOf(events) {
  const steps = [];
  let cur = [];
  const close = (finish) => {
    const tools = cur.filter((e) => e.type === 'tool_use');
    const text = cur.map(textOf).join('');
    steps.push({ events: cur, finish, tools, text });
    cur = [];
  };
  for (const e of events) {
    if (e?.type === 'step_finish') { cur.push(e); close(e); } else cur.push(e);
  }
  if (cur.length) close(null);
  return steps;
}
