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