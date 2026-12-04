// Un test par garde réelle (copies de dist/scripts) dans les deux sens, via le crochet execute.before (OCED-13).
import test from "node:test";
import assert from "node:assert/strict";
import { mkdirSync, writeFileSync } from "node:fs";
import path from "node:path";
import { acquireLock, hasPython, lines, makeLab, registry, setup } from "./helpers/pretool-env.mjs";

const skip = hasPython() ? false : "python3 absent : garde réelle non jouée";
const refused = (script) => (e) => e.name === "GuardRefusal" && e.message.startsWith(`VF-GARDE [${script}] `);
const put = (lab, rel, text) => { mkdirSync(path.dirname(path.join(lab, rel)), { recursive: true }); writeFileSync(path.join(lab, rel), text); };
const lab0 = () => { const lab = makeLab(); process.env.VF_DRIVER_LOCK = path.join(lab, "DRIVER.lock"); return lab; };

test("guard-file-size : refus d'un fichier de code de 301 lignes", { skip }, async () => {
  const s = setup({ lab: lab0() });
  await assert.rejects(s.call("write", { path: "src/big.js", content: lines(301) }), refused("guard-file-size.sh"));
});
test("guard-file-size : un fichier de 10 lignes passe", { skip }, async () => {
  const s = setup({ lab: lab0() });
  await s.call("write", { path: "src/small.js", content: lines(10) });
});
test("guard-file-size : un edit qui agrandit un fichier de 299 lignes au-delà de 300 est refusé", { skip }, async () => {
  const lab = lab0();
  put(lab, "src/near.js", lines(299));
  const s = setup({ lab });
  await assert.rejects(s.call("edit", { path: "src/near.js", oldString: "const v0 = 0;", newString: "const v0 = 0;\nconst a = 1;\nconst b = 2;" }), refused("guard-file-size.sh"));
});

test("guard-agent-write : écriture d'un agent sans frontmatter sous .claude/agents/ refusée", { skip }, async () => {
  const s = setup({ lab: lab0() });
  await assert.rejects(s.call("write", { path: ".claude/agents/x.md", content: "pas de frontmatter\n" }), refused("guard-agent-write.sh"));
});
test("guard-agent-write : même contenu hors agents passe", { skip }, async () => {
  const s = setup({ lab: lab0() });
  await s.call("write", { path: "notes/x.md", content: "pas de frontmatter\n" });
});

test("guard-driver-lock : écriture sous .planning/ depuis l'autre racine refusée", { skip }, async () => {
  const lab = makeLab();
  acquireLock(lab, "RA");
  const s = setup({ lab });
  await assert.rejects(s.call("write", { path: ".planning/x.md", content: "x\n" }, { sessionID: "CB" }), refused("guard-driver-lock.sh"));
});
test("guard-driver-lock : écriture sous .planning/ depuis la racine détentrice passe", { skip }, async () => {
  const lab = makeLab();
  acquireLock(lab, "RA");
  const s = setup({ lab });
  await s.call("write", { path: ".planning/x.md", content: "x\n" }, { sessionID: "CA" });
});

test("guard-read-registres : lecture pleine d'un registre de 200 lignes refusée", { skip }, async () => {
  const lab = lab0();
  put(lab, ".claude/memory/DECISIONS.md", registry(200));
  const s = setup({ lab });
  await assert.rejects(s.call("read", { path: ".claude/memory/DECISIONS.md" }), refused("guard-read-registres.sh"));
});
test("guard-read-registres : lecture bornée (limit 40) passe", { skip }, async () => {
  const lab = lab0();
  put(lab, ".claude/memory/DECISIONS.md", registry(200));
  const s = setup({ lab });
  await s.call("read", { path: ".claude/memory/DECISIONS.md", limit: 40 });
});

test("guard-bash-registres : cat d'un registre refusé", { skip }, async () => {
  const lab = lab0();
  put(lab, ".claude/memory/DECISIONS.md", registry(200));
  const s = setup({ lab });
  await assert.rejects(s.call("shell", { command: "cat .claude/memory/DECISIONS.md" }), refused("guard-bash-registres.sh"));
});
test("guard-bash-registres : head -20 d'un registre passe", { skip }, async () => {
  const lab = lab0();
  put(lab, ".claude/memory/DECISIONS.md", registry(200));
  const s = setup({ lab });
  await s.call("shell", { command: "head -20 .claude/memory/DECISIONS.md" });
});
