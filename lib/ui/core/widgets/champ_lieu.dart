import 'package:flutter/material.dart';

import '../../../domain/models/erreur_localisation.dart';
import '../../../domain/models/lieu.dart';
import '../../../domain/models/suggestion_lieu.dart';

/// Champ d'adresse avec suggestions Google.
///
/// Le champ n'est valide que si une suggestion a été choisie.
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

  /// Appelé avec le lieu choisi, ou null quand le texte est modifié ensuite.
  final ValueChanged<Lieu?> onChanged;

  /// Lieu de l'appareil ; s'il est fourni, le champ affiche un bouton de
  /// position.
  final Future<Lieu> Function()? lieuActuel;

  /// Ouvre les paramètres quand la permission est refusée définitivement.
  final Future<void> Function()? ouvrirParametres;

  /// Adresse affichée au départ, par exemple lors d'une modification.
  final Lieu? lieuInitial;

  /// Indique si l'adresse peut être modifiée.
  final bool actif;

  @override
  State<ChampLieu> createState() => _ChampLieuState();
}

class _ChampLieuState extends State<ChampLieu> {
  /// Lieu choisi, ou null tant qu'aucune suggestion n'est retenue.
  Lieu? _lieu;

  /// Indique si une adresse est en cours de chargement.
  bool _chargement = false;

  /// Numéro de la dernière recherche, pour ignorer les réponses périmées.
  int _requete = 0;

  /// Texte de la dernière adresse choisie, qui ne relance pas de recherche.
  String? _texteChoisi;

  /// Indique si l'utilisateur est en train de taper.
  bool _saisieActive = false;

  /// Indique si la dernière recherche n'a rien trouvé.
  bool _aucunResultat = false;

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_gererFocus);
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

  /// Quitte le mode saisie quand le champ perd le focus.
  ///
  /// Sinon les suggestions se rouvrent seules, par exemple après le sélecteur
  /// de date.
  void _gererFocus() {
    if (!_focusNode.hasFocus) _saisieActive = false;
  }

  /// Met à jour [_aucunResultat] si sa valeur change.
  void _majAucunResultat(bool valeur) {
    if (_aucunResultat != valeur && mounted) {
      setState(() => _aucunResultat = valeur);
    }
  }

  /// Suggestions pour [valeur], demandées 400 ms après la dernière frappe.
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
    // Une frappe plus récente a lancé sa propre recherche.
    if (id != _requete) return const [];
    try {
      final resultats = await widget.rechercher(texte);
      if (id != _requete) return const [];
      _majAucunResultat(resultats.isEmpty);
      return resultats;
    } catch (e) {
      debugPrint('Places : $e');
      _majAucunResultat(false);
      return const [];
    }
  }

  /// Retient [suggestion] et récupère ses coordonnées.
  Future<void> _choisir(SuggestionLieu suggestion) async {
    // Ferme le clavier pour que la carte retrouve sa taille et se recadre.
    _focusNode.unfocus();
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

  /// Affiche un message adapté à [cause].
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

  /// Invalide le lieu choisi quand le texte change.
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