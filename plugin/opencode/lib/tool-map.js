// Table outil OpenCode -> nom et entrée Claude (P91-D-08, formes mesurées M9) et payload PreToolUse de forme Claude.
// Champs optionnels transmis s'ils sont présents (noms non mesurés, M9 n'a vu que `path`) : `offset`, `limit` (read),
// `replaceAll` -> `replace_all` (edit). Un `input` non objet ou un champ requis absent LÈVE (erreur interne -> refus).
import path from "node:path";

const str = (v) => typeof v === "string";

function need(input, tool, ...keys) {
  if (!input || typeof input !== "object" || Array.isArray(input)) throw new TypeError(`entrée de l'outil « ${tool} » inexploitable (objet attendu)`);
  for (const k of keys) if (!str(input[k])) throw new TypeError(`entrée de l'outil « ${tool} » : champ requis « ${k} » absent`);
}

export function mapTool(tool, input, cwd) {
  switch (tool) {
    case "shell":
      need(input, tool, "command");
      return { toolName: "Bash", toolInput: { command: input.command } };
    case "write":
      need(input, tool, "path", "content");
      return { toolName: "Write", toolInput: { file_path: path.resolve(cwd, input.path), content: input.content } };
    case "edit": {
      need(input, tool, "path", "oldString", "newString");
      const ti = { file_path: path.resolve(cwd, input.path), old_string: input.oldString, new_string: input.newString };
      if (input.replaceAll !== undefined) ti.replace_all = input.replaceAll;
      return { toolName: "Edit", toolInput: ti };
    }
    case "read": {
      need(input, tool, "path");
      const ti = { file_path: path.resolve(cwd, input.path) };
      if (input.offset !== undefined) ti.offset = input.offset;
      if (input.limit !== undefined) ti.limit = input.limit;
      return { toolName: "Read", toolInput: ti };
    }
    default:
      return null;
  }
}

export function buildPayload({ root, cwd, toolName, toolInput, agent }) {
  return { session_id: root, cwd, hook_event_name: "PreToolUse", tool_name: toolName, tool_input: toolInput, agent_type: agent };
}
