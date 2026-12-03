// Spawn borné des scripts pontés (P91-D-09, OCED-14) : ne rejette JAMAIS.
// Issues : « exited » (code), « timeout » (SIGKILL du groupe), « spawn-error » (interpréteur absent, ENOENT).
import { spawn } from "node:child_process";

const DEFAULT_MAX = 1024 * 1024;
const GRACE_MS = 1000;

export function runScript({ bin, args = [], input = "", env, cwd, timeoutMs = 15000, maxBytes = DEFAULT_MAX } = {}) {
  return new Promise((resolve) => {
    const t0 = Date.now();
    let settled = false;
    let stdout = "";
    let stderr = "";
    let truncated = false;
    let child = null;
    let timer = null;
    let graceTimer = null;
    let timedOut = false;

    const finish = (r) => {
      if (settled) return;
      settled = true;
      clearTimeout(timer);
      clearTimeout(graceTimer);
      resolve({
        status: r.status,
        code: r.code ?? null,
        signal: r.signal ?? null,
        stdout,
        stderr,
        errorCode: r.errorCode ?? null,
        truncated,
        durationMs: Date.now() - t0,
      });
    };

    const collect = (which) => (chunk) => {
      const s = chunk.toString("utf8");
      if (which === "out") {
        if (stdout.length + s.length > maxBytes) { truncated = true; stdout += s.slice(0, Math.max(0, maxBytes - stdout.length)); }
        else stdout += s;
      } else if (stderr.length + s.length > maxBytes) { truncated = true; stderr += s.slice(0, Math.max(0, maxBytes - stderr.length)); }
      else stderr += s;
    };

    try {
      child = spawn(bin, args, { cwd, env, stdio: ["pipe", "pipe", "pipe"], detached: true });
    } catch (err) {
      finish({ status: "spawn-error", errorCode: err?.code || "INTERNAL" });
      return;
    }

    child.on("error", (err) => finish({ status: "spawn-error", errorCode: err?.code || "INTERNAL" }));
    child.stdout.on("data", collect("out"));
    child.stderr.on("data", collect("err"));
    child.stdout.on("error", () => {});
    child.stderr.on("error", () => {});
    child.on("close", (code, signal) => finish({ status: timedOut ? "timeout" : "exited", code, signal }));
    child.on("exit", (code, signal) => {
      // un petit-enfant peut garder les tubes ouverts : résolution bornée après la sortie du script
      graceTimer = setTimeout(() => finish({ status: timedOut ? "timeout" : "exited", code, signal }), GRACE_MS);
    });

    try {
      child.stdin.on("error", () => {}); // EPIPE absorbé
      child.stdin.end(input);
    } catch {
      // stdin déjà fermé : sans effet
    }

    timer = setTimeout(() => {
      timedOut = true;
      try { process.kill(-child.pid, "SIGKILL"); } catch {
        try { child.kill("SIGKILL"); } catch { /* déjà mort */ }
      }
      setTimeout(() => finish({ status: "timeout", signal: "SIGKILL" }), 0);
    }, timeoutMs);
  });
}

export function scriptEnv({ root, projectDir, pluginRoot, base = process.env } = {}) {
  if (!root) throw new TypeError("scriptEnv : `root` (session racine) absent");
  if (!pluginRoot) throw new TypeError("scriptEnv : `pluginRoot` (dossier du module) absent");
  return {
    ...base,
    CLAUDE_CODE_SESSION_ID: root,
    VF_SESSION_ID: root,
    CLAUDE_PROJECT_DIR: projectDir,
    VF_OPENCODE_ROOT: pluginRoot,
    VF_PLUGIN_ROOT: pluginRoot,
    VF_RUNTIME: "opencode",
  };
}
