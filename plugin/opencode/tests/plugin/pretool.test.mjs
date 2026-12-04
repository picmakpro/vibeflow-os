import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import path from "node:path";
import { acquireLock, hasPython, makeLab, setup } from "./helpers/pretool-env.mjs";

const skip = hasPython() ? false : "python3 absent : gardes réelles non jouées";

test("un shell d'une session de l'autre racine heurte le verrou : VF-GARDE [guard-driver-lock.sh] avec reclaim", { skip }, async () => {
  const lab = makeLab();
  acquireLock(lab, "RA");
  const s = setup({ lab });
  await assert.rejects(
    s.call("shell", { command: "git add F && git commit -m x" }, { sessionID: "CB" }),
    (e) => e.name === "GuardRefusal" && e.message.startsWith("VF-GARDE [guard-driver-lock.sh] ") && e.message.includes("reclaim --owner=mission-a"),
  );
});

test("même racine que le détenteur : le même driver, aucun rejet", { skip }, async () => {
  const lab = makeLab();
  acquireLock(lab, "RA");
  const s = setup({ lab });
  await s.call("shell", { command: "git add F && git commit -m x" }, { sessionID: "CA" });
});

test("un outil sans garde (glob) passe sans aucun spawn", { skip }, async () => {
  const s = setup();
  await s.call("glob", { pattern: "**" });
  assert.equal(s.spawns(), 0);
});

test("l'index d'une session est écrit : <indexDir>/CA contient RA", { skip }, async () => {
  const s = setup();
  await s.call("glob", { pattern: "**" });
  assert.equal(readFileSync(path.join(s.indexDir, "CA"), "utf8"), "RA\n");
});
