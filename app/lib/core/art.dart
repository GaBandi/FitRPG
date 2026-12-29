import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _folder = 'assets/art/';

/// Vorhandene Bilder in `assets/art/`, Name ohne Endung zu Pfad.
final artProvider = FutureProvider<Map<String, String>>((ref) async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  return {
    for (final path in manifest.listAssets())
      if (path.startsWith(_folder) && RegExp(r'\.(png|webp)$').hasMatch(path))
        path.substring(_folder.length, path.lastIndexOf('.')): path,
  };
});

/// Ein Bild aus `assets/art/`. Fehlt es, erscheint das Symbol [icon].
class Art extends ConsumerWidget {
  const Art(this.name, {super.key, this.size, this.icon, this.fit});

  final String name;

  /// Kantenlänge, ohne Angabe füllt das Bild den Platz.
  final double? size;
  final IconData? icon;
  final BoxFit? fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = ref.watch(artProvider).value?[name];
    return SizedBox(
      width: size,
      height: size,
      child: path != null
          ? Image.asset(
              path,
              fit: fit ?? BoxFit.contain,
              excludeFromSemantics: true,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
            )
          : icon == null
          ? null
          : Icon(icon, size: (size ?? 40) * .7),
    );
  }
}
