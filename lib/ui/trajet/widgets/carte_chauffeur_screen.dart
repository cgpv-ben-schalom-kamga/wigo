import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../../domain/services/matching_service.dart';
import '../../core/themes/app_theme.dart';
import '../view_models/carte_chauffeur_view_model.dart';

/// Onglet Carte (vue chauffeur) : on choisit un trajet, la carte affiche sa
/// route et les passagers compatibles. Chaque passager a un marqueur coloré
/// selon le détour (vert/orange/rouge) et un itinéraire gris ; sélectionner
/// un passager allume son itinéraire dans sa couleur.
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

    // Ordre de dessin : route du chauffeur, itinéraires gris, puis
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
}
