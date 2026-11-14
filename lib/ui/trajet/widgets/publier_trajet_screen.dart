import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/lieu_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/models/lieu.dart';
import '../../core/widgets/champ_lieu.dart';
import '../view_models/publier_trajet_view_model.dart';

/// Écran de publication d'un trajet par un conducteur.
class PublierTrajetScreen extends StatefulWidget {
  const PublierTrajetScreen({super.key});

  @override
  State<PublierTrajetScreen> createState() => _PublierTrajetScreenState();
}

/// État de [PublierTrajetScreen] : lieux, date et heure choisis.
class _PublierTrajetScreenState extends State<PublierTrajetScreen> {
  /// Clé qui identifie le formulaire pour pouvoir le valider depuis le bouton.
  final _formKey = GlobalKey<FormState>();

  final _placesCtrl = TextEditingController(text: '3');

  /// View model qui publie le trajet et expose l'état (chargement, erreur).
  late final PublierTrajetViewModel _viewModel;

  /// Lieux choisis dans les suggestions, ou null tant qu'il n'y en a pas.
  Lieu? _depart;
  Lieu? _arrivee;

  /// Date choisie par le conducteur, ou null tant qu'il n'a rien choisi.
  DateTime? _date;

  /// Heure choisie par le conducteur, ou null tant qu'il n'a rien choisi.
  TimeOfDay? _heure;

  /// Crée le view model avec les repositories injectés.
  @override
  void initState() {
    super.initState();
    _viewModel = PublierTrajetViewModel(
      trajetRepository: context.read<TrajetRepository>(),
      lieuRepository: context.read<LieuRepository>(),
    );
  }

  /// Libère le contrôleur et le view model à la fermeture de l'écran.
  @override
  void dispose() {
    _placesCtrl.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  /// Vérifie que le nombre de places est un entier entre 1 et 8.
  String? _validerPlaces(String? valeur) {
    final n = int.tryParse(valeur ?? '');
    if (n == null || n < 1 || n > 8) return 'Entre 1 et 8';
    return null;
  }

  /// Ouvre le calendrier et mémorise la date choisie.
  Future<void> _choisirDate() async {
    FocusScope.of(context).unfocus();
    final choix = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    // L'écran a pu être fermé pendant l'attente du choix.
    if (!mounted) return;
    if (choix != null) setState(() => _date = choix);
  }

  /// Ouvre l'horloge et mémorise l'heure choisie.
  Future<void> _choisirHeure() async {
    FocusScope.of(context).unfocus();
    final choix = await showTimePicker(
      context: context,
      initialTime: _heure ?? TimeOfDay.now(),
    );
    if (!mounted) return;
    if (choix != null) setState(() => _heure = choix);
  }

  /// Valide le formulaire, publie le trajet puis revient à l'écran précédent.
  /// Valide le formulaire, publie le trajet puis revient à l'écran précédent.
  Future<void> _publier() async {
    // Les champs de lieu refusent la validation tant qu'aucune suggestion
    // n'est choisie : _depart et _arrivee ne sont donc pas nuls ici.
    if (!_formKey.currentState!.validate()) return;
    if (_date == null || _heure == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choisis la date et l’heure du départ.')),
      );
      return;
    }
    // Fusionne la date et l'heure en un seul DateTime.
    final dateHeure = DateTime(
      _date!.year,
      _date!.month,
      _date!.day,
      _heure!.hour,
      _heure!.minute,
    );
    // Un trajet ne peut pas partir dans le passé (cas de l'heure passée
    // choisie pour aujourd'hui, que le sélecteur d'heure ne bloque pas).
    if (dateHeure.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('L’heure de départ doit être dans le futur.'),
        ),
      );
      return;
    }
    final reussi = await _viewModel.publier(
      depart: _depart!,
      arrivee: _arrivee!,
      dateHeure: dateHeure,
      placesDisponibles: int.parse(_placesCtrl.text),
    );
    if (!mounted) return;
    if (reussi) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Trajet publié !')),
      );
      context.pop();
    }
  }

  /// Affiche le formulaire de publication.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Publier un trajet')),
      // Reconstruit le formulaire quand le view model appelle notifyListeners().
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ChampLieu(
                  label: 'Départ',
                  rechercher: _viewModel.rechercherLieux,
                  resoudre: _viewModel.choisirLieu,
                  onChanged: (lieu) => _depart = lieu,
                  lieuActuel: _viewModel.lieuActuel,
                  ouvrirParametres: _viewModel.ouvrirParametres,
                ),
                const SizedBox(height: 12),
                ChampLieu(
                  label: 'Destination',
                  rechercher: _viewModel.rechercherLieux,
                  resoudre: _viewModel.choisirLieu,
                  onChanged: (lieu) => _arrivee = lieu,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _choisirDate,
                        child: Text(
                          _date == null
                              ? 'Choisir la date'
                              : '${_date!.day}/${_date!.month}/${_date!.year}',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _choisirHeure,
                        child: Text(
                          _heure == null
                              ? 'Choisir l’heure'
                              : _heure!.format(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _placesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Places disponibles',
                  ),
                  keyboardType: TextInputType.number,
                  validator: _validerPlaces,
                ),
                if (_viewModel.erreur != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _viewModel.erreur!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  // Désactivé pendant la publication pour éviter un double envoi.
                  onPressed: _viewModel.enCours ? null : _publier,
                  child: _viewModel.enCours
                      ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Text('Publier'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}