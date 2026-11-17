import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/correspondance.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/matching_service.dart';
import '../../core/themes/app_theme.dart';
import '../view_models/correspondances_view_model.dart';

/// Passagers compatibles avec un trajet, du meilleur au moins bon, avec la
/// couleur du détour et un bouton Accepter.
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
      trajetRepository: context.read<TrajetRepository>(),
      matchingService: context.read<MatchingService>(),
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// Heure au format « 08:05 ».
  String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// Couleur d'affichage d'un détour.
  Color _couleur(CouleurDetour c) => switch (c) {
    CouleurDetour.vert => WigoCouleurs.vert,
    CouleurDetour.orange => WigoCouleurs.orange,
    CouleurDetour.rouge => const Color(0xFFE23B3B),
  };

  /// Petit rond de couleur.
  Widget _pastille(Color couleur, {double taille = 10}) => Container(
    width: taille,
    height: taille,
    decoration: BoxDecoration(color: couleur, shape: BoxShape.circle),
  );

  /// Rappel du trajet en tête de liste (carte marine).
  Widget _enTete(Trajet t) {
    final acceptes = t.passagersAcceptes.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: WigoCouleurs.marine,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'TON TRAJET',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF7FB0DE),
              letterSpacing: .6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${t.depart.libelle} → ${t.arrivee.libelle}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Départ ${_hhmm(t.dateHeure)} · ${t.placesDisponibles} place(s)'
            '${acceptes > 0 ? ' · $acceptes accepté(s)' : ''}',
            style: const TextStyle(
              color: Color(0xFFAFCBE8),
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  /// Légende des trois couleurs de détour.
  Widget _legende() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
    child: Row(
      children: [
        _itemLegende(WigoCouleurs.vert, '≤ 5 min'),
        const SizedBox(width: 16),
        _itemLegende(WigoCouleurs.orange, '6–10 min'),
        const SizedBox(width: 16),
        _itemLegende(const Color(0xFFE23B3B), '> 10 min'),
      ],
    ),
  );

  /// Un élément de la légende.
  Widget _itemLegende(Color c, String texte) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _pastille(c),
      const SizedBox(width: 6),
      Text(
        texte,
        style: const TextStyle(
          fontSize: 11.5,
          color: Color(0xFF64748B),
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

  /// Carte d'un passager compatible avec son bouton Accepter.
  Widget _carte(Correspondance c) {
    final d = c.demande;
    final couleur = _couleur(c.couleur);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.fromLTRB(0, 14, 14, 14),
      child: Row(
        children: [
          // Bande colorée à gauche (couleur du détour).
          Container(width: 4, height: 56, color: couleur),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${d.depart.libelle} → ${d.arrivee.libelle}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                    children: [
                      TextSpan(text: 'Ramassage ~${_hhmm(c.ramassageEstime)} · détour '),
                      TextSpan(
                        text: '+${c.detourMin} min',
                        style: TextStyle(color: couleur, fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: ' · écart ${c.ecartMin} min · ${d.nbPersonnes} pers.'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            onPressed: _viewModel.enTraitement ? null : () => _viewModel.accepter(c),
            child: const Text('Accepter'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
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
              padding: EdgeInsets.zero,
              children: [
                for (final c in _viewModel.correspondances) _carte(c),
              ],
            );
          }
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _enTete(_viewModel.trajet),
                _legende(),
                if (_viewModel.enTraitement)
                  const LinearProgressIndicator(minHeight: 2),
                Expanded(child: contenu),
              ],
            ),
          );
        },
      ),
    );
  }
}
