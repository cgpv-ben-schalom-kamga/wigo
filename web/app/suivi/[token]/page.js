"use client";

//Source claude ia

import dynamic from "next/dynamic";
import { useParams } from "next/navigation";
import { useEffect, useMemo, useState } from "react";
import { onValue, ref } from "firebase/database";
import { db } from "../../../lib/firebase";

// La carte (Leaflet) n'existe que dans le navigateur : chargée sans rendu serveur.
// Source : https://nextjs.org/docs/app/guides/lazy-loading
const Carte = dynamic(() => import("./Carte"), { ssr: false });

/** Le lien reste lisible 1 minute après la fin du trajet (prototype ; 15 min au cahier). */
const GRACE_MS = 1 * 60 * 1000;

/**
 * Cahier : le lien suit seulement le tronçon du passager. Le point du
 * chauffeur n'est montré que s'il est à moins de 300 m de ce tronçon.
 */
const CORRIDOR_M = 300;

/** Distance approximative en mètres entre un point et le tracé [[lat, lng]…]. */
function distanceAuTraceM(pos, trace) {
  if (!trace || trace.length === 0) return Infinity;
  // Projection plane locale (suffisante à l'échelle d'une ville).
  const R = 6371000;
  const rad = Math.PI / 180;
  const cosLat = Math.cos(pos.lat * rad);
  const xy = ([lat, lng]) => [lng * rad * R * cosLat, lat * rad * R];
  const [px, py] = xy([pos.lat, pos.lng]);
  let min = Infinity;
  for (let i = 0; i < trace.length; i++) {
    const [ax, ay] = xy(trace[i]);
    const [bx, by] = i + 1 < trace.length ? xy(trace[i + 1]) : [ax, ay];
    const dx = bx - ax;
    const dy = by - ay;
    const long2 = dx * dx + dy * dy;
    const t = long2 === 0 ? 0 : Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / long2));
    const d = Math.hypot(px - (ax + t * dx), py - (ay + t * dy));
    if (d < min) min = d;
  }
  return min;
}

/** Heure au format « 08:05 ». */
function hhmm(iso) {
  if (!iso) return "";
  const d = new Date(iso);
  return `${String(d.getHours()).padStart(2, "0")}:${String(d.getMinutes()).padStart(2, "0")}`;
}

/** Temps écoulé : « il y a 12 s » ou « il y a 3 min ». */
function ilYA(iso, maintenant) {
  if (!iso) return "";
  const s = Math.max(0, Math.round((maintenant - new Date(iso).getTime()) / 1000));
  if (s < 60) return `il y a ${s} s`;
  return `il y a ${Math.round(s / 60)} min`;
}

/**
 * État du lien d'après `positions/{trajetId}` :
 * attente (pas encore démarré), enCours, termine (1 min) ou expire.
 */
function etatDu(position, maintenant) {
  if (!position || !position.statut || position.statut === "planifie") return "attente";
  if (position.statut === "enCours") return "enCours";
  if (position.statut === "termine") {
    const fin = position.finLe ? new Date(position.finLe).getTime() : 0;
    return maintenant - fin > GRACE_MS ? "expire" : "termine";
  }
  return "attente";
}

/** Page publique de suivi : lit le suivi, puis la position en direct. */
export default function PageSuivi() {
  const { token } = useParams();
  const [suivi, setSuivi] = useState(undefined); // undefined = chargement, null = introuvable
  const [position, setPosition] = useState(null);
  const [maintenant, setMaintenant] = useState(() => Date.now());

  // Horloge : met à jour « il y a X s » et l'expiration à 1 min.
  useEffect(() => {
    const t = setInterval(() => setMaintenant(Date.now()), 5000);
    return () => clearInterval(t);
  }, []);

  // 1) Le suivi : tronçon, tracé, infos publiques du chauffeur.
  // Source : https://firebase.google.com/docs/database/web/read-and-write
  useEffect(() => {
    if (!token) return;
    return onValue(ref(db, `suivis/${token}`), (snap) => {
      setSuivi(snap.exists() ? snap.val() : null);
    });
  }, [token]);

  // 2) La position publique du trajet, en direct.
  useEffect(() => {
    if (!suivi?.trajetId) return;
    return onValue(ref(db, `positions/${suivi.trajetId}`), (snap) => {
      setPosition(snap.exists() ? snap.val() : null);
    });
  }, [suivi?.trajetId]);

  const etat = useMemo(() => (suivi ? etatDu(position, maintenant) : null), [suivi, position, maintenant]);

  const positionConnue =
    etat === "enCours" && position?.lat != null && position?.lng != null
      ? { lat: position.lat, lng: position.lng }
      : null;
  // Point visible seulement si le chauffeur a confirmé « À bord » ET qu'il
  // est sur le tronçon du passager (double sécurité).
  const aBord = suivi?.etat === "aBord";
  const depose = suivi?.etat === "depose";
  const surTroncon =
    positionConnue != null && distanceAuTraceM(positionConnue, suivi?.trace) <= CORRIDOR_M;
  const pointChauffeur = aBord && surTroncon ? positionConnue : null;
  const visible = pointChauffeur != null;

  return (
    <main className="page">
      <header className="entete">
        <div className="logo">W</div>
        <span className="marque">Wigo</span>
      </header>

      {suivi === undefined && (
        <section className="carte">
          <p className="sous">Chargement du suivi…</p>
        </section>
      )}

      {suivi === null && (
        <section className="carte">
          <h1 className="titre">Lien introuvable</h1>
          <p className="sous">
            Ce lien de suivi n&apos;existe pas, ou il a expiré et a été effacé.
          </p>
        </section>
      )}

      {suivi && etat === "expire" && (
        <section className="carte">
          <span className="badge expire">Lien expiré</span>
          <h1 className="titre" style={{ marginTop: 10 }}>Ce suivi n&apos;est plus disponible</h1>
          <p className="sous">
            Le trajet s&apos;est terminé à {hhmm(position?.finLe)} ; le lien reste actif 1 minute
            après la fin, puis s&apos;éteint.
          </p>
        </section>
      )}

      {suivi && etat !== "expire" && (
        <>
          <section className="carte">
            {etat === "attente" && <span className="badge">En attente du départ</span>}
            {etat === "enCours" && visible && (
              <span className="badge direct">
                <span className="point" /> En direct
              </span>
            )}
            {etat === "enCours" && !visible && !depose && <span className="badge">En route</span>}
            {etat === "enCours" && depose && <span className="badge fin">Passager déposé</span>}
            {etat === "termine" && <span className="badge fin">Terminé</span>}

            <h1 className="titre" style={{ marginTop: 10 }}>
              {etat === "attente" && "Le trajet n'a pas encore commencé"}
              {etat === "enCours" &&
                (depose
                  ? "Passager arrivé à destination"
                  : aBord
                    ? `${suivi.chauffeur?.prenom ?? "Le chauffeur"} est en route`
                    : "Le chauffeur se dirige vers le ramassage")}
              {etat === "termine" && "Trajet terminé"}
            </h1>
            <p className="sous">
              {etat === "attente" &&
                "La position du chauffeur apparaîtra ici dès qu'il aura démarré le trajet."}
              {etat === "enCours" &&
                (depose
                  ? "Le suivi s'arrête à la dépose."
                  : visible
                    ? `Position mise à jour ${ilYA(position?.majLe, maintenant)}`
                    : aBord
                      ? "Position momentanément indisponible."
                      : "Sa position s'affichera quand le passager sera à bord.")}
              {etat === "termine" &&
                `Fin du trajet à ${hhmm(position?.finLe)} · ce résumé reste visible 1 minute.`}
            </p>
          </section>

          <div className="zone-carte">
            <Carte
              trace={suivi.trace ?? []}
              ramassage={suivi.ramassage}
              depose={suivi.depose}
              position={pointChauffeur}
              chauffeur={suivi.chauffeur}
            />
          </div>

          <section className="carte">
            <p className="sous">
              Ce lien montre uniquement le tronçon du passager (ramassage → dépose) et, pendant le
              trajet, la position du chauffeur. Aucune adresse complète, téléphone ou plaque n&apos;est
              partagé.
            </p>
          </section>
        </>
      )}

      <p className="pied">Wigo — covoiturage avec ramassage · Victoriaville</p>
    </main>
  );
}
