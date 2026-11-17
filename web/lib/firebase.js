import { getApps, initializeApp } from "firebase/app";
import { getDatabase } from "firebase/database";

// Connexion à Firebase (configuration publique du projet). La page lit
// seulement suivis/{token} et positions/{trajetId}, et n'écrit jamais.
// Source : https://firebase.google.com/docs/database/web/start
const config = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY,
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
  databaseURL: process.env.NEXT_PUBLIC_FIREBASE_DATABASE_URL,
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID,
};

const app = getApps().length ? getApps()[0] : initializeApp(config);

export const db = getDatabase(app);
