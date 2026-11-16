import { getApps, initializeApp } from "firebase/app";
import { getDatabase } from "firebase/database";

// Configuration publique du projet Firebase. La page ne lit que deux nœuds
// (suivis/{token} et positions/{trajetId}) autorisés en lecture par les
// règles ; elle n'écrit jamais.
const config = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY,
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
  databaseURL: process.env.NEXT_PUBLIC_FIREBASE_DATABASE_URL,
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID,
};

const app = getApps().length ? getApps()[0] : initializeApp(config);

export const db = getDatabase(app);
