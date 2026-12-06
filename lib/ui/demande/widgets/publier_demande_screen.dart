import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/demande_repository.dart';
import '../../../data/repositories/lieu_repository.dart';
import '../../../data/services/identite_service.dart';
import '../../../domain/models/demande.dart';
import '../../../domain/services/calcul_itineraire.dart';
import '../../core/themes/app_theme.dart';
import '../../core/widgets/carte_wigo.dart';
import '../../core/widgets/champ_lieu.dart';
import '../view_models/publier_demande_view_model.dart';

/// Écran de publication d'une demande de trajet.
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
    _viewModel = PublierDemandeViewModel(
      demandeRepository: context.read<DemandeRepository>(),
      lieuRepository: context.read<LieuRepository>(),
      itineraire: context.read<CalculItineraire>(),
      identite: context.read<IdentiteService>(),
    );
    _viewModel.addListener(_recadrer);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_recadrer);
    _personnesCtrl.dispose();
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
        _carteCtrl.fitCamera(CameraFit.coordinates(
          coordinates: trace,
          padding: _marges(),
        ));
      } else if (dep != null && arr != null) {
        _carteCtrl.fitCamera(CameraFit.coordinates(
          coordinates: [dep, arr],
          padding: _marges(),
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

  /// Message d'erreur si [valeur] n'est pas un nombre de personnes valide.
  String? _validerPersonnes(String? valeur) {
    final n = int.tryParse(valeur ?? '');
    if (n == null || n < 1 || n > PublierDemandeViewModel.maxPersonnes) {
      return 'Entre 1 et ${PublierDemandeViewModel.maxPersonnes}';
    }
    return null;
  }

  /// Demande la date du trajet.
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

  /// Publie la demande si le formulaire est valide, puis ferme l'écran.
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

  /// Formulaire du bas : heure, date, personnes et publication.
  Widget _formulaireBas() {
    final libelleHeure =
        _typeHeure == TypeHeure.depart ? 'Partir à' : 'Arriver à';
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
                    : const Text('Demander un trajet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
