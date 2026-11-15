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
import '../view_models/carte_passager_view_model.dart';

/// Carte du passager : on choisit une de ses demandes, la carte affiche les
/// trajets de conducteurs compatibles. Chaque trajet a un marqueur coloré
/// (détour) à son point de départ et un itinéraire gris ; le sélectionner
/// l'allume dans sa couleur. Un marqueur bleu marque le point de ramassage
/// du passager.
class CartePassagerScreen extends StatefulWidget {
  const CartePassagerScreen({super.key});

  @override
  State<CartePassagerScreen> createState() => _CartePassagerScreenState();
}

class _CartePassagerScreenState extends State<CartePassagerScreen> {
  late final CartePassagerViewModel _vm;

  static const _token = String.fromEnvironment('MAPBOX_TOKEN');
  static const _victoriaville = LatLng(46.0553, -71.9568);

  @override
  void initState() {
    super.initState();
    _vm = CartePassagerViewModel(
      demandeRepository: context.read<DemandeRepository>(),
      trajetRepository: context.read<TrajetRepository>(),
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
      appBar: AppBar(title: const Text('Trajets compatibles')),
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

  Widget _selecteur() {
    if (_vm.chargementDemandes) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: LinearProgressIndicator(),
      );
    }
    final ids = _vm.demandes.map((d) => d.id).toSet();
    final valeur = ids.contains(_vm.demandeChoisie?.id)
        ? _vm.demandeChoisie!.id
        : null;
    return Padding(
      padding: const EdgeInsets.all(12),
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
              ),
            ),
        ],
        onChanged: (id) {
          if (id == null) return;
          final d = _vm.demandes.firstWhere((d) => d.id == id);
          _vm.choisirDemande(d);
        },
      ),
    );
  }

  Widget _carte() {
    final sel = _vm.trajetSelectionne;
    final polylignes = <Polyline>[];
    Polyline? selectionnee;
    final marqueurs = <Marker>[];

    // Marqueur du point de ramassage du passager (sa demande).
    final dChoisie = _vm.demandeChoisie;
    if (dChoisie != null) {
      marqueurs.add(
        Marker(
          point: LatLng(dChoisie.depart.lat, dChoisie.depart.lng),
          width: 44,
          height: 44,
          child: const Icon(Icons.person_pin_circle, color: Colors.blue, size: 40),
        ),
      );
    }

    for (final tt in _vm.trajets) {
      final t = tt.correspondance.trajet;
      final estSel = t.id == sel;
      final couleur = _couleur(tt.correspondance.couleur);
      final ligne = Polyline(
        points: tt.trace,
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
          point: LatLng(t.depart.lat, t.depart.lng),
          width: 46,
          height: 46,
          child: GestureDetector(
            onTap: () => _vm.selectionnerTrajet(estSel ? null : t.id),
            child: Icon(
              Icons.directions_car,
              color: couleur,
              size: estSel ? 42 : 34,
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
        if (_vm.demandeChoisie == null && !_vm.chargementDemandes)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Choisis une demande pour voir les trajets compatibles.',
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
