"use client";


//Source claude ia


import { useEffect } from "react";
import L from "leaflet";
import { MapContainer, Marker, Polyline, TileLayer, Tooltip, useMap } from "react-leaflet";
import "leaflet/dist/leaflet.css";

const TOKEN = process.env.NEXT_PUBLIC_MAPBOX_TOKEN;

// Même fond que l'application (tuiles Mapbox) ; OpenStreetMap sans jeton.
// Source : https://react-leaflet.js.org/
const TUILES = TOKEN
  ? `https://api.mapbox.com/styles/v1/mapbox/streets-v12/tiles/256/{z}/{x}/{y}?access_token=${TOKEN}`
  : "https://tile.openstreetmap.org/{z}/{x}/{y}.png";
const ATTRIBUTION = TOKEN
  ? '© <a href="https://www.mapbox.com/about/maps/">Mapbox</a> © <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'
  : '© <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>';

// Icônes HTML des marqueurs (style de l'app).
// Source : https://leafletjs.com/reference.html#divicon
const iconeDepart = L.divIcon({
  className: "",
  html: '<div class="pastille-depart"></div>',
  iconSize: [18, 18],
  iconAnchor: [9, 9],
});

const iconeArrivee = L.divIcon({
  className: "",
  html:
    '<svg width="34" height="34" viewBox="0 0 24 24" fill="#013668"><path d="M12 2a7 7 0 0 0-7 7c0 5 7 13 7 13s7-8 7-13a7 7 0 0 0-7-7Z"/><circle cx="12" cy="9" r="2.6" fill="#fff"/></svg>',
  iconSize: [34, 34],
  iconAnchor: [17, 32],
});

const iconeChauffeur = L.divIcon({
  className: "",
  html: '<div class="chauffeur-point">🚗</div>',
  iconSize: [34, 34],
  iconAnchor: [17, 17],
});

/** Cadre la carte sur le tronçon (et le chauffeur s'il est là). */
function Cadrage({ points }) {
  const map = useMap();
  useEffect(() => {
    if (points.length < 2) return;
    map.fitBounds(L.latLngBounds(points), { padding: [40, 40] });
  }, [map, points.length]); // eslint-disable-line react-hooks/exhaustive-deps
  return null;
}

/**
 * Carte du suivi : tronçon du passager (ramassage → dépose) en vert, et point
 * du chauffeur quand une position est publiée. Le point affiche seulement le
 * prénom et le véhicule.
 */
export default function Carte({ trace, ramassage, depose, position, chauffeur }) {
  const points = trace.map(([lat, lng]) => [lat, lng]);
  const cadre = position ? [...points, [position.lat, position.lng]] : points;

  return (
    <MapContainer center={[ramassage.lat, ramassage.lng]} zoom={12} scrollWheelZoom={false}>
      <TileLayer url={TUILES} attribution={ATTRIBUTION} />
      <Cadrage points={cadre} />
      {points.length >= 2 && (
        <Polyline positions={points} pathOptions={{ color: "#1EAD57", weight: 6 }} />
      )}
      <Marker position={[ramassage.lat, ramassage.lng]} icon={iconeDepart}>
        <Tooltip direction="top" offset={[0, -10]}>Ramassage</Tooltip>
      </Marker>
      <Marker position={[depose.lat, depose.lng]} icon={iconeArrivee}>
        <Tooltip direction="top" offset={[0, -30]}>Dépose</Tooltip>
      </Marker>
      {position && (
        <Marker position={[position.lat, position.lng]} icon={iconeChauffeur}>
          <Tooltip direction="top" offset={[0, -20]} permanent={false}>
            <strong>{chauffeur?.prenom ?? "Chauffeur"}</strong>
            <br />
            {chauffeur?.vehicule ?? "Véhicule non renseigné"}
          </Tooltip>
        </Marker>
      )}
    </MapContainer>
  );
}
