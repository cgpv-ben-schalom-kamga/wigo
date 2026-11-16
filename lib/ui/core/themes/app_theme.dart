import 'package:flutter/material.dart';

/// Couleurs de la marque Wigo, relevées sur le logo.
abstract final class WigoCouleurs {
  static const bleu = Color(0xFF0162B5);
  static const marine = Color(0xFF013668);
  static const vert = Color(0xFF1EAD57);
  static const orange = Color(0xFFFC7A01);
}

/// Thème clair de l'application, généré à partir du bleu du logo.
final ThemeData appTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: WigoCouleurs.bleu,
    primary: WigoCouleurs.bleu,
    secondary: WigoCouleurs.vert,
    tertiary: WigoCouleurs.orange,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: WigoCouleurs.marine,
    foregroundColor: Colors.white,
  ),
  // Barre du bas comme la maquette : fond blanc, onglet actif en bleu.
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    indicatorColor: const Color(0xFFE6F0FB),
    height: 72,
    iconTheme: WidgetStateProperty.resolveWith(
      (etats) => IconThemeData(
        color: etats.contains(WidgetState.selected)
            ? WigoCouleurs.bleu
            : const Color(0xFF94A3B8),
      ),
    ),
    labelTextStyle: WidgetStateProperty.resolveWith(
      (etats) => TextStyle(
        fontSize: 11,
        fontWeight: etats.contains(WidgetState.selected)
            ? FontWeight.w700
            : FontWeight.w600,
        color: etats.contains(WidgetState.selected)
            ? WigoCouleurs.bleu
            : const Color(0xFF94A3B8),
      ),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
    ),
  ),
);