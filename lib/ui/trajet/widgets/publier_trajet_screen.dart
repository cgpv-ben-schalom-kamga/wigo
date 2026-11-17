import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/lieu_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/carte_wigo.dart';
import '../../core/widgets/champ_lieu.dart';
import '../view_models/publier_trajet_view_model.dart';

/// Écran « Publier un trajet », centré sur la carte : le départ place un
/// marqueur et centre la carte, la destination affiche le tracé. Le
/// formulaire (date, heure, places) reste en bas.
class PublierTrajetScreen extends StatefulWidget {
  const PublierTrajetScreen({super.key});

  @override
  State<PublierTrajetScreen> createState() => _PublierTrajetScreenState();
}

class _PublierTrajetScreenState extends State<PublierTrajetScreen> {
  final _formKey = GlobalKey<FormState>();
  final _placesCtrl = TextEditingController(text: '3');
  final _carteCtrl = MapController();

  late final PublierTrajetViewModel _viewModel;

  DateTime? _date;
  TimeOfDay? _heure;

  /// Dernier cadrage appliqué : on ne recadre que si les points changent.
  String _dernierRecadrage = '';

  /// Crée le view model et recadre la carte à chaque changement.
  @override
  void initState() {
    super.initState();
    _viewModel = PublierTrajetViewModel(
      trajetRepository: context.read<TrajetRepository>(),
      lieuRepository: context.read<LieuRepository>(),
      itineraire: context.read<CalculItineraire>(),
    );
    _viewModel.addListener(_recadrer);
  }

  /// Libère les contrôleurs et le view model à la fermeture de l'écran.
  @override
  void dispose() {
    _viewModel.removeListener(_recadrer);
    _placesCtrl.dispose();
    _viewModel.dispose();
    _carteCtrl.dispose();
    super.dispose();
  }

  /// Cadre la caméra sur le tracé, ou centre sur le seul point connu.
  void _recadrer() {
    final dep = _viewModel.departPoint;
    final arr = _viewModel.arriveePoint;
    final trace = _viewModel.trace;
    final signature = '${dep?.latitude},${dep?.longitude}|'
        '${arr?.latitude},${arr?.longitude}|${trace.length}';
    if (signature == _dernierRecadrage) return;
    _dernierRecadrage = signature;
    try {
      if (trace.length >= 2) {
        _carteCtrl.fitCamera(
          CameraFit.coordinates(
            coordinates: trace,
            padding: const EdgeInsets.fromLTRB(40, 180, 40, 220),
          ),
        );
      } else if (dep != null && arr != null) {
        _carteCtrl.fitCamera(
          CameraFit.coordinates(
            coordinates: [dep, arr],
            padding: const EdgeInsets.fromLTRB(40, 180, 40, 220),
          ),
        );
      } else if (dep != null) {
        _carteCtrl.move(dep, 14);
      } else if (arr != null) {
        _carteCtrl.move(arr, 14);
      }
    } catch (_) {
      // Carte pas encore prête : le prochain changement recadrera.
    }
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
  Future<void> _publier() async {
    if (!_formKey.currentState!.validate()) return;
    final depart = _viewModel.depart;
    final arrivee = _viewModel.arrivee;
    if (depart == null || arrivee == null) return;
    if (_date == null || _heure == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choisis la date et l’heure du départ.')),
      );
      return;
    }
    // Date et heure fusionnées en un seul DateTime.
    final dateHeure = DateTime(
      _date!.year,
      _date!.month,
      _date!.day,
      _heure!.hour,
      _heure!.minute,
    );
    // Un trajet ne peut pas partir dans le passé.
    if (dateHeure.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('L’heure de départ doit être dans le futur.'),
        ),
      );
      return;
    }
    final reussi = await _viewModel.publier(
      depart: depart,
      arrivee: arrivee,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Publier un trajet')),
      body: Form(
        key: _formKey,
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) => Stack(
            children: [
              _carte(),
              _champsHaut(),
              _formulaireBas(),
            ],
          ),
        ),
      ),
    );
  }

  /// Carte avec le marqueur du départ, celui de l'arrivée et le tracé.
  Widget _carte() {
    final polylignes = <Polyline>[];
    if (_viewModel.trace.length >= 2) {
      polylignes.add(Polyline(
        points: _viewModel.trace,
        color: WigoCouleurs.bleu,
        strokeWidth: 5,
      ));
    }
    final marqueurs = <Marker>[];
    final dep = _viewModel.departPoint;
    final arr = _viewModel.arriveePoint;
    if (dep != null) marqueurs.add(MarqueursWigo.depart(dep));
    if (arr != null) marqueurs.add(MarqueursWigo.arrivee(arr));

    return Positioned.fill(
      child: CarteWigo(
        controller: _carteCtrl,
        polylignes: polylignes,
        marqueurs: marqueurs,
      ),
    );
  }

  /// Carte blanche en haut avec les deux champs d'adresse.
  Widget _champsHaut() {
    return Positioned(
      top: 8,
      left: 8,
      right: 8,
      child: Card(
        elevation: 5,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChampLieu(
                label: 'Départ',
                rechercher: _viewModel.rechercherLieux,
                resoudre: _viewModel.choisirLieu,
                onChanged: _viewModel.majDepart,
                lieuActuel: _viewModel.lieuActuel,
                ouvrirParametres: _viewModel.ouvrirParametres,
              ),
              const SizedBox(height: 8),
              ChampLieu(
                label: 'Destination',
                rechercher: _viewModel.rechercherLieux,
                resoudre: _viewModel.choisirLieu,
                onChanged: _viewModel.majArrivee,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Formulaire du bas : date, heure, places et bouton Publier.
  Widget _formulaireBas() {
    return Positioned(
      left: 8,
      right: 8,
      bottom: 8,
      child: Card(
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _choisirDate,
                      child: Text(
                        _date == null
                            ? 'Date'
                            : '${_date!.day}/${_date!.month}/${_date!.year}',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _choisirHeure,
                      child: Text(
                        _heure == null ? 'Heure' : _heure!.format(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 74,
                    child: TextFormField(
                      controller: _placesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Places',
                        isDense: true,
                      ),
                      keyboardType: TextInputType.number,
                      validator: _validerPlaces,
                    ),
                  ),
                ],
              ),
              if (_viewModel.erreur != null) ...[
                const SizedBox(height: 8),
                Text(
                  _viewModel.erreur!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _viewModel.enCours ? null : _publier,
                  child: _viewModel.enCours
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Publier le trajet'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
