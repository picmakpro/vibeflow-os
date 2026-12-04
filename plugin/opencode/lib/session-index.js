// Index des sessions racine (P91-D-04) : un fichier `<dossier>/<sessionID>` dont la première ligne est l'id racine.
// Lu par driver-lock.sh (`vf_session_id`, branche OPENCODE_SESSION_ID) : même classe de caractères des deux côtés.
import { spawnSync } from "node:child_process";
import { closeSync, constants, fstatSync, lstatSync, mkdirSync, openSync, readSync, readdirSync, realpathSync, renameSync, unlinkSync, writeFileSync } from "node:fs";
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
  assertPrivateDir(dir);
  return dir;
}

// Dossier d'index PRIVÉ (OC-D-24 e) : un dossier préexistant doit être un vrai dossier (pas un lien), à nous, sans droit
// d'écriture pour le groupe ni pour les autres — sinon un tiers y planterait une racine de session. Refus nommé, jamais un chmod.
export function assertPrivateDir(dir) {
  let st;
  try { st = lstatSync(dir); } catch (err) { throw new SessionIndexError(`dossier d'index illisible (${dir}) : ${err.message}`); }
  if (!st.isDirectory()) throw new SessionIndexError(`${dir} n'est pas un dossier (lien symbolique ou fichier), index refusé`);
  if (typeof process.getuid === "function" && st.uid !== process.getuid()) {
    throw new SessionIndexError(`${dir} appartient à un autre utilisateur (uid ${st.uid}), index refusé`);
  }
  if ((st.mode & 0o022) !== 0) {
    throw new SessionIndexError(`${dir} est modifiable par le groupe ou les autres (mode ${(st.mode & 0o777).toString(8)}), index refusé : \`chmod 700 ${dir}\``);
  }
}

// Lecture d'une entrée SANS suivre un lien : null si absente, non régulière ou illisible.
function readEntry(file) {
  let st;
  try { st = lstatSync(file); } catch (e) { return e.code === "ENOENT" ? { absent: true } : null; }
  if (!st.isFile()) return { kind: st.isSymbolicLink() ? "link" : "other" };
  let fd;
  try {
    fd = openSync(file, constants.O_RDONLY | (constants.O_NOFOLLOW ?? 0) | (constants.O_NONBLOCK ?? 0));
    const fst = fstatSync(fd);
    if (!fst.isFile() || fst.size > 4096) return { kind: "other" };
    const buf = Buffer.alloc(fst.size);
    let n = 0;
    while (n < buf.length) { const r = readSync(fd, buf, n, buf.length - n, n); if (r === 0) break; n += r; }
    return { kind: "file", text: buf.subarray(0, n).toString("utf8") };
  } catch {
    return { kind: "other" };
  } finally {
    if (fd !== undefined) closeSync(fd);
  }
}

export function createSessionIndex(dir) {
  return {
    dir,
    // Le contenu est RELU et comparé à chaque appel (OC-D-24 e) : une entrée absente (élaguée), altérée ou remplacée par un
    // lien est réécrite ; aucun cache ne dispense de relire. Vrai si une écriture a eu lieu.
    write(sessionID, rootID) {
      if (typeof sessionID !== "string" || !SESSION_ID_RE.test(sessionID)) throw new SessionIndexError(`identifiant de session invalide « ${sessionID} »`);
      if (typeof rootID !== "string" || !SESSION_ID_RE.test(rootID)) throw new SessionIndexError(`identifiant de racine invalide « ${rootID} »`);
      assertPrivateDir(dir);
      const final = path.join(dir, sessionID);
      const want = `${rootID}\n`;
      const cur = readEntry(final);
      if (cur === null) throw new SessionIndexError(`entrée ${sessionID} illisible, réécriture refusée`);
      if (cur.kind === "file" && cur.text === want) return false;
      if (cur.kind === "other") throw new SessionIndexError(`entrée ${sessionID} n'est ni un fichier régulier ni un lien : réécriture refusée`);
      const tmp = path.join(dir, `.${sessionID}.${process.pid}.${randomBytes(4).toString("hex")}.tmp`);
      writeFileSync(tmp, want, { mode: 0o600, flag: "wx" });
      try {
        // lstat juste avant le rename : l'entrée a pu devenir un dossier entre-temps (rename sur un dossier : échec, jamais suivi)
        const again = readEntry(final);
        if (again === null || again.kind === "other") throw new SessionIndexError(`entrée ${sessionID} changée de nature pendant l'écriture, refusée`);
        renameSync(tmp, final);
      } catch (err) {
        try { unlinkSync(tmp); } catch { /* temporaire déjà retiré */ }
        throw err;
      }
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
