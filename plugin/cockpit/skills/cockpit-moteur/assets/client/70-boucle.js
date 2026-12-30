// 70-boucle.js — une image : caméra, matière, étiquettes ; puis le départ.
// ---------------------------------------------------------------- Boucle
const v = new THREE.Vector3(),
  axe = new THREE.Vector3(),
  pt = new THREE.Vector3();
const projeter = (pos) => {
  v.copy(pos).project(camera);
  return { x: (v.x * 0.5 + 0.5) * L, y: (-v.y * 0.5 + 0.5) * H, z: pos.distanceTo(camera.position) };
};
const occupe = [];
const libre = (x, y, w, h) => {
  if (occupe.some((b) => x < b[0] + b[2] + 6 && b[0] < x + w + 6 && y < b[1] + b[3] + 2 && b[1] < y + h + 2)) return false;
  occupe.push([x, y, w, h]);
  return true;
};

function image(dt) {
  const t = (etat.temps += dt),
    jal = etat.choix,
    vers = (vit) => (reduit ? 1 : 1 - Math.exp(-dt * vit)),
    amorti = vers(3.6),
    uJour = M.u(M.jour.y);
  const cible = etat.plat ? 1 : 0;
  etat.pli = reduit ? cible : borne(etat.pli + (Math.sign(cible - etat.pli) * dt) / 1.7);
  if (Math.abs(cible - etat.pli) < 0.001) etat.pli = cible;
  const pli = doux(etat.pli),
    passees = () => M.jalons.filter((j) => j.etat === "fait" && j.phases.at(-1).u < etat.croit).length;
  if (etat.mode === "repli") {
    etat.croit -= dt / 1.1;
    but.y = 5;
    but.d = distVue() * 0.62;
    compteur(passees());
    if (etat.croit <= 0) {
      etat.croit = 0;
      etat.mode = "rejouer";
    }
  } else if (etat.mode === "rejouer") {
    etat.croit += dt / 11;
    but.y = borne(M.bas + etat.croit * (M.haut + M.depasse - M.bas), 5, Math.max(5, yVue()));
    but.d = distVue() * (0.62 + 0.38 * doux(etat.croit));
    but.az += dt * 0.42;
    compteur(passees());
    if (etat.croit >= 1.05) finirMode();
  } else if (!jal && !reduit && !pointeurs.size && !etat.survol && !etat.plat && but.d > 60) but.az += dt * 0.05;
  // animation passée : le reste pousse vite, sans apparaître d'un coup
  if (!etat.mode && etat.croit < 1.05) etat.croit = Math.min(1.05, etat.croit + dt / 0.8);

  // Caméra : le pied de l'hélice et la vue de face se fondent l'un dans l'autre.
  for (const c of ["y", "d", "az", "el"]) cam[c] += (but[c] - cam[c]) * amorti;
  cam.dx += ((etat.plat || etroit() ? 0 : jal ? -10 : 110) - cam.dx) * amorti;
  cam.dy += ((etroit() && jal ? H * 0.2 : etat.visite >= 0 && jal ? 60 : 0) - cam.dy) * amorti;
  const az = THREE.MathUtils.lerp(cam.az, proche(Math.PI / 2, cam.az), pli),
    el = cam.el * (1 - pli),
    d = THREE.MathUtils.lerp(cam.d, DIST_PLAT, pli),
    y = THREE.MathUtils.lerp(cam.y, M.haut / 2, pli);
  camera.position.set(Math.cos(az) * Math.cos(el) * d, y + Math.sin(el) * d, Math.sin(az) * Math.cos(el) * d);
  camera.lookAt(0, y, 0);
  camera.setViewOffset(L, H, -cam.dx * (1 - pli), cam.dy * (1 - pli), L, H);
  camera.updateMatrixWorld();
  axe.set(1, 0, 0).applyQuaternion(camera.quaternion);

  for (const e of etoiles) {
    e.material.uniforms.uTemps.value = t;
    e.visible = pli < 0.98;
    e.material.uniforms.uAlpha.value = 0.6 * (1 - pli);
  }
  sol.material.uniforms.uTemps.value = t;
  sol.material.uniforms.uForce.value = 1 - pli;
  sol.rotation.y = t * 0.012;
  const ub = brins.mat.uniforms;
  ub.uTemps.value = t;
  ub.uPli.value = etat.pli;
  ub.uCroit.value = etat.croit;
  ub.uForce.value = 0.8;
  bloom.strength = 0.6 - 0.35 * pli;

  for (const p of M.phases) {
    const q = doux(etat.pli * 1.6 - p.u * 0.6);
    p.cibleP ??= p.posP.clone();
    p.cibleP.lerp(p.posP, vers(7));
    p.pos.lerpVectors(p.posH, p.cibleP, q);
    p.mem.lerpVectors(p.posM, p.cibleP, q);
    p.montre += ((etat.croit > p.u ? 1 : 0) - p.montre) * vers(6);
    p.eclat += ((!jal || p.jalon === jal ? 1 : 0.3) - p.eclat) * amorti;
    const grossi = (p.jalon === etat.survol ? 1.12 : 1) * THREE.MathUtils.lerp(1, (8.5 * plan.k) / p.rayon, q) * Math.max(0.001, p.montre);
    const maj = (o, e, s) => {
      o.scale.setScalar(s);
      const m = o.userData;
      m.pts.material.uniforms.uTemps.value = t;
      m.pts.material.uniforms.uVisibilite.value = e;
      m.halo.material.opacity = m.haloBase * e * (1 - 0.6 * q);
    };
    p.corps.position.copy(p.pos);
    maj(p.corps, p.eclat * p.montre, grossi);
    p.noeud.position.copy(p.mem);
    p.noeud.visible = q < 0.97;
    maj(p.noeud, p.eclat * p.montre * (1 - q), Math.max(0.001, p.montre));
    const e = projeter(p.pos);
    e.r = (p.rayon * grossi * H) / (2 * TAN * e.z);
    p.ecran = p.montre > 0.5 ? e : null;
    p.q = q;
  }
  const teinter = (a, i, c, f) => a.color.setXYZ(i, c.r * f, c.g * f, c.b * f),
    fini = (a) => {
      a.position.needsUpdate = a.color.needsUpdate = true;
    };
  const bp = barreaux.geometry.attributes;
  M.phases.forEach((p, i) => {
    const f = p.eclat * p.montre * (1 - p.q) * (p.st === "done" ? 0.34 : p.faits ? 0.28 : 0.09);
    bp.position.setXYZ(i * 2, p.pos.x, p.pos.y, p.pos.z);
    bp.position.setXYZ(i * 2 + 1, p.mem.x, p.mem.y, p.mem.z);
    teinter(bp, i * 2, p.teinte, f);
    teinter(bp, i * 2 + 1, p.teinte, f * 0.6);
  });
  fini(bp);
  for (const pts of plans) {
    const a = pts.geometry.attributes;
    pts.userData.l.forEach(({ p, t: s, fait }, i) => {
      pt.lerpVectors(p.pos, p.mem, s);
      a.position.setXYZ(i, pt.x, pt.y, pt.z);
      teinter(a, i, p.teinte, p.eclat * p.montre * (1 - p.q) * (fait ? 1 : 0.4));
    });
    fini(a);
  }
  cercle.material.opacity = 0.32 * (1 - pli) * (etat.croit > uJour ? 1 : 0) * borne((cam.d - 50) / 14);

  // Étiquettes : une étiquette qui en gêne une autre s'efface.
  occupe.length = 0;
  const pose = etat.pli === 1,
    vol = etat.pli === 0,
    loin = cam.d > Math.min(58, distVue() * 0.7),
    petit = etroit();
  if (!petit) occupe.push([0, 0, COLONNE, H]);
  occupe.push([0, H - bas() + 16, L, 200]);
  const ej = projeter(polaire(M.jour.y, 0, 0, pt).addScaledVector(axe, -(RAYON + 3.2))),
    jourVu = vol && loin && !jal && etat.croit > uJour && !petit && ej.x - etiqJour.w > COLONNE;
  poser(etiqJour, ej.x - etiqJour.w, ej.y - etiqJour.h / 2, jourVu, dt);
  if (jourVu) occupe.push([ej.x - etiqJour.w, ej.y - etiqJour.h / 2, etiqJour.w, etiqJour.h]);
  for (const j of M.jalons) {
    if (etat.plat) {
      poser(j.etiq, j.px, j.py + 28, pose, dt);
      continue;
    }
    const e = projeter(polaire(j.yMil, 0, 0, pt).addScaledVector(axe, petit ? RAYON * 0.2 : RAYON + 4.5)),
      vu = vol && loin && !jal && etat.croit > j.phases[0].u && !petit;
    poser(j.etiq, e.x, e.y - j.etiq.h / 2, vu && libre(e.x, e.y - j.etiq.h / 2, j.etiq.w, j.etiq.h), dt);
  }
  composeur.render();
}

let plafond = 2; // finesse maximale : baisse d'elle-même sur une machine qui peine
function tailler() {
  L = innerWidth;
  H = innerHeight;
  camera.aspect = L / H;
  const r = Math.min(devicePixelRatio || 1, plafond);
  DENSITE.value = r;
  rendu.setPixelRatio(r);
  composeur.setPixelRatio(r);
  rendu.setSize(L, H);
  composeur.setSize(L, H);
  camera.updateProjectionMatrix();
  disposer();
  if (!etat.mode) viser();
  mesurer();
  for (const p of M.phases) p.cibleP = p.posP.clone(); // un redimensionnement replace tout de suite, sans glisser
}
addEventListener("resize", tailler);
let nbImages = 0,
  depuis = 0;
function surveiller(dt) {
  nbImages++;
  depuis += dt;
  if (depuis < 3) return;
  const ips = nbImages / depuis;
  nbImages = depuis = 0;
  if (ips < 38 && plafond > 1 && !document.hidden) {
    plafond = plafond > 1.5 ? 1.5 : 1;
    tailler();
  }
}

document.documentElement.classList.add("trois-d"); // la scène est prête : la liste de secours s'efface
charger(depart);
document.fonts.ready.then(() => mesurer());
let avant = performance.now();
rendu.setAnimationLoop((ms) => {
  const reel = Math.max(0, (ms - avant) / 1000);
  avant = ms;
  if (reel < 0.5) surveiller(reel);
  image(Math.min(0.05, reel));
});
