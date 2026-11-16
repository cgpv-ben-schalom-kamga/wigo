import "./globals.css";

export const metadata = {
  title: "Wigo — Suivi du trajet",
  description: "Suivi en direct d'un trajet Wigo partagé par un passager.",
};

export default function RootLayout({ children }) {
  return (
    <html lang="fr">
      <body>{children}</body>
    </html>
  );
}
