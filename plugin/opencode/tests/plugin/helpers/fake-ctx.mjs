// Faux `ctx` enregistreur (P91-D-15) : conserve les callbacks pour que les tests les déclenchent.
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";

const DEFAULT_PERMS = () => [
  { action: "*", resource: "*", effect: "allow" },
  { action: "read", resource: "*.env", effect: "ask" },
];

export function makeFakeCtx(opts = {}) {
  const directory = opts.directory ?? mkdtempSync(path.join(tmpdir(), "vf-fakectx-"));
  const sessions = opts.sessions ?? {};
  const failGet = opts.failGet ?? new Set();
  const replay = opts.replayTransforms ?? 1;
  const rec = {
    calls: [],
    hooks: {},
    order: [],
    transforms: [],
    agents: new Map(),
    agentUpdates: [],
    skills: new Map(),
    commands: new Map(),
    pending: [],
    settle: () => Promise.all(rec.pending),
  };
  for (const a of opts.defaultAgents ?? [{ id: "build", name: "build", mode: "primary", hidden: false, permissions: DEFAULT_PERMS() }]) {
    rec.agents.set(a.id, a);
  }

  const agentEditor = {
    list: () => [...rec.agents.values()],
    get: (id) => rec.agents.get(id),
    default: () => rec.agents.get("build"),
    update: (id, fn) => {
      rec.agentUpdates.push(id);
      let a = rec.agents.get(id);
      if (!a) {
        a = { id, name: id, mode: "all", hidden: false, request: {}, permissions: DEFAULT_PERMS() };
        rec.agents.set(id, a);
      }
      const r = fn(a);
      return r === undefined ? a : r;
    },
    remove: (id) => rec.agents.delete(id),
  };
  const skillEditor = {
    add: (s) => { rec.skills.set(s.id, s); },
    get: (id) => rec.skills.get(id),
    list: () => [...rec.skills.values()],
    remove: (id) => rec.skills.delete(id),
  };
  const commandEditor = {
    add: (c) => { rec.commands.set(c.name, c); },
    get: (n) => rec.commands.get(n),
    list: () => [...rec.commands.values()],
    remove: (n) => rec.commands.delete(n),
  };

  function transformer(kind, editor) {
    return (fn) => {
      rec.transforms.push(kind);
      rec.order.push(`transform:${kind}`);
      const runs = [];
      for (let i = 0; i < replay; i++) runs.push(Promise.resolve().then(() => fn(editor)));
      const p = Promise.all(runs);
      rec.pending.push(p);
      return p;
    };
  }
  function hooker(prefix, guard) {
    return (name, cb) => {
      if (guard) guard(name);
      const key = `${prefix}:${name}`;
      rec.hooks[key] = cb;
      rec.order.push(key);
      // `hookResult(clé)` : valeur rendue par l'enregistrement (promesse rejetée ou différée pour les tests d'`await`)
      return opts.hookResult ? opts.hookResult(key) : undefined;
    };
  }

  const ctx = {
    location: { directory, project: { id: "p", directory, canonical: directory } },
    options: opts.options ?? {},
    session: {
      get: async ({ sessionID }) => {
        if (failGet.has(sessionID)) throw new Error(`session.get: ${sessionID} introuvable`);
        const s = sessions[sessionID] ?? {};
        return { id: sessionID, parentID: s.parentID, ...(s.directory ? { location: { directory: s.directory } } : {}) };
      },
      prompt: async (a) => { rec.calls.push({ fn: "prompt", args: a }); },
      synthetic: async (a) => { rec.calls.push({ fn: "synthetic", args: a }); },
      switchAgent: async (a) => { rec.calls.push({ fn: "switchAgent", args: a }); },
    },
    agent: { transform: transformer("agent", agentEditor) },
    skill: { transform: transformer("skill", skillEditor) },
    command: { transform: transformer("command", commandEditor) },
    tool: { hook: hooker("tool") },
  };
  if (opts.version !== null) {
    ctx.app = { name: "cli", channel: "latest" };
    if (opts.version !== undefined) ctx.app.version = opts.version;
  }
  if (!opts.noShellHook) ctx.shell = { hook: hooker("shell") };
  if (!opts.noSessionHook) {
    ctx.session.hook = hooker("session", (name) => {
      if (opts.noIdleHook && name === "experimental.idle") throw new Error("hook experimental.idle indisponible");
    });
  }

  const fire = (key, event) => {
    const cb = rec.hooks[key];
    if (!cb) throw new Error(`aucun crochet enregistré sous ${key}`);
    return Promise.resolve(cb(event));
  };
  return { ctx, rec, fire };
}
