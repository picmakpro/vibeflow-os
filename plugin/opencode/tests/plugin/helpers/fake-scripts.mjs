// Scripts bash factices pour piloter stdout, stderr, code et durée.
import { writeFileSync, chmodSync } from "node:fs";
import path from "node:path";

const q = (s) => `'${String(s).replace(/'/g, `'\\''`)}'`;

export function makeFakeScript(dir, name, o = {}) {
  const script = path.join(dir, name);
  const outFile = `${script}.stdout`;
  const errFile = `${script}.stderr`;
  writeFileSync(outFile, o.stdout ?? "");
  writeFileSync(errFile, o.stderr ?? "");
  const L = ["#!/bin/bash"];
  if (o.appendTo) L.push(`printf 'S\\n' >> ${q(o.appendTo)}`);
  if (o.appendStdinTo) L.push(`cat >> ${q(o.appendStdinTo)}; printf '\\n' >> ${q(o.appendStdinTo)}`);
  else if (o.captureStdinTo) L.push(`cat > ${q(o.captureStdinTo)}`); else L.push("cat > /dev/null");
  if (o.captureEnvTo) L.push(`env > ${q(o.captureEnvTo)}`);
  if (o.background) L.push("sleep 30 &");
  if (o.sleepSec) L.push(`sleep ${Number(o.sleepSec)}`);
  L.push(`cat ${q(outFile)}`);
  L.push(`cat ${q(errFile)} >&2`);
  if (o.appendTo) L.push(`printf 'E\\n' >> ${q(o.appendTo)}`);
  L.push(`exit ${Number(o.exit ?? 0)}`);
  writeFileSync(script, L.join("\n") + "\n", { mode: 0o755 });
  chmodSync(script, 0o755);
  return script;
}
