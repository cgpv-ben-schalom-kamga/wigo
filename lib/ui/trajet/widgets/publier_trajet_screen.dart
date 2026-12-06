import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/lieu_repository.dart';
import '../../../data/repositories/trajet_repository.dart';
import '../../../data/services/identite_service.dart';
import '../../../domain/models/trajet.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/carte_wigo.dart';
import '../../core/widgets/champ_lieu.dart';
import '../view_models/publier_trajet_view_model.dart';

/// Écran de publication d'un trajet, ou de modification si [trajet] est
/// fourni.
class PublierTrajetScreen extends StatefulWidget {
  const PublierTrajetScreen({super.key, this.trajet});

  /// Trajet à modifier, ou null pour en publier un nouveau.
  final Trajet? trajet;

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

  /// Points du dernier cadrage, pour ne recadrer que s'ils changent.
  String _dernierRecadrage = '';

  /// Taille de la zone de carte au dernier affichage.
  Size? _tailleCarte;

  /// Clés des cartes du haut et du bas, pour mesurer ce qu'elles cachent.
  final _cleHaut = GlobalKey();
  final _cleBas = GlobalKey();

  @override
  void initState() {
    super.initState();
    _viewModel = PublierTrajetViewModel(
      trajetRepository: context.read<TrajetRepository>(),
      lieuRepository: context.read<LieuRepository>(),
      itineraire: context.read<CalculItineraire>(),
      identite: context.read<IdentiteService>(),
      aModifier: widget.trajet,
    );
    _viewModel.addListener(_recadrer);
    final t = widget.trajet;
    if (t != null) {
      _date = t.dateHeure;
      _heure = TimeOfDay.fromDateTime(t.dateHeure);
      _placesCtrl.text = '${t.placesDisponibles}';
    }
  }

  @override
  void dispose() {
    _viewModel.removeListener(_recadrer);
    _placesCtrl.dispose();
    _viewModel.dispose();
    _carteCtrl.dispose();
    super.dispose();
  }

  /// Cadre la caméra sur le tracé, ou sur le seul point connu.
  ///
  /// Avec [force], recadre même si les points n'ont pas changé (par exemple
  /// quand le clavier se ferme).
  void _recadrer({bool force = false}) {
    final dep = _viewModel.departPoint;
    final arr = _viewModel.arriveePoint;
    final trace = _viewModel.trace;
    final signature = '${dep?.latitude},${dep?.longitude}|'
        '${arr?.latitude},${arr?.longitude}|${trace.length}';
    if (!force && signature == _dernierRecadrage) return;
    _dernierRecadrage = signature;
    try {
      if (trace.length >= 2) {
        _carteCtrl.fitCamera(
          CameraFit.coordinates(
            coordinates: trace,
            padding: _marges(),
          ),
        );
      } else if (dep != null && arr != null) {
        _carteCtrl.fitCamera(
          CameraFit.coordinates(
            coordinates: [dep, arr],
            padding: _marges(),
          ),
        );
      } else if (dep != null) {
        _carteCtrl.move(dep, 14);
      } else if (arr != null) {
        _carteCtrl.move(arr, 14);
      }
    } catch (_) {
      // Carte pas encore prête ; le prochain changement recadrera.
    }
  }

  /// Recadre la carte quand sa zone change de taille, par exemple à
  /// l'ouverture ou à la fermeture du clavier.
  void _surTailleCarte(Size taille) {
    if (taille == _tailleCarte) return;
    _tailleCarte = taille;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _recadrer(force: true);
    });
  }

  /// Marges qui gardent le tracé visible entre les cartes du haut et du bas.
  EdgeInsets _marges() {
    double hauteur(GlobalKey cle) {
      final boite = cle.currentContext?.findRenderObject() as RenderBox?;
      return boite != null && boite.hasSize ? boite.size.height : 0;
    }

    return EdgeInsets.fromLTRB(
      40,
      hauteur(_cleHaut) + 40,
      40,
      hauteur(_cleBas) + 40,
    );
  }

  /// Message d'erreur si [valeur] n'est pas un nombre de places valide.
  ///
  /// Zéro est permis quand le trajet a déjà des passagers.
  String? _validerPlaces(String? valeur) {
    final min = (widget.trajet?.passagersAcceptes.isNotEmpty ?? false) ? 0 : 1;
    final n = int.tryParse(valeur ?? '');
    if (n == null || n < min || n > 8) return 'Entre $min et 8';
    return null;
  }

  /// Demande la date du trajet.
  Future<void> _choisirDate() async {
    FocusScope.of(context).unfocus();
    final maintenant = DateTime.now();
    final date = _date;
    final choix = await showDatePicker(
      context: context,
      initialDate: date != null && date.isAfter(maintenant) ? date : maintenant,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (!mounted) return;
    if (choix != null) setState(() => _date = choix);
  }

  /// Demande l'heure du trajet.
  Future<void> _choisirHeure() async {
    FocusScope.of(context).unfocus();
    final choix = await showTimePicker(
      context: context,
      initialTime: _heure ?? TimeOfDay.now(),
    );
    if (!mounted) return;
    if (choix != null) setState(() => _heure = choix);
  }

  /// Enregistre le trajet si le formulaire est valide, puis ferme l'écran.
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
    final dateHeure = DateTime(
      _date!.year,
      _date!.month,
      _date!.day,
      _heure!.hour,
      _heure!.minute,
    );
    // Une heure passée reste permise si elle n'a pas changé à la modification.
    if (dateHeure.isBefore(DateTime.now()) &&
        dateHeure != widget.trajet?.dateHeure) {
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
        SnackBar(
          content: Text(
            _viewModel.estModification ? 'Trajet modifié.' : 'Trajet publié !',
          ),
        ),
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.trajet == null ? 'Publier un trajet' : 'Modifier le trajet',
        ),
      ),
      body: Form(
        key: _formKey,
        child: LayoutBuilder(
          builder: (context, contraintes) {
            _surTailleCarte(contraintes.biggest);
            return ListenableBuilder(
              listenable: _viewModel,
              builder: (context, _) => Stack(
                children: [
                  _carte(),
                  _champsHaut(),
                  _formulaireBas(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Carte avec le départ, la destination et le tracé.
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

  /// Champs d'adresse en haut de l'écran.
  Widget _champsHaut() {
    return Positioned(
      top: 8,
      left: 8,
      right: 8,
      child: Card(
        key: _cleHaut,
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
                lieuInitial: widget.trajet?.depart,
                actif: _viewModel.itineraireModifiable,
              ),
              const SizedBox(height: 8),
              ChampLieu(
                label: 'Destination',
                rechercher: _viewModel.rechercherLieux,
                resoudre: _viewModel.choisirLieu,
                onChanged: _viewModel.majArrivee,
                lieuInitial: widget.trajet?.arrivee,
                actif: _viewModel.itineraireModifiable,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Formulaire du bas : date, heure, places et publication.
  Widget _formulaireBas() {
    return Positioned(
      left: 8,
      right: 8,
      bottom: 8,
      child: Card(
        key: _cleBas,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_viewModel.itineraireModifiable) ...[
                const Text(
                  'Des passagers sont acceptés : seules les places sont modifiables.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF8A5212)),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _viewModel.itineraireModifiable ? _choisirDate : null,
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
                      onPressed:
                          _viewModel.itineraireModifiable ? _choisirHeure : null,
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
                      : Text(
                          _viewModel.estModification
                              ? 'Enregistrer'
                              : 'Publier le trajet',
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
