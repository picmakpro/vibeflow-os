import test from "node:test";
import assert from "node:assert/strict";
import { createNotes } from "../../lib/notes.js";

test("les notes globales sont rendues à chaque appel", () => {
  const n = createNotes();
  n.addGlobal("g1");
  assert.deepEqual(n.take("s"), ["g1"]);
  assert.deepEqual(n.take("s"), ["g1"]);
});

test("les notes de session sont rendues une seule fois", () => {
  const n = createNotes();
  n.addForSession("s", "a");
  assert.deepEqual(n.take("s"), ["a"]);
  assert.deepEqual(n.take("s"), []);
});

test("deux sessions ne se voient pas", () => {
  const n = createNotes();
  n.addForSession("s1", "a");
  n.addForSession("s2", "b");
  assert.deepEqual(n.take("s2"), ["b"]);
  assert.deepEqual(n.take("s1"), ["a"]);
});

test("ordre : globales puis session, insertion conservée", () => {
  const n = createNotes();
  n.addForSession("s", "x");
  n.addGlobal("g1");
  n.addForSession("s", "y");
  n.addGlobal("g2");
  assert.deepEqual(n.take("s"), ["g1", "g2", "x", "y"]);
  assert.deepEqual(n.take("s"), ["g1", "g2"]);
});
