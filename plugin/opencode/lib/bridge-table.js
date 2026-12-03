// Chargement validé de la table de pont et sélection par genre et matcher (P91-D-07, P91-D-08).
import { readFileSync } from "node:fs";

export class BridgeTableError extends Error {
  constructor(msg, index) {
    super(index === undefined ? `table de pont : ${msg}` : `table de pont, entrée ${index} : ${msg}`);
    this.name = "BridgeTableError";
    this.index = index;
  }
}

const KINDS = new Set(["pretool", "sessionstart", "stop", "unbridged"]);

function validateEntry(e, i) {
  if (!e || typeof e !== "object") throw new BridgeTableError("entrée non objet", i);
  if (!KINDS.has(e.kind)) throw new BridgeTableError(`kind inconnu « ${e.kind} »`, i);
  if (typeof e.script !== "string" || !/^[A-Za-z0-9._-]+\.sh$/.test(e.script)) throw new BridgeTableError(`script invalide « ${e.script} »`, i);
  if (typeof e.bin !== "string" || e.bin === "") throw new BridgeTableError("bin absent", i);
  if (!Array.isArray(e.args) || !e.args.every((a) => typeof a === "string")) throw new BridgeTableError("args n'est pas un tableau de chaînes", i);
  if (e.matcher !== null && typeof e.matcher !== "string") throw new BridgeTableError("matcher ni chaîne ni null", i);
  if (e.timeoutMs !== null && !(Number.isFinite(e.timeoutMs) && e.timeoutMs > 0)) throw new BridgeTableError("timeoutMs invalide", i);
  if (typeof e.tolerant !== "boolean") throw new BridgeTableError("tolerant non booléen", i);
  if (typeof e.module !== "string" || e.module === "") throw new BridgeTableError("module absent", i);
}

export function loadBridgeTable(file) {
  let table;
  try {
    table = JSON.parse(readFileSync(file, "utf8"));
  } catch (err) {
    throw new BridgeTableError(`illisible (${file}) : ${err.message}`);
  }
  if (!table || !Array.isArray(table.entries)) throw new BridgeTableError("champ `entries` absent");
  table.entries.forEach(validateEntry);
  return table;
}

export function entriesFor(table, kind, toolName) {
  const list = table.entries.filter((e) => e.kind === kind);
  if (kind !== "pretool") return list;
  return list.filter((e) => typeof e.matcher === "string" && e.matcher.split("|").includes(toolName));
}
