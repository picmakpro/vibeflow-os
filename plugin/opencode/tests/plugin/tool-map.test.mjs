import test from "node:test";
import assert from "node:assert/strict";
import { buildPayload, mapTool } from "../../lib/tool-map.js";

const cwd = "/p/lab";

test("les quatre correspondances", () => {
  assert.deepEqual(mapTool("shell", { command: "ls" }, cwd), { toolName: "Bash", toolInput: { command: "ls" } });
  assert.deepEqual(mapTool("write", { path: "a/b.js", content: "x" }, cwd), { toolName: "Write", toolInput: { file_path: "/p/lab/a/b.js", content: "x" } });
  assert.deepEqual(mapTool("edit", { path: "a.js", oldString: "o", newString: "n" }, cwd), { toolName: "Edit", toolInput: { file_path: "/p/lab/a.js", old_string: "o", new_string: "n" } });
  assert.deepEqual(mapTool("read", { path: "a.md" }, cwd), { toolName: "Read", toolInput: { file_path: "/p/lab/a.md" } });
});

test("chemin absolu conservé ; champs optionnels transmis s'ils sont présents", () => {
  assert.equal(mapTool("read", { path: "/abs/x.md", offset: 3, limit: 40 }, cwd).toolInput.file_path, "/abs/x.md");
  assert.deepEqual(mapTool("read", { path: "x", offset: 3, limit: 40 }, cwd).toolInput, { file_path: "/p/lab/x", offset: 3, limit: 40 });
  assert.equal(mapTool("edit", { path: "x", oldString: "o", newString: "n", replaceAll: true }, cwd).toolInput.replace_all, true);
  assert.equal("replace_all" in mapTool("edit", { path: "x", oldString: "o", newString: "n" }, cwd).toolInput, false);
});

test("entrée absente, non objet, ou champ requis absent : lève", () => {
  assert.throws(() => mapTool("shell", undefined, cwd), TypeError);
  assert.throws(() => mapTool("shell", "ls", cwd), TypeError);
  assert.throws(() => mapTool("shell", {}, cwd), TypeError);
  assert.throws(() => mapTool("write", { content: "x" }, cwd), TypeError);
  assert.throws(() => mapTool("write", { path: "x" }, cwd), TypeError);
  assert.throws(() => mapTool("edit", { path: "x", oldString: "o" }, cwd), TypeError);
  assert.throws(() => mapTool("read", {}, cwd), TypeError);
});

test("outil inconnu : null", () => {
  for (const t of ["glob", "grep", "execute", "skill", "webfetch", ""]) assert.equal(mapTool(t, {}, cwd), null, t);
});

test("buildPayload rend exactement les six clés de P91-D-08", () => {
  const p = buildPayload({ root: "R", cwd, toolName: "Bash", toolInput: { command: "x" }, agent: "vf-coder" });
  assert.deepEqual(Object.keys(p).sort(), ["agent_type", "cwd", "hook_event_name", "session_id", "tool_input", "tool_name"]);
  assert.equal(p.hook_event_name, "PreToolUse");
  assert.equal(p.session_id, "R");
});
