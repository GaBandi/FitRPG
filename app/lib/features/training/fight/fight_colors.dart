import 'dart:ui';

/// Farben des Kampfs. Dunkel und kontrastreich, weil man aus zwei bis drei
/// Metern aufs Handy schaut.
abstract final class FightColors {
  static const night = Color(0xFF0D0B12);
  static const panel = Color(0xFF1E1A28);
  static const line = Color(0xFF4F465F);
  static const text = Color(0xFFF4EEDF);
  static const muted = Color(0xFFBDB4C8);
  static const gold = Color(0xFFFFC94A);
  static const ember = Color(0xFFFF8C42);
  static const blood = Color(0xFFF0564D);
  static const moss = Color(0xFF7DBB5C);

  /// Der Takt: Weg runter und Weg hoch.
  static const down = Color(0xFF5CC8FF);
  static const up = gold;

  static Color tier(String tier) => switch (tier) {
    'perfect' => gold,
    'strong' => ember,
    'good' => moss,
    _ => muted,
  };
}
