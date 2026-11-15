import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/trajet.dart';
import '../view_models/liste_trajets_view_model.dart';

/// Écran qui affiche les trajets publiés, mis à jour en temps réel.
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
    );
  }

  /// Libère le view model, ce qui annule l'écoute de Firebase.
  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// Formate une date et une heure, par exemple « 5/11/2026 à 08:30 ».
  String _formater(DateTime d) {
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '${d.day}/${d.month}/${d.year} à $h:$m';
  }

  /// Affiche la liste, un message de chargement, d'erreur ou de liste vide.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trajets disponibles')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/trajets/publier'),
        icon: const Icon(Icons.add),
        label: const Text('Publier'),
      ),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          if (_viewModel.chargement) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_viewModel.erreur != null) {
            return Center(child: Text(_viewModel.erreur!));
          }
          if (_viewModel.trajets.isEmpty) {
            return const Center(child: Text('Aucun trajet pour le moment.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _viewModel.trajets.length,
            itemBuilder: (context, index) {
              final Trajet t = _viewModel.trajets[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.directions_car),
                  title: Text('${t.depart.libelle} → ${t.arrivee.libelle}'),
                  subtitle: Text(_formater(t.dateHeure)),
                  trailing: Text('${t.placesDisponibles} places'),
                  // Ouvre les passagers compatibles avec ce trajet.
                  onTap: () => context.push('/trajets/correspondances', extra: t),
                ),
              );
            },
          );
        },
      ),
    );
  }
}