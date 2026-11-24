import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/trajet_repository.dart';
import '../../../data/services/identite_service.dart';
import '../../../domain/models/trajet.dart';
import '../../core/themes/app_theme.dart';
import '../view_models/liste_trajets_view_model.dart';

/// Onglet Trajets (maquette) : liste des trajets publiés, mise à jour en
/// temps réel. Toucher un trajet ouvre ses passagers compatibles ; le menu ⋮
/// permet de modifier ou supprimer ses propres trajets pas encore démarrés.
class ListeTrajetsScreen extends StatefulWidget {
  const ListeTrajetsScreen({super.key});

  @override
  State<ListeTrajetsScreen> createState() => _ListeTrajetsScreenState();
}

class _ListeTrajetsScreenState extends State<ListeTrajetsScreen> {
  late final ListeTrajetsViewModel _viewModel;

  /// Crée le view model avec le repository injecté.
  @override
  void initState() {
    super.initState();
    _viewModel = ListeTrajetsViewModel(
      trajetRepository: context.read<TrajetRepository>(),
      identite: context.read<IdentiteService>(),
    );
  }

  /// Libère le view model, ce qui annule l'écoute de Firebase.
  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// Date lisible : « Aujourd'hui · 08:30 », « Demain · … » ou « 5/11/2026 · … ».
  String _quand(DateTime d) {
    final now = DateTime.now();
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    final memeJour =
        d.year == now.year && d.month == now.month && d.day == now.day;
    final demain = now.add(const Duration(days: 1));
    final estDemain =
        d.year == demain.year && d.month == demain.month && d.day == demain.day;
    final jour = memeJour
        ? 'Aujourd\'hui'
        : estDemain
            ? 'Demain'
            : '${d.day}/${d.month}/${d.year}';
    return '$jour · $h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: WigoCouleurs.bleu,
        foregroundColor: Colors.white,
        onPressed: () => context.push('/trajets/publier'),
        icon: const Icon(Icons.add),
        label: const Text('Publier'),
      ),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => Column(
          children: [
            _entete(context),
            Expanded(child: _contenu()),
          ],
        ),
      ),
    );
  }

  /// En-tête marine avec le nombre de trajets publiés.
  Widget _entete(BuildContext context) {
    final haut = MediaQuery.of(context).padding.top;
    final n = _viewModel.trajets.length;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(22, haut + 12, 22, 18),
      decoration: const BoxDecoration(
        color: WigoCouleurs.marine,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Trajets disponibles',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            _viewModel.chargement
                ? 'Chargement…'
                : '$n trajet${n > 1 ? 's' : ''} publié${n > 1 ? 's' : ''}',
            style: const TextStyle(
              color: Color(0xFFAFCBE8),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  /// Liste des trajets, ou message de chargement, d'erreur ou de liste vide.
  Widget _contenu() {
    if (_viewModel.chargement) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_viewModel.erreur != null) {
      return Center(child: Text(_viewModel.erreur!));
    }
    if (_viewModel.trajets.isEmpty) {
      return const Center(child: Text('Aucun trajet pour le moment.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 96),
      itemCount: _viewModel.trajets.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, i) => _carteTrajet(_viewModel.trajets[i]),
    );
  }

  /// Carte d'un trajet : départ → arrivée, date, passagers acceptés, places.
  Widget _carteTrajet(Trajet t) {
    final acceptes = t.passagersAcceptes.length;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      elevation: 2,
      shadowColor: Colors.black12,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push('/trajets/correspondances', extra: t),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _frise(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.depart.libelle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          t.arrivee.libelle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_viewModel.gerable(t))
                    _menuTrajet(t)
                  else
                    const Padding(
                      padding: EdgeInsets.only(top: 14),
                      child: Icon(Icons.chevron_right, color: Color(0xFF9AA6B6)),
                    ),
                ],
              ),
              const SizedBox(height: 13),
              const Divider(height: 1, color: Color(0xFFEEF1F6)),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.schedule, size: 16, color: Color(0xFF64748B)),
                  const SizedBox(width: 8),
                  Text(
                    _quand(t.dateHeure),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (acceptes > 0) ...[
                    const SizedBox(width: 10),
                    Icon(Icons.people_alt_outlined, size: 15, color: Colors.grey.shade600),
                    const SizedBox(width: 4),
                    Text(
                      '$acceptes',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F0FB),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${t.placesDisponibles} place${t.placesDisponibles > 1 ? 's' : ''}',
                      style: const TextStyle(
                        color: WigoCouleurs.bleu,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Menu ⋮ d'un de ses trajets : Modifier ou Supprimer.
  Widget _menuTrajet(Trajet t) => PopupMenuButton<String>(
    tooltip: 'Gérer le trajet',
    icon: const Icon(Icons.more_vert, color: Color(0xFF64748B)),
    enabled: !_viewModel.enTraitement,
    onSelected: (choix) {
      if (choix == 'modifier') {
        context.push('/trajets/publier', extra: t);
      } else {
        _confirmerSuppression(t);
      }
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'modifier', child: Text('Modifier')),
      PopupMenuItem(value: 'supprimer', child: Text('Supprimer')),
    ],
  );

  /// Demande confirmation, puis supprime le trajet.
  /// Cahier : les opérations critiques demandent toujours une confirmation.
  Future<void> _confirmerSuppression(Trajet t) async {
    final n = t.passagersAcceptes.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce trajet ?'),
        content: Text(
          n == 0
              ? 'Cette action est définitive.'
              : 'Cette action est définitive. $n passager${n > 1 ? 's' : ''} '
                  'accepté${n > 1 ? 's' : ''} redeviendr${n > 1 ? 'ont' : 'a'} '
                  'disponible${n > 1 ? 's' : ''} pour un autre chauffeur.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC62B2B),
              minimumSize: const Size(0, 40),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final erreur = await _viewModel.supprimer(t);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(erreur ?? 'Trajet supprimé.')),
    );
  }

  /// Frise verticale : anneau vert (départ), pointillés, goutte marine (arrivée).
  Widget _frise() => Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Column(
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: WigoCouleurs.vert, width: 3),
          ),
        ),
        Container(
          width: 2,
          height: 26,
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, .5, .5, 1],
              colors: [Color(0xFFC7D0DC), Color(0xFFC7D0DC), Colors.transparent, Colors.transparent],
              tileMode: TileMode.repeated,
            ),
          ),
        ),
        const Icon(Icons.location_on, size: 16, color: WigoCouleurs.marine),
      ],
    ),
  );
}
