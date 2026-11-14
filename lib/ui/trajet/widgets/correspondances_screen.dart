import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/matching_service.dart';
import '../../core/themes/app_theme.dart';
import '../view_models/correspondances_view_model.dart';

/// Écran du conducteur : les demandes de passagers compatibles avec un de
/// ses trajets, classées de la meilleure à la moins bonne, avec le code
/// couleur du détour (vert 0-5 min, orange 6-10, rouge au-delà).
class CorrespondancesScreen extends StatefulWidget {
  const CorrespondancesScreen({super.key, required this.trajet});

  final Trajet trajet;

  @override
  State<CorrespondancesScreen> createState() => _CorrespondancesScreenState();
}

class _CorrespondancesScreenState extends State<CorrespondancesScreen> {
  late final CorrespondancesViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = CorrespondancesViewModel(
      trajet: widget.trajet,
      demandeRepository: context.read<DemandeRepository>(),
      matchingService: context.read<MatchingService>(),
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// « 08:05 ».
  String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  Color _couleur(CouleurDetour c) => switch (c) {
    CouleurDetour.vert => WigoCouleurs.vert,
    CouleurDetour.orange => WigoCouleurs.orange,
    CouleurDetour.rouge => Colors.red,
  };

  Widget _pastille(Color couleur, {double taille = 14}) => Container(
    width: taille,
    height: taille,
    decoration: BoxDecoration(color: couleur, shape: BoxShape.circle),
  );

  /// Rappel du trajet en tête de liste.
  Widget _enTete(Trajet t) => Card(
    color: WigoCouleurs.marine,
    child: ListTile(
      leading: const Icon(Icons.directions_car, color: Colors.white),
      title: Text(
        '${t.depart.libelle} → ${t.arrivee.libelle}',
        style: const TextStyle(color: Colors.white),
      ),
      subtitle: Text(
        'Départ à ${_hhmm(t.dateHeure)} · ${t.placesDisponibles} places',
        style: const TextStyle(color: Colors.white70),
      ),
    ),
  );

  /// Légende du code couleur.
  Widget _legende() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Wrap(
      spacing: 16,
      runSpacing: 4,
      children: [
        _itemLegende(WigoCouleurs.vert, 'détour ≤ 5 min'),
        _itemLegende(WigoCouleurs.orange, '6 à 10 min'),
        _itemLegende(Colors.red, '> 10 min'),
      ],
    ),
  );

  Widget _itemLegende(Color c, String texte) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _pastille(c, taille: 10),
      const SizedBox(width: 6),
      Text(texte, style: Theme.of(context).textTheme.bodySmall),
    ],
  );

  Widget _carte(Correspondance c) {
    final d = c.demande;
    return Card(
      child: ListTile(
        leading: _pastille(_couleur(c.couleur)),
        title: Text('${d.depart.libelle} → ${d.arrivee.libelle}'),
        subtitle: Text(
          'Ramassage ~${_hhmm(c.ramassageEstime)} · '
          'Détour +${c.detourMin} min · Écart ${c.ecartMin} min',
        ),
        trailing: Text('${d.nbPersonnes} pers.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Passagers compatibles')),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          final Widget contenu;
          if (_viewModel.chargement) {
            contenu = const Center(child: CircularProgressIndicator());
          } else if (_viewModel.erreur != null) {
            contenu = Center(child: Text(_viewModel.erreur!));
          } else if (_viewModel.correspondances.isEmpty) {
            contenu = const Center(
              child: Text('Aucune demande compatible pour le moment.'),
            );
          } else {
            contenu = ListView(
              children: [
                for (final c in _viewModel.correspondances) _carte(c),
              ],
            );
          }
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _enTete(_viewModel.trajet),
                _legende(),
                Expanded(child: contenu),
              ],
            ),
          );
        },
      ),
    );
  }
}
