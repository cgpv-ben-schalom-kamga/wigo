import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/suivi_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../data/services/identite_service.dart';
import '../../../data/services/localisation_service.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/regle_suivi.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/carte_wigo.dart';
import '../view_models/carte_passager_view_model.dart';

/// Vue passager de l'onglet Carte, affichée dans [CarteScreen].
class CartePassagerView extends StatefulWidget {
  const CartePassagerView({super.key});

  @override
  State<CartePassagerView> createState() => _CartePassagerViewState();
}

class _CartePassagerViewState extends State<CartePassagerView> {
  late final CartePassagerViewModel _vm;
  final _carteCtrl = MapController();
  int _dernierRecadrage = -1;
  /// Indique si la bulle du chauffeur est ouverte.
  bool _bulleChauffeur = false;

  @override
  void initState() {
    super.initState();
    _vm = CartePassagerViewModel(
      demandeRepository: context.read<DemandeRepository>(),
      trajetRepository: context.read<TrajetRepository>(),
      itineraire: context.read<CalculItineraire>(),
      suiviRepository: context.read<SuiviRepository>(),
      localisation: context.read<LocalisationService>(),
      identite: context.read<IdentiteService>(),
    );
    _vm.addListener(_recadrer);
  }

  @override
  void dispose() {
    _vm.removeListener(_recadrer);
    _vm.dispose();
    _carteCtrl.dispose();
    super.dispose();
  }

  /// Cadre la caméra sur la route du passager et le chauffeur visible.
  void _recadrer() {
    final pts = <LatLng>[..._vm.traceMoi];
    final pos = _vm.positionChauffeur;
    if (pos != null) pts.add(pos);
    if (pts.length < 2) return;
    final signature = Object.hash(pts.length, pts.first, pts.last);
    if (signature == _dernierRecadrage) return;
    _dernierRecadrage = signature;
    try {
      _carteCtrl.fitCamera(CameraFit.coordinates(
        coordinates: pts,
        padding: const EdgeInsets.fromLTRB(40, 90, 40, 160),
      ));
    } catch (_) {}
  }

  /// Heure de [d] au format HH:mm.
  String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => Stack(
        children: [
          Positioned.fill(child: _carte()),
          _selecteurDemande(),
          if (_vm.suiviEnDirect) _badgeDirect(),
          if (_vm.chargementCarte)
            const Center(child: CircularProgressIndicator()),
          if (_vm.demandeChoisie == null && !_vm.chargementDemandes)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Choisis une de tes demandes pour voir ta route.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          _carteBas(),
          if (_vm.erreur != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: Colors.black54,
                padding: const EdgeInsets.all(8),
                child: Text(
                  _vm.erreur!,
                  style: const TextStyle(color: Colors.white),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Menu de choix de la demande affichée.
  Widget _selecteurDemande() {
    if (_vm.chargementDemandes) {
      return const Positioned(
        top: 8,
        left: 8,
        right: 8,
        child: LinearProgressIndicator(),
      );
    }
    final ids = _vm.demandes.map((d) => d.id).toSet();
    final valeur =
        ids.contains(_vm.demandeChoisie?.id) ? _vm.demandeChoisie!.id : null;
    return Positioned(
      top: 8,
      left: 8,
      right: 8,
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: EdgeInsets.only(left: 12, right: _vm.peutSupprimer ? 0 : 12),
          child: Row(
            children: [
              Expanded(child: _menuDemandes(valeur)),
              if (_vm.peutSupprimer)
                IconButton(
                  tooltip: 'Supprimer la demande',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _confirmerSuppression,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Menu déroulant des demandes, avec [valeur] sélectionnée.
  Widget _menuDemandes(String? valeur) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        isExpanded: true,
        value: valeur,
        hint: const Text('Choisis une de tes demandes'),
        items: [
          for (final d in _vm.demandes)
            DropdownMenuItem(
              value: d.id,
              child: Text(
                '${d.depart.libelle} → ${d.arrivee.libelle}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
        ],
        onChanged: (id) {
          if (id == null) return;
          _bulleChauffeur = false;
          _vm.choisirDemande(_vm.demandes.firstWhere((d) => d.id == id));
        },
      ),
    );
  }

  /// Supprime la demande choisie après confirmation.
  ///
  /// Cahier d'analyse : une opération critique demande une confirmation.
  Future<void> _confirmerSuppression() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la demande ?'),
        content: const Text('Elle ne sera plus proposée aux chauffeurs.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _bulleChauffeur = false;
    final erreur = await _vm.supprimerDemande();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(erreur ?? 'Demande supprimée.')),
    );
  }

  /// Badge affiché quand le chauffeur est suivi en direct.
  Widget _badgeDirect() => Positioned(
    top: 66,
    left: 8,
    child: Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(999),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: WigoCouleurs.vert,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: WigoCouleurs.vert.withValues(alpha: .35),
                    spreadRadius: 3,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'En direct',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF15823F),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// Carte avec la route du passager et le chauffeur visible.
  Widget _carte() {
    final d = _vm.demandeChoisie;
    final polylignes = <Polyline>[];
    final marqueurs = <Marker>[];

    if (_vm.traceMoi.length >= 2) {
      polylignes.add(Polyline(
        points: _vm.traceMoi,
        color: WigoCouleurs.vert,
        strokeWidth: 6,
      ));
    }
    if (d != null) {
      marqueurs.add(MarqueursWigo.depart(LatLng(d.depart.lat, d.depart.lng)));
      marqueurs.add(MarqueursWigo.arrivee(LatLng(d.arrivee.lat, d.arrivee.lng)));
    }

    final pos = _vm.positionChauffeur;
    if (pos != null) {
      marqueurs.add(
        Marker(
          point: pos,
          width: 44,
          height: 44,
          child: GestureDetector(
            onTap: () => setState(() => _bulleChauffeur = !_bulleChauffeur),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: WigoCouleurs.bleu, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: WigoCouleurs.bleu.withValues(alpha: .25),
                    spreadRadius: 6,
                  ),
                ],
              ),
              child: const Icon(Icons.directions_car,
                  color: WigoCouleurs.bleu, size: 22),
            ),
          ),
        ),
      );
      if (_bulleChauffeur) marqueurs.add(_bulle(pos));
    }

    return CarteWigo(
      controller: _carteCtrl,
      polylignes: polylignes,
      marqueurs: marqueurs,
      onTap: () {
        if (_bulleChauffeur) setState(() => _bulleChauffeur = false);
      },
    );
  }

  /// Bulle d'informations au-dessus du chauffeur, en [pos].
  Marker _bulle(LatLng pos) {
    final eta = _vm.arriveeChauffeur;
    return Marker(
      point: pos,
      width: 230,
      height: 120,
      // topCenter place toute la bulle au-dessus du point.
      alignment: Alignment.topCenter,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(14),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ton chauffeur',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 3),
                Text(
                  _vm.phase == PhaseSuivi.aBord
                      ? 'En route vers ta destination'
                      : eta == null
                          ? 'Arrivée au ramassage : calcul…'
                          : 'Au ramassage vers ${_hhmm(eta)}',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }

  /// Panneau du bas : attente d'un chauffeur ou suivi du chauffeur accepté.
  Widget _carteBas() {
    final d = _vm.demandeChoisie;
    if (d == null) return const SizedBox.shrink();
    final t = _vm.chauffeur;
    final eta = _vm.arriveeChauffeur;

    return Positioned(
      left: 8,
      right: 8,
      bottom: 8,
      child: Card(
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: t == null
              ? Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        d.statut == StatutDemande.jumelee
                            ? 'Demande jumelée — chargement du chauffeur…'
                            : 'En attente d\'un chauffeur. Tu verras son '
                                'marqueur ici dès qu\'il t\'accepte.',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 22,
                          backgroundColor: Color(0xFFE6F0FB),
                          child: Icon(Icons.directions_car,
                              color: WigoCouleurs.bleu),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _titrePhase(_vm.phase),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _detailPhase(_vm.phase),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          children: [
                            Text(
                              _vm.phase.index >= PhaseSuivi.aBord.index
                                  ? '—'
                                  : eta == null
                                      ? '…'
                                      : _hhmm(eta),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: WigoCouleurs.bleu,
                              ),
                            ),
                            const Text(
                              'ramassage',
                              style: TextStyle(
                                fontSize: 10,
                                color: Color(0xFF8A97A8),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _message(),
                            icon: const Icon(Icons.chat_bubble_outline, size: 18),
                            label: const Text('Message'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _appeler(),
                            icon: const Icon(Icons.call, size: 18),
                            label: const Text('Appeler'),
                          ),
                        ),
                      ],
                    ),
                    if (t.enCours && _vm.etatPassager != EtatPassager.depose) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: WigoCouleurs.vert,
                          ),
                          onPressed: _vm.confirmation ? null : _confirmer,
                          icon: _vm.confirmation
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Icon(
                                  _vm.etatPassager == EtatPassager.aBord
                                      ? Icons.flag
                                      : Icons.directions_car,
                                  size: 18,
                                ),
                          label: Text(
                            _vm.etatPassager == EtatPassager.aBord
                                ? 'Je suis arrivé'
                                : 'Je suis à bord',
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        onPressed: _vm.creationLien ? null : _partager,
                        icon: _vm.creationLien
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.share, size: 18),
                        label: const Text('Partager le suivi à un proche'),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Titre du panneau de suivi pour la phase [p].
  String _titrePhase(PhaseSuivi p) => switch (p) {
    PhaseSuivi.attente => 'Chauffeur trouvé',
    PhaseSuivi.enRoute => 'Ton chauffeur est en route',
    PhaseSuivi.approche => 'Ton chauffeur arrive',
    PhaseSuivi.aBord => 'En route vers ta destination',
    PhaseSuivi.depose || PhaseSuivi.termine => 'Trajet terminé',
  };

  /// Texte sous le titre pour la phase [p].
  String _detailPhase(PhaseSuivi p) => switch (p) {
    PhaseSuivi.attente => 'En attente de son départ.',
    PhaseSuivi.enRoute =>
      'Tu verras son point quand il sera à ${RegleSuivi.approcheMin} min.',
    PhaseSuivi.approche => 'Il est à quelques minutes de ton ramassage.',
    PhaseSuivi.aBord => 'Suivi sur ton tronçon jusqu\'à la dépose.',
    PhaseSuivi.depose || PhaseSuivi.termine => 'Merci d\'avoir voyagé avec Wigo.',
  };

  /// Confirme l'étape suivante du passager et affiche le résultat.
  Future<void> _confirmer() async {
    final message = await _vm.confirmerEtape();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Affiche le lien de suivi avec un bouton pour le copier.
  /// Source : https://api.flutter.dev/flutter/services/Clipboard-class.html
  Future<void> _partager() async {
    final lien = await _vm.creerLienSuivi();
    if (!mounted || lien == null) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lien de suivi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ce lien montre à un proche ton tronçon (ramassage → dépose) et '
              'la position du chauffeur une fois le trajet démarré. Il expire '
              '1 minute après la fin du trajet.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            SelectableText(
              lien,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fermer'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: lien));
              if (!ctx.mounted || !mounted) return;
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Lien copié.')),
              );
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Copier'),
          ),
        ],
      ),
    );
  }

  /// Appelle le chauffeur.
  ///
  /// TODO: ouvrir un lien `tel:` quand le numéro sera dans le modèle.
  void _appeler() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Appel du chauffeur — à venir')),
    );
  }

  /// Ouvre la messagerie.
  ///
  /// TODO: brancher le chat.
  void _message() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Messagerie — à venir')),
    );
  }
}
