// Mutants de l'identité de session, de l'index et du crochet shell (OCED-19).
import test from "node:test";
import assert from "node:assert/strict";
import { runMutant } from "./helpers/mutate.mjs";

const killed = (name, args) =>
  test(`mutant ${name} tué`, () => {
    const r = runMutant(args);
    assert.notEqual(r.code, 0, `mutant « ${name} » SURVIT\n${r.stdout.slice(-400)}`);
  });

killed("(a) resolve rend l'id demandé sans remonter", {
  file: "lib/session-root.js", testFile: "croise-driver-lock.test.mjs",
  from: "if (!s.parentID) { root = cur; break; }",
  to: "{ root = cur; break; }",
});
killed("(b) cache désactivé", {
  file: "lib/session-root.js", testFile: "session-root.test.mjs",
  from: "for (const c of chain) cache.set(c, root);",
  to: "",
});
killed("(c) borne de profondeur retirée", {
  file: "lib/session-root.js", testFile: "session-root.test.mjs",
  from: "if (chain.length > maxDepth) throw new RootResolutionError(`chaîne de parenté plus profonde que ${maxDepth}`, { sessionID });",
  to: "",
});
killed("(d) SESSION_ID_RE relâchée", {
  file: "lib/session-index.js", testFile: "session-index.test.mjs",
  from: "export const SESSION_ID_RE = /^[A-Za-z0-9_-]+$/;",
  to: "export const SESSION_ID_RE = /^[A-Za-z0-9_./-]+$/;",
});
killed("(e) rename remplacé par une écriture directe", {
  file: "lib/session-index.js", testFile: "session-index.test.mjs",
  from: "renameSync(tmp, final);",
  to: "writeFileSync(final, `${rootID}\\n`, { mode: 0o600 });",
});
killed("(f) seuil d'élagage inversé", {
  file: "lib/session-index.js", testFile: "session-index.test.mjs",
  from: "if (now - st.mtimeMs > maxAgeMs)",
  to: "if (now - st.mtimeMs < maxAgeMs)",
});
killed("(g) crochet shell pose VF_SESSION_ID au lieu de VF_SESSIONS_DIR", {
  file: "lib/shell-env.js", testFile: "shell-env.test.mjs",
  from: "event.env.VF_SESSIONS_DIR = indexDir;",
  to: "event.env.VF_SESSION_ID = indexDir;",
});
killed("(g') idem, vu par le test croisé", {
  file: "lib/shell-env.js", testFile: "croise-driver-lock.test.mjs",
  from: "event.env.VF_SESSIONS_DIR = indexDir;",
  to: "event.env.VF_SESSION_ID = indexDir;",
});
killed("(h) VF_RUNTIME retiré du crochet", {
  file: "lib/shell-env.js", testFile: "shell-env.test.mjs",
  from: 'event.env.VF_RUNTIME = "opencode";',
  to: "",
});
killed("(i) VF_PLUGIN_ROOT différent de VF_OPENCODE_ROOT", {
  file: "lib/shell-env.js", testFile: "shell-env.test.mjs",
  from: "event.env.VF_PLUGIN_ROOT = pluginRoot;",
  to: 'event.env.VF_PLUGIN_ROOT = pluginRoot + "/x";',
});
