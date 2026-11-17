import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/lieu_repository.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/carte_wigo.dart';
import '../../core/widgets/champ_lieu.dart';
import '../view_models/publier_demande_view_model.dart';

/// Écran « Je cherche un trajet », centré sur la carte : le départ place un
/// marqueur et centre la carte, la destination affiche le tracé. Le
/// formulaire (partir à / arriver à, date, heure, personnes) reste en bas.
class PublierDemandeScreen extends StatefulWidget {
  const PublierDemandeScreen({super.key});

  @override
  State<PublierDemandeScreen> createState() => _PublierDemandeScreenState();
}

class _PublierDemandeScreenState extends State<PublierDemandeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _personnesCtrl = TextEditingController(text: '1');
  final _carteCtrl = MapController();

  late final PublierDemandeViewModel _viewModel;

  TypeHeure _typeHeure = TypeHeure.depart;
  DateTime? _date;
  TimeOfDay? _heure;

  /// Dernier cadrage appliqué : on ne recadre que si les points changent.
  String _dernierRecadrage = '';

  /// Crée le view model et recadre la carte à chaque changement.
  @override
  void initState() {
    super.initState();
    _viewModel = PublierDemandeViewModel(
      demandeRepository: context.read<DemandeRepository>(),
      lieuRepository: context.read<LieuRepository>(),
      itineraire: context.read<CalculItineraire>(),
    );
    _viewModel.addListener(_recadrer);
  }

  /// Libère les contrôleurs et le view model à la fermeture de l'écran.
  @override
  void dispose() {
    _viewModel.removeListener(_recadrer);
    _personnesCtrl.dispose();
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
        _carteCtrl.fitCamera(CameraFit.coordinates(
          coordinates: trace,
          padding: const EdgeInsets.fromLTRB(40, 180, 40, 240),
        ));
      } else if (dep != null && arr != null) {
        _carteCtrl.fitCamera(CameraFit.coordinates(
          coordinates: [dep, arr],
          padding: const EdgeInsets.fromLTRB(40, 180, 40, 240),
        ));
      } else if (dep != null) {
        _carteCtrl.move(dep, 14);
      } else if (arr != null) {
        _carteCtrl.move(arr, 14);
      }
    } catch (_) {
      // Carte pas encore prête.
    }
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

  /// Valide le formulaire, publie la demande puis revient à l'écran précédent.
  Future<void> _publier() async {
    if (!_formKey.currentState!.validate()) return;
    final depart = _viewModel.depart;
    final arrivee = _viewModel.arrivee;
    if (depart == null || arrivee == null) return;
    if (_date == null || _heure == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choisis la date et l’heure.')),
      );
      return;
    }
    // Date et heure fusionnées en un seul DateTime.
    final heureSouhaitee = DateTime(
      _date!.year,
      _date!.month,
      _date!.day,
      _heure!.hour,
      _heure!.minute,
    );
    final reussi = await _viewModel.publier(
      depart: depart,
      arrivee: arrivee,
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
    return Scaffold(
      appBar: AppBar(title: const Text('Je cherche un trajet')),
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
        color: WigoCouleurs.vert,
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

  /// Formulaire du bas : type d'heure, date, heure, personnes et bouton.
  Widget _formulaireBas() {
    final libelleHeure =
        _typeHeure == TypeHeure.depart ? 'Partir à' : 'Arriver à';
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
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<TypeHeure>(
                segments: const [
                  ButtonSegment(value: TypeHeure.depart, label: Text('Partir à')),
                  ButtonSegment(value: TypeHeure.arrivee, label: Text('Arriver à')),
                ],
                selected: {_typeHeure},
                onSelectionChanged: (choix) =>
                    setState(() => _typeHeure = choix.first),
              ),
              const SizedBox(height: 10),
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
                        _heure == null ? libelleHeure : _heure!.format(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 74,
                    child: TextFormField(
                      controller: _personnesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Pers.',
                        isDense: true,
                      ),
                      keyboardType: TextInputType.number,
                      validator: _validerPersonnes,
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
              FilledButton(
                onPressed: _viewModel.enCours ? null : _publier,
                child: _viewModel.enCours
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Voir les trajets compatibles'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
