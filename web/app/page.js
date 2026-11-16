export default function Accueil() {
  return (
    <main className="page">
      <header className="entete">
        <div className="logo">W</div>
        <span className="marque">Wigo</span>
      </header>
      <section className="carte">
        <h1 className="titre">Suivi d&apos;un trajet</h1>
        <p className="sous">
          Cette page s&apos;ouvre à partir d&apos;un lien de suivi partagé par un
          passager depuis l&apos;application Wigo. Sans lien, il n&apos;y a rien à
          afficher ici.
        </p>
      </section>
    </main>
  );
}
