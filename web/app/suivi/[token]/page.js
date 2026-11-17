"use client";

import dynamic from "next/dynamic";
import { useParams } from "next/navigation";
import { useEffect, useMemo, useState } from "react";
import { onValue, ref } from "firebase/database";
import { db } from "../../../lib/firebase";

// La carte (Leaflet) n'existe que dans le navigateur : chargée sans rendu serveur.
// Source : https://nextjs.org/docs/app/guides/lazy-loading
const Carte = dynamic(() => import("./Carte"), { ssr: false });

/** Le lien reste lisible 15 minutes après la fin du trajet (cahier). */
const GRACE_MS = 15 * 60 * 1000;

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
 * attente (pas encore démarré), enCours, termine (15 min) ou expire.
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

  // Horloge : met à jour « il y a X s » et l'expiration à 15 min.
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

  const pointChauffeur =
    etat === "enCours" && position?.lat != null && position?.lng != null
      ? { lat: position.lat, lng: position.lng }
      : null;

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
          <p className="sous">Ce lien de suivi n&apos;existe pas ou a été retiré.</p>
        </section>
      )}

      {suivi && etat === "expire" && (
        <section className="carte">
          <span className="badge expire">Lien expiré</span>
          <h1 className="titre" style={{ marginTop: 10 }}>Ce suivi n&apos;est plus disponible</h1>
          <p className="sous">
            Le trajet s&apos;est terminé à {hhmm(position?.finLe)} ; le lien reste actif 15 minutes
            après la fin, puis s&apos;éteint.
          </p>
        </section>
      )}

      {suivi && etat !== "expire" && (
        <>
          <section className="carte">
            {etat === "attente" && <span className="badge">En attente du départ</span>}
            {etat === "enCours" && (
              <span className="badge direct">
                <span className="point" /> En direct
              </span>
            )}
            {etat === "termine" && <span className="badge fin">Terminé</span>}

            <h1 className="titre" style={{ marginTop: 10 }}>
              {etat === "attente" && "Le trajet n'a pas encore commencé"}
              {etat === "enCours" && `${suivi.chauffeur?.prenom ?? "Le chauffeur"} est en route`}
              {etat === "termine" && "Trajet terminé"}
            </h1>
            <p className="sous">
              {etat === "attente" &&
                "La position du chauffeur apparaîtra ici dès qu'il aura démarré le trajet."}
              {etat === "enCours" &&
                `Position mise à jour ${ilYA(position?.majLe, maintenant)} · départ à ${hhmm(position?.debutLe)}`}
              {etat === "termine" &&
                `Fin du trajet à ${hhmm(position?.finLe)} · ce résumé reste visible 15 minutes.`}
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
