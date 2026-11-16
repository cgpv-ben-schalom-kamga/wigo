import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../../domain/services/matching_service.dart';
import '../../core/themes/app_theme.dart';
import '../view_models/carte_chauffeur_view_model.dart';

/// Onglet Carte (vue chauffeur) : on choisit un trajet, la carte affiche son
/// itinéraire principal (via les passagers acceptés) et les passagers encore
/// compatibles. Sélectionner un passager allume son itinéraire et ouvre une
/// fiche « Accepter ». Accepter recalcule l'itinéraire et l'heure d'arrivée.
class CarteChauffeurScreen extends StatefulWidget {
  const CarteChauffeurScreen({super.key});

  @override
  State<CarteChauffeurScreen> createState() => _CarteChauffeurScreenState();
}

class _CarteChauffeurScreenState extends State<CarteChauffeurScreen> {
  late final CarteChauffeurViewModel _vm;

  static const _token = String.fromEnvironment('MAPBOX_TOKEN');
  static const _victoriaville = LatLng(46.0553, -71.9568);

  @override
  void initState() {
    super.initState();
    _vm = CarteChauffeurViewModel(
      trajetRepository: context.read<TrajetRepository>(),
      demandeRepository: context.read<DemandeRepository>(),
      matchingService: context.read<MatchingService>(),
      itineraire: context.read<CalculItineraire>(),
    );
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Color _couleur(CouleurDetour c) => switch (c) {
    CouleurDetour.vert => WigoCouleurs.vert,
    CouleurDetour.orange => WigoCouleurs.orange,
    CouleurDetour.rouge => Colors.red,
  };

  String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String _duree(int sec) {
    final min = (sec / 60).round();
    final h = min ~/ 60;
    final r = min % 60;
    return h > 0 ? '${h}h ${r.toString().padLeft(2, '0')}' : '$r min';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Carte')),
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => Column(
          children: [
            _selecteur(),
            Expanded(child: _carte()),
          ],
        ),
      ),
    );
  }

  /// Menu déroulant des trajets (clé = id, pour rester valide quand la liste
  /// se rafraîchit).
  Widget _selecteur() {
    if (_vm.chargementTrajets) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: LinearProgressIndicator(),
      );
    }
    final ids = _vm.trajets.map((t) => t.id).toSet();
    final valeur = ids.contains(_vm.trajetChoisi?.id)
        ? _vm.trajetChoisi!.id
        : null;
    return Padding(
      padding: const EdgeInsets.all(12),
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
              ),
            ),
        ],
        onChanged: (id) {
          if (id == null) return;
          final t = _vm.trajets.firstWhere((t) => t.id == id);
          _vm.choisirTrajet(t);
        },
      ),
    );
  }

  Widget _carte() {
    final sel = _vm.demandeSelectionnee;

    // Ordre de dessin : itinéraire principal, itinéraires gris, puis
    // l'itinéraire sélectionné au-dessus (en couleur).
    final polylignes = <Polyline>[];
    if (_vm.routeBase.isNotEmpty) {
      polylignes.add(
        Polyline(points: _vm.routeBase, color: WigoCouleurs.bleu, strokeWidth: 4),
      );
    }
    Polyline? selectionnee;
    final marqueurs = <Marker>[];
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
      } else {
        polylignes.add(ligne);
      }
      marqueurs.add(
        Marker(
          point: LatLng(d.depart.lat, d.depart.lng),
          width: 46,
          height: 46,
          child: GestureDetector(
            onTap: () => _vm.selectionnerDemande(estSel ? null : d.id),
            child: Icon(
              Icons.location_on,
              color: couleur,
              size: estSel ? 46 : 36,
            ),
          ),
        ),
      );
    }
    if (selectionnee != null) polylignes.add(selectionnee);

    // Marqueurs des ramassages déjà acceptés (bleu marine, numérotés).
    final acceptes = _vm.passagersAcceptes;
    for (var i = 0; i < acceptes.length; i++) {
      final p = acceptes[i];
      marqueurs.add(
        Marker(
          point: LatLng(p.depart.lat, p.depart.lng),
          width: 30,
          height: 30,
          child: Container(
            decoration: const BoxDecoration(
              color: WigoCouleurs.marine,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '${i + 1}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      );
    }

    return Stack(
      children: [
        FlutterMap(
          options: const MapOptions(
            initialCenter: _victoriaville,
            initialZoom: 11,
          ),
          children: [
            TileLayer(
              urlTemplate:
                  'https://api.mapbox.com/styles/v1/mapbox/streets-v12/tiles/256/{z}/{x}/{y}?access_token=$_token',
              userAgentPackageName: 'com.wigo.wigo',
            ),
            PolylineLayer(polylines: polylignes),
            MarkerLayer(markers: marqueurs),
          ],
        ),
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
        _ficheSelection(),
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
    );
  }

  /// Bandeau du haut : heure d'arrivée estimée, durée, places restantes et
  /// passagers déjà acceptés (chacun avec un bouton Appeler).
  Widget _bandeauInfo() {
    final t = _vm.trajetChoisi!;
    final arrivee = _vm.arriveeEstimee;
    final acceptes = _vm.passagersAcceptes;
    return Positioned(
      top: 8,
      left: 8,
      right: 8,
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.route, size: 18, color: WigoCouleurs.marine),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      arrivee == null
                          ? 'Itinéraire en calcul…'
                          : 'Arrivée ~${_hhmm(arrivee)} · ${_duree(_vm.dureeTotaleSec)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: WigoCouleurs.bleu.withValues(alpha: 0.12),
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
                const Divider(height: 18),
                for (var i = 0; i < acceptes.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 11,
                          backgroundColor: WigoCouleurs.marine,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${acceptes[i].depart.libelle} → ${acceptes[i].arrivee.libelle}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _appeler(acceptes[i]),
                          icon: const Icon(Icons.call, size: 16),
                          label: const Text('Appeler'),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Fiche flottante du passager sélectionné, avec le bouton Accepter.
  Widget _ficheSelection() {
    final sel = _vm.demandeSelectionnee;
    if (sel == null) return const SizedBox.shrink();
    CorrespondanceTracee? ct;
    for (final c in _vm.correspondances) {
      if (c.correspondance.demande.id == sel) {
        ct = c;
        break;
      }
    }
    if (ct == null) return const SizedBox.shrink();
    final c = ct.correspondance;
    final d = c.demande;
    final couleur = _couleur(c.couleur);

    return Positioned(
      left: 8,
      right: 8,
      bottom: 8,
      child: Card(
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(
                    color: couleur, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${d.depart.libelle} → ${d.arrivee.libelle}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '+${c.detourMin} min',
                    style: TextStyle(color: couleur, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Ramassage ~${_hhmm(c.ramassageEstime)} · écart ${c.ecartMin} min · ${d.nbPersonnes} pers.',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _vm.enTraitement
                      ? null
                      : () => _vm.accepterDemande(c),
                  child: _vm.enTraitement
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Accepter ce passager'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _appeler(PassagerAccepte p) {
    // Première implémentation : le numéro du passager n'est pas encore stocké.
    // Brancher url_launcher (tel:) quand le téléphone sera au modèle.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Appel du passager « ${p.depart.libelle} » — à venir')),
    );
  }
}
