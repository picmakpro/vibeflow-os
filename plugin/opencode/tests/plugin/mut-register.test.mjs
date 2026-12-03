// Mutants de l'enregistrement (OCED-19) : chaque garde de lib/register.js est tuée par un mutant rouge.
import test from "node:test";
import assert from "node:assert/strict";
import { runMutant } from "./helpers/mutate.mjs";

const killed = (name, args) =>
  test(`mutant ${name} tué`, () => {
    const r = runMutant({ file: "lib/register.js", testFile: "register.test.mjs", ...args });
    assert.notEqual(r.code, 0, `mutant « ${name} » SURVIT\n${r.stdout.slice(-400)}`);
  });

killed("(a) permissions affectées au lieu d'ajoutées", {
  from: "for (const r of rules) cur.push({ action: r.action, resource: r.resource, effect: r.effect });",
  to: "agent.permissions = rules.map((r) => ({ action: r.action, resource: r.resource, effect: r.effect }));",
});
killed("(b) model posé depuis le frontmatter", {
  from: "if (d.steps !== undefined) a.steps = d.steps;",
  to: "if (d.steps !== undefined) a.steps = d.steps;\n            if (d.model !== undefined) a.model = d.model;",
});
killed("(c) path du skill = dossier", {
  from: "path: sk.file,",
  to: "path: path.dirname(sk.file),",
});
killed("(d) seul le premier $ARGUMENTS remplacé", {
  from: 'template.split("$ARGUMENTS").join(input?.prompt?.text ?? "")',
  to: 'template.replace("$ARGUMENTS", () => input?.prompt?.text ?? "")',
});
killed("(e) switchAgent omis", {
  from: "if (agent) await ctx.session.switchAgent({ sessionID: input.sessionID, agent });",
  to: "",
});
killed("(f) filtre .md retiré (parasites enregistrés)", {
  from: ".filter((f) => f.endsWith(ext))",
  to: ".filter(() => true)",
});
killed("(g) garde de non-duplication au rejeu retirée", {
  from: "if (tail.length === n && tail.every((r, i) => sameRule(r, rules[i]))) return; // rejeu du transform : déjà ajoutées",
  to: "",
});
