// Index des sessions racine (P91-D-04) : un fichier `<dossier>/<sessionID>` dont la première ligne est l'id racine.
// Lu par driver-lock.sh (`vf_session_id`, branche OPENCODE_SESSION_ID) : même classe de caractères des deux côtés.
import { spawnSync } from "node:child_process";
import { existsSync, lstatSync, mkdirSync, readdirSync, realpathSync, renameSync, unlinkSync, writeFileSync } from "node:fs";
import path from "node:path";
import { randomBytes } from "node:crypto";

export const SESSION_ID_RE = /^[A-Za-z0-9_-]+$/;
const TMP_RE = /^\.[A-Za-z0-9_-]+\.\d+\.[A-Za-z0-9]+\.tmp$/;
const WEEK_MS = 7 * 24 * 3600 * 1000;

export class SessionIndexError extends Error {
  constructor(message) { super(`index de sessions : ${message}`); this.name = "SessionIndexError"; }
}

export function resolveIndexDir(projectDir) {
  let dir = path.join(projectDir, ".opencode", "vf-sessions");
  try {
    const r = spawnSync("git", ["-C", projectDir, "rev-parse", "--git-common-dir"], { encoding: "utf8", timeout: 5000 });
    const out = (r.stdout || "").trim();
    if (r.status === 0 && out) dir = path.join(realpathSync(path.resolve(projectDir, out)), "vf-opencode", "sessions");
  } catch {
    // repli hors dépôt git
  }
  mkdirSync(dir, { recursive: true, mode: 0o700 });
  return dir;
}

export function createSessionIndex(dir) {
  const written = new Map();
  return {
    dir,
    write(sessionID, rootID) {
      if (typeof sessionID !== "string" || !SESSION_ID_RE.test(sessionID)) throw new SessionIndexError(`identifiant de session invalide « ${sessionID} »`);
      if (typeof rootID !== "string" || !SESSION_ID_RE.test(rootID)) throw new SessionIndexError(`identifiant de racine invalide « ${rootID} »`);
      const final = path.join(dir, sessionID);
      if (written.get(sessionID) === rootID && existsSync(final)) return false;
      const tmp = path.join(dir, `.${sessionID}.${process.pid}.${randomBytes(4).toString("hex")}.tmp`);
      writeFileSync(tmp, `${rootID}\n`, { mode: 0o600, flag: "wx" });
      renameSync(tmp, final);
      written.set(sessionID, rootID);
      return true;
    },
    prune({ maxAgeMs = WEEK_MS, now = Date.now() } = {}) {
      let n = 0;
      try {
        for (const name of readdirSync(dir)) {
          if (!SESSION_ID_RE.test(name) && !TMP_RE.test(name)) continue;
          try {
            const p = path.join(dir, name);
            const st = lstatSync(p);
            if (!st.isFile()) continue;
            if (now - st.mtimeMs > maxAgeMs) { unlinkSync(p); n++; }
          } catch {
            // entrée disparue ou illisible : on continue
          }
        }
      } catch {
        // dossier illisible : rien supprimé
      }
      return n;
    },
  };
}
