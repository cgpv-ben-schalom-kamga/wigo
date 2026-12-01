import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:provider/provider.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../data/services/localisation_service.dart';
import '../../../data/services/navigation_service.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../../domain/services/matching_service.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/carte_wigo.dart';
import '../view_models/carte_chauffeur_view_model.dart';

/// Vue chauffeur de l'onglet Carte, affichée dans [CarteScreen].
class CarteChauffeurView extends StatefulWidget {
  const CarteChauffeurView({super.key});

  @override
  State<CarteChauffeurView> createState() => _CarteChauffeurViewState();
}

class _CarteChauffeurViewState extends State<CarteChauffeurView> {
  late final CarteChauffeurViewModel _vm;
  final _carteCtrl = MapController();
  int _dernierRecadrage = -1;

  @override
  void initState() {
    super.initState();
    _vm = CarteChauffeurViewModel(
      trajetRepository: context.read<TrajetRepository>(),
      demandeRepository: context.read<DemandeRepository>(),
      matchingService: context.read<MatchingService>(),
      itineraire: context.read<CalculItineraire>(),
      localisation: context.read<LocalisationService>(),
      navigation: context.read<NavigationService>(),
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

  /// Cadre la caméra sur l'itinéraire principal.
  void _recadrer() {
    final route = _vm.routeBase;
    if (route.length < 2) return;
    final signature = Object.hash(route.length, route.first, route.last);
    if (signature == _dernierRecadrage) return;
    _dernierRecadrage = signature;
    try {
      _carteCtrl.fitCamera(CameraFit.coordinates(
        coordinates: route,
        padding: const EdgeInsets.fromLTRB(40, 160, 40, 60),
      ));
    } catch (_) {}
  }

  /// Couleur affichée pour la tranche de détour [c].
  Color _couleur(CouleurDetour c) => switch (c) {
    CouleurDetour.vert => WigoCouleurs.vert,
    CouleurDetour.orange => WigoCouleurs.orange,
    CouleurDetour.rouge => Colors.red,
  };

  /// Heure de [d] au format HH:mm.
  String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// Durée de [sec] secondes, en heures et minutes.
  String _duree(int sec) {
    final min = (sec / 60).round();
    final h = min ~/ 60;
    final r = min % 60;
    return h > 0 ? '${h}h ${r.toString().padLeft(2, '0')}' : '$r min';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => Stack(
        children: [
          Positioned.fill(child: _carte()),
          _selecteurTrajet(),
          if (_vm.trajetChoisi != null) _bandeauInfo(),
          if (_vm.chargementCarte)
            const Center(child: CircularProgressIndicator()),
          if (_vm.trajetChoisi == null && !_vm.chargementTrajets)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Choisis un trajet pour voir les passagers compatibles sur la carte.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          if (_vm.erreur != null) _bandeauErreur(),
        ],
      ),
    );
  }

  /// Bandeau du message d'erreur.
  Widget _bandeauErreur() => Positioned(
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
  );

  /// Menu de choix du trajet affiché.
  Widget _selecteurTrajet() {
    if (_vm.chargementTrajets) {
      return const Positioned(
        top: 8,
        left: 8,
        right: 8,
        child: LinearProgressIndicator(),
      );
    }
    final ids = _vm.trajets.map((t) => t.id).toSet();
    final valeur =
        ids.contains(_vm.trajetChoisi?.id) ? _vm.trajetChoisi!.id : null;
    return Positioned(
      top: 8,
      left: 8,
      right: 8,
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: valeur,
              hint: const Text('Choisis un de tes trajets'),
              items: [
                for (final t in _vm.trajets)
                  DropdownMenuItem(
                    value: t.id,
                    child: Text(
                      '${t.depart.libelle} → ${t.arrivee.libelle}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
              onChanged: (id) {
                if (id == null) return;
                _vm.choisirTrajet(_vm.trajets.firstWhere((t) => t.id == id));
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Carte avec l'itinéraire, les passagers compatibles et acceptés.
  Widget _carte() {
    final sel = _vm.demandeSelectionnee;
    final t = _vm.trajetChoisi;

    final polylignes = <Polyline>[];
    if (_vm.routeBase.isNotEmpty) {
      polylignes.add(Polyline(
        points: _vm.routeBase,
        color: WigoCouleurs.bleu,
        strokeWidth: 5,
      ));
    }
    Polyline? selectionnee;
    final marqueurs = <Marker>[];

    if (t != null) {
      marqueurs.add(MarqueursWigo.depart(LatLng(t.depart.lat, t.depart.lng)));
      marqueurs.add(MarqueursWigo.arrivee(LatLng(t.arrivee.lat, t.arrivee.lng)));
    }

    CorrespondanceTracee? ctSel;
    for (final ct in _vm.correspondances) {
      final d = ct.correspondance.demande;
      final estSel = d.id == sel;
      final couleur = _couleur(ct.correspondance.couleur);
      final ligne = Polyline(
        points: ct.trace,
        color: estSel ? couleur : Colors.grey.shade500,
        strokeWidth: estSel ? 6 : 3,
      );
      if (estSel) {
        selectionnee = ligne;
        ctSel = ct;
      } else {
        polylignes.add(ligne);
      }
      marqueurs.add(
        Marker(
          point: LatLng(d.depart.lat, d.depart.lng),
          width: 46,
          height: 46,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: () => _vm.selectionnerDemande(estSel ? null : d.id),
            child: Icon(
              Icons.location_on,
              color: couleur,
              size: estSel ? 46 : 38,
            ),
          ),
        ),
      );
    }
    if (selectionnee != null) polylignes.add(selectionnee);

    final acceptes = _vm.passagersAcceptes;
    for (var i = 0; i < acceptes.length; i++) {
      final p = acceptes[i];
      marqueurs.add(
        Marker(
          point: LatLng(p.depart.lat, p.depart.lng),
          width: 28,
          height: 28,
          child: Container(
            decoration: BoxDecoration(
              color: WigoCouleurs.marine,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(
              '${i + 1}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      );
    }

    // Ajoutée en dernier pour être dessinée au-dessus des autres marqueurs.
    if (ctSel != null) marqueurs.add(_bulle(ctSel));

    return CarteWigo(
      controller: _carteCtrl,
      polylignes: polylignes,
      marqueurs: marqueurs,
      onTap: () => _vm.selectionnerDemande(null),
    );
  }

  /// Bulle d'informations au-dessus du passager de [ct].
  Marker _bulle(CorrespondanceTracee ct) {
    final c = ct.correspondance;
    final d = c.demande;
    final couleur = _couleur(c.couleur);
    return Marker(
      point: LatLng(d.depart.lat, d.depart.lng),
      width: 250,
      height: 200,
      // topCenter place toute la bulle au-dessus du point.
      alignment: Alignment.topCenter,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
        // Laisse la place de l'icône du marqueur sous la pointe.
        padding: const EdgeInsets.only(bottom: 44),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(14),
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: couleur,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            '${d.nbPersonnes} pers. · ${d.depart.libelle}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: couleur.withValues(alpha: .14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '+${c.detourMin} min',
                            style: TextStyle(
                              color: couleur,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '→ ${d.arrivee.libelle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                    ),
                    Text(
                      'Ramassage ~${_hhmm(c.ramassageEstime)} · écart ${c.ecartMin} min',
                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 36,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(36),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed:
                            _vm.enTraitement ? null : () => _vm.accepterDemande(c),
                        child: _vm.enTraitement
                            ? const SizedBox(
                                height: 16,
                                width: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Accepter', style: TextStyle(fontSize: 13)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            CustomPaint(
              size: const Size(16, 8),
              painter: _PointePainter(),
            ),
          ],
        ),
        ),
      ),
    );
  }

  /// Bandeau d'informations du trajet choisi et de ses passagers.
  Widget _bandeauInfo() {
    final t = _vm.trajetChoisi!;
    final arrivee = _vm.arriveeEstimee;
    final acceptes = _vm.passagersAcceptes;
    return Positioned(
      top: 66,
      left: 8,
      right: 8,
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.schedule, size: 17, color: WigoCouleurs.marine),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      arrivee == null
                          ? 'Itinéraire en calcul…'
                          : 'Arrivée ~${_hhmm(arrivee)} · ${_duree(_vm.dureeTotaleSec)}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: WigoCouleurs.bleu.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${t.placesDisponibles} place(s)',
                      style: const TextStyle(
                        color: WigoCouleurs.bleu,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              if (acceptes.isNotEmpty) ...[
                const Divider(height: 14),
                for (var i = 0; i < acceptes.length; i++)
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 10,
                        backgroundColor:
                            acceptes[i].etat == EtatPassager.depose
                                ? WigoCouleurs.vert
                                : WigoCouleurs.marine,
                        child: acceptes[i].etat == EtatPassager.depose
                            ? const Icon(Icons.check, size: 13, color: Colors.white)
                            : Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${acceptes[i].depart.libelle} → ${acceptes[i].arrivee.libelle}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Appeler',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _appeler(acceptes[i]),
                        icon: const Icon(Icons.call, size: 18, color: WigoCouleurs.bleu),
                      ),
                      _actionPassager(t, acceptes[i]),
                    ],
                  ),
              ],
              const SizedBox(height: 8),
              _boutonTrajet(t),
            ],
          ),
        ),
      ),
    );
  }

  /// Bouton qui fait passer [p] à l'étape suivante pendant le trajet.
  Widget _actionPassager(Trajet t, PassagerAccepte p) {
    if (!t.enCours || p.etat == EtatPassager.depose) {
      return const SizedBox.shrink();
    }
    final aBord = p.etat == EtatPassager.aBord;
    return FilledButton.tonal(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 30),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        visualDensity: VisualDensity.compact,
      ),
      onPressed: _vm.enTraitement
          ? null
          : () => _vm.changerEtatPassager(
                p,
                aBord ? EtatPassager.depose : EtatPassager.aBord,
              ),
      child: Text(
        aBord ? 'Déposé' : 'À bord',
        style: const TextStyle(fontSize: 12),
      ),
    );
  }

  /// Bouton principal du trajet [t] selon son statut.
  Widget _boutonTrajet(Trajet t) {
    if (t.termine) {
      return Row(
        children: [
          const Icon(Icons.check_circle, size: 16, color: WigoCouleurs.vert),
          const SizedBox(width: 6),
          Text(
            'Trajet terminé${t.finLe == null ? '' : ' à ${_hhmm(t.finLe!)}'}',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ],
      );
    }
    if (t.enCours) {
      return Row(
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
          Expanded(
            child: Text(
              _vm.suiviActif
                  ? 'En cours · position partagée'
                  : 'En cours · suivi GPS interrompu',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF15823F),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Navigation (Google Maps)',
            visualDensity: VisualDensity.compact,
            onPressed: _vm.ouvrirNavigation,
            icon: const Icon(Icons.navigation, color: WigoCouleurs.bleu),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              foregroundColor: const Color(0xFFC62B2B),
              side: const BorderSide(color: Color(0xFFE9B4B4)),
            ),
            onPressed: _vm.enTraitement ? null : _vm.terminerTrajet,
            child: const Text('Terminer'),
          ),
        ],
      );
    }
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: WigoCouleurs.vert,
          minimumSize: const Size.fromHeight(40),
        ),
        onPressed: _vm.enTraitement ? null : _vm.demarrerTrajet,
        icon: const Icon(Icons.play_arrow, size: 18),
        label: const Text('Démarrer le trajet'),
      ),
    );
  }

  /// Appelle le passager [p].
  ///
  /// TODO: ouvrir un lien `tel:` quand le numéro sera dans le modèle.
  void _appeler(PassagerAccepte p) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Appel du passager « ${p.depart.libelle} » — à venir')),
    );
  }
}

/// Pointe de la bulle, dirigée vers le marqueur.
/// Source : https://api.flutter.dev/flutter/rendering/CustomPainter-class.html
class _PointePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final chemin = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawShadow(chemin, Colors.black, 2, false);
    canvas.drawPath(chemin, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_PointePainter oldDelegate) => false;
}
