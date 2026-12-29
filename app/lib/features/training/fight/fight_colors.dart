import 'dart:ui';

/// Farben des Kampfs. Dunkel und kontrastreich, weil man aus zwei bis drei
/// Metern aufs Handy schaut.
abstract final class FightColors {
  static const night = Color(0xFF101114);
  static const panel = Color(0xFF1A1C21);
  static const line = Color(0xFF454954);
  static const text = Color(0xFFF4F2EE);
  static const muted = Color(0xFFA9ABB3);
  static const gold = Color(0xFFFFC94A);
  static const ember = Color(0xFFFF9A5C);
  static const blood = Color(0xFFF03A4A);
  static const moss = Color(0xFF5FCE7A);

  /// Der Takt: Weg runter und Weg hoch.
  static const down = Color(0xFF55C2FF);
  static const up = Color(0xFFFF7A3C);

  static Color tier(String tier) => switch (tier) {
    'perfect' => gold,
    'strong' => ember,
    'good' => moss,
    _ => muted,
  };
}
