import 'dart:ui';

/// Farben des Kampfs. Dunkel und kontrastreich, weil man aus zwei bis drei
/// Metern aufs Handy schaut.
abstract final class FightColors {
  static const night = Color(0xFF0D1A15);
  static const panel = Color(0xFF16291F);
  static const line = Color(0xFF35523F);
  static const text = Color(0xFFF1F5E6);
  static const muted = Color(0xFFB4C6AE);
  static const gold = Color(0xFFFFC94A);
  static const ember = Color(0xFFFF8C42);
  static const blood = Color(0xFFE8524A);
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
