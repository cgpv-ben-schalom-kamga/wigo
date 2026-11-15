import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/lieu_repository.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/models/lieu.dart';
import '../../core/widgets/champ_lieu.dart';
import '../view_models/publier_demande_view_model.dart';

/// Écran de demande d'un passager.
class PublierDemandeScreen extends StatefulWidget {
  const PublierDemandeScreen({super.key});

  @override
  State<PublierDemandeScreen> createState() => _PublierDemandeScreenState();
}

/// État de [PublierDemandeScreen] : lieux, type d'heure, date, heure, personnes.
class _PublierDemandeScreenState extends State<PublierDemandeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _personnesCtrl = TextEditingController(text: '1');

  late final PublierDemandeViewModel _viewModel;

  /// Lieux choisis dans les suggestions, ou null tant qu'il n'y en a pas.
  Lieu? _depart;
  Lieu? _arrivee;

  /// Le passager vise une heure de départ ou une heure d'arrivée.
  TypeHeure _typeHeure = TypeHeure.depart;

  DateTime? _date;
  TimeOfDay? _heure;

  @override
  void initState() {
    super.initState();
    _viewModel = PublierDemandeViewModel(
      demandeRepository: context.read<DemandeRepository>(),
      lieuRepository: context.read<LieuRepository>(),
    );
  }

  @override
  void dispose() {
    _personnesCtrl.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  /// Vérifie que le nombre de personnes est un entier entre 1 et le maximum.
  String? _validerPersonnes(String? valeur) {
    final n = int.tryParse(valeur ?? '');
    if (n == null || n < 1 || n > PublierDemandeViewModel.maxPersonnes) {
      return 'Entre 1 et ${PublierDemandeViewModel.maxPersonnes}';
    }
    return null;
  }

  /// Ouvre le calendrier et mémorise la date choisie.
  Future<void> _choisirDate() async {
    FocusScope.of(context).unfocus(); // évite que les suggestions se rouvrent
    final choix = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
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

  /// Valide le formulaire, publie la demande puis revient à l'accueil.
  Future<void> _publier() async {
    // Les champs de lieu refusent la validation tant qu'aucune suggestion
    // n'est choisie : _depart et _arrivee ne sont donc pas nuls ici.
    if (!_formKey.currentState!.validate()) return;
    if (_date == null || _heure == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choisis la date et l’heure.')),
      );
      return;
    }
    final heureSouhaitee = DateTime(
      _date!.year,
      _date!.month,
      _date!.day,
      _heure!.hour,
      _heure!.minute,
    );
    final reussi = await _viewModel.publier(
      depart: _depart!,
      arrivee: _arrivee!,
      typeHeure: _typeHeure,
      heureSouhaitee: heureSouhaitee,
      nbPersonnes: int.parse(_personnesCtrl.text),
    );
    if (!mounted) return;
    if (reussi) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demande publiée !')),
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final libelleHeure = _typeHeure == TypeHeure.depart
        ? 'Heure de départ'
        : 'Heure d’arrivée';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Je cherche un trajet'),
        actions: [
          IconButton(
            tooltip: 'Trajets compatibles sur la carte',
            icon: const Icon(Icons.map),
            onPressed: () => context.push('/demande/carte'),
          ),
        ],
      ),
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
                const SizedBox(height: 16),
                SegmentedButton<TypeHeure>(
                  segments: const [
                    ButtonSegment(
                      value: TypeHeure.depart,
                      label: Text('Partir à'),
                    ),
                    ButtonSegment(
                      value: TypeHeure.arrivee,
                      label: Text('Arriver à'),
                    ),
                  ],
                  selected: {_typeHeure},
                  onSelectionChanged: (choix) =>
                      setState(() => _typeHeure = choix.first),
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
                              ? libelleHeure
                              : _heure!.format(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _personnesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de personnes',
                  ),
                  keyboardType: TextInputType.number,
                  validator: _validerPersonnes,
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
                  onPressed: _viewModel.enCours ? null : _publier,
                  child: _viewModel.enCours
                      ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Text('Publier la demande'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}