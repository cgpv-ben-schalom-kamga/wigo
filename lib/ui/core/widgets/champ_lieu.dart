import 'package:flutter/material.dart';

import '../../../domain/models/erreur_localisation.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/suggestion_lieu.dart';

/// Champ de saisie d'adresse avec suggestions Google.
/// Le formulaire n'est valide que si une adresse a été choisie.
/// Source : https://api.flutter.dev/flutter/widgets/RawAutocomplete-class.html
class ChampLieu extends StatefulWidget {
  const ChampLieu({
    super.key,
    required this.label,
    required this.rechercher,
    required this.resoudre,
    required this.onChanged,
    this.lieuActuel,
    this.ouvrirParametres,
    this.lieuInitial,
    this.actif = true,
  });

  final String label;
  final Future<List<SuggestionLieu>> Function(String texte) rechercher;
  final Future<Lieu> Function(SuggestionLieu suggestion) resoudre;

  /// Reçoit le lieu choisi, ou null si l'utilisateur modifie le texte après.
  final ValueChanged<Lieu?> onChanged;

  /// Si fourni, un bouton « Utiliser ma position » apparaît dans le champ.
  final Future<Lieu> Function()? lieuActuel;

  /// Appelé quand la permission est refusée pour de bon (bouton « Paramètres »).
  final Future<void> Function()? ouvrirParametres;

  /// Adresse déjà choisie à afficher au départ (modification d'un trajet).
  final Lieu? lieuInitial;

  /// Faux pour verrouiller le champ (adresse non modifiable).
  final bool actif;

  @override
  State<ChampLieu> createState() => _ChampLieuState();
}

class _ChampLieuState extends State<ChampLieu> {
  Lieu? _lieu;
  bool _chargement = false;
  int _requete = 0;

  /// Texte de la dernière adresse choisie (pas de recherche tant qu'il ne
  /// change pas).
  String? _texteChoisi;

  /// Vrai seulement pendant que l'utilisateur tape.
  bool _saisieActive = false;

  /// Vrai quand une recherche n'a rien trouvé (message sous le champ).
  bool _aucunResultat = false;

  /// Contrôleur du texte et focus du champ.
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_gererFocus);
    // Adresse déjà choisie : le champ démarre rempli et valide.
    final initial = widget.lieuInitial;
    if (initial != null) {
      _lieu = initial;
      _texteChoisi = initial.libelle;
      _controller.text = initial.libelle;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_gererFocus);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Quitte le mode saisie quand le champ perd le focus, pour que les
  /// suggestions ne se rouvrent pas seules (ex. après le sélecteur de date).
  void _gererFocus() {
    if (!_focusNode.hasFocus) _saisieActive = false;
  }

  /// Met à jour l'indicateur « aucun résultat ».
  void _majAucunResultat(bool valeur) {
    if (_aucunResultat != valeur && mounted) {
      setState(() => _aucunResultat = valeur);
    }
  }

  /// Attend 400 ms après la dernière frappe avant d'interroger Google.
  Future<Iterable<SuggestionLieu>> _options(TextEditingValue valeur) async {
    if (!_saisieActive) {
      _majAucunResultat(false);
      return const [];
    }
    final texte = valeur.text.trim();
    if (texte == _texteChoisi || texte.length < 3) {
      _majAucunResultat(false);
      return const [];
    }
    final id = ++_requete;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (id != _requete) return const []; // une frappe plus récente a pris le relais
    try {
      final resultats = await widget.rechercher(texte);
      if (id != _requete) return const []; // idem après l'appel réseau
      _majAucunResultat(resultats.isEmpty);
      return resultats;
    } catch (e) {
      debugPrint('Places : $e');
      _majAucunResultat(false);
      return const [];
    }
  }

  /// L'utilisateur choisit une suggestion : on récupère ses coordonnées.
  Future<void> _choisir(SuggestionLieu suggestion) async {
    _saisieActive = false;
    _texteChoisi = suggestion.libelle;
    _aucunResultat = false;
    setState(() => _chargement = true);
    try {
      final lieu = await widget.resoudre(suggestion);
      if (!mounted) return;
      setState(() => _lieu = lieu);
      widget.onChanged(lieu);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Adresse introuvable. Réessaie.')),
      );
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  /// Remplit le champ avec la position actuelle de l'appareil.
  Future<void> _utiliserPosition() async {
    final fournir = widget.lieuActuel;
    if (fournir == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _chargement = true);
    try {
      final lieu = await fournir();
      if (!mounted) return;
      _saisieActive = false;
      _texteChoisi = lieu.libelle;
      _aucunResultat = false;
      _controller.text = lieu.libelle;
      setState(() => _lieu = lieu);
      widget.onChanged(lieu);
    } on ErreurLocalisation catch (e) {
      if (!mounted) return;
      _afficherErreur(e.cause);
    } catch (e) {
      debugPrint('Position : $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Position introuvable. Réessaie.')),
      );
    } finally {
      if (mounted) setState(() => _chargement = false);
    }
  }

  /// Affiche un message selon la cause ; propose d'ouvrir les paramètres si
  /// la permission est bloquée.
  void _afficherErreur(CauseLocalisation cause) {
    final message = switch (cause) {
      CauseLocalisation.serviceDesactive =>
      'Active la localisation de ton appareil.',
      CauseLocalisation.permissionRefusee =>
      'Permission de localisation refusée.',
      CauseLocalisation.permissionRefuseeDefinitivement =>
      'Permission bloquée : autorise la localisation dans les paramètres.',
      CauseLocalisation.horsZone =>
      'Tu es hors de la zone de service de Wigo.',
      CauseLocalisation.delai =>
      'Localisation trop longue. Approche-toi d\'une fenêtre ou réessaie dehors.',
    };
    final bloquee =
        cause == CauseLocalisation.permissionRefuseeDefinitivement;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: bloquee
            ? SnackBarAction(
          label: 'Paramètres',
          onPressed: () => widget.ouvrirParametres?.call(),
        )
            : null,
      ),
    );
  }

  /// Si le texte change après un choix, le lieu n'est plus valide.
  void _saisieModifiee(String texte) {
    _saisieActive = true;
    if (texte != _texteChoisi) _texteChoisi = null;
    if (_lieu != null && texte != _lieu!.libelle) {
      setState(() => _lieu = null);
      widget.onChanged(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, contraintes) => RawAutocomplete<SuggestionLieu>(
        textEditingController: _controller,
        focusNode: _focusNode,
        optionsBuilder: _options,
        displayStringForOption: (s) => s.libelle,
        onSelected: _choisir,
        fieldViewBuilder: (context, controller, focusNode, onSubmit) {
          return TextFormField(
            controller: controller,
            focusNode: focusNode,
            enabled: widget.actif,
            onChanged: _saisieModifiee,
            decoration: InputDecoration(
              labelText: widget.label,
              helperText: _aucunResultat
                  ? 'Aucune adresse trouvée. Précise ta recherche.'
                  : null,
              helperStyle: TextStyle(
                color: Theme.of(context).colorScheme.error,
              ),
              suffixIcon: _chargement
                  ? const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
                  : (widget.lieuActuel == null || !widget.actif
                  ? null
                  : IconButton(
                icon: const Icon(Icons.my_location),
                tooltip: 'Utiliser ma position',
                onPressed: _utiliserPosition,
              )),
            ),
            validator: (_) =>
            _lieu == null ? 'Choisis une adresse dans la liste' : null,
          );
        },
        optionsViewBuilder: (context, onSelected, options) {
          // Hors saisie, pas de liste (évite qu'elle réapparaisse seule).
          if (!_saisieActive) return const SizedBox.shrink();
          return Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: 240,
                  maxWidth: contraintes.maxWidth,
                ),
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: options.length,
                  itemBuilder: (context, i) {
                    final s = options.elementAt(i);
                    return ListTile(
                      title: Text(s.principal),
                      subtitle:
                      s.secondaire.isEmpty ? null : Text(s.secondaire),
                      onTap: () => onSelected(s),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}