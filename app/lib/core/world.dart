import 'package:fitness_world/fitness_world.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Inhalte und Regeln der Spielwelt aus `content/`.
final worldRulesProvider = FutureProvider<WorldRules>((ref) async {
  final content = await WorldContent.load(
    (file) => rootBundle.loadString('packages/fitness_world/data/$file'),
  );
  return WorldRules(content);
});
