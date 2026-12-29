import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Nur in der Online-Testversion belegt: Der Browser kennt keine Schritte,
/// deshalb lassen sie sich dort von Hand hinzufügen.
final testStepsProvider = Provider<Future<void> Function(int steps)?>(
  (ref) => null,
);
