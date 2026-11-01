import 'package:flutter/material.dart';

import '../../../domain/models/lieu.dart';
import '../../../domain/models/suggestion_lieu.dart';

/// Champ de saisie d'adresse avec suggestions Google.
/// Le formulaire n'est valide que si une suggestion a été choisie.
class ChampLieu extends StatefulWidget {
  const ChampLieu({
    super.key,
    required this.label,
    required this.rechercher,
    required this.resoudre,
    required this.onChanged,
  });

  final String label;
  final Future<List<SuggestionLieu>> Function(String texte) rechercher;
  final Future<Lieu> Function(SuggestionLieu suggestion) resoudre;

  /// Reçoit le lieu choisi, ou null si l'utilisateur modifie le texte après.
  final ValueChanged<Lieu?> onChanged;

  @override
  State<ChampLieu> createState() => _ChampLieuState();
}

class _ChampLieuState extends State<ChampLieu> {
  Lieu? _lieu;
  bool _chargement = false;
  int _requete = 0;
  String? _texteChoisi;

  /// Attend 400 ms après la dernière frappe avant d'interroger Google.
  Future<Iterable<SuggestionLieu>> _options(TextEditingValue valeur) async {
    final texte = valeur.text.trim();
    if (texte == _texteChoisi) return const [];
    if (texte.length < 3) return const [];
    final id = ++_requete;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (id != _requete) return const []; // une frappe plus récente a pris le relais
    try {
      return await widget.rechercher(texte);
    } catch (e) {
      debugPrint('Places : $e');
      return const [];
    }
  }

  /// L'utilisateur choisit une suggestion : on récupère ses coordonnées.
  Future<void> _choisir(SuggestionLieu suggestion) async {
    _texteChoisi = suggestion.libelle;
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

  /// Si le texte change après un choix, le lieu n'est plus valide.
  void _saisieModifiee(String texte) {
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
        optionsBuilder: _options,
        displayStringForOption: (s) => s.libelle,
        onSelected: _choisir,
        fieldViewBuilder: (context, controller, focusNode, onSubmit) =>
            TextFormField(
              controller: controller,
              focusNode: focusNode,
              onChanged: _saisieModifiee,
              decoration: InputDecoration(
                labelText: widget.label,
                suffixIcon: _chargement
                    ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
                    : null,
              ),
              validator: (_) =>
              _lieu == null ? 'Choisis une adresse dans la liste' : null,
            ),
        optionsViewBuilder: (context, onSelected, options) => Align(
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
        ),
      ),
    );
  }
}